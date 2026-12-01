-- CombatHitReceiver.server.lua
-- ServerScriptService.Combat
-- Script

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Players =
	game:GetService("Players")

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local Workspace =
	game:GetService("Workspace")

--------------------------------------------------
-- REMOTES
--------------------------------------------------

local Remotes =
	ReplicatedStorage:WaitForChild("Remotes")

local CombatHitEvent =
	Remotes:WaitForChild("CombatHitEvent")

local CombatAttackEvent =
	Remotes:WaitForChild("CombatAttackEvent")

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local CombatAttackData =
	require(
		Shared:WaitForChild("CombatAttackData")
	)

--------------------------------------------------
-- MODULES
--------------------------------------------------

local Modules =
	script.Parent:WaitForChild("Modules")

local ServerCombatState =
	require(
		Modules:WaitForChild("ServerCombatState")
	)

local PlayerDefenseService =
	require(Modules:WaitForChild("PlayerDefenseService"))

local CombatService =
	require(
		Modules:WaitForChild("CombatService")
	)

local ImpactService =
	require(
		Modules:WaitForChild("ImpactService")
	)

local StunCoordinator =
	require(
		Modules:WaitForChild("StunCoordinator")
	)

--------------------------------------------------
-- CONSTANTS
--------------------------------------------------

local MAX_HIT_DISTANCE = 12

local HIT_WINDOW_TOLERANCE = 0.02

local COMBO_WINDOW_TOLERANCE = 0.02

--------------------------------------------------
-- HELPERS
--------------------------------------------------

local function GetCharacterRoot(character)
	if not character then
		return nil
	end

	return character:FindFirstChild("HumanoidRootPart")
end

--------------------------------------------------
-- SERVER ATTACK STATE
--------------------------------------------------

local function StartServerAttack(
	attackState,
	attackIndex
)
	local attackData =
		CombatAttackData:GetAttack(
			attackIndex
		)

	if not attackData then
		return false
	end

	local now =
		os.clock()

	-- Give this attack a unique version.
	attackState.AttackVersion += 1

	local attackVersion = attackState.AttackVersion
	
	attackState.CurrentState =
		"Attacking"

	attackState.CurrentAction =
		"Attack"

	attackState.AttackIndex =
		attackIndex

	attackState.StartTime =
		now

	attackState.ActiveStart =
		now + attackData.HitStart

	attackState.ActiveEnd =
		now + attackData.HitEnd

	attackState.HitTargets =
		{}

	if attackIndex < 5 then
		attackState.ExpectedNextAttack =
			attackIndex + 1
	else
		attackState.ExpectedNextAttack =
			nil
	end

	-- Automatically end this attack after its recovery time.
	task.delay(attackData.Recover, function()

		-- Ignore callbacks belonging to older attacks.
		if attackState.AttackVersion ~= attackVersion then
			return
		end

		-- Make sure this attack is still the active attack.
		if attackState.AttackIndex ~= attackIndex then
			return
		end

		if attackState.StartTime ~= now then
			return
		end

		-- Recovery expired without a follow-up attack.
		attackState:ResetAttack()

		PlayerDefenseService:OnAttackEnded(
			attackState.Player
		)

	end)

	return true
end

--------------------------------------------------
-- TARGET VALIDATION
--------------------------------------------------

local function ValidateTarget(
	attackerCharacter,
	targetModel
)
	if typeof(targetModel) ~= "Instance" then
		return nil
	end

	if not targetModel:IsA("Model") then
		return nil
	end

	if not targetModel:IsDescendantOf(workspace) then
		return nil
	end

	if targetModel == attackerCharacter then
		return nil
	end

	local targetHumanoid =
		targetModel:FindFirstChildOfClass(
			"Humanoid"
		)

	if not targetHumanoid then
		return nil
	end

	if targetHumanoid.Health <= 0 then
		return nil
	end

	local attackerRoot =
		GetCharacterRoot(
			attackerCharacter
		)

	local targetRoot =
		GetCharacterRoot(
			targetModel
		)

	if not attackerRoot or not targetRoot then
		return nil
	end

	local distance =
		(
			attackerRoot.Position
			- targetRoot.Position
		).Magnitude

	if distance > MAX_HIT_DISTANCE then
		return nil
	end

	return targetHumanoid
end

--------------------------------------------------
-- ATTACK REQUEST
--------------------------------------------------

