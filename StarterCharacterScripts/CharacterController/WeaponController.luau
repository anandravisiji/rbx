-- WeaponController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local WeaponController = {}
WeaponController.__index = WeaponController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function WeaponController.new(
	characterState
)

	assert(
		characterState,
		"WeaponController requires CharacterState"
	)

	local self =
		setmetatable(
			{},
			WeaponController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.Character =
		characterState:GetCharacter()

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.Equipped =
		false

	self.Weapon =
		nil

	self.WeaponType =
		nil

	--------------------------------------------------
	-- LIFETIME
	--------------------------------------------------

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- EQUIP
--------------------------------------------------

function WeaponController:Equip(
	weapon,
	weaponType
)

	if self.Destroyed then
		return false
	end

	if not weapon then
		return false
	end

	if typeof(weaponType) ~= "string" then
		return false
	end

	--------------------------------------------------
	-- STORE
	--------------------------------------------------

	self.Weapon =
		weapon

	self.WeaponType =
		weaponType

	self.Equipped =
		true

	return true

end

--------------------------------------------------
-- UNEQUIP
--------------------------------------------------

function WeaponController:Unequip()

	if self.Destroyed then
		return false
	end

	self.Weapon =
		nil

	self.WeaponType =
		nil

	self.Equipped =
		false

	return true

end

--------------------------------------------------
-- IS EQUIPPED
--------------------------------------------------

function WeaponController:IsEquipped()

	if self.Destroyed then
		return false
	end

	return self.Equipped

end

--------------------------------------------------
-- GET WEAPON
--------------------------------------------------

function WeaponController:GetWeapon()

	if self.Destroyed then
		return nil
	end

	return self.Weapon

end

--------------------------------------------------
-- GET WEAPON TYPE
--------------------------------------------------

function WeaponController:GetWeaponType()

	if self.Destroyed then
		return nil
	end

	return self.WeaponType

end

--------------------------------------------------
-- HAS WEAPON
--------------------------------------------------

function WeaponController:HasWeapon()

	if self.Destroyed then
		return false
	end

	return self.Weapon ~= nil

end

--------------------------------------------------
-- CLEAR
--------------------------------------------------

function WeaponController:Clear()

	if self.Destroyed then
		return
	end

	self.Weapon =
		nil

	self.WeaponType =
		nil

	self.Equipped =
		false

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function WeaponController:Destroy()

	if self.Destroyed then
		return
	end

	self.Destroyed =
		true

	self.CharacterState =
		nil

	self.Character =
		nil

	self.Weapon =
		nil

	self.WeaponType =
		nil

	self.Equipped =
		false

end

return WeaponController