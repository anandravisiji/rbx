
-- KnockbackService.luau
-- ServerScriptService.Combat.Modules

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

--------------------------------------------------
-- MODULES
--------------------------------------------------

local MovementVerificationService =
	require(
		ServerScriptService
		:WaitForChild("Movement")
		:WaitForChild("Modules")
		:WaitForChild("MovementVerificationService")
	)

local NPCKnockbackController =
	require(
		ServerScriptService
		:WaitForChild("NPC")
		:WaitForChild("Modules")
		:WaitForChild("NPCKnockbackController")
	)

--------------------------------------------------
-- REMOTES
--------------------------------------------------

local KnockbackEvent =
	ReplicatedStorage
	:WaitForChild("Remotes")
	:WaitForChild("KnockbackEvent")

--------------------------------------------------
-- SERVICE
--------------------------------------------------

local KnockbackService = {}

--------------------------------------------------
-- CONFIGURATION
--------------------------------------------------

local BLOCK_MULTIPLIER = 0.8

local DURATION_BLOCKED = 0.3
local DURATION_GROUNDED = 0.25
local DURATION_LAUNCH = 0.45

--------------------------------------------------
-- VALIDATION
--------------------------------------------------

local function isValidModel(model)
	return typeof(model) == "Instance"
		and model:IsA("Model")
end

local function getLivingParts(model)
	local humanoid =
		model:FindFirstChildOfClass("Humanoid")

	local root =
		model:FindFirstChild("HumanoidRootPart")

	if not humanoid or humanoid.Health <= 0 then
		return nil
	end

	if not root or not root:IsA("BasePart") then
		return nil
	end

	return humanoid, root
end

--------------------------------------------------
-- APPLY KNOCKBACK
--------------------------------------------------

function KnockbackService:Apply(
	attacker,
	victim,
	knockbackData,
	blocked
)
	--------------------------------------------------
	-- VALIDATE MODELS
	--------------------------------------------------

	if not isValidModel(attacker)
		or not isValidModel(victim) then
		return false
	end

	if attacker == victim
		or typeof(knockbackData) ~= "table" then
		return false
	end

	local attackerHumanoid, attackerRoot =
		getLivingParts(attacker)

	local victimHumanoid, victimRoot =
		getLivingParts(victim)

	if not attackerHumanoid or not attackerRoot
		or not victimHumanoid or not victimRoot then
		return false
	end

	--------------------------------------------------
	-- VALIDATE KNOCKBACK DATA
	--------------------------------------------------

	local horizontal = knockbackData.Horizontal
	local vertical = knockbackData.Vertical or 0

	if typeof(horizontal) ~= "number"
		or horizontal < 0 then
		return false
	end

	if typeof(vertical) ~= "number"
		or vertical < 0 then
		return false
	end

	--------------------------------------------------
	-- BLOCKING MODIFIER
	--------------------------------------------------

	local multiplier = 1

	if blocked then
		multiplier = BLOCK_MULTIPLIER

		-- Blocking prevents upward launching.
		vertical = 0
	end

	--------------------------------------------------
	-- CALCULATE DIRECTION
	--------------------------------------------------

	local offset =
		victimRoot.Position - attackerRoot.Position

	local direction =
		Vector3.new(offset.X, 0, offset.Z)

	if direction.Magnitude < 0.001 then
		local look =
			attackerRoot.CFrame.LookVector

		direction =
			Vector3.new(look.X, 0, look.Z)
	end

	if direction.Magnitude < 0.001 then
		return false
	end

	direction = direction.Unit

	--------------------------------------------------
	-- CALCULATE VELOCITY
	--------------------------------------------------

	local velocityChange =
		direction * (horizontal * multiplier)
		+ Vector3.yAxis * (vertical * multiplier)

	--------------------------------------------------
	-- DURATION
	--------------------------------------------------

	local duration

	if blocked then
		duration = DURATION_BLOCKED

	elseif vertical > 0 then
		duration = DURATION_LAUNCH

	else
		duration = DURATION_GROUNDED
	end

	--------------------------------------------------
	-- KNOCKBACK WINDOW
	--------------------------------------------------

	local now =
		workspace:GetServerTimeNow()

	local currentUntil =
		victim:GetAttribute("KnockbackUntil") or 0

	victim:SetAttribute(
		"KnockbackUntil",
		math.max(currentUntil, now + duration)
	)

	--------------------------------------------------
	-- PLAYER KNOCKBACK
	--------------------------------------------------

	local victimPlayer =
		Players:GetPlayerFromCharacter(victim)

	if victimPlayer then
		-- Tell the movement verifier about the push first, so the
		-- resulting speed / launch is not mistaken for a hack.
		MovementVerificationService:NotifyImpulse(
			victim,
			velocityChange,
			duration
		)

		-- The owning client controls player knockback.
		KnockbackEvent:FireClient(
			victimPlayer,
			velocityChange,
			duration
		)

		return true
	end

	--------------------------------------------------
	-- NPC NETWORK OWNERSHIP
	--------------------------------------------------

	-- NPC knockback is controlled by the server.
	local canSetOwnership =
		victimRoot:CanSetNetworkOwnership()

	if canSetOwnership then
		local ok, owner = pcall(function()
			return victimRoot:GetNetworkOwner()
		end)

		if not ok then
			warn(
				"[KnockbackService] Failed to read NPC network owner:",
				victim:GetFullName()
			)

			return false
		end

		if owner ~= nil then
			local success, err = pcall(function()
				victimRoot:SetNetworkOwner(nil)
			end)

			if not success then
				warn(
					"[KnockbackService] Failed to set NPC network ownership:",
					err
				)

				return false
			end
		end
	end

	--------------------------------------------------
	-- NPC KNOCKBACK
	--------------------------------------------------

	local success =
		NPCKnockbackController:Apply(
			victim,
			velocityChange,
			duration
		)

	return success
end

return KnockbackService
