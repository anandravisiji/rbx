-- AnimationController.lua
-- StarterCharacterScripts.Movement.Modules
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

local AnimationLibrary =
	require(
		Shared:WaitForChild("AnimationLibrary")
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
	stunController,
	combatMode
)

	local self =
		setmetatable(
			{},
			AnimationController
		)

	self.CharacterState =
		characterState

	self.StateMachine =
		stateMachine

	self.StunController =
		stunController

	self.CombatMode =
		combatMode

	--------------------------------------------------
	-- HUMANOID
	--------------------------------------------------

	self.Humanoid =
		characterState:GetHumanoid()

	self.Animator =
		self.Humanoid:WaitForChild("Animator")

	--------------------------------------------------
	-- TRACKS
	--------------------------------------------------

	self.AnimationTracks = {}

	--------------------------------------------------
	-- CURRENT MOVEMENT TRACK
	--------------------------------------------------

	self.CurrentTrack = nil

	--------------------------------------------------
	-- DASH
	--------------------------------------------------

	self.ForwardDashIndex = 1

	--------------------------------------------------
	-- STUN
	--------------------------------------------------

	self.StunHitConnection = nil

	-- Used to invalidate old stun callbacks.
	self.StunVersion = 0

	--------------------------------------------------
	-- CONNECTIONS
	--------------------------------------------------

	self.StateConnection = nil
	self.DirectionConnection = nil
	self.CombatModeConnection = nil

	return self

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function AnimationController:Initialize()

	--------------------------------------------------
	-- STOP ANY EXISTING ANIMATIONS
	--------------------------------------------------

	for _, track in ipairs(
		self.Animator:GetPlayingAnimationTracks()
		) do

		track:Stop(0)

	end

	--------------------------------------------------
	-- LOAD
	--------------------------------------------------

	self:LoadAnimations()

	--------------------------------------------------
	-- STUN CALLBACKS
	--------------------------------------------------

	if self.StunController then

		self.StunController:SetStunStartedCallback(
			function()

				self:StartStun()

			end
		)

		self.StunController:SetStunHitCallback(
			function()

				self:PlayStunHit()

			end
		)

		self.StunController:SetStunEndedCallback(
			function()

				self:EndStun()

			end
		)

	end

	--------------------------------------------------
	-- MOVEMENT STATE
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
	-- DIRECTION
	--------------------------------------------------

	self.DirectionConnection =
		self.CharacterState
		:GetDirectionChangedSignal()
		:Connect(
			function(
				oldDirection,
				newDirection
			)

				self:OnDirectionChanged(
					oldDirection,
					newDirection
				)

			end
		)

	--------------------------------------------------
	-- COMBAT MODE
	--------------------------------------------------

	if self.CombatMode then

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
-- LOAD ANIMATIONS
--------------------------------------------------

function AnimationController:LoadAnimations()

	for stateName, stateAnimations
		in pairs(
			AnimationLibrary.Animations
		) do

		self.AnimationTracks[stateName] = {}

		for animationName, animationList
			in pairs(stateAnimations) do

			self.AnimationTracks[stateName][animationName] = {}

			for _, animationData
				in ipairs(animationList) do

				local animation =
					Instance.new("Animation")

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

				table.insert(
					self.AnimationTracks[stateName][animationName],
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
	animationName,
	index
)

	local stateTracks =
		self.AnimationTracks[stateName]

	if not stateTracks then
		return nil
	end

	local tracks =
		stateTracks[animationName]

	if not tracks then
		return nil
	end

	return tracks[index or 1]

end

--------------------------------------------------
-- STOP CURRENT
--------------------------------------------------

function AnimationController:StopCurrent(
	fadeTime
)

	if not self.CurrentTrack then
		return
	end

	if self.CurrentTrack.IsPlaying then

		self.CurrentTrack:Stop(
			fadeTime or 0.15
		)

	end

	self.CurrentTrack = nil

end

--------------------------------------------------
-- PLAY TRACK
--------------------------------------------------

