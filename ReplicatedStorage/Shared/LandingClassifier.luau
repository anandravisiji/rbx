-- LandingClassifier.lua
-- ReplicatedStorage.Shared
-- ModuleScript

local LandingClassifier = {}

--------------------------------------------------
-- TYPES
--------------------------------------------------

LandingClassifier.Type = {

	Normal = "Normal",

	High = "High",

	Heroic = "Heroic",

}

--------------------------------------------------
-- THRESHOLDS
--------------------------------------------------

LandingClassifier.HighThreshold =
	15

LandingClassifier.HeroicThreshold =
	30

--------------------------------------------------
-- CLASSIFY
--------------------------------------------------

function LandingClassifier.Classify(
	landingDistance
)

	if landingDistance == nil then

		return LandingClassifier.Type.Normal

	end

	if landingDistance >=
		LandingClassifier.HeroicThreshold
	then

		return LandingClassifier.Type.Heroic

	end

	if landingDistance >=
		LandingClassifier.HighThreshold
	then

		return LandingClassifier.Type.High

	end

	return LandingClassifier.Type.Normal

end

return LandingClassifier