
-- StaminaInit.server.lua
-- ServerScriptService.Stamina
-- Script

local ServerScriptService = game:GetService("ServerScriptService")

local StaminaService = require(
	ServerScriptService
		:WaitForChild("Stamina")
		:WaitForChild("Modules")
		:WaitForChild("StaminaService")
)

StaminaService:Start()
