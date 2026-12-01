
-- NPCState.lua
-- ServerScriptService.NPC.Modules
-- ModuleScript

--------------------------------------------------
-- STATE
--------------------------------------------------

local NPCState = {}
NPCState.__index = NPCState

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function NPCState.new(
	npcModel,
	config
)

	assert(
		npcModel,
		"NPCState requires NPC model"
	)

	assert(
		npcModel:IsA("Model"),
		"NPCState requires a Model"
	)

	local humanoid =
		npcModel:FindFirstChildOfClass("Humanoid")

	local root =
		npcModel:FindFirstChild("HumanoidRootPart")

	assert(
		humanoid,
		"NPCState requires Humanoid"
	)

	assert(
		root,
		"NPCState requires HumanoidRootPart"
	)

	config =
		config or {}

	local self =
		setmetatable(
			{},
			NPCState
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.Model =
		npcModel

	self.Humanoid =
		humanoid

	self.RootPart =
		root

	--------------------------------------------------
	-- POSITION
	--------------------------------------------------

	self.SpawnPosition =
		root.Position

	--------------------------------------------------
	-- CONFIGURATION
	--------------------------------------------------

	self.DetectionRadius =
		config.DetectionRadius or 40

	self.FieldOfView =
		config.FieldOfView or 120

	self.HomeRadius =
		config.HomeRadius or 25

	self.AttackRange =
		config.AttackRange or 5

	--------------------------------------------------
	-- TARGET
	--------------------------------------------------

	self.Target =
		nil

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Alive =
		humanoid.Health > 0

	self.Stunned =
		false

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- STATUS
--------------------------------------------------

function NPCState:IsAlive()

	return self.Alive
		and not self.Destroyed
		and self.Humanoid
		and self.Humanoid.Health > 0

end

--------------------------------------------------
-- TARGET
--------------------------------------------------

function NPCState:SetTarget(
	target
)

	self.Target =
		target

end

function NPCState:GetTarget()

	return self.Target

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function NPCState:Destroy()

	if self.Destroyed then
		return
	end

	self.Target =
		nil

	self.Model =
		nil

	self.Humanoid =
		nil

	self.RootPart =
		nil

	self.Destroyed =
		true

end

return NPCState