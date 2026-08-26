--DamageController.lua (StarterCharacterScripts.Combat.Modules)

local DamageController = {}
DamageController.__index = DamageController

--------------------------------------------------
-- Services
--------------------------------------------------

local ReplicatedStorage = game:GetService("ReplicatedStorage")

--------------------------------------------------
-- Constructor
--------------------------------------------------

function DamageController.new(characterState, weaponController)

	local self = setmetatable({}, DamageController)

	self.CharacterState = characterState
	self.Weapon = weaponController

	self.DamageEvent =
		ReplicatedStorage.Remotes.Combat.Damage

	return self

end

--------------------------------------------------
-- Send Hit
--------------------------------------------------

function DamageController:SendHit(humanoid)

	if not humanoid then
		return
	end

	if humanoid.Health <= 0 then
		return
	end

	local combo = self.CharacterState:GetCombo()

	local damage = self.Weapon:GetDamage(combo)

	local hitData = {

		Target = humanoid,

		Damage = damage,

		Combo = combo,

		Weapon = self.Weapon:GetWeaponName(),

		Type = self.Weapon:GetWeaponType()

	}

	self.DamageEvent:FireServer(hitData)

end

--------------------------------------------------
-- Helpers
--------------------------------------------------

function DamageController:GetDamage()

	return self.Weapon:GetDamage(
		self.CharacterState:GetCombo()
	)

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function DamageController:Destroy()

	self.DamageEvent = nil
	self.Weapon = nil

end

return DamageController