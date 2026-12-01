
-- PlayerDefenseService.lua
-- ServerScriptService.Combat.Modules

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PlayerDefenseFeedbackEvent =
	Remotes:WaitForChild("PlayerDefenseFeedbackEvent")

local CombatConfig = require(ReplicatedStorage
	:WaitForChild("Shared")
	:WaitForChild("CombatConfig")
)

local PARRY_DURATION = CombatConfig.Timing.ParryWindow

local Modules = ServerScriptService
	:WaitForChild("Combat")
	:WaitForChild("Modules")

local ImpactService = require(
	Modules:WaitForChild("ImpactService")
)

local ServerCombatState = require(
	Modules:WaitForChild("ServerCombatState")
)

local PlayerDefenseService = {}

-- A pending request belongs to the current character.
local pendingBlocks = {}

local function getAliveCharacter(player)
	local character = player.Character

	if not character or not character:IsDescendantOf(Workspace) then
		return nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")

	if not humanoid or humanoid.Health <= 0 then
		return nil
	end

	return character
end

local function sendFeedback(player, status, parryUntil)
	if player.Parent == Players then
		PlayerDefenseFeedbackEvent:FireClient(
			player,
			status,
			parryUntil
		)
	end
end

local function clearPendingBlock(player)
	pendingBlocks[player] = nil
end

local function startParryWindow(character)
	local now = Workspace:GetServerTimeNow()
	local parryUntil = now + PARRY_DURATION

	character:SetAttribute("IsParrying", true)
	character:SetAttribute("ParryUntil", parryUntil)

	task.delay(PARRY_DURATION, function()
		if not character.Parent then
			return
		end

		if character:GetAttribute("ParryUntil") ~= parryUntil then
			return
		end

		character:SetAttribute("IsParrying", false)
		character:SetAttribute("ParryUntil", 0)
	end)

	return parryUntil
end

local function activateBlock(player, character)
	if getAliveCharacter(player) ~= character then
		sendFeedback(player, "Rejected")
		return false
	end

	if ImpactService:IsStunned(character) then
		sendFeedback(player, "Rejected")
		return false
	end
	local attackState = ServerCombatState.Get(player)

	if attackState and attackState.CurrentState == "Attacking" then
		return false
	end
	if character:GetAttribute("IsBlocking") == true then
		return true
	end
	
	character:SetAttribute("IsBlocking", true)
	character:SetAttribute("BlockUntil", 0)

	local parryUntil = startParryWindow(character)

	sendFeedback(player, "Accepted", parryUntil)
	return true
end

function PlayerDefenseService:RequestBlock(player)
	local character = getAliveCharacter(player)

	if not character then
		clearPendingBlock(player)
		sendFeedback(player, "Rejected")
		return false
	end

	if ImpactService:IsStunned(character) then
		clearPendingBlock(player)
		sendFeedback(player, "Rejected")
		return false
	end

	local attackState = ServerCombatState.Get(player)

	if attackState and attackState.CurrentState == "Attacking" then
		pendingBlocks[player] = character
		sendFeedback(player, "Pending")
		return true
	end

	clearPendingBlock(player)
	return activateBlock(player, character)
end

function PlayerDefenseService:EndBlock(player)
	clearPendingBlock(player)

	local character = player.Character

	if character then
		character:SetAttribute("IsBlocking", false)
		character:SetAttribute("BlockUntil", 0)
		character:SetAttribute("IsParrying", false)
		character:SetAttribute("ParryUntil", 0)
	end

	sendFeedback(player, "Ended")
end

-- Call only after a genuine attack completion, not between combo attacks.
function PlayerDefenseService:OnAttackEnded(player)
	local character = pendingBlocks[player]

	if not character then
		return
	end

	-- Consume the request before doing anything else. It must not activate twice.
	clearPendingBlock(player)

	if getAliveCharacter(player) ~= character then
		sendFeedback(player, "Rejected")
		return
	end

	local attackState = ServerCombatState.Get(player)

	if attackState and attackState.CurrentState == "Attacking" then
		-- A new attack began before this callback could activate defense.
		sendFeedback(player, "Rejected")
		return
	end

	activateBlock(player, character)
end

function PlayerDefenseService:Cleanup(player, character)
	if pendingBlocks[player] == character then
		clearPendingBlock(player)
	end

	if character then
		character:SetAttribute("IsBlocking", false)
		character:SetAttribute("BlockUntil", 0)
		character:SetAttribute("IsParrying", false)
		character:SetAttribute("ParryUntil", 0)
	end
end

Players.PlayerRemoving:Connect(function(player)
	clearPendingBlock(player)
end)

return PlayerDefenseService
