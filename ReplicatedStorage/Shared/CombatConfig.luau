-- CombatConfig.lua
-- ReplicatedStorage.Shared
-- ModuleScript

local CombatEnums =
	require(
		script.Parent:WaitForChild("CombatEnums")
	)

local CombatConfig = {}

--------------------------------------------------
-- VALID STATES
--------------------------------------------------

CombatConfig.ValidStates = {

	[CombatEnums.State.Idle] = true,

	[CombatEnums.State.Attacking] = true,

	[CombatEnums.State.Blocking] = true,

	[CombatEnums.State.Parrying] = true,

	[CombatEnums.State.Stunned] = true,

}

--------------------------------------------------
-- VALID STATE TRANSITIONS
--------------------------------------------------

CombatConfig.ValidTransitions = {

	--------------------------------------------------
	-- IDLE
	--------------------------------------------------

	[CombatEnums.State.Idle] = {

		[CombatEnums.State.Attacking] = true,

		[CombatEnums.State.Blocking] = true,

		[CombatEnums.State.Stunned] = true,

	},

	--------------------------------------------------
	-- ATTACKING
	--------------------------------------------------

	[CombatEnums.State.Attacking] = {

		[CombatEnums.State.Idle] = true,

		[CombatEnums.State.Stunned] = true,

	},

	--------------------------------------------------
	-- BLOCKING
	--------------------------------------------------

	[CombatEnums.State.Blocking] = {

		[CombatEnums.State.Idle] = true,

		[CombatEnums.State.Parrying] = true,

		[CombatEnums.State.Stunned] = true,

	},

	--------------------------------------------------
	-- PARRYING
	--------------------------------------------------

	[CombatEnums.State.Parrying] = {
		[CombatEnums.State.Blocking] = true,
		[CombatEnums.State.Idle] = true,
		[CombatEnums.State.Stunned] = true,
	},

	--------------------------------------------------
	-- STUNNED
	--------------------------------------------------

	[CombatEnums.State.Stunned] = {

		[CombatEnums.State.Idle] = true,

	},

}

--------------------------------------------------
-- ATTACK
--------------------------------------------------

CombatConfig.Attack = {

	Enabled = true,

}

--------------------------------------------------
-- DEFENSE
--------------------------------------------------

CombatConfig.Defense = {

	BlockEnabled = true,

	ParryEnabled = true,

}

--------------------------------------------------
-- COMBAT TIMING
--------------------------------------------------

CombatConfig.Timing = {

	ParryWindow = 0.2,

}

--------------------------------------------------
-- COMBAT BUFFER
--------------------------------------------------

CombatConfig.Buffer = {

	Enabled = true,

	Duration = 0.2,

}

return CombatConfig