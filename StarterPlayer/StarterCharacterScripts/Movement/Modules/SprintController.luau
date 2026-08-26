-- SprintController.lua
-- StarterCharacterScripts.Movement.Modules
-- Module

local SprintController = {}
SprintController.__index = SprintController

--------------------------------------------------
-- Services
--------------------------------------------------

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

--------------------------------------------------
-- Shared
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local MovementEnums =
	require(
		Shared:WaitForChild("MovementEnums")
	)

--------------------------------------------------
-- Constructor
--------------------------------------------------

function SprintController.new(
	characterState,
	config
)

	local self =
		setmetatable(
			{},
			SprintController
		)

	self.CharacterState =
		characterState

	self.Config =
		config

	--------------------------------------------------
	-- Sprint Intent
	--
	-- This is NOT a permanent player toggle.
	--
	-- It represents:
	--
	-- "The most recent valid forward dash has
	-- granted the player a temporary sprint window."
	--
	-- DashController activates this after the dash.
	--------------------------------------------------

	self.SprintAfterDash =
		false

	return self

end

--------------------------------------------------
-- Update
--------------------------------------------------

function SprintController:Update()

	--------------------------------------------------
	-- Resolve Actual Sprint State
	--------------------------------------------------

	local shouldSprint =
		self:CanSprint()

	--------------------------------------------------
	-- Update CharacterState
	--------------------------------------------------

	if self.CharacterState:IsSprinting()
		~= shouldSprint then

		self.CharacterState:SetSprinting(
			shouldSprint
		)

	end

	--------------------------------------------------
	-- Consume Temporary Sprint Intent
	--------------------------------------------------
	--
	-- Do not consume it during the dash.
	--
	-- The dash itself is responsible for deciding
	-- whether SprintAfterDash should be activated.
	--------------------------------------------------

	if not shouldSprint
		and self.SprintAfterDash
		and not self.CharacterState:IsDashing() then

		self.SprintAfterDash =
			false

	end

end

--------------------------------------------------
-- Can Sprint
--------------------------------------------------

function SprintController:CanSprint()

	--------------------------------------------------
	-- System Enabled
	--------------------------------------------------

	if not self.Config.Sprint.Enabled then

		return false

	end

	--------------------------------------------------
	-- Sprint Intent
	--------------------------------------------------

	if not self.SprintAfterDash then

		return false

	end

	--------------------------------------------------
	-- Character Restrictions
	--------------------------------------------------

	if self.CharacterState:IsDead() then

		return false

	end

	if self.CharacterState:IsStunned() then

		return false

	end

	if self.CharacterState:IsRagdolled() then

		return false

	end

	--------------------------------------------------
	-- Combat Restrictions
	--------------------------------------------------

	if self.CharacterState:IsBlocking() then

		return false

	end

	if self.CharacterState:IsAttacking() then

		return false

	end

	--------------------------------------------------
	-- Dash
	--
	-- Sprint begins only AFTER the dash.
	--------------------------------------------------

	if self.CharacterState:IsDashing() then

		return false

	end

	--------------------------------------------------
	-- Run Requirement
	--
	-- RunToggle itself is owned by RunController.
	--
	-- CharacterState.Running represents the actual
	-- resolved run state.
	--------------------------------------------------

	if not self.CharacterState:IsRunning() then

		return false

	end

	--------------------------------------------------
	-- Movement
	--------------------------------------------------

	if not self.CharacterState:IsMoving() then

		return false

	end

	--------------------------------------------------
	-- Direction
	--
	-- Sprint requires forward movement.
	--------------------------------------------------

	local direction =
		self.CharacterState:GetMoveDirection()

	if not self:IsForwardDirection(
		direction
		) then

		return false

	end

	--------------------------------------------------
	-- Allowed
	--------------------------------------------------

	return true

end

--------------------------------------------------
-- Forward Direction
--------------------------------------------------

function SprintController:IsForwardDirection(
	direction
)

	return direction ==
		MovementEnums.Direction.Forward

		or direction ==
		MovementEnums.Direction.ForwardLeft

		or direction ==
		MovementEnums.Direction.ForwardRight

end

--------------------------------------------------
-- State
--------------------------------------------------

function SprintController:IsSprinting()

	return self.CharacterState:IsSprinting()

end

--------------------------------------------------
-- Dash Activation
--------------------------------------------------

function SprintController:SetSprintAfterDash(
	enabled
)

	self.SprintAfterDash =
		enabled == true

	--------------------------------------------------
	-- If disabled, immediately stop actual sprint.
	--------------------------------------------------

	if not self.SprintAfterDash then

		self.CharacterState:SetSprinting(
			false
		)

	end

end

function SprintController:GetSprintAfterDash()

	return self.SprintAfterDash

end

--------------------------------------------------
-- Stop Sprint
--------------------------------------------------

function SprintController:StopSprint()

	self.SprintAfterDash =
		false

	self.CharacterState:SetSprinting(
		false
	)

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function SprintController:Destroy()

	self:StopSprint()

	self.CharacterState =
		nil

	self.Config =
		nil

end

return SprintController