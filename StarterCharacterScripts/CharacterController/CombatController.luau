-- CombatController.lua
-- StarterCharacterScripts.CharacterController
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
local Remotes =
	ReplicatedStorage:
	WaitForChild(
		"Remotes"
	)

local CombatHitEvent =
	Remotes:
	WaitForChild(
		"CombatHitEvent"
	)
local CombatAttackEvent =
	Remotes:
	WaitForChild(
		"CombatAttackEvent"
	)
local AttackVFXEvent =
	Remotes:WaitForChild("AttackVFXEvent")

local AttackVFXLocalEvent =
	Remotes:WaitForChild("AttackVFXLocalEvent")
--------------------------------------------------
-- CONTROLLERS
--------------------------------------------------

local AttackController =
	require(
		script.Parent:WaitForChild(
			"AttackController"
		)
	)

local ComboController =
	require(
		script.Parent:WaitForChild(
			"ComboController"
		)
	)

local HitboxController =
	require(
		script.Parent:WaitForChild(
			"HitboxController"
		)
	)

--------------------------------------------------
-- OPTIONAL CONTROLLERS
--------------------------------------------------

local BlockController = nil
local CombatReadyController = nil
local CombatModeController = nil
local WeaponController = nil

--------------------------------------------------
-- OPTIONAL MODULES
--------------------------------------------------

local BlockModule =
	script.Parent:FindFirstChild(
		"BlockController"
	)

if BlockModule then

	BlockController =
		require(
			BlockModule
		)

end

--------------------------------------------------

local CombatReadyModule =
	script.Parent:FindFirstChild(
		"CombatReadyController"
	)

if CombatReadyModule then

	CombatReadyController =
		require(
			CombatReadyModule
		)

end

--------------------------------------------------

local CombatModeModule =
	script.Parent:FindFirstChild(
		"CombatModeController"
	)

if CombatModeModule then

	CombatModeController =
		require(
			CombatModeModule
		)

end

--------------------------------------------------

local WeaponModule =
	script.Parent:FindFirstChild(
		"WeaponController"
	)

if WeaponModule then

	WeaponController =
		require(
			WeaponModule
		)

end

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local CombatController = {}

CombatController.__index =
	CombatController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function CombatController.new(
	characterState,
	combatStateMachine,
	inputController,
	animationController,
	landingRecoveryController
)

	assert(
		characterState,
		"CombatController requires CharacterState"
	)

	assert(
		combatStateMachine,
		"CombatController requires CombatStateMachine"
	)

	assert(
		inputController,
		"CombatController requires InputController"
	)

	assert(
		animationController,
		"CombatController requires AnimationController"
	)

	assert(
		landingRecoveryController,
		"CombatController requires LandingRecoveryController"
	)
	
	local self =
		setmetatable(
			{},
			CombatController
		)

	--------------------------------------------------
	-- CORE REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.CombatStateMachine =
		combatStateMachine

	self.InputController =
		inputController

	self.AnimationController =
		animationController

	self.LandingRecoveryController =
		landingRecoveryController
	
	--------------------------------------------------
	-- SUB CONTROLLERS
	--------------------------------------------------

	self.ComboController =
		nil

	self.AttackController =
		nil

	self.HitboxController =
		nil

	self.BlockController =
		nil

	self.CombatReadyController =
		nil

	self.CombatModeController =
		nil

	self.WeaponController =
		nil

	--------------------------------------------------
	-- COMBAT RESTRICTION
	--------------------------------------------------
	--
	-- Temporary restriction caused by Heroic landing
	-- recovery.
	--
	-- This is intentionally separate from Stunned.
	--
	--------------------------------------------------

	self.LandingCombatRestricted =
		false
	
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
-- ACTIVATE COMBAT READY
--------------------------------------------------

