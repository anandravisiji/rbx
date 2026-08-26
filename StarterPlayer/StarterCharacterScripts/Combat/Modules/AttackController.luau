-- AttackController.lua
-- StarterCharacterScripts.Combat.Modules
-- Module

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local CombatEnums =
	require(
		Shared:WaitForChild("CombatEnums")
	)

--------------------------------------------------
-- Animation Markers
--------------------------------------------------

local MARKERS = {

	HitStart = "HitStart",

	HitEnd = "HitEnd",

	ComboWindow = "ComboWindow",

	Recover = "Recover",

}

--------------------------------------------------
-- Controller
--------------------------------------------------

local AttackController = {}
AttackController.__index = AttackController

--------------------------------------------------
-- Constructor
--------------------------------------------------

function AttackController.new(
	characterState,
	stateMachine,
	inputController,
	weaponController,
	comboController,
	animationController,
	hitboxController,
	combatModeController,
	config
)

	local self =
		setmetatable(
			{},
			AttackController
		)

	self.CharacterState =
		characterState

	self.StateMachine =
		stateMachine

	self.Input =
		inputController

	self.Weapon =
		weaponController

	self.Combo =
		comboController

	self.Animation =
		animationController

	self.Hitbox =
		hitboxController

	self.CombatMode =
		combatModeController

	self.Config =
		config

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.ComboWindowOpen =
		false

	--------------------------------------------------
	-- ATTACK VERSION
	--------------------------------------------------
	--
	-- Every new attack sequence gets a new version.
	--
	-- When stunned:
	--
	--     AttackVersion += 1
	--
	-- Anything belonging to the old attack becomes
	-- invalid.
	--

	self.AttackVersion =
		0

	--------------------------------------------------
	-- MARKER CONNECTION
	--------------------------------------------------

	self.MarkerConnection =
		self.Animation
		:GetMarkerReachedSignal()
		:Connect(
			function(marker)

				self:OnAnimationMarker(
					marker
				)

			end
		)

	return self

end

--------------------------------------------------
-- IS STUNNED
--------------------------------------------------

function AttackController:IsStunned()

	return self.CharacterState:IsStunned()

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function AttackController:Update(dt)

	--------------------------------------------------
	-- STUNNED
	--------------------------------------------------
	--
	-- M1 is completely ignored while stunned.
	--

	if self:IsStunned() then

		--------------------------------------------------
		-- Also make sure stale buffer cannot survive.
		--------------------------------------------------

		self.ComboWindowOpen =
			false

		self.CharacterState:SetAttackBuffer(
			false
		)

		return

	end

	--------------------------------------------------
	-- ATTACK INPUT
	--------------------------------------------------

	if not self.Input:ConsumeAction(
		CombatEnums.Action.Attack
		) then

		return

	end

	--------------------------------------------------
	-- Check stun again
	--------------------------------------------------
	--
	-- This protects against state changes occurring
	-- between input consumption and attack creation.
	--

	if self:IsStunned() then

		return

	end

	--------------------------------------------------
	-- START NEW ATTACK
	--------------------------------------------------

	if not self.CharacterState:IsAttacking() then

		if self:CanAttack() then

			self:BeginAttack()

		end

		return

	end

	--------------------------------------------------
	-- ATTACK BUFFER
	--------------------------------------------------

	--------------------------------------------------
	-- Never buffer an attack while stunned.
	--------------------------------------------------

	if self:IsStunned() then

		self.CharacterState:SetAttackBuffer(
			false
		)

		return

	end

	if not self.CharacterState:GetAttackBuffer()
		and not self.Combo:IsLastCombo() then

		self.CharacterState:SetAttackBuffer(
			true
		)

	end

	--------------------------------------------------
	-- COMBO WINDOW
	--------------------------------------------------

	if self.ComboWindowOpen then

		self:TryChainAttack()

	end

end

--------------------------------------------------
-- CAN ATTACK
--------------------------------------------------

function AttackController:CanAttack()

	--------------------------------------------------
	-- Global attack enabled
	--------------------------------------------------

	if not self.Config.Attack.Enabled then

		return false

	end

	--------------------------------------------------
	-- Dead
	--------------------------------------------------

	if self.CharacterState:IsDead() then

		return false

	end

	--------------------------------------------------
	-- STUNNED
	--------------------------------------------------

	if self.CharacterState:IsStunned() then

		return false

	end

	--------------------------------------------------
	-- RAGDOLL
	--------------------------------------------------

	if self.CharacterState:IsRagdolled() then

		return false

	end

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	if self.CharacterState:IsBlocking() then

		return false

	end

	--------------------------------------------------
	-- ALREADY ATTACKING
	--------------------------------------------------

	if self.CharacterState:IsAttacking() then

		return false

	end

	return true

