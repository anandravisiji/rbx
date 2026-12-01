-- MovementVerificationInit.server.lua
-- ServerScriptService.Movement
-- Script

local ServerScriptService = game:GetService("ServerScriptService")

local MovementVerificationService = require(
	ServerScriptService
		:WaitForChild("Movement")
		:WaitForChild("Modules")
		:WaitForChild("MovementVerificationService")
)

MovementVerificationService:Start()
