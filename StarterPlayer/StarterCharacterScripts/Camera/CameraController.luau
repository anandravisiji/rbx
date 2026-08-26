-- CameraController.lua
-- StarterCharacterScripts.Camera
-- Module

local CameraController = {}
CameraController.__index = CameraController

--------------------------------------------------
-- Services
--------------------------------------------------

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--------------------------------------------------
-- Shared
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local MovementConfig =
	require(Shared:WaitForChild("MovementConfig"))

--------------------------------------------------
-- Constructor
--------------------------------------------------

function CameraController.new(characterState, shiftLockController)

	local self = setmetatable({}, CameraController)

	self.CharacterState = characterState
	self.ShiftLockController = shiftLockController

	self.Camera = workspace.CurrentCamera

	--------------------------------------------------
	-- Configuration
	--------------------------------------------------

	self.Config =
		MovementConfig.Camera

	--------------------------------------------------
	-- State
	--------------------------------------------------

	self.CurrentDistance =
		self.Config.Idle.Distance

	self.CurrentHeight =
		self.Config.Idle.Height

	self.CurrentFOV =
		self.Config.Idle.FOV

	self.TargetDistance =
		self.CurrentDistance

	self.TargetHeight =
		self.CurrentHeight

	self.TargetFOV =
		self.CurrentFOV

	--------------------------------------------------
	-- Connections
	--------------------------------------------------

	self.RenderConnection = nil

	--------------------------------------------------
	-- Lifecycle
	--------------------------------------------------

	self.Started = false

	return self

end

--------------------------------------------------
-- Camera
--------------------------------------------------

function CameraController:GetCamera()

	return self.Camera

end

--------------------------------------------------
-- Profile
--------------------------------------------------

function CameraController:GetMovementProfile()

	if self.CharacterState:IsSprinting() then

		return self.Config.Sprint

	end

	if self.CharacterState:IsRunning() then

		return self.Config.Run

	end

	if self.CharacterState:IsMoving() then

		return self.Config.Walk

	end

	return self.Config.Idle

end

--------------------------------------------------
-- Target Profile
--------------------------------------------------

function CameraController:UpdateTargetProfile()

	local profile =
		self:GetMovementProfile()

	self.TargetDistance =
		profile.Distance

	self.TargetHeight =
		profile.Height

	self.TargetFOV =
		profile.FOV

end

--------------------------------------------------
-- Smooth Value
--------------------------------------------------

function CameraController:Smooth(
	current,
	target,
	deltaTime
)

	local speed =
		self.Config.Smoothness

	local alpha =
		1 - math.exp(-speed * deltaTime)

	return current +
		(target - current) * alpha

end

--------------------------------------------------
-- Shift Lock Offset
--------------------------------------------------

function CameraController:GetShiftLockOffset()

	if not self.ShiftLockController then
		return Vector3.zero
	end

	if not self.ShiftLockController:IsLocked() then
		return Vector3.zero
	end

	return self.Config.ShiftLock.Offset

end

--------------------------------------------------
-- Update
--------------------------------------------------

function CameraController:Update(deltaTime)

	if not self.Camera then
		return
	end

	--------------------------------------------------
	-- Update Targets
	--------------------------------------------------

	self:UpdateTargetProfile()

	self.CurrentDistance =
		self:Smooth(
			self.CurrentDistance,
			self.TargetDistance,
			deltaTime
		)

	self.CurrentHeight =
		self:Smooth(
			self.CurrentHeight,
			self.TargetHeight,
			deltaTime
		)

	self.CurrentFOV =
		self:Smooth(
			self.CurrentFOV,
			self.TargetFOV,
			deltaTime
		)

	--------------------------------------------------
	-- Camera Type
	--------------------------------------------------

	self.Camera.CameraType =
		Enum.CameraType.Custom

	self.Camera.FieldOfView =
		self.CurrentFOV

	--------------------------------------------------
	-- Shift Lock
	--------------------------------------------------

	local shiftLockOffset =
		self:GetShiftLockOffset()

	--------------------------------------------------
	-- Camera Subject
	--------------------------------------------------

	local subject =
		self.CharacterState:GetHumanoid()

	if not subject then
		return
	end

	if self.Camera.CameraSubject ~= subject then

		self.Camera.CameraSubject =
			subject

	end

	--------------------------------------------------
	-- Final Camera Offset
	--------------------------------------------------

	subject.CameraOffset =
		Vector3.new(

			shiftLockOffset.X,

			shiftLockOffset.Y
			+ self.CurrentHeight,

			0

		)

end

--------------------------------------------------
-- Start
--------------------------------------------------

function CameraController:Start()

	if self.Started then
		return
	end

	self.Started = true

	--------------------------------------------------
	-- Initial Profile
	--------------------------------------------------

	self:UpdateTargetProfile()

	--------------------------------------------------
	-- Render Update
	--------------------------------------------------

	self.RenderConnection =
		RunService.RenderStepped:Connect(
			function(deltaTime)

				self:Update(deltaTime)

			end
		)

end

--------------------------------------------------
-- Stop
--------------------------------------------------

function CameraController:Stop()

	if not self.Started then
		return
	end

	self.Started = false

	--------------------------------------------------
	-- Disconnect
	--------------------------------------------------

	if self.RenderConnection then

		self.RenderConnection:Disconnect()
		self.RenderConnection = nil

	end

	--------------------------------------------------
	-- Reset Camera Offset
	--------------------------------------------------

	local humanoid =
		self.CharacterState:GetHumanoid()

	if humanoid then

		humanoid.CameraOffset =
			Vector3.zero

	end

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function CameraController:Destroy()

	self:Stop()

	self.CharacterState = nil
	self.ShiftLockController = nil
	self.Camera = nil

end

return CameraController