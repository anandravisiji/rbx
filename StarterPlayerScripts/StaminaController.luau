
-- StaminaController.luau
-- StarterPlayer.StarterPlayerScripts.Modules
-- ModuleScript
--
-- Shared client-side interface for stamina.
-- The server remains authoritative.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Player = Players.LocalPlayer

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local RequestRemote = Remotes:WaitForChild("StaminaRequest")
local UpdateRemote = Remotes:WaitForChild("StaminaUpdate")

local StaminaController = {}

--------------------------------------------------
-- STATE
--------------------------------------------------

local CurrentStamina = 0
local MaximumStamina = 25

local Started = false
local Requesting = false

local Listeners = {}

--------------------------------------------------
-- INTERNAL
--------------------------------------------------

local function UpdateState(amount, maximum)
	if typeof(amount) ~= "number"
		or typeof(maximum) ~= "number" then
		return
	end

	amount = math.clamp(amount, 0, maximum)

	local changed =
		CurrentStamina ~= amount
		or MaximumStamina ~= maximum

	CurrentStamina = amount
	MaximumStamina = maximum

	if not changed then
		return
	end

	for _, callback in Listeners do
		task.spawn(callback, CurrentStamina, MaximumStamina)
	end
end

--------------------------------------------------
-- INITIALIZATION
--------------------------------------------------

function StaminaController:Start()
	if Started then
		return
	end

	Started = true

	-- Connect before requesting the initial value so we
	-- cannot miss an update sent during initialization.

	UpdateRemote.OnClientEvent:Connect(function(amount, maximum)
		UpdateState(amount, maximum)
	end)

	local success, approved, amount, maximum = pcall(function()
		return RequestRemote:InvokeServer("GetStamina")
	end)

	if success and approved then
		UpdateState(amount, maximum)
	else
		warn(
			"[StaminaController] Failed to retrieve initial stamina:",
			approved
		)
	end

	print("[StaminaController] Initialized")
end

--------------------------------------------------
-- PUBLIC API
--------------------------------------------------

function StaminaController:GetStamina()
	return CurrentStamina, MaximumStamina
end

function StaminaController:Subscribe(callback)
	assert(
		typeof(callback) == "function",
		"Subscribe requires a callback"
	)

	table.insert(Listeners, callback)

	-- Immediately provide the current value.
	task.spawn(callback, CurrentStamina, MaximumStamina)

	return function()
		local index = table.find(Listeners, callback)

		if index then
			table.remove(Listeners, index)
		end
	end
end

function StaminaController:RequestSpend(action)
	if not Started then
		return false, CurrentStamina, MaximumStamina, "NotStarted"
	end

	if Requesting then
		return false, CurrentStamina, MaximumStamina, "RequestPending"
	end

	if typeof(action) ~= "string" then
		return false, CurrentStamina, MaximumStamina, "InvalidAction"
	end

	Requesting = true

	local success, approved, amount, maximum, reason = pcall(function()
		return RequestRemote:InvokeServer(action)
	end)

	Requesting = false

	if not success then
		warn("[StaminaController] Spend request failed:", approved)

		return false, CurrentStamina, MaximumStamina, "RequestFailed"
	end

	if typeof(amount) == "number"
		and typeof(maximum) == "number" then
		UpdateState(amount, maximum)
	end

	return approved, CurrentStamina, MaximumStamina, reason
end

return StaminaController
