--DamageHandler (ServerScriptService.Combat) - ServerScript

--------------------------------------------------
-- Services
--------------------------------------------------

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

--------------------------------------------------
-- Remotes
--------------------------------------------------

local DamageEvent =
	ReplicatedStorage
	.Remotes
	.Combat
	.Damage

--------------------------------------------------
-- Modules
--------------------------------------------------

local DamageService = require(
	ServerScriptService
		.Combat
		.Modules
		.DamageService
)

--------------------------------------------------
-- Remote Listener
--------------------------------------------------

DamageEvent.OnServerEvent:Connect(function(player, attackData)

	DamageService:ProcessHit(
		player,
		attackData
	)

end)