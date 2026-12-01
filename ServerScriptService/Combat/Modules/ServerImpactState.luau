-- ServerImpactState.lua
-- ServerScriptService.Combat.Modules
-- ModuleScript

local ServerImpactState = {}

ServerImpactState.__index = ServerImpactState

--------------------------------------------------
-- STATE REGISTRY
--------------------------------------------------

local States = {}

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function ServerImpactState.new(
	target
)

	local self =
		setmetatable(
			{},
			ServerImpactState
		)

	self.Target =
		target

	self.StunType =
		nil

	self.StunPriority =
		nil

	self.StunStartTime =
		nil

	self.StunUntil =
		nil

	return self

end

--------------------------------------------------
-- GET
--------------------------------------------------

function ServerImpactState.Get(
	target
)

	return States[target]

end

--------------------------------------------------
-- CREATE
--------------------------------------------------

function ServerImpactState.Create(
	target
)

	local existingState =
		States[target]

	if existingState then
		return existingState
	end

	local state =
		ServerImpactState.new(
			target
		)

	States[target] =
		state

	return state

end

--------------------------------------------------
-- REMOVE
--------------------------------------------------

function ServerImpactState.Remove(
	target
)

	local state =
		States[target]

	if not state then
		return
	end

	state:Destroy()

	States[target] =
		nil

end

--------------------------------------------------
-- RESET IMPACT
--------------------------------------------------

function ServerImpactState:Reset()

	self.StunType =
		nil

	self.StunPriority =
		nil

	self.StunStartTime =
		nil

	self.StunUntil =
		nil

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function ServerImpactState:Destroy()

	self.Target =
		nil

	self.StunType =
		nil

	self.StunPriority =
		nil

	self.StunStartTime =
		nil

	self.StunUntil =
		nil

end

return ServerImpactState