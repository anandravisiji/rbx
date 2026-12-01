-- AnimationController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local ContentProvider =
	game:GetService("ContentProvider")

local RunService =
	game:GetService("RunService")

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local MovementEnums =
	require(
		Shared:WaitForChild("MovementEnums")
	)

local LandingClassifier =
	require(
		Shared:WaitForChild("LandingClassifier")
	)

local AnimationLibrary =
	require(
		Shared:WaitForChild("AnimationLibrary")
	)

local MovementVFXController =
	require(
		Shared
		:WaitForChild("CharacterVFX")
		:WaitForChild("MovementVFXController")
	)
--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local AnimationController = {}

AnimationController.__index =
	AnimationController

--------------------------------------------------
-- CONFIG
--------------------------------------------------

local DEFAULT_FADE = 0.10

local DIRECTION_THRESHOLD = 0.35

local MOVEMENT_ANIMATION_CONFIG = {
	Walk = {
		ReferenceSpeed = 7,
		MinPlaybackSpeed = 0.75,
		MaxPlaybackSpeed = 1.6,
	},

	Sprint = {
		ReferenceSpeed = 16,
		MinPlaybackSpeed = 0.8,
		MaxPlaybackSpeed = 1.8,
	},
}

--------------------------------------------------
-- ONE-SHOT MOVEMENT STATES
--
-- These animations are allowed to reach their
-- natural end before another movement animation
-- can replace them.
--------------------------------------------------

