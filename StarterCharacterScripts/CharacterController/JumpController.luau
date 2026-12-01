-- JumpController.lua
-- StarterCharacterScripts.SharedCharacter
-- Module

local JumpController = {}
JumpController.__index = JumpController

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local ContextActionService =
	game:GetService("ContextActionService")

local MovementEnums =
	require(
		ReplicatedStorage
		:WaitForChild("Shared")
		:WaitForChild("MovementEnums")
	)

local MovementConfig =
	require(
		ReplicatedStorage
		:WaitForChild("Shared")
		:WaitForChild("MovementConfig")
	)

local JumpVFXController = require(
	ReplicatedStorage
		:WaitForChild("Shared")
		:WaitForChild("CharacterVFX")
		:WaitForChild("JumpVFXController")
)

local MovementVFXRelay = require(
	script.Parent:WaitForChild("MovementVFXRelay")
)

local StaminaConfig = require(
	ReplicatedStorage
		:WaitForChild("Shared")
		:WaitForChild("StaminaConfig")
)

--------------------------------------------------
-- STAMINA (display / pre-check only)
--------------------------------------------------
-- The server charges the real cost on takeoff. The client only stops
-- an honest player from charging more than they can pay for.

local Players = game:GetService("Players")

local staminaController = nil

local function getStaminaController()

	if staminaController then
		return staminaController
	end

	local playerScripts =
		Players.LocalPlayer
		and Players.LocalPlayer:FindFirstChild("PlayerScripts")

	local module =
		playerScripts
		and playerScripts:FindFirstChild("StaminaController")

	if not module then
		return nil
	end

	local ok, result = pcall(require, module)

	if not ok then
		warn(
			"[JumpController] Could not load StaminaController:",
			result
		)

		return nil
	end

	staminaController = result

	-- Start() is idempotent and yields on the first call.
	task.spawn(function()
		staminaController:Start()
	end)

	return staminaController

end

local function getCurrentStamina()

	local stamina = getStaminaController()

	if not stamina then
		return nil
	end

	return (stamina:GetStamina())

end

--------------------------------------------------
-- Constructor
--------------------------------------------------

function JumpController.new(
	characterState,
	stateMachine,
	inputController,
	landingRecoveryController
)
	assert(characterState, "JumpController requires CharacterState")
	assert(stateMachine, "JumpController requires StateMachine")
	assert(inputController, "JumpController requires InputController")
	assert(
		landingRecoveryController,
		"JumpController requires LandingRecoveryController"
	)

	local self = setmetatable({}, JumpController)

	--------------------------------------------------
	-- Dependencies
	--------------------------------------------------

	self.CharacterState = characterState
	self.StateMachine = stateMachine
	self.InputController = inputController
	self.LandingRecoveryController = landingRecoveryController

	self.MovementController = nil
	self.AnimationController = nil

	--------------------------------------------------
	-- Character
	--------------------------------------------------

	self.Character = characterState.Character
	self.Humanoid = characterState.Humanoid
	self.JumpVFXController = JumpVFXController.new(self.Character)

	--------------------------------------------------
	-- Config
	--------------------------------------------------

	local JumpConfig = MovementConfig.Jump

	self.Enabled = JumpConfig.Enabled
	self.BasePower = JumpConfig.BasePower
	self.MaxPower = JumpConfig.MaxPower
	self.ChargeTime = JumpConfig.ChargeTime
	self.MaximumAirJumps = JumpConfig.MaximumAirJumps
	--------------------------------------------------
	-- CHARGE MOVEMENT TIMING
	--------------------------------------------------

	self.InitialMovementGraceTime = 0.3
	self.ReducedMovementDuration = 0.8

	--------------------------------------------------
	-- Runtime
	--------------------------------------------------

	self.Charging = false
	self.ChargeTimeElapsed = 0
	self.CurrentPower = self.BasePower
	self.AirJumpsUsed = 0

	--------------------------------------------------
	-- Lifecycle
	--------------------------------------------------

	self.Initialized = false
	self.Destroyed = false

	--------------------------------------------------
	-- Connections
	--------------------------------------------------

	self.JumpActionName = "FruitDevilHunters_Jump"
	self.HumanoidStateConnection = nil

	return self
