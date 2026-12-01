-- InputController.luau
-- StarterCharacterScripts.CharacterController
--
-- Central input-state interface for keyboard, mouse and future touch UI.
-- Hardware input and UI input both feed the same action lifecycle.

local UserInputService = game:GetService("UserInputService")

local InputController = {}
InputController.__index = InputController

local HELD_ACTIONS = {
	Forward = true,
	Sprint = true,
	Jump = true,
	Block = true,
}

local REQUEST_ACTIONS = {
	Attack = true,
	Dash = true,
}

local function makeDefaultBindings()
	return {
		Forward = Enum.KeyCode.W,
		Sprint = Enum.KeyCode.LeftShift,
		Jump = Enum.KeyCode.Space,
		Dash = {
			Enum.KeyCode.Q,
			Enum.KeyCode.E,
		},
		Attack = Enum.UserInputType.MouseButton1,
		Block = Enum.UserInputType.MouseButton2,
	}
end

function InputController.new(inputBindings)
	local self = setmetatable({}, InputController)

	self.Bindings = inputBindings or makeDefaultBindings()

	-- Compatibility state: existing controllers can continue reading these.
	self.Actions = {
		Forward = false,
		Sprint = false,
		Jump = false,
		Block = false,
	}

	-- Each held action tracks its active sources independently.
	-- This prevents releasing one source from cancelling another source.
	self.HeldSources = {
		Forward = {},
		Sprint = {},
		Jump = {},
		Block = {},
	}

	self.Requests = {
		Attack = false,
		Dash = false,
	}

	-- Legacy compatibility for any code that still inspects this field.
	self.DashPressed = false

	self.InputBeganConnection = nil
	self.InputEndedConnection = nil
	self.WindowFocusReleasedConnection = nil

	self.Initialized = false
	self.Destroyed = false

	return self
end

function InputController:Initialize()
	if self.Destroyed or self.Initialized then
		return false
	end

	self.Initialized = true

	self.InputBeganConnection = UserInputService.InputBegan:Connect(
		function(input, gameProcessed)
			self:_HandleInputBegan(input, gameProcessed)
		end
	)

	self.InputEndedConnection = UserInputService.InputEnded:Connect(
		function(input)
			self:_HandleInputEnded(input)
		end
	)

	-- If the player alt-tabs or the app loses focus while holding a key,
	-- release all held actions so they cannot become stuck.
	self.WindowFocusReleasedConnection =
		UserInputService.WindowFocusReleased:Connect(function()
			self:ResetActions()
		end)

	return true
end

--------------------------------------------------
-- PUBLIC ACTION INTERFACE
--------------------------------------------------

function InputController:BeginAction(action, source)
	if self.Destroyed or not HELD_ACTIONS[action] then
		return false
	end

	source = source or "External"

	local sources = self.HeldSources[action]
	sources[source] = true
	self.Actions[action] = true

	return true
end

function InputController:EndAction(action, source)
	if self.Destroyed or not HELD_ACTIONS[action] then
		return false
	end

	source = source or "External"

	local sources = self.HeldSources[action]
	sources[source] = nil
	self.Actions[action] = next(sources) ~= nil

	return true
end

function InputController:RequestAction(action)
	if self.Destroyed or not REQUEST_ACTIONS[action] then
		return false
	end

	self.Requests[action] = true

	if action == "Dash" then
		self.DashPressed = true
	end

	return true
end

function InputController:IsActionHeld(action)
	if self.Destroyed or not HELD_ACTIONS[action] then
		return false
	end

	return self.Actions[action] == true
end

--------------------------------------------------
-- HARDWARE INPUT
--------------------------------------------------

function InputController:_GetHardwareSource(input)
	if input.KeyCode ~= Enum.KeyCode.Unknown then
		return "Hardware:" .. tostring(input.KeyCode)
	end

	return "Hardware:" .. tostring(input.UserInputType)
end

function InputController:_HandleInputBegan(input, gameProcessed)
	if self.Destroyed then
		return
	end

	-- Preserve the existing behavior: custom jump input is observed even
	-- when Roblox marks the input as processed by its default controls.
	if self:_MatchesKey(input, self.Bindings.Jump) then
		self:BeginAction("Jump", self:_GetHardwareSource(input))
		return
	end

	if gameProcessed then
		return
	end

	local source = self:_GetHardwareSource(input)

	if self:_MatchesKey(input, self.Bindings.Forward) then
		self:BeginAction("Forward", source)
		return
	end

	if self:_MatchesKey(input, self.Bindings.Sprint) then
		self:BeginAction("Sprint", source)
		return
	end

	if self:_MatchesKey(input, self.Bindings.Dash) then
		self:RequestAction("Dash")
		return
	end

	if self:_MatchesInput(input, self.Bindings.Attack) then
		self:RequestAction("Attack")
		return
	end

	if self:_MatchesInput(input, self.Bindings.Block) then
		self:BeginAction("Block", source)
		return
	end
