-- ShiftLockController.lua (StarterCharacterScripts.SharedCharacter)- Module

local ShiftLockController = {}
ShiftLockController.__index = ShiftLockController

---

-- Services
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

---

-- Constructor

function ShiftLockController.new(characterState)

	local self = setmetatable({}, ShiftLockController)

	self.CharacterState = characterState

	self.Character =
		characterState:GetCharacter()

	self.Humanoid =
		characterState:GetHumanoid()

	self.RootPart =
		characterState:GetRootPart()

	self.Camera =
		Workspace.CurrentCamera

	self.Enabled = true
	self.Locked = false

	self.Overrides = {}

	self.RenderConnection = nil

	return self
end

-- Enabled

function ShiftLockController:IsEnabled()

	return self.Enabled

end

function ShiftLockController:SetEnabled(enabled)

	enabled = enabled == true

	if self.Enabled == enabled then
		return
	end

	self.Enabled = enabled

	self:Update()

end

---

-- Locked

function ShiftLockController:IsLocked()

	return self.Locked
	
end

---

-- Override

function ShiftLockController:SetOverride(name, enabled)

	if not name then
		warn("ShiftLockController: Override name is required.")
		return
	end

	self.Overrides[name] = enabled == true

	self:Update()
	
end

function ShiftLockController:ClearOverride(name)

	if not name then
		return
	end

	self.Overrides[name] = nil

	self:Update()

end

function ShiftLockController:IsOverrideActive(name)

	return self.Overrides[name] == true

end

---

-- Override Check

function ShiftLockController:HasBlockingOverride()

	for _, enabled in pairs(self.Overrides) do

		if enabled then
			return true
		end

	end

	return false

end

---

-- Lock

function ShiftLockController:Lock()

	if not self.Enabled then
		return
	end

	if self:HasBlockingOverride() then
		return
	end

	self.Locked = true

	self.CharacterState:SetShiftLock(true)

	self.Humanoid.AutoRotate = false

	UserInputService.MouseBehavior =
		Enum.MouseBehavior.LockCenter

end

---

-- Unlock

function ShiftLockController:Unlock()

	self.Locked = false

	self.CharacterState:SetShiftLock(false)

	self.Humanoid.AutoRotate = true

	UserInputService.MouseBehavior =
		Enum.MouseBehavior.Default

end

function ShiftLockController:UpdateCharacterRotation()

	if not self.Locked then
		return
	end

	if not self.RootPart then
		return
	end

	if not self.Camera then
		self.Camera = Workspace.CurrentCamera
	end

	if not self.Camera then
		return
	end

	local cameraLook =
		self.Camera.CFrame.LookVector

	local horizontalLook =
		Vector3.new(
			cameraLook.X,
			0,
			cameraLook.Z
		)

	if horizontalLook.Magnitude <= 0.001 then
		return
	end

	horizontalLook =
		horizontalLook.Unit

	self.RootPart.CFrame =
		CFrame.lookAt(
			self.RootPart.Position,
			self.RootPart.Position + horizontalLook
		)

end
---

-- Update

function ShiftLockController:Update()

	if not self.Enabled then

		self:Unlock()

		return

	end

	if self:HasBlockingOverride() then

		self:Unlock()

		return

	end

	self:Lock()

end

---

-- Start

function ShiftLockController:Start()

	if self.RenderConnection then
		return
	end

	self:Update()

	self.RenderConnection =
		RunService.RenderStepped:Connect(function()

			self:Update()

			if self.Locked then
				self:UpdateCharacterRotation()
			end

		end)

end

---

-- Stop

function ShiftLockController:Stop()

	if self.RenderConnection then

		self.RenderConnection:Disconnect()
		self.RenderConnection = nil

	end

	self:Unlock()

end

---

-- Destroy

function ShiftLockController:Destroy()

	self:Stop()

	table.clear(self.Overrides)

end

return ShiftLockController
