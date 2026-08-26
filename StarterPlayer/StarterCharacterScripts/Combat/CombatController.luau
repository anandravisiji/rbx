-- CombatController.lua
-- StarterCharacterScripts.Combat
-- Module

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local CombatConfig =
	require(
		Shared:WaitForChild("CombatConfig")
	)

local CombatEnums =
	require(
		Shared:WaitForChild("CombatEnums")
	)

--------------------------------------------------
-- MODULES
--------------------------------------------------

local Modules =
	script.Parent:WaitForChild("Modules")

local WeaponController =
	require(
		Modules:WaitForChild("WeaponController")
	)

local ComboController =
	require(
		Modules:WaitForChild("ComboController")
	)

local AnimationController =
	require(
		Modules:WaitForChild("AnimationController")
	)

local DamageController =
	require(
		Modules:WaitForChild("DamageController")
	)

local HitboxController =
	require(
		Modules:WaitForChild("HitboxController")
	)

local AttackController =
	require(
		Modules:WaitForChild("AttackController")
	)

local BlockController =
	require(
		Modules:WaitForChild("BlockController")
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local CombatController = {}
CombatController.__index = CombatController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function CombatController.new(
	characterState,
	stateMachine,
	movementStateMachine,
	input,
	combatMode
)

	local self =
		setmetatable({}, CombatController)

	self.CharacterState = characterState
	self.StateMachine = stateMachine
	self.MovementStateMachine = movementStateMachine
	self.Input = input
	self.CombatMode = combatMode

	--------------------------------------------------
	-- WEAPON
	--------------------------------------------------

	self.Weapon =
		WeaponController.new(
			self.CharacterState
		)

	--------------------------------------------------
	-- COMBO
	--------------------------------------------------

	self.Combo =
		ComboController.new(
			self.CharacterState,
			self.Weapon,
			CombatConfig
		)

	--------------------------------------------------
	-- ANIMATION
	--------------------------------------------------

	self.Animation =
		AnimationController.new(
			self.CharacterState,
			self.StateMachine,
			self.MovementStateMachine,
			self.CombatMode,
			self.Weapon,
			CombatConfig
		)

	--------------------------------------------------
	-- DAMAGE
	--------------------------------------------------

	self.Damage =
		DamageController.new(
			self.CharacterState,
			self.Weapon,
			CombatConfig
		)

	--------------------------------------------------
	-- HITBOX
	--------------------------------------------------

	self.Hitbox =
		HitboxController.new(
			self.CharacterState,
			self.Damage,
			self.Weapon,
			CombatConfig
		)

	--------------------------------------------------
	-- ATTACK
	--------------------------------------------------

	self.Attack =
		AttackController.new(
			self.CharacterState,
			self.StateMachine,
			self.Input,
			self.Weapon,
			self.Combo,
			self.Animation,
			self.Hitbox,
			self.CombatMode,
			CombatConfig
		)

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	self.Block =
		BlockController.new(
			self.CharacterState,
			self.StateMachine,
			self.Input,
			CombatConfig,
			self.CombatMode
		)

	--------------------------------------------------
	-- UPDATE
	--------------------------------------------------

	self.UpdateConnection = nil

	return self

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function CombatController:Initialize()

	--------------------------------------------------
	-- INITIAL COMBAT STATE
	--------------------------------------------------

	self.StateMachine:SetState(
		CombatEnums.State.Idle
	)

	--------------------------------------------------
	-- ATTACK INPUT
	--------------------------------------------------

	self.Input:BindAction(
		CombatEnums.Action.Attack,
		Enum.UserInputType.MouseButton1
	)

	--------------------------------------------------
	-- BLOCK INPUT
	--------------------------------------------------

	self.Input:BindAction(
		CombatEnums.Action.Block,
		Enum.UserInputType.MouseButton2
	)

	--------------------------------------------------
	-- ANIMATION
	--------------------------------------------------

	self.Animation:Initialize()

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function CombatController:Update(dt)

	--------------------------------------------------
	-- COMBO
	--------------------------------------------------

	self.Combo:Update(dt)

	--------------------------------------------------
	-- ATTACK
	--------------------------------------------------

	self.Attack:Update(dt)

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	self.Block:Update()

end

--------------------------------------------------
-- START
--------------------------------------------------

function CombatController:Start()

	if self.UpdateConnection then
		return
	end

	self.UpdateConnection =
		RunService.Heartbeat:Connect(
			function(dt)

				self:Update(dt)

			end
		)

end

--------------------------------------------------
-- STOP
--------------------------------------------------

function CombatController:Stop()

	if self.UpdateConnection then

		self.UpdateConnection:Disconnect()
		self.UpdateConnection = nil

	end

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function CombatController:Destroy()

	self:Stop()

	--------------------------------------------------
	-- CONTROLLERS
	--------------------------------------------------

	if self.Attack then
		self.Attack:Destroy()
		self.Attack = nil
	end

	if self.Block then
		self.Block:Destroy()
		self.Block = nil
	end

	if self.Hitbox then
		self.Hitbox:Destroy()
		self.Hitbox = nil
	end

	if self.Damage then
		self.Damage:Destroy()
		self.Damage = nil
	end

	if self.Animation then
		self.Animation:Destroy()
		self.Animation = nil
	end

	if self.Combo then
		self.Combo:Destroy()
		self.Combo = nil
	end

	if self.Weapon then
		self.Weapon:Destroy()
		self.Weapon = nil
	end

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState = nil
	self.StateMachine = nil
	self.MovementStateMachine = nil
	self.Input = nil
	self.CombatMode = nil

end

return CombatController