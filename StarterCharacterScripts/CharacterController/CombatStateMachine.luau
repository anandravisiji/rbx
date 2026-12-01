-- CombatStateMachine.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local ReplicatedStorage =
	game:GetService(
		"ReplicatedStorage"
	)

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild(
		"Shared"
	)

local CombatEnums =
	require(
		Shared:WaitForChild(
			"CombatEnums"
		)
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local CombatStateMachine = {}

CombatStateMachine.__index =
	CombatStateMachine

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function CombatStateMachine.new(
	characterState,
	initialState,
	validTransitions
)


	assert(
		characterState,
		"CombatStateMachine requires CharacterState"
	)

	assert(
		initialState ~= nil,
		"CombatStateMachine requires initial state"
	)

	local self =
		setmetatable(
			{},
			CombatStateMachine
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
		"CombatStateChanged"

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

function CombatStateMachine:GetState()

	if self.Destroyed then
		return nil
	end

	return self.CurrentState

end

--------------------------------------------------
-- GET STATE CHANGED SIGNAL
--------------------------------------------------

function CombatStateMachine:GetStateChangedSignal()

	if self.Destroyed then
		return nil
	end

	return self.StateChangedSignal.Event

end

--------------------------------------------------
-- IS STATE
--------------------------------------------------

function CombatStateMachine:Is(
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

function CombatStateMachine:CanTransition(
	newState
)

	if self.Destroyed then
		return false
	end

	if newState == nil then
		return false
	end

	--------------------------------------------------
	-- SAME STATE
	--------------------------------------------------

	if newState == self.CurrentState then
		return false
	end

	--------------------------------------------------
	-- VALID STATE
	--------------------------------------------------

	if not self:_IsValidState(
		newState
		) then

		return false

	end

	--------------------------------------------------
	-- VALID TRANSITION
	--------------------------------------------------

	local transitions =
		self.ValidTransitions[self.CurrentState]

	if not transitions then
		return false
	end

	return transitions[newState] == true

end

--------------------------------------------------
-- VALID STATE
--------------------------------------------------

function CombatStateMachine:_IsValidState(
	state
)

	if self.Destroyed then
		return false
	end

	if not state then
		return false
	end

	--------------------------------------------------
	-- CombatEnums.State is the authoritative list.
	--
	-- This prevents accidental invalid combat states.
	--------------------------------------------------

	for _, validState
		in pairs(
			CombatEnums.State
		)
	do

		if validState == state then
			return true
		end

	end

	return false

end

--------------------------------------------------
-- APPLY STATE
--------------------------------------------------

function CombatStateMachine:_ApplyState(
	newState
)

	if self.Destroyed then
		return false
	end

	self.CurrentState =
		newState

	--------------------------------------------------
	-- IMPORTANT
	--
	-- CombatStateMachine writes ONLY to
	-- CharacterState.CombatState.
	--
	-- It NEVER touches MovementState.
	--------------------------------------------------

	self.CharacterState:_SetCombatState(
		newState
	)

	return true

end

--------------------------------------------------
-- FIRE STATE CHANGED
--------------------------------------------------

function CombatStateMachine:_FireStateChanged(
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
				"[CombatStateMachine] OnStateChanged error:",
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

function CombatStateMachine:TryTransition(
	newState
)

	if self.Destroyed then
		return false
	end

	--------------------------------------------------
	-- VALIDATE
	--------------------------------------------------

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
				"[CombatStateMachine] OnExit error:",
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
				"[CombatStateMachine] OnEnter error:",
				err
			)

		end

	end

	--------------------------------------------------
	-- STATE CHANGED
	--------------------------------------------------

	self:_FireStateChanged(
		newState,
		previousState
	)

	return true

end

--------------------------------------------------
-- FORCE STATE
--
-- Used only when a state must be restored without
-- checking the normal transition table.
--
-- Example:
-- Resetting combat after death.
--------------------------------------------------

function CombatStateMachine:ForceState(
	newState
)

	if self.Destroyed then
		return false
	end

	if not self:_IsValidState(
		newState
		) then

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
				"[CombatStateMachine] OnExit error:",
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
				"[CombatStateMachine] OnEnter error:",
				err
			)

		end

	end

	--------------------------------------------------
	-- SIGNAL
	--------------------------------------------------

	self:_FireStateChanged(
		newState,
		previousState
	)

	return true

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function CombatStateMachine:Reset()

	if self.Destroyed then
		return false
	end

	return self:ForceState(
		CombatEnums.State.Idle
	)

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function CombatStateMachine:Destroy()

	if self.Destroyed then
		return
	end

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

	self.ValidTransitions =
		nil

	self.OnEnter =
		nil

	self.OnExit =
		nil

	self.OnStateChanged =
		nil

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.CurrentState =
		nil

	self.Destroyed =
		true

end

return CombatStateMachine