function CombatController:ActivateCombatReady()

	if self.Destroyed then
		return false
	end

	if
		not self.CombatReadyController
		or not self.CombatReadyController.Activate
	then
		warn(
			"[CombatReady] CombatReadyController missing or invalid"
		)
		return false
	end

	local result =
		self.CombatReadyController:
		Activate()

	return result
end

--------------------------------------------------
-- UPDATE HITBOX
--------------------------------------------------
--
-- AttackController owns attack timing.
--
-- AttackController:IsHitActive() becomes true
-- at the HitStart animation marker and false
-- at the HitEnd marker.
--
-- CombatController mirrors that state into
-- HitboxController.
--------------------------------------------------

function CombatController:UpdateHitbox()

	if self.Destroyed then
		return
	end

	if not self.Initialized then
		return
	end

	if not self.AttackController then
		return
	end

	if not self.HitboxController then
		return
	end

	--------------------------------------------------
	-- ATTACK HIT WINDOW
	--------------------------------------------------

	local hitActive =
		self.AttackController:
		IsHitActive()

	--------------------------------------------------
	-- START HITBOX
	--------------------------------------------------

	if hitActive then

		if not self.HitboxController:IsActive() then

			self.HitboxController:
				Start()

		end

		return
	end

	--------------------------------------------------
	-- STOP HITBOX
	--------------------------------------------------

	if self.HitboxController:IsActive() then

		self.HitboxController:
			Stop()

	end

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function CombatController:Initialize()

	if self.Destroyed then
		return false
	end

	if self.Initialized then
		return false
	end

	--------------------------------------------------
	-- COMBO CONTROLLER
	--------------------------------------------------

	self.ComboController =
		ComboController.new(
			self.CharacterState,
			self.CombatStateMachine
		)

	--------------------------------------------------
	-- ATTACK CONTROLLER
	--------------------------------------------------

	self.AttackController =
		AttackController.new(
			self.CharacterState,
			self.CombatStateMachine,
			self.ComboController,
			self.AnimationController
		)

	--------------------------------------------------
	-- HITBOX CONTROLLER
	--------------------------------------------------

	self.HitboxController =
		HitboxController.new(
			self.CharacterState
		)

	--------------------------------------------------
	-- INITIALIZE COMBO
	--------------------------------------------------

	if self.ComboController.Initialize then

		self.ComboController:
			Initialize()

	end

	--------------------------------------------------
	-- INITIALIZE ATTACK
	--------------------------------------------------

	if self.AttackController.Initialize then

		self.AttackController:
			Initialize()

	end

	--------------------------------------------------
	-- INITIALIZE HITBOX
	--------------------------------------------------

	if self.HitboxController.Initialize then

		self.HitboxController:
			Initialize()

	end
	
	self.HitboxController:
		SetHitCallback(
			function(targetModel)

				CombatHitEvent:
				FireServer(
					targetModel
				)
			end
		)
	
	--------------------------------------------------
	-- BLOCK CONTROLLER
	--------------------------------------------------

	if BlockController then

		local success, controller =
			pcall(
				function()

					return BlockController.new(
						self.CharacterState,
						self.CombatStateMachine,
						self.InputController,
						self.AnimationController
					)

				end
			)

		if success then

			self.BlockController =
				controller

			if
				self.BlockController
				and self.BlockController.Initialize
			then

				self.BlockController:
					Initialize()

			end

		end

	end

	--------------------------------------------------
	-- COMBAT READY CONTROLLER
	--------------------------------------------------

	if CombatReadyController then

		local success, controller =
			pcall(
				function()

					return CombatReadyController.new(
						self.CharacterState,
						self.CombatStateMachine
					)

				end
			)

		if success then

			self.CombatReadyController =
				controller

			if
				self.CombatReadyController
				and self.CombatReadyController.Initialize
			then

				self.CombatReadyController:
					Initialize()

			end

		end

	end

	--------------------------------------------------
	-- WIRE COMBAT READY
	--------------------------------------------------

	if
		self.AttackController
		and self.AttackController.SetAttackStartedCallback
	then

		self.AttackController:
			SetAttackStartedCallback(
				function(index)

					self:
					ActivateCombatReady()

					CombatAttackEvent:
					FireServer(
						index
					)

				end
			)

	end

	--------------------------------------------------
	-- WIRE ATTACK VFX
	--------------------------------------------------

	if
		self.AttackController
		and self.AttackController.SetVFXCallback
	then

		self.AttackController:SetVFXCallback(
			function(action, attackIndex)

				AttackVFXLocalEvent:Fire(
					action,
					attackIndex
				)

				AttackVFXEvent:FireServer(
					action,
					attackIndex
				)

			end
		)

	end
	
	--------------------------------------------------
	-- WIRE BLOCK
	--------------------------------------------------

	if
		self.BlockController
		and self.BlockController.SetBlockEndedCallback
	then

		self.BlockController:
			SetBlockEndedCallback(
				function()

					self:
					ActivateCombatReady()

				end
			)

	end

	--------------------------------------------------
	-- COMBAT MODE CONTROLLER
	--------------------------------------------------

	if CombatModeController then

		local success, controller =
			pcall(
				function()

					return CombatModeController.new(
						self.CharacterState
					)

				end
			)

		if success then

			self.CombatModeController =
				controller

			if
				self.CombatModeController
				and self.CombatModeController.Initialize
			then

				self.CombatModeController:
					Initialize()

			end

		end

	end

	--------------------------------------------------
	-- WEAPON CONTROLLER
	--------------------------------------------------

	if WeaponController then

		local success, controller =
			pcall(
				function()

					return WeaponController.new(
						self.CharacterState
					)

				end
			)

		if success then

			self.WeaponController =
				controller

			if
				self.WeaponController
				and self.WeaponController.Initialize
			then

				self.WeaponController:
					Initialize()

			end

		end

	end

	--------------------------------------------------
	-- FINISHED
	--------------------------------------------------

	self.Initialized =
		true

	return true
