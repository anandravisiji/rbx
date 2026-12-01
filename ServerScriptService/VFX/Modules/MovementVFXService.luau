-- MovementVFXService.luau
-- ServerScriptService.VFX.Modules
--
-- Validates movement-VFX requests from a player's client and
-- relays them to the OTHER clients. Movement itself stays
-- client-authoritative; the server only decides whether an
-- effect is believable enough to show to everyone else.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local LandingClassifier = require(Shared:WaitForChild("LandingClassifier"))
local Protocol = require(Shared:WaitForChild("MovementVFXProtocol"))

local DashAuthorizationService = require(
	ServerScriptService
		:WaitForChild("Movement")
		:WaitForChild("Modules")
		:WaitForChild("DashAuthorizationService")
)

local JumpAuthorizationService = require(
	ServerScriptService
		:WaitForChild("Movement")
		:WaitForChild("Modules")
		:WaitForChild("JumpAuthorizationService")
)

local ImpactService = require(
	ServerScriptService
		:WaitForChild("Combat")
		:WaitForChild("Modules")
		:WaitForChild("ImpactService")
)

local Action = Protocol.Action
local Cfg = Protocol.Server

local MovementVFXService = {}

local event = Remotes:FindFirstChild(Protocol.RemoteName)

if not event then
	event = Instance.new("RemoteEvent")
	event.Name = Protocol.RemoteName
	event.Parent = Remotes
end

local states = {} -- [Player] = state

local function log(...)
	if Protocol.Debug then
		print("[MovementVFX][SERVER]", ...)
	end
end

--------------------------------------------------
-- STATE
--------------------------------------------------

