-- NPCAnimationController.lua
-- ServerScriptService.NPC.Modules
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

--------------------------------------------------
-- ANIMATION LIBRARY
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local AnimationLibrary =
	require(
		Shared:WaitForChild("AnimationLibrary")
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local NPCAnimationController = {}
NPCAnimationController.__index = NPCAnimationController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function NPCAnimationController.new(
	npcState,
	npcStateMachine,
	npcCombatController,
	npcImpactController
)
	assert(npcState, "NPCAnimationController requires NPCState")
	assert(npcStateMachine, "NPCAnimationController requires NPCStateMachine")
	assert(npcCombatController, "NPCAnimationController requires NPCCombatController")
	assert(npcImpactController, "NPCAnimationController requires NPCImpactController")

	local self = setmetatable({}, NPCAnimationController)

	self.NPCState = npcState
	self.NPCStateMachine = npcStateMachine
	self.NPCCombatController = npcCombatController
	self.NPCImpactController = npcImpactController

	self.Humanoid = npcState.Humanoid
	self.Animator = nil

	self.Tracks = {}

	self.CurrentBaseAnimation = nil
	self.CurrentActionAnimation = nil

	self.LastAttackIndex = 0
	self.Destroyed = false

	--------------------------------------------------
	-- ANIMATOR
	--------------------------------------------------

	self.Animator =
		self.Humanoid:FindFirstChildOfClass("Animator")

	if not self.Animator then
		self.Animator = Instance.new("Animator")
		self.Animator.Parent = self.Humanoid
	end

	--------------------------------------------------
	-- LOAD ANIMATIONS
	--------------------------------------------------

	self:LoadAnimations()

	return self
end

--------------------------------------------------
-- LOAD ONE ANIMATION
--------------------------------------------------

function NPCAnimationController:LoadAnimation(key, data)
	if not data
		or not data.AnimationId
		or data.AnimationId == ""
	then
		return nil
	end

	local animation = Instance.new("Animation")
	animation.AnimationId = data.AnimationId

	local success, track = pcall(function()
		return self.Animator:LoadAnimation(animation)
	end)

	animation:Destroy()

	if not success then
		warn(
			"[NPCAnimationController] Failed to load:",
			key,
			track
		)
		return nil
	end

	track.Looped = data.Looped == true

	if data.Priority then
		track.Priority = data.Priority
	end

	self.Tracks[key] = {
		Track = track,
		FadeTime = data.FadeTime or 0.1,
	}

	return track
end

--------------------------------------------------
-- LOAD ANIMATIONS
--------------------------------------------------

function NPCAnimationController:LoadAnimations()
	--------------------------------------------------
	-- MOVEMENT
	--------------------------------------------------

	self:LoadAnimation(
		"Idle",
		AnimationLibrary.Movement.Idle.Combat
	)

	self:LoadAnimation(
		"Walk",
		AnimationLibrary.Movement.Walk.Forward
	)

	self:LoadAnimation(
		"Sprint",
		AnimationLibrary.Movement.Sprint.Forward
	)

	--------------------------------------------------
	-- ATTACKS
	--------------------------------------------------

	for index, data in pairs(
		AnimationLibrary.Combat.Attack
		) do
		self:LoadAnimation(
			"Attack" .. index,
			data
		)
	end

	--------------------------------------------------
	-- BLOCK
	--------------------------------------------------

	self:LoadAnimation(
		"BlockIdle",
		AnimationLibrary.Combat.Block.Idle
	)

	self:LoadAnimation(
		"BlockMoving",
		AnimationLibrary.Combat.Block.Moving
	)

	self:LoadAnimation(
		"Parry",
		AnimationLibrary.Combat.Parry.Default
	)
	
	--------------------------------------------------
	-- HIT REACTIONS
	--------------------------------------------------

	for index, data in pairs(AnimationLibrary.Hit) do
		self:LoadAnimation(
			"Hit" .. index,
			data
		)
	end


	--------------------------------------------------
	-- STUN
	--------------------------------------------------

	self:LoadAnimation(
		"Stun",
		AnimationLibrary.Stunned.Loop
	)
end

--------------------------------------------------
-- GET TRACK
--------------------------------------------------

function NPCAnimationController:GetTrack(key)
	local entry = self.Tracks[key]
	return entry and entry.Track
end

--------------------------------------------------
-- STOP ACTION ANIMATIONS
--------------------------------------------------

function NPCAnimationController:StopActionAnimations(exceptKey)
	for key, entry in pairs(self.Tracks) do
		local isAction =
			string.match(key, "^Attack")
			or string.match(key, "^Hit%d+$")
			or key == "Stun"
			or key == "BlockIdle"
			or key == "BlockMoving"
			or key == "Parry"

		if key ~= exceptKey and isAction then
			if entry.Track.IsPlaying then
				entry.Track:Stop(entry.FadeTime)
			end
		end
	end
end

--------------------------------------------------
-- PLAY ANIMATION
--------------------------------------------------

function NPCAnimationController:Play(key, restart)
	if self.Destroyed then
		return false
	end

	local entry = self.Tracks[key]

	if not entry then
		return false
	end

	local track = entry.Track

	if track.IsPlaying then
		if not restart then
			return true
		end

		track:Stop(0)
	end

	if restart then
		track.TimePosition = 0
	end

	track:Play(
		entry.FadeTime,
		1,
		1
	)

	return true
end

--------------------------------------------------
-- STOP BASE ANIMATIONS
--------------------------------------------------

function NPCAnimationController:StopBaseAnimations(exceptKey)
	for _, key in ipairs({
		"Idle",
		"Walk",
		"Sprint",
		}) do
		if key ~= exceptKey then
			local entry = self.Tracks[key]

			if entry and entry.Track.IsPlaying then
				entry.Track:Stop(entry.FadeTime)
			end
		end
	end
end

--------------------------------------------------
-- PLAY ATTACK
--------------------------------------------------

function NPCAnimationController:PlayAttack(comboIndex)
	if self.Destroyed
		or self.NPCImpactController:IsStunned()
	then
		return false
	end

	local key = "Attack" .. comboIndex

	if not self:GetTrack(key) then
		warn(
			"[NPCAnimationController] Missing attack animation:",
			comboIndex
		)
		return false
	end

	self:StopBaseAnimations()
	self:StopActionAnimations(key)

	self.CurrentBaseAnimation = nil
	self.CurrentActionAnimation = key
	self.LastAttackIndex = comboIndex

	return self:Play(key)
end

--------------------------------------------------
-- PLAY HIT REACTION
--------------------------------------------------

function NPCAnimationController:PlayHitReaction(hitIndex, hitInfo)
	if self.Destroyed then
		return false
	end

	if not self.NPCState:IsAlive() then
		return false
	end

	if type(hitIndex) ~= "number"
		or hitIndex % 1 ~= 0
		or hitIndex < 1
		or hitIndex > 6 then
		return false
	end

	local key = "Hit" .. hitIndex

	if not self:GetTrack(key) then
		warn(
			"[NPCAnimationController] Missing hit reaction:",
			key
		)
		return false
	end

	--------------------------------------------------
	-- INTERRUPT ATTACK
	--------------------------------------------------

	if self.NPCCombatController.Attacking then
		self.NPCCombatController:CancelAttack()
	end

	--------------------------------------------------
	-- STOP PREVIOUS ANIMATIONS
	--------------------------------------------------

	self:StopBaseAnimations()
	self:StopActionAnimations(key)

	self.CurrentBaseAnimation = nil
	self.CurrentActionAnimation = key

	--------------------------------------------------
	-- PLAY / RESTART HIT REACTION
	--------------------------------------------------

	return self:Play(key, true)
end


--------------------------------------------------
-- UPDATE MOVEMENT WHILE BLOCKING
--------------------------------------------------

function NPCAnimationController:UpdateBlockingMovement()
	if self.Destroyed then
		return
	end

	local rootPart = self.Humanoid.RootPart
	local horizontalSpeed = 0

	if rootPart then
		local velocity = rootPart.AssemblyLinearVelocity

		horizontalSpeed = Vector3.new(
			velocity.X,
			0,
			velocity.Z
		).Magnitude
	end

	local key =
		horizontalSpeed > 0.5 and "Walk" or "Idle"

	local currentTrack = self:GetTrack(key)

	if self.CurrentBaseAnimation == key
		and currentTrack
		and currentTrack.IsPlaying
	then
		return
	end

	self:StopBaseAnimations(key)

	self.CurrentBaseAnimation = key

	self:Play(key)
end

--------------------------------------------------
-- PLAY BLOCK
--------------------------------------------------

function NPCAnimationController:PlayBlock()
	if self.Destroyed
		or self.NPCImpactController:IsStunned()
		or self.NPCCombatController.Attacking
	then
		return false
	end

	local rootPart = self.Humanoid.RootPart

	local horizontalSpeed = 0

	if rootPart then
		local velocity = rootPart.AssemblyLinearVelocity

		horizontalSpeed = Vector3.new(
			velocity.X,
			0,
			velocity.Z
		).Magnitude
	end

	local isMoving = horizontalSpeed > 0.5

	local key =
		isMoving and "BlockMoving" or "BlockIdle"

	local track = self:GetTrack(key)

	if not track then
		warn(
			"[NPCAnimationController] Missing block animation:",
			key
		)
		return false
	end

	-- Keep the correct block animation playing.
	if self.CurrentActionAnimation == key
		and track.IsPlaying
	then
		return true
	end

	-- Stop other action animations, but preserve movement.
	self:StopActionAnimations(key)

	self.CurrentActionAnimation = key

	return self:Play(key)
end

function NPCAnimationController:PlayParry()
	if self.Destroyed
		or not self.NPCState:IsAlive()
		or self.NPCImpactController:IsStunned()
	then
		return false
	end

	if not self:GetTrack("Parry") then
		warn("[NPCAnimationController] Missing parry animation")
		return false
	end

	self:StopActionAnimations("Parry")

	self.CurrentActionAnimation = "Parry"

	return self:Play("Parry", true)
end

--------------------------------------------------
-- UPDATE MOVEMENT
--------------------------------------------------

function NPCAnimationController:UpdateMovement()
	if self.Destroyed then
		return
	end

	if self.NPCImpactController:IsStunned() then
		return
	end

	if self.NPCCombatController.Attacking then
		return
	end

	if self.NPCState.Model:GetAttribute("IsBlocking") == true then
		return
	end

	if self.CurrentActionAnimation then
		local actionTrack =
			self:GetTrack(self.CurrentActionAnimation)

		if actionTrack and actionTrack.IsPlaying then
			return
		end

		self.CurrentActionAnimation = nil
	end

	local state = self.NPCStateMachine:GetState()
	local key = "Idle"

	if state == "Chasing"
		or state == "Wandering"
		or state == "Returning"
	then
		key = "Walk"
	end

	if self.CurrentBaseAnimation == key then
		local currentTrack = self:GetTrack(key)

		if currentTrack and currentTrack.IsPlaying then
			return
		end
	end

	self:StopBaseAnimations(key)

	self.CurrentBaseAnimation = key

	self:Play(key)
end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function NPCAnimationController:Update()
	if self.Destroyed then
		return
	end

	if not self.NPCState:IsAlive() then
		return
	end

	--------------------------------------------------
	-- STUN
	--------------------------------------------------

	if self.NPCImpactController:IsStunned() then

		--------------------------------------------------
		-- LET HIT REACTION FINISH FIRST
		--------------------------------------------------

		local currentAction =
			self.CurrentActionAnimation

		local isHitReaction =
			string.match(currentAction or "", "^Hit%d+$") ~= nil

		if isHitReaction then
			local hitTrack =
				self:GetTrack(currentAction)

			if hitTrack and hitTrack.IsPlaying then
				return
			end

			-- Hit reaction finished.
			self.CurrentActionAnimation = nil
		end

		--------------------------------------------------
		-- START STUN ANIMATION
		--------------------------------------------------

		if self.CurrentActionAnimation ~= "Stun" then
			self:StopBaseAnimations()
			self:StopActionAnimations("Stun")

			self.CurrentBaseAnimation = nil
			self.CurrentActionAnimation = "Stun"

			self:Play("Stun")
		end

		return
	end

	--------------------------------------------------
	-- END STUN ANIMATION
	--------------------------------------------------

	if self.CurrentActionAnimation == "Stun" then
		local stunTrack = self:GetTrack("Stun")

		if stunTrack and stunTrack.IsPlaying then
			stunTrack:Stop(0.1)
		end

		self.CurrentActionAnimation = nil
	end

	--------------------------------------------------
	-- PARRY ANIMATION
	--------------------------------------------------

	if self.CurrentActionAnimation == "Parry" then
		local parryTrack = self:GetTrack("Parry")

		if parryTrack and parryTrack.IsPlaying then
			return
		end

		-- Parry animation finished. The normal block
		-- animation can resume below if the NPC is guarding.
		self.CurrentActionAnimation = nil
	end
	
	--------------------------------------------------
	-- ATTACK ANIMATION
	--------------------------------------------------

	if self.NPCCombatController.Attacking then
		local comboIndex =
			self.NPCCombatController.CurrentAttackIndex

		local expectedKey = "Attack" .. comboIndex

		if self.CurrentActionAnimation ~= expectedKey then
			self:PlayAttack(comboIndex)
		end

		return
	end

	--------------------------------------------------
	-- BLOCK ANIMATION
	--------------------------------------------------

	local isBlocking =
		self.NPCState.Model:GetAttribute("IsBlocking") == true

	local currentAction = self.CurrentActionAnimation

	local isBlockAnimation =
		currentAction == "BlockIdle"
		or currentAction == "BlockMoving"
	
	if isBlocking then
		self:UpdateBlockingMovement()
		self:PlayBlock()
		return
	end

	--------------------------------------------------
	-- END BLOCK ANIMATION
	--------------------------------------------------

	if isBlockAnimation then
		local blockTrack = self:GetTrack(currentAction)

		if blockTrack and blockTrack.IsPlaying then
			blockTrack:Stop(0.1)
		end

		self.CurrentActionAnimation = nil
	end

	--------------------------------------------------
	-- FINISHED ACTION
	--------------------------------------------------

	if self.CurrentActionAnimation then
		local track =
			self:GetTrack(self.CurrentActionAnimation)

		if track and track.IsPlaying then
			return
		end

		self.CurrentActionAnimation = nil
	end

	--------------------------------------------------
	-- MOVEMENT / IDLE
	--------------------------------------------------

	self:UpdateMovement()
end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function NPCAnimationController:Destroy()
	if self.Destroyed then
		return
	end

	for _, entry in pairs(self.Tracks) do
		if entry.Track.IsPlaying then
			entry.Track:Stop(0)
		end

		entry.Track:Destroy()
	end

	table.clear(self.Tracks)

	self.NPCState = nil
	self.NPCStateMachine = nil
	self.NPCCombatController = nil
	self.NPCImpactController = nil
	self.Humanoid = nil
	self.Animator = nil

	self.Destroyed = true
end

return NPCAnimationController