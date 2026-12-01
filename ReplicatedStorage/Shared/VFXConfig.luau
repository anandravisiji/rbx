
-- VFXConfig.luau
-- ReplicatedStorage.Shared

local VFXConfig = {}

VFXConfig.AssetFolderName = "VFX"
VFXConfig.AssetsRootName = "Assets"

VFXConfig.MaxEffectLifetime = 5

VFXConfig.Effects = {
	Dash = {
		Enabled = true,
		Lifetime = 0.5,
		EmitCount = 5,
	},

	Landing = {
		Enabled = true,
		Lifetime = 1.5,
		EmitCount = 16,
	},

	Hit = {
		Enabled = true,
		Lifetime = 0.6,
		EmitCount = 10,
	},

	HitHighlight = {
		Enabled = true,
		Lifetime = 0.2,
		FillTransparency = 0.45,
		OutlineTransparency = 0,
		FillColor = Color3.fromRGB(255, 0, 0),
		OutlineColor = Color3.fromRGB(255, 0, 0),
	},

	ParryHighlight = {
		Enabled = true,
		Lifetime = 0.22,
		FillTransparency = 0.55,
		OutlineTransparency = 0,
		FillColor = Color3.fromRGB(192, 132, 252),
		OutlineColor = Color3.fromRGB(243, 232, 255),
	},

	BlockHighlight = {
		Enabled = true,
		Lifetime = 0.16,
		FillTransparency = 0.68,
		OutlineTransparency = 0.05,
		FillColor = Color3.fromRGB(255, 205, 95),
		OutlineColor = Color3.fromRGB(255, 238, 175),
	},

	BlockBreakHighlight = {
		Enabled = true,
		Lifetime = 0.3,
		FillTransparency = 0.35,
		OutlineTransparency = 0,
		FillColor = Color3.fromRGB(190, 240, 255),
		OutlineColor = Color3.fromRGB(245, 253, 255),
	},
	
	Block = {
		Enabled = true,
		Lifetime = 1.5,
		EmitCount = 10,
	},

	Parry = {
		Enabled = true,
		Lifetime = 1.5,
		EmitCount = 5,
	},

	BlockBreak = {
		Enabled = true,
		Lifetime = 1,
		ShardCount = 20,
	},
}

return VFXConfig
