-- AnimationLibrary.lua
-- ReplicatedStorage.Shared
-- ModuleScript

local AnimationLibrary = {}

--

-- MOVEMENT

AnimationLibrary.Movement = {


	--------------------------------------------------
	-- IDLE
	--------------------------------------------------

	Idle = {

		Default = {
			AnimationId = "rbxassetid://77763654495577",
			Looped = true,
			Priority = Enum.AnimationPriority.Idle,
			FadeTime = 0.15,
		},

		Combat = {
			AnimationId = "rbxassetid://90026457043210",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.15,
		},

	},
	--------------------------------------------------
	-- WALK
	--------------------------------------------------

	Walk = {

		Forward = {
			AnimationId = "rbxassetid://100285545906896",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.15,
		},

		Backward = {
			AnimationId = "rbxassetid://92897867914546",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.15,
		},

		Left = {
			AnimationId = "rbxassetid://94617393288133",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.15,
		},

		Right = {
			AnimationId = "rbxassetid://140377634567039",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.15,
		},

		ForwardLeft = {
			AnimationId = "rbxassetid://90683300397388",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.15,
		},

		ForwardRight = {
			AnimationId = "rbxassetid://79926900318791",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.15,
		},

		BackwardLeft = {
			AnimationId = "rbxassetid://124843518518928",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.15,
		},

		BackwardRight = {
			AnimationId = "rbxassetid://132774053022067",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.15,
		},

		-- Fallback
		Default = {
			AnimationId = "rbxassetid://100285545906896",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.15,
		},

	},

	--------------------------------------------------
	-- SPRINT
	--------------------------------------------------

	Sprint = {

		Forward = {
			AnimationId = "rbxassetid://92173090968151",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.1,
		},

		ForwardLeft = {
			AnimationId = "rbxassetid://87826706305129",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.1,
		},

		ForwardRight = {
			AnimationId = "rbxassetid://103665187568658",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.1,
		},

		-- Fallback to forward sprint
		Default = {
			AnimationId = "rbxassetid://92173090968151",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.1,
		},

	},

	--------------------------------------------------
	-- JUMP
	--------------------------------------------------

	Jump = {

		Default = {
			AnimationId = "rbxassetid://103200733777157",
			Looped = false,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.05,
		},

	},

	JumpHold = {
		Default = {
			AnimationId = "rbxassetid://103881431830805",
			Looped = true,
			Priority = Enum.AnimationPriority.Action,
			FadeTime = 0.05,
		},
	},
	
	--------------------------------------------------
	-- FALL
	--------------------------------------------------

	Fall = {

		Default = {
			AnimationId = "rbxassetid://75380650875749",
			Looped = true,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.1,
		},

	},

	--------------------------------------------------
	-- LAND
	--------------------------------------------------

	Land = {

		Default = {
			AnimationId = "rbxassetid://131689046746487",
			Looped = false,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.05,
		},
		Heroic = {
			AnimationId = "rbxassetid://78317666209795",
			Looped = false,
			Priority = Enum.AnimationPriority.Movement,
			FadeTime = 0.05,
		},
	},

	--------------------------------------------------
	-- DASH
	--------------------------------------------------

	Dash = {

		Forward = {
			{
				AnimationId = "rbxassetid://87799791031911",
				Looped = false,
				Priority = Enum.AnimationPriority.Action,
				FadeTime = 0.05,
			},
			{
				AnimationId = "rbxassetid://126357115903375",
				Looped = false,
				Priority = Enum.AnimationPriority.Action,
				FadeTime = 0.05,
			}
		},

		ForwardLeft = {
			{
				AnimationId = "rbxassetid://73551391547335",
				Looped = false,
				Priority = Enum.AnimationPriority.Action,
				FadeTime = 0.05,
			},
			{
				AnimationId = "rbxassetid://126429168644520",
				Looped = false,
				Priority = Enum.AnimationPriority.Action,
				FadeTime = 0.05,
			},
		},

		ForwardRight = {
			{
				AnimationId = "rbxassetid://99353082806889",
				Looped = false,
				Priority = Enum.AnimationPriority.Action,
				FadeTime = 0.05,
			},
			{
				AnimationId = "rbxassetid://79375206425156",
				Looped = false,
				Priority = Enum.AnimationPriority.Action,
				FadeTime = 0.05,
			},
		},

		Backward = {
			AnimationId = "rbxassetid://118826722078861",
			Looped = false,
			Priority = Enum.AnimationPriority.Action,
			FadeTime = 0.05,
		},

		BackwardLeft = {
			AnimationId = "rbxassetid://77728658099333",
			Looped = false,
			Priority = Enum.AnimationPriority.Action,
			FadeTime = 0.05,
		},

		BackwardRight = {
			AnimationId = "rbxassetid://94927606053231",
			Looped = false,
			Priority = Enum.AnimationPriority.Action,
			FadeTime = 0.05,
		},

		Left = {
			AnimationId = "rbxassetid://131006578101091",
			Looped = false,
			Priority = Enum.AnimationPriority.Action,
			FadeTime = 0.05,
		},

		Right = {
			AnimationId = "rbxassetid://122278530957107",
			Looped = false,
			Priority = Enum.AnimationPriority.Action,
			FadeTime = 0.05,
		},

		Default = {
			AnimationId = "rbxassetid://118826722078861",
			Looped = false,
			Priority = Enum.AnimationPriority.Action,
			FadeTime = 0.05,
		},

	},


}

