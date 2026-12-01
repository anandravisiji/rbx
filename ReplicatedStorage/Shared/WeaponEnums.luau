-- WeaponEnums.luau
-- ReplicatedStorage.Shared.Weapons
-- ModuleScript

local WeaponEnums = {}

--------------------------------------------------
-- WEAPON TYPES
--------------------------------------------------

WeaponEnums.Type = {

	Fist = "Fist",
	Sword = "Sword",
	Spear = "Spear",
	DualDagger = "DualDagger",

}

--------------------------------------------------
-- WEAPON INSTANCE STATES
--------------------------------------------------

WeaponEnums.InstanceState = {

	Owned = "Owned",
	Equipped = "Equipped",

}

--------------------------------------------------
-- SELECTION
--------------------------------------------------

WeaponEnums.SelectionFallback = {

	FirstEquipped = "FirstEquipped",

}

return WeaponEnums