-- CombatModeController.lua
-- StarterCharacterScripts.SharedCharacter
-- Module

local CombatModeController = {}
CombatModeController.__index = CombatModeController

--------------------------------------------------
-- Constructor
--------------------------------------------------

function CombatModeController.new(
	characterState,
	duration
)

	local self =
		setmetatable(
			{},
			CombatModeController
		)

	self.CharacterState =
		characterState

	self.Duration =
		duration or 10

	self.Active =
		false

	self.Version =
		0

	self.Changed =
		Instance.new("BindableEvent")

	return self

end

--------------------------------------------------
-- Is Active
--------------------------------------------------

function CombatModeController:IsActive()

	return self.Active

end

--------------------------------------------------
-- Activate
--------------------------------------------------

function CombatModeController:Activate()

	self:Refresh()

end

--------------------------------------------------
-- Refresh
--------------------------------------------------

function CombatModeController:Refresh()

	self.Version += 1

	local version =
		self.Version

	--------------------------------------------------
	-- Activate
	--------------------------------------------------

	if not self.Active then

		self.Active = true

		self.Changed:Fire(true)

	end

	--------------------------------------------------
	-- Reset Timer
	--------------------------------------------------

	task.delay(
		self.Duration,
		function()

			--------------------------------------------------
			-- Ignore old timer
			--------------------------------------------------

			if self.Version ~= version then
				return
			end

			--------------------------------------------------
			-- Deactivate
			--------------------------------------------------

			self.Active = false

			self.Changed:Fire(false)

		end
	)

end

--------------------------------------------------
-- Deactivate
--------------------------------------------------

function CombatModeController:Deactivate()

	self.Version += 1

	if not self.Active then
		return
	end

	self.Active = false

	self.Changed:Fire(false)

end

--------------------------------------------------
-- Changed Signal
--------------------------------------------------

function CombatModeController:GetChangedSignal()

	return self.Changed.Event

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function CombatModeController:Destroy()

	self.Version += 1

	if self.Changed then

		self.Changed:Destroy()
		self.Changed = nil

	end

	self.CharacterState = nil

end

return CombatModeController