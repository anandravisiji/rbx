
-- NPCAttackData.lua
-- ServerScriptService.NPC.Combat
-- ModuleScript

--------------------------------------------------
-- MODULES
--------------------------------------------------

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local CombatAttackData =
	require(
		Shared:WaitForChild("CombatAttackData")
	)

--------------------------------------------------
-- NPC ATTACK OVERRIDES
--------------------------------------------------

local NPCAttackData = {}

NPCAttackData.Overrides = {

	[1] = {
		Damage = 5,

		Impact = {
			StunType = "NPCBasicAttack",
			StunPriority = 1,
			StunDuration = 0.6,
		},
	},

	[2] = {
		Damage = 5,

		Impact = {
			StunType = "NPCBasicAttack",
			StunPriority = 1,
			StunDuration = 0.6,
		},
	},

	[3] = {
		Damage = 5,

		Impact = {
			StunType = "NPCBasicAttack",
			StunPriority = 1,
			StunDuration = 0.6,
		},
	},

	[4] = {
		Damage = 5,

		Impact = {
			StunType = "NPCBasicAttack",
			StunPriority = 1,
			StunDuration = 1.3,
		},
	},

	[5] = {
		Damage = 5,

		Impact = {
			StunType = "NPCKnockback",
			StunPriority = 2,
			StunDuration = 1.3,
		},
	},

}

--------------------------------------------------
-- ATTACK LOOKUP
--------------------------------------------------

local function DeepCopy(value)
	if typeof(value) ~= "table" then
		return value
	end

	local copy = {}
	for key, child in pairs(value) do
		copy[DeepCopy(key)] = DeepCopy(child)
	end
	return copy
end

function NPCAttackData:GetAttack(index)
	local sharedAttack = CombatAttackData:GetAttack(index)
	if not sharedAttack then
		return nil
	end

	local attack = DeepCopy(sharedAttack)
	local override = self.Overrides[index] or {}

	for key, value in pairs(override) do
		if key == "Impact" then
			attack.Impact = attack.Impact or {}
			for impactKey, impactValue in pairs(value) do
				attack.Impact[impactKey] = DeepCopy(impactValue)
			end
		else
			attack[key] = DeepCopy(value)
		end
	end

	return attack
end

--------------------------------------------------
-- VALIDATE INDEX
--------------------------------------------------

function NPCAttackData:IsValidAttack(index)

	return CombatAttackData:IsValidAttack(index)
end

return NPCAttackData