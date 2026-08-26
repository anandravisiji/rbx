--DamageService.lua (ServerScriptService.Combat.Modules) - Module

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local ServerScriptService =
	game:GetService("ServerScriptService")

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local CombatConfig =
	require(
		Shared:WaitForChild("CombatConfig")
	)

local StunService =
	require(
		ServerScriptService
		.Combat
		.Modules
		.StunService
	)

local BlockService =
	require(
		ServerScriptService
		.Combat
		.Modules
		.BlockService
	)

local DamageService = {}

--------------------------------------------------
-- Process Hit
--------------------------------------------------

function DamageService:ProcessHit(attacker, attackData)

	--------------------------------------------------
	-- Validate Packet
	--------------------------------------------------

	if typeof(attackData) ~= "table" then
		return
	end

	local target = attackData.Target

	if typeof(target) ~= "Instance" then
		return
	end

	if not target:IsA("Humanoid") then
		return
	end

	--------------------------------------------------
	-- Validate Characters
	--------------------------------------------------

	local attackerCharacter = attacker.Character

	if not attackerCharacter then
		return
	end

	local attackerRoot =
		attackerCharacter:FindFirstChild("HumanoidRootPart")

	local targetCharacter = target.Parent

	if not targetCharacter then
		return
	end

	local targetRoot =
		targetCharacter:FindFirstChild("HumanoidRootPart")

	if not attackerRoot or not targetRoot then
		return
	end

	--------------------------------------------------
	-- Ignore Self
	--------------------------------------------------

	if targetCharacter == attackerCharacter then
		return
	end

	--------------------------------------------------
	-- Ignore Dead
	--------------------------------------------------

	if target.Health <= 0 then
		return
	end

	--------------------------------------------------
	-- Distance Check
	--------------------------------------------------

	local distance =
		(attackerRoot.Position - targetRoot.Position).Magnitude

	if distance > 12 then
		return
	end

	--------------------------------------------------
	-- Block
	--------------------------------------------------

	if BlockService:IsBlocking(targetCharacter) then

		return

	end

	--------------------------------------------------
	-- Apply Damage
	--------------------------------------------------

	local damage =
		CombatConfig.Attack.Damage

	target:TakeDamage(damage)

	--------------------------------------------------
	-- Apply Stun
	--------------------------------------------------

	if CombatConfig.Stun.Enabled then

		StunService:ApplyStun(
			targetCharacter,
			CombatConfig.Stun.Duration
		)

	end

end

return DamageService