
-- PlayerCombatInitialization.server.lua
-- ServerScriptService

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local CombatModules = ServerScriptService
	:WaitForChild("Combat")
	:WaitForChild("Modules")

local BlockEnduranceService = require(
	CombatModules:WaitForChild("BlockEnduranceService")
)

local function initializeCharacter(character)
	BlockEnduranceService:Initialize(character)
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(initializeCharacter)

	-- Handle a character that already spawned.
	if player.Character then
		initializeCharacter(player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)

-- Handle players already present when this script starts.
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
