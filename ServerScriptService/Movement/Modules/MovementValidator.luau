-- MovementValidator.luau
-- ServerScriptService.Movement.Modules
-- ModuleScript
--
-- Pure movement-validation logic for ONE character.
--
-- No Roblox APIs are used here: the service samples the character and
-- hands this module plain numbers. That keeps every rule unit-testable
-- outside Studio.
--
-- WHAT IT CHECKS
--
--   Horizontal   distance budget (speed hacks, teleports)
--   Vertical     ballistic height bound (super-jump, mid-air jump, fly,
--                hover, glide)
--   Rules        jumping while stunned / in landing recovery
--   Dash         authorisation (cooldown, grounded, stun, recovery)
--   Jump         a voluntary jump needs a paid-for ticket (stamina), and
--                may not rise higher than the charge that was paid
--   Landing      server-side fall measurement -> landing recovery
--
-- WHAT IT CANNOT CHECK
--
--   Walk vs sprint. The server never sees input, so the speed ceiling is
--   the fastest ordinary ground speed in MovementConfig.

local MovementValidator = {}
MovementValidator.__index = MovementValidator

local sqrt = math.sqrt
local max = math.max
local min = math.min

--------------------------------------------------
-- BALLISTICS
--------------------------------------------------
--
-- Highest rise (studs above the launch point) reachable at any time in
-- [t0, t1] after launching upward at v0 under gravity g.
-- rise(t) = v0*t - g*t^2/2 is concave, so the maximum over the interval
-- sits at the apex clamped into the interval.

local function maxRise(v0, g, t0, t1)
	local apex = v0 / g
	local t = math.clamp(apex, t0, t1)
	return v0 * t - 0.5 * g * t * t
end

MovementValidator.MaxRise = maxRise

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------
--
-- movementConfig    shared MovementConfig
-- config            MovementVerificationConfig
-- landingClassifier shared LandingClassifier

function MovementValidator.new(movementConfig, config, landingClassifier)
	assert(movementConfig, "MovementValidator requires MovementConfig")
	assert(config, "MovementValidator requires a config")
	assert(landingClassifier, "MovementValidator requires LandingClassifier")

	local self = setmetatable({}, MovementValidator)

	self.Move = movementConfig
	self.Cfg = config
	self.Classifier = landingClassifier

	-- Fastest ordinary ground speed in the shared rules.
	local topSpeed = movementConfig.Base.WalkSpeed
	if movementConfig.Sprint.Enabled then
		topSpeed = max(topSpeed, movementConfig.Sprint.Speed)
	end
	self.TopSpeed = topSpeed

	self.CombatSpeed = movementConfig.Combat.WalkSpeed

	-- Strongest jump the rules allow (the charge jump tops out at MaxPower).
	local jumpPower = movementConfig.Base.JumpPower
	if movementConfig.Jump.Enabled then
		jumpPower = max(jumpPower, movementConfig.Jump.MaxPower)
	end
	self.MaxJumpVelocity = jumpPower * config.JumpVelocityTolerance

	self.Initialized = false
	self.LastDashAt = -math.huge

	-- Jump ticket (kept across rebases: it is a payment, not a position).
	self.JumpTicket = nil

	return self
end

--------------------------------------------------
-- REBASE
--------------------------------------------------
--
-- Forget history and trust this sample. Used on spawn, after server
-- teleports, after a correction, and after a long gap.

function MovementValidator:Rebase(sample)
	self.Initialized = true

	self.LastTime = sample.Time
	self.LastX = sample.X
	self.LastY = sample.Y
	self.LastZ = sample.Z

	self.Budget = self.Cfg.BudgetSlack
	self.Debt = 0

	self.DashBonus = 0
	self.DashBonusUntil = 0

	self.Impulse = nil
	self.Recovery = nil
	self.FlagSince = {}
	self.Effective = {
		Stunned = false,
		Combat = false,
		Recovery = false,
	}

	self.Airborne = not sample.Grounded
	self.StaleTime = 0
	self.TakeoffTime = sample.Time
	self.TakeoffGap = 0
	self.TakeoffY = sample.Y
	self.LastGroundY = sample.Y
	self.PeakY = sample.Y
	self.RuleReported = false

	-- Jump stamina tracking for the current airborne period.
	self.ActiveJump = nil
	self.JumpRiseAt = nil
	self.JumpJudged = false

	if sample.Grounded then
		self.LastGroundedTime = sample.Time
	else
		self.LastGroundedTime = -math.huge
	end

	self.GoodX = sample.X
	self.GoodY = sample.Y
	self.GoodZ = sample.Z
	self.GoodTime = sample.Time
