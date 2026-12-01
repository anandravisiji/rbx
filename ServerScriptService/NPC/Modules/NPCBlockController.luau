-- NPCBlockController.lua
-- ServerScriptService.NPC.Modules
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Players =
	game:GetService("Players")

local ServerScriptService =
	game:GetService("ServerScriptService")

local Workspace =
	game:GetService("Workspace")

--------------------------------------------------
-- SERVER COMBAT STATE
--------------------------------------------------

local ServerCombatState =
	require(
		ServerScriptService
		:WaitForChild("Combat")
		:WaitForChild("Modules")
		:WaitForChild("ServerCombatState")
	)

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local CombatAttackData =
	require(
		ReplicatedStorage
		:WaitForChild("Shared")
		:WaitForChild("CombatAttackData")
	)
local CombatConfig =
	require(
		ReplicatedStorage
		:WaitForChild("Shared")
		:WaitForChild("CombatConfig")
	)

local DEBUG_NPC_PARRY = true

--------------------------------------------------
-- CONFIG
--------------------------------------------------

local CONFIG = {
	-- Maximum intentional reaction delay.
	ReactionDelay = 0.03,

	-- How far ahead of the hit window the NPC
	-- tries to have its guard raised.
	AnticipationLead = 0.05,

	-- Probability of reacting to a new attack.
	BlockChance = 0.5,
	-- Fraction of defensive decisions that attempt a parry.
	-- This is applied only after the NPC decides to defend.
	ParryChance = 0.5,
	-- Time to wait after the current attack's recovery
	-- ends before lowering the guard.
	GuardInactivityTimeout = 1,
}

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local NPCBlockController = {}
NPCBlockController.__index = NPCBlockController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function NPCBlockController.new(
	npcState,
	npcCombatController,
	npcImpactController
)
	local self =
		setmetatable({}, NPCBlockController)

	self.NPCState = npcState
	self.NPCCombatController = npcCombatController
	self.NPCImpactController = npcImpactController

	self.Model = npcState.Model

	self.Blocking = false

	self.PendingBlock = false
	self.PendingBlockAt = 0

	self.LastAttackStartTimes = {}
	self.CurrentTarget = nil
	self.PendingBlockTarget = nil

	self.GuardTargetPlayer = nil
	self.LastGuardedAttackStartTime = nil
	self.GuardDeadline = 0
	
	self.Model:SetAttribute("IsBlocking", false)
	self.Model:SetAttribute("BlockUntil", 0)
	self.Model:SetAttribute("IsParrying", false)
	self.Model:SetAttribute("ParryUntil", 0)
	
	return self
end

--------------------------------------------------
-- STATE HELPERS
--------------------------------------------------

function NPCBlockController:IsBlocking()
	return self.Blocking
end

function NPCBlockController:IsStunned()
	if self.NPCImpactController
		and self.NPCImpactController.IsStunned
	then
		return self.NPCImpactController:IsStunned()
	end

	return false
end


function NPCBlockController:CanBlock()
	if not self.Model or not self.Model.Parent then
		return false
	end

	if self:IsStunned() then
		return false
	end

	return true
end

--------------------------------------------------
-- GUARD DEADLINE
--------------------------------------------------

function NPCBlockController:UpdateGuardDeadline(attackState)
	if not attackState
		or not attackState.StartTime
		or not attackState.AttackIndex
	then
		return
	end

	local attackData =
		CombatAttackData:GetAttack(
			attackState.AttackIndex
		)

	if not attackData or not attackData.Recover then
		return
	end

	-- Keep the guard through this attack's recovery,
	-- then allow a short pause for the next combo hit.
	self.GuardDeadline =
		attackState.StartTime
		+ attackData.Recover
		+ CONFIG.GuardInactivityTimeout

	-- BlockUntil uses server time, while attack timing
	-- uses os.clock(). Convert using the remaining time.
	local remaining =
		math.max(
			0,
			self.GuardDeadline - os.clock()
		)

	self.Model:SetAttribute(
		"BlockUntil",
		Workspace:GetServerTimeNow() + remaining
	)
