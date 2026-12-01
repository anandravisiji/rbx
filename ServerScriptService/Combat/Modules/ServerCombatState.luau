-- ServerCombatState.lua
-- ServerScriptService.Combat.Modules
-- ModuleScript

--------------------------------------------------
-- ServerCombatState
--------------------------------------------------

local ServerCombatState = {}
ServerCombatState.__index = ServerCombatState

--------------------------------------------------
-- State Registry
--------------------------------------------------

local States = {}

--------------------------------------------------
-- Constructor
--------------------------------------------------

function ServerCombatState.new(
	player
)

	local self =
		setmetatable(
			{},
			ServerCombatState
		)

	self.Player = player

	self.CurrentState = "Idle"

	self.CurrentAction = nil

	self.AttackIndex = nil

	self.AttackVersion = 0
	
	self.StartTime = nil

	self.ActiveStart = nil

	self.ActiveEnd = nil

	self.ExpectedNextAttack = 1

	self.HitTargets = {}

	return self
end

--------------------------------------------------
-- Get State
--------------------------------------------------

function ServerCombatState.Get(
	player
)

	return States[player]

end

--------------------------------------------------
-- Create State
--------------------------------------------------

function ServerCombatState.Create(
	player
)

	local existingState =
		States[player]

	if existingState then
		return existingState
	end

	local state =
		ServerCombatState.new(
			player
		)

	States[player] =
		state

	return state

end

--------------------------------------------------
-- Remove State
--------------------------------------------------

function ServerCombatState.Remove(
	player
)

	local state =
		States[player]

	if not state then
		return
	end

	state:Destroy()

	States[player] =
		nil

end

--------------------------------------------------
-- Reset Attack
--------------------------------------------------

function ServerCombatState:ResetAttack()

	-- Invalidate any pending expiration callback.
	self.AttackVersion += 1

	-- Clear the attack state.
	self.CurrentState = "Idle"
	self.CurrentAction = nil

	self.AttackIndex = nil
	self.StartTime = nil
	self.ActiveStart = nil
	self.ActiveEnd = nil
	self.ExpectedNextAttack = 1

	table.clear(self.HitTargets)

end

--------------------------------------------------
-- Reset
--------------------------------------------------

function ServerCombatState:Reset()

	self.CurrentState = "Idle"

	self.CurrentAction = nil

	self:ResetAttack()

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function ServerCombatState:Destroy()

	table.clear(
		self.HitTargets
	)

	self.Player = nil

	self.CurrentState = nil

	self.CurrentAction = nil

	self.AttackIndex = nil

	self.StartTime = nil

	self.ActiveStart = nil

	self.ActiveEnd = nil

	self.ExpectedNextAttack = nil

end

return ServerCombatState