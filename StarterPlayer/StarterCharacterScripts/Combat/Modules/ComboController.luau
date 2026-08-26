--ComboController.lua (StarterCharacterScripts.Combat.Modules)

local ComboController = {}
ComboController.__index = ComboController

--------------------------------------------------
-- Constructor
--------------------------------------------------

function ComboController.new(characterState, weaponController, config)

	local self = setmetatable({}, ComboController)

	self.CharacterState = characterState
	self.Weapon = weaponController
	self.Config = config

	return self

end

--------------------------------------------------
-- Update
--------------------------------------------------

function ComboController:Update(dt)

	local combo = self.CharacterState:GetCombo()

	if combo == 0 then
		return
	end

	local now = time()

	if now - self.CharacterState:GetLastAttackTime()
		> self.Config.Combo.ResetTime then

		self:ResetCombo()

	end

end

--------------------------------------------------
-- Advance Combo
--------------------------------------------------

function ComboController:AdvanceCombo()

	local now = time()

	local lastAttack = self.CharacterState:GetLastAttackTime()

	if lastAttack > 0
		and now - lastAttack > self.Config.Combo.ResetTime then

		self:ResetCombo()

	end

	local maxCombo = self.Weapon:GetMaxCombo()

	local combo = math.min(
		self.CharacterState:GetCombo() + 1,
		maxCombo
	)

	self.CharacterState:SetCombo(combo)
	self.CharacterState:SetAttackIndex(combo)
	self.CharacterState:SetLastAttackTime(now)

	return combo

end

--------------------------------------------------
-- Reset
--------------------------------------------------

function ComboController:ResetCombo()

	self.CharacterState:SetCombo(0)
	self.CharacterState:SetAttackIndex(0)
	self.CharacterState:SetAttackBuffer(false)
	self.CharacterState:SetLastAttackTime(0)

end

--------------------------------------------------
-- Getters
--------------------------------------------------

function ComboController:GetCombo()

	return self.CharacterState:GetCombo()

end

function ComboController:GetMaxCombo()

	return self.Weapon:GetMaxCombo()

end

function ComboController:IsLastCombo()

	return self.CharacterState:GetCombo() >= self.Weapon:GetMaxCombo()

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function ComboController:Destroy()

end

return ComboController