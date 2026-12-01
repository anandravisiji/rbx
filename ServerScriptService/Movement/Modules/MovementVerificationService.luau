-- MovementVerificationService.luau
-- ServerScriptService.Movement.Modules
-- ModuleScript
--
-- Server-side verification of player movement.
--
-- Movement is still simulated by the owning client (that is what keeps it
-- responsive). This service does not replace that; it audits it. Every
-- SampleInterval it reads the character's replicated position, asks a
-- MovementValidator whether the movement is physically possible under the
-- rules in MovementConfig, and rolls the player back to their last
-- known-good position when it is not.
--
-- The rules themselves live in MovementValidator (pure, unit tested).
-- This file only does the Roblox-specific work: reading characters,
-- ground / moving-floor detection, applying the rollback, lifecycle.
--
-- OTHER SYSTEMS TALK TO THIS SERVICE THROUGH:
--
--   CanAuthorizeDash(player, now)       DashAuthorizationService (check)
--   CommitDash(player, now)             DashAuthorizationService (grant)
--   CanAuthorizeJump(player, now)       JumpAuthorizationService (check)
--   CommitJump(player, now, alpha)      JumpAuthorizationService (grant)
--   NotifyImpulse(character, v, d)      KnockbackService, for every
--                                       server-issued knockback
--   NotifyTeleport(player)              any script that moves a player
--   Suspend(player, seconds)            any script that needs to move a
--                                       player freely for a while
--   OnCorrection(callback)              logging / ban systems
--
-- A script that cannot require this module can instead set the character
-- attribute "MovementExemptUntil" to a Workspace:GetServerTimeNow() value.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local LandingClassifier = require(Shared:WaitForChild("LandingClassifier"))
local Protocol = require(Shared:WaitForChild("MovementVerificationProtocol"))

local Cfg = require(script.Parent:WaitForChild("MovementVerificationConfig"))
local MovementValidator = require(script.Parent:WaitForChild("MovementValidator"))

local CombatModules = ServerScriptService:WaitForChild("Combat"):WaitForChild("Modules")
local ImpactService = require(CombatModules:WaitForChild("ImpactService"))
local ServerCombatState = require(CombatModules:WaitForChild("ServerCombatState"))

local MovementVerificationService = {}

--------------------------------------------------
-- REMOTE
--------------------------------------------------

local correctionEvent = Remotes:FindFirstChild(Protocol.CorrectionRemoteName)

if not correctionEvent then
	correctionEvent = Instance.new("RemoteEvent")
	correctionEvent.Name = Protocol.CorrectionRemoteName
	correctionEvent.Parent = Remotes
end

--------------------------------------------------
-- CONSTANTS
--------------------------------------------------

-- Humanoid states in which ordinary ground / jump rules do not apply.
-- (Humanoid state replicates from the owning client; best effort.)
local EXEMPT_STATES = {
	[Enum.HumanoidStateType.Seated] = true,
	[Enum.HumanoidStateType.Climbing] = true,
	[Enum.HumanoidStateType.Swimming] = true,
	[Enum.HumanoidStateType.PlatformStanding] = true,
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.Ragdoll] = true,
}

local EXEMPT_ATTRIBUTE = "MovementExemptUntil"

local states = {} -- [Player] = state
local correctionListeners = {}

local function log(...)
	if Cfg.Debug then
		print("[MovementVerification]", ...)
	end
end

--------------------------------------------------
-- STATE
--------------------------------------------------

