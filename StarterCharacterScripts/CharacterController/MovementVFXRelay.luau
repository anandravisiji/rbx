-- MovementVFXRelay.luau
-- StarterCharacterScripts.CharacterController
-- ModuleScript
--
-- Tells the server "I just dashed / landed" so it can validate
-- and show the effect to other players. The local player's own
-- effects still play immediately through the existing controllers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Protocol = require(
	ReplicatedStorage
		:WaitForChild("Shared")
		:WaitForChild("MovementVFXProtocol")
)

local event = ReplicatedStorage
	:WaitForChild("Remotes")
	:WaitForChild(Protocol.RemoteName)

local Action = Protocol.Action

local MovementVFXRelay = {}

local function send(action, payload)
	if Protocol.Debug then
		print("[MovementVFX][CLIENT-SEND]", action, payload)
	end

	event:FireServer(action, payload)
end

function MovementVFXRelay.DashStart(direction)
	send(Action.DashStart, direction)
end

function MovementVFXRelay.DashEnd()
	send(Action.DashEnd)
end

function MovementVFXRelay.Land()
	send(Action.Land)
end

function MovementVFXRelay.JumpHoldStart()
	send(Action.JumpHoldStart)
end

function MovementVFXRelay.JumpHoldCancel()
	send(Action.JumpHoldCancel)
end

function MovementVFXRelay.JumpTakeoff(chargeAlpha)
	send(Action.JumpTakeoff, chargeAlpha)
end

return MovementVFXRelay