end

--------------------------------------------------
-- Initialize
--------------------------------------------------

function JumpController:Initialize()

	if self.Initialized or self.Destroyed then
		return
	end

	if not self.Enabled then
		return
	end

	if not self.Humanoid then
		return
	end

	self.Initialized = true

	--------------------------------------------------
	-- Jump Power Ownership
	--------------------------------------------------

	self.Humanoid.UseJumpPower = true
	self.Humanoid.JumpPower = self.BasePower
	
	--------------------------------------------------
	-- DISABLE DEFAULT HUMANOID JUMPING
	--------------------------------------------------

	self.Humanoid:SetStateEnabled(
		Enum.HumanoidStateType.Jumping,
		false
	)
	--------------------------------------------------
	-- Restore Base Power On Landing
	--------------------------------------------------

	self.HumanoidStateConnection =
		self.Humanoid.StateChanged:Connect(
			function(_, newState)

				if self.Destroyed then
					return
				end

				if newState == Enum.HumanoidStateType.Landed then
					self:RestoreBaseJumpPower()
					self.AirJumpsUsed = 0
				end
			end
		)

	--------------------------------------------------
	-- Suppress Roblox's Default Jump
	--------------------------------------------------

	ContextActionService:BindActionAtPriority(
		self.JumpActionName,
		function()
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value,
		Enum.KeyCode.Space,
		Enum.PlayerActions.CharacterJump
	)
end

--------------------------------------------------
-- MOVEMENT CONTROLLER
--------------------------------------------------

function JumpController:SetMovementController(movementController)

	if self.Destroyed or not movementController then
		return false
	end

	self.MovementController = movementController

	return true
end

--------------------------------------------------
-- ANIMATION CONTROLLER
--------------------------------------------------

function JumpController:SetAnimationController(animationController)

	if self.Destroyed or not animationController then
		return false
	end

	self.AnimationController = animationController

	return true
end

--------------------------------------------------
-- Start Charge
--------------------------------------------------

function JumpController:StartCharge()

	if self.Destroyed or not self.Enabled then
		return false
	end

	if self.Charging then
		return false
	end

	--------------------------------------------------
	-- Must Be Grounded
	--------------------------------------------------

	if not self.CharacterState:IsAlive() then
		return false
	end

	if not self.CharacterState:IsGrounded() then
		return false
	end

	if self.LandingRecoveryController:IsJumpRestricted() then
		return false
	end

	--------------------------------------------------
	-- Movement Restrictions
	--------------------------------------------------

	if self.MovementController then

		if self.MovementController:IsJumpRestricted() then
			return false
		end

		if self.MovementController:IsMovementRestricted() then
			return false
		end
	end

	--------------------------------------------------
	-- State Permission
	--------------------------------------------------

	local currentState = self.StateMachine:GetState()

	if currentState ~= MovementEnums.State.Idle
		and currentState ~= MovementEnums.State.Walk
		and currentState ~= MovementEnums.State.Sprint
	then
		return false
	end

	--------------------------------------------------
	-- Stamina
	--------------------------------------------------

	local stamina = getCurrentStamina()

	if stamina and stamina < StaminaConfig.Jump.MinimumRequired then
		return false
	end

	--------------------------------------------------
	-- Begin Charging
	--------------------------------------------------

	self.Charging = true
	self.ChargeTimeElapsed = 0
	self.CurrentPower = self.BasePower

	if self.MovementController then
		self.MovementController:SetJumpChargeMovementStage("Normal")
	end

	if self.AnimationController then
		self.AnimationController:StartJumpHold()
	end

	self.JumpVFXController:StartCharge()
	MovementVFXRelay.JumpHoldStart()

	return true