local OneShotStates = {

	Dash = true,

	Land = true,

}

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function AnimationController.new(
	characterState,
	movementStateMachine
)

	assert(
		characterState,
		"AnimationController requires CharacterState"
	)

	assert(
		movementStateMachine,
		"AnimationController requires MovementStateMachine"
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

	self.MovementStateMachine =
		movementStateMachine

	self.Character = characterState.Character

	self.Humanoid =
		characterState:GetHumanoid()

	self.Animator =
		nil

	--------------------------------------------------
	-- MOVEMENT TRACK STORAGE
	--------------------------------------------------

	self.MovementTracks =
		{}

	self.MovementVFX = nil
	self.MovementMarkerConnections = {}
	--------------------------------------------------
	-- COMBAT TRACK STORAGE
	--
	-- Example:
	--
	-- CombatTracks.Attack[1] = {
	--     Track = AnimationTrack,
	--     FadeTime = 0.05,
	-- }
	--
	-- CombatTracks.Block.Idle = {
	--     Track = AnimationTrack,
	-- }
	--------------------------------------------------

	self.CombatTracks =
		{}

	self.HitReactionTracks = {}
	self.StunTrack = nil
	self.StunActive = false

	self.HitReactionActive = false
	self.CurrentHitReactionTrack = nil

	--------------------------------------------------
	-- ANIMATION OBJECTS
	--------------------------------------------------

	self.AnimationObjects =
		{}

	--------------------------------------------------
	-- ANIMATION CYCLES
	--
	-- Used for animation arrays such as:
	--
	-- Dash.Forward = {
	--     Animation1,
	--     Animation2,
	-- }
	--------------------------------------------------

	self.AnimationCycles =
		{}

	--------------------------------------------------
	-- CURRENT MOVEMENT ANIMATION
	--------------------------------------------------

	self.CurrentTrack =
		nil

	self.CurrentState =
		nil

	self.CurrentDirection =
		MovementEnums.Direction.None

	self.CurrentKey =
		nil

	self.JumpHoldActive = false

	--------------------------------------------------
	-- CURRENT COMBAT ANIMATION
	--------------------------------------------------

	self.CurrentCombatTrack =
		nil

	self.CurrentCombatName =
		nil

	self.CurrentCombatIndex =
		nil

	--------------------------------------------------
	-- MOVEMENT ONE-SHOT
	--------------------------------------------------

	self.OneShotActive =
		false

	self.OneShotState =
		nil

	self.OneShotTrack =
		nil

	self.OneShotFadeTime =
		DEFAULT_FADE
	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Initialized =
		false

	self.Destroyed =
		false

	--------------------------------------------------
	-- CONNECTIONS
	--------------------------------------------------

	self.StateConnection =
		nil

	self.HeartbeatConnection =
		nil

	return self

end

--------------------------------------------------
-- GET MOVEMENT ANIMATION STATE
--------------------------------------------------

function AnimationController:GetMovementAnimationState()

	if self.Destroyed then
		return nil
	end

	if not self.MovementStateMachine then
		return nil
	end

	local success, state =
		pcall(
			function()

				return self.MovementStateMachine:GetState()

			end
		)

	if not success then
		return nil
	end

	if state == MovementEnums.State.Idle then
		return "Idle"
	end

	if state == MovementEnums.State.Walk then
		return "Walk"
	end

	if state == MovementEnums.State.Sprint then
		return "Sprint"
	end

	if state == MovementEnums.State.Jump then
		return "Jump"
	end

	if state == MovementEnums.State.Fall then
		return "Fall"
	end

	if state == MovementEnums.State.Land then
		return "Land"
	end

	if state == MovementEnums.State.Dash then
		return "Dash"
	end

	return "Idle"

end

--------------------------------------------------
-- SHOULD PLAY LANDING ANIMATION
--------------------------------------------------

function AnimationController:ShouldPlayLandingAnimation()

	if self.Destroyed then
		return false
	end

	local landingType =
		self.CharacterState:GetLandingType()

	return
		landingType == LandingClassifier.Type.High
		or landingType == LandingClassifier.Type.Heroic

end

--------------------------------------------------
-- GET LANDING ANIMATION KEY
--------------------------------------------------

function AnimationController:GetLandingAnimationKey()

	if self.Destroyed then
		return nil
	end

	local landingType =
		self.CharacterState:GetLandingType()

	if landingType ==
		LandingClassifier.Type.Heroic
	then

		return "Heroic"

	end

	if landingType ==
		LandingClassifier.Type.High
	then

		return "Default"

	end

	return nil

end

--------------------------------------------------
-- CREATE SINGLE TRACK
--------------------------------------------------

function AnimationController:CreateTrack(
	animationData,
	name
)

	if self.Destroyed then
		return nil
	end

	if not self.Animator then
		return nil
	end

	if typeof(animationData) ~= "table" then
		return nil
	end

	local animationId =
		animationData.AnimationId

	if
		typeof(animationId) ~= "string"
		or animationId == ""
	then

		return nil

	end

	local animation =
		Instance.new("Animation")

	animation.Name =
		name

	animation.AnimationId =
		animationId

	local success, track =
		pcall(
			function()

				return self.Animator:LoadAnimation(
					animation
				)

			end
		)

	if not success or not track then

		animation:Destroy()

		return nil

	end

	track.Looped =
		animationData.Looped == true

	track.Priority =
		animationData.Priority
		or Enum.AnimationPriority.Movement

	table.insert(
		self.AnimationObjects,
		animation
	)

	return {

		Track = track,

		FadeTime =
			animationData.FadeTime
			or DEFAULT_FADE,

		Looped =
			animationData.Looped == true,

		Priority =
			animationData.Priority
			or Enum.AnimationPriority.Movement,

	}

end

--------------------------------------------------
-- CREATE TRACK SET
--
-- Supports:
--
-- 1. Single animation
--
-- 2. Array of animations
--------------------------------------------------

function AnimationController:CreateTrackSet(
	animationData,
	name
)

	if typeof(animationData) ~= "table" then
		return nil
	end

	--------------------------------------------------
	-- ARRAY
	--------------------------------------------------

	if #animationData > 0 then

		local tracks = {}

		for index, data
			in ipairs(animationData)
		do

			local result =
				self:CreateTrack(
					data,
					name .. "_" .. tostring(index)
				)

			if result then

				table.insert(
					tracks,
					result
				)

			end

		end

		if #tracks == 0 then
			return nil
		end

		return tracks

	end

	--------------------------------------------------
	-- SINGLE
	--------------------------------------------------

	return self:CreateTrack(
		animationData,
		name
	)

end

--------------------------------------------------
-- LOAD MOVEMENT ANIMATIONS
--------------------------------------------------

function AnimationController:LoadMovementAnimations()

	if self.Destroyed then
		return false
	end

	local movementLibrary =
		AnimationLibrary.Movement

	if typeof(movementLibrary) ~= "table" then
		return false
	end

	for stateName, stateAnimations
		in pairs(movementLibrary)
	do

		if typeof(stateAnimations) ~= "table" then
			continue
		end

		self.MovementTracks[stateName] =
			{}

		self.AnimationCycles[stateName] =
			{}

		for animationName, animationData
			in pairs(stateAnimations)
		do

			local trackSet =
				self:CreateTrackSet(
					animationData,
					"Movement_"
					.. tostring(stateName)
					.. "_"
					.. tostring(animationName)
				)

			if trackSet then

				self.MovementTracks[stateName]
				[animationName] =
					trackSet

				if
					typeof(trackSet) == "table"
					and trackSet.Track == nil
				then

					self.AnimationCycles[stateName]
					[animationName] =
						0

				end

			end

		end

	end

	return true

end

--------------------------------------------------
-- LOAD COMBAT ANIMATIONS
--------------------------------------------------
--
-- Combat animations are loaded separately from
-- movement animations.
--
-- AttackController owns combat timing/state.
-- AnimationController only owns animation playback.
--
-- AnimationLibrary.Combat:
--
-- Attack
-- Block
-- Parry
--
--------------------------------------------------

function AnimationController:LoadCombatAnimations()

	if self.Destroyed then
		return false
	end

	local combatLibrary =
		AnimationLibrary.Combat

	if typeof(combatLibrary) ~= "table" then
		return false
	end

	for combatName, combatAnimations
		in pairs(combatLibrary)
	do

		if typeof(combatAnimations) ~= "table" then
			continue
		end

		self.CombatTracks[combatName] =
			{}

		for animationName, animationData
			in pairs(combatAnimations)
		do

			local trackSet =
				self:CreateTrackSet(
					animationData,
					"Combat_"
					.. tostring(combatName)
					.. "_"
					.. tostring(animationName)
				)

			if trackSet then

				self.CombatTracks[combatName]
				[animationName] =
					trackSet

			end

		end

	end

	return true

end

--------------------------------------------------
-- LOAD IMPACT ANIMATIONS
--------------------------------------------------

function AnimationController:LoadImpactAnimations()

	if self.Destroyed then
		return false
	end

	--------------------------------------------------
	-- HIT REACTIONS
	--------------------------------------------------

	local hitLibrary =
		AnimationLibrary.Hit

	if typeof(hitLibrary) ~= "table" then
		return false
	end

	for hitIndex, animationData
		in pairs(hitLibrary)
	do

		local trackData =
			self:CreateTrack(
				animationData,
				"Hit_" .. tostring(hitIndex)
			)

		if trackData then

			self.HitReactionTracks[hitIndex] =
				trackData

		end

	end

	--------------------------------------------------
	-- STUN ANIMATION
	--------------------------------------------------

	local stunnedLibrary =
		AnimationLibrary.Stunned

	if typeof(stunnedLibrary) ~= "table" then
		return false
	end

	local stunData =
		stunnedLibrary.Loop

	if typeof(stunData) ~= "table" then
		return false
	end

	self.StunTrack =
		self:CreateTrack(
			stunData,
			"Stunned_Loop"
		)

	if not self.StunTrack then
		return false
	end

	return true

end

--------------------------------------------------
-- PRELOAD
--------------------------------------------------

function AnimationController:PreloadAnimations()

	if self.Destroyed then
		return false
	end

	if #self.AnimationObjects == 0 then
		return true
	end

	local success =
		pcall(
			function()

				ContentProvider:PreloadAsync(
					self.AnimationObjects
				)

			end
		)

	return success

end

--------------------------------------------------
-- MOVEMENT DIRECTION
--------------------------------------------------

function AnimationController:GetMovementDirection()

	if self.Destroyed then

		return MovementEnums.Direction.None

	end

	local moveDirection =
		self.CharacterState:GetMoveDirection()

	if
		not moveDirection
		or moveDirection.Magnitude <= 0.05
	then

		return MovementEnums.Direction.None

	end

	local root =
		self.CharacterState:GetRootPart()

	if not root then
		return MovementEnums.Direction.None
	end

	local localDirection =
		root.CFrame:VectorToObjectSpace(
			moveDirection
		)

	local forward =
		-localDirection.Z

	local right =
		localDirection.X

	local isForward =
		forward > DIRECTION_THRESHOLD

	local isBackward =
		forward < -DIRECTION_THRESHOLD

	local isLeft =
		right < -DIRECTION_THRESHOLD

	local isRight =
		right > DIRECTION_THRESHOLD

	--------------------------------------------------
	-- DIAGONALS
	--------------------------------------------------

	if isForward and isLeft then
		return MovementEnums.Direction.ForwardLeft
	end

	if isForward and isRight then
		return MovementEnums.Direction.ForwardRight
	end

	if isBackward and isLeft then
		return MovementEnums.Direction.BackwardLeft
	end

	if isBackward and isRight then
		return MovementEnums.Direction.BackwardRight
	end

	--------------------------------------------------
	-- CARDINAL
	--------------------------------------------------

	if isForward then
		return MovementEnums.Direction.Forward
	end

	if isBackward then
		return MovementEnums.Direction.Backward
	end

	if isLeft then
		return MovementEnums.Direction.Left
	end

	if isRight then
		return MovementEnums.Direction.Right
	end

	return MovementEnums.Direction.None

end

--------------------------------------------------
-- ANIMATION FAMILY
--------------------------------------------------

function AnimationController:GetAnimationFamily(
	stateName
)

	if stateName == "Walk" then
		return "Walk"
	end

	if stateName == "Sprint" then
		return "Sprint"
	end

	return stateName

end

--------------------------------------------------
-- GET NORMALIZED POSITION
--------------------------------------------------

function AnimationController:GetNormalizedPosition(
	track
)

	if not track then
		return 0
	end

	if not track.IsPlaying then
		return 0
	end

	if track.Length <= 0 then
		return 0
	end

	return math.clamp(
		track.TimePosition / track.Length,
		0,
		1
	)

end

--------------------------------------------------
-- SET NORMALIZED POSITION
--------------------------------------------------

function AnimationController:SetNormalizedPosition(
	track,
	progress
)

	if not track then
		return
	end

	if track.Length <= 0 then
		return
	end

	progress =
		math.clamp(
			progress,
			0,
			1
		)

	track.TimePosition =
		track.Length * progress

end

--------------------------------------------------
-- GET IDLE ANIMATION KEY
--------------------------------------------------

function AnimationController:GetIdleAnimationKey()

	if self.Destroyed then
		return "Default"
	end

	local combatReady =
		self.CharacterState:IsCombatReady()

	if combatReady then
		return "Combat"
	end

	return "Default"

end

--------------------------------------------------
-- GET MOVEMENT TRACK
--------------------------------------------------

function AnimationController:GetMovementTrack(
	stateName,
	direction
)

	if self.Destroyed then
		return nil, nil
	end

	local stateTracks =
		self.MovementTracks[stateName]

	if not stateTracks then
		return nil, nil
	end

	local animationKey =
		direction

	if
		not animationKey
		or animationKey ==
		MovementEnums.Direction.None
	then

		animationKey =
			"Default"

	end

	local trackSet =
		stateTracks[animationKey]

	--------------------------------------------------
	-- FALLBACK
	--------------------------------------------------

	if not trackSet then

		if
			stateName == "Walk"
			or stateName == "Sprint"
			or stateName == "Dash"
		then

			trackSet =
				stateTracks.Forward

			animationKey =
				"Forward"

		end

	end

	--------------------------------------------------
	-- DEFAULT
	--------------------------------------------------

	if not trackSet then

		trackSet =
			stateTracks.Default

		animationKey =
			"Default"

	end

	if not trackSet then
		return nil, nil
	end

	--------------------------------------------------
	-- SINGLE
	--------------------------------------------------

	if trackSet.Track then

		return trackSet, animationKey

	end

	--------------------------------------------------
	-- MULTIPLE
	--------------------------------------------------

	if #trackSet == 0 then
		return nil, nil
	end

	if not self.AnimationCycles[stateName] then

		self.AnimationCycles[stateName] =
			{}

	end

	local currentIndex =
		self.AnimationCycles[stateName]
	[animationKey]
		or 0

	currentIndex += 1

	if currentIndex > #trackSet then
		currentIndex = 1
	end

	self.AnimationCycles[stateName]
	[animationKey] =
		currentIndex

	return trackSet[currentIndex],
		animationKey

end

--------------------------------------------------
-- GET COMBAT TRACK
--------------------------------------------------
--
-- name:
--
-- "Idle"
-- "Attack"
-- "Block"
-- "Parry"
--
-- index:
--
-- Used mainly by AttackController for:
--
-- Attack[1]
-- Attack[2]
-- Attack[3]
-- etc.
--
--------------------------------------------------

function AnimationController:GetCombatTrack(
	name,
	index
)

	if self.Destroyed then
		return nil
	end

	local combatTracks =
		self.CombatTracks[name]

	if not combatTracks then
		return nil
	end

	--------------------------------------------------
	-- INDEXED LOOKUP
	--------------------------------------------------

	if index ~= nil then

		local trackData =
			combatTracks[index]

		if trackData then
			return trackData
		end

	end

	--------------------------------------------------
	-- DEFAULT LOOKUP
	--------------------------------------------------

	return combatTracks.Default

end

--------------------------------------------------
-- STOP COMBAT ANIMATION
--------------------------------------------------

function AnimationController:StopCombatAnimation(
	fadeTime
)

	if self.Destroyed then
		return false
	end

	local track =
		self.CurrentCombatTrack

	if track then

		if track.IsPlaying then

			track:Stop(
				fadeTime or DEFAULT_FADE
			)

		end

	end

	self.CurrentCombatTrack =
		nil

	self.CurrentCombatName =
		nil

	self.CurrentCombatIndex =
		nil

	return true

end

--------------------------------------------------
-- PLAY COMBAT ANIMATION
--------------------------------------------------
--
-- This is intentionally separate from movement
-- animation playback.
--
-- AttackController can call:
--
-- AnimationController:PlayCombatAnimation(
--     "Attack",
--     1
-- )
--
-- The returned AnimationTrack is exposed so
-- AttackController can listen for animation markers.
--
--------------------------------------------------

function AnimationController:PlayCombatAnimation(
	name,
	index,
	options
)

	if self.Destroyed then
		return nil
	end

	if not self.Initialized then
		return nil
	end

	local trackData =
		self:GetCombatTrack(
			name,
			index
		)

	if not trackData then
		return nil
	end

	local track =
		trackData.Track

	if not track then
		return nil
	end

	options =
		options
		or {}

	--------------------------------------------------
	-- SAME TRACK
	--------------------------------------------------

	if
		self.CurrentCombatTrack == track
		and track.IsPlaying
	then

		return track

	end

	--------------------------------------------------
	-- STOP PREVIOUS COMBAT TRACK
	--------------------------------------------------

	if self.CurrentCombatTrack
		and self.CurrentCombatTrack ~= track
	then

		self.CurrentCombatTrack:Stop(
			options.FadeTime
				or trackData.FadeTime
				or DEFAULT_FADE
		)

	end

	--------------------------------------------------
	-- STOP TARGET
	--------------------------------------------------

	track:Stop(0)

	--------------------------------------------------
	-- RESET POSITION
	--
	-- Combat animations should normally start from
	-- the beginning.
	--------------------------------------------------

	track.TimePosition =
		0

	--------------------------------------------------
	-- PLAY
	--------------------------------------------------

	local success =
		pcall(
			function()

				track:Play(
					options.FadeTime
					or trackData.FadeTime
					or DEFAULT_FADE,

					options.Weight
					or 1,

					options.Speed
					or 1

				)

			end
		)

	if not success then
		return nil
	end

	--------------------------------------------------
	-- STORE CURRENT COMBAT TRACK
	--------------------------------------------------

	self.CurrentCombatTrack =
		track

	self.CurrentCombatName =
		name

	self.CurrentCombatIndex =
		index

	return track

end

--------------------------------------------------
-- GET CURRENT COMBAT TRACK
--------------------------------------------------

function AnimationController:GetCurrentCombatTrack()

	if self.Destroyed then
		return nil
	end

	return self.CurrentCombatTrack

end

--------------------------------------------------
-- GET CURRENT COMBAT NAME
--------------------------------------------------

function AnimationController:GetCurrentCombatName()

	if self.Destroyed then
		return nil
	end

	return self.CurrentCombatName

end

--------------------------------------------------
-- GET CURRENT COMBAT INDEX
--------------------------------------------------

function AnimationController:GetCurrentCombatIndex()

	if self.Destroyed then
		return nil
	end

	return self.CurrentCombatIndex

end

--------------------------------------------------
-- IS COMBAT ANIMATION PLAYING
--------------------------------------------------

function AnimationController:IsCombatAnimationPlaying()

	if self.Destroyed then
		return false
	end

	return
		self.CurrentCombatTrack ~= nil
		and self.CurrentCombatTrack.IsPlaying

end

--------------------------------------------------
-- PLAY HIT REACTION
--------------------------------------------------

function AnimationController:PlayHitReaction(
	hitIndex,
	options
)

	if self.Destroyed then
		return nil
	end

	if not self.Initialized then
		return nil
	end

	--------------------------------------------------
	-- VALIDATE INDEX
	--------------------------------------------------

	if type(hitIndex) ~= "number"
		or hitIndex % 1 ~= 0
		or hitIndex < 1
		or hitIndex > 6 then
		return nil
	end

	local trackData =
		self.HitReactionTracks[hitIndex]

	if not trackData then
		return nil
	end

	local track =
		trackData.Track

	if not track then
		return nil
	end

	options = options or {}

	self:StopJumpHold()

	--------------------------------------------------
	-- RESET POSITION
	--------------------------------------------------

	track:Stop(0)
	track.TimePosition = 0

	--------------------------------------------------
	-- PLAY
	--------------------------------------------------

	local success =
		pcall(function()
			track:Play(
				options.FadeTime
				or trackData.FadeTime
				or DEFAULT_FADE,
				options.Weight or 1,
				options.Speed or 1
			)
		end)

	if not success then
		return nil
	end

	self.HitReactionActive = true
	self.CurrentHitReactionTrack = track

	track.Stopped:Once(function()
		if self.CurrentHitReactionTrack == track then
			self.CurrentHitReactionTrack = nil
			self.HitReactionActive = false
		end
	end)

	return track
end

--------------------------------------------------
-- PLAY STUN ANIMATION
--------------------------------------------------

function AnimationController:PlayStunAnimation()

	if self.Destroyed then
		return false
	end

	if not self.Initialized then
		return false
	end

	if not self.StunTrack then
		return false
	end

	local track =
		self.StunTrack.Track

	if not track then
		return false
	end

	--------------------------------------------------
	-- ALREADY PLAYING
	--------------------------------------------------

	if self.StunActive
		and track.IsPlaying
	then

		return true

	end

	--------------------------------------------------
	-- STOP CURRENT MOVEMENT
	--------------------------------------------------

	self:StopCurrent(0)

	self:EndOneShot()

	--------------------------------------------------
	-- RESET POSITION
	--------------------------------------------------

	track:Stop(0)

	track.TimePosition =
		0

	--------------------------------------------------
	-- PLAY
	--------------------------------------------------

	local success =
		pcall(
			function()

				track:Play(
					self.StunTrack.FadeTime
					or DEFAULT_FADE,

					1,

					1

				)

			end
		)

	if not success then
		return false
	end

	self.StunActive =
		true

	return true

end

--------------------------------------------------
-- STOP STUN ANIMATION
--------------------------------------------------

function AnimationController:StopStunAnimation()

	if self.Destroyed then
		return false
	end

	if not self.StunTrack then
		self.StunActive = false
		return false
	end

	local track =
		self.StunTrack.Track

	if track
		and track.IsPlaying
	then

		track:Stop(DEFAULT_FADE)

	end

	self.StunActive =
		false

	return true

end

--------------------------------------------------
-- STOP CURRENT MOVEMENT
--------------------------------------------------

function AnimationController:StopCurrent(
	fadeTime
)

	if not self.CurrentTrack then
		return
	end

	if self.CurrentTrack.IsPlaying then

		self.CurrentTrack:Stop(
			fadeTime or DEFAULT_FADE
		)

	end

end

--------------------------------------------------
-- BEGIN MOVEMENT ONE-SHOT
--------------------------------------------------

function AnimationController:BeginOneShot(
	stateName,
	track,
	fadeTime
)

	self.OneShotActive =
		true

	self.OneShotState =
		stateName

	self.OneShotTrack =
		track

	self.OneShotFadeTime =
		fadeTime
		or DEFAULT_FADE

end

--------------------------------------------------
-- END MOVEMENT ONE-SHOT
--------------------------------------------------

function AnimationController:EndOneShot()

	self.OneShotActive =
		false

	self.OneShotState =
		nil

	self.OneShotTrack =
		nil

	self.OneShotFadeTime =
		DEFAULT_FADE

end

--------------------------------------------------
-- MOVEMENT FOOTSTEP MARKERS
--------------------------------------------------

function AnimationController:DisconnectMovementMarkerConnections()
	for _, connection in ipairs(self.MovementMarkerConnections) do
		connection:Disconnect()
	end

	table.clear(self.MovementMarkerConnections)
end

function AnimationController:ConnectMovementFootstepMarkers(
	track,
	stateName
)
	self:DisconnectMovementMarkerConnections()

	if self.Destroyed or not track then
		return
	end

	if stateName ~= "Walk" and stateName ~= "Sprint" then
		return
	end

	if not self.MovementVFX then
		return
	end

	local movementType = stateName

	local markers = {
		LeftFootStep = "LeftFoot",
		RightFootStep = "RightFoot",
	}

	for markerName, footName in pairs(markers) do
		local connection =
			track:GetMarkerReachedSignal(markerName):Connect(function()
				if self.Destroyed then
					return
				end

				if self.CurrentTrack ~= track then
					return
				end

				if self.CurrentState ~= movementType then
					return
				end

				if not track.IsPlaying then
					return
				end

				if not self.MovementVFX then
					return
				end

				self.MovementVFX:EmitFootstep(
					footName,
					movementType
				)
			end)

		table.insert(
			self.MovementMarkerConnections,
			connection
		)
	end
end

--------------------------------------------------
-- PLAY MOVEMENT TRACK
--------------------------------------------------

function AnimationController:PlayMovementTrack(
	trackData,
	stateName,
	direction,
	animationKey
)

	if self.Destroyed then
		return false
	end

	if not trackData then
		return false
	end

	local track =
		trackData.Track

	if not track then
		return false
	end

	--------------------------------------------------
	-- MOVEMENT ONE-SHOT PROTECTION
	--------------------------------------------------

	if self.OneShotActive then

		return false

	end

	--------------------------------------------------
	-- SAME TRACK
	--------------------------------------------------

	if
		self.CurrentTrack == track
		and track.IsPlaying
	then
		self:ConnectMovementFootstepMarkers(
			track,
			stateName
		)

		return true
	end

	local oldTrack =
		self.CurrentTrack

	local oldState =
		self.CurrentState

	local oldFamily =
		self:GetAnimationFamily(
			oldState
		)

	local newFamily =
		self:GetAnimationFamily(
			stateName
		)

	--------------------------------------------------
	-- PRESERVE POSITION ONLY FOR NORMAL LOOPING
	-- MOVEMENT
	--------------------------------------------------

	local preservePosition =
		false

	local progress =
		0

	if
		oldTrack
		and oldTrack ~= track
		and oldState
		and oldFamily == newFamily
		and not OneShotStates[stateName]
		and not OneShotStates[oldState]
	then

		progress =
			self:GetNormalizedPosition(
				oldTrack
			)

		preservePosition =
			true

	end

	--------------------------------------------------
	-- STOP TARGET
	--------------------------------------------------

	track:Stop(0)

	--------------------------------------------------
	-- PLAY
	--------------------------------------------------

	local success =
		pcall(
			function()

				track:Play(
					trackData.FadeTime,
					1,
					1
				)

			end
		)

	if not success then
		return false
	end

	--------------------------------------------------
	-- ONE-SHOT
	--------------------------------------------------

	if OneShotStates[stateName] then

		track.TimePosition =
			0

		self:BeginOneShot(
			stateName,
			track,
			trackData.FadeTime
		)

	else

		if preservePosition then

			self:SetNormalizedPosition(
				track,
				progress
			)

		end

	end

	--------------------------------------------------
	-- STOP OLD TRACK
	--------------------------------------------------

	if
		oldTrack
		and oldTrack ~= track
	then

		oldTrack:Stop(
			trackData.FadeTime
		)

	end

	--------------------------------------------------
	-- STORE CURRENT
	--------------------------------------------------

	self.CurrentTrack =
		track

	self.CurrentState =
		stateName

	self.CurrentDirection =
		direction

	self.CurrentKey =
		stateName
		.. ":"
		.. tostring(direction)
		.. ":"
		.. tostring(animationKey)

	self:ConnectMovementFootstepMarkers(
		track,
		stateName
	)

	return true

end

--------------------------------------------------
-- UPDATE MOVEMENT ANIMATION SPEED
--------------------------------------------------

function AnimationController:UpdateMovementPlaybackSpeed()
	if self.Destroyed then
		return
	end

	local stateName = self.CurrentState

	if stateName ~= "Walk" and stateName ~= "Sprint" then
		return
	end

	local track = self.CurrentTrack

	if not track or not track.IsPlaying then
		return
	end

	local config = MOVEMENT_ANIMATION_CONFIG[stateName]

	if not config then
		return
	end

	local root = self.CharacterState
		and self.CharacterState:GetRootPart()

	if not root then
		return
	end

	-- Measure horizontal movement, ignoring vertical jumping/falling.
	local velocity = root.AssemblyLinearVelocity
	local horizontalSpeed = Vector3.new(
		velocity.X,
		0,
		velocity.Z
	).Magnitude

	local playbackSpeed = horizontalSpeed / config.ReferenceSpeed

	playbackSpeed = math.clamp(
		playbackSpeed,
		config.MinPlaybackSpeed,
		config.MaxPlaybackSpeed
	)

	track:AdjustSpeed(playbackSpeed)
end

--------------------------------------------------
-- UPDATE MOVEMENT
--------------------------------------------------

function AnimationController:UpdateMovement()

	if self.Destroyed then
		return false
	end

	if not self.Initialized then
		return false
	end

	if self.StunActive then
		return true
	end

	if self.HitReactionActive then
		return true
	end

	-- Charging owns the movement animation until released.
	if self.JumpHoldActive then
		return true
	end

	--------------------------------------------------
	-- ONE-SHOT
	--------------------------------------------------

	if self.OneShotActive then

		local track =
			self.OneShotTrack

		if track then

			if track.Length > 0 then

				local finished =
					track.TimePosition >=
					(track.Length - 0.03)

				if
					finished
					or not track.IsPlaying
				then

					if track.IsPlaying then

						track:Stop(
							self.OneShotFadeTime
								or DEFAULT_FADE
						)

					end

					local finishedState =
						self.OneShotState

					self:EndOneShot()

					--------------------------------------------------
					-- LAND FINISHED
					--------------------------------------------------

					if
						finishedState
						== "Land"
					then

						local currentState =
							self.MovementStateMachine:GetState()

						if
							currentState
							== MovementEnums.State.Land
						then

							if self.CharacterState:IsMoving() then

								self.MovementStateMachine:
									ForceTransition(
										MovementEnums.State.Walk
									)

							else

								self.MovementStateMachine:
									ForceTransition(
										MovementEnums.State.Idle
									)

							end

						end

					end

					return true

				end

			end

			return true

		end

		self:EndOneShot()

	end

	--------------------------------------------------
	-- CURRENT MOVEMENT STATE
	--------------------------------------------------

	local stateName =
		self:GetMovementAnimationState()

	if not stateName then
		return false
	end

	--------------------------------------------------
	-- NORMAL LANDING
	--
	-- Land is still a physical movement state,
	-- but Normal landings have no landing animation.
	--------------------------------------------------

	if
		stateName == "Land"
		and not self:ShouldPlayLandingAnimation()
	then

		local currentState =
			self.MovementStateMachine:GetState()

		if
			currentState ==
			MovementEnums.State.Land
		then

			if self.CharacterState:IsMoving() then

				self.MovementStateMachine:
					ForceTransition(
						MovementEnums.State.Walk
					)

			else

				self.MovementStateMachine:
					ForceTransition(
						MovementEnums.State.Idle
					)

			end

		end

		return true

	end

	--------------------------------------------------
	-- LANDING ANIMATION KEY
	--------------------------------------------------

	local animationKeyOverride =
		nil

	if stateName == "Land" then

		animationKeyOverride =
			self:GetLandingAnimationKey()

	end

	--------------------------------------------------
	-- DIRECTION
	--------------------------------------------------

	local direction =
		MovementEnums.Direction.None

	if
		stateName == "Walk"
		or stateName == "Sprint"
		or stateName == "Dash"
	then

		direction =
			self:GetMovementDirection()

	end

	--------------------------------------------------
	-- DASH WITHOUT INPUT
	--------------------------------------------------

	if
		stateName == "Dash"
		and direction ==
		MovementEnums.Direction.None
	then

		direction =
			MovementEnums.Direction.Forward

	end

	--------------------------------------------------
	-- NON-DIRECTIONAL STATES
	--------------------------------------------------

	if
		stateName == "Idle"
		or stateName == "Jump"
		or stateName == "Fall"
		or stateName == "Land"
	then

		direction =
			MovementEnums.Direction.None

	end

	--------------------------------------------------
	-- GET TRACK
	--------------------------------------------------

	local trackData,
		animationKey

	if animationKeyOverride then

		trackData =
			self.MovementTracks[stateName]
			and self.MovementTracks[stateName]
		[animationKeyOverride]

		animationKey =
			animationKeyOverride

	elseif stateName == "Idle" then

		animationKey =
			self:GetIdleAnimationKey()

		trackData =
			self.MovementTracks.Idle
			and self.MovementTracks.Idle
		[animationKey]

	else

		trackData,
			animationKey =
			self:GetMovementTrack(
				stateName,
				direction
			)

	end

	if not trackData then
		return false
	end

	local key =
		stateName
		.. ":"
		.. tostring(direction)
		.. ":"
		.. tostring(animationKey)

	--------------------------------------------------
	-- SAME TRACK ALREADY PLAYING
	--------------------------------------------------

	if
		self.CurrentKey == key
		and self.CurrentTrack
		and self.CurrentTrack.IsPlaying
	then

		self:UpdateMovementPlaybackSpeed()

		return true

	end

	--------------------------------------------------
	-- PLAY
	--------------------------------------------------

	local played = self:PlayMovementTrack(
		trackData,
		stateName,
		direction,
		animationKey
	)

	if played then
		self:UpdateMovementPlaybackSpeed()
	end

	return played

end

--------------------------------------------------
-- JUMP HOLD
--------------------------------------------------

function AnimationController:StartJumpHold()

	if self.Destroyed or not self.Initialized then
		return false
	end

	if self.StunActive or self.HitReactionActive then
		return false
	end

	local trackData =
		self.MovementTracks.JumpHold
		and self.MovementTracks.JumpHold.Default

	if not trackData or not trackData.Track then
		warn("[AnimationController] JumpHold track not found")
		return false
	end

	local track = trackData.Track

	if self.JumpHoldActive and track.IsPlaying then
		return true
	end

	-- End any protected movement animation.
	self:EndOneShot()

	-- Stop the current movement animation.
	self:StopCurrent(0)

	-- Start JumpHold from the beginning.
	track:Stop(0)
	track.TimePosition = 0

	local success = pcall(function()
		track:Play(
			trackData.FadeTime or DEFAULT_FADE,
			1,
			1
		)
	end)

	if not success then
		return false
	end

	self.CurrentTrack = track
	self.CurrentState = "JumpHold"
	self.CurrentDirection = MovementEnums.Direction.None
	self.CurrentKey = "JumpHold:Default"
	self.JumpHoldActive = true

	return true
end


function AnimationController:StopJumpHold()

	if not self.JumpHoldActive then
		return false
	end

	local trackData =
		self.MovementTracks.JumpHold
		and self.MovementTracks.JumpHold.Default

	local track = trackData and trackData.Track

	self.JumpHoldActive = false

	if track and track.IsPlaying then
		track:Stop(
			trackData.FadeTime or DEFAULT_FADE
		)
	end

	if self.CurrentTrack == track then
		self.CurrentTrack = nil
		self.CurrentState = nil
		self.CurrentDirection = MovementEnums.Direction.None
		self.CurrentKey = nil
	end

	-- Resume whichever normal animation matches
	-- the character's current movement state.
	if self.Initialized and not self.Destroyed then
		self:UpdateMovement()
	end

	return true
end

--------------------------------------------------
-- STATE CHANGED
--------------------------------------------------

function AnimationController:OnStateChanged()

	if self.Destroyed then
		return
	end

	if not self.Initialized then
		return
	end

	if self.OneShotActive then
		return
	end

	self:UpdateMovement()

end

--------------------------------------------------
-- CONNECT STATE SIGNAL
--------------------------------------------------

function AnimationController:ConnectStateSignal()

	if not self.MovementStateMachine then
		return false
	end

	local signalMethod =
		self.MovementStateMachine
		.GetStateChangedSignal

	if typeof(signalMethod) ~= "function" then
		return false
	end

	local success, signal =
		pcall(
			function()

				return self.MovementStateMachine:
				GetStateChangedSignal()

			end
		)

	if
		not success
		or not signal
	then

		return false

	end

	self.StateConnection =
		signal:Connect(
			function(
				newState,
				previousState
			)

				self:OnStateChanged()

			end
		)

	return true

end

--------------------------------------------------
-- HEARTBEAT
--------------------------------------------------

function AnimationController:StartHeartbeat()

	if self.HeartbeatConnection then
		return
	end

	self.HeartbeatConnection =
		RunService.Heartbeat:Connect(
			function()

				if self.Destroyed then
					return
				end

				if not self.Initialized then
					return
				end

				self:UpdateMovement()

			end
		)

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function AnimationController:Initialize()

	if self.Destroyed then
		return false
	end

	if self.Initialized then
		return false
	end

	if not self.Humanoid then
		return false
	end

	--------------------------------------------------
	-- FIND / CREATE ANIMATOR
	--------------------------------------------------

	self.Animator =
		self.Humanoid:
		FindFirstChildOfClass(
			"Animator"
		)

	if not self.Animator then

		self.Animator =
			Instance.new("Animator")

		self.Animator.Parent =
			self.Humanoid

	end

	--------------------------------------------------
	-- INITIALIZE MOVEMENT VFX
	--------------------------------------------------

	local character = self.Character

	if not character then
		warn("[AnimationController] Character reference missing")
		return false
	end

	local success, movementVFX = pcall(function()
		return MovementVFXController.new(character)
	end)

	if not success then
		warn(
			"[AnimationController] Failed to initialize movement VFX:",
			movementVFX
		)
		return false
	end

	self.MovementVFX = movementVFX

	--------------------------------------------------
	-- LOAD MOVEMENT
	--------------------------------------------------

	local movementLoaded =
		self:LoadMovementAnimations()

	if not movementLoaded then
		return false
	end

	--------------------------------------------------
	-- LOAD COMBAT
	--------------------------------------------------

	local combatLoaded =
		self:LoadCombatAnimations()

	if not combatLoaded then
		return false
	end

	--------------------------------------------------
	-- LOAD IMPACT
	--------------------------------------------------

	local impactLoaded =
		self:LoadImpactAnimations()

	if not impactLoaded then
		return false
	end

	--------------------------------------------------
	-- PRELOAD
	--------------------------------------------------

	self:PreloadAnimations()

	--------------------------------------------------
	-- INITIALIZED
	--------------------------------------------------

	self.Initialized =
		true

	--------------------------------------------------
	-- STATE SIGNAL
	--------------------------------------------------

	self:ConnectStateSignal()

	--------------------------------------------------
	-- HEARTBEAT
	--------------------------------------------------

	self:StartHeartbeat()

	--------------------------------------------------
	-- INITIAL MOVEMENT ANIMATION
	--------------------------------------------------

	self:UpdateMovement()

	return true

end

--------------------------------------------------
-- GET CURRENT MOVEMENT TRACK
--------------------------------------------------

function AnimationController:GetCurrentTrack()

	if self.Destroyed then
		return nil
	end

	return self.CurrentTrack

end

--------------------------------------------------
-- GET CURRENT MOVEMENT STATE
--------------------------------------------------

function AnimationController:GetCurrentState()

	if self.Destroyed then
		return nil
	end

	return self.CurrentState

end

--------------------------------------------------
-- GET CURRENT MOVEMENT DIRECTION
--------------------------------------------------

function AnimationController:GetCurrentDirection()

	if self.Destroyed then

		return MovementEnums.Direction.None

	end

	return self.CurrentDirection

end

--------------------------------------------------
-- IS MOVEMENT PLAYING
--------------------------------------------------

function AnimationController:IsPlaying()

	if self.Destroyed then
		return false
	end

	return
		self.CurrentTrack ~= nil
		and self.CurrentTrack.IsPlaying

end

--------------------------------------------------
-- IS MOVEMENT ONE-SHOT PLAYING
--------------------------------------------------

function AnimationController:IsOneShotPlaying()

	if self.Destroyed then
		return false
	end

	return self.OneShotActive

end

function AnimationController:IsStunAnimationPlaying()

	if self.Destroyed then
		return false
	end

	return self.StunActive == true
		and self.StunTrack ~= nil
		and self.StunTrack.Track ~= nil
		and self.StunTrack.Track.IsPlaying == true

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function AnimationController:Reset()

	if self.Destroyed then
		return false
	end

	self:StopJumpHold()

	self:EndOneShot()

	self:StopCurrent(0)

	self:StopCombatAnimation(0)

	self:StopStunAnimation()

	self.CurrentTrack =
		nil

	self.CurrentState =
		nil

	self.CurrentDirection =
		MovementEnums.Direction.None

	self.CurrentKey =
		nil

	if self.Initialized then
		self:UpdateMovement()
	end

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function AnimationController:Destroy()

	if self.Destroyed then
		return
	end

	--------------------------------------------------
	-- MOVEMENT VFX CLEANUP
	--------------------------------------------------

	self:DisconnectMovementMarkerConnections()

	if self.MovementVFX then
		self.MovementVFX:Destroy()
		self.MovementVFX = nil
	end
	--------------------------------------------------
	-- CONNECTIONS
	--------------------------------------------------

	if self.StateConnection then

		self.StateConnection:Disconnect()

		self.StateConnection =
			nil

	end

	if self.HeartbeatConnection then

		self.HeartbeatConnection:Disconnect()

		self.HeartbeatConnection =
			nil

	end

	--------------------------------------------------
	-- CURRENT MOVEMENT
	--------------------------------------------------

	if self.CurrentTrack then

		self.CurrentTrack:Stop(0)

		self.CurrentTrack =
			nil

	end

	--------------------------------------------------
	-- CURRENT COMBAT
	--------------------------------------------------

	if self.CurrentCombatTrack then

		self.CurrentCombatTrack:Stop(0)

		self.CurrentCombatTrack =
			nil

	end

	self.CurrentCombatName =
		nil

	self.CurrentCombatIndex =
		nil

	--------------------------------------------------
	-- MOVEMENT TRACKS
	--------------------------------------------------

	for _, stateTracks
		in pairs(self.MovementTracks)
	do

		for _, trackSet
			in pairs(stateTracks)
		do

			if trackSet then

				--------------------------------------------------
				-- SINGLE TRACK
				--------------------------------------------------

				if trackSet.Track then

					trackSet.Track:Stop(0)
					trackSet.Track:Destroy()

					--------------------------------------------------
					-- MULTIPLE TRACKS
					--------------------------------------------------

				elseif typeof(trackSet) == "table" then

					for _, trackData in ipairs(trackSet)
					do

						if
							trackData
							and trackData.Track
						then

							trackData.Track:Stop(0)
							trackData.Track:Destroy()

						end

					end

				end

			end

		end

	end

	--------------------------------------------------
	-- COMBAT TRACKS
	--------------------------------------------------

	for _, combatTracks
		in pairs(self.CombatTracks)
	do

		for _, trackSet
			in pairs(combatTracks)
		do

			if trackSet then

				--------------------------------------------------
				-- SINGLE TRACK
				--------------------------------------------------

				if trackSet.Track then

					trackSet.Track:Stop(0)
					trackSet.Track:Destroy()

					--------------------------------------------------
					-- MULTIPLE TRACKS
					--------------------------------------------------

				elseif typeof(trackSet) == "table" then

					for _, trackData
						in ipairs(trackSet)
					do

						if
							trackData
							and trackData.Track
						then

							trackData.Track:Stop(0)
							trackData.Track:Destroy()

						end

					end

				end

			end

		end

	end

	--------------------------------------------------
	-- HIT REACTION TRACKS
	--------------------------------------------------

	for _, trackData in pairs(self.HitReactionTracks) do

		if trackData and trackData.Track then

			trackData.Track:Stop(0)
			trackData.Track:Destroy()

		end

	end

	--------------------------------------------------
	-- STUN TRACK
	--------------------------------------------------

	if self.StunTrack and self.StunTrack.Track then

		self.StunTrack.Track:Stop(0)
		self.StunTrack.Track:Destroy()

	end

	self.StunTrack = nil
	self.StunActive = false

	table.clear(self.HitReactionTracks)

	--------------------------------------------------
	-- CLEAR TRACK TABLES
	--------------------------------------------------

	table.clear(
		self.MovementTracks
	)

	table.clear(
		self.CombatTracks
	)

	table.clear(
		self.AnimationCycles
	)

	--------------------------------------------------
	-- ANIMATION OBJECTS
	--------------------------------------------------

	for _, animation
		in ipairs(self.AnimationObjects)
	do

		if animation then
			animation:Destroy()
		end

	end

	table.clear(
		self.AnimationObjects
	)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		nil

	self.MovementStateMachine =
		nil

	self.Humanoid =
		nil

	self.Animator =
		nil

	--------------------------------------------------
	-- ONE-SHOT
	--------------------------------------------------

	self.OneShotTrack =
		nil

	self.OneShotState =
		nil

	self.OneShotActive =
		false

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Initialized =
		false

	self.Destroyed =
		true

end

return AnimationController