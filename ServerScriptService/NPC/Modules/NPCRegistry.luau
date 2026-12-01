
-- NPCRegistry.lua
-- ServerScriptService.NPC.Modules
-- ModuleScript

local NPCRegistry = {}

local AnimationControllers = {}

--------------------------------------------------
-- REGISTER
--------------------------------------------------

function NPCRegistry:Register(npcModel, animationController)
	if not npcModel or not npcModel:IsA("Model") then
		return false
	end

	if not animationController then
		return false
	end

	AnimationControllers[npcModel] = animationController

	return true
end

--------------------------------------------------
-- GET ANIMATION CONTROLLER
--------------------------------------------------

function NPCRegistry:GetAnimationController(npcModel)
	return AnimationControllers[npcModel]
end

--------------------------------------------------
-- UNREGISTER
--------------------------------------------------

function NPCRegistry:Unregister(npcModel)
	AnimationControllers[npcModel] = nil
end

return NPCRegistry
