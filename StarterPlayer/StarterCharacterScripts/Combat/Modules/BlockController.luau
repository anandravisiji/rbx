-- BlockController.lua
-- StarterCharacterScripts.Combat.Modules
-- Module

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local CombatEnums =
	require(Shared:WaitForChild("CombatEnums"))

local BlockController = {}
BlockController.__index = BlockController

--------------------------------------------------
-- Constructor
--------------------------------------------------

function BlockController.new(
	characterState,
	stateMachine,
	inputController,
	config,
	combatModeController
)

	local self =
		setmetatable({}, BlockController)

	self.CharacterState = characterState
	self.StateMachine = stateMachine
	self.Input = inputController
	self.Config = config

	self.CombatMode =
		combatModeController

	--------------------------------------------------
	-- Remotes
	--------------------------------------------------

	local combatRemotes =
		ReplicatedStorage
		:WaitForChild("Remotes")
		:WaitForChild("Combat")

	self.BlockStartEvent =
		combatRemotes:WaitForChild("BlockStart")

	self.BlockEndEvent =
		combatRemotes:WaitForChild("BlockEnd")

	--------------------------------------------------
	-- State
	--------------------------------------------------

	self.Blocking = false

	return self

end

--------------------------------------------------
-- Can Block
--------------------------------------------------

function BlockController:CanBlock()

	if not self.Config.Block.Enabled then
		return false
	end

	if self.CharacterState:IsDead() then
		return false
	end

	if self.CharacterState:IsStunned() then
		return false
	end

	if self.CharacterState:IsRagdolled() then
		return false
	end

	if self.CharacterState:IsAttacking() then
		return false
	end

	return true

end

--------------------------------------------------
-- Start Block
--------------------------------------------------

function BlockController:StartBlock()

	if self.Blocking then
		return
	end

	if not self:CanBlock() then
		return
	end

	self.Blocking = true

	self.CharacterState:SetBlocking(true)

	--------------------------------------------------
	-- Activate / Refresh Combat Mode
	--
	-- Mirrors AttackController:BeginAttack(). Without
	-- this, CombatMode:IsActive() could stay false for
	-- pure blocking (no prior attack), which several
	-- animation checks rely on to know we're "in
	-- combat" (e.g. suppressing movement idle).
	--------------------------------------------------

	if self.CombatMode then

		self.CombatMode:Refresh()

	end

	self.StateMachine:SetState(
		CombatEnums.State.Block
	)

	self.BlockStartEvent:FireServer()

end

--------------------------------------------------
-- Stop Block
--------------------------------------------------

function BlockController:StopBlock()

	if not self.Blocking then
		return
	end

	self.Blocking = false

	self.CharacterState:SetBlocking(false)

	self.StateMachine:SetState(
		CombatEnums.State.Idle
	)

	self.BlockEndEvent:FireServer()

end

--------------------------------------------------
-- Update
--------------------------------------------------

function BlockController:Update()

	--------------------------------------------------
	-- Block Held
	--------------------------------------------------

	if self.Input:IsActionActive(
		CombatEnums.Action.Block
		) then

		if not self.Blocking then
			self:StartBlock()
		end

	else

		if self.Blocking then
			self:StopBlock()
		end

	end

	--------------------------------------------------
	-- Safety
	--------------------------------------------------

	if self.Blocking then

		if not self:CanBlock() then
			self:StopBlock()
		end

	end

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function BlockController:Destroy()

	self:StopBlock()

	self.CharacterState = nil
	self.StateMachine = nil
	self.Input = nil
	self.Config = nil
	self.CombatMode = nil

	self.BlockStartEvent = nil
	self.BlockEndEvent = nil

end

return BlockController