local function newState(player, character)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = character and { character } or {}
	params.IgnoreWater = true
	params.RespectCanCollide = true

	local now = os.clock()

	return {
		Player = player,
		Character = character,

		Validator = MovementValidator.new(MovementConfig, Cfg, LandingClassifier),
		RayParams = params,

		SpawnAt = now,
		-- Spread players across frames instead of sampling everyone at once.
		NextSampleAt = now + math.random() * Cfg.SampleInterval,
		SuspendUntil = 0,

		LastPosition = nil,
		FloorPart = nil,
		FloorCFrame = nil,

		LastGoodCFrame = nil,
		CorrectionTimes = {},

		-- Reused every sample to avoid garbage.
		Sample = {
			Time = 0,
			X = 0,
			Y = 0,
			Z = 0,
			RefX = 0,
			RefZ = 0,
			Grounded = true,
			Gravity = Workspace.Gravity,
		},
		Context = {
			Stunned = false,
			CombatRestricted = false,
		},
	}
end

local function getAlive(player)
	local character = player.Character

	if not character or not character:IsDescendantOf(Workspace) then
		return nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")

	if not humanoid or humanoid.Health <= 0 or not root then
		return nil
	end

	return character, root, humanoid
end

--------------------------------------------------
-- GROUND DETECTION
--------------------------------------------------
--
-- Five short rays (centre + four around the feet) so standing on an
-- edge, or on a thin part, still counts as grounded. Returns the part
-- that was hit, or nil when airborne.

local function probeGround(state, root, humanoid)
	local reach = humanoid.HipHeight + root.Size.Y / 2 + Cfg.GroundTolerance
	local direction = Vector3.new(0, -reach, 0)
	local origin = root.Position
	local r = Cfg.GroundRayRadius

	local offsets = {
		Vector3.zero,
		Vector3.new(r, 0, 0),
		Vector3.new(-r, 0, 0),
		Vector3.new(0, 0, r),
		Vector3.new(0, 0, -r),
	}

	for _, offset in offsets do
		local result = Workspace:Raycast(origin + offset, direction, state.RayParams)

		if result then
			return result.Instance
		end
	end

	return nil
end

--------------------------------------------------
-- EXEMPTIONS
--------------------------------------------------

local function isExempt(state, character, root, humanoid, now)
	if now < state.SpawnAt + Cfg.SpawnGrace then
		return true
	end

	if now < state.SuspendUntil then
		return true
	end

	if root.Anchored then
		return true
	end

	if humanoid.SeatPart ~= nil or humanoid.Sit or humanoid.PlatformStand then
		return true
	end

	if EXEMPT_STATES[humanoid:GetState()] then
		return true
	end

	local exemptUntil = character:GetAttribute(EXEMPT_ATTRIBUTE)

	if typeof(exemptUntil) == "number" and Workspace:GetServerTimeNow() < exemptUntil then
		return true
	end

	return false
end

--------------------------------------------------
-- CORRECTION
--------------------------------------------------

local function recordCorrection(state, now)
	local times = state.CorrectionTimes
	table.insert(times, now)

	while #times > 0 and now - times[1] > Cfg.KickWindowSeconds do
		table.remove(times, 1)
	end

	return #times
end

local function correct(state, character, root, result, now)
	local player = state.Player
	local validator = state.Validator

	local kind = "Debt"
	local worst = 0

	for _, violation in result.Violations do
		if violation.Excess >= worst then
			worst = violation.Excess
			kind = violation.Kind
		end
	end

	if Cfg.LogCorrections then
		warn(
			string.format(
				"[MovementVerification] %s: %s (debt %.1f)%s",
				player.Name,
				kind,
				result.Debt,
				Cfg.Enforce and "" or " [shadow mode: not enforced]"
			)
		)
	end

	for _, callback in correctionListeners do
		task.spawn(callback, player, kind, result.Debt)
	end

	if not Cfg.Enforce then
		-- Shadow mode: accept the player where they are and keep watching.
		validator:Rebase(state.Sample)
		state.FloorPart = nil
		return
	end

	local target = state.LastGoodCFrame or root.CFrame

	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	character:PivotTo(target)

	correctionEvent:FireClient(player, target, kind)

	validator:Corrected(now)

	state.LastPosition = target.Position
	state.FloorPart = nil
	state.FloorCFrame = nil

	if Cfg.KickAfterCorrections then
		local count = recordCorrection(state, now)

		if count >= Cfg.KickAfterCorrections then
			player:Kick(Cfg.KickMessage)
		end
	end
