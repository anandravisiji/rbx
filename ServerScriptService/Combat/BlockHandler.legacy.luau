-- BlockHandler
-- ServerScriptService.Combat
-- ServerScript

--------------------------------------------------
-- Services
--------------------------------------------------

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local ServerScriptService =
	game:GetService("ServerScriptService")

--------------------------------------------------
-- Remotes
--------------------------------------------------

local CombatRemotes =
	ReplicatedStorage
	:WaitForChild("Remotes")
	:WaitForChild("Combat")

local BlockStartEvent =
	CombatRemotes:WaitForChild("BlockStart")

local BlockEndEvent =
	CombatRemotes:WaitForChild("BlockEnd")

--------------------------------------------------
-- Services
--------------------------------------------------

local BlockService =
	require(
		ServerScriptService
		.Combat
		.Modules
		.BlockService
	)

--------------------------------------------------
-- Start Block
--------------------------------------------------

BlockStartEvent.OnServerEvent:Connect(function(player)

	local character =
		player.Character

	if not character then
		return
	end

	BlockService:StartBlock(character)

end)

--------------------------------------------------
-- Stop Block
--------------------------------------------------

BlockEndEvent.OnServerEvent:Connect(function(player)

	local character =
		player.Character

	if not character then
		return
	end

	BlockService:StopBlock(character)

end)