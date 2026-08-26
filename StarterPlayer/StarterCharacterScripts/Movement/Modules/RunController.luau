-- RunController.lua
-- StarterCharacterScripts.Movement.Modules
-- Module

local RunController = {}
RunController.__index = RunController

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

function RunController.new(
	characterState,
	inputController,
	config
)

	local self =
		setmetatable(
			{},
			RunController
		)

	self.CharacterState =
		characterState

	self.Input =
		inputController

	self.Config =
		config

	--------------------------------------------------
	-- Run Intent
	--
	-- This represents what the player wants.
	--
	-- true  = player has toggled Run ON
	-- false = player has toggled Run OFF
	--
	-- It does NOT mean the character is currently
	-- running.
	--------------------------------------------------

	self.RunToggle =
		false

	return self

end

--------------------------------------------------
-- Update
--------------------------------------------------

function RunController:Update()

	--------------------------------------------------
	-- Process Input
	--------------------------------------------------

	self:UpdateInput()

	--------------------------------------------------
	-- Resolve Actual Running State
	--------------------------------------------------

	self:UpdateRunningState()

end

--------------------------------------------------
-- Input
--------------------------------------------------

function RunController:UpdateInput()

	if not self.Input:WasActionPressed(
		MovementEnums.Action.Run
		) then

		return

	end

	self.RunToggle =
		not self.RunToggle

end

--------------------------------------------------
-- Running State
--------------------------------------------------

function RunController:UpdateRunningState()

	local shouldRun =
		self:CanRun()

	--------------------------------------------------
	-- Only write when the value actually changes.
	--------------------------------------------------

	if self.CharacterState:IsRunning()
		== shouldRun then

		return

	end

	self.CharacterState:SetRunning(
		shouldRun
	)

end

--------------------------------------------------
-- Can Run
--------------------------------------------------

function RunController:CanRun()

	--------------------------------------------------
	-- System
	--------------------------------------------------

	if not self.Config.Run.Enabled then

		return false

	end

	--------------------------------------------------
	-- Player Intent
	--------------------------------------------------

	if not self.RunToggle then

		return false

	end

	--------------------------------------------------
	-- Character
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
	-- Combat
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
	-- Run intent remains active during dash.
	--------------------------------------------------

	if self.CharacterState:IsDashing() then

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
	-- Run is only valid while moving forward.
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

function RunController:IsForwardDirection(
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

function RunController:IsRunning()

	return self.CharacterState:IsRunning()

end

function RunController:IsRunToggled()

	return self.RunToggle

end

function RunController:GetRunToggle()

	return self.RunToggle

end

--------------------------------------------------
-- Set Run Toggle
--------------------------------------------------

function RunController:SetRunToggle(
	enabled
)

	self.RunToggle =
		enabled == true

	--------------------------------------------------
	-- Turning Run OFF immediately stops the actual
	-- running state.
	--------------------------------------------------

	if not self.RunToggle then

		self.CharacterState:SetRunning(
			false
		)

	end

end

--------------------------------------------------
-- Stop Run
--------------------------------------------------

function RunController:StopRun()

	self:SetRunToggle(
		false
	)

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function RunController:Destroy()

	self:StopRun()

	self.CharacterState =
		nil

	self.Input =
		nil

	self.Config =
		nil

end

return RunController
