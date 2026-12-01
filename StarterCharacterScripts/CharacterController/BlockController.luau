-- BlockController.lua
-- StarterCharacterScripts.CharacterController
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

--------------------------------------------------
-- REMOTES
--------------------------------------------------

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local PlayerDefenseEvent =
	Remotes:WaitForChild("PlayerDefenseEvent")

local PlayerDefenseFeedbackEvent =
	Remotes:WaitForChild("PlayerDefenseFeedbackEvent")

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared = ReplicatedStorage:WaitForChild("Shared")

local CombatEnums =
	require(Shared:WaitForChild("CombatEnums"))

local CombatConfig =
	require(Shared:WaitForChild("CombatConfig"))

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local BlockController = {}
BlockController.__index = BlockController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function BlockController.new(
	characterState,
	combatStateMachine,
	inputController,
	animationController
)
	assert(characterState, "BlockController requires CharacterState")
	assert(combatStateMachine, "BlockController requires CombatStateMachine")
	assert(inputController, "BlockController requires InputController")
	assert(animationController, "BlockController requires AnimationController")

	local self = setmetatable({}, BlockController)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState = characterState
	self.CombatStateMachine = combatStateMachine
	self.InputController = inputController
	self.AnimationController = animationController

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.Blocking = false
	self.Parrying = false
	self.BlockPending = false

	--------------------------------------------------
	-- PARRY
	--------------------------------------------------

	self.ParryDuration = CombatConfig.Timing.ParryWindow
	self.ParryVersion = 0

	--------------------------------------------------
	-- REQUEST TRACKING
	--------------------------------------------------

	self.BlockRequestVersion = 0
	self.ActiveBlockRequestVersion = nil

	--------------------------------------------------
	-- CALLBACKS
	--------------------------------------------------

	self.OnBlockEnded = nil

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Initialized = false
	self.Destroyed = false
	self.FeedbackConnection = nil

	return self
end

--------------------------------------------------
-- SET BLOCK ENDED CALLBACK
--------------------------------------------------

function BlockController:SetBlockEndedCallback(callback)
	if self.Destroyed then
		return false
	end

	if callback ~= nil and typeof(callback) ~= "function" then
		return false
	end

	self.OnBlockEnded = callback
	return true
end

--------------------------------------------------
-- CAN DEFEND
--------------------------------------------------

function BlockController:CanDefend()
	if self.Destroyed then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	local state = self.CombatStateMachine:GetState()

	if state == CombatEnums.State.Stunned
		or state == CombatEnums.State.Attacking then
		return false
	end

	return true
end

--------------------------------------------------
-- GET BLOCK ANIMATION INDEX
--------------------------------------------------

function BlockController:GetBlockAnimationIndex()
	if self.Destroyed then
		return nil
	end

	return self.CharacterState:IsMoving() and "Moving" or "Idle"
end

--------------------------------------------------
-- PLAY BLOCK ANIMATION
--------------------------------------------------

function BlockController:PlayBlockAnimation()
	if self.Destroyed
		or not self.AnimationController
		or not self.Blocking
		or self.Parrying then
		return false
	end

	local index = self:GetBlockAnimationIndex()

	if not index then
		return false
	end

	if self.AnimationController.GetCurrentCombatName
		and self.AnimationController.GetCurrentCombatIndex then

		local currentName =
			self.AnimationController:GetCurrentCombatName()

		local currentIndex =
			self.AnimationController:GetCurrentCombatIndex()

		if currentName == "Block" and currentIndex == index then
			return true
		end
	end

	local track =
		self.AnimationController:PlayCombatAnimation(
			"Block",
			index,
			{
				FadeTime = 0.05,
				Speed = 1,
				Weight = 1,
			}
		)

	return track ~= nil
end

--------------------------------------------------
-- STOP BLOCK ANIMATION
--------------------------------------------------