end

--------------------------------------------------
-- CHECK ONE PLAYER
--------------------------------------------------

local function check(state, now)
	local player = state.Player
	local character, root, humanoid = getAlive(player)

	if not character or character ~= state.Character then
		return
	end

	local position = root.Position
	local floorPart = probeGround(state, root, humanoid)
	local grounded = floorPart ~= nil

	--------------------------------------------------
	-- MOVING FLOOR
	--------------------------------------------------
	--
	-- If the player stands on the same part as last sample, work out where
	-- they would be had they stayed still relative to it. Movement is then
	-- measured against that point, so riding a platform (anchored and
	-- tweened, or physics driven) is not counted as the player's speed.

	local refX = position.X
	local refZ = position.Z
	local last = state.LastPosition

	if last then
		refX = last.X
		refZ = last.Z

		if grounded and state.FloorPart == floorPart and state.FloorCFrame then
			local carried = floorPart.CFrame:PointToWorldSpace(state.FloorCFrame:PointToObjectSpace(last))

			refX = carried.X
			refZ = carried.Z
		end
	end

	state.LastPosition = position
	state.FloorPart = floorPart
	state.FloorCFrame = floorPart and floorPart.CFrame or nil

	--------------------------------------------------
	-- SAMPLE
	--------------------------------------------------

	local sample = state.Sample

	sample.Time = now
	sample.X = position.X
	sample.Y = position.Y
	sample.Z = position.Z
	sample.RefX = refX
	sample.RefZ = refZ
	sample.Grounded = grounded
	sample.Gravity = Workspace.Gravity

	local validator = state.Validator

	--------------------------------------------------
	-- EXEMPT: trust and re-baseline
	--------------------------------------------------

	if isExempt(state, character, root, humanoid, now) then
		validator:Rebase(sample)
		state.LastGoodCFrame = root.CFrame
		return
	end

	if not state.LastGoodCFrame then
		state.LastGoodCFrame = root.CFrame
	end

	--------------------------------------------------
	-- CONTEXT
	--------------------------------------------------

	local context = state.Context

	context.Stunned = ImpactService:IsStunned(character)

	if Cfg.EnforceCombatRestriction then
		local attackState = ServerCombatState.Get(player)

		context.CombatRestricted = (attackState ~= nil and attackState.CurrentState == "Attacking")
			or character:GetAttribute("IsBlocking") == true
			or character:GetAttribute("IsParrying") == true
	else
		context.CombatRestricted = false
	end

	--------------------------------------------------
	-- VALIDATE
	--------------------------------------------------

	local result = validator:Step(sample, context)

	if Cfg.Debug then
		for _, violation in result.Violations do
			log(player.Name, violation.Kind, string.format("excess %.2f debt %.2f", violation.Excess, result.Debt))
		end
	end

	if result.GoodPoint then
		state.LastGoodCFrame = root.CFrame
	end

	if result.Correct then
		correct(state, character, root, result, now)
	end
end

--------------------------------------------------
-- PUBLIC API
--------------------------------------------------

-- Called by MovementVFXService before it relays a dash. Returns
-- (true) or (false, reason). An accepted dash is allowed its extra
-- distance; a rejected one gets none, so the movement itself will be
-- flagged if the client dashes anyway.
--------------------------------------------------
-- DASH AUTHORISATION
--------------------------------------------------

function MovementVerificationService:CanAuthorizeDash(player, now)
	if not Cfg.Enabled then
		return true
	end

	local state = states[player]

	if not state then
		return false, "NoState"
	end

	local character = getAlive(player)

	if not character or character ~= state.Character then
		return false, "NotAlive"
	end

	return state.Validator:CanRequestDash(now)
end

