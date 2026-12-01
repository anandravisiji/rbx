-- CombatEnums.lua
-- ReplicatedStorage.Shared
-- ModuleScript

local CombatEnums = {}

--------------------------------------------------
-- COMBAT STATES
--------------------------------------------------

CombatEnums.State = {

	Idle = "Idle",

	Attacking = "Attacking",

	Blocking = "Blocking",

	Parrying = "Parrying",

	Stunned = "Stunned",

}

--------------------------------------------------
-- ATTACK PHASES
--------------------------------------------------

CombatEnums.AttackPhase = {

	None = "None",

	Startup = "Startup",

	Active = "Active",

	Recovery = "Recovery",

}

--------------------------------------------------
-- DEFENSE TYPES
--------------------------------------------------

CombatEnums.Defense = {

	None = "None",

	Block = "Block",

	Parry = "Parry",

}

return CombatEnums