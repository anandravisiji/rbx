-- MovementCorrectionController.luau
-- StarterCharacterScripts.CharacterController
-- ModuleScript
--
-- Receives "the server rolled you back" from MovementVerificationService.
--
-- The server has already moved the character. This makes the local
-- simulation agree: it cancels the dash and sprint that were in progress
-- (otherwise the dash LinearVelocity would keep pushing the player away
-- from the corrected position) and snaps the root part too.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Protocol = require(
	ReplicatedStorage
		:WaitForChild("Shared")
		:WaitForChild("MovementVerificationProtocol")
)

local correctionEvent = ReplicatedStorage
	:WaitForChild("Remotes")
	:WaitForChild(Protocol.CorrectionRemoteName)

local MovementCorrectionController = {}
MovementCorrectionController.__index = MovementCorrectionController

function MovementCorrectionController.new(characterState, movementController)
	assert(characterState, "MovementCorrectionController requires CharacterState")
	assert(movementController, "MovementCorrectionController requires MovementController")

	local self = setmetatable({}, MovementCorrectionController)

	self.CharacterState = characterState
	self.MovementController = movementController
	self.Destroyed = false

	self.Connection = correctionEvent.OnClientEvent:Connect(function(target, reason)
		self:Apply(target, reason)
	end)

	return self
end

function MovementCorrectionController:Apply(target, reason)
	if self.Destroyed then
		return
	end

	if typeof(target) ~= "CFrame" then
		return
	end

	local root = self.CharacterState:GetRootPart()

	if not root or not root.Parent then
		return
	end

	local movement = self.MovementController

	local dash = movement:GetDashController()
	if dash then
		dash:Cancel()
	end

	local sprint = movement:GetSprintController()
	if sprint then
		sprint:Reset()
	end

	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.CFrame = target

	warn("[MovementCorrection] corrected by server:", reason)
end

function MovementCorrectionController:Destroy()
	if self.Destroyed then
		return
	end

	self.Destroyed = true

	if self.Connection then
		self.Connection:Disconnect()
		self.Connection = nil
	end

	self.CharacterState = nil
	self.MovementController = nil
end

return MovementCorrectionController
