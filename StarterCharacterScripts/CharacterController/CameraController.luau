-- CameraController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local RunService =
	game:GetService("RunService")

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild(
		"Shared"
	)

local CameraConfig =
	require(
		Shared:WaitForChild(
			"CameraConfig"
		)
	)

local MovementEnums =
	require(
		Shared:WaitForChild(
			"MovementEnums"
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

local CameraController = {}
CameraController.__index = CameraController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function CameraController.new(
	characterState,
	movementStateMachine,
	combatStateMachine,
	shiftLockController
)

	assert(
		characterState,
		"CameraController requires CharacterState"
	)

	assert(
		movementStateMachine,
		"CameraController requires MovementStateMachine"
	)

	local self =
		setmetatable(
			{},
			CameraController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.MovementStateMachine =
		movementStateMachine

	self.CombatStateMachine =
		combatStateMachine

	self.ShiftLockController =
		shiftLockController

	self.Humanoid =
		characterState:GetHumanoid()

	self.Camera =
		workspace.CurrentCamera

	--------------------------------------------------
	-- CONFIG
	--------------------------------------------------

	self.Config =
		CameraConfig

	--------------------------------------------------
	-- CURRENT VALUES
	--------------------------------------------------

	local defaultProfile =
		self.Config.Default

	self.CurrentDistance =
		defaultProfile.Distance

	self.CurrentHeight =
		defaultProfile.Height

	self.CurrentFOV =
		defaultProfile.FOV

	--------------------------------------------------
	-- TARGET VALUES
	--------------------------------------------------

	self.TargetDistance =
		self.CurrentDistance

	self.TargetHeight =
		self.CurrentHeight

	self.TargetFOV =
		self.CurrentFOV

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Started =
		false

	self.Destroyed =
		false

	self.RenderConnection =
		nil

	return self

end

--------------------------------------------------
-- GET CAMERA
--------------------------------------------------

function CameraController:GetCamera()

	if self.Destroyed then
		return nil
	end

	self.Camera =
		workspace.CurrentCamera

	return self.Camera

end

--------------------------------------------------
-- GET MOVEMENT STATE
--------------------------------------------------

function CameraController:GetMovementState()

	if self.Destroyed then
		return nil
	end

	if not self.MovementStateMachine then
		return nil
	end

	return self.MovementStateMachine:GetState()

end

--------------------------------------------------
-- GET COMBAT STATE
--------------------------------------------------

function CameraController:GetCombatState()

	if self.Destroyed then
		return nil
	end

	if not self.CombatStateMachine then
		return nil
	end

	return self.CombatStateMachine:GetState()

end

--------------------------------------------------
-- GET MOVEMENT PROFILE
--------------------------------------------------

function CameraController:GetMovementProfile()

	if self.Destroyed then
		return self.Config.Default
	end

	local movement =
		self.Config.Movement

	if not movement then
		return self.Config.Default
	end

	local state =
		self:GetMovementState()

	--------------------------------------------------
	-- SPRINT
	--------------------------------------------------

	if state ==
		MovementEnums.State.Sprint
	then

		return movement.Sprint
			or self.Config.Default

	end

	--------------------------------------------------
	-- WALK
	--------------------------------------------------

	if state ==
		MovementEnums.State.Walk
	then

		return movement.Walk
			or self.Config.Default

	end

	--------------------------------------------------
	-- IDLE
	--------------------------------------------------

	return movement.Idle
		or self.Config.Default

end

--------------------------------------------------
-- GET COMBAT PROFILE
--------------------------------------------------
-- Combat profiles are only used when a combat
-- state exists and is intentionally handled here.
--
-- The combat system can be introduced gradually
-- without requiring CameraController to know about
-- AttackController, DefenceController, etc.

function CameraController:GetCombatProfile()

	if self.Destroyed then
		return nil
	end

	if not self.CombatStateMachine then
		return nil
	end

	local combat =
		self.Config.Combat

	if not combat then
		return nil
	end

	local state =
		self:GetCombatState()

	if state ==
		CombatEnums.State.Attacking
	then

		return combat.Attacking

	end

	if state ==
		CombatEnums.State.Blocking
	then

		return combat.Blocking

	end

	if state ==
		CombatEnums.State.Stunned
	then

		return combat.Stunned

	end

	--------------------------------------------------
	-- COMBAT IDLE / OTHER STATES
	--------------------------------------------------

	return combat.Idle

end

--------------------------------------------------
-- GET ACTIVE PROFILE
--------------------------------------------------
-- Priority:
--
-- Combat state
--      ↓
-- Movement state
--      ↓
-- Default
--
-- This allows combat to override movement camera
-- behavior later without changing the controller's
-- architecture.

function CameraController:GetActiveProfile()

	if self.Destroyed then
		return self.Config.Default
	end

	--------------------------------------------------
	-- COMBAT
	--------------------------------------------------

	local combatProfile =
		self:GetCombatProfile()

	if combatProfile then

		local combatState =
			self:GetCombatState()

		if combatState ~=
			CombatEnums.State.Idle
		then

			return combatProfile

		end

	end

	--------------------------------------------------
	-- MOVEMENT
	--------------------------------------------------

	return self:GetMovementProfile()

end

--------------------------------------------------
-- UPDATE TARGET PROFILE
--------------------------------------------------

function CameraController:UpdateTargetProfile()

	if self.Destroyed then
		return
	end

	local profile =
		self:GetActiveProfile()

	if not profile then
		profile =
			self.Config.Default
	end

	self.TargetDistance =
		profile.Distance

	self.TargetHeight =
		profile.Height

	self.TargetFOV =
		profile.FOV

end

--------------------------------------------------
-- SMOOTH
--------------------------------------------------

function CameraController:Smooth(
	current,
	target,
	deltaTime,
	smoothness
)

	if smoothness <= 0 then
		return target
	end

	local alpha =
		1 - math.exp(
			-smoothness * deltaTime
		)

	return current +
		(target - current) * alpha

end

--------------------------------------------------
-- UPDATE DISTANCE
--------------------------------------------------

function CameraController:UpdateDistance(
	deltaTime
)

	local smoothness =
		self.Config.Transition.Smoothness

	self.CurrentDistance =
		self:Smooth(
			self.CurrentDistance,
			self.TargetDistance,
			deltaTime,
			smoothness
		)

end

--------------------------------------------------
-- UPDATE HEIGHT
--------------------------------------------------

function CameraController:UpdateHeight(
	deltaTime
)

	local smoothness =
		self.Config.Transition.Smoothness

	self.CurrentHeight =
		self:Smooth(
			self.CurrentHeight,
			self.TargetHeight,
			deltaTime,
			smoothness
		)

end

--------------------------------------------------
-- UPDATE FOV
--------------------------------------------------

function CameraController:UpdateFOV(
	deltaTime
)

	local smoothness =
		self.Config.Transition.FOVSmoothness

	self.CurrentFOV =
		self:Smooth(
			self.CurrentFOV,
			self.TargetFOV,
			deltaTime,
			smoothness
		)

end

--------------------------------------------------
-- SHIFT LOCK OFFSET
--------------------------------------------------

function CameraController:GetShiftLockOffset()

	if self.Destroyed then
		return Vector3.zero
	end

	if not self.ShiftLockController then
		return Vector3.zero
	end

	if not self.ShiftLockController:IsLocked() then
		return Vector3.zero
	end

	local shiftLock =
		self.Config.ShiftLock

	if not shiftLock then
		return Vector3.zero
	end

	return shiftLock.Offset
		or Vector3.zero

end

--------------------------------------------------
-- UPDATE CAMERA SUBJECT
--------------------------------------------------

function CameraController:UpdateCameraSubject(
	camera
)

	if not self.Humanoid then
		return
	end

	camera.CameraType =
		Enum.CameraType.Custom

	if camera.CameraSubject ~=
		self.Humanoid
	then

		camera.CameraSubject =
			self.Humanoid

	end

end

--------------------------------------------------
-- UPDATE CAMERA OFFSET
--------------------------------------------------

function CameraController:UpdateCameraOffset()

	if not self.Humanoid then
		return
	end

	local shiftLockOffset =
		self:GetShiftLockOffset()

	self.Humanoid.CameraOffset =
		Vector3.new(

			shiftLockOffset.X,

			shiftLockOffset.Y
			+ self.CurrentHeight,

			shiftLockOffset.Z

		)

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function CameraController:Update(
	deltaTime
)

	if self.Destroyed then
		return
	end

	if not self.CharacterState:IsAlive() then
		return
	end

	local camera =
		self:GetCamera()

	if not camera then
		return
	end

	--------------------------------------------------
	-- TARGET
	--------------------------------------------------

	self:UpdateTargetProfile()

	--------------------------------------------------
	-- TRANSITIONS
	--------------------------------------------------

	self:UpdateDistance(
		deltaTime
	)

	self:UpdateHeight(
		deltaTime
	)

	self:UpdateFOV(
		deltaTime
	)

	--------------------------------------------------
	-- CAMERA
	--------------------------------------------------

	self:UpdateCameraSubject(
		camera
	)

	camera.FieldOfView =
		self.CurrentFOV

	--------------------------------------------------
	-- OFFSET
	--------------------------------------------------

	self:UpdateCameraOffset()

end

--------------------------------------------------
-- START
--------------------------------------------------

function CameraController:Start()

	if self.Destroyed then
		return false
	end

	if self.Started then
		return false
	end

	self.Started =
		true

	--------------------------------------------------
	-- INITIAL PROFILE
	--------------------------------------------------

	self:UpdateTargetProfile()

	--------------------------------------------------
	-- RENDER LOOP
	--------------------------------------------------
	
	self.RenderConnection =
		RunService.RenderStepped:Connect(
			function(deltaTime)

				if self.Destroyed then
					return
				end

				self:Update(
					deltaTime
				)

			end
		)

	return true

end

--------------------------------------------------
-- STOP
--------------------------------------------------

function CameraController:Stop()

	if not self.Started then
		return
	end

	self.Started =
		false

	--------------------------------------------------
	-- CONNECTION
	--------------------------------------------------

	if self.RenderConnection then

		self.RenderConnection:Disconnect()

		self.RenderConnection =
			nil

	end

	--------------------------------------------------
	-- RESET OFFSET
	--------------------------------------------------

	if self.Humanoid then

		self.Humanoid.CameraOffset =
			Vector3.zero

	end

end

--------------------------------------------------
-- GET CURRENT DISTANCE
--------------------------------------------------

function CameraController:GetDistance()

	if self.Destroyed then
		return nil
	end

	return self.CurrentDistance

end

--------------------------------------------------
-- GET CURRENT HEIGHT
--------------------------------------------------

function CameraController:GetHeight()

	if self.Destroyed then
		return nil
	end

	return self.CurrentHeight

end

--------------------------------------------------
-- GET CURRENT FOV
--------------------------------------------------

function CameraController:GetFOV()

	if self.Destroyed then
		return nil
	end

	return self.CurrentFOV

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function CameraController:Destroy()

	if self.Destroyed then
		return
	end

	self:Stop()

	self.Destroyed =
		true

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		nil

	self.MovementStateMachine =
		nil

	self.CombatStateMachine =
		nil

	self.ShiftLockController =
		nil

	self.Humanoid =
		nil

	self.Camera =
		nil

	self.Config =
		nil

end

return CameraController