-- CombatService.luau
-- ServerScriptService.Combat.Modules
-- Shared hit resolution. Callers remain responsible for validating attack timing
-- and hitbox/target eligibility before invoking ResolveHit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PlayerDefenseFeedbackEvent =
	Remotes:WaitForChild("PlayerDefenseFeedbackEvent")

local HitReactionEvent = Remotes:WaitForChild("HitReactionEvent")
local Modules = ServerScriptService:WaitForChild("Combat"):WaitForChild("Modules")

local DamageService = require(Modules:WaitForChild("DamageService"))
local StunCoordinator = require(Modules:WaitForChild("StunCoordinator"))
local KnockbackService = require(
	Modules:WaitForChild("KnockbackService")
)
local BlockEnduranceService = require(
	Modules:WaitForChild("BlockEnduranceService")
)
local DefenseService = require(Modules:WaitForChild("DefenseService"))
local NPCRegistry = require(
	ServerScriptService
		:WaitForChild("NPC")
		:WaitForChild("Modules")
		:WaitForChild("NPCRegistry")
)
local VFXService = require(
	ServerScriptService
		:WaitForChild("VFX")
		:WaitForChild("Modules")
		:WaitForChild("VFXService")
)
local CombatService = {}

local PARRY_IMPACT = {
	StunType = "Parried",
	StunPriority = 2,
	StunDuration = 2,
}

function CombatService:ResolveHit(attacker, victim, attackData, attackIndex)
	if typeof(attacker) ~= "Instance" or not attacker:IsA("Model") then
		return { Hit = false, Reason = "InvalidAttacker" }
	end
	if typeof(victim) ~= "Instance" or not victim:IsA("Model") then
		return { Hit = false, Reason = "InvalidVictim" }
	end
	if attacker == victim then
		return { Hit = false, Reason = "SelfHit" }
	end
	if typeof(attackData) ~= "table" then
		return { Hit = false, Reason = "InvalidAttackData" }
	end

	local victimHumanoid = victim:FindFirstChildOfClass("Humanoid")
	local attackerHumanoid = attacker:FindFirstChildOfClass("Humanoid")
	if not victimHumanoid or victimHumanoid.Health <= 0 then
		return { Hit = false, Reason = "DeadVictim" }
	end
	if not attackerHumanoid or attackerHumanoid.Health <= 0 then
		return { Hit = false, Reason = "DeadAttacker" }
	end

	local defense = DefenseService:Check(victim, attacker)

	if defense == "Parry" then
		local victimPlayer =
			Players:GetPlayerFromCharacter(victim)

		if victimPlayer then
			PlayerDefenseFeedbackEvent:FireClient(
				victimPlayer,
				"Parried"
			)
		else
			local npcAnimationController =
				NPCRegistry:GetAnimationController(victim)

			if npcAnimationController then
				local played =
					npcAnimationController:PlayParry()
			end
		end

		local root = victim:FindFirstChild("HumanoidRootPart")

		if root then
			VFXService:Emit("Parry", root.Position)
		end
		VFXService:HighlightCharacter(victim, "ParryHighlight")

		local parryResult =
			StunCoordinator:ApplyStun(
				attacker,
				PARRY_IMPACT
			)

		local attackerPlayer =
			Players:GetPlayerFromCharacter(attacker)

		return {
			Hit = false,
			Defense = "Parry",
			Impact = parryResult,
		}
	elseif defense == "Block" then
		local guardDamage = attackData.GuardDamage
			or attackData.Damage

		local enduranceResult = BlockEnduranceService:Consume(
			victim,
			guardDamage
		)

		if not enduranceResult.Success then
			return {
				Hit = false,
				Reason = "BlockEnduranceFailed",
			}
		end

		local root = victim:FindFirstChild("HumanoidRootPart")
		local guardBreak = enduranceResult.GuardBreak == true

		if root then
			VFXService:Emit(
				guardBreak and "BlockBreak" or "Block",
				root.Position
			)
		end

		VFXService:HighlightCharacter(
			victim,
			guardBreak and "BlockBreakHighlight" or "BlockHighlight"
		)
		
		if attackData.Knockback then
			KnockbackService:Apply(
				attacker,
				victim,
				attackData.Knockback,
				true
			)
		end

		return {
			Hit = false,
			Defense = guardBreak and "GuardBreak" or "Block",
			EnduranceRemaining = enduranceResult.Remaining,
			Impact = enduranceResult.Stun,
		}
	end

	if not DamageService:ApplyDamage(victimHumanoid, attackData.Damage) then
		return { Hit = false, Reason = "DamageRejected" }
	end

	local hitPart =
		victim:FindFirstChild("HumanoidRootPart")
		or victim:FindFirstChild("UpperTorso")
		or victim:FindFirstChild("Torso")

	if hitPart and hitPart:IsA("BasePart") then
		VFXService:Emit("Hit", hitPart.Position)
	end
	
	VFXService:HighlightHit(victim)
	-- Physical knockback is independent of stun acceptance.

	-- Apply stun first so its movement restrictions are established
	-- before physical knockback is applied.
	local impactResult = nil

	if attackData.Impact then
		impactResult = StunCoordinator:ApplyStun(
			victim,
			attackData.Impact
		)
	end

	-- Apply knockback after stun processing.
	-- Knockback still applies even if the incoming stun is rejected.
	local knockbackData = attackData.Knockback

	if knockbackData then
		KnockbackService:Apply(
			attacker,
			victim,
			knockbackData,
			false
		)
	end

	local victimPlayer =
		Players:GetPlayerFromCharacter(victim)

	-- Choose one of the six hit reactions for this successful hit.
	local hitIndex = math.random(1, 6)

	local hitInfo = {
		Attacker = attacker,
		AttackIndex = attackIndex,
	}

	if victimPlayer then
		-- Send the numeric hit-reaction index to the player.
		HitReactionEvent:FireClient(
			victimPlayer,
			hitIndex,
			hitInfo
		)
	else
		-- Play the matching hit reaction on a registered NPC.
		local npcAnimationController =
			NPCRegistry:GetAnimationController(victim)

		if npcAnimationController then
			npcAnimationController:PlayHitReaction(
				hitIndex,
				hitInfo
			)
		end
	end


	return {
		Hit = true,
		Damage = attackData.Damage,
		Impact = impactResult,
	}
end

return CombatService
