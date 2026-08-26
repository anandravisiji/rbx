-- AnimationController.lua
-- StarterCharacterScripts.Combat.Modules
-- Module

local AnimationController = {}
AnimationController.__index = AnimationController

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local CombatAnimationLibrary =
	require(
		Shared:WaitForChild("CombatAnimationLibrary")
	)

local CombatEnums =
	require(
		Shared:WaitForChild("CombatEnums")
	)

local MovementEnums =
	require(
		Shared:WaitForChild("MovementEnums")
	)

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function AnimationController.new(
	characterState,
	stateMachine,
	movementStateMachine,
	combatMode,
	weaponController,
	config
)

	local self =
		setmetatable(
			{},
			AnimationController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.StateMachine =
		stateMachine

	self.MovementStateMachine =
		movementStateMachine

	self.CombatMode =
		combatMode

	self.Weapon =
		weaponController

	self.Config =
		config

	--------------------------------------------------
	-- HUMANOID
	--------------------------------------------------

	self.Humanoid =
		characterState:GetHumanoid()

	self.Animator =
		self.Humanoid:WaitForChild(
			"Animator"
		)

	--------------------------------------------------
	-- ANIMATION TRACKS
	--------------------------------------------------

	self.AnimationTracks = {}

	--------------------------------------------------
	-- COMBAT IDLE
	--------------------------------------------------
	--
	-- This is separate from combat actions.
	--
	-- CombatIdleTrack:
	--     combat stance / lower body
	--
	-- CurrentActionTrack:
	--     attack / block
	--
	-- This separation is important because attack
	-- animations do not contain lower-body keys.
	--

	self.CombatIdleTrack = nil

	--------------------------------------------------
	-- CURRENT ACTION
	--------------------------------------------------

	self.CurrentActionTrack = nil
	--------------------------------------------------
	-- ACTION VERSION
	--------------------------------------------------
	--
	-- Used to invalidate interrupted attack callbacks.
	--

	self.ActionVersion = 0
	--------------------------------------------------
	-- MARKER SYSTEM
	--------------------------------------------------

	self.MarkerReached =
		Instance.new("BindableEvent")

	self.MarkerConnections = {}

	--------------------------------------------------
	-- CONNECTIONS
	--------------------------------------------------

	self.StateConnection = nil

	self.MovementStateConnection = nil

	self.CombatModeConnection = nil

	return self

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function AnimationController:Initialize()

	--------------------------------------------------
	-- LOAD ANIMATIONS
	--------------------------------------------------

	self:LoadAnimations()

	--------------------------------------------------
	-- COMBAT STATE CHANGES
	--------------------------------------------------

	self.StateConnection =
		self.StateMachine
		:GetStateChangedSignal()
		:Connect(
			function(
				oldState,
				newState
			)

				self:OnStateChanged(
					oldState,
					newState
				)

			end
		)

	--------------------------------------------------
	-- MOVEMENT STATE CHANGES
	--------------------------------------------------
	--
	-- IMPORTANT:
	--
	-- Combat idle depends on BOTH:
	--
	--     CombatMode
	--     MovementState
	--
	-- Therefore Combat AnimationController must
	-- listen to movement state changes.
	--
	-- This fixes the situation where:
	--
	--     attack while moving
	--         ->
	--     attack finishes
	--         ->
	--     movement animation resumes
	--         ->
	--     player stops
	--         ->
	--     combat idle never returns
	--
	-- because CombatMode is still active.
	--

	if self.MovementStateMachine then

		self.MovementStateConnection =
			self.MovementStateMachine
			:GetStateChangedSignal()
			:Connect(
				function(
					oldState,
					newState
				)

					self:OnMovementStateChanged(
						oldState,
						newState
					)

				end
			)

	end

	--------------------------------------------------
	-- COMBAT MODE
	--------------------------------------------------
	--
	-- CombatModeController fires:
	--
	--     Changed:Fire(true)
	--     Changed:Fire(false)
	--
	-- Therefore this callback receives ONE argument.
	--

	if self.CombatMode
		and self.CombatMode.GetChangedSignal then

		self.CombatModeConnection =
			self.CombatMode
			:GetChangedSignal()
			:Connect(
				function(active)

					self:OnCombatModeChanged(
						active
					)

				end
			)

	end

end

--------------------------------------------------
-- MOVEMENT STATE CHANGED
--------------------------------------------------

function AnimationController:OnMovementStateChanged(
	oldState,
	newState
)

	--------------------------------------------------
	-- ENTER STUN
	--------------------------------------------------

	if newState ==
		MovementEnums.State.Stunned then

		self:StopCombatIdle(
			0.05
		)

		return

	end

	--------------------------------------------------
	-- LEAVE STUN
	--------------------------------------------------
	--
	-- The movement state may return directly to Idle.
	--
	-- In that situation there may be no later
	-- movement-state change to wake the combat
	-- animation controller up.
	--
	-- Therefore explicitly reevaluate combat idle.
	--

	if oldState ==
		MovementEnums.State.Stunned then

		if self:IsCombatModeActive() then

			self:UpdateCombatIdle()

		end

		return

	end

	--------------------------------------------------
	-- COMBAT MODE INACTIVE
	--------------------------------------------------

	if not self:IsCombatModeActive() then

		return

	end

	--------------------------------------------------
	-- COMBAT ACTION
	--------------------------------------------------

	local combatState =
		self.StateMachine:GetState()

	if combatState ==
		CombatEnums.State.Attack then

		self:PlayCombatIdle()

		return

	end

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	if combatState ==
		CombatEnums.State.Block then

		self:StopCombatIdle(
			self.Config.Animation.AttackBlend
		)

		return

	end

	--------------------------------------------------
	-- NORMAL MOVEMENT
	--------------------------------------------------

	self:UpdateCombatIdle()

end

--------------------------------------------------
-- MARKER BINDING
--------------------------------------------------

function AnimationController:BindMarker(
	track,
	markerName
)

	local connection =
		track:GetMarkerReachedSignal(
			markerName
		):Connect(
		function()

			if self.CurrentActionTrack ==
				track then

				self.MarkerReached:Fire(
					markerName
				)

			end

		end
	)

	table.insert(
		self.MarkerConnections,
		connection
	)

end

--------------------------------------------------
-- LOAD ANIMATIONS
--------------------------------------------------

function AnimationController:LoadAnimations()

	for weaponName, weaponAnimations
		in pairs(
			CombatAnimationLibrary.Animations
		) do

		self.AnimationTracks[weaponName] =
			{}

		for stateName, animationList
			in pairs(
				weaponAnimations
			) do

			self.AnimationTracks[weaponName][stateName] =
				{}

			for _, animationData
				in ipairs(
					animationList
				) do

				local animation =
					Instance.new(
						"Animation"
					)

				animation.AnimationId =
					animationData.Id

				local track =
					self.Animator:LoadAnimation(
						animation
					)

				track.Priority =
					animationData.Priority

				track.Looped =
					animationData.Looped

				--------------------------------------------------
				-- MARKERS
				--------------------------------------------------

				self:BindMarker(
					track,
					"HitStart"
				)

				self:BindMarker(
					track,
					"HitEnd"
				)

				self:BindMarker(
					track,
					"ComboWindow"
				)

				self:BindMarker(
					track,
					"Recover"
				)

				table.insert(
					self.AnimationTracks[weaponName][stateName],
					track
				)

				animation:Destroy()

			end

		end

	end

end

--------------------------------------------------
-- GET TRACK
--------------------------------------------------

function AnimationController:GetTrack(
	stateName,
	index
)

	local animationSet =
		self.Weapon:GetAnimationSet()

	local weaponTracks =
		self.AnimationTracks[animationSet]

	if not weaponTracks then
		return nil
	end

	local tracks =
		weaponTracks[stateName]

	if not tracks then
		return nil
	end

	return tracks[index or 1]

end

--------------------------------------------------
-- COMBAT MODE ACTIVE
--------------------------------------------------

function AnimationController:IsCombatModeActive()

	if not self.CombatMode then
		return false
	end

	if self.CombatMode.IsActive then

		return self.CombatMode:IsActive()

	end

	return false

end

--------------------------------------------------
-- MOVEMENT STATE
--------------------------------------------------

function AnimationController:GetMovementState()

	return self.MovementStateMachine:GetState()

end

--------------------------------------------------
-- IS MOVEMENT IDLE
--------------------------------------------------

function AnimationController:IsMovementIdle()

	return self:GetMovementState()
		== MovementEnums.State.Idle

end

--------------------------------------------------
-- SHOULD PLAY COMBAT IDLE
--------------------------------------------------
--
-- Rules:
--
-- 1. Combat mode must be active.
--
-- 2. Stunned:
--        NO combat idle.
--
-- 3. Blocking:
--        NO combat idle.
--
-- 4. Attacking:
--        YES combat idle.
--
--        This is true even while moving because
--        the attack animation has no lower-body
--        animation.
--
-- 5. Combat idle:
--        YES only while movement is Idle.
--
-- 6. Walking/running/sprinting:
--        NO combat idle after attack finishes.
--

function AnimationController:ShouldPlayCombatIdle()

	--------------------------------------------------
	-- Combat mode
	--------------------------------------------------

	if not self:IsCombatModeActive() then

		return false

	end

	--------------------------------------------------
	-- Combat state
	--------------------------------------------------

	local combatState =
		self.StateMachine:GetState()

	--------------------------------------------------
	-- STUNNED
	--------------------------------------------------

	if combatState ==
		CombatEnums.State.Stunned then

		return false

	end

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	if combatState ==
		CombatEnums.State.Block then

		return false

	end

	--------------------------------------------------
	-- ATTACK
	--------------------------------------------------
	--
	-- Always allowed.
	--
	-- This is what gives the attack its lower-body
	-- stance while attacking.
	--

	if combatState ==
		CombatEnums.State.Attack then

		return true

	end

	--------------------------------------------------
	-- NORMAL COMBAT IDLE
	--------------------------------------------------

	if combatState ==
		CombatEnums.State.Idle
		and self:IsMovementIdle() then

		return true

	end

	--------------------------------------------------
	-- OTHERWISE
	--------------------------------------------------

	return false

end

--------------------------------------------------
-- PLAY ACTION TRACK
--------------------------------------------------

function AnimationController:PlayActionTrack(
	track,
	fadeTime
)

	if not track then
		return
	end

	--------------------------------------------------
	-- Already playing
	--------------------------------------------------

	if self.CurrentActionTrack ==
		track
		and track.IsPlaying then

		return

	end

	--------------------------------------------------
	-- Stop previous action
	--------------------------------------------------

	self:StopActionTrack(
		fadeTime
	)

	--------------------------------------------------
	-- New action version
	--------------------------------------------------

	self.ActionVersion += 1

	--------------------------------------------------
	-- Set current action
	--------------------------------------------------

	self.CurrentActionTrack =
		track

	track:Play(
		fadeTime
			or self.Config.Animation.AttackBlend
	)

end

--------------------------------------------------
-- STOP ACTION
--------------------------------------------------

function AnimationController:StopActionTrack(
	fadeTime
)

	if not self.CurrentActionTrack then
		return
	end

	--------------------------------------------------
	-- Invalidate callbacks belonging to the
	-- previous action.
	--------------------------------------------------

	self.ActionVersion += 1

	local track =
		self.CurrentActionTrack

	self.CurrentActionTrack = nil

	--------------------------------------------------
	-- Stop animation
	--------------------------------------------------

	if track.IsPlaying then

		track:Stop(
			fadeTime
				or self.Config.Animation.AttackBlend
		)

	end

end

--------------------------------------------------
-- PLAY COMBAT IDLE
--------------------------------------------------

function AnimationController:PlayCombatIdle()

	--------------------------------------------------
	-- Check permission
	--------------------------------------------------

	if not self:ShouldPlayCombatIdle() then

		return

	end

	--------------------------------------------------
	-- Already playing
	--------------------------------------------------

	if self.CombatIdleTrack
		and self.CombatIdleTrack.IsPlaying then

		return

	end

	--------------------------------------------------
	-- Get animation
	--------------------------------------------------

	local track =
		self:GetTrack(
			"Idle"
		)

	if not track then

		warn(
			"Combat AnimationController: " ..
				"No combat Idle animation found."
		)

		return

	end

	--------------------------------------------------
	-- Store
	--------------------------------------------------

	self.CombatIdleTrack =
		track

	--------------------------------------------------
	-- Play
	--------------------------------------------------

	track:Play(
		self.Config.Animation.IdleBlend
	)

end

--------------------------------------------------
-- STOP COMBAT IDLE
--------------------------------------------------

function AnimationController:StopCombatIdle(
	fadeTime
)

	if not self.CombatIdleTrack then
		return
	end

	local track =
		self.CombatIdleTrack

	if track.IsPlaying then

		track:Stop(
			fadeTime
				or self.Config.Animation.IdleBlend
		)

	end

	self.CombatIdleTrack = nil

end

--------------------------------------------------
-- UPDATE COMBAT IDLE
--------------------------------------------------

function AnimationController:UpdateCombatIdle()

	if self:ShouldPlayCombatIdle() then

		self:PlayCombatIdle()

	else

		self:StopCombatIdle(
			self.Config.Animation.IdleBlend
		)

	end

end

--------------------------------------------------
-- COMBAT MODE CHANGED
--------------------------------------------------

function AnimationController:OnCombatModeChanged(
	active
)

	--------------------------------------------------
	-- COMBAT MODE ON
	--------------------------------------------------

	if active then

		self:UpdateCombatIdle()

		return

	end

	--------------------------------------------------
	-- COMBAT MODE OFF
	--------------------------------------------------

	self:StopCombatIdle(
		self.Config.Animation.IdleBlend
	)

end

--------------------------------------------------
-- COMBAT STATE CHANGED
--------------------------------------------------

function AnimationController:OnStateChanged(
	oldState,
	newState
)

	--------------------------------------------------
	-- STUNNED
	--------------------------------------------------

	if newState ==
		CombatEnums.State.Stunned then

		self:StopActionTrack(
			0.05
		)

		self:StopCombatIdle(
			0.05
		)

		return

	end

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	if newState ==
		CombatEnums.State.Block then

		self:StopCombatIdle(
			self.Config.Animation.AttackBlend
		)

		self:PlayActionTrack(
			self:GetTrack(
				"Block"
			),
			self.Config.Animation.AttackBlend
		)

		return

	end

	--------------------------------------------------
	-- ATTACK
	--------------------------------------------------

	if newState ==
		CombatEnums.State.Attack then

		--------------------------------------------------
		-- Always start combat idle.
		--
		-- Do not care whether the player is moving.
		--

		self:PlayCombatIdle()

		return

	end

	--------------------------------------------------
	-- IDLE
	--------------------------------------------------

	if newState ==
		CombatEnums.State.Idle then

		--------------------------------------------------
		-- Attack finished.
		--

		self:StopActionTrack(
			self.Config.Animation.AttackBlend
		)

		--------------------------------------------------
		-- Re-evaluate.
		--
		-- If player is standing:
		--     combat idle.
		--
		-- If player is moving:
		--     no combat idle.
		--
		-- If the player later stops moving,
		-- OnMovementStateChanged() will start it.
		--

		self:UpdateCombatIdle()

		return

	end

	--------------------------------------------------
	-- RECOVER
	--------------------------------------------------

	if newState ==
		CombatEnums.State.Recover then

		self:UpdateCombatIdle()

		return

	end

end

--------------------------------------------------
-- ATTACK
--------------------------------------------------

function AnimationController:PlayAttack(
	index
)

	--------------------------------------------------
	-- Get attack track
	--------------------------------------------------

	local track =
		self:GetTrack(
			"Attack",
			index
		)

	if not track then

		warn(
			"Combat AnimationController: " ..
				"No attack animation for index " ..
				tostring(index)
		)

		return

	end

	--------------------------------------------------
	-- Combat idle
	--------------------------------------------------

	self:PlayCombatIdle()

	--------------------------------------------------
	-- Play attack
	--------------------------------------------------

	self:PlayActionTrack(
		track,
		self.Config.Animation.AttackBlend
	)

	--------------------------------------------------
	-- Capture this attack version.
	--------------------------------------------------

	local attackVersion =
		self.ActionVersion

	--------------------------------------------------
	-- ATTACK FINISHED / INTERRUPTED
	--------------------------------------------------

	track.Stopped:Once(
		function()

			--------------------------------------------------
			-- This attack is no longer valid.
			--
			-- This happens when:
			--
			-- Attack
			--   ↓
			-- Stun
			--   ↓
			-- StopActionTrack()
			--   ↓
			-- ActionVersion changes
			--
			-- Therefore this callback must do nothing.
			--------------------------------------------------

			if self.ActionVersion ~=
				attackVersion then

				return

			end

			--------------------------------------------------
			-- Another action replaced it.
			--------------------------------------------------

			if self.CurrentActionTrack ~=
				track then

				return

			end

			--------------------------------------------------
			-- Clear action.
			--------------------------------------------------

			self.CurrentActionTrack =
				nil

			--------------------------------------------------
			-- Combat state changed.
			--------------------------------------------------

			if self.StateMachine:GetState()
				~= CombatEnums.State.Idle then

				return

			end

			--------------------------------------------------
			-- Restore combat idle if appropriate.
			--------------------------------------------------

			self:UpdateCombatIdle()

		end
	)

end

--------------------------------------------------
-- MARKER SIGNAL
--------------------------------------------------

function AnimationController:GetMarkerReachedSignal()

	return self.MarkerReached.Event

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function AnimationController:Destroy()

	--------------------------------------------------
	-- Stop action
	--------------------------------------------------

	self:StopActionTrack(
		0
	)

	--------------------------------------------------
	-- Stop combat idle
	--------------------------------------------------

	self:StopCombatIdle(
		0
	)

	--------------------------------------------------
	-- Combat state connection
	--------------------------------------------------

	if self.StateConnection then

		self.StateConnection:Disconnect()

		self.StateConnection = nil

	end

	--------------------------------------------------
	-- Movement state connection
	--------------------------------------------------

	if self.MovementStateConnection then

		self.MovementStateConnection:Disconnect()

		self.MovementStateConnection = nil

	end

	--------------------------------------------------
	-- Combat mode connection
	--------------------------------------------------

	if self.CombatModeConnection then

		self.CombatModeConnection:Disconnect()

		self.CombatModeConnection = nil

	end

	--------------------------------------------------
	-- Marker connections
	--------------------------------------------------

	for _, connection
		in ipairs(
			self.MarkerConnections
		) do

		connection:Disconnect()

	end

	table.clear(
		self.MarkerConnections
	)

	--------------------------------------------------
	-- Destroy tracks
	--------------------------------------------------

	for _, weaponTracks
		in pairs(
			self.AnimationTracks
		) do

		for _, stateTracks
			in pairs(
				weaponTracks
			) do

			for _, track
				in ipairs(
					stateTracks
				) do

				track:Stop(0)
				track:Destroy()

			end

		end

	end

	table.clear(
		self.AnimationTracks
	)

	--------------------------------------------------
	-- Marker event
	--------------------------------------------------

	if self.MarkerReached then

		self.MarkerReached:Destroy()

		self.MarkerReached = nil

	end

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CombatIdleTrack = nil
	self.CurrentActionTrack = nil

	self.CharacterState = nil
	self.StateMachine = nil
	self.MovementStateMachine = nil
	self.CombatMode = nil
	self.Weapon = nil
	self.Config = nil
	self.Humanoid = nil
	self.Animator = nil

end

return AnimationController