function BlockController:StopBlockAnimation()
	if self.Destroyed or not self.AnimationController then
		return false
	end

	if self.AnimationController.StopCombatAnimation then
		self.AnimationController:StopCombatAnimation(0.05)
		return true
	end

	return false
end

--------------------------------------------------
-- UPDATE BLOCK ANIMATION
--------------------------------------------------

function BlockController:UpdateBlockAnimation()
	if self.Destroyed or not self.Blocking or self.Parrying then
		return
	end

	self:PlayBlockAnimation()
end

--------------------------------------------------
-- START BLOCK
--------------------------------------------------

function BlockController:StartBlock()
	if self.Destroyed or self.Blocking then
		return false
	end

	if not self:CanDefend() then
		return false
	end

	local success =
		self.CombatStateMachine:TryTransition(
			CombatEnums.State.Blocking
		)

	if not success then
		return false
	end

	self.Blocking = true
	self.BlockPending = true

	self.BlockRequestVersion += 1
	self.ActiveBlockRequestVersion = self.BlockRequestVersion

	-- The server decides when blocking and parrying become active.
	PlayerDefenseEvent:FireServer("BlockStart")

	-- Do not start the local parry timer yet.
	-- The server may respond Pending while an attack finishes.
	self:PlayBlockAnimation()

	return true
end

--------------------------------------------------
-- END BLOCK
--------------------------------------------------

function BlockController:EndBlock()
	if self.Destroyed or not self.Blocking then
		return
	end

	self.Blocking = false
	self.BlockPending = false

	self.ActiveBlockRequestVersion = nil
	self.BlockRequestVersion += 1

	PlayerDefenseEvent:FireServer("BlockEnd")

	self:EndParry()
	self:StopBlockAnimation()

	local state = self.CombatStateMachine:GetState()

	if state == CombatEnums.State.Blocking then
		self.CombatStateMachine:TryTransition(
			CombatEnums.State.Idle
		)
	elseif state == CombatEnums.State.Parrying then
		self.CombatStateMachine:TryTransition(
			CombatEnums.State.Idle
		)
	end

	if self.OnBlockEnded then
		self.OnBlockEnded()
	end
end

--------------------------------------------------
-- START PARRY
--------------------------------------------------


function BlockController:StartParry()
	if self.Destroyed
		or not self.Blocking
		or self.Parrying then
		return false
	end

	local success =
		self.CombatStateMachine:TryTransition(
			CombatEnums.State.Parrying
		)

	if not success then
		return false
	end

	self.ParryVersion += 1
	local version = self.ParryVersion

	self.Parrying = true

	local track =
		self.AnimationController:PlayCombatAnimation(
			"Parry",
			"Default",
			{
				FadeTime = 0.05,
				Speed = 1,
				Weight = 1,
			}
		)

	if not track then
		self:EndParry()
		return false
	end

	local stoppedConnection
	stoppedConnection = track.Stopped:Connect(function()
		stoppedConnection:Disconnect()

		if self.Destroyed
			or version ~= self.ParryVersion then
			return
		end

		self:EndParry()
	end)

	return true
end

--------------------------------------------------
-- END PARRY
--------------------------------------------------

function BlockController:EndParry()
	if self.Destroyed or not self.Parrying then
		return
	end

	self.ParryVersion += 1
	self.Parrying = false

	local state = self.CombatStateMachine:GetState()

	if state == CombatEnums.State.Parrying then
		if self.Blocking then
			self.CombatStateMachine:TryTransition(
				CombatEnums.State.Blocking
			)

			self:PlayBlockAnimation()
		else
			self.CombatStateMachine:TryTransition(
				CombatEnums.State.Idle
			)

			self:StopBlockAnimation()
		end
	end
end

--------------------------------------------------
-- SERVER FEEDBACK
--------------------------------------------------