function AnimationController:PlayTrack(
	track,
	fadeTime
)

	if not track then
		return false
	end

	--------------------------------------------------
	-- Already playing
	--------------------------------------------------

	if self.CurrentTrack == track then

		if not track.IsPlaying then

			track:Play(
				fadeTime or 0.15
			)

		end

		return true

	end

	--------------------------------------------------
	-- Stop old
	--------------------------------------------------

	self:StopCurrent(
		fadeTime
	)

	--------------------------------------------------
	-- Play new
	--------------------------------------------------

	self.CurrentTrack =
		track

	track:Play(
		fadeTime or 0.15
	)

	return true

end

--------------------------------------------------
-- STUN START
--------------------------------------------------

function AnimationController:StartStun()

	--------------------------------------------------
	-- New stun generation
	--------------------------------------------------

	self.StunVersion += 1

	local version =
		self.StunVersion

	--------------------------------------------------
	-- Disconnect old listener
	--------------------------------------------------

	if self.StunHitConnection then

		self.StunHitConnection:Disconnect()
		self.StunHitConnection = nil

	end

	--------------------------------------------------
	-- Stop movement animation
	--------------------------------------------------

	self:StopCurrent(
		0.05
	)

	--------------------------------------------------
	-- Play initial stun hit
	--------------------------------------------------

	self:PlayStunHit(
		version
	)

end

--------------------------------------------------
-- STUN HIT
--------------------------------------------------

function AnimationController:PlayStunHit(
	version
)

	--------------------------------------------------
	-- If called without version,
	-- use current stun generation.
	--------------------------------------------------

	version =
		version or self.StunVersion

	--------------------------------------------------
	-- Must still be stunned
	--------------------------------------------------

	if not self.StunController
		or not self.StunController:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Ignore stale callback
	--------------------------------------------------

	if version ~= self.StunVersion then

		return

	end

	--------------------------------------------------
	-- Disconnect previous
	--------------------------------------------------

	if self.StunHitConnection then

		self.StunHitConnection:Disconnect()
		self.StunHitConnection = nil

	end

	--------------------------------------------------
	-- Find stun animations
	--------------------------------------------------

	local stunnedTracks =
		self.AnimationTracks[MovementEnums.State.Stunned]

	if not stunnedTracks then

		warn(
			"Movement AnimationController: " ..
				"No Stunned animation set."
		)

		return

	end

	local hitTracks =
		stunnedTracks.Hit

	if not hitTracks
		or #hitTracks == 0 then

		warn(
			"Movement AnimationController: " ..
				"No stun Hit animations."
		)

		return

	end

	--------------------------------------------------
	-- Random hit
	--------------------------------------------------

	local index =
		math.random(
			1,
			#hitTracks
		)

	local track =
		hitTracks[index]

	--------------------------------------------------
	-- Stop current
	--------------------------------------------------

	self:StopCurrent(
		0.03
	)

	--------------------------------------------------
	-- Set current
	--------------------------------------------------

	self.CurrentTrack =
		track

	track:Play(
		0.03
	)

	--------------------------------------------------
	-- Wait for hit animation
	--------------------------------------------------

	self.StunHitConnection =
		track.Stopped:Connect(
			function()

				self.StunHitConnection = nil

				--------------------------------------------------
				-- Ignore old stun
				--------------------------------------------------

				if version ~=
					self.StunVersion then

					return

				end

				--------------------------------------------------
				-- Stun ended
				--------------------------------------------------

				if not self.StunController
					or not self.StunController:IsStunned() then

					return

				end

				--------------------------------------------------
				-- Play stun loop
				--------------------------------------------------

				self:PlayStunLoop(
					version
				)

			end
		)

end

--------------------------------------------------
-- STUN LOOP
--------------------------------------------------

function AnimationController:PlayStunLoop(
	version
)

	version =
		version or self.StunVersion

	--------------------------------------------------
	-- Validate
	--------------------------------------------------

	if version ~= self.StunVersion then
		return
	end

	if not self.StunController
		or not self.StunController:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Get loop
	--------------------------------------------------

	local track =
		self:GetTrack(
			MovementEnums.State.Stunned,
			"Loop"
		)

	if not track then

		warn(
			"Movement AnimationController: " ..
				"No stun Loop animation."
		)

		return

	end

	--------------------------------------------------
	-- Play
	--------------------------------------------------

	self:PlayTrack(
		track,
		0.05
	)

end

--------------------------------------------------
-- STUN END
--------------------------------------------------