end

--------------------------------------------------
-- LANDING RESTRICTION
--------------------------------------------------

function CombatController:UpdateLandingRestriction()

	if self.Destroyed then
		return
	end

	local restricted =
		self.LandingRecoveryController:IsCombatRestricted()

	if
		restricted ==
		self.LandingCombatRestricted
	then
		return
	end

	self.LandingCombatRestricted =
		restricted

	if restricted then

		self:CancelAll()

	end

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function CombatController:Update(
	deltaTime
)

	if self.Destroyed then
		return
	end

	if not self.Initialized then
		return
	end

	--------------------------------------------------
	-- CHARACTER ALIVE CHECK
	--------------------------------------------------

	if not self.CharacterState:IsAlive() then

		self:
			CancelAll()

		return
	end

	--------------------------------------------------
	-- LANDING RESTRICTION
	--------------------------------------------------

	self:UpdateLandingRestriction()
	
	if self:IsStunned() then

		if self.HitboxController then
			self.HitboxController:Stop()
		end

		return

	end
	
	--------------------------------------------------
	-- LANDING RESTRICTION
	--------------------------------------------------

	if self.LandingCombatRestricted then

		if self.HitboxController then
			self.HitboxController:Stop()
		end

		return

	end
	
	--------------------------------------------------
	-- COMBAT READY
	--------------------------------------------------

	if
		self.CombatReadyController
		and self.CombatReadyController.Update
	then

		self.CombatReadyController:
			Update(
				deltaTime
			)

	end

	--------------------------------------------------
	-- COMBAT MODE
	--------------------------------------------------

	if
		self.CombatModeController
		and self.CombatModeController.Update
	then

		self.CombatModeController:
			Update(
				deltaTime
			)

	end

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	if
		self.BlockController
		and self.BlockController.Update
	then

		self.BlockController:
			Update()

	end

	--------------------------------------------------
	-- ATTACK INPUT
	--------------------------------------------------

	if
		self.InputController
		and self.InputController:
		IsAttackRequested()
	then

		self.InputController:
			ConsumeAttack()

		if
			self.AttackController
			and self.AttackController:IsAttacking()
		then

			self:
				RequestNextAttack()

		else

			self:
				StartAttack()

		end

	end

	--------------------------------------------------
	-- HITBOX
	--
	-- Evaluate after attack input so the current
	-- attack state is reflected this frame.
	--------------------------------------------------

	self:
		UpdateHitbox()