end

--------------------------------------------------
-- TRACK COMBO WHILE GUARDING
--------------------------------------------------

function NPCBlockController:UpdateGuardForCombo()
	local targetPlayer = self.GuardTargetPlayer

	if not targetPlayer then
		return
	end

	local attackState =
		ServerCombatState.Get(targetPlayer)

	if not attackState then
		return
	end

	local startTime = attackState.StartTime

	if not startTime
		or attackState.AttackIndex == nil
	then
		return
	end

	-- A new StartTime means the player has begun
	-- another attack in the combo.
	if startTime == self.LastGuardedAttackStartTime then
		return
	end

	self.LastGuardedAttackStartTime = startTime

	self:UpdateGuardDeadline(attackState)
end

--------------------------------------------------
-- START BLOCK
--------------------------------------------------


function NPCBlockController:StartBlock()
	if self.Blocking then
		return
	end

	if not self:CanBlock() then
		return
	end

	-- Blocking interrupts the current attack and combo.
	if self.NPCCombatController then
		self.NPCCombatController:CancelAttack()
	end

	self.Blocking = true
	self.PendingBlock = false
	self.PendingBlockAt = 0

	self.GuardTargetPlayer =
		self.PendingBlockTarget or self.CurrentTarget

	self.PendingBlockTarget = nil

	self.LastGuardedAttackStartTime = nil

	self.Model:SetAttribute("IsBlocking", true)

	local attackState = nil

	if self.GuardTargetPlayer then
		attackState =
			ServerCombatState.Get(self.GuardTargetPlayer)
	end

	if attackState and attackState.StartTime then
		self.LastGuardedAttackStartTime =
			attackState.StartTime

		self:UpdateGuardDeadline(attackState)
	else
		-- Fallback if the attack state is no longer available.
		self.GuardDeadline =
			os.clock() + CONFIG.GuardInactivityTimeout

		self.Model:SetAttribute(
			"BlockUntil",
			Workspace:GetServerTimeNow()
				+ CONFIG.GuardInactivityTimeout
		)
	end
end


function NPCBlockController:StartParryWindow()
	if not self.Blocking or not self:CanBlock() then
		return false
	end

	local duration = CombatConfig.Timing.ParryWindow
	local parryUntil = Workspace:GetServerTimeNow() + duration

	self.Model:SetAttribute("IsParrying", true)
	self.Model:SetAttribute("ParryUntil", parryUntil)

	task.delay(duration, function()
		if not self.Model or not self.Model.Parent then
			return
		end

		-- Do not clear a newer parry window.
		if self.Model:GetAttribute("ParryUntil") ~= parryUntil then
			return
		end

		self.Model:SetAttribute("IsParrying", false)
		self.Model:SetAttribute("ParryUntil", 0)
	end)

	return true
end

--------------------------------------------------
-- STOP BLOCK
--------------------------------------------------

function NPCBlockController:StopBlock()
	self.Blocking = false
	self.PendingBlock = false
	self.PendingBlockAt = 0

	self.PendingBlockTarget = nil

	self.GuardTargetPlayer = nil
	self.LastGuardedAttackStartTime = nil
	self.GuardDeadline = 0
	
	if self.Model and self.Model.Parent then
		self.Model:SetAttribute("IsBlocking", false)
		self.Model:SetAttribute("BlockUntil", 0)
		self.Model:SetAttribute("IsParrying", false)
		self.Model:SetAttribute("ParryUntil", 0)
	end
end

--------------------------------------------------
-- RESOLVE TARGET MODEL
--------------------------------------------------

function NPCBlockController:ResolveTargetPlayer(target)
	if not target then
		return nil
	end

	-- NPCState:GetTarget() returns a character Model.
	-- ServerCombatState.Get() requires its Player.
	if target:IsA("Player") then
		return target
	end

	if target:IsA("Model") then
		return Players:GetPlayerFromCharacter(target)
	end

	return nil
end

--------------------------------------------------
-- DETECT AND ANTICIPATE ATTACK
--------------------------------------------------

