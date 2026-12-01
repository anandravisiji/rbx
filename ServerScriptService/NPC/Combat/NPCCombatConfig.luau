-- NPCCombatConfig.lua
-- ServerScriptService.NPC.Combat
-- ModuleScript

local NPCCombatConfig = {}

--------------------------------------------------
-- COMBO
--------------------------------------------------

NPCCombatConfig.ComboCount = 5

NPCCombatConfig.ComboResetTime = 1.2

NPCCombatConfig.ComboRecoveryTime = 1.5

NPCCombatConfig.AttackCooldown = 0.35

--------------------------------------------------
-- HITBOX
--------------------------------------------------

NPCCombatConfig.HitboxSize = Vector3.new(5, 5, 5)

NPCCombatConfig.HitboxOffset = CFrame.new(0, 0, -3)


return NPCCombatConfig