-- StateMachine.lua
-- StarterCharacterScripts.SharedCharacter
-- Module

local StateMachine = {}
StateMachine.__index = StateMachine

--------------------------------------------------
-- Constructor
--------------------------------------------------

function StateMachine.new()

	local self =
		setmetatable(
			{},
			StateMachine
		)

	--------------------------------------------------
	-- State
	--------------------------------------------------

	self.State =
		nil

	self.PreviousState =
		nil

	--------------------------------------------------
	-- Mode
	--
	-- Mode is independent from State.
	--
	-- Example:
	--
	-- Normal + Idle
	-- Normal + Walk
	-- Combat + Idle
	-- Combat + Attack
	--------------------------------------------------

	self.Mode =
		nil

	self.PreviousMode =
		nil

	--------------------------------------------------
	-- Signals
	--------------------------------------------------

	self.StateChanged =
		Instance.new("BindableEvent")

	self.ModeChanged =
		Instance.new("BindableEvent")

	return self

end

--------------------------------------------------
-- STATE
--------------------------------------------------

--------------------------------------------------
-- Get State
--------------------------------------------------

function StateMachine:GetState()

	return self.State

end

--------------------------------------------------
-- Get Previous State
--------------------------------------------------

function StateMachine:GetPreviousState()

	return self.PreviousState

end

--------------------------------------------------
-- Is State
--------------------------------------------------

function StateMachine:Is(state)

	return self.State == state

end

--------------------------------------------------
-- Has State
--------------------------------------------------

function StateMachine:HasState()

	return self.State ~= nil

end

--------------------------------------------------
-- Set State
--------------------------------------------------

function StateMachine:SetState(state)

	if state == nil then

		return false

	end

	--------------------------------------------------
	-- No Transition
	--------------------------------------------------

	if self.State == state then

		return false

	end

	--------------------------------------------------
	-- Save Previous State
	--------------------------------------------------

	local oldState =
		self.State

	self.PreviousState =
		oldState

	--------------------------------------------------
	-- Apply State
	--------------------------------------------------

	self.State =
		state

	--------------------------------------------------
	-- Notify
	--------------------------------------------------

	if self.StateChanged then

		self.StateChanged:Fire(
			oldState,
			state
		)

	end

	return true

end

--------------------------------------------------
-- Force State
--------------------------------------------------

function StateMachine:ForceState(state)

	if state == nil then

		return false

	end

	local oldState =
		self.State

	self.PreviousState =
		oldState

	self.State =
		state

	if self.StateChanged then

		self.StateChanged:Fire(
			oldState,
			state
		)

	end

	return true

end

--------------------------------------------------
-- MODE
--------------------------------------------------

--------------------------------------------------
-- Get Mode
--------------------------------------------------

function StateMachine:GetMode()

	return self.Mode

end

--------------------------------------------------
-- Get Previous Mode
--------------------------------------------------

function StateMachine:GetPreviousMode()

	return self.PreviousMode

end

--------------------------------------------------
-- Is Mode
--------------------------------------------------

function StateMachine:IsMode(mode)

	return self.Mode == mode

end

--------------------------------------------------
-- Has Mode
--------------------------------------------------

function StateMachine:HasMode()

	return self.Mode ~= nil

end

--------------------------------------------------
-- Set Mode
--------------------------------------------------

function StateMachine:SetMode(mode)

	if mode == nil then

		return false

	end

	--------------------------------------------------
	-- No Transition
	--------------------------------------------------

	if self.Mode == mode then

		return false

	end

	--------------------------------------------------
	-- Save Previous Mode
	--------------------------------------------------

	local oldMode =
		self.Mode

	self.PreviousMode =
		oldMode

	--------------------------------------------------
	-- Apply Mode
	--------------------------------------------------

	self.Mode =
		mode

	--------------------------------------------------
	-- Notify
	--------------------------------------------------

	if self.ModeChanged then

		self.ModeChanged:Fire(
			oldMode,
			mode
		)

	end

	return true

end

--------------------------------------------------
-- SIGNALS
--------------------------------------------------

--------------------------------------------------
-- State Changed
--------------------------------------------------

function StateMachine:GetStateChangedSignal()

	if not self.StateChanged then

		return nil

	end

	return self.StateChanged.Event

end

--------------------------------------------------
-- Mode Changed
--------------------------------------------------

function StateMachine:GetModeChangedSignal()

	if not self.ModeChanged then

		return nil

	end

	return self.ModeChanged.Event

end

--------------------------------------------------
-- RESET
--------------------------------------------------

--------------------------------------------------
-- Reset State
--------------------------------------------------

function StateMachine:ResetState()

	if self.State == nil then

		return false

	end

	local oldState =
		self.State

	self.PreviousState =
		oldState

	self.State =
		nil

	if self.StateChanged then

		self.StateChanged:Fire(
			oldState,
			nil
		)

	end

	return true

end

--------------------------------------------------
-- Reset Mode
--------------------------------------------------

function StateMachine:ResetMode()

	if self.Mode == nil then

		return false

	end

	local oldMode =
		self.Mode

	self.PreviousMode =
		oldMode

	self.Mode =
		nil

	if self.ModeChanged then

		self.ModeChanged:Fire(
			oldMode,
			nil
		)

	end

	return true

end

--------------------------------------------------
-- Reset Everything
--------------------------------------------------

function StateMachine:Reset()

	self:ResetState()

	self:ResetMode()

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function StateMachine:Destroy()

	--------------------------------------------------
	-- Destroy Signals
	--------------------------------------------------

	if self.StateChanged then

		self.StateChanged:Destroy()

		self.StateChanged =
			nil

	end

	if self.ModeChanged then

		self.ModeChanged:Destroy()

		self.ModeChanged =
			nil

	end

	--------------------------------------------------
	-- Clear State
	--------------------------------------------------

	self.State =
		nil

	self.PreviousState =
		nil

	self.Mode =
		nil

	self.PreviousMode =
		nil

end

return StateMachine

