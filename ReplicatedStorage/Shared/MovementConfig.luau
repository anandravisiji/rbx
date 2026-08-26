--MovementConfig.lua

local MovementConfig = {}

--------------------------------------------------
-- BASE MOVEMENT
--------------------------------------------------

MovementConfig.Base = {

	WalkSpeed = 8,

	JumpPower = 50,

	AutoRotate = true,

}
--------------------------------------------------
-- RUN
--------------------------------------------------

MovementConfig.Run = {

	Enabled = true,

	SpeedBonus = 10,

}

--------------------------------------------------
-- SPRINT
--------------------------------------------------

MovementConfig.Sprint = {

	Enabled = true,

	SpeedBonus = 10,

}


MovementConfig.Block = {
	
	SpeedMultiplier = 0.5
	
}

--------------------------------------------------
-- DASH
--------------------------------------------------

MovementConfig.Dash = {

	Enabled = true,

	Speed = 100,

	Duration = 0.40,

	Cooldown = 0.7,

	CurveExponent = 2,

	AllowAirDash = false,

}

MovementConfig.Combat = {

	BlockSpeedMultiplier = 0.5,

}

--------------------------------------------------
-- CAMERA
--------------------------------------------------

MovementConfig.Camera = {

	--------------------------------------------------
	-- GENERAL
	--------------------------------------------------

	DefaultFOV = 70,

	Smoothness = 10,


	--------------------------------------------------
	-- SHIFT LOCK
	--------------------------------------------------

	ShiftLock = {

		Offset = Vector3.new(
			1.75,
			0.75,
			0
		),

		Distance = 8,

	},


	--------------------------------------------------
	-- MOVEMENT PROFILES
	--------------------------------------------------

	Idle = {

		Distance = 8,
		Height = 0,
		FOV = 70,

	},

	Walk = {

		Distance = 8.2,
		Height = 0,
		FOV = 70,

	},

	Run = {

		Distance = 8.5,
		Height = 0.1,
		FOV = 74,

	},

	Sprint = {

		Distance = 9.5,
		Height = 0.2,
		FOV = 80,

	},

}

--------------------------------------------------
-- ANIMATION
--------------------------------------------------

MovementConfig.Animation = {

	FadeTime = 0.15,

}

return MovementConfig