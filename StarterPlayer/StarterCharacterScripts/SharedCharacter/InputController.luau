-- InputController.lua
-- StarterCharacterScripts.SharedCharacter
-- Module

local InputController = {}
InputController.__index = InputController

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local UserInputService =
	game:GetService("UserInputService")

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function InputController.new()

	local self =
		setmetatable(
			{},
			InputController
		)

	--------------------------------------------------
	-- BINDINGS
	--------------------------------------------------

	self.Keybinds = {}

	--------------------------------------------------
	-- INPUT STATE
	--------------------------------------------------

	-- Held actions
	self.Actions = {}

	-- Pressed this frame
	self.Pressed = {}

	-- Released this frame
	self.Released = {}

	-- Number of times pressed
	self.InputQueue = {}

	--------------------------------------------------
	-- BLOCKED ACTIONS
	--------------------------------------------------
	--
	-- An action can be temporarily blocked by
	-- another system.
	--
	-- Example:
	--
	--     Stunned
	--         ↓
	--     Attack = blocked
	--
	-- The InputController will completely discard
	-- new presses for that action.
	--

	self.BlockedActions = {}

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Started = false

	self.InputBeganConnection = nil
	self.InputEndedConnection = nil

	return self

end

--------------------------------------------------
-- INPUT ENUM
--------------------------------------------------

function InputController:GetInputEnum(input)

	--------------------------------------------------
	-- Keyboard / Gamepad
	--------------------------------------------------

	if input.KeyCode ~= Enum.KeyCode.Unknown then

		return input.KeyCode

	end

	--------------------------------------------------
	-- Mouse / Other Input
	--------------------------------------------------

	return input.UserInputType

end

--------------------------------------------------
-- BIND ACTION
--------------------------------------------------

function InputController:BindAction(
	action,
	inputEnum
)

	if not action then

		warn(
			"InputController:BindAction() received nil action."
		)

		return

	end

	if not inputEnum then

		warn(
			"InputController:BindAction() received nil input."
		)

		return

	end

	--------------------------------------------------
	-- Existing Binding
	--------------------------------------------------

	local existing =
		self.Keybinds[inputEnum]

	if existing
		and existing ~= action then

		warn(
			(
				"Input %s was already bound to %s. Rebinding to %s."
			):format(
				tostring(inputEnum),
				tostring(existing),
				tostring(action)
			)
		)

	end

	--------------------------------------------------
	-- Bind
	--------------------------------------------------

	self.Keybinds[inputEnum] =
		action

end

--------------------------------------------------
-- UNBIND ACTION
--------------------------------------------------

function InputController:UnbindAction(
	inputEnum
)

	self.Keybinds[inputEnum] = nil

end

--------------------------------------------------
-- BLOCK ACTION
--------------------------------------------------
--
-- When blocked:
--
--     HandleInputBegan()
--         ↓
--     input is ignored
--
-- Any old queued input is also removed.
--
--------------------------------------------------

function InputController:SetActionBlocked(
	action,
	blocked
)

	if not action then
		return
	end

	if blocked then

		self.BlockedActions[action] =
			true

		--------------------------------------------------
		-- Remove any input that was already queued.
		--
		-- This is critical for stun.
		--------------------------------------------------

		self.InputQueue[action] =
			nil

		self.Pressed[action] =
			nil

		self.Actions[action] =
			false

	else

		self.BlockedActions[action] =
			nil

	end

end

--------------------------------------------------
-- IS ACTION BLOCKED
--------------------------------------------------

function InputController:IsActionBlocked(
	action
)

	return self.BlockedActions[action] ==
		true

end

--------------------------------------------------
-- HELD
--------------------------------------------------

function InputController:IsActionActive(
	action
)

	return self.Actions[action] ==
		true

end

--------------------------------------------------
-- PRESSED
--------------------------------------------------

function InputController:WasActionPressed(
	action
)

	return self.Pressed[action] ==
		true

end

--------------------------------------------------
-- RELEASED
--------------------------------------------------

function InputController:WasActionReleased(
	action
)

	return self.Released[action] ==
		true

end

--------------------------------------------------
-- CONSUME QUEUED ACTION
--------------------------------------------------

function InputController:ConsumeAction(
	action
)

	--------------------------------------------------
	-- Blocked actions can never be consumed.
	--------------------------------------------------

	if self:IsActionBlocked(action) then

		--------------------------------------------------
		-- Safety:
		-- remove anything that somehow entered the
		-- queue before blocking.
		--------------------------------------------------

		self.InputQueue[action] =
			nil

		return false

	end

	--------------------------------------------------
	-- Queue
	--------------------------------------------------

	local amount =
		self.InputQueue[action]

	if amount
		and amount > 0 then

		amount -= 1

		if amount > 0 then

			self.InputQueue[action] =
				amount

		else

			self.InputQueue[action] =
				nil

		end

		return true

	end

	return false

