-- DefenseService.luau
-- ServerScriptService.Combat.Modules
-- Shared server-side block/parry validation for player and NPC Models.

local Workspace = game:GetService("Workspace")

local DefenseService = {}

function DefenseService:Check(victim, attacker)
	if typeof(victim) ~= "Instance" or not victim:IsA("Model") then
		return nil
	end
	if attacker == victim then
		return nil
	end

	local now = Workspace:GetServerTimeNow()
	local parryUntil = victim:GetAttribute("ParryUntil") or 0
	if victim:GetAttribute("IsParrying") == true and parryUntil > now then
		return "Parry"
	end

	local blockUntil = victim:GetAttribute("BlockUntil") or 0

	if victim:GetAttribute("IsBlocking") == true
		and (blockUntil == 0 or blockUntil > now) then
		return "Block"
	end

	return nil
end

return DefenseService