end

--------------------------------------------------
-- DASH AUTHORISATION
--------------------------------------------------

-- Non-mutating eligibility check.
function MovementValidator:CanRequestDash(now)
	local cfg = self.Cfg
	local dash = self.Move.Dash

	if not dash.Enabled then
		return false, "DashDisabled"
	end

	if not self.Initialized then
		return false, "NotReady"
	end

	if self.Effective.Stunned then
		return false, "Stunned"
	end

	if self.Effective.Recovery then
		return false, "LandingRecovery"
	end

	if self.Effective.Combat then
		return false, "Combat"
	end

	if now - self.LastGroundedTime > cfg.DashGroundCoyote then
		return false, "NotGrounded"
	end

	if now - self.LastDashAt
		< dash.Cooldown * cfg.DashCooldownTolerance then
		return false, "Cooldown"
	end

	return true
end

-- Mutating commit. Call only after CanRequestDash succeeds.
function MovementValidator:AuthorizeDash(now)
	local dash = self.Move.Dash
	local cfg = self.Cfg

	self.LastDashAt = now

	self.DashBonus =
		dash.Speed
		* dash.Duration
		* cfg.DashDistanceTolerance

	self.DashBonusUntil =
		now
		+ dash.Duration
		+ cfg.DashWindowGrace
end

--------------------------------------------------
-- JUMP AUTHORISATION
--------------------------------------------------

-- Non-mutating eligibility check. Mirrors CanRequestDash.
function MovementValidator:CanRequestJump(now)
	local cfg = self.Cfg

	if not self.Move.Jump.Enabled then
		return false, "JumpDisabled"
	end

	if not self.Initialized then
		return false, "NotReady"
	end

	if self.Effective.Stunned then
		return false, "Stunned"
	end

	if self.Effective.Recovery then
		return false, "LandingRecovery"
	end

	if self.Effective.Combat then
		return false, "Combat"
	end

	if now - self.LastGroundedTime > cfg.JumpGroundCoyote then
		return false, "NotGrounded"
	end

	return true
end

-- Velocity the paid charge can launch with (including tolerance).
function MovementValidator:GetPaidJumpVelocity(chargeAlpha)
	local jump = self.Move.Jump
	local alpha = chargeAlpha

	if alpha ~= alpha then
		alpha = 0
	end

	alpha = math.clamp(alpha + self.Cfg.JumpAlphaSlack, 0, 1)

	local power = jump.BasePower + (jump.MaxPower - jump.BasePower) * alpha

	return power * self.Cfg.JumpVelocityTolerance
end

-- Mutating commit. Call only after CanRequestJump succeeds.
function MovementValidator:AuthorizeJump(now, chargeAlpha)
	self.JumpTicket = {
		Time = now,
		Velocity = self:GetPaidJumpVelocity(chargeAlpha or 0),
		Used = false,
	}
end

--------------------------------------------------
-- IMPULSE (server-issued knockback)
--------------------------------------------------
--
-- horizontalSpeed  studs/s along the ground
-- verticalSpeed    studs/s upward (0 for none)
-- duration         seconds the horizontal push lasts

function MovementValidator:ApplyImpulse(now, horizontalSpeed, verticalSpeed, duration)
	local cfg = self.Cfg

	self.Impulse = {
		Time = now,
		Until = now + duration + cfg.ImpulseLatency + cfg.ImpulseGrace,
		Horizontal = horizontalSpeed,
		Vy = verticalSpeed,
		Y = self.LastY or 0,
	}
end

--------------------------------------------------
-- FLAG LATCH
--------------------------------------------------
--
-- A restriction only counts once it has been continuously active for
-- `grace` seconds, because the client learns about it a ping later.

function MovementValidator:Latch(name, active, now, grace)
	if not active then
		self.FlagSince[name] = nil
		return false
	end

	local since = self.FlagSince[name]

	if since == nil then
		self.FlagSince[name] = now
		since = now
	end

	return now - since >= grace
end

--------------------------------------------------
-- JUMP TICKET MATCHING
--------------------------------------------------
--
-- Pairs the latest take-off with an unused ticket. The relay can arrive
-- slightly BEFORE the server notices the take-off, or after it (and even
-- after the landing, for a short hop), so the window is
--   [ takeoff - JumpTicketLead , rise + JumpTicketGrace ].
-- A ticket pays for ONE jump.