CombatAttackEvent.OnServerEvent:Connect(
	function(
		player,
		attackIndex
	)
		if typeof(attackIndex) ~= "number" then
			return
		end

		attackIndex =
			math.floor(attackIndex)

		if not CombatAttackData:IsValidAttack(
			attackIndex
			) then
			return
		end

		local character =
			player.Character

		if not character then
			return
		end

		local humanoid =
			character:FindFirstChildOfClass(
				"Humanoid"
			)

		if not humanoid then
			return
		end

		if humanoid.Health <= 0 then
			return
		end

		--------------------------------------------------
		-- STUN RESTRICTION
		--------------------------------------------------

		if ImpactService:IsStunned(character) then
			return
		end

		local attackState =
			ServerCombatState.Get(player)

		if not attackState then
			attackState =
				ServerCombatState.Create(player)
		end

		--------------------------------------------------
		-- NO ACTIVE ATTACK
		--------------------------------------------------

		if not attackState.AttackIndex then
			if attackIndex ~= 1 then
				return
			end

			StartServerAttack(
				attackState,
				1
			)

			return
		end

		--------------------------------------------------
		-- CURRENT ATTACK
		--------------------------------------------------

		local currentAttackData =
			CombatAttackData:GetAttack(
				attackState.AttackIndex
			)

		if not currentAttackData then
			attackState:ResetAttack()
			return
		end

		local now =
			os.clock()

		local elapsed =
			now - attackState.StartTime

		--------------------------------------------------
		-- COMBO EXPIRED
		--------------------------------------------------

		if elapsed >= currentAttackData.Recover then
			attackState:ResetAttack()

			if attackIndex ~= 1 then
				return
			end

			StartServerAttack(
				attackState,
				1
			)

			return
		end

		--------------------------------------------------
		-- CANNOT RESTART CURRENT COMBO
		--------------------------------------------------

		if attackIndex == 1 then
			return
		end

		--------------------------------------------------
		-- EXPECTED NEXT ATTACK
		--------------------------------------------------

		if attackIndex
			~= attackState.ExpectedNextAttack
		then
			return
		end

		--------------------------------------------------
		-- COMBO WINDOW
		--------------------------------------------------

		if not currentAttackData.ComboWindow then
			return
		end

		local comboWindowStart =
			currentAttackData.ComboWindow

		if elapsed <
			(comboWindowStart - COMBO_WINDOW_TOLERANCE)
		then
			return
		end

		--------------------------------------------------
		-- START NEXT ATTACK
		--------------------------------------------------

		StartServerAttack(
			attackState,
			attackIndex
		)
	end
)

--------------------------------------------------
-- HIT REQUEST
--------------------------------------------------

CombatHitEvent.OnServerEvent:Connect(
	function(
		player,
		targetModel
	)
		local character =
			player.Character

		if not character then
			return
		end

		local humanoid =
			character:FindFirstChildOfClass(
				"Humanoid"
			)

		if not humanoid then
			return
		end

		if humanoid.Health <= 0 then
			return
		end

		--------------------------------------------------
		-- STUN RESTRICTION
		--------------------------------------------------

		if ImpactService:IsStunned(character) then
			return
		end

		--------------------------------------------------
		-- TARGET VALIDATION
		--------------------------------------------------

		local targetHumanoid =
			ValidateTarget(
				character,
				targetModel
			)

		if not targetHumanoid then
			return
		end

		local attackState =
			ServerCombatState.Get(player)

		if not attackState then
			return
		end

		if not attackState.AttackIndex then
			return
		end

		if not attackState.StartTime then
			return
		end

		if not attackState.ActiveStart then
			return
		end

		if not attackState.ActiveEnd then
			return
		end

		--------------------------------------------------
		-- ATTACK TIMING
		--------------------------------------------------

		local now =
			os.clock()

		local elapsed =
			now - attackState.StartTime

		local hitStart =
			attackState.ActiveStart
		- attackState.StartTime

		local hitEnd =
			attackState.ActiveEnd
		- attackState.StartTime

		if elapsed <
			(hitStart - HIT_WINDOW_TOLERANCE)
		then
			return
		end

		if elapsed >
			(hitEnd + HIT_WINDOW_TOLERANCE)
		then
			return
		end

		--------------------------------------------------
		-- DUPLICATE HIT PROTECTION
		--------------------------------------------------

		if attackState.HitTargets[targetModel] then
			return
		end

		--------------------------------------------------
		-- AUTHENTICATED ATTACK DATA
		--------------------------------------------------

		local attackData =
			CombatAttackData:GetAttack(
				attackState.AttackIndex
			)

		if not attackData then
			return
		end

		--------------------------------------------------
		-- SHARED HIT RESOLUTION
		--------------------------------------------------

		local result = CombatService:ResolveHit(
			character,
			targetModel,
			attackData,
			attackState.AttackIndex
		)

		-- Blocked and parried hits are consumed too, preventing
		-- the same swing from landing after the defense changes.
		if result.Hit or result.Defense == "Block" or result.Defense == "Parry" then
			attackState.HitTargets[targetModel] = true
		end

		--------------------------------------------------
		-- CONFIRM HIT
		--------------------------------------------------

	end
)

--------------------------------------------------
-- PLAYER CLEANUP
--------------------------------------------------

Players.PlayerRemoving:Connect(
	function(player)
		ServerCombatState.Remove(player)
	end
)