end

--------------------------------------------------
-- BEGIN ATTACK
--------------------------------------------------

function AttackController:BeginAttack()

	--------------------------------------------------
	-- FINAL STUN CHECK
	--------------------------------------------------
	--
	-- This is intentionally duplicated.
	--
	-- BeginAttack is the actual attack boundary.
	--

	if self:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Activate / Refresh Combat Mode
	--------------------------------------------------

	if self.CombatMode then

		self.CombatMode:Refresh()

	end

	--------------------------------------------------
	-- NEW ATTACK VERSION
	--------------------------------------------------

	self.AttackVersion += 1

	--------------------------------------------------
	-- Reset Combo Window
	--------------------------------------------------

	self.ComboWindowOpen =
		false

	--------------------------------------------------
	-- Clear Attack Buffer
	--------------------------------------------------

	self.CharacterState:SetAttackBuffer(
		false
	)

	--------------------------------------------------
	-- Set Attacking
	--------------------------------------------------

	self.CharacterState:SetAttacking(
		true
	)

	--------------------------------------------------
	-- Combat State
	--------------------------------------------------

	self.StateMachine:SetState(
		CombatEnums.State.Attack
	)

	--------------------------------------------------
	-- Play Combo
	--------------------------------------------------

	self:PlayCombo()

end

--------------------------------------------------
-- PLAY COMBO
--------------------------------------------------

function AttackController:PlayCombo()

	--------------------------------------------------
	-- Do not play another combo while stunned.
	--

	if self:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Must still be attacking.
	--

	if not self.CharacterState:IsAttacking() then

		return

	end

	--------------------------------------------------
	-- Advance combo
	--

	local comboIndex =
		self.Combo:AdvanceCombo()

	self.Animation:PlayAttack(
		comboIndex
	)

end

--------------------------------------------------
-- END ATTACK
--------------------------------------------------

function AttackController:EndAttack()

	--------------------------------------------------
	-- STUN PROTECTION
	--------------------------------------------------
	--
	-- If stun happened before Recover/EndAttack,
	-- do not transition back to Idle.
	--

	if self:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Stop Hitbox
	--------------------------------------------------

	self.Hitbox:StopAttackHitbox()

	--------------------------------------------------
	-- Reset Attack State
	--------------------------------------------------

	self.ComboWindowOpen =
		false

	self.CharacterState:SetAttackBuffer(
		false
	)

	self.CharacterState:SetAttacking(
		false
	)

	--------------------------------------------------
	-- Reset Combo If Finished
	--------------------------------------------------

	if self.Combo:IsLastCombo() then

		self.Combo:ResetCombo()

	end

	--------------------------------------------------
	-- Return To Combat Idle
	--------------------------------------------------

	self.StateMachine:SetState(
		CombatEnums.State.Idle
	)

end

--------------------------------------------------
-- CANCEL ATTACK
--------------------------------------------------

function AttackController:CancelAttack()

	--------------------------------------------------
	-- Invalidate EVERYTHING belonging to the
	-- current attack.
	--

	self.AttackVersion += 1

	--------------------------------------------------
	-- Close combo window FIRST.
	--

	self.ComboWindowOpen =
		false

	--------------------------------------------------
	-- Clear buffered M1 FIRST.
	--

	self.CharacterState:SetAttackBuffer(
		false
	)

	--------------------------------------------------
	-- Stop hitbox.
	--

	self.Hitbox:StopAttackHitbox()

	--------------------------------------------------
	-- Clear attacking state.
	--

	self.CharacterState:SetAttacking(
		false
	)

	--------------------------------------------------
	-- Reset combo.
	--
	-- This prevents the next attack after stun from
	-- inheriting an old combo sequence.
	--

	self.Combo:ResetCombo()

	--------------------------------------------------
	-- Stop attack animation.
	--
	-- AnimationController is responsible for actually
	-- interrupting the track.
	--

	self.Animation:StopActionTrack(
		0.05
	)

	--------------------------------------------------
	-- Combat state
	--

	self.StateMachine:SetState(
		CombatEnums.State.Stunned
	)

end

