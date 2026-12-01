-- MovementVFXInit.server.lua
-- ServerScriptService.VFX
-- Script

local ServerScriptService = game:GetService("ServerScriptService")

local MovementVFXService = require(
	ServerScriptService
		:WaitForChild("VFX")
		:WaitForChild("Modules")
		:WaitForChild("MovementVFXService")
)

MovementVFXService:Start()
