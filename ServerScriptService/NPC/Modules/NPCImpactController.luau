-- NPCImpactController.lua
-- ServerScriptService.NPC.Modules
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Workspace =
	game:GetService("Workspace")

--------------------------------------------------
-- MODULES
--------------------------------------------------

local CombatModules =
	game:GetService("ServerScriptService")
	:WaitForChild("Combat")
	:WaitForChild("Modules")

local ImpactService =
	require(
		CombatModules:WaitForChild("ImpactService")
	)

local ServerImpactState =
	require(
		CombatModules:WaitForChild("ServerImpactState")
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local NPCImpactController = {}

NPCImpactController.__index =
	NPCImpactController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function NPCImpactController.new(
	npcState,
	npcStateMachine,
	npcCombatController,
	npcMovementController
)

	assert(
		npcState,
		"NPCImpactController requires NPCState"
	)

	assert(
		npcStateMachine,
		"NPCImpactController requires NPCStateMachine"
	)

	assert(
		npcCombatController,
		"NPCImpactController requires NPCCombatController"
	)

	assert(
		npcMovementController,
		"NPCImpactController requires NPCMovementController"
	)

	local self =
		setmetatable(
			{},
			NPCImpactController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.NPCState =
		npcState

	self.NPCStateMachine =
		npcStateMachine

	self.NPCCombatController =
		npcCombatController

	self.NPCMovementController =
		npcMovementController

	--------------------------------------------------
	-- STUN
	--------------------------------------------------

	self.Stunned =
		false

	self.StunType =
		nil

	self.StunPriority =
		nil

	self.StunUntil =
		nil

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Destroyed =
		false

	return self
end

--------------------------------------------------
-- IS STUNNED
--------------------------------------------------

function NPCImpactController:IsStunned()

	if self.Destroyed then
		return false
	end

	return self.Stunned
end

--------------------------------------------------
-- CAN RECEIVE IMPACT
--------------------------------------------------

function NPCImpactController:CanReceiveImpact()

	if self.Destroyed then
		return false
	end

	if not self.NPCState:IsAlive() then
		return false
	end

	if self.NPCStateMachine:IsState("Dead") then
		return false
	end

	return true
end

--------------------------------------------------
-- KNOCKBACK CHECK
--------------------------------------------------

function NPCImpactController:IsKnockbackActive()

	local model = self.NPCState.Model

	if not model then
		return false
	end

	local knockbackUntil =
		model:GetAttribute("KnockbackUntil") or 0

	return Workspace:GetServerTimeNow() < knockbackUntil
end

--------------------------------------------------
-- RESTRICT MOVEMENT
--------------------------------------------------

function NPCImpactController:RestrictMovement()

	-- Preserve physical knockback.
	if self:IsKnockbackActive() then
		return
	end

	local humanoid =
		self.NPCState.Humanoid

	local root =
		self.NPCState.RootPart

	if not humanoid or not root then
		return
	end

	humanoid:Move(Vector3.zero)
	humanoid:MoveTo(root.Position)
end

--------------------------------------------------
-- ENTER STUN
--------------------------------------------------

function NPCImpactController:EnterStun()

	if not self:CanReceiveImpact() then
		return false
	end

	local impactState =
		ServerImpactState.Get(
			self.NPCState.Model
		)

	if not impactState
		or not impactState.StunUntil
	then
		return false
	end

	--------------------------------------------------
	-- COPY AUTHORITATIVE STUN DATA
	--------------------------------------------------

	self.Stunned =
		true

	self.StunType =
		impactState.StunType

	self.StunPriority =
		impactState.StunPriority

	self.StunUntil =
		impactState.StunUntil

	self.NPCState.Stunned =
		true

	--------------------------------------------------
	-- INTERRUPT COMBAT
	--------------------------------------------------

	self.NPCCombatController:CancelAttack()

	--------------------------------------------------
	-- RESTRICT MOVEMENT
	--------------------------------------------------

	self:RestrictMovement()

	--------------------------------------------------
	-- ENTER STUNNED STATE
	--------------------------------------------------

	if not self.NPCStateMachine:IsState("Stunned") then

		local transitioned =
			self.NPCStateMachine:TryTransition(
				"Stunned"
			)

		if not transitioned then

			warn(
				"[NPCImpactController] Failed to enter Stunned state"
			)

			-- Roll back local stun data.
			self.Stunned = false
			self.StunType = nil
			self.StunPriority = nil
			self.StunUntil = nil

			self.NPCState.Stunned = false

			return false
		end
	end

	return true
end

--------------------------------------------------
-- APPLY STUN
--------------------------------------------------
--
-- Call this after StunCoordinator:ApplyStun().
-- The shared server impact system remains the
-- authority for stun priority and duration.
--------------------------------------------------

function NPCImpactController:ApplyStun()

	if not self:CanReceiveImpact() then
		return false
	end

	if not ImpactService:IsStunned(
		self.NPCState.Model
		) then
		return false
	end

	return self:EnterStun()
end

--------------------------------------------------
-- EXIT STUN
--------------------------------------------------

function NPCImpactController:ExitStun()

	if self.Destroyed then
		return false
	end

	if not self.Stunned then
		return false
	end

	--------------------------------------------------
	-- CLEAR LOCAL STUN
	--------------------------------------------------

	self.Stunned = false

	self.StunType = nil
	self.StunPriority = nil
	self.StunUntil = nil

	self.NPCState.Stunned = false

	--------------------------------------------------
	-- RESTORE AI CONTROL
	--------------------------------------------------

	if self.NPCState:IsAlive()
		and self.NPCStateMachine:IsState("Stunned")
	then

		self.NPCStateMachine:TryTransition(
			"Idle"
		)

	end

	return true
end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function NPCImpactController:Update()

	if self.Destroyed then
		return
	end

	if not self.NPCState:IsAlive() then
		self:Reset()
		return
	end

	--------------------------------------------------
	-- DETECT SHARED SERVER STUN
	--------------------------------------------------

	if not self.Stunned then

		if ImpactService:IsStunned(
			self.NPCState.Model
			) then

			self:EnterStun()

		end

		return
	end

	--------------------------------------------------
	-- REFRESH LOCAL STUN DATA
	--------------------------------------------------

	local impactState =
		ServerImpactState.Get(
			self.NPCState.Model
		)

	if impactState then

		self.StunType =
			impactState.StunType

		self.StunPriority =
			impactState.StunPriority

		self.StunUntil =
			impactState.StunUntil

	end

	--------------------------------------------------
	-- KEEP NPC RESTRICTED
	--------------------------------------------------

	self:RestrictMovement()

	--------------------------------------------------
	-- STUN EXPIRATION
	--------------------------------------------------

	local now =
		Workspace:GetServerTimeNow()

	if not self.StunUntil
		or now >= self.StunUntil
		or not ImpactService:IsStunned(
			self.NPCState.Model
		)
	then

		self:ExitStun()

	end
end

--------------------------------------------------
-- RESET
--------------------------------------------------

function NPCImpactController:Reset()

	if self.Destroyed then
		return false
	end

	self.Stunned = false

	self.StunType = nil
	self.StunPriority = nil
	self.StunUntil = nil

	if self.NPCState then
		self.NPCState.Stunned = false
	end

	return true
end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function NPCImpactController:Destroy()

	if self.Destroyed then
		return
	end

	self:Reset()

	self.NPCState = nil
	self.NPCStateMachine = nil
	self.NPCCombatController = nil
	self.NPCMovementController = nil

	self.Destroyed = true
end

return NPCImpactController