function BlockController:HandleDefenseFeedback(status, parryUntil)
	if self.Destroyed then
		return
	end

	-- Ignore responses for a block that is no longer held.
	if not self.Blocking then
		return
	end

	if status == "Pending" then
		self.BlockPending = true
		return
	end

	if status == "Accepted" then
		self.BlockPending = false

		-- The server opened the parry window.
		-- Keep playing the regular block animation.
		self:PlayBlockAnimation()

		return
	end

	if status == "Parried" then
		self:StartParry()
		return
	end

	if status == "Rejected" then
		self.BlockPending = false

		-- A rejected request must not leave the client blocking.
		self:EndBlock()
	end
end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function BlockController:Update()
	if self.Destroyed then
		return
	end

	if not self.CharacterState:IsAlive() then
		if self.Blocking then
			self:EndBlock()
		end

		return
	end

	local blockHeld = self.InputController:IsBlockHeld()

	if blockHeld then
		if not self.Blocking then
			self:StartBlock()
		end
	elseif self.Blocking then
		self:EndBlock()
	end

	if self.Blocking and not self.Parrying then
		self:UpdateBlockAnimation()
	end
end

--------------------------------------------------
-- IS BLOCKING
--------------------------------------------------

function BlockController:IsBlocking()
	return not self.Destroyed and self.Blocking
end

--------------------------------------------------
-- IS PARRYING
--------------------------------------------------

function BlockController:IsParrying()
	return not self.Destroyed and self.Parrying
end

--------------------------------------------------
-- GET PARRY DURATION
--------------------------------------------------

function BlockController:GetParryDuration()
	if self.Destroyed then
		return 0
	end

	return self.ParryDuration
end

--------------------------------------------------
-- SET PARRY DURATION
--------------------------------------------------

function BlockController:SetParryDuration(duration)
	if self.Destroyed or typeof(duration) ~= "number" then
		return false
	end

	if duration < 0 then
		return false
	end

	-- Keep this controller aligned with the shared server setting.
	if duration ~= CombatConfig.Timing.ParryWindow then
		return false
	end

	self.ParryDuration = duration
	return true
end

--------------------------------------------------
-- CANCEL
--------------------------------------------------

function BlockController:Cancel()
	if self.Destroyed then
		return false
	end

	if self.Blocking or self.BlockPending or self.Parrying then
		PlayerDefenseEvent:FireServer("BlockEnd")
	end

	self.BlockRequestVersion += 1
	self.ActiveBlockRequestVersion = nil
	self.BlockPending = false

	self.ParryVersion += 1
	self.Blocking = false
	self.Parrying = false

	self:StopBlockAnimation()

	local state = self.CombatStateMachine:GetState()

	if state == CombatEnums.State.Blocking
		or state == CombatEnums.State.Parrying then
		self.CombatStateMachine:ForceState(
			CombatEnums.State.Idle
		)
	end

	return true
end

--------------------------------------------------
-- RESET
--------------------------------------------------

function BlockController:Reset()
	if self.Destroyed then
		return false
	end

	self:Cancel()
	return true
end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function BlockController:Initialize()
	if self.Destroyed or self.Initialized then
		return false
	end

	self.Blocking = false
	self.Parrying = false
	self.BlockPending = false
	self.ParryVersion = 0
	self.BlockRequestVersion = 0
	self.ActiveBlockRequestVersion = nil

	self.FeedbackConnection =
		PlayerDefenseFeedbackEvent.OnClientEvent:Connect(
			function(status, parryUntil)
				self:HandleDefenseFeedback(status, parryUntil)
			end
		)

	self.Initialized = true
	return true
end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function BlockController:Destroy()
	if self.Destroyed then
		return
	end

	self:Cancel()

	if self.FeedbackConnection then
		self.FeedbackConnection:Disconnect()
		self.FeedbackConnection = nil
	end

	self.OnBlockEnded = nil

	self.CharacterState = nil
	self.CombatStateMachine = nil
	self.InputController = nil
	self.AnimationController = nil

	self.Initialized = false
	self.Destroyed = true
end

return BlockController