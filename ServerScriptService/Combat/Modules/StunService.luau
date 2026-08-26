-- StunService.lua
-- ServerScriptService.Combat.Modules
-- Module
local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local Remotes =
	ReplicatedStorage:WaitForChild("Remotes")

local Combat =
	Remotes:WaitForChild("Combat")

local StunEvent =
	Combat:WaitForChild("StunEvent")

local StunService = {}

--------------------------------------------------
-- Active Stuns
--------------------------------------------------

local stunVersions = {}

--------------------------------------------------
-- Apply Stun
--------------------------------------------------

function StunService:ApplyStun(character, duration)

	if not character then
		return
	end

	if not character:IsA("Model") then
		return
	end

	if duration <= 0 then
		return
	end

	--------------------------------------------------
	-- Humanoid
	--------------------------------------------------

	local humanoid =
		character:FindFirstChildOfClass("Humanoid")

	if not humanoid then
		return
	end

	if humanoid.Health <= 0 then
		return
	end

	--------------------------------------------------
	-- Version
	--------------------------------------------------

	local version =
		(stunVersions[character] or 0) + 1

	stunVersions[character] = version

	--------------------------------------------------
	-- Apply
	--------------------------------------------------

	character:SetAttribute(
		"Stunned",
		true
	)

	--------------------------------------------------
	-- Notify client of stun hit
	--------------------------------------------------

	local player =
		game.Players:GetPlayerFromCharacter(character)

	if player then

		StunEvent:FireClient(
			player,
			"Hit"
		)

	end
	--------------------------------------------------
	-- Timer
	--------------------------------------------------

	task.delay(duration, function()

		if not character.Parent then
			stunVersions[character] = nil
			return
		end

		if stunVersions[character] ~= version then
			return
		end

		local currentHumanoid =
			character:FindFirstChildOfClass("Humanoid")

		if not currentHumanoid then
			stunVersions[character] = nil
			return
		end

		if currentHumanoid.Health <= 0 then
			stunVersions[character] = nil
			return
		end

		character:SetAttribute(
			"Stunned",
			false
		)

		stunVersions[character] = nil

	end)

end

--------------------------------------------------
-- Destroy Character
--------------------------------------------------

function StunService:Clear(character)

	if not character then
		return
	end

	stunVersions[character] = nil

	if character.Parent then

		character:SetAttribute(
			"Stunned",
			false
		)

	end

end

return StunService