end

--------------------------------------------------
-- CLEAR FRAME
--------------------------------------------------
--
-- Called by owner AFTER all movement/combat systems
-- have updated.
--
--------------------------------------------------

function InputController:ClearFrame()

	table.clear(
		self.Pressed
	)

	table.clear(
		self.Released
	)

end

--------------------------------------------------
-- RESET STATE
--------------------------------------------------

function InputController:Reset()

	table.clear(
		self.Actions
	)

	table.clear(
		self.Pressed
	)

	table.clear(
		self.Released
	)

	table.clear(
		self.InputQueue
	)

	--------------------------------------------------
	-- BlockedActions is intentionally NOT cleared
	-- here.
	--
	-- Blocking is a gameplay state controlled by the
	-- combat/movement system.
	--------------------------------------------------

end

--------------------------------------------------
-- INPUT BEGAN
--------------------------------------------------

function InputController:HandleInputBegan(
	input,
	processed
)

	--------------------------------------------------
	-- Ignore Roblox-processed input
	--------------------------------------------------

	if processed then
		return
	end

	--------------------------------------------------
	-- Find Action
	--------------------------------------------------

	local inputEnum =
		self:GetInputEnum(input)

	local action =
		self.Keybinds[inputEnum]

	if not action then
		return
	end

	--------------------------------------------------
	-- ACTION BLOCKED
	--------------------------------------------------
	--
	-- IMPORTANT:
	--
	-- We reject the input BEFORE modifying:
	--
	--     Actions
	--     Pressed
	--     InputQueue
	--
	-- Therefore a blocked M1 can never become a
	-- queued attack.
	--

	if self:IsActionBlocked(action) then

		return

	end

	--------------------------------------------------
	-- HELD
	--------------------------------------------------

	self.Actions[action] =
		true

	--------------------------------------------------
	-- PRESSED THIS FRAME
	--------------------------------------------------

	self.Pressed[action] =
		true

	--------------------------------------------------
	-- QUEUE
	--------------------------------------------------

	self.InputQueue[action] =
		(
			self.InputQueue[action]
			or 0
		) + 1

end

--------------------------------------------------
-- INPUT ENDED
--------------------------------------------------

function InputController:HandleInputEnded(
	input
)

	--------------------------------------------------
	-- Find Action
	--------------------------------------------------

	local inputEnum =
		self:GetInputEnum(input)

	local action =
		self.Keybinds[inputEnum]

	if not action then
		return
	end

	--------------------------------------------------
	-- HELD
	--------------------------------------------------

	self.Actions[action] =
		false

	--------------------------------------------------
	-- RELEASED THIS FRAME
	--------------------------------------------------

	self.Released[action] =
		true

end

--------------------------------------------------
-- START
--------------------------------------------------

function InputController:Start()

	if self.Started then
		return
	end

	--------------------------------------------------
	-- Clean State
	--------------------------------------------------

	self:Reset()

	--------------------------------------------------
	-- Lifecycle
	--------------------------------------------------

	self.Started =
		true

	--------------------------------------------------
	-- INPUT BEGAN
	--------------------------------------------------

	self.InputBeganConnection =
		UserInputService.InputBegan:Connect(
			function(
				input,
				processed
			)

				self:HandleInputBegan(
					input,
					processed
				)

			end
		)

	--------------------------------------------------
	-- INPUT ENDED
	--------------------------------------------------

	self.InputEndedConnection =
		UserInputService.InputEnded:Connect(
			function(input)

				self:HandleInputEnded(
					input
				)

			end
		)

end

--------------------------------------------------
-- STOP
--------------------------------------------------

function InputController:Stop()

	if not self.Started then
		return
	end

	--------------------------------------------------
	-- Disconnect
	--------------------------------------------------

	if self.InputBeganConnection then

		self.InputBeganConnection:Disconnect()

		self.InputBeganConnection =
			nil

	end

	if self.InputEndedConnection then

		self.InputEndedConnection:Disconnect()

		self.InputEndedConnection =
			nil

	end

	--------------------------------------------------
	-- Clear Input State
	--------------------------------------------------

	self:Reset()

	--------------------------------------------------
	-- Lifecycle
	--------------------------------------------------

	self.Started =
		false

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function InputController:Destroy()

	self:Stop()

	table.clear(
		self.Keybinds
	)

	table.clear(
		self.BlockedActions
	)

end

return InputController