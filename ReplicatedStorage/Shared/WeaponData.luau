-- WeaponData.luau
-- ReplicatedStorage.Shared.Weapons
-- ModuleScript

local WeaponEnums = require(
	script.Parent:WaitForChild("WeaponEnums")
)

local WeaponData = {}

--------------------------------------------------
-- WEAPON DEFINITIONS
--------------------------------------------------

WeaponData.Definitions = {

	--------------------------------------------------
	-- FIST
	--------------------------------------------------

	Fist = {

		Id = "Fist",

		Name = "Fist",

		Description = "Your basic unarmed fighting style.",

		WeaponType = WeaponEnums.Type.Fist,

		Icon = "",

		Model = nil,

		IsDefault = true,

		CanUnequip = false,

		CanDuplicate = false,

		BaseStats = {},

	},

}

--------------------------------------------------
-- GET DEFINITION
--------------------------------------------------

function WeaponData.Get(weaponId)

	if typeof(weaponId) ~= "string" then
		return nil
	end

	return WeaponData.Definitions[weaponId]

end

--------------------------------------------------
-- VALIDATE DEFINITION
--------------------------------------------------

function WeaponData.IsValid(weaponId)

	return WeaponData.Get(weaponId) ~= nil

end

--------------------------------------------------
-- GET ALL DEFINITIONS
--------------------------------------------------

function WeaponData.GetAll()

	return WeaponData.Definitions

end

return WeaponData