--------------------------------------------------
-- END STUN
--
-- Called when the server clears the Stunned
-- attribute.
--
-- CancelAttack() is the only place that puts the
-- combat StateMachine into CombatEnums.State.Stunned.
-- Nothing was ever taking it back out, so combat
-- idle (and anything else gated on combat state)
-- stayed broken until the next attack forced a
-- transition. This is the matching "exit" for that
-- transition.
--------------------------------------------------

function AttackController:EndStun()

	if self.StateMachine:GetState()
		~= CombatEnums.State.Stunned then

		return

	end

	self.StateMachine:SetState(
		CombatEnums.State.Idle
	)

end

--------------------------------------------------
-- ANIMATION MARKER DISPATCHER
--------------------------------------------------

function AttackController:OnAnimationMarker(
	marker
)

	--------------------------------------------------
	-- Ignore ALL markers while stunned.
	--

	if self:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Ignore markers when not attacking.
	--

	if not self.CharacterState:IsAttacking() then

		return

	end

	--------------------------------------------------
	-- Dispatch
	--

	if marker ==
		MARKERS.HitStart then

		self:OnHitStart()

	elseif marker ==
		MARKERS.HitEnd then

		self:OnHitEnd()

	elseif marker ==
		MARKERS.ComboWindow then

		self:OnComboWindow()

	elseif marker ==
		MARKERS.Recover then

		self:OnRecover()

	end

end

--------------------------------------------------
-- HIT START
--------------------------------------------------

function AttackController:OnHitStart()

	--------------------------------------------------
	-- STUN CHECK
	--

	if self:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Attack check
	--

	if not self.CharacterState:IsAttacking() then

		return

	end

	--------------------------------------------------
	-- Start hitbox
	--

	self.Hitbox:StartAttackHitbox()

end

--------------------------------------------------
-- HIT END
--------------------------------------------------

function AttackController:OnHitEnd()

	--------------------------------------------------
	-- Always stop hitbox.
	--

	self.Hitbox:StopAttackHitbox()

end

--------------------------------------------------
-- COMBO WINDOW
--------------------------------------------------

function AttackController:OnComboWindow()

	--------------------------------------------------
	-- STUN
	--

	if self:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Attack check
	--

	if not self.CharacterState:IsAttacking() then

		return

	end

	--------------------------------------------------
	-- Last combo
	--

	if self.Combo:IsLastCombo() then

		return

	end

	--------------------------------------------------
	-- Open window
	--

	self.ComboWindowOpen =
		true

	--------------------------------------------------
	-- Buffered Attack
	--

	if self.CharacterState:GetAttackBuffer() then

		self:TryChainAttack()

	end

end

--------------------------------------------------
-- RECOVER
--------------------------------------------------

function AttackController:OnRecover()

	--------------------------------------------------
	-- STUN
	--

	if self:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Attack check
	--

	if not self.CharacterState:IsAttacking() then

		return

	end

	--------------------------------------------------
	-- Final Combo
	--

	if self.Combo:IsLastCombo() then

		self:EndAttack()

		return

	end

	--------------------------------------------------
	-- Buffered Combo
	--

	if self.CharacterState:GetAttackBuffer() then

		self:TryChainAttack()

	else

		self:EndAttack()

	end

end

--------------------------------------------------
-- TRY CHAIN ATTACK
--------------------------------------------------

function AttackController:TryChainAttack()

	--------------------------------------------------
	-- STUN
	--

	if self:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Attack check
	--

	if not self.CharacterState:IsAttacking() then

		return

	end

	--------------------------------------------------
	-- Window check
	--

	if not self.ComboWindowOpen then

		return

	end

	--------------------------------------------------
	-- Buffer check
	--

	if not self.CharacterState:GetAttackBuffer() then

		return

	end

	--------------------------------------------------
	-- Consume Window
	--

	self.ComboWindowOpen =
		false

	self.CharacterState:SetAttackBuffer(
		false
	)

	--------------------------------------------------
	-- Play Next Combo
	--

	self:PlayCombo()

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function AttackController:Destroy()

	--------------------------------------------------
	-- Stop active hitbox
	--

	self.Hitbox:StopAttackHitbox()

	--------------------------------------------------
	-- Disconnect marker
	--

	if self.MarkerConnection then

		self.MarkerConnection:Disconnect()

		self.MarkerConnection = nil

	end

	--------------------------------------------------
	-- References
	--

	self.CharacterState = nil

	self.StateMachine = nil

	self.Input = nil

	self.Weapon = nil

	self.Combo = nil

	self.Animation = nil

	self.Hitbox = nil

	self.CombatMode = nil

	self.Config = nil

end

return AttackController