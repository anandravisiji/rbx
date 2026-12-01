-- DamageService.lua
-- ServerScriptService.Combat.Modules
-- ModuleScript

local DamageService = {}

--------------------------------------------------
-- APPLY DAMAGE
--------------------------------------------------

function DamageService:ApplyDamage(
	targetHumanoid,
	damage
)

	if not targetHumanoid then
		return false
	end

	if not targetHumanoid:IsA("Humanoid") then
		return false
	end

	if targetHumanoid.Health <= 0 then
		return false
	end

	if typeof(damage) ~= "number" then
		return false
	end

	if damage <= 0 then
		return false
	end

	targetHumanoid:TakeDamage(damage)

	return true

end

return DamageService