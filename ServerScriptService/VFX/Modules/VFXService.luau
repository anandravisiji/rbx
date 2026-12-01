
-- VFXService.luau
-- ServerScriptService.VFX.Modules

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local Remotes =
	ReplicatedStorage:WaitForChild("Remotes")

local VFXConfig =
	require(Shared:WaitForChild("VFXConfig"))

local VFXEvent =
	Remotes:WaitForChild("VFXEvent")

assert(
	VFXEvent:IsA("RemoteEvent"),
	"VFXEvent must be a RemoteEvent"
)

local VFXService = {}

function VFXService:Emit(effectName, position)
	if typeof(effectName) ~= "string" then
		return false
	end

	if typeof(position) ~= "Vector3" then
		return false
	end

	local effectConfig =
		VFXConfig.Effects[effectName]

	if not effectConfig or not effectConfig.Enabled then
		return false
	end

	VFXEvent:FireAllClients(
		effectName,
		position
	)

	return true
end

function VFXService:HighlightCharacter(character, effectName)
	if typeof(character) ~= "Instance"
		or not character:IsA("Model") then
		return false
	end

	if typeof(effectName) ~= "string" then
		return false
	end

	local config = VFXConfig.Effects[effectName]
	if not config or not config.Enabled then
		return false
	end

	VFXEvent:FireAllClients(effectName, character)
	return true
end

function VFXService:HighlightHit(character)
	return self:HighlightCharacter(character, "HitHighlight")
end

return VFXService