end

function CombatController:IsStunned()

	if self.Destroyed then
		return false
	end

	return
		self.CombatStateMachine:GetState()
		== CombatEnums.State.Stunned

end

--------------------------------------------------
-- START ATTACK
--------------------------------------------------

function CombatController:StartAttack()

	if self.Destroyed then
		return false
	end
	
	if self:IsStunned() then
		return false
	end
	
	if self.LandingCombatRestricted then
		return false
	end
	
	if not self.Initialized then
		return false
	end

	if not self.AttackController then
		return false
	end

	--------------------------------------------------
	-- START ATTACK
	--------------------------------------------------

	local started =
		self.AttackController:
		Start()

	if not started then
		return false
	end

	--------------------------------------------------
	-- COMBAT MODE
	--------------------------------------------------

	if
		self.CombatModeController
		and self.CombatModeController.Activate
	then

		self.CombatModeController:
			Activate()

	end

	return true
end

--------------------------------------------------
-- REQUEST NEXT ATTACK
--------------------------------------------------

function CombatController:RequestNextAttack()

	if self.Destroyed then
		return false
	end
	
	if self:IsStunned() then
		return false
	end
	
	if self.LandingCombatRestricted then
		return false
	end
	
	if not self.Initialized then
		return false
	end

	if not self.AttackController then
		return false
	end

	return self.AttackController:
		RequestNext()
end

--------------------------------------------------
-- START BLOCK
--------------------------------------------------

function CombatController:StartBlock()

	if self.Destroyed then
		return false
	end
	
	if self:IsStunned() then
		return false
	end
	
	if self.LandingCombatRestricted then
		return false
	end
	
	if not self.Initialized then
		return false
	end

	if not self.BlockController then
		return false
	end

	--------------------------------------------------
	-- START BLOCK
	--------------------------------------------------

	return self.BlockController:
		StartBlock()
end

--------------------------------------------------
-- END BLOCK
--------------------------------------------------

function CombatController:EndBlock()

	if self.Destroyed then
		return false
	end

	if not self.BlockController then
		return false
	end

	if self.BlockController.EndBlock then

		self.BlockController:
			EndBlock()

		return true

	end

	return false
end

--------------------------------------------------
-- GET COMBAT STATE
--------------------------------------------------

function CombatController:GetState()

	if self.Destroyed then
		return nil
	end

	if not self.CombatStateMachine then
		return nil
	end

	return self.CombatStateMachine:
		GetState()
end

--------------------------------------------------
-- SET COMBAT STATE
--------------------------------------------------

function CombatController:SetState(
	state
)

	if self.Destroyed then
		return false
	end

	if not self.Initialized then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	if not self.CombatStateMachine then
		return false
	end

	return self.CombatStateMachine:
		TryTransition(
			state
		)
end

--------------------------------------------------
-- GET CHARACTER STATE
--------------------------------------------------

function CombatController:GetCharacterState()

	if self.Destroyed then
		return nil
	end

	return self.CharacterState
end

--------------------------------------------------
-- GET INPUT CONTROLLER
--------------------------------------------------

function CombatController:GetInputController()

	if self.Destroyed then
		return nil
	end

	return self.InputController
end

--------------------------------------------------
-- GET ANIMATION CONTROLLER
--------------------------------------------------

function CombatController:GetAnimationController()

	if self.Destroyed then
		return nil
	end

	return self.AnimationController