function AnimationController:EndStun()

	--------------------------------------------------
	-- Invalidate all previous callbacks
	--------------------------------------------------

	self.StunVersion += 1

	--------------------------------------------------
	-- Disconnect hit listener
	--------------------------------------------------

	if self.StunHitConnection then

		self.StunHitConnection:Disconnect()
		self.StunHitConnection = nil

	end

	--------------------------------------------------
	-- Stop stun animation
	--------------------------------------------------

	self:StopCurrent(
		0.1
	)

	--------------------------------------------------
	-- IMPORTANT:
	--
	-- Do NOT depend on the StateMachine being
	-- updated already.
	--
	-- Resolve the animation from CharacterState.
	--------------------------------------------------

	task.defer(
		function()

			--------------------------------------------------
			-- Controller may have been destroyed
			--------------------------------------------------

			if not self.StateMachine then
				return
			end

			--------------------------------------------------
			-- If a new stun started immediately,
			-- don't restore movement animation.
			--------------------------------------------------

			if self.StunController
				and self.StunController:IsStunned() then

				return

			end

			--------------------------------------------------
			-- Ask current movement state
			--------------------------------------------------

			local state =
				self.StateMachine:GetState()

			--------------------------------------------------
			-- If state is still Stunned,
			-- calculate a safe replacement.
			--------------------------------------------------

			if state ==
				MovementEnums.State.Stunned then

				if self.CharacterState:IsMoving() then

					state =
						MovementEnums.State.Walk

				else

					state =
						MovementEnums.State.Idle

				end

			end

			--------------------------------------------------
			-- Restore animation
			--------------------------------------------------

			self:PlayStateAnimation(
				state
			)

		end
	)

end

--------------------------------------------------
-- COMBAT MODE
--------------------------------------------------

function AnimationController:OnCombatModeChanged(
	active
)

	--------------------------------------------------
	-- Never interfere with stun
	--------------------------------------------------

	if self.StunController
		and self.StunController:IsStunned() then

		return

	end

	local state =
		self.StateMachine:GetState()

	--------------------------------------------------
	-- Combat mode ON
	--------------------------------------------------

	if active then

		if state ==
			MovementEnums.State.Idle then

			--------------------------------------------------
			-- Movement idle is suppressed.
			-- Combat AnimationController owns combat idle.
			--------------------------------------------------

			self:StopCurrent(
				0.1
			)

		end

		return

	end

	--------------------------------------------------
	-- Combat mode OFF
	--------------------------------------------------

	self:PlayStateAnimation(
		state
	)

end

--------------------------------------------------
-- STATE CHANGED
--------------------------------------------------

function AnimationController:OnStateChanged(
	oldState,
	newState
)

	--------------------------------------------------
	-- STUNNED
	--------------------------------------------------

	if newState ==
		MovementEnums.State.Stunned then

		--------------------------------------------------
		-- The StunController callback should normally
		-- already have started this.
		--
		-- But this is a safety net.
		--------------------------------------------------

		if self.StunController
			and self.StunController:IsStunned() then

			self:StartStun()

		end

		return

	end

	--------------------------------------------------
	-- Ignore state transitions while stunned
	--------------------------------------------------

	if self.StunController
		and self.StunController:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Leaving stun
	--------------------------------------------------

	if oldState ==
		MovementEnums.State.Stunned then

		--------------------------------------------------
		-- StunController normally calls EndStun.
		-- Don't duplicate the animation here.
		--------------------------------------------------

		return

	end

	--------------------------------------------------
	-- Normal movement
	--------------------------------------------------

	self:PlayStateAnimation(
		newState
	)

end

--------------------------------------------------
-- STATE ANIMATION
--------------------------------------------------

