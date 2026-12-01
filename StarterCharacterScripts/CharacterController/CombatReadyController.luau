-- CombatReadyController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local CombatReadyController = {}

CombatReadyController.__index =
	CombatReadyController

--------------------------------------------------
-- CONFIG
--------------------------------------------------

local READY_DURATION =
	10

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function CombatReadyController.new(
	characterState,
	combatStateMachine
)

	assert(
		characterState,
		"CombatReadyController requires CharacterState"
	)

	assert(
		combatStateMachine,
		"CombatReadyController requires CombatStateMachine"
	)

	local self =
		setmetatable(
			{},
			CombatReadyController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.CombatStateMachine =
		combatStateMachine

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.Active =
		false

	self.TimeRemaining =
		0

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Initialized =
		false

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function CombatReadyController:Initialize()

	if self.Destroyed then
		return false
	end

	if self.Initialized then
		return false
	end

	--------------------------------------------------
	-- INITIAL STATE
	--------------------------------------------------

	self.Active =
		false

	self.TimeRemaining =
		0

	self.CharacterState:
		SetCombatReady(false)

	self.Initialized =
		true

	return true

end

--------------------------------------------------
-- ACTIVATE
--------------------------------------------------
--
-- Activates or refreshes Combat Ready.
--
-- Every new combat activity resets the timer
-- back to READY_DURATION.
--
--------------------------------------------------

function CombatReadyController:Activate()

	if self.Destroyed then
		return false
	end

	if not self.Initialized then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	--------------------------------------------------
	-- ACTIVATE
	--------------------------------------------------

	self.Active =
		true

	--------------------------------------------------
	-- REFRESH TIMER
	--------------------------------------------------

	self.TimeRemaining =
		READY_DURATION

	--------------------------------------------------
	-- CHARACTER STATE
	--------------------------------------------------

	self.CharacterState:
		SetCombatReady(true)
	return true

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function CombatReadyController:Update(
	deltaTime
)

	if self.Destroyed then
		return
	end

	if not self.Initialized then
		return
	end

	if not self.Active then
		return
	end

	--------------------------------------------------
	-- ALIVE CHECK
	--------------------------------------------------

	if not self.CharacterState:IsAlive() then

		self:Cancel()

		return

	end

	--------------------------------------------------
	-- TIMER
	--------------------------------------------------

	self.TimeRemaining -=
		deltaTime

	--------------------------------------------------
	-- EXPIRED
	--------------------------------------------------

	if self.TimeRemaining <= 0 then

		self.Active =
			false

		self.TimeRemaining =
			0

		self.CharacterState:
			SetCombatReady(false)
	end

end

--------------------------------------------------
-- IS READY
--------------------------------------------------

function CombatReadyController:IsReady()

	if self.Destroyed then
		return false
	end

	if not self.Initialized then
		return false
	end

	return self.Active

end

--------------------------------------------------
-- GET TIME REMAINING
--------------------------------------------------

function CombatReadyController:GetTimeRemaining()

	if self.Destroyed then
		return 0
	end

	if not self.Initialized then
		return 0
	end

	return math.max(
		self.TimeRemaining,
		0
	)

end

--------------------------------------------------
-- CANCEL
--------------------------------------------------
--
-- Immediately removes Combat Ready.
--
-- Used for:
--     death
--     stun
--     forced interruption
--     controller shutdown
--
--------------------------------------------------

function CombatReadyController:Cancel()

	if self.Destroyed then
		return false
	end

	self.Active =
		false

	self.TimeRemaining =
		0

	if self.CharacterState then

		self.CharacterState:
			SetCombatReady(false)
	
	end

	return true

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function CombatReadyController:Reset()

	if self.Destroyed then
		return false
	end

	self.Active =
		false

	self.TimeRemaining =
		0

	if self.CharacterState then

		self.CharacterState:
			SetCombatReady(false)

	end
	
	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function CombatReadyController:Destroy()

	if self.Destroyed then
		return
	end

	--------------------------------------------------
	-- CLEAR READY STATE
	--------------------------------------------------

	self:Cancel()

	--------------------------------------------------
	-- CLEAR REFERENCES
	--------------------------------------------------

	self.CharacterState =
		nil

	self.CombatStateMachine =
		nil

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Initialized =
		false

	self.Destroyed =
		true

end

return CombatReadyController