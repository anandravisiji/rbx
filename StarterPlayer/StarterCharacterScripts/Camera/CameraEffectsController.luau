-- CameraEffectsController.lua
-- StarterCharacterScripts.Camera
-- Module

local CameraEffectsController = {}
CameraEffectsController.__index = CameraEffectsController

--------------------------------------------------
-- Constructor
--------------------------------------------------

function CameraEffectsController.new()

	local self =
		setmetatable({}, CameraEffectsController)

	--------------------------------------------------
	-- Shake State
	--------------------------------------------------

	self.ShakeMagnitude = 0
	self.ShakeDuration = 0
	self.ShakeTime = 0

	--------------------------------------------------
	-- Lifecycle
	--------------------------------------------------

	self.Started = false

	return self

end

--------------------------------------------------
-- Shake
--------------------------------------------------

function CameraEffectsController:Shake(
	magnitude,
	duration
)

	magnitude =
		magnitude or 0

	duration =
		duration or 0

	if magnitude <= 0 then
		return
	end

	if duration <= 0 then
		return
	end

	--------------------------------------------------
	-- Additive
	--------------------------------------------------

	self.ShakeMagnitude =
		math.max(
			self.ShakeMagnitude,
			magnitude
		)

	self.ShakeDuration =
		math.max(
			self.ShakeDuration,
			duration
		)

	self.ShakeTime =
		self.ShakeDuration

end

--------------------------------------------------
-- Update
--------------------------------------------------

function CameraEffectsController:Update(deltaTime)

	if self.ShakeTime <= 0 then

		self.ShakeMagnitude = 0
		self.ShakeDuration = 0

		return

	end

	self.ShakeTime -=
		deltaTime

	if self.ShakeTime <= 0 then

		self.ShakeTime = 0
		self.ShakeMagnitude = 0
		self.ShakeDuration = 0

	end

end

--------------------------------------------------
-- Get Shake
--------------------------------------------------

function CameraEffectsController:GetShake()

	if self.ShakeTime <= 0 then

		return Vector3.zero

	end

	local progress =
		self.ShakeTime /
		self.ShakeDuration

	--------------------------------------------------
	-- Fade Out
	--------------------------------------------------

	local strength =
		self.ShakeMagnitude *
		progress

	return Vector3.new(

		(math.random() * 2 - 1)
			* strength,

		(math.random() * 2 - 1)
			* strength,

		(math.random() * 2 - 1)
			* strength

	)

end

--------------------------------------------------
-- Start
--------------------------------------------------

function CameraEffectsController:Start()

	if self.Started then
		return
	end

	self.Started = true

end

--------------------------------------------------
-- Stop
--------------------------------------------------

function CameraEffectsController:Stop()

	if not self.Started then
		return
	end

	self.Started = false

	self.ShakeMagnitude = 0
	self.ShakeDuration = 0
	self.ShakeTime = 0

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function CameraEffectsController:Destroy()

	self:Stop()

end

return CameraEffectsController