end

--------------------------------------------------
-- GET COMBO CONTROLLER
--------------------------------------------------

function CombatController:GetComboController()

	if self.Destroyed then
		return nil
	end

	return self.ComboController
end

--------------------------------------------------
-- GET ATTACK CONTROLLER
--------------------------------------------------

function CombatController:GetAttackController()

	if self.Destroyed then
		return nil
	end

	return self.AttackController
end

--------------------------------------------------
-- GET HITBOX CONTROLLER
--------------------------------------------------

function CombatController:GetHitboxController()

	if self.Destroyed then
		return nil
	end

	return self.HitboxController
end

--------------------------------------------------
-- GET BLOCK CONTROLLER
--------------------------------------------------

function CombatController:GetBlockController()

	if self.Destroyed then
		return nil
	end

	return self.BlockController
end

--------------------------------------------------
-- GET COMBAT READY CONTROLLER
--------------------------------------------------

function CombatController:GetCombatReadyController()

	if self.Destroyed then
		return nil
	end

	return self.CombatReadyController
end

--------------------------------------------------
-- GET WEAPON CONTROLLER
--------------------------------------------------

function CombatController:GetWeaponController()

	if self.Destroyed then
		return nil
	end

	return self.WeaponController
end

--------------------------------------------------
-- GET COMBAT MODE CONTROLLER
--------------------------------------------------

function CombatController:GetCombatModeController()

	if self.Destroyed then
		return nil
	end

	return self.CombatModeController
end

--------------------------------------------------
-- IS ATTACKING
--------------------------------------------------

function CombatController:IsAttacking()

	if self.Destroyed then
		return false
	end

	if not self.AttackController then
		return false
	end

	return self.AttackController:
		IsAttacking()
end

--------------------------------------------------
-- IS HIT ACTIVE
--------------------------------------------------

function CombatController:IsHitActive()

	if self.Destroyed then
		return false
	end

	if not self.AttackController then
		return false
	end

	return self.AttackController:
		IsHitActive()
end

--------------------------------------------------
-- IS HITBOX ACTIVE
--------------------------------------------------

function CombatController:IsHitboxActive()

	if self.Destroyed then
		return false
	end

	if not self.HitboxController then
		return false
	end

	return self.HitboxController:
		IsActive()
end

--------------------------------------------------
-- IS BLOCKING
--------------------------------------------------

function CombatController:IsBlocking()

	if self.Destroyed then
		return false
	end

	if not self.BlockController then
		return false
	end

	return self.BlockController:
		IsBlocking()
end

--------------------------------------------------
-- IS PARRYING
--------------------------------------------------

function CombatController:IsParrying()

	if self.Destroyed then
		return false
	end

	if not self.BlockController then
		return false
	end

	return self.BlockController:
		IsParrying()
end

--------------------------------------------------
-- GET CURRENT ATTACK INDEX
--------------------------------------------------

function CombatController:GetCurrentAttackIndex()

	if self.Destroyed then
		return nil
	end

	if not self.AttackController then
		return nil
	end

	return self.AttackController:
		GetCurrentIndex()
end

--------------------------------------------------
-- CANCEL ALL
--------------------------------------------------

function CombatController:CancelAll()

	if self.Destroyed then
		return false
	end

	--------------------------------------------------
	-- ATTACK
	--------------------------------------------------

	if self.AttackController then

		self.AttackController:
			Cancel()

	end

	--------------------------------------------------
	-- HITBOX
	--------------------------------------------------

	if self.HitboxController then

		self.HitboxController:
			Stop()

	end

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	if self.BlockController then

		if self.BlockController.Cancel then

			self.BlockController:
				Cancel()

		end

	end

	--------------------------------------------------
	-- COMBAT READY
	--------------------------------------------------

	if self.CombatReadyController then

		if self.CombatReadyController.Cancel then

			self.CombatReadyController:
				Cancel()

		end

	end

	return true
