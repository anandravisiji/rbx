
-- AttackVFXController.lua
-- StarterPlayer.StarterPlayerScripts
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local Debris =
	game:GetService("Debris")

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local AttackVFXConfig =
	require(
		Shared:WaitForChild("AttackVFXConfig")
	)

--------------------------------------------------
-- ASSETS
--------------------------------------------------

local Assets =
	ReplicatedStorage:WaitForChild("Assets")

local VFXFolder =
	Assets:WaitForChild("VFX")

local FistFolder =
	VFXFolder:WaitForChild(
		AttackVFXConfig.AssetFolderName
	)

local TrailFolder =
	FistFolder:WaitForChild(
		AttackVFXConfig.TrailFolderName
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local AttackVFXController = {}

AttackVFXController.__index =
	AttackVFXController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function AttackVFXController.new()

	local self =
		setmetatable(
			{},
			AttackVFXController
		)

	self.CharacterSessions = {}

	self.Destroyed = false

	return self

end

--------------------------------------------------
-- GET CHARACTER ROOT
--------------------------------------------------

function AttackVFXController:GetRoot(character)

	if not character then
		return nil
	end

	return character:FindFirstChild(
		"HumanoidRootPart"
	)

end

--------------------------------------------------
-- GET CHARACTER SESSION
--------------------------------------------------

function AttackVFXController:GetSession(character)

	if self.Destroyed then
		return nil
	end

	return self.CharacterSessions[character]

end

--------------------------------------------------
-- CREATE SESSION
--------------------------------------------------

function AttackVFXController:CreateSession(character)

	if self.Destroyed then
		return nil
	end

	if not character or not character:IsA("Model") then
		return nil
	end

	local session =
		self.CharacterSessions[character]

	if session then
		return session
	end

	session = {
		Trails = {},
		TrailsActive = false,
	}

	self.CharacterSessions[character] =
		session

	return session

end

--------------------------------------------------
-- GET TRAIL LIFETIME
--------------------------------------------------

function AttackVFXController:GetTrailLifetime(
	trailPart
)

	local lifetime = 0

	for _, descendant in
		ipairs(
			trailPart:GetDescendants()
		)
	do

		if descendant:IsA("Trail") then

			lifetime =
				math.max(
					lifetime,
					descendant.Lifetime
				)

		end

	end

	return lifetime

end

--------------------------------------------------
-- ATTACH LIMB TRAIL
--------------------------------------------------

function AttackVFXController:AttachLimbTrail(
	character,
	session,
	templateName,
	characterPartName
)

	local limb =
		character:FindFirstChild(
			characterPartName
		)

	if not limb or not limb:IsA("BasePart") then
		return false
	end

	local template =
		TrailFolder:FindFirstChild(
			templateName
		)

	if not template or not template:IsA("BasePart") then
		warn(
			"[AttackVFX] Missing trail template:",
			templateName
		)

		return false
	end

	--------------------------------------------------
	-- CLONE TEMPLATE
	--------------------------------------------------

	local trailPart =
		template:Clone()

	trailPart.Name =
		"AttackVFX_" .. templateName

	trailPart.CFrame =
		limb.CFrame

	trailPart.Anchored =
		false

	trailPart.Massless =
		true

	trailPart.CanCollide =
		false

	trailPart.CanTouch =
		false

	trailPart.CanQuery =
		false

	trailPart.Transparency =
		1

	--------------------------------------------------
	-- DISABLE TRAILS INITIALLY
	--------------------------------------------------

	for _, descendant in
		ipairs(
			trailPart:GetDescendants()
		)
	do

		if descendant:IsA("Trail") then

			descendant.Enabled =
				false

		end

	end

	--------------------------------------------------
	-- PARENT
	--------------------------------------------------

	trailPart.Parent =
		character

	--------------------------------------------------
	-- WELD TO LIMB
	--------------------------------------------------

	local weld =
		Instance.new("WeldConstraint")

	weld.Part0 =
		limb

	weld.Part1 =
		trailPart

	weld.Parent =
		trailPart

	--------------------------------------------------
	-- STORE
	--------------------------------------------------

	table.insert(
		session.Trails,
		trailPart
	)

	return true

end

--------------------------------------------------
-- START TRAILS
--------------------------------------------------

function AttackVFXController:StartTrails(character)

	if self.Destroyed then
		return false
	end

	if not character or not character.Parent then
		return false
	end

	local session =
		self:CreateSession(character)

	if not session then
		return false
	end

	--------------------------------------------------
	-- ALREADY ACTIVE
	--------------------------------------------------

	if session.TrailsActive then
		return true
	end

	--------------------------------------------------
	-- CREATE TRAIL ATTACHMENTS
	--------------------------------------------------

	if #session.Trails == 0 then

		for _, trailData in
			ipairs(
				AttackVFXConfig.TrailParts
			)
		do

			self:AttachLimbTrail(
				character,
				session,
				trailData.TemplateName,
				trailData.CharacterPartName
			)

		end

	end

	--------------------------------------------------
	-- ENABLE TRAILS
	--------------------------------------------------

	local enabledCount = 0

	for _, trailPart in
		ipairs(
			session.Trails
		)
	do

		if trailPart.Parent then

			for _, descendant in
				ipairs(
					trailPart:GetDescendants()
				)
			do

				if descendant:IsA("Trail") then

					descendant.Enabled =
						true

					enabledCount += 1

				end

			end

		end

	end

	session.TrailsActive =
		true

	return enabledCount > 0

end

--------------------------------------------------
-- STOP TRAILS
--------------------------------------------------

function AttackVFXController:StopTrails(character)

	if self.Destroyed then
		return false
	end

	local session =
		self:GetSession(character)

	if not session then
		return false
	end

	if not session.TrailsActive then
		return true
	end

	local cleanupLifetime = 0

	--------------------------------------------------
	-- DISABLE TRAILS
	--------------------------------------------------

	for _, trailPart in
		ipairs(
			session.Trails
		)
	do

		if trailPart.Parent then

			cleanupLifetime =
				math.max(
					cleanupLifetime,
					self:GetTrailLifetime(
						trailPart
					)
				)

			for _, descendant in
				ipairs(
					trailPart:GetDescendants()
				)
			do

				if descendant:IsA("Trail") then

					descendant.Enabled =
						false

				end

			end

		end

	end

	session.TrailsActive =
		false

	--------------------------------------------------
	-- ALLOW EXISTING TRAIL SEGMENTS TO FADE
	--------------------------------------------------

	local oldTrails =
		session.Trails

	session.Trails = {}

	local cleanupDelay =
		cleanupLifetime + 0.1

	for _, trailPart in
		ipairs(
			oldTrails
		)
	do

		if trailPart.Parent then

			Debris:AddItem(
				trailPart,
				cleanupDelay
			)

		end

	end

	return true

end

--------------------------------------------------
-- PREPARE EFFECT MODEL
--------------------------------------------------

function AttackVFXController:PrepareEffectModel(
	template,
	targetCFrame,
	effectName
)

	if not template or not template:IsA("BasePart") then
		return nil
	end

	--------------------------------------------------
	-- CREATE MODEL WRAPPER
	--------------------------------------------------

	local effectModel =
		Instance.new("Model")

	effectModel.Name =
		"AttackVFX_" .. effectName

	local effectRoot =
		template:Clone()

	effectRoot.Parent =
		effectModel

	effectModel.PrimaryPart =
		effectRoot

	--------------------------------------------------
	-- PREPARE ALL PARTS
	--------------------------------------------------

	for _, descendant in
		ipairs(
			effectModel:GetDescendants()
		)
	do

		if descendant:IsA("BasePart") then

			descendant.Anchored =
				true

			descendant.CanCollide =
				false

			descendant.CanTouch =
				false

			descendant.CanQuery =
				false

		end

	end

	--------------------------------------------------
	-- POSITION COMPLETE EFFECT
	--
	-- PrimaryPart preserves the relative transforms
	-- of its descendant parts when the model moves.
	--------------------------------------------------

	effectModel:PivotTo(
		targetCFrame
	)

	effectModel.Parent =
		workspace

	return effectModel

end

--------------------------------------------------
-- PLAY ATTACK EFFECT
--------------------------------------------------

function AttackVFXController:PlayAttack(
	character,
	attackIndex
)

	if self.Destroyed then
		return false
	end

	if not character or not character.Parent then
		return false
	end

	local root =
		self:GetRoot(character)

	if not root then
		return false
	end

	--------------------------------------------------
	-- GET EFFECT NAME
	--------------------------------------------------

	local effectName =
		AttackVFXConfig.AttackEffects[attackIndex]

	if not effectName then
		return false
	end

	local template =
		FistFolder:FindFirstChild(
			effectName
		)

	if not template then

		warn(
			"[AttackVFX] Missing attack effect:",
			effectName
		)

		return false

	end

	--------------------------------------------------
	-- POSITION
	--------------------------------------------------

	local targetCFrame =
		root.CFrame *
		AttackVFXConfig.AttackOffset

	--------------------------------------------------
	-- CREATE EFFECT
	--------------------------------------------------

	local effectModel =
		self:PrepareEffectModel(
			template,
			targetCFrame,
			effectName
		)

	if not effectModel then
		return false
	end

	--------------------------------------------------
	-- CLEANUP
	--------------------------------------------------

	Debris:AddItem(
		effectModel,
		math.min(
			AttackVFXConfig.AttackEffectLifetime,
			AttackVFXConfig.MaxEffectLifetime
		)
	)

	return true

end

--------------------------------------------------
-- GET SHOCKWAVE LIFETIME
--------------------------------------------------

function AttackVFXController:GetShockwaveLifetime(
	effect
)

	local lifetime = 0

	for _, descendant in
		ipairs(
			effect:GetDescendants()
		)
	do

		if descendant:IsA("ParticleEmitter") then

			lifetime =
				math.max(
					lifetime,
					descendant.Lifetime.Max
				)

		end

	end

	return lifetime

end

--------------------------------------------------
-- PLAY SHOCKWAVE
--------------------------------------------------

function AttackVFXController:PlayShockwave(character)

	if self.Destroyed then
		return false
	end

	if not character or not character.Parent then
		return false
	end

	local root =
		self:GetRoot(character)

	if not root then
		return false
	end

	--------------------------------------------------
	-- GET TEMPLATE
	--------------------------------------------------

	local template =
		FistFolder:FindFirstChild(
			AttackVFXConfig.ShockwaveName
		)

	if not template or not template:IsA("BasePart") then

		warn(
			"[AttackVFX] Missing Shockwave asset"
		)

		return false

	end

	--------------------------------------------------
	-- CLONE
	--------------------------------------------------

	local shockwave =
		template:Clone()

	shockwave.Name =
		"AttackVFX_Shockwave"

	shockwave.Anchored =
		true

	shockwave.CanCollide =
		false

	shockwave.CanTouch =
		false

	shockwave.CanQuery =
		false

	--------------------------------------------------
	-- POSITION
	--------------------------------------------------

	shockwave.CFrame =
		root.CFrame *
		AttackVFXConfig.ShockwaveOffset

	shockwave.Parent =
		workspace

	--------------------------------------------------
	-- EMIT
	--------------------------------------------------

	for _, descendant in
		ipairs(
			shockwave:GetDescendants()
		)
	do

		if descendant:IsA("ParticleEmitter") then

			descendant:Emit(
				AttackVFXConfig.ShockwaveEmitCount
			)

		end

	end

	--------------------------------------------------
	-- CLEANUP
	--------------------------------------------------

	local lifetime =
		self:GetShockwaveLifetime(
			shockwave
		)

	local cleanupDelay =
		math.min(
			lifetime +
			AttackVFXConfig.ShockwaveLifetimePadding,

			AttackVFXConfig.MaxEffectLifetime
		)

	Debris:AddItem(
		shockwave,
		cleanupDelay
	)

	return true

end

--------------------------------------------------
-- CLEANUP CHARACTER
--------------------------------------------------

function AttackVFXController:Cleanup(character)

	if self.Destroyed then
		return false
	end

	local session =
		self:GetSession(character)

	if not session then
		return false
	end

	--------------------------------------------------
	-- REMOVE TRAILS
	--------------------------------------------------

	for _, trailPart in
		ipairs(
			session.Trails
		)
	do

		if trailPart.Parent then
			trailPart:Destroy()
		end

	end

	--------------------------------------------------
	-- REMOVE SESSION
	--------------------------------------------------

	self.CharacterSessions[character] =
		nil

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function AttackVFXController:Destroy()

	if self.Destroyed then
		return
	end

	for character in
		pairs(
			self.CharacterSessions
		)
	do

		self:Cleanup(character)

	end

	self.CharacterSessions = {}

	self.Destroyed = true

end

return AttackVFXController
