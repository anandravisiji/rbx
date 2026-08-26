-- CombatTestDummy.server.lua
-- ServerScriptService

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local ServerScriptService = game:GetService("ServerScriptService")

--------------------------------------------------
-- TEMPLATE
--------------------------------------------------
local BlockService =
	require(
		ServerScriptService
		.Combat
		.Modules
		.BlockService
	)

local DummyTemplate =
	ServerStorage:WaitForChild("DummyTemplate")

--------------------------------------------------
-- CONFIG
--------------------------------------------------

local CONFIG = {

	--------------------------------------------------
	-- MOVEMENT
	--------------------------------------------------

	MoveSpeed = 6,
	MoveDistance = 12,
	MoveDirection = 1,

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	BlockDuration = 5,

	--------------------------------------------------
	-- ATTACK
	--------------------------------------------------

	AttackCount = 10,
	AttackInterval = 0.1,

	HitboxSize = Vector3.new(5, 5, 5),
	HitboxDuration = 0.1,

	Damage = 1,
	StunDuration = 0.2,

	--------------------------------------------------
	-- REVIVE
	--------------------------------------------------

	ReviveDelay = 2,

}

--------------------------------------------------
-- CURRENT DUMMY
--------------------------------------------------

local dummy = nil
local humanoid = nil
local root = nil

--------------------------------------------------
-- STATE
--------------------------------------------------

local Blocking = false
local Attacking = false
local Alive = false

local StartPosition = nil

--------------------------------------------------
-- CONNECTIONS
--------------------------------------------------

local movementConnection = nil
local deathConnection = nil

--------------------------------------------------
-- STUN VERSIONS
--------------------------------------------------

local stunVersions = {}

--------------------------------------------------
-- CLEANUP
--------------------------------------------------

local function DisconnectConnections()

	if movementConnection then

		movementConnection:Disconnect()
		movementConnection = nil

	end

	if deathConnection then

		deathConnection:Disconnect()
		deathConnection = nil

	end

end

--------------------------------------------------
-- GET NEAREST PLAYER
--------------------------------------------------

local function GetNearestPlayer()

	if not root then
		return nil
	end

	local nearestCharacter = nil
	local nearestDistance = math.huge

	for _, player in Players:GetPlayers() do

		local character =
			player.Character

		if character then

			local playerHumanoid =
				character:FindFirstChildOfClass("Humanoid")

			local playerRoot =
				character:FindFirstChild("HumanoidRootPart")

			if playerHumanoid
				and playerRoot
				and playerHumanoid.Health > 0 then

				local distance =
					(root.Position - playerRoot.Position).Magnitude

				if distance < nearestDistance then

					nearestDistance = distance
					nearestCharacter = character

				end

			end

		end

	end

	return nearestCharacter

end

--------------------------------------------------
-- FACE PLAYER
--------------------------------------------------

local function FacePlayer(character)

	if not root or not character then
		return
	end

	local targetRoot =
		character:FindFirstChild("HumanoidRootPart")

	if not targetRoot then
		return
	end

	local targetPosition =
		Vector3.new(
			targetRoot.Position.X,
			root.Position.Y,
			targetRoot.Position.Z
		)

	root.CFrame =
		CFrame.lookAt(
			root.Position,
			targetPosition
		)

end

--------------------------------------------------
-- APPLY STUN
--------------------------------------------------

local function ApplyStun(character, duration)

	if not character then
		return
	end

	local targetHumanoid =
		character:FindFirstChildOfClass("Humanoid")

	if not targetHumanoid then
		return
	end

	if targetHumanoid.Health <= 0 then
		return
	end

	local version =
		(stunVersions[character] or 0) + 1

	stunVersions[character] = version

	character:SetAttribute(
		"Stunned",
		true
	)

	task.delay(duration, function()

		if not character.Parent then

			stunVersions[character] = nil
			return

		end

		if stunVersions[character] ~= version then
			return
		end

		local currentHumanoid =
			character:FindFirstChildOfClass("Humanoid")

		if not currentHumanoid then

			stunVersions[character] = nil
			return

		end

		if currentHumanoid.Health <= 0 then

			stunVersions[character] = nil
			return

		end

		character:SetAttribute(
			"Stunned",
			false
		)

		stunVersions[character] = nil

	end)

end

--------------------------------------------------
-- SPAWN HITBOX
--------------------------------------------------