function AnimationController:PlayStateAnimation(
	state
)

	--------------------------------------------------
	-- Never override stun
	--------------------------------------------------

	if self.StunController
		and self.StunController:IsStunned() then

		return

	end

	--------------------------------------------------
	-- Attack / Block always hand the legs off.
	--
	-- These movement states can ONLY be entered while
	-- CharacterState:IsAttacking()/IsBlocking() is
	-- true (see MovementController:ResolveState()), so
	-- they are unconditionally a combat action -- this
	-- must NOT depend on CombatMode:IsActive().
	--
	-- (Previously it did, which is exactly why this
	-- broke for Block: BlockController never touches
	-- CombatMode, so IsActive() could be false while
	-- genuinely blocking, and the movement track never
	-- got stopped.)
	--------------------------------------------------

	if state == MovementEnums.State.Attack
		or state == MovementEnums.State.Block then

		self:StopCurrent(
			0.1
		)

		return

	end

	--------------------------------------------------
	-- Combat mode suppresses movement idle.
	--
	-- Idle is different from Attack/Block: it's also
	-- the normal out-of-combat resting state, so this
	-- one DOES need the CombatMode:IsActive() gate --
	-- otherwise plain, out-of-combat idle would never
	-- play at all.
	--------------------------------------------------

	if state == MovementEnums.State.Idle

		and self.CombatMode
		and self.CombatMode:IsActive() then

		self:StopCurrent(
			0.1
		)

		return

	end

	local track = nil

	--------------------------------------------------
	-- IDLE
	--------------------------------------------------

	if state ==
		MovementEnums.State.Idle then

		track =
			self:GetTrack(
				MovementEnums.State.Idle,
				"Default"
			)

		--------------------------------------------------
		-- WALK
		--------------------------------------------------

	elseif state ==
		MovementEnums.State.Walk then

		track =
			self:GetWalkTrack()

		--------------------------------------------------
		-- RUN
		--------------------------------------------------

	elseif state ==
		MovementEnums.State.Run then

		track =
			self:GetRunTrack()

		--------------------------------------------------
		-- SPRINT
		--------------------------------------------------

	elseif state ==
		MovementEnums.State.Sprint then

		track =
			self:GetSprintTrack()

		--------------------------------------------------
		-- DASH
		--------------------------------------------------

	elseif state ==
		MovementEnums.State.Dash then

		track =
			self:GetDashTrack()

		--------------------------------------------------
		-- JUMP
		--------------------------------------------------

	elseif state ==
		MovementEnums.State.Jump then

		track =
			self:GetTrack(
				MovementEnums.State.Jump,
				"Default"
			)

		--------------------------------------------------
		-- FALL
		--------------------------------------------------

	elseif state ==
		MovementEnums.State.Fall then

		track =
			self:GetTrack(
				MovementEnums.State.Fall,
				"Default"
			)

		--------------------------------------------------
		-- LAND
		--------------------------------------------------

	elseif state ==
		MovementEnums.State.Land then

		track =
			self:GetTrack(
				MovementEnums.State.Land,
				"Default"
			)

	end

	--------------------------------------------------
	-- PLAY
	--------------------------------------------------

	if track then

		self:PlayTrack(
			track,
			0.1
		)

	end

end

--------------------------------------------------
-- DIRECTION CHANGED
--------------------------------------------------

function AnimationController:OnDirectionChanged(
	oldDirection,
	newDirection
)

	--------------------------------------------------
	-- Never interrupt stun
	--------------------------------------------------

	if self.StunController
		and self.StunController:IsStunned() then

		return

	end

	local state =
		self.StateMachine:GetState()

	--------------------------------------------------
	-- STOPPED MOVING
	--------------------------------------------------

	if newDirection ==
		MovementEnums.Direction.None then

		self:PlayStateAnimation(
			MovementEnums.State.Idle
		)

		return

	end

	--------------------------------------------------
	-- WALK
	--------------------------------------------------

	if state ==
		MovementEnums.State.Walk then

		self:PlayDirectionalTransition(
			self:GetWalkTrack()
		)

		return

	end

	--------------------------------------------------
	-- RUN
	--------------------------------------------------

	if state ==
		MovementEnums.State.Run then

		self:PlayDirectionalTransition(
			self:GetRunTrack()
		)

		return

	end

	--------------------------------------------------
	-- SPRINT
	--------------------------------------------------

	if state ==
		MovementEnums.State.Sprint then

		self:PlayDirectionalTransition(
			self:GetSprintTrack()
		)

		return

	end

end

--------------------------------------------------
-- DIRECTIONAL TRANSITION
--------------------------------------------------