end

--------------------------------------------------
-- RESET
--------------------------------------------------

function CombatController:Reset()

	if self.Destroyed then
		return false
	end

	--------------------------------------------------
	-- CANCEL EVERYTHING
	--------------------------------------------------

	self:
		CancelAll()

	--------------------------------------------------
	-- RESET COMBO
	--------------------------------------------------

	if self.ComboController then

		if self.ComboController.Reset then

			self.ComboController:
				Reset()

		end

	end

	--------------------------------------------------
	-- RESET ATTACK
	--------------------------------------------------

	if self.AttackController then

		if self.AttackController.Reset then

			self.AttackController:
				Reset()

		end

	end

	--------------------------------------------------
	-- RESET HITBOX
	--------------------------------------------------

	if self.HitboxController then

		if self.HitboxController.Reset then

			self.HitboxController:
				Reset()

		end

	end

	--------------------------------------------------
	-- RESET BLOCK
	--------------------------------------------------

	if self.BlockController then

		if self.BlockController.Reset then

			self.BlockController:
				Reset()

		end

	end

	--------------------------------------------------
	-- RESET COMBAT READY
	--------------------------------------------------

	if self.CombatReadyController then

		if self.CombatReadyController.Reset then

			self.CombatReadyController:
				Reset()

		end

	end

	--------------------------------------------------
	-- RESET COMBAT MODE
	--------------------------------------------------

	if self.CombatModeController then

		if self.CombatModeController.Reset then

			self.CombatModeController:
				Reset()

		end

	end

	--------------------------------------------------
	-- RESET STATE
	--------------------------------------------------

	if self.CombatStateMachine then

		self.CombatStateMachine:
			Reset()

	end

	return true
end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function CombatController:Destroy()

	if self.Destroyed then
		return
	end

	--------------------------------------------------
	-- CANCEL
	--------------------------------------------------

	self:
		CancelAll()

	--------------------------------------------------
	-- DESTROY ATTACK
	--------------------------------------------------

	if self.AttackController then

		self.AttackController:
			Destroy()

		self.AttackController =
			nil

	end

	--------------------------------------------------
	-- DESTROY COMBO
	--------------------------------------------------

	if self.ComboController then

		self.ComboController:
			Destroy()

		self.ComboController =
			nil

	end

	--------------------------------------------------
	-- DESTROY HITBOX
	--------------------------------------------------

	if self.HitboxController then

		self.HitboxController:
			Destroy()

		self.HitboxController =
			nil

	end

	--------------------------------------------------
	-- DESTROY BLOCK
	--------------------------------------------------

	if self.BlockController then

		if self.BlockController.Destroy then

			self.BlockController:
				Destroy()

		end

		self.BlockController =
			nil

	end

	--------------------------------------------------
	-- DESTROY COMBAT READY
	--------------------------------------------------

	if self.CombatReadyController then

		if self.CombatReadyController.Destroy then

			self.CombatReadyController:
				Destroy()

		end

		self.CombatReadyController =
			nil

	end

	--------------------------------------------------
	-- DESTROY COMBAT MODE
	--------------------------------------------------

	if self.CombatModeController then

		if self.CombatModeController.Destroy then

			self.CombatModeController:
				Destroy()

		end

		self.CombatModeController =
			nil

	end

	--------------------------------------------------
	-- DESTROY WEAPON
	--------------------------------------------------

	if self.WeaponController then

		if self.WeaponController.Destroy then

			self.WeaponController:
				Destroy()

		end

		self.WeaponController =
			nil

	end

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		nil

	self.CombatStateMachine =
		nil

	self.InputController =
		nil

	self.AnimationController =
		nil

	self.LandingRecoveryController =
		nil

	self.LandingCombatRestricted =
		nil
	
	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Initialized =
		false

	self.Destroyed =
		true

end

--------------------------------------------------
-- RETURN
--------------------------------------------------

return CombatController