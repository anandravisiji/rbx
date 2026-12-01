-- CombatAttackData.lua
-- ReplicatedStorage.Shared
-- ModuleScript

local CombatAttackData = {}

--------------------------------------------------
-- ATTACKS
--------------------------------------------------

CombatAttackData.Attacks = {

	[1] = {

		Windup = 0.1,

		HitStart = 0.2,

		HitEnd = 0.3,

		ComboWindow = 0.4,

		Recover = 1.0,
		
		Damage = 5,

		Impact = {
			StunType = "M1",
			StunPriority = 1,
			StunDuration = 0.6,
		},
		Knockback = {
			Horizontal = 20,
			Vertical = 0,
		},

	},

	[2] = {

		Windup = 0.1,

		HitStart = 0.2,

		HitEnd = 0.3,

		ComboWindow = 0.4,

		Recover = 1.0,
		
		Damage = 5,

		Impact = {
			StunType = "M1",
			StunPriority = 1,
			StunDuration = 0.6,
		},
		Knockback = {
			Horizontal = 20,
			Vertical = 0,
		},
	},

	[3] = {

		Windup = 0.1,

		HitStart = 0.2,

		HitEnd = 0.3,

		ComboWindow = 0.4,

		Recover = 1.0,
		
		Damage = 5,

		Impact = {
			StunType = "M1",
			StunPriority = 1,
			StunDuration = 0.6,
		},
		Knockback = {
			Horizontal = 20,
			Vertical = 0,
		},
	},

	[4] = {

		Windup = 0.1,

		HitStart = 0.2,

		HitEnd = 0.3,

		ComboWindow = 0.4,

		Recover = 1.1,
		
		Damage = 6,

		Impact = {
			StunType = "M1",
			StunPriority = 1,
			StunDuration = 1,
		},
		Knockback = {
			Horizontal = 24,
			Vertical = 0,
		},
	},

	[5] = {

		Windup = 0.2,

		HitStart = 0.3,

		HitEnd = 0.4,

		ComboWindow = nil,

		Recover = 1.3,
		
		Damage = 7,

		Impact = {
			StunType = "Knockback",
			StunPriority = 2,
			StunDuration = 1.3,
		},
		Knockback = {
			Horizontal = 100,
			Vertical = 44,
		},
	},

}

--------------------------------------------------
-- LOOKUP
--------------------------------------------------

function CombatAttackData:GetAttack(
	index
)

	return self.Attacks[index]

end

--------------------------------------------------
-- VALIDATE INDEX
--------------------------------------------------

function CombatAttackData:IsValidAttack(
	index
)

	return self.Attacks[index] ~= nil

end

return CombatAttackData