function AnimationController:PlayDirectionalTransition(
	track,
	fadeTime
)

	if not track then
		return
	end

	if self.CurrentTrack == track then
		return
	end

	local previousTimePosition = 0

	if self.CurrentTrack then

		previousTimePosition =
			self.CurrentTrack.TimePosition

	end

	self:StopCurrent(
		fadeTime
	)

	self.CurrentTrack =
		track

	track:Play(
		fadeTime or 0.15
	)

	if previousTimePosition > 0 then

		track.TimePosition =
			previousTimePosition

	end

end

--------------------------------------------------
-- WALK
--------------------------------------------------

function AnimationController:GetWalkTrack()

	local direction =
		self.CharacterState:GetMoveDirection()

	return self:GetTrack(
		MovementEnums.State.Walk,
		direction
	)

end

--------------------------------------------------
-- RUN
--------------------------------------------------

function AnimationController:GetRunTrack()

	local direction =
		self.CharacterState:GetMoveDirection()

	if direction ~=
		MovementEnums.Direction.Forward

		and direction ~=
		MovementEnums.Direction.ForwardLeft

		and direction ~=
		MovementEnums.Direction.ForwardRight then

		direction =
			MovementEnums.Direction.Forward

	end

	return self:GetTrack(
		MovementEnums.State.Run,
		direction
	)

end

--------------------------------------------------
-- SPRINT
--------------------------------------------------

function AnimationController:GetSprintTrack()

	local direction =
		self.CharacterState:GetMoveDirection()

	if direction ~=
		MovementEnums.Direction.Forward

		and direction ~=
		MovementEnums.Direction.ForwardLeft

		and direction ~=
		MovementEnums.Direction.ForwardRight then

		direction =
			MovementEnums.Direction.Forward

	end

	return self:GetTrack(
		MovementEnums.State.Sprint,
		direction
	)

end

--------------------------------------------------
-- DASH
--------------------------------------------------

function AnimationController:GetDashTrack()

	local direction =
		self.CharacterState:GetDashDirection()

	--------------------------------------------------
	-- Forward dash
	--------------------------------------------------

	if direction ==
		MovementEnums.Direction.Forward then

		local index =
			self.ForwardDashIndex

		self.ForwardDashIndex =
			self.ForwardDashIndex % 2 + 1

		return self:GetTrack(
			MovementEnums.State.Dash,
			direction,
			index
		)

	end

	--------------------------------------------------
	-- Other directions
	--------------------------------------------------

	return self:GetTrack(
		MovementEnums.State.Dash,
		direction
	)

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function AnimationController:Destroy()

	--------------------------------------------------
	-- Invalidate callbacks
	--------------------------------------------------

	self.StunVersion += 1

	--------------------------------------------------
	-- Stun listener
	--------------------------------------------------

	if self.StunHitConnection then

		self.StunHitConnection:Disconnect()
		self.StunHitConnection = nil

	end

	--------------------------------------------------
	-- Combat mode
	--------------------------------------------------

	if self.CombatModeConnection then

		self.CombatModeConnection:Disconnect()
		self.CombatModeConnection = nil

	end

	--------------------------------------------------
	-- Stun callbacks
	--------------------------------------------------

	if self.StunController then

		self.StunController:SetStunStartedCallback(nil)
		self.StunController:SetStunHitCallback(nil)
		self.StunController:SetStunEndedCallback(nil)

	end

	--------------------------------------------------
	-- Stop current
	--------------------------------------------------

	self:StopCurrent(0)

	--------------------------------------------------
	-- Connections
	--------------------------------------------------

	if self.StateConnection then

		self.StateConnection:Disconnect()
		self.StateConnection = nil

	end

	if self.DirectionConnection then

		self.DirectionConnection:Disconnect()
		self.DirectionConnection = nil

	end

	--------------------------------------------------
	-- Destroy tracks
	--------------------------------------------------

	for _, stateTracks
		in pairs(self.AnimationTracks) do

		for _, animationTracks
			in pairs(stateTracks) do

			for _, track
				in ipairs(animationTracks) do

				track:Stop(0)
				track:Destroy()

			end

		end

	end

	table.clear(
		self.AnimationTracks
	)

	--------------------------------------------------
	-- References
	--------------------------------------------------

	self.CurrentTrack = nil

	self.CombatMode = nil
	self.StunController = nil
	self.CharacterState = nil
	self.StateMachine = nil
	self.Humanoid = nil
	self.Animator = nil

end

return AnimationController