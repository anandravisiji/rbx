--CombatEnums.lua	

local CombatEnums = {}

--------------------------------------------------
-- States
--------------------------------------------------

CombatEnums.State = {

	Idle = "Idle",

	Attack = "Attack",
	Recover = "Recover",

	Block = "Block",

	Stunned = "Stunned",

}

--------------------------------------------------
-- Actions
--------------------------------------------------

CombatEnums.Action = {

	Attack = "Attack",
	Block = "Block",

}

--------------------------------------------------
-- Weapons
--------------------------------------------------

CombatEnums.Weapon = {

	Fist = "Fist",

}

return CombatEnums