end

--------------------------------------------------
-- Can Continue Charging
--------------------------------------------------

function JumpController:CanContinueCharging()

	if self.Destroyed then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	if not self.CharacterState:IsGrounded() then
		return false
	end

	if self.LandingRecoveryController:IsJumpRestricted() then
		return false
	end

	--------------------------------------------------
	-- Movement Restrictions
	--------------------------------------------------

	if self.MovementController then

		if self.MovementController:IsJumpRestricted() then
			return false
		end

		if self.MovementController:IsMovementRestricted() then
			return false
		end
	end

	--------------------------------------------------
	-- State Permission
	--------------------------------------------------

	local currentState = self.StateMachine:GetState()

	return currentState == MovementEnums.State.Idle
		or currentState == MovementEnums.State.Walk
		or currentState == MovementEnums.State.Sprint
end

--------------------------------------------------
-- UPDATE CHARGE MOVEMENT STAGE
--------------------------------------------------

function JumpController:UpdateChargeMovementStage()

	if not self.MovementController then
		return
	end

	local elapsed = self.ChargeTimeElapsed

	if elapsed < self.InitialMovementGraceTime then

		self.MovementController:SetJumpChargeMovementStage(
			"Normal"
		)

	elseif elapsed <
		self.InitialMovementGraceTime
		+ self.ReducedMovementDuration
	then

		self.MovementController:SetJumpChargeMovementStage(
			"Reduced"
		)

	else

		self.MovementController:SetJumpChargeMovementStage(
			"Locked"
		)

	end
end

--------------------------------------------------
-- Update Charge
--------------------------------------------------

function JumpController:Update(deltaTime)

	if self.Destroyed or not self.Enabled or not self.Initialized then
		return
	end

	local jumpHeld = self.InputController:IsJumpHeld()

	--------------------------------------------------
	-- Start Charging
	--------------------------------------------------

	if not self.Charging then

		if jumpHeld then
			self:StartCharge()
		end

		return
	end

	--------------------------------------------------
	-- Interrupt Invalid Charge
	--------------------------------------------------

	if not self:CanContinueCharging() then
		self:CancelCharge()
		return
	end

	--------------------------------------------------
	-- Release
	--------------------------------------------------

	if not jumpHeld then
		self:PerformJump()
		return
	end

	--------------------------------------------------
	-- Charge
	--------------------------------------------------

	self.ChargeTimeElapsed += deltaTime

	--------------------------------------------------
	-- MOVEMENT STAGE
	--------------------------------------------------

	self:UpdateChargeMovementStage()

	--------------------------------------------------
	-- JUMP POWER
	--------------------------------------------------

	local alpha = self:GetChargeAlpha()

	self.CurrentPower =
		self.BasePower
		+ (self.MaxPower - self.BasePower) * alpha

	self.JumpVFXController:UpdateCharge(alpha, deltaTime)
end

--------------------------------------------------
-- FINISH CHARGE STATE (INTENTIONAL RELEASE)
--------------------------------------------------

function JumpController:FinishChargeState()
	self.Charging = false
	self.ChargeTimeElapsed = 0
	self.CurrentPower = self.BasePower

	if self.MovementController then
		self.MovementController:SetJumpChargeMovementStage("Normal")
	end

	if self.AnimationController then
		self.AnimationController:StopJumpHold()
	end
end

--------------------------------------------------
-- CANCEL CHARGE (INTERRUPTION / RESET)
--------------------------------------------------

function JumpController:CancelCharge()
	local wasCharging = self.Charging
	self:FinishChargeState()

	if self.JumpVFXController then
		self.JumpVFXController:CancelCharge()
	end

	if wasCharging then
		MovementVFXRelay.JumpHoldCancel()
	end
end

