
-- AttackVFXReceiver.server.lua
-- ServerScriptService.VFX
-- Script

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

--------------------------------------------------
-- REMOTES
--------------------------------------------------

local Remotes =
	ReplicatedStorage:WaitForChild("Remotes")

local AttackVFXEvent =
	Remotes:WaitForChild("AttackVFXEvent")

--------------------------------------------------
-- MODULES
--------------------------------------------------

local VFXModules =
	script.Parent:WaitForChild("Modules")

local AttackVFXService =
	require(VFXModules:WaitForChild("AttackVFXService"))

local CombatModules =
	game:GetService("ServerScriptService")
	:WaitForChild("Combat")
	:WaitForChild("Modules")

local ServerCombatState =
	require(CombatModules:WaitForChild("ServerCombatState"))

--------------------------------------------------
-- CONFIGURATION
--------------------------------------------------

local ATTACK_TIME_TOLERANCE = 0.15
local SHOCKWAVE_TIME_TOLERANCE = 0.25

local REQUEST_INTERVAL = 1 / 60

local VALID_ACTIONS = {
	StartTrails = true,
	StopTrails = true,
	Attack = true,
	Shockwave = true,
	Cleanup = true,
}

--------------------------------------------------
-- PLAYER VFX SESSIONS
--------------------------------------------------

local Sessions = {}

local function GetSession(player, character)

	local session = Sessions[player]

	if not session or session.Character ~= character then

		session = {
			Character = character,

			TrailsActive = false,
			CleanedUp = true,

			LastRequest = 0,

			LastAttackVersion = nil,
			LastShockwaveVersion = nil,
		}

		Sessions[player] = session
	end

	return session
end

--------------------------------------------------
-- CHARACTER VALIDATION
--------------------------------------------------

local function GetValidCharacter(player)

	local character = player.Character

	if not character then
		return nil
	end

	if not character:IsDescendantOf(workspace) then
		return nil
	end

	local humanoid =
		character:FindFirstChildOfClass("Humanoid")

	if not humanoid or humanoid.Health <= 0 then
		return nil
	end

	return character
end

--------------------------------------------------
-- ATTACK STATE VALIDATION
--------------------------------------------------

local function GetActiveAttack(player, attackIndex)

	local state = ServerCombatState.Get(player)

	if not state then
		return nil
	end

	if state.CurrentState ~= "Attacking" then
		return nil
	end

	if state.AttackIndex ~= attackIndex then
		return nil
	end

	if not state.StartTime
		or not state.ActiveStart
		or not state.ActiveEnd then
		return nil
	end

	return state
end

--------------------------------------------------
-- ATTACK EFFECT VALIDATION
--------------------------------------------------

local function ValidateAttackEffect(player, attackIndex)

	if typeof(attackIndex) ~= "number"
		or attackIndex ~= attackIndex
		or attackIndex % 1 ~= 0
		or attackIndex < 1
		or attackIndex > 5 then
		return nil
	end

	local state =
		GetActiveAttack(player, attackIndex)

	if not state then
		return nil
	end

	local now = os.clock()

	if now < state.ActiveStart - ATTACK_TIME_TOLERANCE then
		return nil
	end

	if now > state.ActiveEnd + ATTACK_TIME_TOLERANCE then
		return nil
	end

	return state
end

--------------------------------------------------
-- SHOCKWAVE VALIDATION
--------------------------------------------------

local function ValidateShockwave(player, attackIndex)

	if typeof(attackIndex) ~= "number"
		or attackIndex ~= attackIndex
		or attackIndex % 1 ~= 0
		or attackIndex < 1
		or attackIndex > 5 then
		return nil
	end

	local state =
		GetActiveAttack(player, attackIndex)

	if not state then
		return nil
	end

	local now = os.clock()

	if now < state.ActiveEnd - ATTACK_TIME_TOLERANCE then
		return nil
	end

	if now > state.ActiveEnd + SHOCKWAVE_TIME_TOLERANCE then
		return nil
	end

	return state
end

--------------------------------------------------
-- REQUEST HANDLER
--------------------------------------------------

AttackVFXEvent.OnServerEvent:Connect(function(
	player,
	action,
	attackIndex
)

	--------------------------------------------------
	-- ACTION VALIDATION
	--------------------------------------------------

	if typeof(action) ~= "string"
		or not VALID_ACTIONS[action] then
		return
	end

	--------------------------------------------------
	-- CHARACTER VALIDATION
	--------------------------------------------------

	local character =
		GetValidCharacter(player)

	if not character then
		return
	end

	local session =
		GetSession(player, character)

	--------------------------------------------------
	-- REQUEST RATE LIMIT
	--------------------------------------------------

	local now = os.clock()

	if action ~= "Cleanup" then

		if now - session.LastRequest < REQUEST_INTERVAL then
			return
		end

		session.LastRequest = now

	end

	--------------------------------------------------
	-- START TRAILS
	--------------------------------------------------

	if action == "StartTrails" then

		if session.TrailsActive then
			return
		end

		session.TrailsActive = true
		session.CleanedUp = false

		AttackVFXService:PlayerVFX(
			player,
			"StartTrails"
		)

		return
	end

	--------------------------------------------------
	-- STOP TRAILS
	--------------------------------------------------

	if action == "StopTrails" then

		if not session.TrailsActive then
			return
		end

		session.TrailsActive = false

		AttackVFXService:PlayerVFX(
			player,
			"StopTrails"
		)

		return
	end

	--------------------------------------------------
	-- CLEANUP
	--------------------------------------------------

	if action == "Cleanup" then

		if session.CleanedUp then
			return
		end

		session.TrailsActive = false
		session.CleanedUp = true

		AttackVFXService:PlayerVFX(
			player,
			"Cleanup"
		)

		return
	end

	--------------------------------------------------
	-- ATTACK EFFECT
	--------------------------------------------------

	if action == "Attack" then

		local state =
			ValidateAttackEffect(
				player,
				attackIndex
			)

		if not state then
			return
		end

		-- One attack effect per server attack version.
		if session.LastAttackVersion == state.AttackVersion then
			return
		end

		session.LastAttackVersion =
			state.AttackVersion

		AttackVFXService:PlayerVFX(
			player,
			"Attack",
			attackIndex
		)

		return
	end

	--------------------------------------------------
	-- SHOCKWAVE
	--------------------------------------------------

	if action == "Shockwave" then

		local state =
			ValidateShockwave(
				player,
				attackIndex
			)

		if not state then
			return
		end

		-- One shockwave per server attack version.
		if session.LastShockwaveVersion == state.AttackVersion then
			return
		end

		session.LastShockwaveVersion =
			state.AttackVersion

		AttackVFXService:PlayerVFX(
			player,
			"Shockwave",
			attackIndex
		)

	end

end)

--------------------------------------------------
-- PLAYER CONNECTIONS
--------------------------------------------------

local CharacterRemovingConnections = {}

local function SetupPlayer(player)

	CharacterRemovingConnections[player] =
		player.CharacterRemoving:Connect(
			function(character)

				AttackVFXService:CleanupPlayerCharacter(
					player,
					character
				)

			end
		)

end

for _, player in ipairs(Players:GetPlayers()) do
	SetupPlayer(player)
end

Players.PlayerAdded:Connect(SetupPlayer)

Players.PlayerRemoving:Connect(function(player)

	local connection =
		CharacterRemovingConnections[player]

	if connection then
		connection:Disconnect()
		CharacterRemovingConnections[player] = nil
	end

	Sessions[player] = nil

end)
