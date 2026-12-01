
-- AttackVFXConfig.lua
-- ReplicatedStorage.Shared

local AttackVFXConfig = {}

--------------------------------------------------
-- ASSET FOLDER
--------------------------------------------------

AttackVFXConfig.AssetFolderName = "Fist"

AttackVFXConfig.TrailFolderName = "ArmLegTrails"

--------------------------------------------------
-- LIMB TRAILS
--------------------------------------------------

AttackVFXConfig.TrailParts = {
	{
		TemplateName = "LeftHand",
		CharacterPartName = "LeftHand",
	},

	{
		TemplateName = "RightHand",
		CharacterPartName = "RightHand",
	},

	{
		TemplateName = "LeftFoot",
		CharacterPartName = "LeftFoot",
	},

	{
		TemplateName = "RightFoot",
		CharacterPartName = "RightFoot",
	},
}

--------------------------------------------------
-- ATTACK EFFECTS
--------------------------------------------------

AttackVFXConfig.AttackEffects = {
	[1] = "Attack1",
	[2] = "Attack2",
	[3] = "Attack3",
	[4] = "Attack4",
	[5] = "Attack5",
}

AttackVFXConfig.AttackEffectLifetime = 0.4

--------------------------------------------------
-- SHOCKWAVE
--------------------------------------------------

AttackVFXConfig.ShockwaveName = "Shockwave"

AttackVFXConfig.ShockwaveEmitCount = 1

AttackVFXConfig.ShockwaveLifetimePadding = 0.5

--------------------------------------------------
-- POSITION OFFSETS
--------------------------------------------------

-- Forward is the character's LookVector direction.
-- We can tune these after testing the actual assets.

AttackVFXConfig.AttackOffset =
	CFrame.new(0, 0, 0)

AttackVFXConfig.ShockwaveOffset =
	CFrame.new(0, 0, -2)

--------------------------------------------------
-- SAFETY
--------------------------------------------------

AttackVFXConfig.MaxEffectLifetime = 5

return AttackVFXConfig