local function newState(character)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.FilterDescendantsInstances = character and { character } or {}

	return {
		Character = character,
		RayParams = params,

		-- request budget
		WindowStart = 0,
		WindowCount = 0,

		-- dash
		LastDashAt = -math.huge,
		DashActive = false,
		DashToken = 0,

		-- charged jump VFX relay
		JumpChargeActive = false,
		JumpChargeStartedAt = 0,

		-- landing / air tracking
		Grounded = true,
		AirPeakY = nil,
		AirborneSinceLand = false,
		LastLandAt = -math.huge,
		PendingLand = false,
		NextSampleAt = 0,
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

local function isGrounded(state, root, humanoid)
	local reach = humanoid.HipHeight + root.Size.Y / 2 + Cfg.GroundTolerance

	return Workspace:Raycast(
		root.Position,
		Vector3.new(0, -reach, 0),
		state.RayParams
	) ~= nil
end

local function consumeBudget(state, now)
	if now - state.WindowStart >= 1 then
		state.WindowStart = now
		state.WindowCount = 0
	end

	state.WindowCount += 1

	return state.WindowCount <= Cfg.MaxRequestsPerSecond
end

--------------------------------------------------
-- RELAY
--------------------------------------------------

local function broadcast(sender, character, root, action, payload)
	local origin = root.Position
	local sent = 0

	for _, other in Players:GetPlayers() do
		if other == sender then
			continue -- the sender already played it locally
		end

		local otherRoot = other.Character
			and other.Character:FindFirstChild("HumanoidRootPart")

		if not otherRoot then
			log("relay skipped (receiver has no character/root):", other.Name)
		elseif (otherRoot.Position - origin).Magnitude > Cfg.RelayDistance then
			log("relay skipped (too far):", other.Name)
		else
			event:FireClient(other, action, character, payload)
			sent += 1
		end
	end

	log(
		"RELAY", action, "from", sender.Name,
		"-> sent to", sent, "client(s)",
		"| players on server:", #Players:GetPlayers()
	)
end

--------------------------------------------------
-- AIR TRACKING (used to validate landings)
--------------------------------------------------

local function sample(state, player)
	local character, root, humanoid = getAlive(player)

	if not character or character ~= state.Character then
		return
	end

	local y = root.Position.Y

	if isGrounded(state, root, humanoid) then
		state.Grounded = true
		return
	end

	if state.Grounded then
		-- take-off
		state.Grounded = false
		state.AirPeakY = y
		state.AirborneSinceLand = true
	else
		state.AirPeakY = math.max(state.AirPeakY or y, y)
	end
end

RunService.Heartbeat:Connect(function()
	local now = os.clock()

	for player, state in states do
		if now >= state.NextSampleAt then
			state.NextSampleAt = now + Cfg.SampleInterval
			sample(state, player)
		end
	end
end)

--------------------------------------------------
-- DASH
--------------------------------------------------

local function endDash(player, state, character, root)
	if not state.DashActive then
		return
	end

	state.DashActive = false
	state.DashToken += 1

	broadcast(player, character, root, Action.DashEnd)
end

local function handleDashStart(player, state, direction, now)
	if not MovementConfig.Dash.Enabled then
		log("DashStart rejected: dash disabled in config")
		return
	end

	-- direction must be a sane, finite vector
	if typeof(direction) ~= "Vector3" then
		log("DashStart rejected: direction is", typeof(direction))
		return
	end

	local flat = Vector3.new(direction.X, 0, direction.Z)
	local magnitude = flat.Magnitude

	if magnitude ~= magnitude or magnitude < 0.001 or magnitude == math.huge then
		log("DashStart rejected: bad direction magnitude", magnitude)
		return
	end

	local character, root = getAlive(player)

	if not character or character ~= state.Character then
		log(
			"DashStart rejected: character mismatch",
			"alive =", character ~= nil,
			"| state.Character =", state.Character
				and state.Character:GetFullName() or "nil"
		)
		return
	end

	if ImpactService:IsStunned(character) then
		log("DashStart rejected: stunned")
		return
	end

	-- Cooldown, grounded, stun and landing-recovery rules live in the
	-- movement verifier; the stamina cost is charged by StaminaService.
	-- DashAuthorizationService checks both, then grants the dash (with
	-- its extra distance) and spends the stamina in one step.
	local allowed, reason = DashAuthorizationService:Authorize(player, now)

	if not allowed then
		log("DashStart rejected:", reason)
		return
	end

	state.LastDashAt = now
	state.DashActive = true
	state.DashToken += 1

	local token = state.DashToken

	-- Dash length is deterministic, so the server can end the effect
	-- by itself if the client's DashEnd never arrives.
	task.delay(MovementConfig.Dash.Duration + Cfg.DashEndGrace, function()
		if states[player] ~= state or state.DashToken ~= token then
			return
		end

		local currentCharacter, currentRoot = getAlive(player)

		if currentCharacter == character and currentRoot then
			endDash(player, state, currentCharacter, currentRoot)
		else
			state.DashActive = false
		end
	end)

	broadcast(player, character, root, Action.DashStart, flat.Unit)
end

local function handleDashEnd(player, state)
	local character, root = getAlive(player)

	if character and character == state.Character then
		endDash(player, state, character, root)
	end
end

--------------------------------------------------
-- LANDING
--------------------------------------------------

local function handleLand(player, state, now)
	if state.PendingLand then
		log("Land rejected: another landing still pending")
		return
	end

	if now - state.LastLandAt < Cfg.LandMinInterval then
		log("Land rejected: too soon after last landing")
		return
	end

	-- The server must have seen the player leave the ground.
	if not state.AirborneSinceLand then
		log("Land rejected: server never saw this player airborne")
		return
	end

	state.PendingLand = true

	task.spawn(function()
		local function finish(reason)
			state.PendingLand = false

			if reason then
				log("Land rejected:", reason)
			end
		end

		-- Wait for the server to see the player reach the ground.
		local deadline = os.clock() + Cfg.LandMaxWait
		local grounded = false

		while os.clock() < deadline do
			task.wait(Cfg.LandPollInterval)

			if states[player] ~= state then
				return finish()
			end

			local character, root, humanoid = getAlive(player)

			if not character or character ~= state.Character then
				return finish("character changed while waiting to land")
			end

			if isGrounded(state, root, humanoid) then
				grounded = true
				break
			end
		end

		if not grounded then
			return finish("never grounded within " .. Cfg.LandMaxWait .. "s")
		end

		-- Let the final position settle before measuring.
		task.wait(Cfg.LandSettleDelay)

		if states[player] ~= state then
			return finish()
		end

		local character, root = getAlive(player)

		if not character or character ~= state.Character then
			return finish("character changed while settling")
		end

		-- The client's claimed landing type is never used. The server
		-- measures the fall itself and classifies it.
		local drop = math.max(
			(state.AirPeakY or root.Position.Y) - root.Position.Y,
			0
		)

		local landingType = LandingClassifier.Classify(drop)

		state.LastLandAt = os.clock()
		state.AirborneSinceLand = false
		state.AirPeakY = root.Position.Y
		state.PendingLand = false

		log("Land measured: drop =", drop, "->", landingType)

		broadcast(player, character, root, Action.Land, landingType)
	end)
end


--------------------------------------------------
-- JUMP CHARGE / TAKEOFF VFX
--------------------------------------------------

local function handleJumpHoldStart(player, state)
	local character, root, humanoid = getAlive(player)
	if not character or character ~= state.Character then
		return
	end
	if state.JumpChargeActive or state.DashActive then
		return
	end
	if not isGrounded(state, root, humanoid) then
		return
	end

	state.JumpChargeActive = true
	state.JumpChargeStartedAt = Workspace:GetServerTimeNow()
	broadcast(player, character, root, Action.JumpHoldStart, state.JumpChargeStartedAt)
end

local function handleJumpHoldCancel(player, state)
	if not state.JumpChargeActive then
		return
	end
	local character, root = getAlive(player)
	state.JumpChargeActive = false
	state.JumpChargeStartedAt = 0
	if character and root then
		broadcast(player, character, root, Action.JumpHoldCancel)
	end
end

local function handleJumpTakeoff(player, state, payload, now)
	local character, root = getAlive(player)

	-- The hold-start message can be lost or rate limited. The takeoff
	-- must still be paid for and ticketed in that case, otherwise an
	-- honest player would be flagged for a jump they could not pay for.
	local hadCharge = state.JumpChargeActive
	local chargeStartedAt = state.JumpChargeStartedAt

	state.JumpChargeActive = false
	state.JumpChargeStartedAt = 0

	if not character or character ~= state.Character then
		return
	end

	local clientAlpha = typeof(payload) == "number" and payload or 0
	if clientAlpha ~= clientAlpha then
		clientAlpha = 0
	end
	clientAlpha = math.clamp(clientAlpha, 0, 1)

	--------------------------------------------------
	-- CHARGE THE SERVER BELIEVES
	--------------------------------------------------

	local validatedAlpha = clientAlpha
	local costAlpha = clientAlpha

	if hadCharge then
		local serverAlpha = math.clamp(
			(Workspace:GetServerTimeNow() - chargeStartedAt)
				/ math.max(MovementConfig.Jump.ChargeTime, 0.01),
			0,
			1
		)

		-- Never trust more charge than the client claims it accumulated,
		-- with a small allowance for network latency.
		validatedAlpha = math.min(clientAlpha, math.min(1, serverAlpha + 0.2))

		-- A client that under-reports its charge still pays for the time
		-- the server saw it hold (minus the latency allowance).
		costAlpha = math.clamp(math.max(validatedAlpha, serverAlpha - 0.2), 0, 1)
	end

	--------------------------------------------------
	-- PAY (stamina cost 2-20 by charge) + MOVEMENT TICKET
	--------------------------------------------------
	-- The jump has already happened on the client. If it cannot be
	-- paid for (no stamina, stunned, ...) no ticket is issued and the
	-- movement verifier will treat the jump as unpaid.

	local paid, reason = JumpAuthorizationService:Authorize(player, costAlpha, now)

	if not paid then
		log("JumpTakeoff not paid:", reason)
	end

	--------------------------------------------------
	-- COSMETIC RELAY
	--------------------------------------------------

	if hadCharge and root then
		broadcast(player, character, root, Action.JumpTakeoff, validatedAlpha)
	end
end

--------------------------------------------------
-- REQUESTS
--------------------------------------------------

local function onRequest(player, action, payload)
	if typeof(action) ~= "string" then
		return
	end

	log("received", action, "from", player.Name)

	local state = states[player]

	if not state then
		log("rejected: no state for", player.Name)
		return
	end

	local now = os.clock()

	if not consumeBudget(state, now) then
		log("rejected: rate limit")
		return
	end

	if action == Action.DashStart then
		handleDashStart(player, state, payload, now)

	elseif action == Action.DashEnd then
		handleDashEnd(player, state)

	elseif action == Action.Land then
		handleLand(player, state, now)

	elseif action == Action.JumpHoldStart then
		handleJumpHoldStart(player, state)

	elseif action == Action.JumpHoldCancel then
		handleJumpHoldCancel(player, state)

	elseif action == Action.JumpTakeoff then
		handleJumpTakeoff(player, state, payload, now)
	end
end

--------------------------------------------------
-- LIFECYCLE
--------------------------------------------------

local function bindPlayer(player)
	states[player] = newState(player.Character)

	player.CharacterAdded:Connect(function(character)
		states[player] = newState(character)
	end)

	player.CharacterRemoving:Connect(function()
		-- PlayerRemoving may already have cleared this player.
		if states[player] then
			states[player] = newState(nil)
		end
	end)
end

function MovementVFXService:Start()
	if self.Started then
		return
	end

	self.Started = true

	log("started; remote =", event:GetFullName())

	event.OnServerEvent:Connect(onRequest)

	Players.PlayerAdded:Connect(bindPlayer)

	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

return MovementVFXService
