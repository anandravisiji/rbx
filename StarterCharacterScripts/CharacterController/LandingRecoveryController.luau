-- LandingRecoveryController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

local ReplicatedStorage =
	game:GetService(
		"ReplicatedStorage"
	)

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

local LandingRecoveryController = {}

LandingRecoveryController.__index =
	LandingRecoveryController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function LandingRecoveryController.new()

	local self =
		setmetatable(
			{},
			LandingRecoveryController
		)

	--------------------------------------------------
	-- CONFIG
	--------------------------------------------------

	self.HighRecoveryDuration =
		MovementConfig.Landing.High.RecoveryDuration

	self.HeroicRecoveryDuration =
		MovementConfig.Landing.Heroic.RecoveryDuration

	--------------------------------------------------
	-- RUNTIME
	--------------------------------------------------

	self.Active =
		false

	self.EndTime =
		0

	self.LandingType =
		nil

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- START
--------------------------------------------------

function LandingRecoveryController:Start(
	landingType
)

	if self.Destroyed then
		return false
	end

	local recoveryDuration

	if landingType == "High" then

		recoveryDuration =
			self.HighRecoveryDuration

	elseif landingType == "Heroic" then

		recoveryDuration =
			self.HeroicRecoveryDuration

	else

		return false

	end

	self.LandingType =
		landingType

	self.Active =
		true

	self.EndTime =
		os.clock()
		+
		recoveryDuration

	return true

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function LandingRecoveryController:Update()

	if self.Destroyed then
		return
	end

	if not self.Active then
		return
	end

	if os.clock() >= self.EndTime then

		self.Active =
			false

		self.EndTime =
			0

		self.LandingType =
			nil

	end

end

--------------------------------------------------
-- ACTIVE
--------------------------------------------------

function LandingRecoveryController:IsActive()

	if self.Destroyed then
		return false
	end

	self:Update()

	return self.Active

end

--------------------------------------------------
-- JUMP RESTRICTION
--------------------------------------------------

function LandingRecoveryController:IsJumpRestricted()

	return self:IsActive()

end

--------------------------------------------------
-- DASH RESTRICTION
--------------------------------------------------

function LandingRecoveryController:IsDashRestricted()

	return self:IsActive()

end

--------------------------------------------------
-- MOVEMENT RESTRICTION
--------------------------------------------------

function LandingRecoveryController:IsMovementRestricted()

	if self.Destroyed then
		return false
	end

	if not self:IsActive() then
		return false
	end

	return self.LandingType == "Heroic"

end

--------------------------------------------------
-- COMBAT RESTRICTION
--------------------------------------------------

function LandingRecoveryController:IsCombatRestricted()

	if self.Destroyed then
		return false
	end

	if not self:IsActive() then
		return false
	end

	return self.LandingType == "Heroic"

end

--------------------------------------------------
-- REMAINING TIME
--------------------------------------------------

function LandingRecoveryController:GetRemainingTime()

	if self.Destroyed then
		return 0
	end

	if not self:IsActive() then
		return 0
	end

	return math.max(
		0,
		self.EndTime - os.clock()
	)

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function LandingRecoveryController:Reset()

	if self.Destroyed then
		return false
	end

	self.Active =
		false

	self.EndTime =
		0

	self.LandingType =
		nil

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function LandingRecoveryController:Destroy()

	if self.Destroyed then
		return
	end

	self.Destroyed =
		true

	self.Active =
		false

	self.EndTime =
		0

	self.LandingType =
		nil

end

return LandingRecoveryController