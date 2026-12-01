-- PlayerDefenseReceiver.server.lua
-- ServerScriptService.Combat

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

--------------------------------------------------
-- REMOTES
--------------------------------------------------

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PlayerDefenseEvent = Remotes:WaitForChild("PlayerDefenseEvent")

--------------------------------------------------
-- MODULES
--------------------------------------------------

local Modules = ServerScriptService
	:WaitForChild("Combat")
	:WaitForChild("Modules")

local ImpactService = require(
	Modules:WaitForChild("ImpactService")
)

local PlayerDefenseService = require(
	Modules:WaitForChild("PlayerDefenseService")
)

--------------------------------------------------
-- CHARACTER VALIDATION
--------------------------------------------------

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

--------------------------------------------------
-- DEFENSE REQUESTS
--------------------------------------------------

PlayerDefenseEvent.OnServerEvent:Connect(function(player, action)
	if typeof(action) ~= "string" then
		return
	end

	-- Always allow the client to request defense release,
	-- including when the character is stunned.
	if action == "BlockEnd" then
		PlayerDefenseService:EndBlock(player)
		return
	end

	-- Ignore unsupported actions.
	if action ~= "BlockStart" then
		return
	end

	local character = getAliveCharacter(player)

	if not character then
		return
	end

	-- Defense cannot begin while stunned.
	if ImpactService:IsStunned(character) then
		return
	end

	PlayerDefenseService:RequestBlock(player)
end)

--------------------------------------------------
-- CHARACTER CLEANUP
--------------------------------------------------

local function bindPlayer(player)
	player.CharacterRemoving:Connect(function(character)
		PlayerDefenseService:Cleanup(player, character)
	end)
end

Players.PlayerAdded:Connect(bindPlayer)

for _, player in Players:GetPlayers() do
	bindPlayer(player)
end