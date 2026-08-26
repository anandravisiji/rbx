-- DashController.lua
-- StarterCharacterScripts.Movement.Modules
-- Module

local DashController = {}
DashController.__index = DashController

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

function DashController.new(
	characterState,
	velocityController,
	sprintController,
	inputController,
	config
)

	local self =
		setmetatable(
			{},
			DashController
		)

	--------------------------------------------------
	-- References
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.Velocity =
		velocityController

	self.Sprint =
		sprintController

	self.Input =
		inputController

	self.Config =
		config

	--------------------------------------------------
	-- Dash State
	--------------------------------------------------

	self.DashType =
		MovementEnums.Direction.None

	self.DashDirection =
		Vector3.zero

	self.LastDashTime =
		0

	self.DashStartTime =
		0

	--------------------------------------------------
	-- Post Dash
	--------------------------------------------------

	self.SprintAfterDash =
		false

	return self

end

--------------------------------------------------
-- State
--------------------------------------------------

function DashController:IsDashing()

	return self.CharacterState
		and self.CharacterState:IsDashing()

end

--------------------------------------------------
-- Update
--------------------------------------------------

function DashController:Update()

	--------------------------------------------------
	-- Active Dash
	--------------------------------------------------

	if self.CharacterState:IsDashing() then

		--------------------------------------------------
		-- Cancel
		--------------------------------------------------

		if self:ShouldCancelDash() then

			self:EndDash(false)

			return

		end

		--------------------------------------------------
		-- Continue
		--------------------------------------------------

		self:UpdateDash()

		return

	end

	--------------------------------------------------
	-- Start Dash Input
	--------------------------------------------------

	if self.Input:WasActionPressed(
		MovementEnums.Action.Dash
		) then

		if self:CanDash() then

			self:BeginDash()

		end

	end

end

--------------------------------------------------
-- Begin Dash
--------------------------------------------------

function DashController:BeginDash()

	--------------------------------------------------
	-- Root
	--------------------------------------------------

	local root =
		self.CharacterState:GetRootPart()

	if not root then

		return

	end

	--------------------------------------------------
	-- Movement Direction
	--------------------------------------------------

	local moveType =
		self.CharacterState:GetMoveDirection()

	--------------------------------------------------
	-- No Input
	--
	-- Standing still produces a backward dash.
	--------------------------------------------------

	if moveType ==
		MovementEnums.Direction.None then

		moveType =
			MovementEnums.Direction.Backward

	end

	self.DashType =
		moveType

	--------------------------------------------------
	-- Root Directions
	--------------------------------------------------

	local look =
		root.CFrame.LookVector

	local right =
		root.CFrame.RightVector

	--------------------------------------------------
	-- Remove Vertical Component
	--------------------------------------------------

	look =
		Vector3.new(
			look.X,
			0,
			look.Z
		)

	right =
		Vector3.new(
			right.X,
			0,
			right.Z
		)

	--------------------------------------------------
	-- Normalize
	--------------------------------------------------

	if look.Magnitude > 0.001 then

		look =
			look.Unit

	else

		look =
			Vector3.new(
				0,
				0,
				-1
			)

	end

	if right.Magnitude > 0.001 then

		right =
			right.Unit

	else

		right =
			Vector3.new(
				1,
				0,
				0
			)

	end

	--------------------------------------------------
	-- Resolve Direction
	--------------------------------------------------

	local direction

	if moveType ==
		MovementEnums.Direction.Forward then

		direction =
			look

	elseif moveType ==
		MovementEnums.Direction.ForwardLeft then

		direction =
			look - right

	elseif moveType ==
		MovementEnums.Direction.ForwardRight then

		direction =
			look + right

	elseif moveType ==
		MovementEnums.Direction.Left then

		direction =
			-right

	elseif moveType ==
		MovementEnums.Direction.Right then

		direction =
			right

	elseif moveType ==
		MovementEnums.Direction.Backward then

		direction =
			-look

	elseif moveType ==
		MovementEnums.Direction.BackwardLeft then

		direction =
			-look - right

	elseif moveType ==
		MovementEnums.Direction.BackwardRight then

		direction =
			-look + right

	else

		direction =
			-look

	end

	--------------------------------------------------
	-- Safety Normalize
	--------------------------------------------------

	if direction.Magnitude > 0.001 then

		self.DashDirection =
			direction.Unit

	else

		self.DashDirection =
			-look

	end

	--------------------------------------------------
	-- Character Dash Direction
	--------------------------------------------------

	self.CharacterState:SetDashDirection(
		moveType
	)

	--------------------------------------------------
	-- Activate Dash
	--------------------------------------------------

	self.CharacterState:SetDashing(
		true
	)

	--------------------------------------------------
	-- Timing
	--------------------------------------------------

	local now =
		time()

	self.LastDashTime =
		now

	self.DashStartTime =
		now

	--------------------------------------------------
	-- Determine Post-Dash Sprint
	--
	-- Only a forward dash while RUNNING can
	-- produce sprint after the dash.
	--------------------------------------------------

	self.SprintAfterDash =
		self.CharacterState:IsRunning()
		and (
			moveType ==
			MovementEnums.Direction.Forward

			or moveType ==
			MovementEnums.Direction.ForwardLeft

			or moveType ==
			MovementEnums.Direction.ForwardRight
		)

