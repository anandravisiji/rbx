-- BlockEnduranceService.lua
-- ServerScriptService.Combat.Modules

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ServerScriptService = game:GetService("ServerScriptService")
local CollectionService = game:GetService("CollectionService")

local Modules = ServerScriptService
	:WaitForChild("Combat")
	:WaitForChild("Modules")

local StunCoordinator = require(
	Modules:WaitForChild("StunCoordinator")
)

local ImpactService = require(
	Modules:WaitForChild("ImpactService")
)

local BlockEnduranceService = {}

--------------------------------------------------
-- CONFIG
--------------------------------------------------

local CONFIG = {
	DefaultMaxEndurance = 50,
	RegenDelay = 1.5,
	RegenPerSecond = 10,

	GuardBreakStun = {
		StunType = "GuardBreak",
		StunPriority = 2,
		StunDuration = 1.2,
	},
}

local trackedModels = {}

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function BlockEnduranceService:Initialize(model, maxEndurance)
	if not model or not model:IsA("Model") then
		return false
	end

	CollectionService:AddTag(model, "BlockEndurance") -- add this

	if model:GetAttribute("MaxBlockEndurance") == nil then
		local maximum = maxEndurance
			or CONFIG.DefaultMaxEndurance

		model:SetAttribute("MaxBlockEndurance", maximum)
	end

	local maximum = model:GetAttribute("MaxBlockEndurance")

	if model:GetAttribute("BlockEndurance") == nil then
		model:SetAttribute("BlockEndurance", maximum)
	end

	if not trackedModels[model] then
		trackedModels[model] = {
			WasBlocking = model:GetAttribute("IsBlocking") == true,
			RegenAt = Workspace:GetServerTimeNow()
				+ CONFIG.RegenDelay,
		}
	end

	return true
end

--------------------------------------------------
-- CONSUME ENDURANCE
--------------------------------------------------

function BlockEnduranceService:Consume(model, amount)
	if not self:Initialize(model) then
		return {
			Success = false,
			Reason = "InvalidModel",
		}
	end

	if typeof(amount) ~= "number"
		or amount <= 0
		or amount ~= amount
		or amount == math.huge
	then
		return {
			Success = false,
			Reason = "InvalidAmount",
		}
	end

	local endurance = model:GetAttribute("BlockEndurance") or 0
	local maximum = model:GetAttribute("MaxBlockEndurance")
		or CONFIG.DefaultMaxEndurance

	local remaining = math.max(0, endurance - amount)

	model:SetAttribute("BlockEndurance", remaining)

	if remaining > 0 then
		return {
			Success = true,
			GuardBreak = false,
			Remaining = remaining,
		}
	end

	--------------------------------------------------
	-- GUARD BREAK
	--------------------------------------------------

	model:SetAttribute("IsBlocking", false)
	model:SetAttribute("BlockUntil", 0)
	model:SetAttribute("IsParrying", false)
	model:SetAttribute("ParryUntil", 0)

	local state = trackedModels[model]

	if state then
		state.WasBlocking = false
		state.RegenAt = Workspace:GetServerTimeNow()
			+ CONFIG.RegenDelay
	end

	local stunResult = StunCoordinator:ApplyStun(
		model,
		CONFIG.GuardBreakStun
	)

	return {
		Success = true,
		GuardBreak = true,
		Remaining = 0,
		Stun = stunResult,
	}
end

--------------------------------------------------
-- REGENERATION
--------------------------------------------------

RunService.Heartbeat:Connect(function(deltaTime)
	local now = Workspace:GetServerTimeNow()

	for model, state in pairs(trackedModels) do
		if not model.Parent then
			trackedModels[model] = nil
			continue
		end

		local isBlocking =
			model:GetAttribute("IsBlocking") == true

		-- Begin recovery delay when blocking ends.
		if state.WasBlocking and not isBlocking then
			state.RegenAt = now + CONFIG.RegenDelay
		end

		state.WasBlocking = isBlocking

		if isBlocking then
			continue
		end

		-- Stun prevents recovery and restarts the delay.
		if ImpactService:IsStunned(model) then
			state.RegenAt = now + CONFIG.RegenDelay
			continue
		end

		if now < state.RegenAt then
			continue
		end

		local maximum =
			model:GetAttribute("MaxBlockEndurance")
			or CONFIG.DefaultMaxEndurance

		local current =
			model:GetAttribute("BlockEndurance") or 0

		if current < maximum then
			local updated = math.min(
				maximum,
				current + CONFIG.RegenPerSecond * deltaTime
			)

			model:SetAttribute("BlockEndurance", updated)
		end
	end
end)

return BlockEnduranceService