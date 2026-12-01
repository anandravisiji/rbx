
-- AttackVFXClient.client.lua
-- StarterPlayer.StarterPlayerScripts

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

--------------------------------------------------
-- REFERENCES
--------------------------------------------------

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local AttackVFXEvent = Remotes:WaitForChild("AttackVFXEvent")

local AttackVFXController = require(
	script.Parent:WaitForChild("AttackVFXController")
)
local AttackVFXLocalEvent =
	Remotes:WaitForChild("AttackVFXLocalEvent")
--------------------------------------------------
-- INITIALIZATION
--------------------------------------------------

local VFXController = AttackVFXController.new()

--------------------------------------------------
-- VFX HANDLER
--------------------------------------------------

local function HandleVFX(action, character, attackIndex)

	if typeof(character) ~= "Instance"
		or not character:IsA("Model") then
		return
	end

	if action == "StartTrails" then
		VFXController:StartTrails(character)

	elseif action == "StopTrails" then
		VFXController:StopTrails(character)

	elseif action == "Attack" then
		VFXController:PlayAttack(character, attackIndex)

	elseif action == "Shockwave" then
		VFXController:PlayShockwave(character)

	elseif action == "Cleanup" then
		VFXController:Cleanup(character)
	end

end

--------------------------------------------------
-- LOCAL PLAYER VFX
--------------------------------------------------

AttackVFXLocalEvent.Event:Connect(function(
	action,
	attackIndex
)

	local character = LocalPlayer.Character

	if not character then
		return
	end

	HandleVFX(
		action,
		character,
		attackIndex
	)

end)

--------------------------------------------------
-- OTHER PLAYER / NPC VFX
--------------------------------------------------

AttackVFXEvent.OnClientEvent:Connect(function(
	action,
	character,
	attackIndex
)

	HandleVFX(
		action,
		character,
		attackIndex
	)

end)