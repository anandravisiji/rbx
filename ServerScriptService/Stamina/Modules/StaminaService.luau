
-- StaminaService.luau
-- ServerScriptService.Stamina.Modules
-- ModuleScript

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local StaminaConfig = require(
	Shared:WaitForChild("StaminaConfig")
)

local StaminaService = {}

--------------------------------------------------
-- REMOTES
--------------------------------------------------

local function getOrCreateRemote(name, className)
	local remote = Remotes:FindFirstChild(name)

	if remote then
		assert(
			remote:IsA(className),
			name .. " must be a " .. className
		)

		return remote
	end

	remote = Instance.new(className)
	remote.Name = name
	remote.Parent = Remotes

	return remote
end

local requestRemote = getOrCreateRemote(
	"StaminaRequest",
	"RemoteFunction"
)

local updateRemote = getOrCreateRemote(
	"StaminaUpdate",
	"RemoteEvent"
)

--------------------------------------------------
-- STATE
--------------------------------------------------

-- [Player] = {
--     Character = Model?,
--     Amount = number,
--     LastSpendAt = number,
--     LastUpdateAt = number,
-- }

local states = {}

local UPDATE_INTERVAL = 0.1

local function getMaximum()
	return StaminaConfig.Maximum
end

local function sendUpdate(player, state)
	updateRemote:FireClient(
		player,
		state.Amount,
		getMaximum()
	)
end

local function createState(character)
	return {
		Character = character,
		Amount = math.clamp(
			StaminaConfig.StartingAmount,
			0,
			getMaximum()
		),

		LastSpendAt = -math.huge,
		LastUpdateAt = 0,
	}
end

local function getAliveCharacter(player, state)
	local character = player.Character

	if not character or character ~= state.Character then
		return nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")

	if not humanoid or humanoid.Health <= 0 then
		return nil
	end

	return character
end

--------------------------------------------------
-- ACTION COSTS
--------------------------------------------------

local function getActionCost(action)
	if action == "Dash" then
		return StaminaConfig.Dash.Cost,
			StaminaConfig.Dash.MinimumRequired
	end

	-- Future skill costs can be registered here.
	return nil, nil
end

--------------------------------------------------
-- ACTION VALIDATION
--------------------------------------------------

local function validateSpend(player, action)
	local state = states[player]

	if not state then
		return false, nil, 0, getMaximum(), "NoState"
	end

	if not getAliveCharacter(player, state) then
		return false, state, state.Amount, getMaximum(), "NotAlive"
	end

	if typeof(action) ~= "string" then
		return false, state, state.Amount, getMaximum(), "InvalidAction"
	end

	local cost, minimumRequired = getActionCost(action)

	if not cost or not minimumRequired then
		return false, state, state.Amount, getMaximum(), "UnknownAction"
	end

	if state.Amount < minimumRequired or state.Amount < cost then
		return false, state, state.Amount, getMaximum(), "InsufficientStamina"
	end

	return true, state, state.Amount, getMaximum(), nil, cost
end

--------------------------------------------------
-- PUBLIC API
--------------------------------------------------

function StaminaService:GetStamina(player)
	local state = states[player]

	if not state then
		return 0, getMaximum()
	end

	return state.Amount, getMaximum()
end

function StaminaService:CanSpend(player, action)
	local allowed, _, amount, maximum, reason =
		validateSpend(player, action)

	return allowed, amount, maximum, reason
end

function StaminaService:Spend(player, action)
	local allowed, state, amount, maximum, reason, cost =
		validateSpend(player, action)

	if not allowed then
		return false, amount, maximum, reason
	end

	state.Amount = math.max(0, state.Amount - cost)
	state.LastSpendAt = os.clock()

	sendUpdate(player, state)

	return true, state.Amount, maximum
end

-- Non-mutating check used by JumpAuthorizationService.
-- Returns (allowed, amount, maximum, reason).
function StaminaService:CanSpendJump(player)
	local state = states[player]

	if not state then
		return false, 0, getMaximum(), "NoState"
	end

	if not getAliveCharacter(player, state) then
		return false, state.Amount, getMaximum(), "NotAlive"
	end

	local jump = StaminaConfig.Jump
	local required = jump.MinimumRequired - (jump.ServerTolerance or 0)

	if state.Amount < required then
		return false, state.Amount, getMaximum(), "InsufficientStamina"
	end

	return true, state.Amount, getMaximum()
end

-- Charged jump. The jump itself is client-driven, so by the time the
-- server hears about it the jump has already happened: charge what the
-- player can pay (never more than they have) instead of refusing.
-- Returns (spentAmount, remaining, maximum).
function StaminaService:SpendJump(player, chargeAlpha)
	local state = states[player]

	if not state or not getAliveCharacter(player, state) then
		return 0, 0, getMaximum()
	end

	local cost = StaminaConfig.GetJumpCost(chargeAlpha)
	local spent = math.min(cost, state.Amount)

	if spent <= 0 then
		return 0, state.Amount, getMaximum()
	end

	state.Amount = math.max(0, state.Amount - spent)
	state.LastSpendAt = os.clock()

	sendUpdate(player, state)

	return spent, state.Amount, getMaximum()
end

--------------------------------------------------
-- PLAYER LIFECYCLE
--------------------------------------------------

local function bindPlayer(player)
	if states[player] then
		return
	end

	states[player] = createState(player.Character)

	player.CharacterAdded:Connect(function(character)
		states[player] = createState(character)
		sendUpdate(player, states[player])
	end)

	player.CharacterRemoving:Connect(function(character)
		local state = states[player]

		if state and state.Character == character then
			state.Character = nil
		end
	end)

	task.defer(function()
		local state = states[player]

		if state and player.Parent == Players then
			sendUpdate(player, state)
		end
	end)
end

--------------------------------------------------
-- REMOTE REQUEST
--------------------------------------------------

requestRemote.OnServerInvoke = function(player, action)
	if action ~= "GetStamina" then
		return false, 0, getMaximum(), "InvalidRequest"
	end

	local state = states[player]

	if not state then
		return false, 0, getMaximum(), "NoState"
	end

	return true, state.Amount, getMaximum()
end

--------------------------------------------------
-- START
--------------------------------------------------

function StaminaService:Start()
	if self.Started then
		return
	end

	self.Started = true

	Players.PlayerAdded:Connect(bindPlayer)

	for _, player in Players:GetPlayers() do
		bindPlayer(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)

	local elapsed = 0

	RunService.Heartbeat:Connect(function(deltaTime)
		elapsed += deltaTime

		if elapsed < UPDATE_INTERVAL then
			return
		end

		-- Use the actual elapsed time to avoid losing regeneration
		-- when server frames are delayed.
		local step = elapsed
		elapsed = 0

		local now = os.clock()

		for player, state in states do
			if state.Character
				and getAliveCharacter(player, state) then

				if state.Amount < getMaximum()
					and now - state.LastSpendAt
					>= StaminaConfig.Regeneration.DelayAfterSpend then

					local previousAmount = state.Amount

					state.Amount = math.min(
						getMaximum(),
						state.Amount
							+ StaminaConfig.Regeneration.Rate * step
					)

					if state.Amount ~= previousAmount then
						state.LastUpdateAt += step

						local reachedMaximum = state.Amount >= getMaximum()

						if state.LastUpdateAt >= UPDATE_INTERVAL
							or reachedMaximum then

							state.LastUpdateAt = 0
							sendUpdate(player, state)
						end
					end
				end
			end
		end
	end)

	print("[StaminaService] Started")
end

return StaminaService