end

--------------------------------------------------
-- Update Dash
--------------------------------------------------

function DashController:UpdateDash()

	local duration =
		self.Config.Dash.Duration

	--------------------------------------------------
	-- Invalid Duration
	--------------------------------------------------

	if duration <= 0 then

		self:EndDash(true)

		return

	end

	--------------------------------------------------
	-- Elapsed
	--------------------------------------------------

	local elapsed =
		time() - self.DashStartTime

	--------------------------------------------------
	-- Complete
	--------------------------------------------------

	if elapsed >= duration then

		self:EndDash(true)

		return

	end

	--------------------------------------------------
	-- Progress
	--------------------------------------------------

	local alpha =
		elapsed / duration

	--------------------------------------------------
	-- Curve
	--------------------------------------------------

	local exponent =
		self.Config.Dash.CurveExponent

	local multiplier =
		math.max(
			0,
			1 - alpha ^ exponent
		)

	--------------------------------------------------
	-- Speed
	--------------------------------------------------

	local speed =
		self.Config.Dash.Speed
		* multiplier

	--------------------------------------------------
	-- Apply
	--------------------------------------------------

	self.Velocity:SetDashVelocity(
		self.DashDirection * speed
	)

end

--------------------------------------------------
-- Should Cancel Dash
--------------------------------------------------

function DashController:ShouldCancelDash()

	if self.CharacterState:IsDead() then

		return true

	end

	if self.CharacterState:IsStunned() then

		return true

	end

	if self.CharacterState:IsRagdolled() then

		return true

	end

	if self.CharacterState:IsBlocking() then

		return true

	end

	if self.CharacterState:IsAttacking() then

		return true

	end

	return false

end

--------------------------------------------------
-- End Dash
--------------------------------------------------

function DashController:EndDash(completed)

	--------------------------------------------------
	-- Was Active
	--------------------------------------------------

	local wasDashing =
		self.CharacterState:IsDashing()

	--------------------------------------------------
	-- Save Post-Dash Sprint Intent
	--------------------------------------------------

	local shouldSprintAfterDash =
		completed
		and wasDashing
		and self.SprintAfterDash

	--------------------------------------------------
	-- Clear Character Dash State
	--
	-- SetDashing(false) also clears
	-- CharacterState.DashDirection.
	--------------------------------------------------

	self.CharacterState:SetDashing(
		false
	)

	--------------------------------------------------
	-- Clear Velocity
	--------------------------------------------------

	self.Velocity:ClearDashVelocity()

	--------------------------------------------------
	-- Clear Local Dash State
	--------------------------------------------------

	self.DashDirection =
		Vector3.zero

	self.DashType =
		MovementEnums.Direction.None

	self.DashStartTime =
		0

	self.SprintAfterDash =
		false

	--------------------------------------------------
	-- Activate Temporary Sprint
	--------------------------------------------------

	if shouldSprintAfterDash then

		self.Sprint:SetSprintAfterDash(
			true
		)

	end

end

--------------------------------------------------
-- Can Dash
--------------------------------------------------

function DashController:CanDash()

	--------------------------------------------------
	-- Enabled
	--------------------------------------------------

	if not self.Config.Dash.Enabled then

		return false

	end

	--------------------------------------------------
	-- Already Dashing
	--------------------------------------------------

	if self.CharacterState:IsDashing() then

		return false

	end

	--------------------------------------------------
	-- Character Conditions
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

	if self.CharacterState:IsBlocking() then

		return false

	end

	if self.CharacterState:IsAttacking() then

		return false

	end

	--------------------------------------------------
	-- Cooldown
	--------------------------------------------------

	local now =
		time()

	if now - self.LastDashTime
		< self.Config.Dash.Cooldown then

		return false

	end

	--------------------------------------------------
	-- Valid
	--------------------------------------------------

	return true

end

--------------------------------------------------
-- Get Dash Type
--------------------------------------------------

function DashController:GetDashType()

	return self.DashType

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function DashController:Destroy()

	if self.CharacterState
		and self.CharacterState:IsDashing() then

		self:EndDash(false)

	elseif self.Velocity then

		self.Velocity:ClearDashVelocity()

	end

	self.CharacterState =
		nil

	self.Velocity =
		nil

	self.Sprint =
		nil

	self.Input =
		nil

	self.Config =
		nil

end

return DashController