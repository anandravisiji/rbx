
-- StunCoordinator.lua
-- ServerScriptService.Combat.Modules
-- ModuleScript

local Players =
	game:GetService("Players")

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

--------------------------------------------------
-- Remotes
--------------------------------------------------

local Remotes =
	ReplicatedStorage:
	WaitForChild("Remotes")

local StunEvent =
	Remotes:
	WaitForChild("StunEvent")

--------------------------------------------------
-- Modules
--------------------------------------------------

local ImpactService =
	require(
		script.Parent:
		WaitForChild("ImpactService")
	)

local ServerImpactState =
	require(
		script.Parent:
		WaitForChild("ServerImpactState")
	)

--------------------------------------------------
-- COORDINATOR
--------------------------------------------------

local StunCoordinator = {}

--------------------------------------------------
-- APPLY STUN
--------------------------------------------------

function StunCoordinator:ApplyStun(
	targetModel,
	impactData
)

	if typeof(targetModel) ~= "Instance"
		or not targetModel:IsA("Model") then

		return {
			Success = false,
			Reason = "InvalidTarget",
		}

	end

	--------------------------------------------------
	-- APPLY IMPACT
	--------------------------------------------------

	local result =
		ImpactService:ApplyImpact(
			targetModel,
			impactData
		)

	if not result.Success then
		return result
	end

	--------------------------------------------------
	-- REJECTED STUN
	--------------------------------------------------

	if not result.Applied then
		return result
	end

	--------------------------------------------------
	-- GET CURRENT STATE
	--------------------------------------------------

	local impactState =
		ServerImpactState.Get(
			targetModel
		)

	if not impactState then
		return {
			Success = false,
			Reason = "MissingImpactState",
		}
	end

	--------------------------------------------------
	-- DETERMINE ACTION
	--------------------------------------------------

	local action = "Start"

	if result.Refreshed then

		action = "Refresh"

	elseif result.Replaced then

		action = "Replace"

	end

	--------------------------------------------------
	-- PLAYER TARGET
	--------------------------------------------------

	local player =
		Players:GetPlayerFromCharacter(
			targetModel
		)

	if player then
		
		StunEvent:
			FireClient(
				player,
				{
					Action = action,
					StunType = impactState.StunType,
					StunPriority = impactState.StunPriority,
					StunStartTime = impactState.StunStartTime,
					StunUntil = impactState.StunUntil,
				}
			)

	end

	--------------------------------------------------
	-- RETURN RESULT
	--------------------------------------------------

	result.Action = action

	return result

end

--------------------------------------------------
-- RETURN
--------------------------------------------------

return StunCoordinator