local function SpawnHitbox()

	if not Alive or not root then
		return
	end

	--------------------------------------------------
	-- FIND TARGET
	--------------------------------------------------

	local target = GetNearestPlayer()

	if not target then
		return
	end

	local targetRoot =
		target:FindFirstChild("HumanoidRootPart")

	if not targetRoot then
		return
	end

	--------------------------------------------------
	-- AIM AT TARGET
	--------------------------------------------------

	FacePlayer(target)

	--------------------------------------------------
	-- CREATE HITBOX
	--------------------------------------------------

	local hitbox = Instance.new("Part")

	hitbox.Name = "DummyTestHitbox"
	hitbox.Size = CONFIG.HitboxSize
	hitbox.CFrame =
		root.CFrame * CFrame.new(0, 0, -4)

	hitbox.Anchored = true
	hitbox.CanCollide = false
	hitbox.CanTouch = false
	hitbox.CanQuery = true

	-- Visual only
	hitbox.Transparency = 0.5
	hitbox.Material = Enum.Material.ForceField

	hitbox.Parent = workspace

	--------------------------------------------------
	-- OVERLAP SETTINGS
	--------------------------------------------------

	local overlapParams = OverlapParams.new()

	overlapParams.FilterType =
		Enum.RaycastFilterType.Exclude

	overlapParams.FilterDescendantsInstances = {
		dummy,
		hitbox
	}

	--------------------------------------------------
	-- PREVENT MULTIPLE HITS
	--------------------------------------------------

	local alreadyHit = {}

	--------------------------------------------------
	-- ACTIVE WINDOW
	--------------------------------------------------

	local startTime = os.clock()

	while
		Alive
		and os.clock() - startTime < CONFIG.HitboxDuration
	do

		local parts =
			workspace:GetPartBoundsInBox(
				hitbox.CFrame,
				hitbox.Size,
				overlapParams
			)

		for _, part in parts do

			local character =
				part:FindFirstAncestorOfClass("Model")

			if not character then
				continue
			end

			if alreadyHit[character] then
				continue
			end

			local player =
				Players:GetPlayerFromCharacter(character)

			if not player then
				continue
			end

			local humanoid =
				character:FindFirstChildOfClass("Humanoid")

			if not humanoid then
				continue
			end

			if humanoid.Health <= 0 then
				continue
			end

			--------------------------------------------------
			-- REGISTER HIT
			--------------------------------------------------

			alreadyHit[character] = true

			--------------------------------------------------
			-- BLOCK CHECK
			--------------------------------------------------

			if character:GetAttribute("Blocking") then

				continue
			end

			--------------------------------------------------
			-- DAMAGE
			--------------------------------------------------

			humanoid:TakeDamage(
				CONFIG.Damage
			)

			--------------------------------------------------
			-- STUN
			--------------------------------------------------

			ApplyStun(
				character,
				CONFIG.StunDuration
			)

		end

		RunService.Heartbeat:Wait()

	end

	--------------------------------------------------
	-- REMOVE HITBOX
	--------------------------------------------------

	hitbox:Destroy()

end

--------------------------------------------------
-- ATTACK SEQUENCE
--------------------------------------------------

local function AttackSequence()

	if Attacking then
		return
	end

	if not Alive then
		return
	end

	Attacking = true

	--------------------------------------------------
	-- STOP BLOCK
	--------------------------------------------------

	Blocking = false

	dummy:SetAttribute(
		"Blocking",
		false
	)

	--------------------------------------------------
	-- THREE ATTACKS
	--------------------------------------------------

	for i = 1, CONFIG.AttackCount do

		if not Alive then
			break
		end

		if i > 1 then

			task.wait(
				CONFIG.AttackInterval
			)

		end

		if not Alive then
			break
		end

		SpawnHitbox()

	end

	Attacking = false

end

--------------------------------------------------
-- BLOCK SEQUENCE
--------------------------------------------------

local function BlockSequence()

	if not Alive then
		return
	end

	--------------------------------------------------
	-- START BLOCK
	--------------------------------------------------

	local started =
		BlockService:StartBlock(dummy)

	if not started then
		return
	end

	Blocking = true

	--------------------------------------------------
	-- BLOCK DURATION
	--------------------------------------------------

	local startTime =
		os.clock()

	while
		Alive
		and os.clock() - startTime
		< CONFIG.BlockDuration
	do

		RunService.Heartbeat:Wait()

	end

	--------------------------------------------------
	-- STOP BLOCK
	--------------------------------------------------

	if Blocking then

		Blocking = false

		BlockService:StopBlock(dummy)

	end

end

--------------------------------------------------
-- START MOVEMENT
--------------------------------------------------