---

-- COMBAT

AnimationLibrary.Combat = {

	Attack = {

		[1] = {
			AnimationId = "rbxassetid://71916343315703",
			Looped = false,
			Priority = Enum.AnimationPriority.Action4,
			FadeTime = 0.05,
		},

		[2] = {
			AnimationId = "rbxassetid://122230367373111",
			Looped = false,
			Priority = Enum.AnimationPriority.Action4,
			FadeTime = 0.05,
		},

		[3] = {
			AnimationId = "rbxassetid://138224269502438",
			Looped = false,
			Priority = Enum.AnimationPriority.Action4,
			FadeTime = 0.05,
		},

		[4] = {
			AnimationId = "rbxassetid://117618724761049",
			Looped = false,
			Priority = Enum.AnimationPriority.Action4,
			FadeTime = 0.05,
		},
		[5] = {
			AnimationId = "rbxassetid://96595467541173",
			Looped = false,
			Priority = Enum.AnimationPriority.Action4,
			FadeTime = 0.05,
		},

	},

	Block = {

		Idle = {
			AnimationId = "rbxassetid://128131300497040",
			Looped = true,
			Priority = Enum.AnimationPriority.Action,
			FadeTime = 0.1,
		},

		Moving = {
			AnimationId = "rbxassetid://131653581752631",
			Looped = true,
			Priority = Enum.AnimationPriority.Action,
			FadeTime = 0.1,
		},

	},

	Parry = {

		Default = {
			AnimationId = "rbxassetid://106206400174493",
			Looped = false,
			Priority = Enum.AnimationPriority.Action,
			FadeTime = 0.05,
		},

	},

}

---


--------------------------------------------------
-- HIT REACTIONS
--------------------------------------------------

AnimationLibrary.Hit = {

	[1] = {
		-- Head: Left
		AnimationId = "rbxassetid://85946059607700",
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeTime = 0.05,
	},

	[2] = {
		-- Head: Right
		AnimationId = "rbxassetid://99514986450445",
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeTime = 0.05,
	},

	[3] = {
		-- Chest: Left
		AnimationId = "rbxassetid://96422154112429",
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeTime = 0.05,
	},

	[4] = {
		-- Chest: Right
		AnimationId = "rbxassetid://135006767803575",
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeTime = 0.05,
	},

	[5] = {
		-- Stomach: Left
		AnimationId = "rbxassetid://72160474833694",
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeTime = 0.05,
	},

	[6] = {
		-- Stomach: Right
		AnimationId = "rbxassetid://96033369377246",
		Looped = false,
		Priority = Enum.AnimationPriority.Action4,
		FadeTime = 0.05,
	},

}


--------------------------------------------------
-- STUN
--------------------------------------------------

AnimationLibrary.Stunned = {

	Loop = {

		AnimationId = "rbxassetid://81478370751811",
		Looped = true,
		Priority = Enum.AnimationPriority.Action4,
		FadeTime = 0.05,

	},

}
---

-- LOOKUP

function AnimationLibrary:GetMovement(
	state,
	direction
)

	local stateAnimations =
		self.Movement[state]

	if not stateAnimations then
		return nil
	end

	if direction then

		local directionalAnimation =
			stateAnimations[direction]

		if directionalAnimation then
			return directionalAnimation
		end

	end

	return stateAnimations.Default

end

---

function AnimationLibrary:GetCombat(
	name,
	index
)

	local animations =
		self.Combat[name]

	if not animations then
		return nil
	end

	if index ~= nil then

		return animations[index]

	end

	return animations.Default

end

---

function AnimationLibrary:GetHit(index)
	return self.Hit[index]
end

---

function AnimationLibrary:GetStunned(
	name
)
	return self.Stunned[name]

end

return AnimationLibrary