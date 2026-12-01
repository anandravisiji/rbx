
-- VelocityController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local ReplicatedStorage =
	game:GetService(
		"ReplicatedStorage"
	)

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild(
		"Shared"
	)

local MovementConfig =
	require(
		Shared:WaitForChild(
			"MovementConfig"
		)
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local VelocityController = {}
VelocityController.__index = VelocityController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function VelocityController.new(
	characterState
)

	assert(
		characterState,
		"VelocityController requires CharacterState"
	)

	local self =
		setmetatable(
			{},
			VelocityController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.Humanoid =
		characterState:GetHumanoid()

	--------------------------------------------------
	-- BASE VALUES
	--------------------------------------------------

	self.BaseWalkSpeed =
		MovementConfig.Base.WalkSpeed


	--------------------------------------------------
	-- TARGET VALUES
	--------------------------------------------------
	--
	-- These are the ordinary movement values requested
	-- by the movement system.
	--
	-- MovementController / SprintController can change
	-- these values.
	--
	-- VelocityController applies them to the Humanoid
	-- unless movement is temporarily restricted.
	--------------------------------------------------

	self.TargetWalkSpeed =
		self.BaseWalkSpeed

	--------------------------------------------------
	-- CURRENT VALUES
	--------------------------------------------------

	self.CurrentWalkSpeed =
		self.BaseWalkSpeed

	--------------------------------------------------
	-- TEMPORARY RESTRICTION
	--------------------------------------------------
	--
	-- When true:
	-- WalkSpeed = 0
	--
	-- Target movement values remain preserved.
	-- Jumping is controlled separately by
	-- MovementController:SetJumpRestricted().
	--------------------------------------------------

	self.MovementRestricted =
		false

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Destroyed =
		false

	--------------------------------------------------
	-- INITIAL RESOLUTION
	--------------------------------------------------

	self:Recalculate()

	return self

end

--------------------------------------------------
-- BASE WALK SPEED
--------------------------------------------------

function VelocityController:GetBaseWalkSpeed()

	if self.Destroyed then
		return 0
	end

	return self.BaseWalkSpeed

end

--------------------------------------------------

function VelocityController:SetBaseWalkSpeed(
	speed
)

	if self.Destroyed then
		return false
	end

	if typeof(speed) ~= "number" then
		return false
	end

	self.BaseWalkSpeed =
		math.max(
			0,
			speed
		)

	return true

end

--------------------------------------------------
-- WALK SPEED
--------------------------------------------------

function VelocityController:SetWalkSpeed(
	speed
)

	if self.Destroyed then
		return false
	end

	if typeof(speed) ~= "number" then
		return false
	end

	self.TargetWalkSpeed =
		math.max(
			0,
			speed
		)

	return true

end

--------------------------------------------------

function VelocityController:GetWalkSpeed()

	if self.Destroyed then
		return 0
	end

	return self.CurrentWalkSpeed

end

--------------------------------------------------

function VelocityController:GetTargetWalkSpeed()

	if self.Destroyed then
		return 0
	end

	return self.TargetWalkSpeed

end

--------------------------------------------------
-- RESET WALK SPEED
--------------------------------------------------

function VelocityController:ResetWalkSpeed()

	if self.Destroyed then
		return false
	end

	self.TargetWalkSpeed =
		self.BaseWalkSpeed

	return true

end

--------------------------------------------------
-- MOVEMENT RESTRICTION
--------------------------------------------------

function VelocityController:SetMovementRestricted(
	restricted
)

	if self.Destroyed then
		return false
	end

	if typeof(restricted) ~= "boolean" then
		return false
	end

	self.MovementRestricted =
		restricted

	--------------------------------------------------
	-- APPLY IMMEDIATELY
	--------------------------------------------------

	self:Recalculate()

	return true

end

--------------------------------------------------

function VelocityController:IsMovementRestricted()

	if self.Destroyed then
		return false
	end

	return self.MovementRestricted

end

--------------------------------------------------
-- RECALCULATE
--------------------------------------------------

function VelocityController:Recalculate()

	if self.Destroyed then
		return false
	end

	if not self.Humanoid then
		return false
	end

	--------------------------------------------------
	-- RESOLVE
	--------------------------------------------------

	if self.MovementRestricted then

		self.CurrentWalkSpeed =
			0

	else

		self.CurrentWalkSpeed =
			self.TargetWalkSpeed

	end

	--------------------------------------------------
	-- APPLY
	--------------------------------------------------

	self.Humanoid.WalkSpeed =
		self.CurrentWalkSpeed
	
	return true

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function VelocityController:Reset()

	if self.Destroyed then
		return false
	end

	--------------------------------------------------
	-- RESTORE BASE VALUES
	--------------------------------------------------

	self.TargetWalkSpeed =
		self.BaseWalkSpeed

	--------------------------------------------------
	-- APPLY
	--------------------------------------------------

	self:Recalculate()

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function VelocityController:Destroy()

	if self.Destroyed then
		return
	end

	self.Destroyed =
		true

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		nil

	self.Humanoid =
		nil

	--------------------------------------------------
	-- VALUES
	--------------------------------------------------

	self.BaseWalkSpeed =
		nil

	self.TargetWalkSpeed =
		nil

	self.CurrentWalkSpeed =
		nil

	self.MovementRestricted =
		nil

end

return VelocityController