end

function InputController:_HandleInputEnded(input)
	if self.Destroyed then
		return
	end

	local source = self:_GetHardwareSource(input)

	-- Do not check gameProcessed here. A key/button that began as a valid
	-- action must always be allowed to release.
	if self:_MatchesKey(input, self.Bindings.Jump) then
		self:EndAction("Jump", source)
		return
	end

	if self:_MatchesKey(input, self.Bindings.Forward) then
		self:EndAction("Forward", source)
		return
	end

	if self:_MatchesKey(input, self.Bindings.Sprint) then
		self:EndAction("Sprint", source)
		return
	end

	if self:_MatchesInput(input, self.Bindings.Block) then
		self:EndAction("Block", source)
		return
	end
end

--------------------------------------------------
-- INPUT MATCHING
--------------------------------------------------

function InputController:_MatchesKey(input, binding)
	if typeof(binding) == "EnumItem" then
		return input.KeyCode == binding
	end

	if typeof(binding) == "table" then
		for _, key in ipairs(binding) do
			if input.KeyCode == key then
				return true
			end
		end
	end

	return false
end

function InputController:_MatchesInput(input, binding)
	if typeof(binding) ~= "EnumItem" then
		return false
	end

	if binding.EnumType == Enum.KeyCode then
		return input.KeyCode == binding
	end

	if binding.EnumType == Enum.UserInputType then
		return input.UserInputType == binding
	end

	return false
end

--------------------------------------------------
-- EXISTING CONTROLLER API
--------------------------------------------------

function InputController:IsJumpHeld()
	return self:IsActionHeld("Jump")
end

function InputController:IsForwardHeld()
	return self:IsActionHeld("Forward")
end

function InputController:IsSprintHeld()
	return self:IsActionHeld("Sprint")
end

function InputController:IsBlockHeld()
	return self:IsActionHeld("Block")
end

function InputController:IsAttackRequested()
	if self.Destroyed then
		return false
	end

	return self.Requests.Attack == true
end

function InputController:ConsumeAttack()
	if self.Destroyed or not self.Requests.Attack then
		return false
	end

	self.Requests.Attack = false
	return true
end

function InputController:ConsumeDashPress()
	if self.Destroyed or not self.Requests.Dash then
		return false
	end

	self.Requests.Dash = false
	self.DashPressed = false
	return true
end

--------------------------------------------------
-- BINDINGS
--------------------------------------------------

function InputController:SetBindings(bindings)
	if self.Destroyed or typeof(bindings) ~= "table" then
		return false
	end

	self:ResetActions()
	self:ClearRequests()

	self.Bindings = bindings
	return true
end

function InputController:GetBinding(action)
	if self.Destroyed then
		return nil
	end

	return self.Bindings[action]
end

--------------------------------------------------
-- RESET / CLEAR
--------------------------------------------------

function InputController:ClearRequests()
	if self.Destroyed then
		return false
	end

	for action in pairs(self.Requests) do
		self.Requests[action] = false
	end

	self.DashPressed = false
	return true
end

function InputController:ResetActions()
	if self.Destroyed then
		return false
	end

	for action, sources in pairs(self.HeldSources) do
		table.clear(sources)
		self.Actions[action] = false
	end

	self:ClearRequests()
	return true
end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function InputController:Destroy()
	if self.Destroyed then
		return
	end

	self.Destroyed = true

	if self.InputBeganConnection then
		self.InputBeganConnection:Disconnect()
		self.InputBeganConnection = nil
	end

	if self.InputEndedConnection then
		self.InputEndedConnection:Disconnect()
		self.InputEndedConnection = nil
	end

	if self.WindowFocusReleasedConnection then
		self.WindowFocusReleasedConnection:Disconnect()
		self.WindowFocusReleasedConnection = nil
	end

	if self.Actions then
		table.clear(self.Actions)
	end

	if self.Requests then
		table.clear(self.Requests)
	end

	if self.HeldSources then
		for _, sources in pairs(self.HeldSources) do
			table.clear(sources)
		end
		table.clear(self.HeldSources)
	end

	if self.Bindings then
		table.clear(self.Bindings)
	end

	self.Actions = nil
	self.Requests = nil
	self.HeldSources = nil
	self.Bindings = nil
end

return InputController
