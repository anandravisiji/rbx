-- MovementController.lua
-- StarterCharacterScripts.Movement
-- Module

local MovementController = {}
MovementController.__index = MovementController

--------------------------------------------------
-- Services
--------------------------------------------------

local RunService =
	game:GetService("RunService")

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

--------------------------------------------------
-- Shared
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local MovementConfig =
	require(
		Shared:WaitForChild("MovementConfig")
	)

local MovementEnums =
	require(
		Shared:WaitForChild("MovementEnums")
	)

--------------------------------------------------
-- Modules
--------------------------------------------------

local Modules =
	script.Parent:WaitForChild("Modules")

local VelocityController =
	require(
		Modules:WaitForChild("VelocityController")
	)

local RunController =
	require(
		Modules:WaitForChild("RunController")
	)

local SprintController =
	require(
		Modules:WaitForChild("SprintController")
	)

local DashController =
	require(
		Modules:WaitForChild("DashController")
	)

local AirController =
	require(
		Modules:WaitForChild("AirController")
	)

local AnimationController =
	require(
		Modules:WaitForChild("AnimationController")
	)

--------------------------------------------------
-- Constructor
--------------------------------------------------

function MovementController.new(
	characterState,
	stateMachine,
	inputController,
	stunController,
	combatMode
)

	local self =
		setmetatable(
			{},
			MovementController
		)

	--------------------------------------------------
	-- Core
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.StateMachine =
		stateMachine

	self.Input =
		inputController

	self.StunController =
		stunController

	self.CombatMode =
		combatMode

	--------------------------------------------------
	-- Controllers
	--------------------------------------------------

	self.Velocity =
		VelocityController.new(
			self.CharacterState,
			MovementConfig
		)

	self.Run =
		RunController.new(
			self.CharacterState,
			self.Input,
			MovementConfig
		)

	self.Sprint =
		SprintController.new(
			self.CharacterState,
			MovementConfig
		)

	self.Dash =
		DashController.new(
			self.CharacterState,
			self.Velocity,
			self.Sprint,
			self.Input,
			MovementConfig
		)

	self.Air =
		AirController.new(
			self.CharacterState
		)

	self.Animation =
		AnimationController.new(
			self.CharacterState,
			self.StateMachine,
			self.StunController,
			self.CombatMode
		)

	--------------------------------------------------
	-- Lifecycle
	--------------------------------------------------

	self.UpdateConnection =
		nil

	return self

end

--------------------------------------------------
-- Initialize
--------------------------------------------------

function MovementController:Initialize()

	--------------------------------------------------
	-- Remove Roblox Default Animation Controller
	--------------------------------------------------

	local character =
		self.CharacterState:GetCharacter()

	local animate =
		character:FindFirstChild("Animate")

	if animate then

		animate:Destroy()

	end

	--------------------------------------------------
	-- Initial State
	--------------------------------------------------

	self.StateMachine:SetState(
		MovementEnums.State.Idle
	)

	--------------------------------------------------
	-- Input Bindings
	--------------------------------------------------

	self.Input:BindAction(
		MovementEnums.Action.Run,
		Enum.KeyCode.LeftShift
	)

	self.Input:BindAction(
		MovementEnums.Action.Dash,
		Enum.KeyCode.F
	)

	self.Input:BindAction(
		MovementEnums.Action.Jump,
		Enum.KeyCode.Space
	)

	--------------------------------------------------
	-- Reset Movement
	--------------------------------------------------

	self.Velocity:Reset()

	--------------------------------------------------
	-- Animation
	--------------------------------------------------

	self.Animation:Initialize()

end

--------------------------------------------------
-- Update
--------------------------------------------------

