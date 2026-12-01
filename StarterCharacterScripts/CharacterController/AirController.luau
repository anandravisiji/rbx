-- AirController.lua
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

local MovementEnums =
	require(
		Shared:WaitForChild(
			"MovementEnums"
		)
	)

local MovementConfig =
	require(
		Shared:WaitForChild(
			"MovementConfig"
		)
	)

local LandingClassifier =
	require(
		Shared:WaitForChild("LandingClassifier")
	)

local LandingVFXController =
	require(
		Shared
		:WaitForChild("CharacterVFX")
		:WaitForChild("LandingVFXController")
	)

local MovementVFXRelay =
	require(
		script.Parent:WaitForChild(
			"MovementVFXRelay"
		)
	)

local AirTrailsVFXController = require(
	Shared:WaitForChild("CharacterVFX"):WaitForChild("AirTrailsVFXController")
)

local AirController = {}

AirController.__index =
	AirController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function AirController.new(
	characterState,
	stateMachine,
	landingRecoveryController
)

	assert(
		characterState,
		"AirController requires CharacterState"
	)

	assert(
		stateMachine,
		"AirController requires StateMachine"
	)

	assert(
		landingRecoveryController,
		"AirController requires LandingRecoveryController"
	)

	local self =
		setmetatable(
			{},
			AirController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.StateMachine =
		stateMachine

	self.LandingRecoveryController =
		landingRecoveryController

	self.LandingVFXController =
		LandingVFXController.new(
			characterState
		)

	self.AirTrailsVFXController = AirTrailsVFXController.new(
		characterState.Character
	)
	--------------------------------------------------
	-- CONFIG
	--------------------------------------------------

	self.Enabled =
		MovementConfig.Air.Enabled

	--------------------------------------------------
	-- LAND EVENT
	--------------------------------------------------

	self.Landed =
		false

	self.HighestAirborneY =
		nil

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function AirController:Update()

	if self.Destroyed then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	--------------------------------------------------
	-- LAND EVENT IS ONLY TRUE FOR THIS UPDATE
	--------------------------------------------------

	self.Landed =
		false

	--------------------------------------------------
	-- AIR MOVEMENT DISABLED
	--------------------------------------------------

	if not self.Enabled then
		return false
	end

	--------------------------------------------------
	-- CURRENT PHYSICAL STATE
	--------------------------------------------------

	local grounded =
		self.CharacterState:IsGrounded()

	--------------------------------------------------
	-- AIRBORNE
	--------------------------------------------------

	if not grounded then

		-- Air trails are shared by ascent, descent and mid-air dash.
		if self.AirTrailsVFXController then
			self.AirTrailsVFXController:Start()
		end

		--------------------------------------------------
		-- DO NOT INTERRUPT DASH
		--------------------------------------------------

		local currentY =
			self.CharacterState.RootPart.Position.Y

		if self.HighestAirborneY == nil
			or currentY > self.HighestAirborneY
		then

			self.HighestAirborneY =
				currentY

		end

		if self.StateMachine:Is(
			MovementEnums.State.Dash
			) then

			return false

		end

		--------------------------------------------------
		-- ASCENDING
		--------------------------------------------------

		if self.CharacterState:IsAscending() then

			local currentState =
				self.StateMachine:GetState()

			--------------------------------------------------
			-- ENTER JUMP
			--------------------------------------------------

			if currentState
				~= MovementEnums.State.Jump
			then

				local transitioned =
					self.StateMachine:TryTransition(
						MovementEnums.State.Jump
					)

			end

			return false

		end

		--------------------------------------------------
		-- DESCENDING
		--------------------------------------------------

		if self.CharacterState:IsDescending() then

			local currentState =
				self.StateMachine:GetState()

			--------------------------------------------------
			-- ENTER FALL
			--------------------------------------------------

			if currentState
				== MovementEnums.State.Jump
			then

				local transitioned =
					self.StateMachine:TryTransition(
						MovementEnums.State.Fall
					)

			end

			return false

		end

		--------------------------------------------------
		-- AIRBORNE BUT VERTICAL VELOCITY IS NEUTRAL
		--
		-- Do not guess a new state here.
		--------------------------------------------------

		return false

	end

	--------------------------------------------------
	-- GROUNDED
	--------------------------------------------------

	local previousState =
		self.StateMachine:GetState()

	--------------------------------------------------
	-- LANDING
	--
	-- LAND CAN ONLY HAPPEN FROM:
	--
	-- Jump -> Land
	-- Fall -> Land
	--
	-- NEVER:
	--
	-- Idle -> Land
	-- Walk -> Land
	-- Sprint -> Land
	--
	--------------------------------------------------

	if
		previousState
		== MovementEnums.State.Jump
		or previousState
		== MovementEnums.State.Fall
	then

		local landingY =
			self.CharacterState.RootPart.Position.Y

		local landingDistance =
			0

		if self.HighestAirborneY then

			landingDistance =
				self.HighestAirborneY
			- landingY

		end

		local landingType =
			LandingClassifier.Classify(
				landingDistance
			)

		self.CharacterState:SetLandingType(
			landingType
		)

		if
			landingType ==
			LandingClassifier.Type.High
			or
			landingType ==
			LandingClassifier.Type.Heroic
		then

			self.LandingRecoveryController:Start(
				landingType
			)

		end

		local transitioned =
			self.StateMachine:TryTransition(
				MovementEnums.State.Land
			)

		if transitioned then

			self.Landed =
				true

			if self.AirTrailsVFXController then
				self.AirTrailsVFXController:Stop()
			end

			--------------------------------------------------
			-- LANDING VFX
			--------------------------------------------------

			if landingType == LandingClassifier.Type.High then
				self.LandingVFXController:PlayHeavyLanding()

			elseif landingType == LandingClassifier.Type.Heroic then
				self.LandingVFXController:PlayHeroicLanding()

			else
				self.LandingVFXController:PlayNormalLanding()
			end

			-- Server measures the fall itself and relays the effect to others.
			MovementVFXRelay.Land()


			self.HighestAirborneY =
				nil

			return true

		end

	end

	--------------------------------------------------
	-- NORMAL GROUNDED STATE
	--
	-- Do nothing here.
	--
	-- MovementController is responsible for resolving:
	--
	-- Idle
	-- Walk
	-- Sprint
	--
	--------------------------------------------------

	return false

end

--------------------------------------------------
-- AIRBORNE
--------------------------------------------------

function AirController:IsAirborne()

	if self.Destroyed then
		return false
	end

	return self.CharacterState:IsAirborne()

end

--------------------------------------------------
-- GROUNDED
--------------------------------------------------

function AirController:IsGrounded()

	if self.Destroyed then
		return false
	end

	return self.CharacterState:IsGrounded()

end

--------------------------------------------------
-- LANDING EVENT
--------------------------------------------------

function AirController:DidLand()

	if self.Destroyed then
		return false
	end

	return self.Landed

end

--------------------------------------------------
-- RESET LAND EVENT
--------------------------------------------------

function AirController:ClearLanding()

	if self.Destroyed then
		return false
	end

	self.Landed =
		false

	return true

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function AirController:Reset()

	if self.Destroyed then
		return false
	end

	self.Landed =
		false

	self.HighestAirborneY =
		nil

	if self.AirTrailsVFXController then
		self.AirTrailsVFXController:Stop()
	end

	self.CharacterState:ClearLandingType()

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function AirController:Destroy()

	if self.Destroyed then
		return
	end

	if self.LandingVFXController then
		self.LandingVFXController:Destroy()
		self.LandingVFXController = nil
	end

	if self.AirTrailsVFXController then
		self.AirTrailsVFXController:Destroy()
		self.AirTrailsVFXController = nil
	end

	self.Destroyed =
		true

	self.Landed =
		false

	self.HighestAirborneY =
		nil

	self.CharacterState =
		nil

	self.StateMachine =
		nil

	self.LandingRecoveryController =
		nil

end

return AirController