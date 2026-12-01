-- WeaponConfig.luau
-- ReplicatedStorage.Shared.Weapons
-- ModuleScript

local WeaponConfig = {}

--------------------------------------------------
-- INVENTORY
--------------------------------------------------

WeaponConfig.Inventory = {

	-- Starting weapon definition.
	DefaultWeaponId = "Fist",

	-- Default weapons are granted automatically.
	GrantDefaultWeapon = true,

}

--------------------------------------------------
-- EQUIPMENT
--------------------------------------------------

WeaponConfig.Equipment = {

	-- Maximum number of equipped weapons.
	MaxSlots = 4,

	-- Automatically equip the default weapon.
	EquipDefaultWeapon = true,

	-- Default selection when the current weapon
	-- is removed or unequipped.
	SelectionFallback = "FirstEquipped",

}

--------------------------------------------------
-- WEAPON INSTANCES
--------------------------------------------------

WeaponConfig.Instances = {

	-- Allow multiple copies of the same weapon.
	AllowDuplicates = true,

}

return WeaponConfig