
-- MobileHUDLayoutController.lua
-- StarterCharacterScripts.CharacterController
-- ModuleScript
--
-- Handles responsive positioning and sizing
-- of mobile action buttons.

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

--------------------------------------------------
-- MODULE
--------------------------------------------------

local MobileHUDLayoutController = {}
MobileHUDLayoutController.__index = MobileHUDLayoutController

--------------------------------------------------
-- CONFIGURATION
--------------------------------------------------

local CONFIG = {
	MinimumButtonSize = 40,
	MaximumButtonSize = 60,

	AttackSizeMultiplier = 1.75,

	MinimumMargin = 14,
	MaximumMargin = 28,

	ButtonGapMultiplier = 0.18,

	-- Approximate position above Roblox's default joystick.
	SprintXScale = 0.09,
	SprintYScale = 0.65,
}

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function MobileHUDLayoutController.new(actionControls)

	assert(
		actionControls,
		"MobileHUDLayoutController requires ActionControls"
	)

	local self = setmetatable({}, MobileHUDLayoutController)

	self.ActionControls = actionControls

	self.Buttons = {}

	self.ViewportConnection = nil
	self.CameraConnection = nil

	self.Initialized = false
	self.Destroyed = false

	return self
end

--------------------------------------------------
-- GET BUTTON
--------------------------------------------------

function MobileHUDLayoutController:GetButton(name)

	local button = self.ActionControls:FindFirstChild(name)

	assert(
		button and button:IsA("GuiButton"),
		"[MobileHUDLayout] Missing button: " .. name
	)

	return button
end

--------------------------------------------------
-- POSITION BUTTON
--------------------------------------------------

function MobileHUDLayoutController:SetButton(
	button,
	x,
	y,
	size
)

	button.AnchorPoint = Vector2.new(0.5, 0.5)

	button.Position = UDim2.fromOffset(x, y)

	button.Size = UDim2.fromOffset(size, size)
end

--------------------------------------------------
-- CALCULATE LAYOUT
--------------------------------------------------

function MobileHUDLayoutController:UpdateLayout()

	if self.Destroyed or not self.Initialized then
		return
	end

	local camera = Workspace.CurrentCamera

	if not camera then
		return
	end

	local viewport = camera.ViewportSize

	local width = viewport.X
	local height = viewport.Y

	if width <= 0 or height <= 0 then
		return
	end

	local shorterDimension = math.min(width, height)

	--------------------------------------------------
	-- BUTTON SIZES
	--------------------------------------------------

	local normalSize = math.clamp(
		shorterDimension * 0.14,
		CONFIG.MinimumButtonSize,
		CONFIG.MaximumButtonSize
	)

	local attackSize = math.clamp(
		normalSize * CONFIG.AttackSizeMultiplier,
		CONFIG.MinimumButtonSize,
		CONFIG.MaximumButtonSize * CONFIG.AttackSizeMultiplier
	)

	local gap = normalSize * CONFIG.ButtonGapMultiplier

	--------------------------------------------------
	-- SCREEN MARGINS
	--------------------------------------------------

	local margin = math.clamp(
		shorterDimension * 0.035,
		CONFIG.MinimumMargin,
		CONFIG.MaximumMargin
	)

	--------------------------------------------------
	-- BUTTON REFERENCES
	--------------------------------------------------

	local attack = self.Buttons.Attack
	local block = self.Buttons.Block
	local dash = self.Buttons.Dash
	local jump = self.Buttons.Jump
	local sprint = self.Buttons.Sprint

	--------------------------------------------------
	-- ATTACK + BLOCK: BOTTOM-RIGHT
	--------------------------------------------------

	-- Attack stays at the right screen margin.
	local attackX =
		width
	- margin
	- attackSize / 2

	-- Block sits immediately to the left of Attack.
	local blockX =
		attackX
	- attackSize / 2
	- gap
	- normalSize / 2

	local attackY =
		height
	- margin
	- attackSize / 2

	local blockY = attackY

	self:SetButton(
		attack,
		attackX,
		attackY,
		attackSize
	)

	self:SetButton(
		block,
		blockX,
		blockY,
		normalSize
	)
	
	--------------------------------------------------
	-- DASH: ABOVE ATTACK
	--------------------------------------------------

	local dashX = attackX

	local dashY =
		attackY
	- attackSize / 2
	- gap
	- normalSize / 2

	self:SetButton(
		dash,
		dashX,
		dashY,
		normalSize
	)

	--------------------------------------------------
	-- JUMP: LEFT OF DASH
	--------------------------------------------------

	local jumpX =
		dashX
	- normalSize
	- gap

	local jumpY = dashY

	self:SetButton(
		jump,
		jumpX,
		jumpY,
		normalSize
	)

	--------------------------------------------------
	-- SPRINT: ABOVE MOVEMENT JOYSTICK
	--------------------------------------------------

	local sprintX = width * CONFIG.SprintXScale
	local sprintY = height * CONFIG.SprintYScale

	self:SetButton(
		sprint,
		sprintX,
		sprintY,
		normalSize
	)
