
-- MobileControlsController.lua
-- StarterCharacterScripts.CharacterController
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

--------------------------------------------------
-- MODULE
--------------------------------------------------

local MobileControlsController = {}
MobileControlsController.__index = MobileControlsController

--------------------------------------------------
-- CONFIGURATION
--------------------------------------------------

local JUMP_SOURCE = "TouchJump"
local SPRINT_SOURCE = "TouchSprint"
local BLOCK_SOURCE = "TouchBlock"

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function MobileControlsController.new(inputController)

	assert(
		inputController,
		"MobileControlsController requires InputController"
	)

	local self = setmetatable({}, MobileControlsController)

	self.InputController = inputController

	self.Player = Players.LocalPlayer
	self.PlayerGui = nil

	self.MobileHUD = nil
	self.JumpButton = nil
	self.SprintButton = nil
	self.DashButton = nil
	self.AttackButton = nil
	self.BlockButton = nil

	self.ActiveJumpInput = nil
	self.ActiveSprintInput = nil
	self.ActiveBlockInput = nil
	
	self.Connections = {}

	self.Initialized = false
	self.Destroyed = false

	return self
end

--------------------------------------------------
-- RELEASE ACTIONS
--------------------------------------------------

function MobileControlsController:ReleaseJump()

	if not self.ActiveJumpInput then
		return
	end

	self.ActiveJumpInput = nil

	if self.InputController then
		self.InputController:EndAction("Jump", JUMP_SOURCE)
	end
end

function MobileControlsController:ReleaseSprint()

	if not self.ActiveSprintInput then
		return
	end

	self.ActiveSprintInput = nil

	if self.InputController then
		self.InputController:EndAction("Sprint", SPRINT_SOURCE)
	end
end

--------------------------------------------------
-- RELEASE BLOCK
--------------------------------------------------

function MobileControlsController:ReleaseBlock()

	if not self.ActiveBlockInput then
		return
	end

	self.ActiveBlockInput = nil

	if self.InputController then
		self.InputController:EndAction("Block", BLOCK_SOURCE)
	end
end

function MobileControlsController:ReleaseAll()

	self:ReleaseJump()
	self:ReleaseSprint()
	self:ReleaseBlock()
end

--------------------------------------------------
-- INPUT BEGAN
--------------------------------------------------

function MobileControlsController:BeginJump(input)

	if self.Destroyed or self.ActiveJumpInput then
		return
	end

	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end

	self.ActiveJumpInput = input

	self.InputController:BeginAction("Jump", JUMP_SOURCE)
end

function MobileControlsController:BeginSprint(input)

	if self.Destroyed or self.ActiveSprintInput then
		return
	end

	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end

	self.ActiveSprintInput = input

	self.InputController:BeginAction("Sprint", SPRINT_SOURCE)
end

--------------------------------------------------
-- BEGIN BLOCK
--------------------------------------------------

function MobileControlsController:BeginBlock(input)

	if self.Destroyed or self.ActiveBlockInput then
		return
	end

	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end

	self.ActiveBlockInput = input

	self.InputController:BeginAction("Block", BLOCK_SOURCE)
end
--------------------------------------------------
-- INPUT ENDED
--------------------------------------------------

function MobileControlsController:HandleInputEnded(input)

	if input == self.ActiveJumpInput then
		self:ReleaseJump()
	end

	if input == self.ActiveSprintInput then
		self:ReleaseSprint()
	end

	if input == self.ActiveBlockInput then
		self:ReleaseBlock()
	end
end

function MobileControlsController:HideDefaultJumpButton()

	local touchGui = self.PlayerGui:WaitForChild("TouchGui", 10)

	if not touchGui then
		warn("[MobileControls] TouchGui not found")
		return false
	end

	local touchControlFrame =
		touchGui:WaitForChild("TouchControlFrame", 5)

	if not touchControlFrame then
		warn("[MobileControls] TouchControlFrame not found")
		return false
	end

	local defaultJumpButton =
		touchControlFrame:WaitForChild("JumpButton", 5)

	if not defaultJumpButton then
		warn("[MobileControls] Default JumpButton not found")
		return false
	end

	defaultJumpButton.Visible = false

	return true
end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------


