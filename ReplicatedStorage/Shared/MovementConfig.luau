-- MovementConfig.lua
-- ReplicatedStorage.Shared
-- ModuleScript

local MovementConfig = {}

--------------------------------------------------
-- BASE MOVEMENT
--------------------------------------------------

MovementConfig.Base = {

	WalkSpeed = 8,

	JumpPower = 50,

	Acceleration = 0,

	Deceleration = 0,

}

MovementConfig.Combat = {
	WalkSpeed = 5,
}

--------------------------------------------------
-- SPRINT
--------------------------------------------------

MovementConfig.Sprint = {

	Enabled = true,

	Speed = 18,

	Acceleration = 0,

	Deceleration = 0,

}

--------------------------------------------------
-- JUMP
--------------------------------------------------

MovementConfig.Jump = {
	Enabled = true,
	WalkSpeed = 2,
	BasePower = 50,
	MaxPower = 100,
	ChargeTime = 1,

	MaximumAirJumps = 0,
}

--------------------------------------------------
-- DASH
--------------------------------------------------

MovementConfig.Dash = {

	Enabled = true,

	Speed = 60,

	Duration = 0.25,

	Cooldown = 1,

	Drag = 0.85,

}

--------------------------------------------------
-- AIR MOVEMENT
--------------------------------------------------

MovementConfig.Air = {

	Enabled = true,

	AirControl = 1,

}

--------------------------------------------------
-- LANDING
--------------------------------------------------

MovementConfig.Landing = {

	High = {

		RecoveryDuration = 0.7,

	},

	Heroic = {

		RecoveryDuration = 1.6,

	},

}

--------------------------------------------------
-- VALID STATES
--------------------------------------------------

MovementConfig.ValidStates = {

	Idle = true,

	Walk = true,

	Sprint = true,

	Jump = true,

	Fall = true,

	Land = true,

	Dash = true,

}

--------------------------------------------------
-- VALID TRANSITIONS
--------------------------------------------------

MovementConfig.ValidTransitions = {

	Idle = {

		Walk = true,

		Sprint = true,

		Jump = true,

		Dash = true,

	},

	Walk = {

		Idle = true,

		Sprint = true,

		Jump = true,

		Dash = true,

	},

	Sprint = {

		Idle = true,

		Walk = true,

		Jump = true,

		Dash = true,

	},

	Jump = {

		Fall = true,

		Dash = true,

	},

	Fall = {

		Land = true,

		Dash = true,

	},

	Land = {

		Idle = true,

		Walk = true,

		Sprint = true,

		Jump = true,

		Dash = true,

	},

	Dash = {

		Idle = true,

		Walk = true,

		Sprint = true,

		Jump = true,

		Fall = true,

	},

}

return MovementConfig