local function matchTicket(self, cfg)
	if self.ActiveJump ~= nil then
		return
	end

	local ticket = self.JumpTicket

	if not ticket or ticket.Used then
		return
	end

	local latest = (self.JumpRiseAt or self.TakeoffTime) + cfg.JumpTicketGrace

	if ticket.Time >= self.TakeoffTime - cfg.JumpTicketLead and ticket.Time <= latest then
		ticket.Used = true
		self.ActiveJump = ticket
	end
end

--------------------------------------------------
-- STEP
--------------------------------------------------
--
-- sample = {
--     Time      number   clock shared with RequestDash / ApplyImpulse
--     X, Y, Z   number   root position
--     RefX, RefZ number  where the character would be had it stayed
--                        still relative to the floor it stands on
--                        (the previous X,Z when there is no moving floor)
--     Grounded  boolean
--     Gravity   number
-- }
--
-- context = {
--     Stunned          boolean
--     CombatRestricted boolean
-- }
--
-- Returns {
--     Skipped    boolean
--     Violations { { Kind, Excess }... }
--     Debt       number
--     Correct    boolean   roll the player back
--     GoodPoint  boolean   this sample is a safe rollback target
--     Landed     string?   landing type measured this step
-- }

function MovementValidator:Step(sample, context)
	local cfg = self.Cfg

	local result = {
		Skipped = false,
		Violations = {},
		Debt = 0,
		Correct = false,
		GoodPoint = false,
		Landed = nil,
	}

	if not self.Initialized then
		self:Rebase(sample)
		result.Skipped = true
		return result
	end

	local now = sample.Time
	local dt = now - self.LastTime

	if dt <= 0 then
		result.Skipped = true
		return result
	end

	if dt > cfg.MaxStepSeconds then
		self:Rebase(sample)
		result.Skipped = true
		return result
	end

	--------------------------------------------------
	-- STALE AIRBORNE SAMPLE
	--------------------------------------------------
	--
	-- A character in the air always moves (gravity). If the replicated
	-- position is bit-for-bit identical to the last one, the server simply
	-- has not received an update (lag burst); judging it would look like a
	-- hover. Such samples are skipped for a bounded time, so a real hover
	-- hack, which keeps this state for seconds, is still caught.

	if
		not sample.Grounded
		and sample.X == self.LastX
		and sample.Y == self.LastY
		and sample.Z == self.LastZ
	then
		-- LastTime is not advanced while skipping, so dt is already the
		-- total time since the last real position update.
		self.StaleTime = dt

		if self.StaleTime <= cfg.MaxStaleSeconds then
			result.Skipped = true
			result.Debt = self.Debt
			return result
		end
	else
		self.StaleTime = 0
	end

	local violations = result.Violations

	--------------------------------------------------
	-- RESTRICTIONS
	--------------------------------------------------

	local stunned = self:Latch("Stunned", context.Stunned == true, now, cfg.RestrictionGrace)

	local combat = self:Latch(
		"Combat",
		cfg.EnforceCombatRestriction and context.CombatRestricted == true,
		now,
		cfg.RestrictionGrace
	)

	local recovery = self.Recovery

	if recovery and now >= recovery.Until then
		self.Recovery = nil
		recovery = nil
	end

	local landingType = self.Classifier.Type
	local heroic = recovery ~= nil and recovery.Type == landingType.Heroic

	local impulse = self.Impulse
	local impulseActive = impulse ~= nil and now <= impulse.Until

	self.Effective.Stunned = stunned
	self.Effective.Combat = combat
	self.Effective.Recovery = recovery ~= nil

	--------------------------------------------------
	-- HORIZONTAL SPEED
	--------------------------------------------------

	local allowed = self.TopSpeed * cfg.SpeedTolerance

	if stunned or heroic then
		allowed = cfg.RestrictedSpeed
	elseif combat then
		allowed = self.CombatSpeed * cfg.SpeedTolerance
	end

	if impulseActive then
		-- Added on top: the victim may still be walking while pushed.
		allowed += impulse.Horizontal * cfg.ImpulseSpeedTolerance
	end

	local dx = sample.X - sample.RefX
	local dz = sample.Z - sample.RefZ
	local distance = sqrt(dx * dx + dz * dz)

	local budgetCap = allowed * cfg.BudgetBurstSeconds + cfg.BudgetSlack
	self.Budget = min(self.Budget + allowed * dt, budgetCap)

	local remaining = distance

	local fromBudget = min(self.Budget, remaining)
	self.Budget -= fromBudget
	remaining -= fromBudget

	if now > self.DashBonusUntil then
		self.DashBonus = 0
	end

	if remaining > 0 and self.DashBonus > 0 then
		local fromDash = min(self.DashBonus, remaining)
		self.DashBonus -= fromDash
		remaining -= fromDash
	end

	local teleported = false

	if remaining > 0 then
		if remaining > cfg.TeleportDistance then
			teleported = true
			table.insert(violations, { Kind = "Teleport", Excess = remaining })
		else
			table.insert(violations, { Kind = "Speed", Excess = remaining })
		end
	end

	--------------------------------------------------
	-- GROUND <-> AIR
	--------------------------------------------------

	if sample.Grounded then
		if self.Airborne then
			-- Landing: measure the fall the same way the client does.
			local drop = max(self.PeakY - sample.Y, 0)
			local measured = self.Classifier.Classify(max(drop - cfg.LandingDropTolerance, 0))

			result.Landed = measured
			self.Airborne = false
			self.RuleReported = false

			if self.Impulse then
				-- Vertical launch is over; the horizontal push may go on.
				self.Impulse.Vy = 0
			end

			if measured == landingType.High or measured == landingType.Heroic then
				local duration

				if measured == landingType.Heroic then
					duration = self.Move.Landing.Heroic.RecoveryDuration
				else
					duration = self.Move.Landing.High.RecoveryDuration
				end

				-- Anchored to the last sample that still showed the player in
				-- the air, NOT to now: the landing really happened somewhere
				-- between the two, and a lag burst can make that gap long.
				-- Anchoring early errs on the lenient side.
				self.Recovery = {
					Type = measured,
					Until = self.LastTime + duration - cfg.RecoveryTolerance,
				}
			end
		end

		self.LastGroundY = sample.Y
		self.LastGroundedTime = now
		self.TakeoffY = sample.Y
		self.PeakY = sample.Y
	else
		if not self.Airborne then
			-- Take-off. The player left the ground somewhere between the
			-- last grounded sample and this one; after a lag burst that
			-- gap can be long, so remember it.
			self.Airborne = true
			self.TakeoffTime = now
			self.TakeoffGap = now - self.LastTime
			self.TakeoffY = self.LastGroundY
			self.PeakY = max(self.LastGroundY, sample.Y)
			self.RuleReported = false

			-- A previous jump that rose but never got a ticket is judged now
			-- at the latest: another jump has started, so its ticket (if the
			-- player paid) would already have arrived.
			if
				cfg.EnforceJumpStamina
				and self.JumpRiseAt ~= nil
				and not self.JumpJudged
				and self.ActiveJump == nil
			then
				table.insert(violations, {
					Kind = "JumpWithoutStamina",
					Excess = cfg.JumpWithoutStaminaExcess,
				})
			end

			self.ActiveJump = nil
			self.JumpRiseAt = nil
			self.JumpJudged = false
		else
			self.PeakY = max(self.PeakY, sample.Y)
		end

		----------------------------------------------
		-- BALLISTIC BOUND
		----------------------------------------------

		local gravity = sample.Gravity
		local elapsed = now - self.TakeoffTime

		-- Match this take-off to a jump ticket. The relay can arrive
		-- slightly before the server notices the player leave the
		-- ground, so a ticket just before the take-off still counts.
		-- A ticket pays for ONE jump.
		if cfg.EnforceJumpStamina then
			matchTicket(self, cfg)
		end

		-- A paid jump may only go as high as the paid charge allows.
		-- (Until a ticket is matched the strongest jump is allowed.)
		local jumpVelocity = self.MaxJumpVelocity

		if self.ActiveJump then
			jumpVelocity = min(jumpVelocity, self.ActiveJump.Velocity)
		end

		-- True time since take-off lies in [elapsed, elapsed + uncertainty].
		-- The base uncertainty is one sample plus jitter; it grows to cover
		-- the whole gap if take-off was observed late.
		local uncertainty = max(cfg.VerticalTimeUncertainty, self.TakeoffGap + 0.1)

		local bound = self.TakeoffY
			+ maxRise(
				jumpVelocity,
				gravity,
				elapsed,
				elapsed + uncertainty
			)

		local launch = self.Impulse

		if launch and launch.Vy > 0 then
			local sinceLaunch = now - launch.Time

			local launchBound = launch.Y
				+ maxRise(
					launch.Vy,
					gravity,
					max(0, sinceLaunch - cfg.ImpulseLatency),
					sinceLaunch + cfg.VerticalTimeUncertainty
				)

			bound = max(bound, launchBound)
		end

		bound += cfg.VerticalHeightTolerance

		if sample.Y > bound then
			local excess = sample.Y - bound

			if excess > cfg.TeleportDistance then
				teleported = true
				table.insert(violations, { Kind = "Teleport", Excess = excess })
			else
				table.insert(violations, { Kind = "Vertical", Excess = excess })
			end
		end

		----------------------------------------------
		-- JUMP WHILE RESTRICTED
		----------------------------------------------

		if
			not self.RuleReported
			and not impulseActive
			and elapsed <= cfg.JumpDetectWindow
			and sample.Y - self.TakeoffY >= cfg.JumpRiseThreshold
		then
			local reason

			if stunned then
				reason = "JumpWhileStunned"
			elseif recovery ~= nil then
				reason = "JumpInLandingRecovery"
			elseif combat then
				reason = "JumpInCombat"
			end

			if reason then
				self.RuleReported = true
				table.insert(violations, { Kind = reason, Excess = cfg.RuleViolationExcess })
			end
		end

		----------------------------------------------
		-- JUMP RISE (voluntary jump detection)
		----------------------------------------------
		--
		-- A voluntary jump rises quickly after take-off. Knockback
		-- launches are not voluntary jumps. The verdict on whether it was
		-- paid for is below, because it must also run after landing.

		if
			cfg.EnforceJumpStamina
			and self.JumpRiseAt == nil
			and not impulseActive
			and elapsed <= cfg.JumpDetectWindow
			and sample.Y - self.TakeoffY >= cfg.JumpRiseThreshold
		then
			self.JumpRiseAt = now
		end
	end

	--------------------------------------------------
	-- JUMP WITHOUT STAMINA (verdict)
	--------------------------------------------------
	--
	-- Runs every step, grounded or not: a short jump can be over before
	-- the ticket is due. The ticket can lag behind the movement, so the
	-- verdict waits JumpTicketGrace after the rise.

	if cfg.EnforceJumpStamina and self.JumpRiseAt ~= nil and not self.JumpJudged then
		matchTicket(self, cfg)

		if self.ActiveJump then
			-- Paid for.
			self.JumpJudged = true
		elseif now - self.JumpRiseAt >= cfg.JumpTicketGrace then
			self.JumpJudged = true

			table.insert(violations, {
				Kind = "JumpWithoutStamina",
				Excess = cfg.JumpWithoutStaminaExcess,
			})
		end
	end

	--------------------------------------------------
	-- DEBT
	--------------------------------------------------

	local excessTotal = 0

	for _, violation in violations do
		excessTotal += violation.Excess
	end

	self.Debt = max(0, self.Debt - cfg.DebtDecayPerSecond * dt) + excessTotal

	if teleported then
		self.Debt = max(self.Debt, cfg.MaxDebt + 1)
	end

	result.Debt = self.Debt
	result.Correct = self.Debt > cfg.MaxDebt

	--------------------------------------------------
	-- ROLLBACK TARGET
	--------------------------------------------------

	if
		#violations == 0
		and sample.Grounded
		and self.Debt <= cfg.MaxDebt * 0.5
		and now - self.GoodTime >= cfg.LastGoodInterval
	then
		self.GoodX = sample.X
		self.GoodY = sample.Y
		self.GoodZ = sample.Z
		self.GoodTime = now
		result.GoodPoint = true
	end

	--------------------------------------------------
	-- ADVANCE
	--------------------------------------------------

	self.LastTime = now
	self.LastX = sample.X
	self.LastY = sample.Y
	self.LastZ = sample.Z

	return result
end

--------------------------------------------------
-- CORRECTED
--------------------------------------------------
--
-- Call after rolling the player back to the last good position.

function MovementValidator:Corrected(now)
	local x, y, z = self.GoodX, self.GoodY, self.GoodZ

	self:Rebase({
		Time = now,
		X = x,
		Y = y,
		Z = z,
		Grounded = true,
	})

	-- Keep the rollback target.
	self.GoodX, self.GoodY, self.GoodZ = x, y, z
end

--------------------------------------------------
-- QUERIES
--------------------------------------------------

function MovementValidator:GetLastGood()
	return self.GoodX, self.GoodY, self.GoodZ
end

function MovementValidator:GetDebt()
	return self.Debt or 0
end

function MovementValidator:IsInRecovery()
	return self.Effective ~= nil and self.Effective.Recovery
end

return MovementValidator
