-- BlockService.lua
-- ServerScriptService.Combat.Modules
-- Module

local BlockService = {}

--------------------------------------------------
-- Active Blocks
--------------------------------------------------

local blockingCharacters = {}

--------------------------------------------------
-- Can Block
--------------------------------------------------

function BlockService:CanBlock(character)

	if not character then
		return false
	end

	if not character:IsA("Model") then
		return false
	end

	local humanoid =
		character:FindFirstChildOfClass("Humanoid")

	if not humanoid then
		return false
	end

	if humanoid.Health <= 0 then
		return false
	end

	if character:GetAttribute("Stunned") then
		return false
	end

	return true

end

--------------------------------------------------
-- Start Block
--------------------------------------------------

function BlockService:StartBlock(character)

	if not self:CanBlock(character) then
		return false
	end

	blockingCharacters[character] = true

	character:SetAttribute(
		"Blocking",
		true
	)

	return true

end

--------------------------------------------------
-- Stop Block
--------------------------------------------------

function BlockService:StopBlock(character)

	if not character then
		return
	end

	blockingCharacters[character] = nil

	if character.Parent then

		character:SetAttribute(
			"Blocking",
			false
		)

	end

end

--------------------------------------------------
-- Is Blocking
--------------------------------------------------

function BlockService:IsBlocking(character)

	return blockingCharacters[character] == true

end

--------------------------------------------------
-- Clear
--------------------------------------------------

function BlockService:Clear(character)

	self:StopBlock(character)

end

return BlockService