function MovementController:Update(dt)

	--------------------------------------------------
	-- 1. Character State
	--------------------------------------------------

	self.CharacterState:Update()

	--------------------------------------------------
	-- 2. Air State
	--------------------------------------------------

	self.Air:Update(dt)

	--------------------------------------------------
	-- 3. Run
	--------------------------------------------------

	self.Run:Update()

	--------------------------------------------------
	-- 4. Sprint
	--------------------------------------------------

	self.Sprint:Update()

	--------------------------------------------------
	-- 5. Dash
	--------------------------------------------------

	self.Dash:Update(dt)

	--------------------------------------------------
	-- 6. Resolve Character State
	--------------------------------------------------

	self:ResolveState()

	--------------------------------------------------
	-- 6b. Enforce Animation For Resolved State
	--
	-- OnStateChanged only fires on a TRANSITION (old
	-- state ~= new state), driven by a BindableEvent.
	-- That's normally fine, but it means correctness
	-- depends on every relevant signal firing in the
	-- right order on the right frame -- and three
	-- separate animation bugs in a row have come from
	-- exactly that kind of ordering gap.
	--
	-- This makes it a non-issue for Attack/Block/Idle
	-- specifically (the states that had the "movement
	-- track never stops" bug): every single frame,
	-- directly re-assert that they're suppressed. If
	-- already correct (the common case), StopCurrent
	-- is a no-op.
	--
	-- Walk/Run/Sprint/Dash/Jump/Fall/Land are
	-- deliberately left to the existing signal-driven
	-- path (OnStateChanged / OnDirectionChanged) --
	-- that path preserves TimePosition when blending
	-- between directional variants (e.g. turning while
	-- walking), which a blunt per-frame call here
	-- would fight with and undo.
	--------------------------------------------------

	if self.Animation then

		local resolvedState =
			self.StateMachine:GetState()

		if resolvedState == MovementEnums.State.Attack
			or resolvedState == MovementEnums.State.Block
			or resolvedState == MovementEnums.State.Idle then

			self.Animation:PlayStateAnimation(
				resolvedState
			)

		end

	end

	--------------------------------------------------
	-- 7. Resolve Movement
	--------------------------------------------------

	self:UpdateMovement()

	--------------------------------------------------
	-- 8. Clear One-Frame Input
	--------------------------------------------------

	self.Input:ClearFrame()

end

--------------------------------------------------
-- Resolve State
--
-- MovementController is the single place that
-- decides the current Character State.
--
-- Controllers calculate conditions.
-- CharacterState stores conditions.
-- StateMachine stores the final State.
--------------------------------------------------

function MovementController:ResolveState()

	--------------------------------------------------
	-- DEAD
	--------------------------------------------------

	if self.CharacterState:IsDead() then

		self.StateMachine:SetState(
			MovementEnums.State.Dead
		)

		return

	end

	--------------------------------------------------
	-- STUNNED
	--------------------------------------------------

	if self.CharacterState:IsStunned() then

		self.StateMachine:SetState(
			MovementEnums.State.Stunned
		)

		return

	end

	--------------------------------------------------
	-- DASH
	--------------------------------------------------
	--
	-- Real locomotion (Dash/Jump/Fall/Land/Sprint/Run
	-- /Walk) is resolved BEFORE Attack/Block.
	--
	-- Attack/Block animations have no lower-body
	-- keyframes on purpose, so the legs are meant to
	-- keep following whatever the player is actually
	-- doing physically. If Attack/Block are checked
	-- first (and return early, like DEAD/STUNNED do),
	-- the StateMachine gets stuck on Attack/Block for
	-- the whole action and never re-evaluates Walk/
	-- Run/Sprint, so the legs freeze the moment you
	-- start moving mid-attack or mid-block.
	--
	-- (DashController already refuses to dash while
	-- attacking/blocking via CanDash(), so this
	-- reorder does not let you dash out of an attack.)
	--------------------------------------------------

	if self.CharacterState:IsDashing() then

		self.StateMachine:SetState(
			MovementEnums.State.Dash
		)

		return

	end

	--------------------------------------------------
	-- JUMP
	--------------------------------------------------

	if self.Air:IsJumping() then

		self.StateMachine:SetState(
			MovementEnums.State.Jump
		)

		return

	end

	--------------------------------------------------
	-- FALL
	--------------------------------------------------

	if self.Air:IsFalling() then

		self.StateMachine:SetState(
			MovementEnums.State.Fall
		)

		return

	end

	--------------------------------------------------
	-- LAND
	--------------------------------------------------

	if self.Air:HasLanded() then

		self.StateMachine:SetState(
			MovementEnums.State.Land
		)

		return

	end

	--------------------------------------------------
	-- SPRINT
	--------------------------------------------------

	if self.CharacterState:IsSprinting() then

		self.StateMachine:SetState(
			MovementEnums.State.Sprint
		)

		return

	end

	--------------------------------------------------
	-- RUN
	--------------------------------------------------

	if self.CharacterState:IsRunning() then

		self.StateMachine:SetState(
			MovementEnums.State.Run
		)

		return

	end

	--------------------------------------------------
	-- WALK
	--------------------------------------------------

	if self.CharacterState:IsMoving() then

		self.StateMachine:SetState(
			MovementEnums.State.Walk
		)

		return

	end

	--------------------------------------------------
	-- ATTACK
	--------------------------------------------------
	--
	-- Only reached once none of the above locomotion
	-- states apply, i.e. the player isn't physically
	-- moving. This is what lets combat idle mean
	-- "standing still and attacking/blocking" while
	-- still letting real movement take over the legs
	-- the instant the player moves.
	--------------------------------------------------

	if self.CharacterState:IsAttacking() then

		self.StateMachine:SetState(
			MovementEnums.State.Attack
		)

		return

	end

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	if self.CharacterState:IsBlocking() then

		self.StateMachine:SetState(
			MovementEnums.State.Block
		)

		return

	end

	--------------------------------------------------
	-- IDLE
	--------------------------------------------------

	self.StateMachine:SetState(
		MovementEnums.State.Idle
	)

end

--------------------------------------------------
-- Movement
--------------------------------------------------

function MovementController:UpdateMovement()

	local movementState = {

		Additive = {},

		Multiplier = {}

	}

	--------------------------------------------------
	-- DEAD / STUNNED
	--------------------------------------------------

	if self.CharacterState:IsDead()
		or self.CharacterState:IsStunned() then

		movementState.Multiplier.Stun =
			0

		self.Velocity:SetMovementState(
			movementState
		)

		self.Velocity:SetJumpPower(
			0
		)

		return

	end

	--------------------------------------------------
	-- RUN
	--------------------------------------------------

	if self.CharacterState:IsRunning() then

		movementState.Additive.Run =
			MovementConfig.Run.SpeedBonus

	end

	--------------------------------------------------
	-- SPRINT
	--------------------------------------------------

	if self.CharacterState:IsSprinting() then

		movementState.Additive.Sprint =
			MovementConfig.Sprint.SpeedBonus

	end

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	if self.CharacterState:IsBlocking() then

		movementState.Multiplier.Block =
			MovementConfig.Block.SpeedMultiplier

	end

	--------------------------------------------------
	-- ATTACK
	--------------------------------------------------

	if self.CharacterState:IsAttacking() then

		movementState.Multiplier.Attack =
			MovementConfig.Attack.SpeedMultiplier

	end

	--------------------------------------------------
	-- Apply Movement State
	--------------------------------------------------

	self.Velocity:SetMovementState(
		movementState
	)

	--------------------------------------------------
	-- Jump Power
	--------------------------------------------------

	self.Velocity:SetJumpPower(
		MovementConfig.Base.JumpPower
	)

end

--------------------------------------------------
-- Start
--------------------------------------------------

function MovementController:Start()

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
-- Stop
--------------------------------------------------

function MovementController:Stop()

	if self.UpdateConnection then

		self.UpdateConnection:Disconnect()

		self.UpdateConnection =
			nil

	end

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function MovementController:Destroy()

	self:Stop()

	--------------------------------------------------
	-- Animation
	--------------------------------------------------

	if self.Animation then

		self.Animation:Destroy()

		self.Animation =
			nil

	end

	--------------------------------------------------
	-- Dash
	--------------------------------------------------

	if self.Dash then

		self.Dash:Destroy()

		self.Dash =
			nil

	end

	--------------------------------------------------
	-- Sprint
	--------------------------------------------------

	if self.Sprint then

		self.Sprint:Destroy()

		self.Sprint =
			nil

	end

	--------------------------------------------------
	-- Run
	--------------------------------------------------

	if self.Run then

		self.Run:Destroy()

		self.Run =
			nil

	end

	--------------------------------------------------
	-- Air
	--------------------------------------------------

	if self.Air then

		self.Air:Destroy()

		self.Air =
			nil

	end

	--------------------------------------------------
	-- References
	--------------------------------------------------

	self.Velocity =
		nil

	self.CharacterState =
		nil

	self.StateMachine =
		nil

	self.Input =
		nil

	self.StunController =
		nil

	self.CombatMode =
		nil

end

return MovementController
