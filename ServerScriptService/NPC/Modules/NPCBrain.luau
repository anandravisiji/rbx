
-- NPCBrain.lua
-- ServerScriptService.NPC.Modules
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Players =
	game:GetService("Players")

--------------------------------------------------
-- BRAIN
--------------------------------------------------

local NPCBrain = {}

NPCBrain.__index =
	NPCBrain

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function NPCBrain.new(
	npcState,
	npcStateMachine
)

	assert(
		npcState,
		"NPCBrain requires NPCState"
	)

	assert(
		npcStateMachine,
		"NPCBrain requires NPCStateMachine"
	)

	local self =
		setmetatable(
			{},
			NPCBrain
		)

	self.NPCState =
		npcState

	self.NPCStateMachine =
		npcStateMachine

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- FIELD OF VIEW
--------------------------------------------------

function NPCBrain:IsInFieldOfView(
	targetRoot
)

	local root =
		self.NPCState.RootPart

	if not root or not targetRoot then
		return false
	end

	local direction =
		targetRoot.Position - root.Position

	if direction.Magnitude <= 0 then
		return true
	end

	local forward =
		root.CFrame.LookVector

	local directionUnit =
		direction.Unit

	local dotProduct =
		forward:Dot(directionUnit)

	local angle =
		math.deg(
			math.acos(
				math.clamp(
					dotProduct,
					-1,
					1
				)
			)
		)

	return angle <=
		self.NPCState.FieldOfView / 2

end

--------------------------------------------------
-- FIND TARGET
--------------------------------------------------

function NPCBrain:FindNearestTarget()

	if self.Destroyed then
		return nil
	end

	if not self.NPCState:IsAlive() then
		return nil
	end

	local root =
		self.NPCState.RootPart

	if not root then
		return nil
	end

	local nearestCharacter =
		nil

	local nearestDistance =
		math.huge

	for _, player in Players:GetPlayers() do

		local character =
			player.Character

		if not character then
			continue
		end

		local humanoid =
			character:FindFirstChildOfClass(
				"Humanoid"
			)

		local targetRoot =
			character:FindFirstChild(
				"HumanoidRootPart"
			)

		if not humanoid or not targetRoot then
			continue
		end

		if humanoid.Health <= 0 then
			continue
		end

		local distance =
			(targetRoot.Position - root.Position).Magnitude

		if distance >
			self.NPCState.DetectionRadius
		then
			continue
		end

		if not self:IsInFieldOfView(targetRoot) then
			continue
		end

		if distance < nearestDistance then

			nearestDistance =
				distance

			nearestCharacter =
				character

		end

	end

	return nearestCharacter

end

--------------------------------------------------
-- UPDATE TARGET
--------------------------------------------------

function NPCBrain:Update()

	if self.Destroyed then
		return
	end

	if not self.NPCState:IsAlive() then
		return
	end

	local target =
		self:FindNearestTarget()

	self.NPCState:SetTarget(
		target
	)

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function NPCBrain:Destroy()

	if self.Destroyed then
		return
	end

	self.NPCState =
		nil

	self.NPCStateMachine =
		nil

	self.Destroyed =
		true

end

return NPCBrain