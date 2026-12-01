-- MovementVFXClient.client.lua
-- StarterPlayer.StarterPlayerScripts
-- LocalScript
--
-- Plays dash / landing / footstep VFX on OTHER players' characters.
-- (The CharacterController LocalScript only ever runs for the local
-- player's own character, which is why these effects were invisible
-- to everyone else.)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CharacterVFX = Shared:WaitForChild("CharacterVFX")

local Protocol = require(Shared:WaitForChild("MovementVFXProtocol"))
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local LandingClassifier = require(Shared:WaitForChild("LandingClassifier"))

local DashVFXController = require(CharacterVFX:WaitForChild("DashVFXController"))
local LandingVFXController = require(CharacterVFX:WaitForChild("LandingVFXController"))
local MovementVFXController = require(CharacterVFX:WaitForChild("MovementVFXController"))
local JumpVFXController = require(CharacterVFX:WaitForChild("JumpVFXController"))
local AirTrailsVFXController = require(CharacterVFX:WaitForChild("AirTrailsVFXController"))

local event = ReplicatedStorage
	:WaitForChild("Remotes")
	:WaitForChild(Protocol.RemoteName)

local Action = Protocol.Action
local Cfg = Protocol.Client
local localPlayer = Players.LocalPlayer

local SPRINT_THRESHOLD =
	(MovementConfig.Base.WalkSpeed + MovementConfig.Sprint.Speed) / 2

local records = {} -- [Model] = record

local function log(...)
	if Protocol.Debug then
		print("[MovementVFX][CLIENT-RECV]", ...)
	end
end

log("receiver script running for", localPlayer.Name)

--------------------------------------------------
-- RECORDS (one set of VFX controllers per remote character)
--------------------------------------------------

local function destroyRecord(character)
	local record = records[character]

	if not record then
		return
	end

	records[character] = nil

	record.Dash:Destroy()
	record.Landing:Destroy()
	record.Jump:Destroy()
	record.AirTrails:Destroy()

	if record.Movement then
		record.Movement:Destroy()
	end

	for _, connection in record.Connections do
		connection:Disconnect()
	end

	if record.MarkerTracks then
		for _, entry in record.MarkerTracks do
			for _, connection in entry.Connections do
				connection:Disconnect()
			end
		end
	end
end

local function getRecord(character)
	if typeof(character) ~= "Instance" or not character:IsA("Model") then
		log("no record: character arg is", typeof(character),
			"(not streamed in / nil on this client?)")
		return nil
	end

	if character == localPlayer.Character then
		log("no record: event is about my own character")
		return nil
	end

	local existing = records[character]

	if existing then
		return existing
	end

	if not character:IsDescendantOf(workspace) then
		log("no record: character not in workspace")
		return nil
	end

	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	if not root or not humanoid then
		log("no record: missing root/humanoid on", character.Name)
		return nil
	end

	log("creating VFX record for", character.Name)

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true

	local dash = DashVFXController.new(character)
	dash:Initialize()

	local record = {
		Character = character,
		Root = root,
		Humanoid = humanoid,
		RayParams = params,

		Dash = dash,
		-- LandingVFXController only reads `.Character` from its state object.
		Landing = LandingVFXController.new({ Character = character }),
		Jump = JumpVFXController.new(character),
		AirTrails = AirTrailsVFXController.new(character),
		AirTrailsActive = false,
		Movement = nil,

		DashActive = false,
		DashToken = 0,

		LastPosition = nil,
		Stride = 0,
		NextFoot = "LeftFoot",

		Connections = {},
	}

	records[character] = record

	table.insert(
		record.Connections,
		character.AncestryChanged:Connect(function(_, parent)
			if not parent then
				destroyRecord(character)
			end
		end)
	)

	-- MovementVFXController yields on WaitForChild, so build it off-thread.
	task.spawn(function()
		local ok, controller = pcall(MovementVFXController.new, character)

		if not ok then
			warn("[MovementVFXClient] Footstep VFX unavailable:", controller)
			return
		end

		if records[character] ~= record then
			controller:Destroy()
			return
		end

		-- Humanoid.FloorMaterial is not reliable on non-owned characters;
		-- grounding is checked with a raycast below instead.
		controller.SkipFloorCheck = true
		record.Movement = controller
	end)

	return record