end

--------------------------------------------------
-- BIND CURRENT CAMERA
--------------------------------------------------

function MobileHUDLayoutController:BindCamera()

	if self.Destroyed then
		return
	end

	--------------------------------------------------
	-- DISCONNECT PREVIOUS VIEWPORT CONNECTION
	--------------------------------------------------

	if self.ViewportConnection then
		self.ViewportConnection:Disconnect()
		self.ViewportConnection = nil
	end

	--------------------------------------------------
	-- GET CURRENT CAMERA
	--------------------------------------------------

	local camera = Workspace.CurrentCamera

	if not camera then
		return
	end

	--------------------------------------------------
	-- VIEWPORT SIZE CHANGED
	--------------------------------------------------

	self.ViewportConnection =
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(
			function()
				self:UpdateLayout()
			end
		)

	self:UpdateLayout()
end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function MobileHUDLayoutController:Initialize()

	if self.Initialized or self.Destroyed then
		return false
	end

	--------------------------------------------------
	-- DEVICE CHECK
	--------------------------------------------------

	if not UserInputService.TouchEnabled then
		self.Initialized = true
		return true
	end

	--------------------------------------------------
	-- GET BUTTONS
	--------------------------------------------------

	self.Buttons.Attack = self:GetButton("AttackButton")
	self.Buttons.Block = self:GetButton("BlockButton")
	self.Buttons.Dash = self:GetButton("DashButton")
	self.Buttons.Jump = self:GetButton("JumpButton")
	self.Buttons.Sprint = self:GetButton("SprintButton")

	self.Initialized = true

	--------------------------------------------------
	-- BIND CURRENT CAMERA
	--------------------------------------------------

	self:BindCamera()

	--------------------------------------------------
	-- CAMERA REPLACED
	--------------------------------------------------

	self.CameraConnection =
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(
			function()
				self:BindCamera()
			end
		)

	return true
end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function MobileHUDLayoutController:Destroy()

	if self.Destroyed then
		return
	end

	self.Destroyed = true

	--------------------------------------------------
	-- DISCONNECT VIEWPORT
	--------------------------------------------------

	if self.ViewportConnection then
		self.ViewportConnection:Disconnect()
		self.ViewportConnection = nil
	end

	--------------------------------------------------
	-- DISCONNECT CAMERA
	--------------------------------------------------

	if self.CameraConnection then
		self.CameraConnection:Disconnect()
		self.CameraConnection = nil
	end

	--------------------------------------------------
	-- CLEANUP
	--------------------------------------------------

	table.clear(self.Buttons)

	self.ActionControls = nil
end

--------------------------------------------------
-- RETURN
--------------------------------------------------

return MobileHUDLayoutController
