-- AirController.lua
-- StarterCharacterScripts.Movement.Modules
-- Module

local AirController = {}
AirController.__index = AirController

--------------------------------------------------
-- Constructor
--------------------------------------------------

function AirController.new(characterState)

	local self =
		setmetatable(
			{},
			AirController
		)

	self.CharacterState =
		characterState

	self.Humanoid =
		characterState:GetHumanoid()

	self.RootPart =
		characterState:GetRootPart()

	--------------------------------------------------
	-- Ground Tracking
	--------------------------------------------------

	self.Grounded =
		true

	self.WasGrounded =
		true

	--------------------------------------------------
	-- Air Tracking
	--------------------------------------------------

	self.Jumping =
		false

	self.Falling =
		false

	--------------------------------------------------
	-- Landing
	--------------------------------------------------

	self.LandTime =
		0

	self.LandWindow =
		0.25

	return self

end

--------------------------------------------------
-- Grounded
--------------------------------------------------

function AirController:IsGrounded()

	return self.Grounded

end

--------------------------------------------------
-- Jumping
--------------------------------------------------

function AirController:IsJumping()

	return self.Jumping

end

--------------------------------------------------
-- Falling
--------------------------------------------------

function AirController:IsFalling()

	return self.Falling

end

--------------------------------------------------
-- Landing
--------------------------------------------------

function AirController:HasLanded()

	if self.LandTime <= 0 then

		return false

	end

	return time() - self.LandTime
		< self.LandWindow

end

--------------------------------------------------
-- Update
--------------------------------------------------

function AirController:Update()

	--------------------------------------------------
	-- Save Previous Ground State
	--------------------------------------------------

	self.WasGrounded =
		self.Grounded

	--------------------------------------------------
	-- Read Current Ground State
	--------------------------------------------------

	self.Grounded =
		self.Humanoid.FloorMaterial
		~= Enum.Material.Air

	--------------------------------------------------
	-- Detect Landing
	--------------------------------------------------

	if not self.WasGrounded
		and self.Grounded then

		self.LandTime =
			time()

	end

	--------------------------------------------------
	-- Grounded
	--------------------------------------------------

	if self.Grounded then

		self.Jumping =
			false

		self.Falling =
			false

		return

	end

	--------------------------------------------------
	-- Airborne
	--------------------------------------------------

	local verticalVelocity =
		self.RootPart.AssemblyLinearVelocity.Y

	--------------------------------------------------
	-- Vertical Movement
	--------------------------------------------------

	self.Jumping =
		verticalVelocity > 0

	self.Falling =
		verticalVelocity < 0

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function AirController:Destroy()

	self.CharacterState =
		nil

	self.Humanoid =
		nil

	self.RootPart =
		nil

	self.Grounded =
		false

	self.WasGrounded =
		false

	self.Jumping =
		false

	self.Falling =
		false

	self.LandTime =
		0

end

return AirController
