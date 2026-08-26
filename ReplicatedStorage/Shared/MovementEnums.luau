--MovementEnums.lua

local MovementEnums = {}

--------------------------------------------------
-- MOVEMENT MODES
--------------------------------------------------

MovementEnums.Mode = {
	Ground = "Ground",
	Air = "Air",
	Water = "Water",
	Climb = "Climb",
	Disabled = "Disabled",
}

--------------------------------------------------
-- MOVEMENT STATES
--------------------------------------------------

MovementEnums.State = {
	Idle = "Idle",
	Walk = "Walk",
	Run = "Run",
	Sprint = "Sprint",

	Jump = "Jump",
	Fall = "Fall",
	Land = "Land",

	Dash = "Dash",

	Stunned = "Stunned",
	Disabled = "Disabled",
}

--------------------------------------------------
-- MOVEMENT DIRECTIONS
--------------------------------------------------

MovementEnums.Direction = {

	None = "None",

	Forward = "Forward",
	ForwardLeft = "ForwardLeft",
	Left = "Left",
	BackwardLeft = "BackwardLeft",
	Backward = "Backward",
	BackwardRight = "BackwardRight",
	Right = "Right",
	ForwardRight = "ForwardRight",

}

--------------------------------------------------
-- INTERRUPT REASONS
--------------------------------------------------

MovementEnums.Interrupt = {

	Attack = "Attack",

	Block = "Block",

	Stun = "Stun",

	Knockback = "Knockback",

	Death = "Death",

	Cutscene = "Cutscene",

	Dialogue = "Dialogue",
}

MovementEnums.Modifier = {
	Sprint = "Sprint",
	Attack = "Attack",
	Block = "Block",
	HeavyWeapon = "HeavyWeapon",
	Slow = "Slow",
}

--------------------------------------------------
-- ACTIONS
--------------------------------------------------

MovementEnums.Action = {

	Move = "Move",

	Sprint = "Sprint",
	
	Run = "Run",
	
	Dash = "Dash",

	Jump = "Jump",

	Block = "Block",

	Attack = "Attack",

	Skill1 = "Skill1",

	Skill2 = "Skill2",

	Skill3 = "Skill3",

	Skill4 = "Skill4",

}

return MovementEnums