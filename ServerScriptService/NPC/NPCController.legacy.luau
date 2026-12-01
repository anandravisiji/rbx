
-- NPCController.server.lua
-- ServerScriptService.NPC
-- Script

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local ServerStorage =
	game:GetService("ServerStorage")

local RunService =
	game:GetService("RunService")

local CollectionService =
	game:GetService("CollectionService")

local MovementVFXProtocol = require(
	game:GetService("ReplicatedStorage")
		:WaitForChild("Shared")
		:WaitForChild("MovementVFXProtocol")
)

--------------------------------------------------
-- REFERENCES
--------------------------------------------------

local NPCFolder =
	script.Parent

local Modules =
	NPCFolder:WaitForChild("Modules")

local NPCState =
	require(
		Modules:WaitForChild("NPCState")
	)

local NPCStateMachine =
	require(
		Modules:WaitForChild("NPCStateMachine")
	)

local NPCRegistry = require(
	Modules:WaitForChild("NPCRegistry")
)

local NPCBrain =
	require(
		Modules:WaitForChild("NPCBrain")
	)

local NPCImpactController =
	require(
		Modules:WaitForChild("NPCImpactController")
	)

local NPCMovementController =
	require(
		Modules:WaitForChild("NPCMovementController")
	)

local NPCCombatController =
	require(
		Modules:WaitForChild("NPCCombatController")
	)

local NPCBlockController =
	require(
		Modules:WaitForChild("NPCBlockController")
	)

local NPCAnimationController =
	require(
		Modules:WaitForChild("NPCAnimationController")
	)

local DummyTemplate =
	ServerStorage:WaitForChild("DummyTemplate")

local CombatModules =
	game:GetService("ServerScriptService")
	:WaitForChild("Combat")
	:WaitForChild("Modules")

local BlockEnduranceService = require(
	CombatModules:WaitForChild("BlockEnduranceService")
)

--------------------------------------------------
-- CONFIGURATION
--------------------------------------------------

local NPCConfig = {

	DetectionRadius = 40,

	FieldOfView = 120,

	HomeRadius = 25,

	AttackRange = 5,

	WalkSpeed = 8,

}

--------------------------------------------------
-- CURRENT NPC
--------------------------------------------------

local npc = nil
local state = nil
local stateMachine = nil
local brain = nil
local movementController = nil
local combatController = nil
local blockController = nil
local impactController = nil
local animationController = nil

--------------------------------------------------
-- DEBUG
--------------------------------------------------

local previousTarget = nil
local previousState = nil
--------------------------------------------------
-- SPAWN NPC
--------------------------------------------------

local function SpawnNPC()

	npc =
		DummyTemplate:Clone()

	npc.Name =
		"FruitNPC"

	npc.Parent =
		workspace

	-- Lets every client play footstep dust on this NPC.
	CollectionService:AddTag(
		npc,
		MovementVFXProtocol.NPCTag
	)

	BlockEnduranceService:Initialize(npc)
	
	npc.Humanoid.WalkSpeed =
		NPCConfig.WalkSpeed

	--------------------------------------------------
	-- CREATE STATE
	--------------------------------------------------

	state =
		NPCState.new(
			npc,
			NPCConfig
		)

	--------------------------------------------------
	-- CREATE STATE MACHINE
	--------------------------------------------------

	stateMachine =
		NPCStateMachine.new(
			state
		)

	--------------------------------------------------
	-- CREATE BRAIN
	--------------------------------------------------

	brain =
		NPCBrain.new(
			state,
			stateMachine
		)

	movementController =
		NPCMovementController.new(
			state,
			stateMachine
		)
	
	combatController =
		NPCCombatController.new(
			state,
			stateMachine
		)
	
	impactController =
		NPCImpactController.new(
			state,
			stateMachine,
			combatController,
			movementController
		)
	
	blockController =
		NPCBlockController.new(
			state,
			combatController,
			impactController
		)
	
	animationController =
		NPCAnimationController.new(
			state,
			stateMachine,
			combatController,
			impactController
		)
	
	NPCRegistry:Register(npc, animationController)

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

local function Update(deltaTime)

	if not state or not brain then
		return
	end

	if not state:IsAlive() then
		return
	end
	
	--------------------------------------------------
	-- IMPACT / STUN
	--------------------------------------------------

	if impactController then
		impactController:Update()
	end

	--------------------------------------------------
	-- PAUSE NORMAL AI WHILE STUNNED
	--------------------------------------------------

	if impactController
		and impactController:IsStunned()
	then

		if blockController then
			blockController:Update(nil)
		end

		if animationController then
			animationController:Update()
		end

		return
	end
	
	--------------------------------------------------
	-- BRAIN
	--------------------------------------------------

	brain:Update()

	local currentTarget =
		state:GetTarget()

	if blockController then
		blockController:Update(currentTarget)
	end

	local currentState =
		stateMachine:GetState()

	--------------------------------------------------
	-- STATE TRANSITIONS
	--------------------------------------------------

	if currentTarget then

		local targetRoot =
			currentTarget:FindFirstChild(
				"HumanoidRootPart"
			)

		if not targetRoot then

			if animationController then
				animationController:Update()
			end

			return
		end

		local distance =
			(
				targetRoot.Position
				- state.RootPart.Position
			).Magnitude

		--------------------------------------------------
		-- CHASING
		--------------------------------------------------

		if currentState == NPCStateMachine.State.Idle then

			stateMachine:TryTransition(
				NPCStateMachine.State.Chasing
			)

		elseif currentState == NPCStateMachine.State.Chasing then

			if distance <= state.AttackRange then

				stateMachine:TryTransition(
					NPCStateMachine.State.Combat
				)

			end

			--------------------------------------------------
			-- COMBAT
			--------------------------------------------------

		elseif currentState == NPCStateMachine.State.Combat then

			if distance > state.AttackRange then

				stateMachine:TryTransition(
					NPCStateMachine.State.Chasing
				)

			end

		end

	else

		--------------------------------------------------
		-- TARGET LOST
		--------------------------------------------------

		if currentState == NPCStateMachine.State.Chasing
			or currentState == NPCStateMachine.State.Combat
		then

			stateMachine:TryTransition(
				NPCStateMachine.State.Idle
			)

		end

	end

	movementController:Update()

	--------------------------------------------------
	-- COMBAT
	--------------------------------------------------

	if stateMachine:IsState("Combat") then

		if combatController:CanAttack() then
			combatController:StartAttack()
		end

	end

	combatController:Update(deltaTime)
	
	if animationController then
		animationController:Update()
	end
	
	--------------------------------------------------
	-- DEBUG TARGET CHANGE
	--------------------------------------------------

	if currentTarget ~= previousTarget then

		previousTarget =
			currentTarget

		if currentTarget then

			local distance =
				(currentTarget.HumanoidRootPart.Position
					- state.RootPart.Position).Magnitude

		end

	end
	
	local newState =
		stateMachine:GetState()

	if newState ~= previousState then

		previousState =
			newState

	end

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

SpawnNPC()

--------------------------------------------------
-- HEARTBEAT
--------------------------------------------------

RunService.Heartbeat:Connect(
	Update
)