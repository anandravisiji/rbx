-- StateMachine.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

local StateMachine = {}
StateMachine.__index = StateMachine

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function StateMachine.new(
	characterState,
	initialState,
	validTransitions
)

	assert(
		characterState,
		"StateMachine requires a CharacterState"
	)

	assert(
		initialState ~= nil,
		"StateMachine requires an initial state"
	)

	local self =
		setmetatable(
			{},
			StateMachine
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.CurrentState =
		initialState

	--------------------------------------------------
	-- TRANSITIONS
	--------------------------------------------------

	self.ValidTransitions =
		validTransitions or {}

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Destroyed =
		false

	--------------------------------------------------
	-- CALLBACKS
	--------------------------------------------------

	self.OnEnter =
		nil

	self.OnExit =
		nil

	self.OnStateChanged =
		nil

	--------------------------------------------------
	-- STATE CHANGED SIGNAL
	--------------------------------------------------

	self.StateChangedSignal =
		Instance.new(
			"BindableEvent"
		)

	self.StateChangedSignal.Name =
		"StateChanged"

	--------------------------------------------------
	-- INITIAL STATE
	--------------------------------------------------

	self:_ApplyState(
		initialState
	)

	return self

end

--------------------------------------------------
-- GET STATE
--------------------------------------------------

function StateMachine:GetState()

	if self.Destroyed then
		return nil
	end

	return self.CurrentState

end

--------------------------------------------------
-- GET STATE CHANGED SIGNAL
--------------------------------------------------

function StateMachine:GetStateChangedSignal()

	if self.Destroyed then
		return nil
	end

	return self.StateChangedSignal.Event

end

--------------------------------------------------
-- IS STATE
--------------------------------------------------

function StateMachine:Is(
	state
)

	if self.Destroyed then
		return false
	end

	return self.CurrentState == state

end

--------------------------------------------------
-- CAN TRANSITION
--------------------------------------------------

function StateMachine:CanTransition(
	newState
)

	if self.Destroyed then
		return false
	end

	if newState == nil then
		return false
	end

	if newState == self.CurrentState then
		return false
	end

	local transitions =
		self.ValidTransitions[
	self.CurrentState
	]

	if not transitions then
		return false
	end

	return transitions[newState] == true

end

--------------------------------------------------
-- APPLY STATE
--------------------------------------------------

function StateMachine:_ApplyState(
	newState
)

	self.CurrentState =
		newState

	self.CharacterState:_SetMovementState(
		newState
	)

	return true

end

--------------------------------------------------
-- FIRE STATE CHANGED
--------------------------------------------------

function StateMachine:_FireStateChanged(
	newState,
	previousState
)

	--------------------------------------------------
	-- CALLBACK
	--------------------------------------------------

	if self.OnStateChanged then

		local success, err =
			pcall(
				self.OnStateChanged,
				newState,
				previousState
			)

		if not success then

			warn(
				"[StateMachine] OnStateChanged error:",
				err
			)

		end

	end

	--------------------------------------------------
	-- SIGNAL
	--------------------------------------------------

	if
		self.StateChangedSignal
		and not self.Destroyed
	then
		self.StateChangedSignal:Fire(
			newState,
			previousState
		)

	end

end

--------------------------------------------------
-- TRY TRANSITION
--------------------------------------------------

function StateMachine:TryTransition(
	newState
)

	if self.Destroyed then
		return false
	end

	if not self:CanTransition(
		newState
		) then

		return false

	end

	local previousState =
		self.CurrentState

	--------------------------------------------------
	-- EXIT
	--------------------------------------------------

	if self.OnExit then

		local success, err =
			pcall(
				self.OnExit,
				previousState,
				newState
			)

		if not success then

			warn(
				"[StateMachine] OnExit error:",
				err
			)

		end

	end

	--------------------------------------------------
	-- APPLY
	--------------------------------------------------

	self:_ApplyState(
		newState
	)

	--------------------------------------------------
	-- ENTER
	--------------------------------------------------

	if self.OnEnter then

		local success, err =
			pcall(
				self.OnEnter,
				newState,
				previousState
			)

		if not success then

			warn(
				"[StateMachine] OnEnter error:",
				err
			)

		end

	end

	--------------------------------------------------
	-- CHANGED
	--------------------------------------------------

	self:_FireStateChanged(
		newState,
		previousState
	)

	return true

end

--------------------------------------------------
-- FORCE TRANSITION
--------------------------------------------------

function StateMachine:ForceTransition(
	newState
)

	if self.Destroyed then
		return false
	end

	if newState == nil then
		return false
	end

	local previousState =
		self.CurrentState

	if previousState == newState then
		return true
	end

	--------------------------------------------------
	-- EXIT
	--------------------------------------------------

	if self.OnExit then

		local success, err =
			pcall(
				self.OnExit,
				previousState,
				newState
			)

		if not success then

			warn(
				"[StateMachine] OnExit error:",
				err
			)

		end

	end

	--------------------------------------------------
	-- APPLY
	--------------------------------------------------

	self:_ApplyState(
		newState
	)

	--------------------------------------------------
	-- ENTER
	--------------------------------------------------

	if self.OnEnter then

		local success, err =
			pcall(
				self.OnEnter,
				newState,
				previousState
			)

		if not success then

			warn(
				"[StateMachine] OnEnter error:",
				err
			)

		end

	end

	--------------------------------------------------
	-- CHANGED
	--------------------------------------------------

	self:_FireStateChanged(
		newState,
		previousState
	)

	return true

end

--------------------------------------------------
-- VALID TRANSITIONS
--------------------------------------------------

function StateMachine:SetValidTransitions(
	validTransitions
)

	if self.Destroyed then
		return false
	end

	self.ValidTransitions =
		validTransitions or {}

	return true

end

--------------------------------------------------
-- GET VALID TRANSITIONS
--------------------------------------------------

function StateMachine:GetValidTransitions()

	if self.Destroyed then
		return nil
	end

	return self.ValidTransitions[
	self.CurrentState
	]

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function StateMachine:Destroy()

	if self.Destroyed then
		return
	end

	self.Destroyed =
		true

	--------------------------------------------------
	-- SIGNAL
	--------------------------------------------------

	if self.StateChangedSignal then

		self.StateChangedSignal:Destroy()

		self.StateChangedSignal =
			nil

	end

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		nil

	self.CurrentState =
		nil

	self.ValidTransitions =
		nil

	self.OnEnter =
		nil

	self.OnExit =
		nil

	self.OnStateChanged =
		nil

end

return StateMachine