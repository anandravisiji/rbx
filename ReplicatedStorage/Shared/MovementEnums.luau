-- MovementEnums.lua
-- ReplicatedStorage.Shared
-- ModuleScript

local MovementEnums = {}

--------------------------------------------------
-- MOVEMENT STATES
--------------------------------------------------

MovementEnums.State = {

	Idle = "Idle",
	Walk = "Walk",
	Sprint = "Sprint",

	Jump = "Jump",
	Fall = "Fall",
	Land = "Land",

	Dash = "Dash",

}

--------------------------------------------------
-- MOVEMENT DIRECTIONS
--------------------------------------------------

MovementEnums.Direction = {

	None = "None",

	Forward = "Forward",
	Backward = "Backward",

	Left = "Left",
	Right = "Right",

	ForwardLeft = "ForwardLeft",
	ForwardRight = "ForwardRight",

	BackwardLeft = "BackwardLeft",
	BackwardRight = "BackwardRight",

}

return MovementEnums