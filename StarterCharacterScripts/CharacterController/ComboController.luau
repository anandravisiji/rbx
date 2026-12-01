-- ComboController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

--------------------------------------------------
-- SHARED
--------------------------------------------------

local ReplicatedStorage =
	game:GetService(
		"ReplicatedStorage"
	)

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

local CombatConfig =
	require(
		Shared:WaitForChild(
			"CombatConfig"
		)
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local ComboController = {}

ComboController.__index =
	ComboController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function ComboController.new(
	characterState,
	combatStateMachine
)

	assert(
		characterState,
		"ComboController requires CharacterState"
	)

	assert(
		combatStateMachine,
		"ComboController requires CombatStateMachine"
	)

	local self =
		setmetatable(
			{},
			ComboController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.CombatStateMachine =
		combatStateMachine

	--------------------------------------------------
	-- COMBO
	--------------------------------------------------

	self.MaxCombo =
		5

	self.CurrentIndex =
		0

	--------------------------------------------------
	-- INPUT / TRANSITION
	--------------------------------------------------

	-- True when the player has requested the next
	-- attack during the current attack animation.
	self.Buffered =
		false

	-- True once the current attack reaches the
	-- ComboWindow marker.
	--
	-- This does NOT mean input is allowed.
	-- Input is allowed throughout the attack.
	--
	-- It means the current attack has reached the
	-- earliest point where it may transition into
	-- the next attack.
	self.ComboWindowOpen =
		false

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Active =
		false

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- GET CURRENT INDEX
--------------------------------------------------

function ComboController:GetCurrentIndex()

	if self.Destroyed then
		return nil
	end

	return self.CurrentIndex

end

--------------------------------------------------
-- GET NEXT INDEX
--------------------------------------------------

function ComboController:GetNextIndex()

	if self.Destroyed then
		return nil
	end

	if self.CurrentIndex <= 0 then
		return 1
	end

	if self.CurrentIndex >= self.MaxCombo then
		return nil
	end

	return self.CurrentIndex + 1

end

--------------------------------------------------
-- IS ACTIVE
--------------------------------------------------

function ComboController:IsActive()

	if self.Destroyed then
		return false
	end

	return self.Active

end

--------------------------------------------------
-- IS BUFFERED
--------------------------------------------------

function ComboController:IsBuffered()

	if self.Destroyed then
		return false
	end

	return self.Buffered

end

--------------------------------------------------
-- IS COMBO WINDOW OPEN
--------------------------------------------------

function ComboController:IsComboWindowOpen()

	if self.Destroyed then
		return false
	end

	return self.ComboWindowOpen

end

--------------------------------------------------
-- CAN START COMBO
--------------------------------------------------

function ComboController:CanStart()

	if self.Destroyed then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	if self.Active then
		return false
	end

	--------------------------------------------------
	-- COMBAT STATE
	--------------------------------------------------

	local state =
		self.CombatStateMachine:GetState()

	if state ~= CombatEnums.State.Idle then
		return false
	end

	return true

end

--------------------------------------------------
-- CAN BUFFER NEXT
--------------------------------------------------
--
-- M1 can be requested at ANY point during the
-- current attack animation.
--
-- ComboWindowOpen is intentionally NOT checked here.
--
-- Before ComboWindow:
--     input is stored as a buffer.
--
-- At / after ComboWindow:
--     input can cause an immediate transition.
--------------------------------------------------

function ComboController:CanBuffer()

	if self.Destroyed then
		return false
	end

	if not self.Active then
		return false
	end

	if self.CurrentIndex >= self.MaxCombo then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	return true

end

--------------------------------------------------
-- START COMBO
--------------------------------------------------
--
-- Starts attack 1.
--
-- AttackController is responsible for actually
-- playing the attack animation.
--
-- ComboController only establishes the combo index.
--------------------------------------------------

function ComboController:Start()

	if self.Destroyed then
		return nil
	end

	if not self:CanStart() then
		return nil
	end

	--------------------------------------------------
	-- RESET
	--------------------------------------------------

	self.CurrentIndex =
		1

	self.Buffered =
		false

	self.ComboWindowOpen =
		false

	self.Active =
		true

	--------------------------------------------------
	-- ATTACK CONTEXT
	--------------------------------------------------

	self.CharacterState:SetAttackIndex(
		self.CurrentIndex
	)

	self.CharacterState:SetAttackPhase(
		CombatEnums.AttackPhase.None
	)

	return self.CurrentIndex

end

--------------------------------------------------
-- REQUEST NEXT
--------------------------------------------------
--
-- Called whenever the player presses M1 while
-- a combo is already active.
--
-- BEFORE ComboWindow:
--     Store the request.
--
-- AT / AFTER ComboWindow:
--     The transition point has been reached,
--     so tell the caller to immediately transition.
--
-- Returns:
--
--     true
--         A next attack should start immediately.
--
--     false
--         Nothing should happen yet.
--
-- The actual animation transition remains the
-- responsibility of AttackController.
--------------------------------------------------

function ComboController:RequestNext()

	if self.Destroyed then
		return false
	end

	if not self:CanBuffer() then
		return false
	end

	--------------------------------------------------
	-- COMBO WINDOW ALREADY REACHED
	--------------------------------------------------

	if self.ComboWindowOpen then

		self.Buffered =
			true

		return true

	end

	--------------------------------------------------
	-- BEFORE COMBO WINDOW
	--------------------------------------------------

	self.Buffered =
		true

	return false

end

--------------------------------------------------
-- BUFFER NEXT
--------------------------------------------------
--
-- Compatibility method.
--
-- Stores the next attack request but does not
-- immediately transition.
--
-- RequestNext() should normally be used by
-- AttackController.
--------------------------------------------------

function ComboController:BufferNext()

	if self.Destroyed then
		return false
	end

	if not self:CanBuffer() then
		return false
	end

	self.Buffered =
		true

	return true

end

--------------------------------------------------
-- OPEN COMBO WINDOW
--------------------------------------------------
--
-- Called by AttackController when the animation
-- reaches the "ComboWindow" marker.
--
-- This marks the earliest point where the current
-- attack may transition into the next attack.
--
-- It does NOT itself consume the buffer.
--------------------------------------------------

function ComboController:OpenComboWindow()

	if self.Destroyed then
		return false
	end

	if not self.Active then
		return false
	end

	if self.CurrentIndex >= self.MaxCombo then
		return false
	end

	self.ComboWindowOpen =
		true

	return true

end

--------------------------------------------------
-- CLOSE COMBO WINDOW
--------------------------------------------------
--
-- Called when the current attack passes beyond
-- the transition point.
--------------------------------------------------

function ComboController:CloseComboWindow()

	if self.Destroyed then
		return false
	end

	self.ComboWindowOpen =
		false

	return true

end

--------------------------------------------------
-- CONSUME BUFFER
--------------------------------------------------
--
-- Advances the combo exactly once.
--
-- This should only be called when AttackController
-- has decided that the next attack should actually
-- begin.
--------------------------------------------------

function ComboController:ConsumeBuffer()

	if self.Destroyed then
		return nil
	end

	if not self.Buffered then
		return nil
	end

	if self.CurrentIndex >= self.MaxCombo then

		self.Buffered =
			false

		self.ComboWindowOpen =
			false

		return nil

	end

	--------------------------------------------------
	-- CONSUME REQUEST
	--------------------------------------------------

	self.Buffered =
		false

	self.ComboWindowOpen =
		false

	--------------------------------------------------
	-- ADVANCE INDEX
	--------------------------------------------------

	self.CurrentIndex += 1

	--------------------------------------------------
	-- UPDATE ATTACK CONTEXT
	--------------------------------------------------

	self.CharacterState:SetAttackIndex(
		self.CurrentIndex
	)

	self.CharacterState:SetAttackPhase(
		CombatEnums.AttackPhase.None
	)

	return self.CurrentIndex

end

--------------------------------------------------
-- HAS NEXT ATTACK
--------------------------------------------------

function ComboController:HasNextAttack()

	if self.Destroyed then
		return false
	end

	return self.CurrentIndex > 0
		and self.CurrentIndex < self.MaxCombo

end

--------------------------------------------------
-- IS FINAL ATTACK
--------------------------------------------------

function ComboController:IsFinalAttack()

	if self.Destroyed then
		return false
	end

	return self.CurrentIndex == self.MaxCombo

end

--------------------------------------------------
-- FINISH COMBO
--------------------------------------------------
--
-- Called after the current attack has completely
-- finished and no continuation exists.
--------------------------------------------------

function ComboController:Finish()

	if self.Destroyed then
		return false
	end

	self.Active =
		false

	self.Buffered =
		false

	self.ComboWindowOpen =
		false

	--------------------------------------------------
	-- CLEAR ATTACK CONTEXT
	--------------------------------------------------

	self.CharacterState:ClearAttackContext()

	self.CurrentIndex =
		0

	return true

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function ComboController:Reset()

	if self.Destroyed then
		return false
	end

	self.Active =
		false

	self.Buffered =
		false

	self.ComboWindowOpen =
		false

	self.CurrentIndex =
		0

	self.CharacterState:ClearAttackContext()

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function ComboController:Destroy()

	if self.Destroyed then
		return
	end

	--------------------------------------------------
	-- RESET
	--------------------------------------------------

	self:Reset()

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		nil

	self.CombatStateMachine =
		nil

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Destroyed =
		true

end

return ComboController