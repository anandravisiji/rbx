
-- StaminaConfig.luau
-- ReplicatedStorage.Shared
-- ModuleScript

local StaminaConfig = {}

--------------------------------------------------
-- RESOURCE
--------------------------------------------------

StaminaConfig.Maximum = 25
StaminaConfig.StartingAmount = 25

--------------------------------------------------
-- DASH
--------------------------------------------------

StaminaConfig.Dash = {
	Cost = 5,
	MinimumRequired = 5,
}

--------------------------------------------------
-- JUMP (charged jump)
--------------------------------------------------
-- Cost scales with how much charge was held:
--   no charge   -> MinCost
--   full charge -> MaxCost

StaminaConfig.Jump = {
	MinCost = 2,
	MaxCost = 20,
	MinimumRequired = 2, -- cannot start charging below this

	-- Server-side slack on MinimumRequired. The client's stamina value
	-- is a few ticks behind the server's, so an honest jump must not be
	-- refused for being a fraction short.
	ServerTolerance = 1,
}

-- Shared so client prediction and server charge always agree.
function StaminaConfig.GetJumpCost(chargeAlpha)
	local alpha = math.clamp(chargeAlpha or 0, 0, 1)

	if alpha ~= alpha then
		alpha = 0
	end

	local jump = StaminaConfig.Jump

	return jump.MinCost + (jump.MaxCost - jump.MinCost) * alpha
end

-- Highest charge alpha a given stamina amount can pay for.
function StaminaConfig.GetAffordableJumpAlpha(stamina)
	local jump = StaminaConfig.Jump
	local range = jump.MaxCost - jump.MinCost

	if range <= 0 then
		return stamina >= jump.MinCost and 1 or 0
	end

	return math.clamp((stamina - jump.MinCost) / range, 0, 1)
end

--------------------------------------------------
-- REGENERATION
--------------------------------------------------

StaminaConfig.Regeneration = {
	Rate = 1, -- stamina per second
	DelayAfterSpend = 2,
}

return StaminaConfig
