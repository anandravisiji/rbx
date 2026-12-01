-- CameraConfig.lua
-- ReplicatedStorage.Shared
-- ModuleScript

local CameraConfig = {}

--------------------------------------------------
-- DEFAULT
--------------------------------------------------

CameraConfig.Default = {

	Distance = 10,

	Height = 2,

	FOV = 70,

}

--------------------------------------------------
-- MOVEMENT PROFILES
--------------------------------------------------

CameraConfig.Movement = {

	--------------------------------------------------
	-- IDLE
	--------------------------------------------------

	Idle = {

		Distance = 10,

		Height = 0,

		FOV = 70,

	},

	--------------------------------------------------
	-- WALK
	--------------------------------------------------

	Walk = {

		Distance = 10,

		Height = 0,

		FOV = 70,

	},

	--------------------------------------------------
	-- SPRINT
	--------------------------------------------------

	Sprint = {

		Distance = 11,

		Height = 0,

		FOV = 75,

	},

}

--------------------------------------------------
-- COMBAT PROFILES
--------------------------------------------------

CameraConfig.Combat = {

	--------------------------------------------------
	-- NORMAL
	--------------------------------------------------

	Idle = {

		Distance = 10,

		Height = 0,

		FOV = 70,

	},

	--------------------------------------------------
	-- COMBAT READY
	--------------------------------------------------

	Ready = {

		Distance = 9,

		Height = 0,

		FOV = 70,

	},

	--------------------------------------------------
	-- ATTACKING
	--------------------------------------------------

	Attacking = {

		Distance = 9,

		Height = 0,

		FOV = 72,

	},

	--------------------------------------------------
	-- BLOCKING
	--------------------------------------------------

	Blocking = {

		Distance = 9,

		Height = 0,

		FOV = 68,

	},

	--------------------------------------------------
	-- STUNNED
	--------------------------------------------------

	Stunned = {

		Distance = 10,

		Height = 0,

		FOV = 70,

	},

}

--------------------------------------------------
-- SHIFT LOCK
--------------------------------------------------

CameraConfig.ShiftLock = {

	Enabled = true,

	Offset = Vector3.new(
		2,1,0
	),

}

--------------------------------------------------
-- TRANSITION
--------------------------------------------------

CameraConfig.Transition = {

	--------------------------------------------------
	-- PROFILE SMOOTHING
	--------------------------------------------------

	Smoothness = 8,

	--------------------------------------------------
	-- FOV SMOOTHING
	--------------------------------------------------

	FOVSmoothness = 8,

}

--------------------------------------------------
-- VALIDATION
--------------------------------------------------
-- Kept intentionally simple.
-- CameraController remains responsible for
-- interpreting these values.

function CameraConfig.GetProfile(
	category,
	name
)

	if category == nil then
		return CameraConfig.Default
	end

	local group =
		CameraConfig[category]

	if not group then
		return CameraConfig.Default
	end

	local profile =
		group[name]

	if not profile then
		return CameraConfig.Default
	end

	return profile

end

return CameraConfig