local function StartMovement()

	if movementConnection then
		movementConnection:Disconnect()
	end

	movementConnection =
		RunService.Heartbeat:Connect(function()

			if not Alive then
				return
			end

			if not root then
				return
			end

			--------------------------------------------------
			-- ATTACKING
			--------------------------------------------------

			if Attacking then

				local target =
				GetNearestPlayer()

				if target then
					FacePlayer(target)
				end

				return

			end

			--------------------------------------------------
			-- MOVEMENT
			--------------------------------------------------

			local offset =
			root.Position - StartPosition

			if offset.X >= CONFIG.MoveDistance then

				CONFIG.MoveDirection = -1

			elseif offset.X <= -CONFIG.MoveDistance then

				CONFIG.MoveDirection = 1

			end

			root.AssemblyLinearVelocity =
			Vector3.new(
				CONFIG.MoveDirection
				* CONFIG.MoveSpeed,

				root.AssemblyLinearVelocity.Y,

				0
			)

			--------------------------------------------------
			-- FACE MOVEMENT
			--------------------------------------------------

			if not Blocking then

				local lookPosition =
				root.Position
				+ Vector3.new(
					CONFIG.MoveDirection,
					0,
					0
				)

				root.CFrame =
				CFrame.lookAt(
					root.Position,
					lookPosition
				)

			end

		end)

end

--------------------------------------------------
-- START DUMMY
--------------------------------------------------

local function SetupDummy(newDummy)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	dummy = newDummy

	humanoid =
		dummy:WaitForChild("Humanoid")

	root =
		dummy:WaitForChild("HumanoidRootPart")

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	Blocking = false
	Attacking = false
	Alive = true

	--------------------------------------------------
	-- POSITION
	--------------------------------------------------

	StartPosition =
		root.Position

	--------------------------------------------------
	-- ATTRIBUTES
	--------------------------------------------------

	dummy:SetAttribute(
		"Blocking",
		false
	)

	dummy:SetAttribute(
		"Stunned",
		false
	)

	--------------------------------------------------
	-- HUMANOID
	--------------------------------------------------

	humanoid.BreakJointsOnDeath = false

	--------------------------------------------------
	-- MOVEMENT
	--------------------------------------------------

	StartMovement()

	--------------------------------------------------
	-- DEATH
	--------------------------------------------------

	deathConnection =
		humanoid.Died:Connect(function()

			if not Alive then
				return
			end

			Alive = false

			Blocking = false
			Attacking = false

			BlockService:StopBlock(newDummy)

			dummy:SetAttribute(
				"Blocking",
				false
			)

			dummy:SetAttribute(
				"Stunned",
				false
			)

			--------------------------------------------------
			-- DISABLE MOVEMENT
			--------------------------------------------------

			if movementConnection then

				movementConnection:Disconnect()
				movementConnection = nil

			end

			--------------------------------------------------
			-- REVIVE
			--------------------------------------------------

			task.delay(
				CONFIG.ReviveDelay,
				function()

					--------------------------------------------------
					-- REMOVE OLD DUMMY
					--------------------------------------------------

					if dummy == newDummy then

						DisconnectConnections()

						if newDummy.Parent then
							newDummy:Destroy()
						end

					end

					--------------------------------------------------
					-- CREATE NEW DUMMY
					--------------------------------------------------

					local revivedDummy =
					DummyTemplate:Clone()

					revivedDummy.Name =
					"Dummy"

					revivedDummy.Parent =
					workspace

					--------------------------------------------------
					-- SETUP NEW DUMMY
					--------------------------------------------------

					SetupDummy(
						revivedDummy
					)

				end
			)

		end)

end

--------------------------------------------------
-- COMBAT LOOP
--------------------------------------------------

local function StartCombatLoop()

	task.spawn(function()

		while true do

			if Alive and dummy then

				--------------------------------------------------
				-- BLOCK
				--------------------------------------------------

				BlockSequence()

				if not Alive then
					continue
				end

				--------------------------------------------------
				-- ATTACK
				--------------------------------------------------

				AttackSequence()

				if not Alive then
					continue
				end

				--------------------------------------------------
				-- SMALL DELAY
				--------------------------------------------------

				task.wait(0.5)

			else

				task.wait(0.1)

			end

		end

	end)

end

--------------------------------------------------
-- INITIAL DUMMY
--------------------------------------------------

local initialDummy =
	workspace:WaitForChild("Dummy")

SetupDummy(
	initialDummy
)

--------------------------------------------------
-- START COMBAT
--------------------------------------------------

StartCombatLoop()