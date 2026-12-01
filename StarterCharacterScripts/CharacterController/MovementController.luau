-- MovementController.lua
-- StarterCharacterScripts.CharacterController
-- ModuleScript

--------------------------------------------------
-- CONTROLLERS
--------------------------------------------------

local VelocityController =
	require(
		script.Parent:WaitForChild(
			"VelocityController"
		)
	)

local SprintController =
	require(
		script.Parent:WaitForChild(
			"SprintController"
		)
	)

local DashController =
	require(
		script.Parent:WaitForChild(
			"DashController"
		)
	)

local AirController =
	require(
		script.Parent:WaitForChild(
			"AirController"
		)
	)

--------------------------------------------------
-- SHARED
--------------------------------------------------

local ReplicatedStorage =
	game:GetService(
		"ReplicatedStorage"
	)

local Shared =
	ReplicatedStorage:WaitForChild(
		"Shared"
	)

local MovementEnums =
	require(
		Shared:WaitForChild(
			"MovementEnums"
		)
	)

local MovementConfig =
	require(
		Shared:WaitForChild(
			"MovementConfig"
		)
	)

local CombatEnums =
	require(
		Shared:WaitForChild(
			"CombatEnums"
		)
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local MovementController = {}

MovementController.__index =
	MovementController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function MovementController.new(
	characterState,
	stateMachine,
	combatStateMachine,
	inputController,
	animationController,
	landingRecoveryController
)

	assert(
		characterState,
		"MovementController requires CharacterState"
	)

	assert(
		stateMachine,
		"MovementController requires StateMachine"
	)

	assert(
		combatStateMachine,
		"MovementController requires CombatStateMachine"
	)
	
	assert(
		inputController,
		"MovementController requires InputController"
	)

	assert(
		animationController,
		"MovementController requires AnimationController"
	)

	assert(
		landingRecoveryController,
		"MovementController requires LandingRecoveryController"
	)
	
	local self =
		setmetatable(
			{},
			MovementController
		)

	--------------------------------------------------
	-- CORE
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.StateMachine =
		stateMachine

	self.CombatStateMachine =
		combatStateMachine
	
	self.InputController =
		inputController

	self.LandingRecoveryController =
		landingRecoveryController
	
	--------------------------------------------------
	-- VELOCITY
	--------------------------------------------------

	self.VelocityController =
		VelocityController.new(
			characterState
		)

	--------------------------------------------------
	-- AIR
	--------------------------------------------------

	self.AirController =
		AirController.new(
			characterState,
			stateMachine,
			landingRecoveryController
		)

	--------------------------------------------------
	-- DASH
	--------------------------------------------------

	self.DashController =
		DashController.new(
			characterState,
			landingRecoveryController
		)

	--------------------------------------------------
	-- SPRINT
	--------------------------------------------------

	self.SprintController =
		SprintController.new(
			characterState,
			inputController
		)

	--------------------------------------------------
	-- ANIMATION
	--------------------------------------------------
	--
	-- AnimationController is a single shared instance
	-- owned and initialized by init.local.luau (it is
	-- also used by CombatController). MovementController
	-- does not construct or own its lifecycle.
	--
	--------------------------------------------------

	self.AnimationController =
		animationController

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Initialized =
		false

	self.Destroyed =
		false
	
	--------------------------------------------------
	-- MOVEMENT RESTRICTION
	--------------------------------------------------
	--
	-- Temporary restriction used by stun.
	-- Does not modify ordinary target values.
	--------------------------------------------------
	self.JumpRestricted = false
	self.JumpChargeMovementStage = "Normal"
	self.JumpChargeMovementLocked = false
	self.PreviousJumpingEnabled = nil

	self.MovementRestricted =
		false

	self.LandingMovementRestricted =
		false
	
	self.CombatMovementRestricted =
		false
	
	return self

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function MovementController:Initialize()

	if self.Destroyed then
		return false
	end

	if self.Initialized then
		return false
	end

	--------------------------------------------------
	-- ANIMATION CONTROLLER READY CHECK
	--------------------------------------------------
	--
	-- AnimationController is a shared instance that is
	-- constructed AND initialized by init.local.luau
	-- before MovementController is constructed.
	--
	-- MovementController must NOT initialize it again
	-- here (AnimationController:Initialize() is not
	-- re-entrant and would return false on a second
	-- call, which would incorrectly fail this method).
	--
	-- AnimationController owns:
	--
	-- 1. StateChanged connection
	-- 2. Heartbeat update
	--
	-- Therefore MovementController does NOT need
	-- to call AnimationController:UpdateMovement().
	--
	--------------------------------------------------

	if not self.AnimationController.Initialized then
		return false
	end

	self.Initialized =
		true

	return true

end

--------------------------------------------------
-- CHECK ONE-SHOT
--------------------------------------------------
--
-- Dash and Land animations are one-shot animations.
--
-- MovementController must not immediately resolve
-- their state into another movement state while the
-- animation is still playing.
--
--------------------------------------------------

function MovementController:IsOneShotPlaying()

	if self.Destroyed then
		return false
	end

	if not self.AnimationController then
		return false
	end

	return self.AnimationController:IsOneShotPlaying()

end

--------------------------------------------------
-- RESOLVE STATE
--------------------------------------------------

function MovementController:ResolveState()

	if self.Destroyed then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	local currentState =
		self.StateMachine:GetState()

	--------------------------------------------------
	-- DASH
	--------------------------------------------------
	--
	-- Physical dash has priority.
	--
	--------------------------------------------------

	if self.DashController:IsActive() then

		if currentState
			~= MovementEnums.State.Dash
		then

			self.StateMachine:TryTransition(
				MovementEnums.State.Dash
			)

		end

		return true

	end

	--------------------------------------------------
	-- DASH ONE-SHOT PROTECTION
	--------------------------------------------------
	--
	-- The physical dash may already be finished,
	-- but the Dash animation may still be playing.
	--
	--------------------------------------------------

	if currentState
		== MovementEnums.State.Dash
	then

		if self:IsOneShotPlaying() then
			return true
		end

		--------------------------------------------------
		-- DASH ANIMATION FINISHED
		--------------------------------------------------

		if self.SprintController:IsActive() then

			self.StateMachine:TryTransition(
				MovementEnums.State.Sprint
			)

		elseif self.CharacterState:IsMoving() then

			self.StateMachine:TryTransition(
				MovementEnums.State.Walk
			)

		else

			self.StateMachine:TryTransition(
				MovementEnums.State.Idle
			)

		end

		return true

	end

	--------------------------------------------------
	-- AIR
	--------------------------------------------------

	if
		currentState
		== MovementEnums.State.Jump
		or currentState
		== MovementEnums.State.Fall
	then

		return true

	end

	--------------------------------------------------
	-- LAND
	--------------------------------------------------
	--
	-- LAND IS A ONE-SHOT STATE.
	--
	-- NEVER immediately transition:
	--
	-- Land -> Walk
	-- Land -> Sprint
	-- Land -> Idle
	--
	-- while the Land animation is active.
	--
	--------------------------------------------------

	--------------------------------------------------
	-- LAND
	--------------------------------------------------
	--
	-- Land is a one-shot state.
	--
	-- IMPORTANT:
	-- Do NOT resolve Land -> Idle/Walk/Sprint here.
	--
	-- AirController has just entered Land during this
	-- same MovementController update. AnimationController
	-- needs to receive the Land state and start the
	-- one-shot animation first.
	--
	-- AnimationController will signal when the one-shot
	-- has completed, and normal movement can then resume.
	--
	--------------------------------------------------

	if currentState
		== MovementEnums.State.Land
	then

		return true

	end

	--------------------------------------------------
	-- COMBAT MOVEMENT
	--------------------------------------------------
	--
	-- Combat allows directional walking but never
	-- allows the movement state to remain Sprint.
	--
	--------------------------------------------------

	if self.CombatMovementRestricted then

		if self.CharacterState:IsMoving() then

			if currentState
				~= MovementEnums.State.Walk
			then

				self.StateMachine:TryTransition(
					MovementEnums.State.Walk
				)

			end

		elseif currentState
			~= MovementEnums.State.Idle
		then

			self.StateMachine:TryTransition(
				MovementEnums.State.Idle
			)

		end

		return true

	end
	
	--------------------------------------------------
	-- SPRINT
	--------------------------------------------------

	if self.SprintController:IsActive() then

		if currentState
			~= MovementEnums.State.Sprint
		then

			self.StateMachine:TryTransition(
				MovementEnums.State.Sprint
			)

		end

		return true

	end

	--------------------------------------------------
	-- WALK
	--------------------------------------------------

	if self.CharacterState:IsMoving() then

		if currentState
			~= MovementEnums.State.Walk
		then

			self.StateMachine:TryTransition(
				MovementEnums.State.Walk
			)

		end

		return true

	end

	--------------------------------------------------
	-- IDLE
	--------------------------------------------------

	if currentState
		~= MovementEnums.State.Idle
	then

		self.StateMachine:TryTransition(
			MovementEnums.State.Idle
		)

	end

	return true

end

--------------------------------------------------
-- UPDATE MOVEMENT SPEED
--------------------------------------------------
--
-- Priority:
--
-- 1. Total movement restriction
-- 2. Combat movement restriction
-- 3. Sprint
-- 4. Normal movement
--
--------------------------------------------------

function MovementController:UpdateMovementSpeed()

	if self.Destroyed then
		return
	end

	--------------------------------------------------
	-- TOTAL RESTRICTION
	--------------------------------------------------

	if
		self.MovementRestricted
		or
		self.LandingMovementRestricted
	then

		self.VelocityController:Recalculate()

		return

	end

	--------------------------------------------------
	-- COMBAT
	--------------------------------------------------

	if self.CombatMovementRestricted then

		self.VelocityController:SetWalkSpeed(
			MovementConfig.Combat.WalkSpeed
		)

		return

	end

	--------------------------------------------------
	-- JUMP CHARGE: REDUCED MOVEMENT
	--------------------------------------------------

	if self.JumpChargeMovementStage == "Reduced" then

		self.VelocityController:SetWalkSpeed(
			MovementConfig.Jump.WalkSpeed
		)

		return

	end
	
	--------------------------------------------------
	-- SPRINT
	--------------------------------------------------

	if self.SprintController:IsActive() then

		self.VelocityController:SetWalkSpeed(
			MovementConfig.Sprint.Speed
		)

		return

	end

	--------------------------------------------------
	-- NORMAL
	--------------------------------------------------

	self.VelocityController:ResetWalkSpeed()

end

--------------------------------------------------
-- EFFECTIVE JUMP RESTRICTION
--------------------------------------------------
--
-- Combines all jump restriction sources.
--
-- JumpRestricted:
--     Stun restriction
--
-- CombatMovementRestricted:
--     Attack / block / parry restriction
--
-- Landing jump restriction is handled separately
-- by JumpController through LandingRecoveryController.
--
--------------------------------------------------

function MovementController:UpdateEffectiveJumpRestriction()

	if self.Destroyed then
		return
	end

	local restricted =
		self.JumpRestricted
		or
		self.CombatMovementRestricted

	if restricted then

		if self.PreviousJumpingEnabled == nil then

			local humanoid =
				self.CharacterState:GetHumanoid()

			if not humanoid then
				return
			end

			self.PreviousJumpingEnabled =
				humanoid:GetStateEnabled(
					Enum.HumanoidStateType.Jumping
				)

			humanoid:SetStateEnabled(
				Enum.HumanoidStateType.Jumping,
				false
			)

		end

	else

		if self.PreviousJumpingEnabled == nil then
			return
		end

		local humanoid =
			self.CharacterState:GetHumanoid()

		if not humanoid then
			return
		end

		humanoid:SetStateEnabled(
			Enum.HumanoidStateType.Jumping,
			self.PreviousJumpingEnabled
		)

		self.PreviousJumpingEnabled =
			nil

	end

end

--------------------------------------------------
-- JUMP RESTRICTION
--------------------------------------------------

function MovementController:SetJumpRestricted(
	restricted
)

	if self.Destroyed then
		return false
	end

	restricted =
		restricted == true

	self.JumpRestricted =
		restricted

	self:UpdateEffectiveJumpRestriction()

	return true

end

--------------------------------------------------
-- JUMP PERMISSION
--------------------------------------------------
--
-- Returns the current effective jump restriction.
--
-- This evaluates combat state directly so callers
-- receive the current restriction even before
-- MovementController:UpdateCombatRestriction()
-- runs in the current Heartbeat.
--
--------------------------------------------------

function MovementController:IsJumpRestricted()

	if self.Destroyed then
		return false
	end

	if self.JumpRestricted then
		return true
	end

	local combatState =
		self.CombatStateMachine:GetState()

	if
		combatState == CombatEnums.State.Attacking
		or
		combatState == CombatEnums.State.Blocking
		or
		combatState == CombatEnums.State.Parrying
	then
		return true
	end

	return false

end

--------------------------------------------------
-- EFFECTIVE MOVEMENT RESTRICTION
--------------------------------------------------
--
-- Combines all movement restriction sources.
--
-- MovementRestricted:
--     Stun restriction
--
-- LandingMovementRestricted:
--     Heroic landing restriction
--
-- Neither source directly owns VelocityController.
-- This function decides the final effective restriction.
--
--------------------------------------------------

function MovementController:UpdateEffectiveMovementRestriction()

	if self.Destroyed then
		return
	end

	local restricted =
		self.MovementRestricted
		or
		self.LandingMovementRestricted

	if
		self.VelocityController:IsMovementRestricted()
		~= restricted
	then

		self.VelocityController:SetMovementRestricted(
			restricted
		)

	end

end

--------------------------------------------------
-- MOVEMENT RESTRICTION
--------------------------------------------------

function MovementController:SetMovementRestricted(
	restricted
)

	if self.Destroyed then
		return false
	end

	restricted =
		restricted == true

	self.MovementRestricted =
		restricted

	self:SetJumpRestricted(
		restricted
	)

	if restricted then

		self.DashController:Cancel()
		self.SprintController:Reset()

	end

	self:UpdateEffectiveMovementRestriction()

	return true

end

--------------------------------------------------
-- JUMP CHARGE MOVEMENT
--------------------------------------------------

function MovementController:SetJumpChargeMovementStage(stage)

	if self.Destroyed then
		return false
	end

	if stage ~= "Normal"
		and stage ~= "Reduced"
		and stage ~= "Locked"
	then
		return false
	end

	if self.JumpChargeMovementStage == stage then
		return true
	end

	self.JumpChargeMovementStage = stage

	self.JumpChargeMovementLocked =
		stage == "Locked"

	--------------------------------------------------
	-- REDUCED / LOCKED MOVEMENT
	--------------------------------------------------

	if stage == "Reduced" or stage == "Locked" then

		self.DashController:Cancel()
		self.SprintController:Reset()

	end

	return true
end

--------------------------------------------------
-- COMPATIBILITY METHOD
--------------------------------------------------

function MovementController:SetJumpChargeMovementLocked(locked)

	if locked then
		return self:SetJumpChargeMovementStage("Locked")
	end

	return self:SetJumpChargeMovementStage("Normal")
end

--------------------------------------------------
-- IS FULLY LOCKED
--------------------------------------------------

function MovementController:IsJumpChargeMovementLocked()

	if self.Destroyed then
		return false
	end

	return self.JumpChargeMovementLocked
end

--------------------------------------------------
-- APPLY FULL MOVEMENT LOCK
--------------------------------------------------

function MovementController:ApplyJumpChargeMovementLock()

	if not self.JumpChargeMovementLocked then
		return
	end

	local humanoid =
		self.CharacterState:GetHumanoid()

	local character =
		self.CharacterState.Character

	local rootPart =
		character
		and character:FindFirstChild("HumanoidRootPart")

	if humanoid then
		humanoid:Move(Vector3.zero, true)
	end


	if rootPart then
		local velocity = rootPart.AssemblyLinearVelocity
		local knockbackConstraint =
			rootPart:FindFirstChild("KnockbackVelocity")

		if knockbackConstraint and velocity.Magnitude > 1 then
			warn(
				"[KB-DIAG] JUMP-CHARGE LOCK RESETTING VELOCITY",
				"VelocityBefore:", velocity,
				"ConstraintPlaneVelocity:", knockbackConstraint.PlaneVelocity
			)
		end

		rootPart.AssemblyLinearVelocity =
			Vector3.new(0, velocity.Y, 0)
	end

end

--------------------------------------------------

function MovementController:IsMovementRestricted()

	if self.Destroyed then
		return false
	end

	return self.MovementRestricted

end

--------------------------------------------------
-- LANDING MOVEMENT RESTRICTION
--------------------------------------------------

function MovementController:UpdateLandingRestriction()

	if self.Destroyed then
		return
	end

	local restricted =
		self.LandingRecoveryController:IsMovementRestricted()

	self.LandingMovementRestricted =
		restricted

	self:UpdateEffectiveMovementRestriction()

	if restricted then

		self.DashController:Cancel()
		self.SprintController:Reset()

	end

end

--------------------------------------------------
-- COMBAT MOVEMENT RESTRICTION
--------------------------------------------------
--
-- Attacking / Blocking / Parrying:
--
--     Walking       YES
--     Sprint        NO
--     Dash          NO
--     Jump          NO
--
-- Combat does NOT use VelocityController's total
-- movement restriction because directional walking
-- must remain possible.
--
--------------------------------------------------

function MovementController:UpdateCombatRestriction()

	if self.Destroyed then
		return
	end

	local combatState =
		self.CombatStateMachine:GetState()

	local restricted =
		combatState
		== CombatEnums.State.Attacking
		or
		combatState
		== CombatEnums.State.Blocking
		or
		combatState
		== CombatEnums.State.Parrying

	self.CombatMovementRestricted =
		restricted

	self:UpdateEffectiveJumpRestriction()

	if restricted then

		self.DashController:Cancel()

		self.SprintController:Reset()

	end

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function MovementController:Update()

	if self.Destroyed then
		return
	end

	if not self.Initialized then
		return
	end

	--------------------------------------------------
	-- DASH INPUT
	--------------------------------------------------

	local dashPressed =
		self.InputController:ConsumeDashPress()

	--------------------------------------------------
	-- DEAD
	--------------------------------------------------

	if not self.CharacterState:IsAlive() then

		self.SprintController:Reset()

		self.DashController:Cancel()

		self.AirController:Reset()

		self.AnimationController:Reset()

		self.VelocityController:Reset()

		return

	end
	
	self:UpdateLandingRestriction()

	self:UpdateCombatRestriction()
	
	--------------------------------------------------
	-- JUMP CHARGE MOVEMENT LOCK
	--------------------------------------------------

	if self.JumpChargeMovementLocked then

		if
			not self.MovementRestricted
			and not self.LandingMovementRestricted
			and not self.CombatMovementRestricted
		then
			self:ApplyJumpChargeMovementLock()
		end

		self.AirController:Update()
		self.VelocityController:Recalculate()

		return
	end
	
	--------------------------------------------------
	-- DASH
	--------------------------------------------------

	if dashPressed
		and not self.CombatMovementRestricted
		and not self.MovementRestricted
		and not self.LandingMovementRestricted
		and self.JumpChargeMovementStage == "Normal"
	then
		self.DashController:Start()

	elseif
		self.CombatMovementRestricted
		or self.JumpChargeMovementStage ~= "Normal"
	then

		self.DashController:Cancel()

	end
	
	--------------------------------------------------
	-- MOVEMENT RESTRICTION
	--------------------------------------------------

	if
		self.MovementRestricted
		or
		self.LandingMovementRestricted
	then

		--------------------------------------------------
		-- CANCEL ACTIVE DASH
		--------------------------------------------------

		if self.DashController:IsActive() then

			self.DashController:Cancel()

		end

		--------------------------------------------------
		-- PREVENT SPRINT
		--------------------------------------------------

		self.SprintController:Reset()

		--------------------------------------------------
		-- PRESERVE AIRBORNE TRACKING
		--------------------------------------------------

		self.AirController:Update()

		--------------------------------------------------
		-- FINAL VELOCITY
		--------------------------------------------------

		self.VelocityController:Recalculate()

		return

	end

	--------------------------------------------------
	-- AIR
	--------------------------------------------------

	self.AirController:Update()

	--------------------------------------------------
	-- LAND PROTECTION
	--------------------------------------------------
	--
	-- AirController may have just performed:
	--
	-- Fall -> Land
	--
	-- Do NOT continue into Sprint/Walk/Idle
	-- resolution during this same update.
	--
	-- This gives AnimationController the Land
	-- state and allows the Land one-shot to play.
	--
	--------------------------------------------------

	if
		self.StateMachine:GetState()
		== MovementEnums.State.Land
	then

		self.VelocityController:Recalculate()

		return

	end

	--------------------------------------------------
	-- SPRINT
	--------------------------------------------------

	if
		self.CombatMovementRestricted
		or self.JumpChargeMovementStage ~= "Normal"
	then

		self.SprintController:Reset()

	elseif not self.DashController:IsActive() then

		self.SprintController:Update()

	else

		self.SprintController:Reset()

	end

	--------------------------------------------------
	-- MOVEMENT SPEED
	--------------------------------------------------

	self:UpdateMovementSpeed()

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self:ResolveState()

	--------------------------------------------------
	-- FINAL VELOCITY
	--------------------------------------------------

	self.VelocityController:Recalculate()

end

--------------------------------------------------
-- STATE
--------------------------------------------------

function MovementController:GetState()

	if self.Destroyed then
		return nil
	end

	return self.StateMachine:GetState()

end

--------------------------------------------------
-- TRY STATE
--------------------------------------------------

function MovementController:TryState(
	state
)

	if self.Destroyed then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	return self.StateMachine:TryTransition(
		state
	)

end

--------------------------------------------------
-- VELOCITY CONTROLLER
--------------------------------------------------

function MovementController:GetVelocityController()

	if self.Destroyed then
		return nil
	end

	return self.VelocityController

end

--------------------------------------------------
-- SPRINT CONTROLLER
--------------------------------------------------

function MovementController:GetSprintController()

	if self.Destroyed then
		return nil
	end

	return self.SprintController

end

--------------------------------------------------
-- DASH CONTROLLER
--------------------------------------------------

function MovementController:GetDashController()

	if self.Destroyed then
		return nil
	end

	return self.DashController

end

--------------------------------------------------
-- AIR CONTROLLER
--------------------------------------------------

function MovementController:GetAirController()

	if self.Destroyed then
		return nil
	end

	return self.AirController

end

--------------------------------------------------
-- ANIMATION CONTROLLER
--------------------------------------------------

function MovementController:GetAnimationController()

	if self.Destroyed then
		return nil
	end

	return self.AnimationController

end

--------------------------------------------------
-- CHARACTER STATE
--------------------------------------------------

function MovementController:GetCharacterState()

	if self.Destroyed then
		return nil
	end

	return self.CharacterState

end

--------------------------------------------------
-- INPUT CONTROLLER
--------------------------------------------------

function MovementController:GetInputController()

	if self.Destroyed then
		return nil
	end

	return self.InputController

end

--------------------------------------------------
-- MOVEMENT
--------------------------------------------------

function MovementController:IsMoving()

	if self.Destroyed then
		return false
	end

	return self.CharacterState:IsMoving()

end

--------------------------------------------------
-- GROUNDED
--------------------------------------------------

function MovementController:IsGrounded()

	if self.Destroyed then
		return false
	end

	return self.CharacterState:IsGrounded()

end

--------------------------------------------------
-- AIRBORNE
--------------------------------------------------

function MovementController:IsAirborne()

	if self.Destroyed then
		return false
	end

	return self.CharacterState:IsAirborne()

end

--------------------------------------------------
-- MOVE DIRECTION
--------------------------------------------------

function MovementController:GetMoveDirection()

	if self.Destroyed then
		return Vector3.zero
	end

	return self.CharacterState:GetMoveDirection()

end

--------------------------------------------------
-- VELOCITY
--------------------------------------------------

function MovementController:GetVelocity()

	if self.Destroyed then
		return Vector3.zero
	end

	return self.CharacterState:GetVelocity()

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function MovementController:Reset()

	if self.Destroyed then
		return false
	end
	
	self:SetJumpChargeMovementLocked(false)
	
	--------------------------------------------------
	-- RESET CONTROLLERS
	--------------------------------------------------

	self.DashController:Reset()

	self.SprintController:Reset()

	self.AirController:Reset()

	self.AnimationController:Reset()

	--------------------------------------------------
	-- RESET VELOCITY
	--------------------------------------------------

	self.VelocityController:Reset()

	self:UpdateCombatRestriction()

	self:UpdateEffectiveMovementRestriction()

	if
		self.MovementRestricted
		or
		self.LandingMovementRestricted
	then

		return true

	end
	
	--------------------------------------------------
	-- RESTORE STATE
	--------------------------------------------------

	if self.CharacterState:IsAlive() then

		if self.CharacterState:IsMoving() then

			self.StateMachine:TryTransition(
				MovementEnums.State.Walk
			)

		else

			self.StateMachine:TryTransition(
				MovementEnums.State.Idle
			)

		end

	end

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function MovementController:Destroy()

	if self.Destroyed then
		return
	end

	self.JumpRestricted =
		false

	self:SetJumpChargeMovementLocked(false)
	
	self.CombatMovementRestricted =
		false

	self:UpdateEffectiveJumpRestriction()
	
	--------------------------------------------------
	-- CHILDREN
	--------------------------------------------------
	--
	-- AnimationController is a shared instance owned by
	-- init.local.luau. It is intentionally NOT destroyed
	-- here - only the reference is released below.
	--
	--------------------------------------------------

	if self.DashController then

		self.DashController:Destroy()

	end

	if self.SprintController then

		self.SprintController:Destroy()

	end

	if self.AirController then

		self.AirController:Destroy()

	end

	if self.VelocityController then

		self.VelocityController:Destroy()

	end

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Destroyed =
		true

	self.Initialized =
		false
	
	self.JumpRestricted =
		false
	
	self.JumpChargeMovementStage = "Normal"
	self.JumpChargeMovementLocked = false
	
	self.PreviousJumpingEnabled =
		nil
	
	self.MovementRestricted =
		nil
	
	self.LandingMovementRestricted =
		nil
	
	self.CombatMovementRestricted =
		nil
	
	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		nil

	self.StateMachine =
		nil

	self.CombatStateMachine =
		nil
	
	self.InputController =
		nil

	self.VelocityController =
		nil

	self.SprintController =
		nil

	self.DashController =
		nil

	self.AirController =
		nil

	self.AnimationController =
		nil

end

return MovementController