--CombatConfig.lua

local CombatConfig = {}

CombatConfig.Combo = {
	MaxCombo = 4,
	ResetTime = 1
}

CombatConfig.Attack = {
	Enabled = true,
	Damage = 10,
	BufferTime = 0.25,
	Hitstop = 0,
}

CombatConfig.Animation = {
	AttackBlend = 0.05,
	BlockBlend = 0.10,
	IdleBlend = 0.15,
}

CombatConfig.Hitbox = {
	Size = Vector3.new(5,5,5),
	Offset = CFrame.new(0,0,-4),
}

--------------------------------------------------
-- BLOCK
--------------------------------------------------

CombatConfig.Block = {

	Enabled = true,

	DamageMultiplier = 0,

	MinBlockTime = 0,

}

--------------------------------------------------
-- STUN
--------------------------------------------------

CombatConfig.Stun = {

	Enabled = true,

	Duration = 0.75,

}

return CombatConfig