function MovementVerificationService:CommitDash(player, now)
	if not Cfg.Enabled then
		return true
	end

	local state = states[player]

	if not state then
		return false, "NoState"
	end

	local character = getAlive(player)

	if not character or character ~= state.Character then
		return false, "NotAlive"
	end

	state.Validator:AuthorizeDash(now)

	return true
end

--------------------------------------------------
-- JUMP AUTHORISATION
--------------------------------------------------
-- Called by JumpAuthorizationService when a player reports a charged
-- jump. A paid-for jump gets a ticket; a voluntary jump with no ticket
-- is flagged by the validator ("JumpWithoutStamina").

function MovementVerificationService:CanAuthorizeJump(player, now)
	if not Cfg.Enabled or not Cfg.EnforceJumpStamina then
		return true
	end

	local state = states[player]

	if not state then
		return false, "NoState"
	end

	local character = getAlive(player)

	if not character or character ~= state.Character then
		return false, "NotAlive"
	end

	return state.Validator:CanRequestJump(now)
end

function MovementVerificationService:CommitJump(player, now, chargeAlpha)
	if not Cfg.Enabled or not Cfg.EnforceJumpStamina then
		return true
	end

	local state = states[player]

	if not state then
		return false, "NoState"
	end

	local character = getAlive(player)

	if not character or character ~= state.Character then
		return false, "NotAlive"
	end

	state.Validator:AuthorizeJump(now, chargeAlpha)

	return true
end

-- Called by KnockbackService for every server-issued knockback so the
-- push is not mistaken for speed hacking.
function MovementVerificationService:NotifyImpulse(character, velocity, duration)
	if not Cfg.Enabled then
		return
	end

	if typeof(character) ~= "Instance" or typeof(velocity) ~= "Vector3" or typeof(duration) ~= "number" then
		return
	end

	local player = Players:GetPlayerFromCharacter(character)
	local state = player and states[player]

	if not state or state.Character ~= character then
		return
	end

	local horizontal = Vector3.new(velocity.X, 0, velocity.Z).Magnitude

	state.Validator:ApplyImpulse(os.clock(), horizontal, math.max(velocity.Y, 0), duration)
end

-- Stop judging this player for `seconds` (and re-baseline afterwards).
function MovementVerificationService:Suspend(player, seconds)
	local state = states[player]

	if state then
		state.SuspendUntil = math.max(state.SuspendUntil, os.clock() + (seconds or 0.5))
	end
end

-- Call after moving a player from the server (teleport, respawn pad, ...).
function MovementVerificationService:NotifyTeleport(player)
	self:Suspend(player, 0.5)
end

-- callback(player, kind, debt). Returns a disconnect function.
function MovementVerificationService:OnCorrection(callback)
	table.insert(correctionListeners, callback)

	return function()
		local index = table.find(correctionListeners, callback)

		if index then
			table.remove(correctionListeners, index)
		end
	end
end

--------------------------------------------------
-- LIFECYCLE
--------------------------------------------------

local function bindPlayer(player)
	states[player] = newState(player, player.Character)

	player.CharacterAdded:Connect(function(character)
		if states[player] then
			states[player] = newState(player, character)
		end
	end)

	player.CharacterRemoving:Connect(function()
		-- PlayerRemoving may already have cleared this player.
		if states[player] then
			states[player] = newState(player, nil)
		end
	end)
end

function MovementVerificationService:Start()
	if self.Started then
		return
	end

	self.Started = true

	Players.PlayerAdded:Connect(bindPlayer)

	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)

	RunService.Heartbeat:Connect(function()
		if not Cfg.Enabled then
			return
		end

		local now = os.clock()

		for _, state in states do
			if now >= state.NextSampleAt then
				state.NextSampleAt = now + Cfg.SampleInterval

				-- One player's failure must not stop everyone else's checks.
				local ok, err = pcall(check, state, now)

				if not ok then
					warn("[MovementVerification] check failed for", state.Player.Name, err)
				end
			end
		end
	end)

	log("started")
end

return MovementVerificationService
