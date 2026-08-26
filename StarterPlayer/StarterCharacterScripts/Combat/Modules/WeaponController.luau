--WeaponController.lua (StarterCharacterScripts.Combat.Modules) - Module

local WeaponController = {}
WeaponController.__index = WeaponController

--------------------------------------------------
-- Services
--------------------------------------------------

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")

--------------------------------------------------
-- Shared
--------------------------------------------------

local WeaponLibrary = require(
	Shared:WaitForChild("WeaponLibrary")
)

--------------------------------------------------
-- Constructor
--------------------------------------------------

function WeaponController.new(characterState)

	local self = setmetatable({}, WeaponController)

	self.CharacterState = characterState

	return self

end

--------------------------------------------------
-- Weapon
--------------------------------------------------

function WeaponController:GetCurrentWeapon()

	return self.CharacterState:GetWeapon()

end

function WeaponController:GetWeaponData()

	local weapon = self:GetCurrentWeapon()

	return WeaponLibrary[weapon]

end

--------------------------------------------------
-- Equip
--------------------------------------------------

function WeaponController:Equip(weaponName)

	if not WeaponLibrary[weaponName] then

		warn(("Weapon '%s' does not exist."):format(
			tostring(weaponName)
			))

		return false

	end

	self.CharacterState:SetWeapon(weaponName)

	return true

end

--------------------------------------------------
-- Unequip
--------------------------------------------------

function WeaponController:Unequip()

	self.CharacterState:SetWeapon("Fist")

end

--------------------------------------------------
-- Display
--------------------------------------------------

function WeaponController:GetDisplayName()

	local weapon = self:GetWeaponData()

	if not weapon then
		return nil
	end

	return weapon.DisplayName

end

--------------------------------------------------
-- Type
--------------------------------------------------

function WeaponController:GetWeaponType()

	local weapon = self:GetWeaponData()

	if not weapon then
		return nil
	end

	return weapon.Type

end

--------------------------------------------------
-- Animation
--------------------------------------------------

function WeaponController:GetAnimationSet()

	local weapon = self:GetWeaponData()

	if not weapon then
		return nil
	end

	return weapon.AnimationSet

end

--------------------------------------------------
-- Combo
--------------------------------------------------

function WeaponController:GetMaxCombo()

	local weapon = self:GetWeaponData()

	if not weapon then
		return 0
	end

	return weapon.Combo.Max

end

--------------------------------------------------
-- Damage
--------------------------------------------------

function WeaponController:GetDamage(combo)

	local weapon = self:GetWeaponData()

	if not weapon then
		return 0
	end

	return weapon.Attack.Damage[combo] or 0

end

--------------------------------------------------
-- Hitbox
--------------------------------------------------

function WeaponController:GetHitbox()

	local weapon = self:GetWeaponData()

	if not weapon then
		return nil
	end

	return weapon.Attack.Hitbox

end

--------------------------------------------------
-- Movement
--------------------------------------------------

function WeaponController:GetWalkSpeedMultiplier()

	local weapon = self:GetWeaponData()

	if not weapon then
		return 1
	end

	return weapon.Movement.WalkSpeedMultiplier

end

--------------------------------------------------
-- Name
--------------------------------------------------

function WeaponController:GetWeaponName()

	return self:GetCurrentWeapon()

end

--------------------------------------------------
-- Utility
--------------------------------------------------

function WeaponController:HasWeapon(weaponName)

	return WeaponLibrary[weaponName] ~= nil

end

function WeaponController:GetWeaponLibrary()

	return WeaponLibrary

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function WeaponController:Destroy()

end

return WeaponController