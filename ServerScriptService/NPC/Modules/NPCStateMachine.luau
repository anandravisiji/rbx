
-- NPCStateMachine.lua
-- ServerScriptService.NPC.Modules
-- ModuleScript

--------------------------------------------------
-- STATE MACHINE
--------------------------------------------------

local NPCStateMachine = {}

NPCStateMachine.__index =
	NPCStateMachine

--------------------------------------------------
-- STATES
--------------------------------------------------

NPCStateMachine.State = {

	Idle = "Idle",

	Wandering = "Wandering",

	Chasing = "Chasing",

	Combat = "Combat",

	Stunned = "Stunned",

	Returning = "Returning",

	Dead = "Dead",

}

--------------------------------------------------
-- VALID TRANSITIONS
--------------------------------------------------

NPCStateMachine.ValidTransitions = {

	Idle = {

		Wandering = true,

		Chasing = true,

		Stunned = true,

		Dead = true,

	},

	Wandering = {

		Idle = true,

		Chasing = true,

		Stunned = true,

		Returning = true,

		Dead = true,

	},

	Chasing = {

		Combat = true,

		Idle = true,

		Returning = true,

		Stunned = true,

		Dead = true,

	},

	Combat = {

		Chasing = true,

		Idle = true,

		Stunned = true,

		Dead = true,

	},

	Stunned = {

		Idle = true,

		Dead = true,

	},

	Returning = {

		Idle = true,

		Wandering = true,

		Chasing = true,

		Stunned = true,

		Dead = true,

	},

	Dead = {},

}

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function NPCStateMachine.new(
	npcState
)

	assert(
		npcState,
		"NPCStateMachine requires NPCState"
	)

	local self =
		setmetatable(
			{},
			NPCStateMachine
		)

	self.NPCState =
		npcState

	self.CurrentState =
		NPCStateMachine.State.Idle

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- GET STATE
--------------------------------------------------

function NPCStateMachine:GetState()

	return self.CurrentState

end

--------------------------------------------------
-- CHECK STATE
--------------------------------------------------

function NPCStateMachine:IsState(
	state
)

	return self.CurrentState == state

end

--------------------------------------------------
-- TRY TRANSITION
--------------------------------------------------

function NPCStateMachine:TryTransition(
	newState
)

	if self.Destroyed then
		return false
	end

	if self.CurrentState == newState then
		return true
	end

	local transitions =
		NPCStateMachine.ValidTransitions[
	self.CurrentState
	]

	if not transitions then
		return false
	end

	if not transitions[newState] then
		return false
	end

	self.CurrentState =
		newState

	return true

end

--------------------------------------------------
-- FORCE STATE
--------------------------------------------------

function NPCStateMachine:ForceState(
	newState
)

	if self.Destroyed then
		return false
	end

	if not NPCStateMachine.State then
		return false
	end

	self.CurrentState =
		newState

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function NPCStateMachine:Destroy()

	if self.Destroyed then
		return
	end

	self.NPCState =
		nil

	self.CurrentState =
		nil

	self.Destroyed =
		true

end

return NPCStateMachine