end

--------------------------------------------------
-- DASH
--------------------------------------------------

local function stopDash(record)
	record.DashActive = false
	record.DashToken += 1
	record.Dash:Stop()
end

local function onDashStart(character, direction)
	if typeof(direction) ~= "Vector3" then
		return
	end

	local record = getRecord(character)

	if not record then
		return
	end

	stopDash(record) -- Start() refuses to run while still Active

	record.DashActive = true
	local token = record.DashToken

	record.Dash:SetDashDirection(direction)
	record.Dash:Start()

	task.delay(
		MovementConfig.Dash.Duration + Cfg.DashFailsafeGrace,
		function()
			if records[character] == record
				and record.DashToken == token
				and record.DashActive
			then
				stopDash(record)
			end
		end
	)
end

local function onDashEnd(character)
	local record = records[character]

	if record then
		stopDash(record)
	end
end

--------------------------------------------------
-- LANDING
--------------------------------------------------

local function onLand(character, landingType)
	local record = getRecord(character)

	if not record then
		return
	end

	if landingType == LandingClassifier.Type.Heroic then
		record.Landing:PlayHeroicLanding()

	elseif landingType == LandingClassifier.Type.High then
		record.Landing:PlayHeavyLanding()

	else
		record.Landing:PlayNormalLanding()
	end
end

--------------------------------------------------
-- JUMP VFX
--------------------------------------------------

local function onJumpHoldStart(character, serverStartTime)
	local record = getRecord(character)
	if record then
		record.Jump:CancelCharge()
		record.Jump:StartCharge(serverStartTime)
	end
end

local function onJumpHoldCancel(character)
	local record = records[character]
	if record then
		record.Jump:CancelCharge()
	end
end

local function onJumpTakeoff(character, chargeAlpha)
	local record = getRecord(character)
	if record then
		record.Jump:ReleaseCharge(chargeAlpha)
	end
end

--------------------------------------------------
-- FOOTSTEPS (distance-driven, no network traffic)
--------------------------------------------------

local function isGrounded(record)
	local root = record.Root
	local reach = record.Humanoid.HipHeight + root.Size.Y / 2 + 1.5

	return workspace:Raycast(
		root.Position,
		Vector3.new(0, -reach, 0),
		record.RayParams
	) ~= nil
end

local function isAirborneForTrails(record)
	local root = record.Root
	local reach = record.Humanoid.HipHeight + root.Size.Y / 2 + 0.15
	return workspace:Raycast(
		root.Position,
		Vector3.new(0, -reach, 0),
		record.RayParams
	) == nil
end

-- Remote characters' positions arrive in network-sized steps, so speed is
-- measured over a short window instead of frame-to-frame (a frame with no
-- new position would read as "standing still" and reset the stride).
local SAMPLE_WINDOW = 0.1
local MARKER_FALLBACK_AFTER = 0.75

local function dbg(record, ...)
	if not Protocol.NPCDebug or not record.IsNPC then
		return
	end

	local now = os.clock()

	if now - (record.LastDbg or 0) < 1 then
		return
	end

	record.LastDbg = now
	print("[MovementVFX][NPC]", record.Character.Name, ...)
end

