-- AttackController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

--------------------------------------------------
-- SHARED
--------------------------------------------------

local ReplicatedStorage =
	game:GetService(
		"ReplicatedStorage"
	)

local Shared =
	ReplicatedStorage:WaitForChild(
		"Shared"
	)

local CombatEnums =
	require(
		Shared:WaitForChild(
			"CombatEnums"
		)
	)

local CombatConfig =
	require(
		Shared:WaitForChild(
			"CombatConfig"
		)
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local AttackController = {}

AttackController.__index =
	AttackController

--------------------------------------------------
-- CONFIG
--------------------------------------------------

local DEFAULT_FADE =
	0.05

--------------------------------------------------
-- MARKERS
--------------------------------------------------

local MARKER_WINDUP =
	"Windup"

local MARKER_HIT_START =
	"HitStart"

local MARKER_HIT_END =
	"HitEnd"

local MARKER_COMBO_WINDOW =
	"ComboWindow"

local MARKER_RECOVER =
	"Recover"

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function AttackController.new(
	characterState,
	combatStateMachine,
	comboController,
	animationController
)

	assert(
		characterState,
		"AttackController requires CharacterState"
	)

	assert(
		combatStateMachine,
		"AttackController requires CombatStateMachine"
	)

	assert(
		comboController,
		"AttackController requires ComboController"
	)

	assert(
		animationController,
		"AttackController requires AnimationController"
	)

	local self =
		setmetatable(
			{},
			AttackController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.CombatStateMachine =
		combatStateMachine

	self.ComboController =
		comboController

	self.AnimationController =
		animationController

	--------------------------------------------------
	-- CURRENT ATTACK
	--------------------------------------------------

	self.CurrentTrack =
		nil

	self.CurrentIndex =
		nil

	--------------------------------------------------
	-- CALLBACKS
	--------------------------------------------------

	self.OnAttackStarted =
		nil
	self.OnVFXEvent = nil
	--------------------------------------------------
	-- MARKER CONNECTIONS
	--------------------------------------------------

	self.MarkerConnections =
		{}

	self.TrackEndedConnection =
		nil

	--------------------------------------------------
	-- ATTACK STATE
	--------------------------------------------------

	self.Attacking =
		false

	self.HitActive =
		false

	self.RecoveryReached =
		false

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Initialized =
		false

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- SET ATTACK STARTED CALLBACK
--------------------------------------------------

function AttackController:SetAttackStartedCallback(
	callback
)

	if self.Destroyed then
		return false
	end

	if
		callback ~= nil
		and typeof(callback) ~= "function"
	then

		return false

	end

	self.OnAttackStarted =
		callback

	return true

end

--------------------------------------------------
-- GET CURRENT ATTACK INDEX
--------------------------------------------------

function AttackController:GetCurrentIndex()

	if self.Destroyed then
		return nil
	end

	return self.CurrentIndex

end

--------------------------------------------------
-- IS ATTACKING
--------------------------------------------------

function AttackController:IsAttacking()

	if self.Destroyed then
		return false
	end

	return self.Attacking

end

--------------------------------------------------
-- IS HIT ACTIVE
--------------------------------------------------

function AttackController:IsHitActive()

	if self.Destroyed then
		return false
	end

	return self.HitActive

end

--------------------------------------------------
-- GET CURRENT TRACK
--------------------------------------------------

function AttackController:GetCurrentTrack()

	if self.Destroyed then
		return nil
	end

	return self.CurrentTrack

end

--------------------------------------------------
-- SET VFX CALLBACK
--------------------------------------------------

function AttackController:SetVFXCallback(callback)

	if self.Destroyed then
		return false
	end

	if callback ~= nil
		and typeof(callback) ~= "function" then
		return false
	end

	self.OnVFXEvent = callback

	return true
end

--------------------------------------------------
-- EMIT VFX EVENT
--------------------------------------------------

function AttackController:EmitVFX(action, attackIndex)

	if self.Destroyed then
		return
	end

	if self.OnVFXEvent then
		self.OnVFXEvent(action, attackIndex)
	end
end

--------------------------------------------------
-- GET ATTACK ANIMATION INDEX
--------------------------------------------------

function AttackController:GetAnimationIndex()

	if self.Destroyed then
		return nil
	end

	return self.CurrentIndex

end

--------------------------------------------------
-- CLEAR MARKER CONNECTIONS
--------------------------------------------------

function AttackController:ClearMarkerConnections()

	for _, connection
		in pairs(
			self.MarkerConnections
		)
	do

		if connection then
			connection:Disconnect()
		end

	end

	table.clear(
		self.MarkerConnections
	)

	if self.TrackEndedConnection then

		self.TrackEndedConnection:
			Disconnect()

		self.TrackEndedConnection =
			nil

	end

end

--------------------------------------------------
-- SET ATTACK PHASE
--------------------------------------------------

function AttackController:SetAttackPhase(
	phase
)

	if self.Destroyed then
		return false
	end

	self.CharacterState:
		SetAttackPhase(
			phase
		)

	return true

end

--------------------------------------------------
-- WINDUP
--------------------------------------------------

function AttackController:OnWindup()

	if self.Destroyed then
		return
	end

	if not self.Attacking then
		return
	end

	self:SetAttackPhase(
		CombatEnums.AttackPhase.Startup
	)
	self:EmitVFX("Attack", self.CurrentIndex)
end

--------------------------------------------------
-- HIT START
--------------------------------------------------

function AttackController:OnHitStart()

	if self.Destroyed then
		return
	end

	if not self.Attacking then
		return
	end

	self.HitActive =
		true

	self:SetAttackPhase(
		CombatEnums.AttackPhase.Active
	)
	
end

--------------------------------------------------
-- HIT END
--------------------------------------------------

function AttackController:OnHitEnd()

	if self.Destroyed then
		return
	end

	if not self.Attacking then
		return
	end

	self.HitActive =
		false

	self:SetAttackPhase(
		CombatEnums.AttackPhase.Recovery
	)
	self:EmitVFX("Shockwave", self.CurrentIndex)
end

--------------------------------------------------
-- COMBO WINDOW
--------------------------------------------------

function AttackController:OnComboWindow()

	if self.Destroyed then
		return
	end

	if not self.Attacking then
		return
	end

	self.ComboController:
		OpenComboWindow()

	if
		self.ComboController:IsBuffered()
		and self.ComboController:HasNextAttack()
	then

		self:StartNextAttack()

	end

end

--------------------------------------------------
-- RECOVERY
--------------------------------------------------

function AttackController:OnRecover()

	if self.Destroyed then
		return
	end

	if not self.Attacking then
		return
	end

	self.RecoveryReached =
		true

	self:SetAttackPhase(
		CombatEnums.AttackPhase.Recovery
	)

	self.ComboController:
		CloseComboWindow()
	
end

--------------------------------------------------
-- ATTACK ANIMATION ENDED
--------------------------------------------------

function AttackController:OnTrackEnded()

	if self.Destroyed then
		return
	end

	if not self.Attacking then
		return
	end

	--------------------------------------------------
	-- SAFETY
	--------------------------------------------------

	self.HitActive =
		false

	self.ComboController:
		CloseComboWindow()

	--------------------------------------------------
	-- BUFFERED NEXT ATTACK
	--------------------------------------------------

	if
		self.ComboController:IsBuffered()
		and self.ComboController:HasNextAttack()
	then

		local nextIndex =
			self.ComboController:
			ConsumeBuffer()

		if nextIndex then

			self:PlayAttack(
				nextIndex
			)

			return

		end

	end

	--------------------------------------------------
	-- COMBO FINISHED
	--------------------------------------------------

	self:FinishAttack()

end

--------------------------------------------------
-- CONNECT MARKER
--------------------------------------------------

function AttackController:ConnectMarker(
	track,
	markerName,
	callback
)

	if self.Destroyed then
		return false
	end

	if not track then
		return false
	end

	if typeof(callback) ~= "function" then
		return false
	end

	local success, signal =
		pcall(
			function()

				return track:
				GetMarkerReachedSignal(
					markerName
				)

			end
		)

	if
		not success
		or not signal
	then

		return false

	end

	local connection =
		signal:Connect(
			function(
				parameter
			)

				if self.Destroyed then
					return
				end

				if self.CurrentTrack ~= track then
					return
				end

				callback(
					parameter
				)

			end
		)

	table.insert(
		self.MarkerConnections,
		connection
	)

	return true

end

--------------------------------------------------
-- CONNECT ATTACK MARKERS
--------------------------------------------------

function AttackController:ConnectAttackMarkers(
	track
)

	if self.Destroyed then
		return false
	end

	if not track then
		return false
	end

	self:ClearMarkerConnections()

	--------------------------------------------------
	-- WINDUP
	--------------------------------------------------

	self:ConnectMarker(
		track,
		MARKER_WINDUP,
		function()

			self:OnWindup()

		end
	)

	--------------------------------------------------
	-- HIT START
	--------------------------------------------------

	self:ConnectMarker(
		track,
		MARKER_HIT_START,
		function()

			self:OnHitStart()

		end
	)

	--------------------------------------------------
	-- HIT END
	--------------------------------------------------

	self:ConnectMarker(
		track,
		MARKER_HIT_END,
		function()

			self:OnHitEnd()

		end
	)

	--------------------------------------------------
	-- COMBO WINDOW
	--------------------------------------------------

	self:ConnectMarker(
		track,
		MARKER_COMBO_WINDOW,
		function()

			self:OnComboWindow()

		end
	)

	--------------------------------------------------
	-- RECOVER
	--------------------------------------------------

	self:ConnectMarker(
		track,
		MARKER_RECOVER,
		function()

			self:OnRecover()

		end
	)

	--------------------------------------------------
	-- TRACK END
	--------------------------------------------------

	self.TrackEndedConnection =
		track.Stopped:Connect(
			function()

				if self.Destroyed then
					return
				end

				if self.CurrentTrack ~= track then
					return
				end

				self:OnTrackEnded()

			end
		)

	return true

end

--------------------------------------------------
-- START NEXT ATTACK
--------------------------------------------------

function AttackController:StartNextAttack()

	if self.Destroyed then
		return false
	end
	
	if self.CombatStateMachine:GetState()
		== CombatEnums.State.Stunned then

		return false

	end
	
	if not self.Attacking then
		return false
	end

	if not self.ComboController:IsBuffered() then
		return false
	end

	if not self.ComboController:HasNextAttack() then
		return false
	end

	--------------------------------------------------
	-- CONSUME BUFFER
	--------------------------------------------------

	local nextIndex =
		self.ComboController:
		ConsumeBuffer()

	if not nextIndex then
		return false
	end

	--------------------------------------------------
	-- SAVE OLD TRACK
	--------------------------------------------------

	local oldTrack =
		self.CurrentTrack

	--------------------------------------------------
	-- IMPORTANT
	--
	-- Clear callbacks BEFORE stopping the old
	-- animation so its Stopped signal cannot finish
	-- the combo during an intentional transition.
	--------------------------------------------------

	self:ClearMarkerConnections()

	self.CurrentTrack =
		nil

	if oldTrack then

		if oldTrack.IsPlaying then

			oldTrack:
				Stop(
					DEFAULT_FADE
				)

		end

	end

	--------------------------------------------------
	-- PLAY NEXT ATTACK
	--------------------------------------------------

	return self:PlayAttack(
		nextIndex
	)

end

--------------------------------------------------
-- PLAY ATTACK
--------------------------------------------------

function AttackController:PlayAttack(
	index
)

	if self.Destroyed then
		return false
	end
	
	if self.CombatStateMachine:GetState()
		== CombatEnums.State.Stunned then

		return false

	end
	
	if not index then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	--------------------------------------------------
	-- CLEAN PREVIOUS CONNECTIONS
	--------------------------------------------------

	self:ClearMarkerConnections()

	--------------------------------------------------
	-- RESET ATTACK FLAGS
	--------------------------------------------------

	self.HitActive =
		false

	self.RecoveryReached =
		false

	--------------------------------------------------
	-- UPDATE INDEX
	--------------------------------------------------

	self.CurrentIndex =
		index

	self.CharacterState:
		SetAttackIndex(
			index
		)

	self.CharacterState:
		SetAttackPhase(
			CombatEnums.AttackPhase.None
		)

	--------------------------------------------------
	-- COMBAT STATE
	--------------------------------------------------

	local state =
		self.CombatStateMachine:
		GetState()

	if state ==
		CombatEnums.State.Idle
	then

		local success =
			self.CombatStateMachine:
			TryTransition(
				CombatEnums.State.Attacking
			)

		if not success then
			return false
		end

	elseif state ~=
		CombatEnums.State.Attacking
	then

		return false

	end

	--------------------------------------------------
	-- PLAY ANIMATION
	--------------------------------------------------

	local track =
		self.AnimationController:
		PlayCombatAnimation(
			"Attack",
			index,
			{
				FadeTime =
				DEFAULT_FADE,

				Speed =
				1,

				Weight =
				1,
			}
		)

	if not track then

		self.HitActive =
			false

		self:FinishAttack()

		return false

	end

	--------------------------------------------------
	-- STORE TRACK
	--------------------------------------------------

	self.CurrentTrack =
		track

	--------------------------------------------------
	-- COMBAT READY EVENT
	--
	-- This fires once for every actual attack that
	-- begins, including every combo hit.
	--------------------------------------------------

	if self.OnAttackStarted then

		self.OnAttackStarted(
			index
		)

	end

	--------------------------------------------------
	-- CONNECT MARKERS
	--------------------------------------------------

	self:ConnectAttackMarkers(
		track
	)

	return true

end

--------------------------------------------------
-- START ATTACK
--------------------------------------------------

function AttackController:Start()

	if self.Destroyed then
		return false
	end

	if self.CombatStateMachine:GetState()
		== CombatEnums.State.Stunned then

		return false

	end
	
	if not self.Initialized then
		return false
	end

	if self.Attacking then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	--------------------------------------------------
	-- START COMBO
	--------------------------------------------------

	local index =
		self.ComboController:
		Start()

	if not index then
		return false
	end

	--------------------------------------------------
	-- ATTACK ACTIVE
	--------------------------------------------------

	self.Attacking =
		true

	self:EmitVFX("StartTrails")
	
	self.HitActive =
		false

	self.RecoveryReached =
		false

	--------------------------------------------------
	-- PLAY ATTACK 1
	--------------------------------------------------

	local success =
		self:PlayAttack(
			index
		)

	if not success then

		self.Attacking =
			false
		self:EmitVFX("Cleanup")
		self.ComboController:
			Reset()

		return false

	end

	return true

end

--------------------------------------------------
-- REQUEST NEXT ATTACK
--------------------------------------------------

function AttackController:RequestNext()

	if self.Destroyed then
		return false
	end

	if self.CombatStateMachine:GetState()
		== CombatEnums.State.Stunned then

		return false

	end
	
	if not self.Attacking then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	--------------------------------------------------
	-- COMBO CONTROLLER HANDLES THE BUFFER RULES
	--------------------------------------------------

	local immediate =
		self.ComboController:
		RequestNext()

	if not immediate then
		return false
	end

	--------------------------------------------------
	-- COMBO WINDOW ALREADY OPEN
	--------------------------------------------------

	return self:StartNextAttack()

end

--------------------------------------------------
-- FINISH ATTACK
--------------------------------------------------

function AttackController:FinishAttack()

	if self.Destroyed then
		return false
	end

	--------------------------------------------------
	-- FLAGS
	--------------------------------------------------

	self.Attacking =
		false

	self:EmitVFX("StopTrails")
	
	self.HitActive =
		false

	self.RecoveryReached =
		false

	--------------------------------------------------
	-- CONNECTIONS
	--------------------------------------------------

	self:ClearMarkerConnections()

	--------------------------------------------------
	-- STOP CURRENT TRACK
	--------------------------------------------------

	if self.CurrentTrack then

		if self.CurrentTrack.IsPlaying then

			self.CurrentTrack:
				Stop(
					DEFAULT_FADE
				)

		end

	end

	self.CurrentTrack =
		nil

	--------------------------------------------------
	-- FINISH COMBO
	--------------------------------------------------

	self.ComboController:
		Finish()

	--------------------------------------------------
	-- COMBAT STATE
	--------------------------------------------------

	local currentState =
		self.CombatStateMachine:
		GetState()

	if currentState ==
		CombatEnums.State.Attacking
	then

		self.CombatStateMachine:
			TryTransition(
				CombatEnums.State.Idle
			)

	end

	return true

end

--------------------------------------------------
-- CANCEL
--------------------------------------------------

function AttackController:Cancel()

	if self.Destroyed then
		return false
	end

	if not self.Attacking then

		self:EmitVFX("Cleanup")

		self.ComboController:
			Reset()

		self.CharacterState:
			ClearAttackContext()

		return true

	end

	--------------------------------------------------
	-- FLAGS
	--------------------------------------------------

	self.Attacking =
		false

	self:EmitVFX("Cleanup")
	
	self.HitActive =
		false

	self.RecoveryReached =
		false

	--------------------------------------------------
	-- CONNECTIONS
	--------------------------------------------------

	self:ClearMarkerConnections()

	--------------------------------------------------
	-- STOP ANIMATION
	--------------------------------------------------

	if self.CurrentTrack then

		if self.CurrentTrack.IsPlaying then

			self.CurrentTrack:
				Stop(
					0
				)

		end

	end

	self.CurrentTrack =
		nil

	--------------------------------------------------
	-- RESET COMBO
	--------------------------------------------------

	self.ComboController:
		Reset()

	--------------------------------------------------
	-- CLEAR ATTACK CONTEXT
	--------------------------------------------------

	self.CharacterState:
		ClearAttackContext()

	--------------------------------------------------
	-- COMBAT STATE
	--------------------------------------------------

	local state =
		self.CombatStateMachine:
		GetState()

	if state ==
		CombatEnums.State.Attacking
	then

		self.CombatStateMachine:
			TryTransition(
				CombatEnums.State.Idle
			)

	end

	return true

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function AttackController:Reset()

	if self.Destroyed then
		return false
	end

	self:Cancel()

	self.CurrentIndex =
		nil

	return true

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function AttackController:Initialize()

	if self.Destroyed then
		return false
	end

	if self.Initialized then
		return false
	end

	self.Initialized =
		true

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function AttackController:Destroy()

	if self.Destroyed then
		return
	end

	self:Cancel()

	self.OnVFXEvent = nil
	
	self.OnAttackStarted =
		nil

	self.CharacterState =
		nil

	self.CombatStateMachine =
		nil

	self.ComboController =
		nil

	self.AnimationController =
		nil

	self.Initialized =
		false

	self.Destroyed =
		true

end

return AttackController