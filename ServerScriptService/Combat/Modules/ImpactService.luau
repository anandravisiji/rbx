
-- ImpactService.lua
-- ServerScriptService.Combat.Modules
-- ModuleScript

local ImpactService = {}

local EXPIRATION_THRESHOLD = 1
--------------------------------------------------
-- Modules
--------------------------------------------------

local ServerImpactState =
	require(
		script.Parent
		:WaitForChild("ServerImpactState")
	)

--------------------------------------------------
-- APPLY IMPACT
--------------------------------------------------

function ImpactService:ApplyImpact(
	target,
	impactData
)

	if typeof(target) ~= "Instance" then
		return {
			Success = false,
			Reason = "InvalidTarget",
		}
	end

	if not target:IsA("Model") then
		return {
			Success = false,
			Reason = "InvalidTarget",
		}
	end

	local humanoid =
		target:FindFirstChildOfClass(
			"Humanoid"
		)

	if not humanoid then
		return {
			Success = false,
			Reason = "MissingHumanoid",
		}
	end

	if humanoid.Health <= 0 then
		return {
			Success = false,
			Reason = "DeadTarget",
		}
	end

	if typeof(impactData) ~= "table" then
		return {
			Success = false,
			Reason = "InvalidImpactData",
		}
	end

	--------------------------------------------------
	-- Stun Data
	--------------------------------------------------

	local stunType =
		impactData.StunType

	local stunPriority =
		impactData.StunPriority

	local stunDuration =
		impactData.StunDuration

	if typeof(stunType) ~= "string"
		or stunType == "" then

		return {
			Success = false,
			Reason = "InvalidStunType",
		}

	end

	if typeof(stunPriority) ~= "number"
		or stunPriority < 0 then

		return {
			Success = false,
			Reason = "InvalidStunPriority",
		}

	end

	if typeof(stunDuration) ~= "number"
		or stunDuration <= 0 then

		return {
			Success = false,
			Reason = "InvalidStunDuration",
		}

	end

	--------------------------------------------------
	-- Impact State
	--------------------------------------------------

	local impactState =
		ServerImpactState.Create(
			target
		)

	local now =
		workspace:GetServerTimeNow()

	local currentStunUntil =
		impactState.StunUntil

	local currentStunType =
		impactState.StunType

	local currentStunPriority =
		impactState.StunPriority

	--------------------------------------------------
	-- Expired Stun
	--------------------------------------------------

	local currentStunActive =
		currentStunUntil
		and now < currentStunUntil

	if not currentStunActive then

		impactState:Reset()

	end

	--------------------------------------------------
	-- Same-Type Refresh
	--------------------------------------------------

	if currentStunActive
		and currentStunType == stunType then

		impactState.StunStartTime =
			now

		impactState.StunUntil =
			now + stunDuration

		return {
			Success = true,
			Applied = true,
			Refreshed = true,
			Replaced = false,
			Reason = "Refreshed",
		}

	end

	--------------------------------------------------
	-- Priority Check
	--------------------------------------------------

	if currentStunActive
		and currentStunPriority
		and stunPriority <= currentStunPriority then

		local currentRemaining =
			currentStunUntil - now

		local imminentExpiration =
			currentRemaining <= EXPIRATION_THRESHOLD

		local incomingStunIsLonger =
			stunDuration > currentRemaining

		--------------------------------------------------
		-- Imminent Expiration Exception
		--------------------------------------------------

		if not (
			imminentExpiration
				and incomingStunIsLonger
			) then

			return {
				Success = true,
				Applied = false,
				Refreshed = false,
				Replaced = false,
				Reason = "LowerOrEqualPriority",
			}

		end

	end

	--------------------------------------------------
	-- Apply New Stun
	--------------------------------------------------

	impactState.StunType =
		stunType

	impactState.StunPriority =
		stunPriority

	impactState.StunStartTime =
		now

	impactState.StunUntil =
		now + stunDuration

	return {
		Success = true,
		Applied = true,
		Refreshed = false,
		Replaced = currentStunActive == true,
		Reason = "Applied",
	}

end

--------------------------------------------------
-- STUN CHECK
--------------------------------------------------

function ImpactService:IsStunned(
	target
)

	local impactState =
		ServerImpactState.Get(
			target
		)

	if not impactState then
		return false
	end

	local stunUntil =
		impactState.StunUntil

	if not stunUntil then
		return false
	end

	local now =
		workspace:GetServerTimeNow()

	if now >= stunUntil then

		impactState:Reset()

		return false

	end

	return true

end

return ImpactService