-- ImpactController.lua
-- StarterCharacterScripts.CharacterController
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

--------------------------------------------------
-- REFERENCES
--------------------------------------------------

local Remotes =
	ReplicatedStorage:WaitForChild("Remotes")

local HitReactionEvent =
	Remotes:WaitForChild("HitReactionEvent")

local StunEvent =
	Remotes:WaitForChild("StunEvent")

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local CombatEnums =
	require(
		Shared:WaitForChild("CombatEnums")
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local ImpactController = {}

ImpactController.__index =
	ImpactController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function ImpactController.new(
	characterState,
	combatStateMachine,
	movementController,
	combatController,
	animationController
)

	assert(
		characterState,
		"ImpactController requires CharacterState"
	)

	assert(
		combatStateMachine,
		"ImpactController requires CombatStateMachine"
	)

	assert(
		movementController,
		"ImpactController requires MovementController"
	)

	assert(
		animationController,
		"ImpactController requires AnimationController"
	)

	local self =
		setmetatable(
			{},
			ImpactController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.CombatStateMachine =
		combatStateMachine

	self.MovementController =
		movementController

	self.CombatController =
		combatController

	self.AnimationController =
		animationController

	--------------------------------------------------
	-- STUN STATE
	--------------------------------------------------

	self.Stunned =
		false

	self.StunType =
		nil

	self.StunPriority =
		nil

	self.StunUntil =
		0

	--------------------------------------------------
	-- CONNECTIONS
	--------------------------------------------------

	self.HitReactionConnection =
		nil

	self.StunConnection =
		nil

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
-- HIT REACTION
--------------------------------------------------

function ImpactController:OnHitReaction(
	hitIndex,
	options
)
	if self.Destroyed then
		return
	end

	if not self.CharacterState:IsAlive() then
		return
	end

	--------------------------------------------------
	-- VALIDATE HIT REACTION INDEX
	--------------------------------------------------

	if type(hitIndex) ~= "number"
		or hitIndex % 1 ~= 0
		or hitIndex < 1
		or hitIndex > 6 then
		return
	end

	options = options or {}

	self.AnimationController:PlayHitReaction(
		hitIndex,
		options
	)
end

--------------------------------------------------
-- ENTER STUN
--------------------------------------------------

function ImpactController:EnterStun(
	stunData
)

	if self.Destroyed then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	if typeof(stunData) ~= "table" then
		return false
	end

	--------------------------------------------------
	-- UPDATE STUN DATA
	--------------------------------------------------

	self.Stunned = true

	self.StunType =
		stunData.StunType

	self.StunPriority =
		stunData.StunPriority

	self.StunUntil =
		stunData.StunUntil or 0
	
	--------------------------------------------------
	-- COMBAT STATE FIRST
	--------------------------------------------------

	local currentState =
		self.CombatStateMachine:
		GetState()

	if currentState ~=
		CombatEnums.State.Stunned
	then

		self.CombatStateMachine:
			ForceState(
				CombatEnums.State.Stunned
			)

	end

	--------------------------------------------------
	-- CANCEL COMBAT
	--------------------------------------------------

	if self.CombatController
		and self.CombatController.CancelAll
	then

		self.CombatController:
			CancelAll()

	end

	--------------------------------------------------
	-- RESTRICT MOVEMENT
	--------------------------------------------------

	self.MovementController:
		SetMovementRestricted(true)
	
	--------------------------------------------------
	-- PLAY STUN ANIMATION
	--------------------------------------------------

	if not self.AnimationController then
		return false
	end

	if not self.AnimationController:IsStunAnimationPlaying() then

		self.AnimationController:
			PlayStunAnimation()

	end

	return true

end

--------------------------------------------------
-- EXIT STUN
--------------------------------------------------

function ImpactController:ExitStun()

	if self.Destroyed then
		return false
	end

	if not self.Stunned then
		return false
	end
	
	self.Stunned =
		false

	self.StunType =
		nil

	self.StunPriority =
		nil

	self.StunUntil =
		0

	--------------------------------------------------
	-- STOP STUN ANIMATION
	--------------------------------------------------

	self.AnimationController:
		StopStunAnimation()

	--------------------------------------------------
	-- RESTORE MOVEMENT
	--------------------------------------------------

	self.MovementController:
		SetMovementRestricted(false)
	
	--------------------------------------------------
	-- RESTORE COMBAT STATE
	--------------------------------------------------

	local currentState =
		self.CombatStateMachine:
		GetState()

	if currentState ==
		CombatEnums.State.Stunned
	then

		self.CombatStateMachine:
			ForceState(
				CombatEnums.State.Idle
			)

	end

	return true

end

--------------------------------------------------
-- STUN EVENT
--------------------------------------------------

function ImpactController:OnStunEvent(
	stunData
)

	if self.Destroyed then
		return
	end

	if typeof(stunData) ~= "table" then
		return
	end

	local action =
		stunData.Action

	--------------------------------------------------
	-- START / REPLACE
	--------------------------------------------------

	if
		action == "Start"
		or action == "Replace"
	then

		self:EnterStun(stunData)

		--------------------------------------------------
		-- REFRESH
		--------------------------------------------------

	elseif action == "Refresh" then

		self.Stunned =
			true

		self.StunType =
			stunData.StunType

		self.StunPriority =
			stunData.StunPriority

		self.StunUntil =
			stunData.StunUntil or self.StunUntil

		--------------------------------------------------
		-- COMBAT STATE
		--------------------------------------------------

		local currentState =
			self.CombatStateMachine:
			GetState()

		if currentState ~=
			CombatEnums.State.Stunned
		then

			self.CombatStateMachine:
				ForceState(
					CombatEnums.State.Stunned
				)

		end

		--------------------------------------------------
		-- CANCEL COMBAT
		--------------------------------------------------

		if self.CombatController
			and self.CombatController.CancelAll
		then

			self.CombatController:
				CancelAll()

		end

		--------------------------------------------------
		-- RESTRICT MOVEMENT
		--------------------------------------------------

		self.MovementController:
			SetMovementRestricted(true)
		
		--------------------------------------------------
		-- STUN ANIMATION
		--------------------------------------------------

		if not self.AnimationController:IsStunAnimationPlaying() then

			self.AnimationController:
				PlayStunAnimation()

		end

	end

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function ImpactController:Update()

	if self.Destroyed then
		return
	end

	if not self.Stunned then
		return
	end

	if not self.CharacterState:IsAlive() then

		self:ExitStun()

		return

	end

	--------------------------------------------------
	-- SERVER-SYNCHRONIZED TIME
	--------------------------------------------------

	local currentTime =
		workspace:GetServerTimeNow()
	
	
	if currentTime >= self.StunUntil then

		self:ExitStun()

	end

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function ImpactController:Initialize()

	if self.Destroyed then
		return false
	end

	if self.Initialized then
		return false
	end

	--------------------------------------------------
	-- HIT REACTION CONNECTION
	--------------------------------------------------

	self.HitReactionConnection =
		HitReactionEvent.OnClientEvent:
		Connect(
			function(
				hitIndex,
				options
			)
				self:OnHitReaction(
					hitIndex,
					options
				)
			end
		)

	--------------------------------------------------
	-- STUN CONNECTION
	--------------------------------------------------

	self.StunConnection =
		StunEvent.OnClientEvent:
		Connect(
			function(stunData)

				self:OnStunEvent(
					stunData
				)

			end
		)

	self.Initialized =
		true

	return true

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function ImpactController:Reset()

	if self.Destroyed then
		return false
	end

	if self.Stunned then
		self:ExitStun()
	end

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function ImpactController:Destroy()

	if self.Destroyed then
		return
	end

	if self.HitReactionConnection then

		self.HitReactionConnection:
			Disconnect()

		self.HitReactionConnection =
			nil

	end

	if self.StunConnection then

		self.StunConnection:
			Disconnect()

		self.StunConnection =
			nil

	end

	if self.Stunned then
		self:ExitStun()
	end

	self.CharacterState =
		nil

	self.CombatStateMachine =
		nil

	self.MovementController =
		nil

	self.CombatController =
		nil

	self.AnimationController =
		nil

	self.Initialized =
		false

	self.Destroyed =
		true

end

return ImpactController