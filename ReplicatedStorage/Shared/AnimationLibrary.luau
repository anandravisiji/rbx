--AnimationLibrary.lua

local AnimationLibrary = {}

AnimationLibrary.Animations = {

	Idle = {

		Default = {

			{
				Id = "rbxassetid://77763654495577",

				Priority = Enum.AnimationPriority.Idle,

				Looped = true
			},

		},

	},

	Walk = {

		Forward = {

			{
				Id = "rbxassetid://100285545906896",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},

		Backward = {

			{
				Id = "rbxassetid://92897867914546",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},

		Left = {

			{
				Id = "rbxassetid://94617393288133",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},

		Right = {

			{
				Id = "rbxassetid://140377634567039",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},
		
		ForwardLeft = {

			{
				Id = "rbxassetid://94617393288133",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},

		BackwardLeft = {

			{
				Id = "rbxassetid://124843518518928",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},

		ForwardRight = {

			{
				Id = "rbxassetid://140377634567039",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},

		BackwardRight = {

			{
				Id = "rbxassetid://132774053022067",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},

	},

	Sprint = {

		Forward = {

			{
				Id = "rbxassetid://95583920017162",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},
		
		ForwardLeft = {

			{
				Id = "rbxassetid://98139885587503",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},
		
		ForwardRight = {

			{
				Id = "rbxassetid://84000223057318",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},
	},
	
	Run = {
		
		Forward = {
			
			{
				Id = "rbxassetid://92173090968151",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},
		},
		
		ForwardLeft = {

			{
				Id = "rbxassetid://87826706305129",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},
		
		ForwardRight = {

			{
				Id = "rbxassetid://103665187568658",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},
	},
	
	Jump = {

		Default = {

			{
				Id = "rbxassetid://101414793719130",

				Priority = Enum.AnimationPriority.Movement,

				Looped = false
			},

		},

	},

	Fall = {

		Default = {

			{
				Id = "rbxassetid://75208036461968",

				Priority = Enum.AnimationPriority.Movement,

				Looped = true
			},

		},

	},
	
	Land = {

		Default = {

			{
				Id = "rbxassetid://131029124441762",

				Priority = Enum.AnimationPriority.Movement,

				Looped = false
			},

		},

	},

	Dash = {
		Forward = {

			{
				Id = "rbxassetid://111965981766083",

				Priority = Enum.AnimationPriority.Action,

				Looped = false
			},
			{

				Id = "rbxassetid://70893020758691",

				Priority = Enum.AnimationPriority.Action,

				Looped = false,

			}

		},

		ForwardLeft = {

			{
				Id = "rbxassetid://85100631009737",

				Priority = Enum.AnimationPriority.Action,

				Looped = false
			},
			{

				Id = "rbxassetid://106619891782131",

				Priority = Enum.AnimationPriority.Action,

				Looped = false,

			}
		},

		ForwardRight = {

			{
				Id = "rbxassetid://130638294882321",

				Priority = Enum.AnimationPriority.Action,

				Looped = false
			},
			{

				Id = "rbxassetid://72347622940918",

				Priority = Enum.AnimationPriority.Action,

				Looped = false,

			}

		},
		
		Backward = {

			{
				Id = "rbxassetid://118826722078861",

				Priority = Enum.AnimationPriority.Action,

				Looped = false
			},

		},

		BackwardLeft = {

			{
				Id = "rbxassetid://77728658099333",

				Priority = Enum.AnimationPriority.Action,

				Looped = false
			},

		},
		
		BackwardRight = {

			{
				Id = "rbxassetid://94927606053231",

				Priority = Enum.AnimationPriority.Action,

				Looped = false
			},

		},

		Left = {

			{
				Id = "rbxassetid://78968134357119",

				Priority = Enum.AnimationPriority.Action,

				Looped = false
			},

		},

		Right = {

			{
				Id = "rbxassetid://123380823606822",

				Priority = Enum.AnimationPriority.Action,

				Looped = false
			},

		},
		
		None = {

			{
				Id = "rbxassetid://118826722078861",

				Priority = Enum.AnimationPriority.Action,

				Looped = false
			},

		},

	},
	
	Stunned = {

		Hit = {

			{
				Id = "rbxassetid://85946059607700",
				Priority = Enum.AnimationPriority.Action,
				Looped = false
			},

			{
				Id = "rbxassetid://99514986450445",
				Priority = Enum.AnimationPriority.Action,
				Looped = false
			},

		},

		Loop = {

			{
				Id = "rbxassetid://81478370751811",
				Priority = Enum.AnimationPriority.Action,
				Looped = true
			},

		},

	},
}

return AnimationLibrary