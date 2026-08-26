-- StunController.lua
-- StarterCharacterScripts.SharedCharacter
-- Module
local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatEnums = require(
	Shared:WaitForChild("CombatEnums")
)
local Remotes =
	ReplicatedStorage:WaitForChild("Remotes")

local Combat =
	Remotes:WaitForChild("Combat")

local StunEvent =
	Combat:WaitForChild("StunEvent")
--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local StunController = {}
StunController.__index = StunController

--------------------------------------------------
-- Constructor
--------------------------------------------------

function StunController.new(
	characterState,
	inputController,
	attackController
)

	local self =
		setmetatable({}, StunController)

	self.CharacterState =
		characterState

	self.Input =
		inputController

	self.Attack =
		attackController

	self.Stunned =
		false

	--------------------------------------------------
	-- Connections
	--------------------------------------------------

	self.AttributeConnection = nil

	--------------------------------------------------
	-- Callbacks
	--------------------------------------------------

	self.StunStarted = nil
	self.StunEnded = nil
	self.StunHit = nil
	self.StunEventConnection = nil

	--------------------------------------------------
	-- Signals
	--------------------------------------------------
	--
	-- The callback slots above only support ONE
	-- subscriber each (Movement AnimationController
	-- already occupies them).
	--
	-- These signals exist so other systems (e.g.
	-- Combat) can also react to stun start/end
	-- without overwriting that callback.
	--------------------------------------------------

	self.StunStartedSignal =
		Instance.new("BindableEvent")

	self.StunHitSignal =
		Instance.new("BindableEvent")

	self.StunEndedSignal =
		Instance.new("BindableEvent")

	return self

end

--------------------------------------------------
-- Initialize
--------------------------------------------------

function StunController:Initialize()

	local character =
		self.CharacterState:GetCharacter()

	--------------------------------------------------
	-- Listen for server stun state
	--------------------------------------------------

	self.AttributeConnection =
		character:GetAttributeChangedSignal("Stunned"):Connect(
			function()

				self:Update()

			end
		)
	--------------------------------------------------
	-- Listen for stun events
	--------------------------------------------------

	self.StunEventConnection =
		StunEvent.OnClientEvent:Connect(
			function(eventType)

				if eventType == "Hit" then

					self:RegisterStunHit()

				end

			end
		)
	--------------------------------------------------
	-- Initial state
	--------------------------------------------------

	self:Update()

end

--------------------------------------------------
-- Update
--------------------------------------------------

function StunController:Update()

	local stunned =
		self.CharacterState:IsStunned()

	--------------------------------------------------
	-- No change
	--------------------------------------------------

	if stunned == self.Stunned then
		return
	end

	self.Stunned = stunned

	--------------------------------------------------
	-- State changed
	--------------------------------------------------

	if stunned then

		self:BeginStun()

	else

		self:EndStun()

	end

end

--------------------------------------------------
-- Begin Stun
--------------------------------------------------

function StunController:BeginStun()

	self.Stunned = true

	--------------------------------------------------
	-- CANCEL ACTIVE ATTACK
	--------------------------------------------------

	if self.Attack then

		self.Attack:CancelAttack()

	end

	--------------------------------------------------
	-- BLOCK NEW ATTACK INPUT
	--------------------------------------------------

	if self.Input then

		self.Input:SetActionBlocked(
			CombatEnums.Action.Attack,
			true
		)

	end

	--------------------------------------------------
	-- NOTIFY LISTENERS
	--------------------------------------------------

	if self.StunStarted then

		self.StunStarted()

	end

	if self.StunStartedSignal then

		self.StunStartedSignal:Fire()

	end

end

--------------------------------------------------
-- Register Stun Hit
--
-- Called when the character gets hit again while
-- already stunned.
--------------------------------------------------

function StunController:RegisterStunHit()

	--------------------------------------------------
	-- Notify listeners
	--------------------------------------------------

	if self.StunHit then
		self.StunHit()
	end

	if self.StunHitSignal then

		self.StunHitSignal:Fire()

	end

end

--------------------------------------------------
-- End Stun
--------------------------------------------------

function StunController:EndStun()

	self.Stunned = false

	if self.Input then

		self.Input:SetActionBlocked(
			CombatEnums.Action.Attack,
			false
		)

	end

	if self.StunEnded then
		self.StunEnded()
	end

	if self.StunEndedSignal then

		self.StunEndedSignal:Fire()

	end

end

--------------------------------------------------
-- Is Stunned
--------------------------------------------------

function StunController:IsStunned()

	return self.Stunned

end

--------------------------------------------------
-- Stun Started Callback
--------------------------------------------------

function StunController:SetStunStartedCallback(callback)

	if typeof(callback) == "function" then

		self.StunStarted = callback

	else

		self.StunStarted = nil

	end

end

--------------------------------------------------
-- Stun Hit Callback
--------------------------------------------------

function StunController:SetStunHitCallback(callback)

	if typeof(callback) == "function" then

		self.StunHit = callback

	else

		self.StunHit = nil

	end

end

--------------------------------------------------
-- Stun Ended Callback
--------------------------------------------------

function StunController:SetStunEndedCallback(callback)

	if typeof(callback) == "function" then

		self.StunEnded = callback

	else

		self.StunEnded = nil

	end

end

--------------------------------------------------
-- Signal Getters
--------------------------------------------------

function StunController:GetStunStartedSignal()

	if not self.StunStartedSignal then
		return nil
	end

	return self.StunStartedSignal.Event

end

function StunController:GetStunHitSignal()

	if not self.StunHitSignal then
		return nil
	end

	return self.StunHitSignal.Event

end

function StunController:GetStunEndedSignal()

	if not self.StunEndedSignal then
		return nil
	end

	return self.StunEndedSignal.Event

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function StunController:Destroy()

	--------------------------------------------------
	-- Disconnect
	--------------------------------------------------

	if self.AttributeConnection then

		self.AttributeConnection:Disconnect()
		self.AttributeConnection = nil

	end
	if self.StunEventConnection then

		self.StunEventConnection:Disconnect()
		self.StunEventConnection = nil

	end

	--------------------------------------------------
	-- Destroy Signals
	--------------------------------------------------

	if self.StunStartedSignal then
		self.StunStartedSignal:Destroy()
		self.StunStartedSignal = nil
	end

	if self.StunHitSignal then
		self.StunHitSignal:Destroy()
		self.StunHitSignal = nil
	end

	if self.StunEndedSignal then
		self.StunEndedSignal:Destroy()
		self.StunEndedSignal = nil
	end

	--------------------------------------------------
	-- Clear
	--------------------------------------------------

	self.CharacterState = nil

	self.StunStarted = nil
	self.StunHit = nil
	self.StunEnded = nil

end

return StunController