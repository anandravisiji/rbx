
-- AttackVFXService.lua
-- ServerScriptService.VFX.Modules

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AttackVFXService = {}

--------------------------------------------------
-- REFERENCES
--------------------------------------------------

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local AttackVFXEvent = Remotes:WaitForChild("AttackVFXEvent")

--------------------------------------------------
-- INTERNAL
--------------------------------------------------

local function IsValidCharacter(character)
	return typeof(character) == "Instance"
		and character:IsA("Model")
		and character:IsDescendantOf(workspace)
end

local function BroadcastToOthers(excludedPlayer, action, character, attackIndex)
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= excludedPlayer then
			AttackVFXEvent:FireClient(
				player,
				action,
				character,
				attackIndex
			)
		end
	end
end

--------------------------------------------------
-- PLAYER VFX
--------------------------------------------------

function AttackVFXService:PlayerVFX(
	player,
	action,
	attackIndex,
	characterOverride
)
	if not player or not player:IsA("Player") then
		return false
	end

	local character = characterOverride or player.Character

	if not IsValidCharacter(character) then
		return false
	end

	BroadcastToOthers(
		player,
		action,
		character,
		attackIndex
	)

	return true
end

--------------------------------------------------
-- NPC VFX
--------------------------------------------------

function AttackVFXService:NPCVFX(character, action, attackIndex)
	if not IsValidCharacter(character) then
		return false
	end

	AttackVFXEvent:FireAllClients(
		action,
		character,
		attackIndex
	)

	return true
end

function AttackVFXService:CleanupPlayerCharacter(
	player,
	character
)
	if not player or not player:IsA("Player") then
		return false
	end

	if typeof(character) ~= "Instance"
		or not character:IsA("Model") then
		return false
	end

	BroadcastToOthers(
		player,
		"Cleanup",
		character,
		nil
	)

	return true
end

return AttackVFXService