local function updateFootsteps(record, deltaTime, cameraPosition)
	local movement = record.Movement
	local root = record.Root

	if not movement then
		dbg(record, "no Movement controller yet (feet not found / still building)")
		return
	end

	if not root.Parent or record.DashActive then
		record.LastPosition = nil
		record.Stride = 0
		record.Accum = 0
		return
	end

	record.Accum = (record.Accum or 0) + deltaTime

	if record.Accum < SAMPLE_WINDOW then
		return
	end

	local window = record.Accum
	record.Accum = 0

	local position = root.Position
	local last = record.LastPosition
	record.LastPosition = position

	if not last then
		return
	end

	if cameraPosition
		and (cameraPosition - position).Magnitude > Cfg.FootstepMaxDistance
	then
		dbg(record, "too far from camera")
		return
	end

	local delta = Vector3.new(position.X - last.X, 0, position.Z - last.Z)
	local travelled = delta.Magnitude
	local speed = travelled / window

	dbg(record, "speed =", math.round(speed * 10) / 10, "stride =", math.round(record.Stride * 10) / 10)

	if speed < Cfg.MinFootstepSpeed or speed > Cfg.MaxFootstepSpeed then
		record.Stride = 0
		return
	end

	local movementType = speed >= SPRINT_THRESHOLD and "Sprint" or "Walk"
	record.LastSpeed = speed

	-- The walk animation's own foot markers are driving the dust; the
	-- distance-based steps are only a fallback for rigs without markers.
	if os.clock() - (record.LastMarkerAt or -math.huge) < MARKER_FALLBACK_AFTER then
		record.Stride = 0
		return
	end

	record.Stride += travelled

	if record.Stride < Cfg.StepDistance[movementType] then
		return
	end

	record.Stride -= Cfg.StepDistance[movementType]

	if not isGrounded(record) then
		dbg(record, "step skipped: raycast found no ground")
		record.Stride = 0
		return
	end

	record.NextFoot = record.NextFoot == "LeftFoot" and "RightFoot" or "LeftFoot"
	dbg(record, "EMIT", movementType, record.NextFoot)
	movement:EmitFootstep(record.NextFoot, movementType)
end

RunService.Heartbeat:Connect(function(deltaTime)
	local camera = workspace.CurrentCamera
	local cameraPosition = camera and camera.CFrame.Position

	for _, record in records do
		updateFootsteps(record, deltaTime, cameraPosition)

		if record.Humanoid.Health <= 0 and record.Jump.Active then
			record.Jump:CancelCharge()
		end

		-- Other players' airborne trails are inferred locally from their
		-- replicated position and grounding raycast; no per-frame remote is needed.
		local airborne = record.Humanoid.Health > 0 and isAirborneForTrails(record)
		if airborne and not record.AirTrailsActive then
			record.AirTrailsActive = true
			record.AirTrails:Start()
		elseif not airborne and record.AirTrailsActive then
			record.AirTrailsActive = false
			record.AirTrails:Stop()
		end

		if record.Jump.Active then
			local chargeClock = record.Jump.ChargeUsesServerTime
				and workspace:GetServerTimeNow()
				or os.clock()
			local alpha = math.clamp(
				(chargeClock - record.Jump.ChargeStartedAt) / math.max(record.Jump.ChargeDuration, 0.01),
				0,
				1
			)
			record.Jump:UpdateCharge(alpha, deltaTime)
		end
	end
end)

--------------------------------------------------
-- NETWORK
--------------------------------------------------

event.OnClientEvent:Connect(function(action, character, payload)
	if typeof(action) ~= "string" then
		return
	end

	log("got", action, "for", typeof(character) == "Instance"
		and character.Name or tostring(character), payload)

	if action == Action.DashStart then
		onDashStart(character, payload)

	elseif action == Action.DashEnd then
		onDashEnd(character)

	elseif action == Action.Land then
		onLand(character, payload)

	elseif action == Action.JumpHoldStart then
		onJumpHoldStart(character, payload)

	elseif action == Action.JumpHoldCancel then
		onJumpHoldCancel(character)

	elseif action == Action.JumpTakeoff then
		onJumpTakeoff(character, payload)
	end
end)

-- Drop the local player's own record if one ever got created (respawn edge cases).
localPlayer.CharacterAdded:Connect(function(character)
	destroyRecord(character)
end)