-- Kept as a compatibility alias for any existing internal caller.
function JumpController:EndCharge()
	self:CancelCharge()
end

--------------------------------------------------
-- Perform Jump
--------------------------------------------------

function JumpController:PerformJump()

	if not self.Charging then
		return false
	end

	local power = self.CurrentPower
	local chargeAlpha = self:GetChargeAlpha()

	--------------------------------------------------
	-- Validate Before Launching
	--------------------------------------------------

	if not self:CanContinueCharging() then
		self:CancelCharge()
		return false
	end

	if not self.Humanoid or self.Humanoid.Health <= 0 then
		self:CancelCharge()
		return false
	end

	--------------------------------------------------
	-- Capture Ground Before Launch
	--------------------------------------------------

	-- Save the contact result while the character is still grounded.
	-- Takeoff VFX must not depend on a raycast after the character rises.
	local groundResult = self.JumpVFXController:GetGroundResult()
	
	--------------------------------------------------
	-- Release Charge Animation And Movement Lock
	--------------------------------------------------

	self:FinishChargeState()

	-- Intentional release preserves the charge for the takeoff burst.
	self.JumpVFXController:ReleaseCharge(chargeAlpha, groundResult)
	MovementVFXRelay.JumpTakeoff(chargeAlpha)

	--------------------------------------------------
	-- Apply Charged Jump
	--------------------------------------------------

	self.Humanoid.JumpPower = power

	self.Humanoid:ChangeState(
		Enum.HumanoidStateType.Jumping
	)

	return true
end

--------------------------------------------------
-- Restore Base Jump Power
--------------------------------------------------

function JumpController:RestoreBaseJumpPower()

	if not self.Humanoid then
		return
	end

	self.Humanoid.JumpPower = self.BasePower
end

--------------------------------------------------
-- Is Charging
--------------------------------------------------

function JumpController:IsCharging()

	return self.Charging
end

--------------------------------------------------
-- Get Current Power
--------------------------------------------------

function JumpController:GetCurrentPower()

	return self.CurrentPower
end

--------------------------------------------------
-- Get Charge Alpha
--------------------------------------------------

function JumpController:GetChargeAlpha()

	local alpha

	if self.ChargeTime <= 0 then
		alpha = 1
	else
		alpha = math.clamp(
			self.ChargeTimeElapsed / self.ChargeTime,
			0,
			1
		)
	end

	-- The charge can never go past what the player's stamina can pay.
	local stamina = getCurrentStamina()

	if stamina then
		alpha = math.min(
			alpha,
			StaminaConfig.GetAffordableJumpAlpha(stamina)
		)
	end

	return alpha
end

--------------------------------------------------
-- Get Current Stamina Cost (for UI / debugging)
--------------------------------------------------

function JumpController:GetCurrentStaminaCost()

	return StaminaConfig.GetJumpCost(self:GetChargeAlpha())
end

--------------------------------------------------
-- Reset
--------------------------------------------------

function JumpController:Reset()

	if self.Destroyed then
		return
	end

	self:EndCharge()

	self.AirJumpsUsed = 0

	self:RestoreBaseJumpPower()
end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function JumpController:Destroy()

	if self.Destroyed then
		return
	end

	self:CancelCharge()

	if self.JumpVFXController then
		self.JumpVFXController:Destroy()
		self.JumpVFXController = nil
	end

	self.Destroyed = true

	ContextActionService:UnbindAction(
		self.JumpActionName
	)

	if self.HumanoidStateConnection then
		self.HumanoidStateConnection:Disconnect()
		self.HumanoidStateConnection = nil
	end

	self:RestoreBaseJumpPower()

	self.Character = nil
	self.Humanoid = nil
	self.CharacterState = nil
	self.StateMachine = nil
	self.InputController = nil
	self.LandingRecoveryController = nil
	self.MovementController = nil
	self.AnimationController = nil

end

return JumpController