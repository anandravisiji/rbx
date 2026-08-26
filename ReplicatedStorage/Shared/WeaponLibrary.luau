--WeaponLibrary.lua (ReplicatedStorage.Shared) - Module

return {

	Fist = {

		DisplayName = "Fist",
		Type = "Unarmed",

		Combo = {
			Max = 4,
		},

		Attack = {

			Damage = {
				10,
				12,
				15,
				20
			},

			Hitbox = {
				Size = Vector3.new(5,5,5),
				Offset = CFrame.new(0,0,-4)
			}
		},

		AnimationSet = "Fist",

		Movement = {
			WalkSpeedMultiplier = 1,
		}
	},

	Sword = {

		DisplayName = "Iron Sword",
		Type = "Sword",

		Combo = {
			Max = 4,
		},

		Attack = {

			Damage = {
				20,
				25,
				25,
				40
			},

			Hitbox = {
				Size = Vector3.new(8,6,8),
				Offset = CFrame.new(0,0,-6)
			}
		},

		AnimationSet = "Sword",

		Movement = {
			WalkSpeedMultiplier = 0.9,
		}
	}

}