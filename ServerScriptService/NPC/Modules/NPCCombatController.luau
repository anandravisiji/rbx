-- NPCCombatController.lua
-- ServerScriptService.NPC.Modules
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Workspace = game:GetService("Workspace")
local ServerScriptService = game:GetService("ServerScriptService")

--------------------------------------------------
-- MODULES
--------------------------------------------------

local CombatService =
	require(
		ServerScriptService
		:WaitForChild("Combat")
		:WaitForChild("Modules")
		:WaitForChild("CombatService")
	)

local AttackVFXService =
	require(
		ServerScriptService
		:WaitForChild("VFX")
		:WaitForChild("Modules")
		:WaitForChild("AttackVFXService")
	)

local NPCAttackData =
	require(
		script.Parent.Parent.Combat:WaitForChild(
			"NPCAttackData"
		)
	)

local NPCCombatConfig =
	require(
		script.Parent.Parent.Combat:WaitForChild(
			"NPCCombatConfig"
		)
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local NPCCombatController = {}
NPCCombatController.__index = NPCCombatController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function NPCCombatController.new(
	npcState,
	npcStateMachine
)

	assert(
		npcState,
		"NPCCombatController requires NPCState"
	)

	assert(
		npcStateMachine,
		"NPCCombatController requires NPCStateMachine"
	)

	local self = setmetatable({}, NPCCombatController)

	self.NPCState = npcState
	self.NPCStateMachine = npcStateMachine

	self.ComboIndex = 0
	self.CurrentAttackIndex = 0
	self.Attacking = false
	self.Cooldown = 0
	self.ComboTimer = 0

	self.AttackTimer = 0
	self.PreviousAttackTimer = 0

	self.CurrentAttackData = nil
	self.HitPerformed = false
	self.HitCharacters = {}
	self.VFXWindupPlayed = false
	self.VFXShockwavePlayed = false
	
	self.Destroyed = false

	return self
end

--------------------------------------------------
-- ATTACK VFX
--------------------------------------------------

function NPCCombatController:EmitVFX(action, attackIndex)

	if self.Destroyed then
		return false
	end

	local model = self.NPCState.Model

	if not model then
		return false
	end

	return AttackVFXService:NPCVFX(
		model,
		action,
		attackIndex
	)

end

function NPCCombatController:IsGuardActive()
	local model = self.NPCState and self.NPCState.Model

	if not model then
		return false
	end

	if model:GetAttribute("IsBlocking") ~= true then
		return false
	end

	local blockUntil = model:GetAttribute("BlockUntil") or 0

	return Workspace:GetServerTimeNow() < blockUntil
end


--------------------------------------------------
-- ATTACK CHECK
--------------------------------------------------

function NPCCombatController:CanAttack()

	if self.Destroyed then
		return false
	end

	if not self.NPCState:IsAlive() then
		return false
	end

	if not self.NPCStateMachine:IsState("Combat") then
		return false
	end

	if self.Attacking then
		return false
	end

	if self.Cooldown > 0 then
		return false
	end

	if self:IsGuardActive() then
		return false
	end

	return true
end

--------------------------------------------------
-- HITBOX
--------------------------------------------------

function NPCCombatController:PerformHit()

	local root = self.NPCState.RootPart
	local attackData = self.CurrentAttackData

	if not root or not attackData then
		return
	end

	local hitboxCFrame =
		root.CFrame * NPCCombatConfig.HitboxOffset

	local overlapParams = OverlapParams.new()

	overlapParams.FilterType =
		Enum.RaycastFilterType.Exclude

	overlapParams.FilterDescendantsInstances = {
		self.NPCState.Model
	}

	local parts = Workspace:GetPartBoundsInBox(
		hitboxCFrame,
		NPCCombatConfig.HitboxSize,
		overlapParams
	)

	for _, part in ipairs(parts) do

		local character =
			part:FindFirstAncestorOfClass("Model")

		if character
			and not self.HitCharacters[character]
		then

			local humanoid =
				character:FindFirstChildOfClass("Humanoid")

			if humanoid and humanoid.Health > 0 then
				-- Resolve once per model, even when defense blocks/parries.
				local result = CombatService:ResolveHit(
					self.NPCState.Model,
					character,
					attackData,
					self.ComboIndex
				)

				if result.Hit or result.Defense == "Block" or result.Defense == "Parry" then
					self.HitCharacters[character] = true
				end

			end
		end
	end
end

--------------------------------------------------
-- START ATTACK
--------------------------------------------------

function NPCCombatController:StartAttack()

	if not self:CanAttack() then
		return false
	end

	local nextComboIndex =
		self.ComboIndex + 1

	if nextComboIndex > NPCCombatConfig.ComboCount then
		nextComboIndex = 1
	end

	local attackData =
		NPCAttackData:GetAttack(nextComboIndex)

	if not attackData then

		warn(
			"[NPCCombatController] Missing attack data:",
			nextComboIndex
		)

		return false
	end

	self.ComboIndex = nextComboIndex
	self.CurrentAttackIndex = nextComboIndex
	self.CurrentAttackData = attackData

	self.Attacking = true

	self.AttackTimer = 0
	self.PreviousAttackTimer = 0

	self.HitPerformed = false
	self.HitCharacters = {}

	self.VFXWindupPlayed = false
	self.VFXShockwavePlayed = false

	self:EmitVFX("StartTrails")
	
	self.ComboTimer =
		NPCCombatConfig.ComboResetTime

	return true
end

--------------------------------------------------
-- CONTINUE COMBO
--------------------------------------------------

function NPCCombatController:TryContinueCombo()

	if self.Destroyed
		or not self.Attacking
		or self:IsGuardActive()
		or not self.NPCState:IsAlive()
		or not self.NPCStateMachine:IsState("Combat")
	then
		return false
	end

	--------------------------------------------------
	-- VALIDATE TARGET
	--------------------------------------------------

	local target =
		self.NPCState:GetTarget()

	if not target then
		return false
	end

	local humanoid =
		target:FindFirstChildOfClass("Humanoid")

	local targetRoot =
		target:FindFirstChild("HumanoidRootPart")

	local root =
		self.NPCState.RootPart

	if not humanoid
		or humanoid.Health <= 0
		or not targetRoot
		or not root
	then
		return false
	end

	--------------------------------------------------
	-- CHECK ATTACK RANGE
	--------------------------------------------------

	local distance =
		(targetRoot.Position - root.Position).Magnitude

	if distance > self.NPCState.AttackRange then
		return false
	end

	--------------------------------------------------
	-- GET NEXT ATTACK
	--------------------------------------------------

	local nextComboIndex =
		self.ComboIndex + 1

	if nextComboIndex > NPCCombatConfig.ComboCount then
		return false
	end

	local attackData =
		NPCAttackData:GetAttack(nextComboIndex)

	if not attackData then

		warn(
			"[NPCCombatController] Missing attack data:",
			nextComboIndex
		)

		return false
	end

	--------------------------------------------------
	-- START NEXT ATTACK
	--------------------------------------------------

	self.ComboIndex = nextComboIndex
	self.CurrentAttackIndex = nextComboIndex
	self.CurrentAttackData = attackData

	self.Attacking = true

	self.AttackTimer = 0
	self.PreviousAttackTimer = 0

	self.HitPerformed = false
	self.HitCharacters = {}

	self.VFXWindupPlayed = false
	self.VFXShockwavePlayed = false
	
	self.ComboTimer =
		NPCCombatConfig.ComboResetTime

	return true
end

--------------------------------------------------
-- CANCEL ATTACK
--------------------------------------------------

function NPCCombatController:CancelAttack()

	if self.Destroyed then
		return false
	end

	self.Attacking = false

	self.AttackTimer = 0
	self.PreviousAttackTimer = 0

	self.HitPerformed = false
	self.CurrentAttackData = nil
	self.HitCharacters = {}

	self:EmitVFX("Cleanup")

	self.VFXWindupPlayed = false
	self.VFXShockwavePlayed = false
	
	self.ComboIndex = 0
	self.CurrentAttackIndex = 0
	self.ComboTimer = 0
	self.Cooldown = 0

	return true
end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function NPCCombatController:Update(deltaTime)

	if self.Destroyed then
		return
	end

	if not self.NPCState:IsAlive() then
		return
	end

	-- Never advance an attack while guarding.
	if self:IsGuardActive() then
		if self.Attacking then
			self:CancelAttack()
		end

		return
	end

	--------------------------------------------------
	-- COOLDOWN
	--------------------------------------------------

	if self.Cooldown > 0 then

		self.Cooldown -= deltaTime

		if self.Cooldown < 0 then
			self.Cooldown = 0
		end
	end

	--------------------------------------------------
	-- COMBO RESET TIMER
	-- Only count down between attacks.
	--------------------------------------------------

	if not self.Attacking
		and self.ComboTimer > 0
	then

		self.ComboTimer -= deltaTime

		if self.ComboTimer <= 0 then

			self.ComboTimer = 0
			self.ComboIndex = 0

		end
	end

	if not self.Attacking then
		return
	end

	--------------------------------------------------
	-- CURRENT ATTACK DATA
	--------------------------------------------------

	local attackData =
		self.CurrentAttackData

	if not attackData then
		self:CancelAttack()
		return
	end

	--------------------------------------------------
	-- ATTACK TIMER
	--------------------------------------------------

	local previousTimer =
		self.AttackTimer

	self.AttackTimer += deltaTime

	local currentTimer =
		self.AttackTimer

	--------------------------------------------------
	-- WINDUP VFX
	--------------------------------------------------

	if not self.VFXWindupPlayed
		and previousTimer <= attackData.Windup
		and currentTimer >= attackData.Windup
	then

		self.VFXWindupPlayed = true

		self:EmitVFX(
			"Attack",
			self.CurrentAttackIndex
		)

	end

	--------------------------------------------------
	-- SHOCKWAVE VFX
	--------------------------------------------------

	if not self.VFXShockwavePlayed
		and previousTimer < attackData.HitEnd
		and currentTimer >= attackData.HitEnd
	then

		self.VFXShockwavePlayed = true

		self:EmitVFX(
			"Shockwave",
			self.CurrentAttackIndex
		)

	end
	
	--------------------------------------------------
	-- HIT WINDOW
	-- Detect crossing the hit window, even if a frame
	-- skips past its end.
	--------------------------------------------------

	if not self.HitPerformed
		and currentTimer >= attackData.HitStart
		and previousTimer <= attackData.HitEnd
	then

		self.HitPerformed = true

		self:PerformHit()

	end

	self.PreviousAttackTimer =
		currentTimer

	--------------------------------------------------
	-- COMBO WINDOW
	-- Attempt the next attack before recovery ends.
	--------------------------------------------------

	local comboWindow =
		attackData.ComboWindow

	if comboWindow
		and previousTimer < comboWindow
		and currentTimer >= comboWindow
	then

		if self:TryContinueCombo() then

			-- The next attack has started.
			-- Do not process the previous attack further.

			return

		end

		--------------------------------------------------
		-- COMBO INTERRUPTED
		-- Allow the current attack to finish recovery.
		--------------------------------------------------

		self.ComboIndex = 0
		self.ComboTimer = 0

	end

	--------------------------------------------------
	-- ATTACK RECOVERY / COMPLETION
	--------------------------------------------------

	if self.AttackTimer >= attackData.Recover then

		if self.ComboIndex == 0
			or self.ComboIndex >= NPCCombatConfig.ComboCount then

			self:EmitVFX("StopTrails")

		end
		
		self.Attacking = false
		self.CurrentAttackIndex = 0

		self.AttackTimer = 0
		self.PreviousAttackTimer = 0

		self.HitPerformed = false
		self.CurrentAttackData = nil
		self.HitCharacters = {}

		self.VFXWindupPlayed = false
		self.VFXShockwavePlayed = false
		
		if self.ComboIndex >= NPCCombatConfig.ComboCount then

			-- Final attack completed.

			self.ComboIndex = 0
			self.ComboTimer = 0

			self.Cooldown =
				NPCCombatConfig.ComboRecoveryTime

		elseif self.ComboIndex == 0 then

			-- Combo was interrupted.

			self.ComboTimer = 0

			self.Cooldown =
				NPCCombatConfig.AttackCooldown

		else

			-- Attack completed without chaining.

			self.Cooldown =
				NPCCombatConfig.AttackCooldown

		end
	end
end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function NPCCombatController:Destroy()

	if self.Destroyed then
		return
	end

	self.Attacking = false

	self.AttackTimer = 0
	self.PreviousAttackTimer = 0

	self.CurrentAttackData = nil
	self.HitCharacters = {}
	self:EmitVFX("Cleanup")
	
	self.NPCState = nil
	self.NPCStateMachine = nil

	self.Destroyed = true
end

return NPCCombatController