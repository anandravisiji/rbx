-- SprintController.luau
-- StarterCharacterScripts.CharacterController
-- ModuleScript
--
-- Determines whether sprint is allowed.
-- Sprint input is platform-independent; forward movement is determined
-- from the Humanoid's world-space MoveDirection relative to the camera.

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local MovementConfig =
	require(Shared:WaitForChild("MovementConfig"))

--------------------------------------------------
-- CONFIGURATION
--------------------------------------------------

-- A dot product of 0.5 allows movement within 60 degrees of
-- the camera's horizontal forward direction.
--
-- This preserves forward-diagonal sprinting (W+A / W+D) while
-- rejecting sideways and backward movement.
local FORWARD_DOT_THRESHOLD = 0.5

local VECTOR_EPSILON = 0.001

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local SprintController = {}
SprintController.__index = SprintController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function SprintController.new(
	characterState,
	inputController
)
	assert(
		characterState,
		"SprintController requires CharacterState"
	)

	assert(
		inputController,
		"SprintController requires InputController"
	)

	local self =
		setmetatable({}, SprintController)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.InputController =
		inputController

	--------------------------------------------------
	-- CONFIG
	--------------------------------------------------

	self.Enabled =
		MovementConfig.Sprint.Enabled

	self.SprintSpeed =
		MovementConfig.Sprint.Speed

	self.ForwardDotThreshold =
		FORWARD_DOT_THRESHOLD

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.Active =
		false

	self.Destroyed =
		false

	return self
end

--------------------------------------------------
-- FORWARD MOVEMENT
--------------------------------------------------

function SprintController:IsMovingForward()
	if self.Destroyed then
		return false
	end

	local moveDirection =
		self.CharacterState:GetMoveDirection()

	-- Humanoid.MoveDirection is world-space.
	-- Ignore vertical movement when evaluating sprint direction.
	local horizontalMove =
		Vector3.new(
			moveDirection.X,
			0,
			moveDirection.Z
		)

	if horizontalMove.Magnitude <= VECTOR_EPSILON then
		return false
	end

	local camera =
		workspace.CurrentCamera

	if not camera then
		return false
	end

	-- Roblox's default keyboard and mobile controls are camera-relative.
	-- Compare movement against the camera's horizontal forward direction
	-- so W and forward joystick movement use the same rule.
	local cameraLook =
		camera.CFrame.LookVector

	local horizontalForward =
		Vector3.new(
			cameraLook.X,
			0,
			cameraLook.Z
		)

	-- If the camera is almost perfectly vertical, use the character's
	-- facing direction as a safe fallback.
	if horizontalForward.Magnitude <= VECTOR_EPSILON then
		local rootPart =
			self.CharacterState:GetRootPart()

		if not rootPart then
			return false
		end

		local rootLook =
			rootPart.CFrame.LookVector

		horizontalForward =
			Vector3.new(
				rootLook.X,
				0,
				rootLook.Z
			)
	end

	if horizontalForward.Magnitude <= VECTOR_EPSILON then
		return false
	end

	local movementDirection =
		horizontalMove.Unit

	local forwardDirection =
		horizontalForward.Unit

	local forwardDot =
		movementDirection:Dot(forwardDirection)

	return forwardDot >= self.ForwardDotThreshold
end

--------------------------------------------------
-- CAN SPRINT
--------------------------------------------------

function SprintController:CanSprint()
	if self.Destroyed then
		return false
	end

	if not self.Enabled then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	--------------------------------------------------
	-- SPRINT INPUT
	--------------------------------------------------

	if not self.InputController:IsSprintHeld() then
		return false
	end

	--------------------------------------------------
	-- FORWARD MOVEMENT
	--
	-- PC:
	-- W       -> Sprint
	-- W + A   -> Sprint
	-- W + D   -> Sprint
	-- A / D   -> No Sprint
	-- S       -> No Sprint
	--
	-- Mobile:
	-- Forward joystick       -> Sprint
	-- Forward-diagonal stick -> Sprint
	-- Sideways/backward      -> No Sprint
	--
	--------------------------------------------------

	if not self:IsMovingForward() then
		return false
	end

	--------------------------------------------------
	-- MUST BE MOVING
	--------------------------------------------------

	if not self.CharacterState:IsMoving() then
		return false
	end

	return true
end

--------------------------------------------------
-- START
--------------------------------------------------

function SprintController:Start()
	if self.Destroyed then
		return false
	end

	if self.Active then
		return false
	end

	if not self:CanSprint() then
		return false
	end

	self.Active =
		true

	return true
end

--------------------------------------------------
-- END
--------------------------------------------------

function SprintController:End()
	if self.Destroyed then
		return false
	end

	if not self.Active then
		return false
	end

	self.Active =
		false

	return true
end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function SprintController:Update()
	if self.Destroyed then
		return false
	end

	--------------------------------------------------
	-- ACTIVE
	--------------------------------------------------

	if self.Active then
		-- No grounded check exists here.
		-- Sprint can remain active through jump, fall and landing
		-- while its input and movement requirements remain satisfied.
		if not self:CanSprint() then
			self:End()
			return true
		end

		return false
	end

	--------------------------------------------------
	-- INACTIVE
	--------------------------------------------------

	if self:CanSprint() then
		self:Start()
		return true
	end

	return false
end

--------------------------------------------------
-- ACTIVE
--------------------------------------------------

function SprintController:IsActive()
	if self.Destroyed then
		return false
	end

	return self.Active
end

--------------------------------------------------
-- SPEED
--------------------------------------------------

function SprintController:GetSprintSpeed()
	if self.Destroyed then
		return 0
	end

	return self.SprintSpeed
end

--------------------------------------------------
-- RESET
--------------------------------------------------

function SprintController:Reset()
	if self.Destroyed then
		return false
	end

	self.Active =
		false

	return true
end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function SprintController:Destroy()
	if self.Destroyed then
		return
	end

	self.Active =
		false

	self.Destroyed =
		true

	self.CharacterState =
		nil

	self.InputController =
		nil
end

return SprintController