function MobileControlsController:Initialize()

	if self.Initialized or self.Destroyed then
		return false
	end

	--------------------------------------------------
	-- FIND PLAYER GUI
	--------------------------------------------------

	self.PlayerGui = self.Player:WaitForChild("PlayerGui")

	self.MobileHUD = self.PlayerGui:WaitForChild("MobileHUD", 10)

	if not self.MobileHUD then
		warn("[MobileControls] MobileHUD not found")
		return false
	end

	--------------------------------------------------
	-- HIDE HUD BY DEFAULT
	--------------------------------------------------

	self.MobileHUD.Enabled = false

	--------------------------------------------------
	-- DEVICE CHECK
	--------------------------------------------------

	-- Touch-enabled devices without a hardware
	-- keyboard are treated as mobile devices.
	if not UserInputService.TouchEnabled then
		self.Initialized = true
		return true
	end

	self:HideDefaultJumpButton()
	
	--------------------------------------------------
	-- FIND ACTION CONTROLS
	--------------------------------------------------

	local actionControls =
		self.MobileHUD:FindFirstChild("ActionControls")

	if not actionControls then
		warn("[MobileControls] ActionControls not found")
		return false
	end

	self.JumpButton =
		actionControls:FindFirstChild("JumpButton")

	self.SprintButton =
		actionControls:FindFirstChild("SprintButton")

	self.DashButton =
		actionControls:FindFirstChild("DashButton")

	self.AttackButton =
		actionControls:FindFirstChild("AttackButton")
	
	self.BlockButton =
		actionControls:FindFirstChild("BlockButton")
	
	--------------------------------------------------
	-- VALIDATE BUTTONS
	--------------------------------------------------

	if not self.JumpButton
		or not self.JumpButton:IsA("GuiButton") then

		warn("[MobileControls] JumpButton not found")
		return false
	end

	if not self.SprintButton
		or not self.SprintButton:IsA("GuiButton") then

		warn("[MobileControls] SprintButton not found")
		return false
	end

	if not self.DashButton
		or not self.DashButton:IsA("GuiButton") then

		warn("[MobileControls] DashButton not found")
		return false
	end

	if not self.AttackButton
		or not self.AttackButton:IsA("GuiButton") then

		warn("[MobileControls] AttackButton not found")
		return false
	end
	
	if not self.BlockButton
		or not self.BlockButton:IsA("GuiButton") then

		warn("[MobileControls] BlockButton not found")
		return false
	end
	
	--------------------------------------------------
	-- ENABLE CUSTOM MOBILE HUD
	--------------------------------------------------

	self.MobileHUD.Enabled = true

	--------------------------------------------------
	-- JUMP BUTTON
	--------------------------------------------------

	table.insert(
		self.Connections,
		self.JumpButton.InputBegan:Connect(function(input)
			self:BeginJump(input)
		end)
	)

	--------------------------------------------------
	-- SPRINT BUTTON
	--------------------------------------------------

	table.insert(
		self.Connections,
		self.SprintButton.InputBegan:Connect(function(input)
			self:BeginSprint(input)
		end)
	)

	--------------------------------------------------
	-- DASH BUTTON
	--------------------------------------------------

	table.insert(
		self.Connections,
		self.DashButton.Activated:Connect(function()

			if self.Destroyed then
				return
			end

			if self.InputController then
				self.InputController:RequestAction("Dash")
			end

		end)
	)

	--------------------------------------------------
	-- ATTACK BUTTON
	--------------------------------------------------

	table.insert(
		self.Connections,
		self.AttackButton.Activated:Connect(function()

			if self.Destroyed then
				return
			end

			if self.InputController then
				self.InputController:RequestAction("Attack")
			end

		end)
	)
	
	--------------------------------------------------
	-- BLOCK BUTTON
	--------------------------------------------------

	table.insert(
		self.Connections,
		self.BlockButton.InputBegan:Connect(function(input)
			self:BeginBlock(input)
		end)
	)
	
	--------------------------------------------------
	-- GLOBAL INPUT RELEASE
	--------------------------------------------------

	table.insert(
		self.Connections,
		UserInputService.InputEnded:Connect(function(input)
			self:HandleInputEnded(input)
		end)
	)

	--------------------------------------------------
	-- WINDOW FOCUS LOST
	--------------------------------------------------

	table.insert(
		self.Connections,
		UserInputService.WindowFocusReleased:Connect(function()
			self:ReleaseAll()
		end)
	)

	self.Initialized = true

	return true
end


--------------------------------------------------
-- DESTROY
--------------------------------------------------

function MobileControlsController:Destroy()

	if self.Destroyed then
		return
	end

	self:ReleaseAll()

	self.Destroyed = true

	for _, connection in ipairs(self.Connections) do
		connection:Disconnect()
	end

	table.clear(self.Connections)

	self.InputController = nil
	self.Player = nil
	self.PlayerGui = nil

	self.MobileHUD = nil
	self.JumpButton = nil
	self.SprintButton = nil
	self.DashButton = nil
	self.AttackButton = nil
	self.BlockButton = nil
	self.ActiveBlockInput = nil
end

--------------------------------------------------
-- RETURN
--------------------------------------------------

return MobileControlsController
