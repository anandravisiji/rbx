-- CombatModeController.lua
-- StarterCharacterScripts.CharacterController
-- ModuleScript


--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local CombatModeController = {}
CombatModeController.__index = CombatModeController

--------------------------------------------------
-- CONFIG
--------------------------------------------------

local DEFAULT_DURATION = 20

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function CombatModeController.new(
	characterState,
	duration
)

	assert(
		characterState,
		"CombatModeController requires CharacterState"
	)

	local self =
		setmetatable(
			{},
			CombatModeController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	--------------------------------------------------
	-- CONFIGURATION
	--------------------------------------------------

	self.Duration =
		duration
		or DEFAULT_DURATION

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.Active =
		false

	self.TimeRemaining =
		0

	self.Version =
		0

	--------------------------------------------------
	-- LIFETIME
	--------------------------------------------------

	self.Initialized =
		false

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function CombatModeController:Initialize()

	if self.Destroyed then
		return false
	end

	if self.Initialized then
		return false
	end

	self.Initialized =
		true

	return true

end

--------------------------------------------------
-- ENTER COMBAT MODE
--------------------------------------------------

function CombatModeController:Activate()

	if self.Destroyed then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	--------------------------------------------------
	-- VERSION
	--------------------------------------------------

	self.Version += 1

	--------------------------------------------------
	-- ACTIVE
	--------------------------------------------------

	self.Active =
		true

	--------------------------------------------------
	-- RESET TIMER
	--------------------------------------------------

	self.TimeRemaining =
		self.Duration

	return true

end

--------------------------------------------------
-- REFRESH
--------------------------------------------------

function CombatModeController:Refresh()

	if self.Destroyed then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	--------------------------------------------------
	-- ACTIVATE IF NECESSARY
	--------------------------------------------------

	if not self.Active then

		return self:Activate()

	end

	--------------------------------------------------
	-- VERSION
	--------------------------------------------------

	self.Version += 1

	--------------------------------------------------
	-- RESET TIMER
	--------------------------------------------------

	self.TimeRemaining =
		self.Duration

	return true

end

--------------------------------------------------
-- DEACTIVATE
--------------------------------------------------

function CombatModeController:Deactivate()

	if self.Destroyed then
		return false
	end

	if not self.Active then
		return false
	end

	--------------------------------------------------
	-- VERSION
	--------------------------------------------------

	self.Version += 1

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.Active =
		false

	self.TimeRemaining =
		0

	return true

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function CombatModeController:Update(
	deltaTime
)

	if self.Destroyed then
		return
	end

	if not self.Active then
		return
	end

	--------------------------------------------------
	-- DEAD
	--------------------------------------------------

	if not self.CharacterState:IsAlive() then

		self:Deactivate()

		return

	end

	--------------------------------------------------
	-- TIMER
	--------------------------------------------------

	self.TimeRemaining -=
		deltaTime

	--------------------------------------------------
	-- EXPIRED
	--------------------------------------------------

	if self.TimeRemaining <= 0 then

		self.TimeRemaining =
			0

		self.Active =
			false

		self.Version += 1

	end

end

--------------------------------------------------
-- IS ACTIVE
--------------------------------------------------

function CombatModeController:IsActive()

	if self.Destroyed then
		return false
	end

	return self.Active

end

--------------------------------------------------
-- GET TIME REMAINING
--------------------------------------------------

function CombatModeController:GetTimeRemaining()

	if self.Destroyed then
		return 0
	end

	return math.max(
		self.TimeRemaining,
		0
	)

end

--------------------------------------------------
-- GET DURATION
--------------------------------------------------

function CombatModeController:GetDuration()

	if self.Destroyed then
		return 0
	end

	return self.Duration

end

--------------------------------------------------
-- GET VERSION
--------------------------------------------------

function CombatModeController:GetVersion()

	if self.Destroyed then
		return 0
	end

	return self.Version

end

--------------------------------------------------
-- SET DURATION
--------------------------------------------------

function CombatModeController:SetDuration(
	duration
)

	if self.Destroyed then
		return false
	end

	if typeof(duration) ~= "number" then
		return false
	end

	if duration <= 0 then
		return false
	end

	self.Duration =
		duration

	--------------------------------------------------
	-- If currently active, refresh using
	-- the new duration.
	--------------------------------------------------

	if self.Active then

		self.TimeRemaining =
			duration

	end

	return true

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function CombatModeController:Reset()

	if self.Destroyed then
		return
	end

	self.Active =
		false

	self.TimeRemaining =
		0

	self.Version += 1

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function CombatModeController:Destroy()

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

	self.Active =
		false

	self.TimeRemaining =
		0

	self.Version =
		nil

end

return CombatModeController