--------------------------------------------------
-- EAGER SETUP
--
-- Footsteps run off the record, so every other player's
-- character needs one as soon as it exists, not only after
-- their first dash or landing.
--------------------------------------------------

local function prepareCharacter(character)
	if not character:WaitForChild("HumanoidRootPart", 10)
		or not character:WaitForChild("Humanoid", 10)
	then
		return
	end

	-- CharacterAdded can fire before the character is parented to workspace.
	local deadline = os.clock() + 10

	while not character:IsDescendantOf(workspace) do
		if os.clock() > deadline then
			return
		end

		task.wait(0.1)
	end

	getRecord(character)
end

local function trackPlayer(player)
	if player == localPlayer then
		return
	end

	player.CharacterAdded:Connect(function(character)
		task.spawn(prepareCharacter, character)
	end)

	if player.Character then
		task.spawn(prepareCharacter, player.Character)
	end
end

Players.PlayerAdded:Connect(trackPlayer)

for _, player in Players:GetPlayers() do
	trackPlayer(player)
end

--------------------------------------------------
-- NPCs
--
-- NPCs are not Players, so they are discovered through a
-- CollectionService tag set by the server. They get the same
-- distance-driven footstep dust as other players' characters.
--------------------------------------------------

local FOOT_MARKERS = {
	LeftFootStep = "LeftFoot",
	RightFootStep = "RightFoot",
}

-- Connects the NPC walk animation's foot markers (the same ones the
-- player's AnimationController uses) so dust lands exactly on each step.
local function hookTrackMarkers(record, track)
	local animation = track.Animation
	local key = animation and animation.AnimationId or tostring(track)

	local existing = record.MarkerTracks[key]

	if existing then
		if existing.Track == track then
			return
		end

		for _, connection in existing.Connections do
			connection:Disconnect()
		end
	end

	local entry = { Track = track, Connections = {} }
	record.MarkerTracks[key] = entry

	for markerName, footName in FOOT_MARKERS do
		local ok, signal = pcall(function()
			return track:GetMarkerReachedSignal(markerName)
		end)

		if ok and signal then
			table.insert(entry.Connections, signal:Connect(function()
				local movement = record.Movement

				if not movement or not track.IsPlaying or not record.Root.Parent then
					return
				end

				record.LastMarkerAt = os.clock()

				if not isGrounded(record) then
					return
				end

				local movementType = (record.LastSpeed or 0) >= SPRINT_THRESHOLD
					and "Sprint" or "Walk"

				dbg(record, "MARKER", markerName, movementType)
				movement:EmitFootstep(footName, movementType)
			end))
		end
	end
end

local function hookNPCAnimations(record)
	local animator = record.Humanoid:WaitForChild("Animator", 10)

	if not animator or records[record.Character] ~= record then
		return
	end

	local function onTrack(track)
		pcall(hookTrackMarkers, record, track)
	end

	table.insert(record.Connections, animator.AnimationPlayed:Connect(onTrack))

	for _, track in animator:GetPlayingAnimationTracks() do
		onTrack(track)
	end

	record.MarkerHooked = true
end

local function trackNPC(model)
	if not model:IsA("Model") then
		return
	end

	task.spawn(function()
		prepareCharacter(model)

		if not records[model] then
			warn("[MovementVFXClient] No footstep record for NPC", model:GetFullName(),
				"(needs HumanoidRootPart + Humanoid inside workspace)")
		else
			local record = records[model]
			record.IsNPC = true
			record.MarkerTracks = {}
			task.spawn(hookNPCAnimations, record)

			if Protocol.NPCDebug then
				print("[MovementVFX][NPC] tracking", model.Name)
			end
		end
	end)
end

CollectionService:GetInstanceAddedSignal(Protocol.NPCTag):Connect(trackNPC)

for _, model in CollectionService:GetTagged(Protocol.NPCTag) do
	trackNPC(model)
end
