-- VelocityController.lua
-- StarterCharacterScripts.Movement.Modules
-- Module

local VelocityController = {}
VelocityController.__index = VelocityController

--------------------------------------------------
-- Constructor
--------------------------------------------------

function VelocityController.new(
	characterState,
	config
)

	local self =
		setmetatable(
			{},
			VelocityController
		)

	--------------------------------------------------
	-- Character
	--------------------------------------------------

	self.Humanoid =
		characterState:GetHumanoid()

	self.RootPart =
		characterState:GetRootPart()

	--------------------------------------------------
	-- Base Values
	--------------------------------------------------

	self.BaseSpeed =
		config.Base.WalkSpeed

	self.BaseJumpPower =
		config.Base.JumpPower

	--------------------------------------------------
	-- Resolved Values
	--------------------------------------------------

	self.CurrentSpeed =
		self.BaseSpeed

	self.CurrentJumpPower =
		self.BaseJumpPower

	--------------------------------------------------
	-- Dash
	--------------------------------------------------

	self.DashVelocity =
		Vector3.zero

	return self

end

--------------------------------------------------
-- Base Speed
--------------------------------------------------

function VelocityController:SetBaseSpeed(speed)

	if typeof(speed) ~= "number" then
		return false
	end

	self.BaseSpeed =
		math.max(
			0,
			speed
		)

	return true

end

function VelocityController:GetBaseSpeed()

	return self.BaseSpeed

end

--------------------------------------------------
-- Current Speed
--------------------------------------------------

function VelocityController:GetCurrentSpeed()

	return self.CurrentSpeed

end

--------------------------------------------------
-- Resolve Movement Speed
--------------------------------------------------

function VelocityController:ResolveSpeed(
	movementState
)

	movementState =
		movementState or {}

	local additive =
		movementState.Additive
		or {}

	local multiplier =
		movementState.Multiplier
		or {}

	--------------------------------------------------
	-- Start From Base
	--------------------------------------------------

	local speed =
		self.BaseSpeed

	--------------------------------------------------
	-- Additive Modifiers
	--------------------------------------------------

	for _, value in pairs(additive) do

		if typeof(value) == "number" then

			speed += value

		end

	end

	--------------------------------------------------
	-- Multiplicative Modifiers
	--------------------------------------------------

	for _, value in pairs(multiplier) do

		if typeof(value) == "number" then

			speed *= value

		end

	end

	--------------------------------------------------
	-- Clamp
	--------------------------------------------------

	return math.max(
		0,
		speed
	)

end

--------------------------------------------------
-- Apply Movement State
--------------------------------------------------

function VelocityController:SetMovementState(
	movementState
)

	local speed =
		self:ResolveSpeed(
			movementState
		)

	self.CurrentSpeed =
		speed

	self.Humanoid.WalkSpeed =
		speed

	return speed

end

--------------------------------------------------
-- Jump Power
--------------------------------------------------

function VelocityController:SetJumpPower(
	power
)

	if typeof(power) ~= "number" then
		return false
	end

	local jumpPower =
		math.max(
			0,
			power
		)

	self.CurrentJumpPower =
		jumpPower

	self.Humanoid.JumpPower =
		jumpPower

	return true

end

function VelocityController:GetJumpPower()

	return self.CurrentJumpPower

end

--------------------------------------------------
-- Dash Velocity
--------------------------------------------------

function VelocityController:SetDashVelocity(
	velocity
)

	if typeof(velocity) ~= "Vector3" then
		return false
	end

	self.DashVelocity =
		velocity

	--------------------------------------------------
	-- Preserve Vertical Velocity
	--------------------------------------------------

	local currentVelocity =
		self.RootPart.AssemblyLinearVelocity

	self.RootPart.AssemblyLinearVelocity =
		Vector3.new(
			velocity.X,
			currentVelocity.Y,
			velocity.Z
		)

	return true

end

--------------------------------------------------
-- Dash Velocity
--------------------------------------------------

function VelocityController:GetDashVelocity()

	return self.DashVelocity

end

--------------------------------------------------
-- Clear Dash Velocity
--------------------------------------------------

function VelocityController:ClearDashVelocity()

	self.DashVelocity =
		Vector3.zero

	--------------------------------------------------
	-- Preserve Vertical Velocity
	--------------------------------------------------

	local currentVelocity =
		self.RootPart.AssemblyLinearVelocity

	self.RootPart.AssemblyLinearVelocity =
		Vector3.new(
			0,
			currentVelocity.Y,
			0
		)

end

--------------------------------------------------
-- Reset
--------------------------------------------------

function VelocityController:Reset()

	--------------------------------------------------
	-- Reset Internal Values
	--------------------------------------------------

	self.CurrentSpeed =
		self.BaseSpeed

	self.CurrentJumpPower =
		self.BaseJumpPower

	self.DashVelocity =
		Vector3.zero

	--------------------------------------------------
	-- Reset Humanoid
	--------------------------------------------------

	self.Humanoid.WalkSpeed =
		self.CurrentSpeed

	self.Humanoid.JumpPower =
		self.CurrentJumpPower

	--------------------------------------------------
	-- Clear Horizontal Velocity
	--------------------------------------------------

	local currentVelocity =
		self.RootPart.AssemblyLinearVelocity

	self.RootPart.AssemblyLinearVelocity =
		Vector3.new(
			0,
			currentVelocity.Y,
			0
		)

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function VelocityController:Destroy()

	self.DashVelocity =
		Vector3.zero

	self.Humanoid =
		nil

	self.RootPart =
		nil

	self.BaseSpeed =
		nil

	self.BaseJumpPower =
		nil

	self.CurrentSpeed =
		nil

	self.CurrentJumpPower =
		nil

end

return VelocityController
