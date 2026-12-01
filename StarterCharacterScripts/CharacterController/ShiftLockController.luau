-- ShiftLockController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Workspace =
	game:GetService("Workspace")

local RunService =
	game:GetService("RunService")

local UserInputService =
	game:GetService("UserInputService")

--------------------------------------------------
-- SHARED
--------------------------------------------------

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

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

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local ShiftLockController = {}
ShiftLockController.__index = ShiftLockController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function ShiftLockController.new(
	characterState
)

	assert(
		characterState,
		"ShiftLockController requires CharacterState"
	)

	local self =
		setmetatable(
			{},
			ShiftLockController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.Humanoid =
		characterState:GetHumanoid()

	self.RootPart =
		characterState:GetRootPart()

	--------------------------------------------------
	-- CONFIGURATION
	--------------------------------------------------

	local shiftLockConfig =
		CameraConfig.ShiftLock

	self.Enabled =
		shiftLockConfig
		and shiftLockConfig.Enabled == true
		or false

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	-- Whether ShiftLock is currently active.
	self.Locked =
		false

	--------------------------------------------------
	-- OVERRIDES
	--------------------------------------------------

	-- External systems can temporarily prevent
	-- ShiftLock from being active.
	--
	-- Example:
	--
	-- SetOverride("Inventory", true)
	-- SetOverride("Dialogue", true)
	--
	-- ShiftLock returns automatically when
	-- all overrides are removed.
	--------------------------------------------------

	self.Overrides =
		{}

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
-- ENABLED
--------------------------------------------------

function ShiftLockController:IsEnabled()

	if self.Destroyed then
		return false
	end

	return self.Enabled

end

--------------------------------------------------
-- SET ENABLED
--------------------------------------------------

function ShiftLockController:SetEnabled(
	enabled
)

	if self.Destroyed then
		return false
	end

	self.Enabled =
		enabled == true

	self:Update()

	return true

end

--------------------------------------------------
-- LOCKED
--------------------------------------------------

function ShiftLockController:IsLocked()

	if self.Destroyed then
		return false
	end

	return self.Locked

end

--------------------------------------------------
-- SET OVERRIDE
--------------------------------------------------

function ShiftLockController:SetOverride(
	name,
	enabled
)

	if self.Destroyed then
		return false
	end

	if typeof(name) ~= "string" then
		return false
	end

	if name == "" then
		return false
	end

	if enabled == true then

		self.Overrides[name] =
			true

	else

		self.Overrides[name] =
			nil

	end

	--------------------------------------------------
	-- IMMEDIATELY RESOLVE SHIFTLOCK
	--------------------------------------------------

	self:Update()

	return true

end

--------------------------------------------------
-- CLEAR OVERRIDE
--------------------------------------------------

function ShiftLockController:ClearOverride(
	name
)

	if self.Destroyed then
		return false
	end

	if typeof(name) ~= "string" then
		return false
	end

	self.Overrides[name] =
		nil

	self:Update()

	return true

end

--------------------------------------------------
-- IS OVERRIDE ACTIVE
--------------------------------------------------

function ShiftLockController:IsOverrideActive(
	name
)

	if self.Destroyed then
		return false
	end

	return self.Overrides[name] == true

end

--------------------------------------------------
-- HAS BLOCKING OVERRIDE
--------------------------------------------------

function ShiftLockController:HasBlockingOverride()

	if self.Destroyed then
		return false
	end

	for _, enabled in
		pairs(self.Overrides)
	do

		if enabled == true then
			return true
		end

	end

	return false

end

--------------------------------------------------
-- CAN LOCK
--------------------------------------------------

function ShiftLockController:CanLock()

	if self.Destroyed then
		return false
	end

	if not self.Enabled then
		return false
	end

	if self:HasBlockingOverride() then
		return false
	end

	return true

end

--------------------------------------------------
-- LOCK
--------------------------------------------------

function ShiftLockController:Lock()

	if self.Destroyed then
		return false
	end

	if not self:CanLock() then
		return false
	end

	if self.Locked then
		return true
	end

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.Locked =
		true

	--------------------------------------------------
	-- HUMANOID
	--------------------------------------------------

	if self.Humanoid then

		self.Humanoid.AutoRotate =
			false

	end

	--------------------------------------------------
	-- MOUSE
	--------------------------------------------------

	UserInputService.MouseBehavior =
		Enum.MouseBehavior.LockCenter

	return true

end

--------------------------------------------------
-- UNLOCK
--------------------------------------------------

function ShiftLockController:Unlock()

	if self.Destroyed then
		return false
	end

	if not self.Locked then

		-- Still make sure the mouse is not left
		-- in a locked state.

		UserInputService.MouseBehavior =
			Enum.MouseBehavior.Default

		return true

	end

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.Locked =
		false

	--------------------------------------------------
	-- HUMANOID
	--------------------------------------------------

	if self.Humanoid then

		self.Humanoid.AutoRotate =
			true

	end

	--------------------------------------------------
	-- MOUSE
	--------------------------------------------------

	UserInputService.MouseBehavior =
		Enum.MouseBehavior.Default

	return true

end

--------------------------------------------------
-- RESOLVE
--------------------------------------------------
-- This is the central ShiftLock state resolver.
--
-- Enabled + no override
--          ↓
--        LOCK
--
-- Disabled OR override
--          ↓
--       UNLOCK
--------------------------------------------------

function ShiftLockController:Resolve()

	if self.Destroyed then
		return false
	end

	if self:CanLock() then

		self:Lock()

	else

		self:Unlock()

	end

	return true

end

--------------------------------------------------
-- CHARACTER ROTATION
--------------------------------------------------

function ShiftLockController:UpdateCharacterRotation()

	if self.Destroyed then
		return
	end

	if not self.Locked then
		return
	end

	if not self.RootPart then
		return
	end

	local camera =
		Workspace.CurrentCamera

	if not camera then
		return
	end

	--------------------------------------------------
	-- CAMERA DIRECTION
	--------------------------------------------------

	local lookVector =
		camera.CFrame.LookVector

	local horizontalLook =
		Vector3.new(
			lookVector.X,
			0,
			lookVector.Z
		)

	if horizontalLook.Magnitude <= 0.001 then
		return
	end

	horizontalLook =
		horizontalLook.Unit

	--------------------------------------------------
	-- ROTATE CHARACTER
	--------------------------------------------------

	self.RootPart.CFrame =
		CFrame.lookAt(
			self.RootPart.Position,
			self.RootPart.Position
			+ horizontalLook
		)

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function ShiftLockController:Update()

	if self.Destroyed then
		return
	end

	self:Resolve()

end

--------------------------------------------------
-- START
--------------------------------------------------

function ShiftLockController:Start()

	if self.Destroyed then
		return false
	end

	if self.Started then
		return false
	end

	self.Started =
		true

	--------------------------------------------------
	-- INITIAL RESOLUTION
	--------------------------------------------------

	self:Resolve()

	--------------------------------------------------
	-- RENDER LOOP
	--------------------------------------------------

	self.RenderConnection =
		RunService.RenderStepped:Connect(
			function()

				if self.Destroyed then
					return
				end

				self:Update()

				self:UpdateCharacterRotation()

			end
		)

	return true

end

--------------------------------------------------
-- STOP
--------------------------------------------------

function ShiftLockController:Stop()

	if self.Destroyed then
		return
	end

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
	-- RESTORE
	--------------------------------------------------

	self:Unlock()

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function ShiftLockController:Destroy()

	if self.Destroyed then
		return
	end

	--------------------------------------------------
	-- STOP
	--------------------------------------------------

	self:Stop()

	--------------------------------------------------
	-- LIFETIME
	--------------------------------------------------

	self.Destroyed =
		true

	--------------------------------------------------
	-- OVERRIDES
	--------------------------------------------------

	if self.Overrides then

		table.clear(
			self.Overrides
		)

	end

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		nil

	self.Humanoid =
		nil

	self.RootPart =
		nil

	self.Overrides =
		nil

	self.RenderConnection =
		nil

end

return ShiftLockController