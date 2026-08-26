--CombatAnimationLibrary.lua

local CombatAnimationLibrary = {}

CombatAnimationLibrary.Animations = {

	Fist = {

		Idle = {

			{
				Id = "rbxassetid://71727835168385",
				Priority = Enum.AnimationPriority.Idle,
				Looped = true
			}

		},

		Attack = {

			{
				Id = "rbxassetid://71916343315703",
				Priority = Enum.AnimationPriority.Action4,
				Looped = false
			},

			{
				Id = "rbxassetid://122230367373111",
				Priority = Enum.AnimationPriority.Action4,
				Looped = false
			},

			{
				Id = "rbxassetid://138224269502438",
				Priority = Enum.AnimationPriority.Action4,
				Looped = false
			},

			{
				Id = "rbxassetid://117618724761049",
				Priority = Enum.AnimationPriority.Action4,
				Looped = false
			},

		},

		Block = {

			{
				Id = "rbxassetid://125189372823477",
				Priority = Enum.AnimationPriority.Action,
				Looped = true
			}

		}

	}

	--[[Sword = {

		Attack = {

			{...},
			{...},
			{...},
			{...},

		},

		Block = {

			Hold = {

				{...}

			}

		}

	}]]

}

return CombatAnimationLibrary