function NPCBlockController:CheckTargetAttack(target)
	local targetPlayer =
		self:ResolveTargetPlayer(target)

	if not targetPlayer then
		self.CurrentTarget = nil
		self.PendingBlock = false
		self.PendingBlockAt = 0
		return
	end

	self.CurrentTarget = targetPlayer

	local attackState =
		ServerCombatState.Get(targetPlayer)

	if not attackState then
		return
	end

	--------------------------------------------------
	-- ACCEPTED ATTACK VALIDATION
	--------------------------------------------------

	if attackState.CurrentState ~= "Attacking"
		or attackState.CurrentAction ~= "Attack"
		or attackState.AttackIndex == nil
		or attackState.StartTime == nil
		or attackState.ActiveStart == nil
	then
		return
	end

	local startTime =
		attackState.StartTime

	-- One defensive decision per accepted attack.
	if self.LastAttackStartTimes[targetPlayer] == startTime then
		return
	end

	-- Do not make another defensive decision while
	-- already blocking or waiting to raise the guard.
	if self.Blocking or self.PendingBlock then
		-- Remember this attack so it isn't reconsidered
		-- after the current guard expires.
		self.LastAttackStartTimes[targetPlayer] = startTime
		return
	end

	-- Do not consume the attack if the NPC is temporarily
	-- unable to defend, such as while finishing its attack.
	if not self:CanBlock() then
		return
	end

	-- Record the decision before the random roll so the
	-- same attack cannot trigger another decision.
	self.LastAttackStartTimes[targetPlayer] = startTime


	--------------------------------------------------
	-- DEFENSIVE DECISION
	--------------------------------------------------

	if math.random() > CONFIG.BlockChance then
		return
	end

	local attemptParry =
		math.random() <= CONFIG.ParryChance

	--------------------------------------------------
	-- SCHEDULE THE GUARD
	--------------------------------------------------

	local now =
		os.clock()

	local hitStart =
		attackState.ActiveStart

	-- Normally react shortly after detection.
	local reactionTime =
		now + CONFIG.ReactionDelay

	-- If impact is imminent, raise the guard sooner.
	local anticipationTime =
		hitStart - CONFIG.AnticipationLead

	-- Choose the earlier time, but never schedule in
	-- the past. If the hit window has already started,
	-- the guard is raised immediately.
	self.PendingBlockAt =
		math.max(
			now,
			math.min(
				reactionTime,
				anticipationTime
			)
		)

	self.PendingBlock = true
	self.PendingDefense =
		attemptParry and "Parry" or "Block"
	self.PendingBlockTarget = targetPlayer
	
end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function NPCBlockController:Update(target)
	if not self.Model or not self.Model.Parent then
		return
	end

	--------------------------------------------------
	-- STUN INTERRUPTS BLOCKING
	--------------------------------------------------

	if self:IsStunned() then
		self:StopBlock()
		return
	end

	--------------------------------------------------
	-- TRACK COMBO AND EXPIRE GUARD
	--------------------------------------------------

	if self.Blocking then
		self:UpdateGuardForCombo()

		if os.clock() >= self.GuardDeadline then
			self:StopBlock()
		end
	end

	--------------------------------------------------
	-- DETECT ATTACK
	--------------------------------------------------

	self:CheckTargetAttack(target)

	--------------------------------------------------
	-- RAISE GUARD
	--------------------------------------------------


	if self.PendingBlock
		and os.clock() >= self.PendingBlockAt
	then
		if self:CanBlock() then
			local defense = self.PendingDefense

			self:StartBlock()

			if defense == "Parry" then
				self:StartParryWindow()
			end

			self.PendingDefense = nil
		else
			return
		end
	end

end

--------------------------------------------------
-- CLEANUP
--------------------------------------------------

function NPCBlockController:Destroy()
	self:StopBlock()

	table.clear(self.LastAttackStartTimes)

	self.CurrentTarget = nil
	self.NPCState = nil
	self.NPCCombatController = nil
	self.NPCImpactController = nil
	self.Model = nil
end

return NPCBlockController