-- JumpVFXController.luau
-- ReplicatedStorage.Shared.CharacterVFX
-- Handles local and remote jump charge / takeoff visuals.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MovementConfig = require(Shared:WaitForChild("MovementConfig"))
local LandingVFXController = require(
	Shared:WaitForChild("CharacterVFX"):WaitForChild("LandingVFXController")
)

local VFXAssets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("VFX")
local JumpHoldAssets = VFXAssets:WaitForChild("JumpHold")
local JumpAssets = VFXAssets:WaitForChild("Jump")

local JumpVFXController = {}
JumpVFXController.__index = JumpVFXController

local CHARGE_DURATION = MovementConfig.Jump.ChargeTime or 1
local PULL_RING_MIN_LIFETIME = 0.3
local PULL_RING_MAX_LIFETIME = 0.8
local PULL_RING_EMIT_INTERVAL = 0.4
local SPIRAL_START_ALPHA = 0.5
local DISSIPATION_START_ALPHA = 0.85
local SPIRAL_FADE_DURATION = 1

local function findDescendant(root, name, className)
	if not root then
		return nil
	end
	for _, item in root:GetDescendants() do
		if item.Name == name and (not className or item:IsA(className)) then
			return item
		end
	end
	return nil
end

local function setPartForVFX(part, name)
	part.Name = name
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.CastShadow = false
end

local function setEmitterEnabled(attachment, enabled, rate)
	if not attachment then
		return
	end
	for _, item in attachment:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Enabled = enabled
			if rate ~= nil then
				item.Rate = rate
			end
		end
	end
end

local function getBeams(root)
	local beams = {}
	for _, item in root:GetDescendants() do
		if item:IsA("Beam") then
			table.insert(beams, item)
		end
	end
	return beams
end

local function scaleNumberSequence(sequence, scale)
	local keypoints = {}
	for _, keypoint in sequence.Keypoints do
		table.insert(
			keypoints,
			NumberSequenceKeypoint.new(
				keypoint.Time,
				keypoint.Value * scale,
				keypoint.Envelope * scale
			)
		)
	end
	return NumberSequence.new(keypoints)
end

local function intensifyTransparency(sequence, intensity)
	local keypoints = {}
	for _, keypoint in sequence.Keypoints do
		table.insert(
			keypoints,
			NumberSequenceKeypoint.new(
				keypoint.Time,
				math.clamp(keypoint.Value * (1 - 0.45 * intensity), 0, 1),
				keypoint.Envelope
			)
		)
	end
	return NumberSequence.new(keypoints)
end

function JumpVFXController.new(character)
	local self = setmetatable({}, JumpVFXController)
	self.Character = character
	self.Humanoid = character and character:FindFirstChildOfClass("Humanoid")
	self.RootPart = character and character:FindFirstChild("HumanoidRootPart")
	self.Active = false
	self.Destroyed = false
	self.ChargeStartedAt = 0
	self.ChargeUsesServerTime = false
	self.ChargeDuration = CHARGE_DURATION
	self.GroundEmissionTriggered = false
	self.PullRingPart = nil
	self.GroundEmissionBaseRates = {}
	self.GroundEmissionNextEmitAt = {}
	self.DissipationEmitterBase = {}
	self.FadingPullRingPart = nil
	self.PullRingRotation = CFrame.identity
	self.SpiralPart = nil
	self.SpiralBaseRotation = CFrame.identity
	self.SpiralBeamBase = {}
	self.DissipationHolder = nil
	self.GroundEmissionAttachment = nil
	self.DissipationAttachment = nil
	self.JumpDust = LandingVFXController.new({ Character = character })
	self.LastPullEmitAt = 0
	self.SpiralRotation = 0
	self.SpiralBeams = {}
	self.SpiralFading = false
	self.FullChargeTriggered = false
	self.CleanupToken = 0
	self.RumbleBindingName = "FDH_JumpChargeRumble"
	return self
end

function JumpVFXController:GetGroundResult()
	local character = self.Character
	local root = self.RootPart
	if not character or not root then
		return nil
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true

	local humanoid = self.Humanoid
	local reach = (humanoid and humanoid.HipHeight or 2) + root.Size.Y / 2 + 3
	return workspace:Raycast(root.Position + Vector3.new(0, 1, 0), Vector3.new(0, -reach, 0), params)
end

function JumpVFXController:GetGroundCFrame()
	local root = self.RootPart
	if not root then
		return nil
	end

	local result = self:GetGroundResult()
	local position
	if result then
		position = result.Position + result.Normal * 0.04
	else
		position = root.Position - Vector3.new(0, (self.Humanoid and self.Humanoid.HipHeight or 2) + root.Size.Y / 2, 0)
	end
	return CFrame.new(position)
end

function JumpVFXController:CreateDissipationHolder()
	local template = JumpHoldAssets:FindFirstChild("EnergyDecipate")
		or JumpHoldAssets:FindFirstChild("EnergyDissipate")
	if not template then
		warn("[JumpVFX] JumpHold.EnergyDecipate folder is missing")
		return
	end

	local holder = Instance.new("Part")
	holder.Name = "JumpEnergyDissipationHolder"
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.CastShadow = false
	holder.CFrame = self:GetGroundCFrame() or CFrame.new(self.RootPart.Position)
	holder.Parent = workspace
	self.DissipationHolder = holder

	for _, child in template:GetChildren() do
		if child:IsA("Attachment") then
			local clone = child:Clone()
			clone.Parent = holder
			if child.Name == "GroundEmission" then
				self.GroundEmissionAttachment = clone
			elseif child.Name == "Decipation" or child.Name == "Dissipation" then
				self.DissipationAttachment = clone
			end
			setEmitterEnabled(clone, false)

			for _, emitter in clone:GetDescendants() do
				if emitter:IsA("ParticleEmitter") then
					if child.Name == "GroundEmission" then
						self.GroundEmissionBaseRates[emitter] = math.max(emitter.Rate, 8)
					elseif child.Name == "Decipation" or child.Name == "Dissipation" then
						self.DissipationEmitterBase[emitter] = {
							Rate = math.max(emitter.Rate, 8),
							Speed = emitter.Speed,
							Size = emitter.Size,
							Transparency = emitter.Transparency,
							LightEmission = emitter.LightEmission,
						}
					end
				end
			end
		end
	end
end

function JumpVFXController:StartCharge(serverStartTime)
	if self.Destroyed or self.Active then
		return false
	end
	if not self.Character or not self.RootPart then
		return false
	end

	self.Active = true
	self.ChargeUsesServerTime = typeof(serverStartTime) == "number"
	self.ChargeStartedAt = self.ChargeUsesServerTime and serverStartTime or os.clock()
	self.LastPullEmitAt = 0
	self.SpiralRotation = 0
	self.SpiralFading = false
	self.FullChargeTriggered = false
	self.GroundEmissionTriggered = false
	self.GroundEmissionBaseRates = {}
	self.GroundEmissionNextEmitAt = {}
	self.DissipationEmitterBase = {}
	self.CleanupToken += 1

	local pullTemplate = JumpHoldAssets:FindFirstChild("PullRing")
	if pullTemplate and pullTemplate:IsA("BasePart") then
		local part = pullTemplate:Clone()
		setPartForVFX(part, "JumpPullRing_Active")
		self.PullRingRotation = pullTemplate.CFrame.Rotation
		part.CFrame = (self:GetGroundCFrame() or CFrame.new(self.RootPart.Position))
			* self.PullRingRotation
		part.Parent = workspace
		self.PullRingPart = part
		local emitter = part:FindFirstChildWhichIsA("ParticleEmitter", true)
		if emitter then
			emitter.Enabled = false
			emitter.Rate = 0
			emitter.Lifetime = NumberRange.new(PULL_RING_MAX_LIFETIME)
			emitter:Emit(1)
			self.LastPullEmitAt = os.clock()
		else
			warn("[JumpVFX] PullRing has no ParticleEmitter")
		end
	else
		warn("[JumpVFX] JumpHold.PullRing BasePart is missing")
	end

	local spiralTemplate = JumpHoldAssets:FindFirstChild("EnergySpiral")
	if spiralTemplate and spiralTemplate:IsA("BasePart") then
		local part = spiralTemplate:Clone()
		setPartForVFX(part, "JumpEnergySpiral_Active")
		self.SpiralBaseRotation = spiralTemplate.CFrame.Rotation
		part.CFrame = (self:GetGroundCFrame() or CFrame.new(self.RootPart.Position))
			* self.SpiralBaseRotation
		part.Parent = workspace
		self.SpiralPart = part
		self.SpiralBeams = getBeams(part)
		self.SpiralBeamBase = {}
		for _, beam in self.SpiralBeams do
			beam.Enabled = false
			self.SpiralBeamBase[beam] = {
				Width0 = beam.Width0,
				Width1 = beam.Width1,
				Transparency = beam.Transparency,
				LightEmission = beam.LightEmission,
			}
		end
	else
		warn("[JumpVFX] JumpHold.EnergySpiral BasePart is missing")
	end

	self:CreateDissipationHolder()
	return true
end

function JumpVFXController:UpdateCharge(alpha, deltaTime)
	if self.Destroyed or not self.Active then
		return
	end

	alpha = math.clamp(alpha or 0, 0, 1)
	deltaTime = deltaTime or 0

	local groundCFrame = self:GetGroundCFrame()
	if groundCFrame then
		if self.PullRingPart then
			self.PullRingPart.CFrame = groundCFrame * self.PullRingRotation
		end
		if self.DissipationHolder then
			self.DissipationHolder.CFrame = groundCFrame
		end
	end

	-- PullRing runs continuously from the start of charge until release.
	-- Charge affects only particle lifetime: the ring contracts faster as
	-- lifetime decreases, then remains at its minimum after full charge.
	if self.PullRingPart then
		local pullEmitter = self.PullRingPart:FindFirstChildWhichIsA("ParticleEmitter", true)
		if pullEmitter then
			local lifetime = PULL_RING_MAX_LIFETIME
				+ (PULL_RING_MIN_LIFETIME - PULL_RING_MAX_LIFETIME) * alpha
			pullEmitter.Lifetime = NumberRange.new(lifetime)
			if os.clock() - self.LastPullEmitAt >= PULL_RING_EMIT_INTERVAL then
				pullEmitter:Emit(1)
				self.LastPullEmitAt = os.clock()
			end
		end
	end

	--------------------------------------------------
	-- SPIRAL ROTATION AND BEAM ACTIVATION
	--------------------------------------------------

	if self.SpiralPart then

		-- Continue rotating even while the spiral is fading.
		local spiralProgress = math.clamp(
			(alpha - SPIRAL_START_ALPHA) / (1 - SPIRAL_START_ALPHA),
			0,
			1
		)

		local rotationSpeed = math.rad(-100 + 220 * spiralProgress)

		self.SpiralRotation += rotationSpeed * deltaTime

		self.SpiralPart.CFrame = (groundCFrame or self.SpiralPart.CFrame)
			* CFrame.Angles(0, -self.SpiralRotation, 0)

		-- Only modify beam appearance while it is not fading.
		if not self.SpiralFading and alpha >= SPIRAL_START_ALPHA then

			for _, beam in self.SpiralBeams do
				beam.Enabled = true

				local base = self.SpiralBeamBase[beam]

				if base then
					beam.Width0 = base.Width0 * (0.9 + 0.25 * spiralProgress)
					beam.Width1 = base.Width1 * (0.9 + 0.25 * spiralProgress)

					beam.Transparency = intensifyTransparency(
						base.Transparency,
						spiralProgress
					)

					beam.LightEmission = math.clamp(
						base.LightEmission + 0.2 * spiralProgress,
						0,
						1
					)
				end
			end
		end
	end

	-- GroundEmission and Decipation both run continuously from 85% charge
	-- until release. Decipation also gains visible speed, size, brightness,
	-- and emission rate as charge approaches 100%.
	if alpha >= DISSIPATION_START_ALPHA then
		--------------------------------------------------
		-- GROUND EMISSION: REPEATING ONE-SHOT BURSTS
		--------------------------------------------------

		if self.GroundEmissionAttachment then

			local now = os.clock()

			-- First burst at 85% charge.
			if not self.GroundEmissionTriggered then

				self.GroundEmissionTriggered = true

				for emitter, baseRate in self.GroundEmissionBaseRates do
					if emitter.Parent then

						emitter.Enabled = false

						emitter:Emit(
							math.max(1, math.floor(baseRate))
						)

						-- Schedule the next burst after particle lifetime.
						self.GroundEmissionNextEmitAt[emitter] =
							now + math.max(emitter.Lifetime.Max, 0.05)
					end
				end

			else

				-- Repeat after the previous burst has finished.
				for emitter, baseRate in self.GroundEmissionBaseRates do
					if emitter.Parent then

						local nextEmitAt =
							self.GroundEmissionNextEmitAt[emitter] or 0

						if now >= nextEmitAt then

							emitter:Emit(
								math.max(1, math.floor(baseRate))
							)

							self.GroundEmissionNextEmitAt[emitter] =
								now + math.max(emitter.Lifetime.Max, 0.05)
						end
					end
				end
			end
		end

		local dissipationProgress = math.clamp(
			(alpha - DISSIPATION_START_ALPHA) / (1 - DISSIPATION_START_ALPHA),
			0,
			1
		)
		for emitter, base in self.DissipationEmitterBase do
			if emitter.Parent then
				local intensity = dissipationProgress
				emitter.Enabled = true
				emitter.Rate = base.Rate * (1 + 2 * intensity)
				emitter.Speed = NumberRange.new(
					base.Speed.Min * (1 + 0.8 * intensity),
					base.Speed.Max * (1 + 0.8 * intensity)
				)
				emitter.Size = scaleNumberSequence(base.Size, 1 + 0.4 * intensity)
				emitter.Transparency = intensifyTransparency(base.Transparency, intensity)
				emitter.LightEmission = math.clamp(base.LightEmission + 0.35 * intensity, 0, 1)
			end
		end
	end

	-- Full-charge feedback is intentionally a one-shot.
	if alpha >= 1 and not self.FullChargeTriggered then
		self.FullChargeTriggered = true
		self:FadeSpiral()
		self:PlayFullChargePulse()
	end
end

function JumpVFXController:PlayFullChargePulse()
	if self.Destroyed then
		return
	end
	for _, beam in self.SpiralBeams do
		beam.Width0 *= 1.2
		beam.Width1 *= 1.2
	end

	-- A short particle flash at the feet accompanies a subtle camera rumble.
	if self.DissipationAttachment then
		for _, emitter in self.DissipationAttachment:GetDescendants() do
			if emitter:IsA("ParticleEmitter") then
				emitter:Emit(5)
			end
		end
	end

	local localPlayer = Players.LocalPlayer
	if not localPlayer or self.Character ~= localPlayer.Character then
		return
	end

	self:StopRumble()
	local startedAt = os.clock()
	local bindingName = self.RumbleBindingName
	RunService:BindToRenderStep(
		bindingName,
		Enum.RenderPriority.Camera.Value + 1,
		function()
			local elapsed = os.clock() - startedAt
			local remaining = 1 - math.clamp(elapsed / 0.18, 0, 1)
			if remaining <= 0 then
				RunService:UnbindFromRenderStep(bindingName)
				return
			end

			local camera = workspace.CurrentCamera
			if not camera then
				return
			end

			local t = os.clock() * 45
			local offset = Vector3.new(
				math.noise(t, 0, 0) * 0.025,
				math.noise(0, t, 0) * 0.018,
				0
			) * remaining
			local rotation = CFrame.Angles(
				math.rad(math.noise(t, 1, 0) * 0.25 * remaining),
				math.rad(math.noise(1, t, 0) * 0.25 * remaining),
				math.rad(math.noise(0, 1, t) * 0.35 * remaining)
			)
			camera.CFrame = camera.CFrame * CFrame.new(offset) * rotation
		end
	)
end

function JumpVFXController:StopRumble()
	if self.RumbleBindingName then
		RunService:UnbindFromRenderStep(self.RumbleBindingName)
	end
end

function JumpVFXController:StopChargeEmitters()

	-- Immediately remove active PullRing and its particles
	if self.PullRingPart then
		self.PullRingPart:Destroy()
		self.PullRingPart = nil
	end

	-- Remove any fading PullRing
	if self.FadingPullRingPart then
		self.FadingPullRingPart:Destroy()
		self.FadingPullRingPart = nil
	end

	-- Stop the remaining charge emitters
	setEmitterEnabled(self.GroundEmissionAttachment, false, 0)
	setEmitterEnabled(self.DissipationAttachment, false, 0)
end

function JumpVFXController:FadeSpiral()
	local part = self.SpiralPart
	if not part or self.SpiralFading then
		return
	end

	self.SpiralFading = true
	local beams = self.SpiralBeams
	local token = self.CleanupToken + 1
	self.CleanupToken = token

	task.spawn(function()
		local elapsed = 0
		while elapsed < SPIRAL_FADE_DURATION and not self.Destroyed and self.CleanupToken == token and part.Parent do
			local dt = RunService.Heartbeat:Wait()
			elapsed += dt
			local alpha = math.clamp(elapsed / SPIRAL_FADE_DURATION, 0, 1)
			for _, beam in beams do
				if beam.Parent then
					beam.Transparency = NumberSequence.new(alpha)
				end
			end
		end
		if part.Parent then
			part:Destroy()
		end
		if self.SpiralPart == part then
			self.SpiralPart = nil
			self.SpiralBeams = {}
		end
	end)
end

function JumpVFXController:SpawnDebris(alpha, groundResult)
	if not groundResult then
		return
	end

	local count = math.clamp(math.floor(1 + alpha * 7 + 0.5), 1, 8)
	local center = groundResult.Position + groundResult.Normal * 0.08
	local material = groundResult.Material
	local color = groundResult.Instance and groundResult.Instance:IsA("BasePart")
		and groundResult.Instance.Color or Color3.fromRGB(120, 110, 95)

	for index = 1, count do
		local angle = math.random() * math.pi * 2
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local sizeScale = 0.18 + alpha * 0.28
		local size = Vector3.new(
			sizeScale * (0.7 + math.random() * 0.8),
			sizeScale * (0.6 + math.random() * 0.7),
			sizeScale * (0.7 + math.random() * 0.8)
		)

		local debrisPart = Instance.new("Part")
		debrisPart.Name = "JumpTakeoffDebris"
		debrisPart.Size = size
		debrisPart.Material = material
		debrisPart.Color = color
		debrisPart.TopSurface = Enum.SurfaceType.Smooth
		debrisPart.BottomSurface = Enum.SurfaceType.Smooth
		debrisPart.CanCollide = false
		debrisPart.CanTouch = false
		debrisPart.CanQuery = false
		debrisPart.CastShadow = false
		debrisPart.CFrame = CFrame.new(center + direction * (0.25 + alpha * 0.35))
			* CFrame.Angles(math.random(), math.random(), math.random())
		debrisPart.Parent = workspace
		
		local outwardSpeed = 5 + alpha * 15
		local upwardSpeed = 4 + alpha * 10 + math.random() * 3
		debrisPart.AssemblyLinearVelocity = direction * outwardSpeed + Vector3.new(0, upwardSpeed, 0)
		debrisPart.AssemblyAngularVelocity = Vector3.new(
			math.random(-8, 8), math.random(-8, 8), math.random(-8, 8)
		)
		Debris:AddItem(debrisPart, 2.5 + alpha)
	end
	
end


function JumpVFXController:PlayDustAndDebris(alpha, groundResult)
	if not groundResult then
		return
	end

	local intensity = math.clamp(alpha or 0, 0, 1)
	local center = groundResult.Position
	local normal = groundResult.Normal

	--------------------------------------------------
	-- LOW-CHARGE JUMP
	--------------------------------------------------

	if intensity < 0.5 then
		local puffCount = 5
		local radius = 0.8

		for index = 1, puffCount do
			local angle = (math.pi * 2 / puffCount) * index

			local offset = Vector3.new(
				math.cos(angle) * radius,
				0,
				math.sin(angle) * radius
			)

			self.JumpDust:SpawnDustPuff(
				center + offset,
				normal,
				0.9,
				1.0,
				5
			)
		end

		return
	end

	--------------------------------------------------
	-- POWER JUMP DUST
	--------------------------------------------------

	local puffCount = math.floor(12 + 8 * intensity + 0.5)
	local radius = 1.5 + 2.0 * intensity

	for index = 1, puffCount do
		local angle = (math.pi * 2 / puffCount) * index

		local offset = Vector3.new(
			math.cos(angle) * radius,
			0,
			math.sin(angle) * radius
		)

		self.JumpDust:SpawnDustPuff(
			center + offset,
			normal,
			1.3 + 0.7 * intensity,
			1.2 + 0.5 * intensity,
			math.floor(8 + 4 * intensity)
		)
	end

	--------------------------------------------------
	-- POWER JUMP DEBRIS
	--------------------------------------------------

	local debrisCount = math.floor(8 + 8 * intensity + 0.5)
	local debrisRadius = 1.0 + 1.5 * intensity

	for index = 1, debrisCount do
		local angle = (math.pi * 2 / debrisCount) * index

		local direction = Vector3.new(
			math.cos(angle),
			0,
			math.sin(angle)
		)

		local position = center + direction * debrisRadius

		self.JumpDust:SpawnHeroicDebris(
			position,
			direction,
			normal
		)
	end
end


function JumpVFXController:PlayJumpAsset(alpha, groundResult)
	
	local template = JumpAssets
	if not template or not template:IsA("BasePart") then
		warn("[JumpVFX] Assets.VFX.Jump must be a BasePart")
		return
	end

	groundResult = groundResult or self:GetGroundResult()
	local groundCFrame
	if groundResult then
		groundCFrame = CFrame.new(groundResult.Position + groundResult.Normal * 0.04)
	else
		groundCFrame = self:GetGroundCFrame()
	end
	if not groundCFrame then
		return
	end
	
	local part = template:Clone()
	setPartForVFX(part, "JumpTakeoffVFX_Active")
	part.CFrame = groundCFrame * template.CFrame.Rotation
	part.Parent = workspace
	
	local function getAttachmentEmitter(attachmentName)
		local attachment = findDescendant(part, attachmentName, "Attachment")
		if not attachment then
			return nil
		end
		return attachment:FindFirstChildWhichIsA("ParticleEmitter", true)
	end

	local shockwave = getAttachmentEmitter("ShockWave")
	local groundCrack = getAttachmentEmitter("GroundCrack")

	if shockwave then
		shockwave.Enabled = false
		shockwave.Rate = 0
	end
	if groundCrack then
		groundCrack.Enabled = false
		groundCrack.Rate = 0
	end

	-- ShockWave is common to every jump. GroundCrack remains exclusive
	-- to power jumps, preserving the effect that is already working.
	if shockwave then
		shockwave:Emit(1)
	else
		warn("[JumpVFX] Jump.ShockWave Attachment/ParticleEmitter is missing")
	end

	if alpha >= 0.5 then
		if groundCrack then
			groundCrack:Emit(1)
		else
			warn("[JumpVFX] Jump.GroundCrack Attachment/ParticleEmitter is missing")
		end
	end

	local lifetime = 1
	for _, emitter in part:GetDescendants() do
		if emitter:IsA("ParticleEmitter") then
			lifetime = math.max(lifetime, emitter.Lifetime.Max)
		end
	end
	Debris:AddItem(part, lifetime + 0.5)
	
	self:PlayDustAndDebris(alpha, groundResult)
end

function JumpVFXController:ReleaseCharge(alpha, groundResult)

	if self.Destroyed or not self.Active then
		warn("[JumpVFX] ReleaseCharge stopped by guard")
		return false
	end

	alpha = math.clamp(alpha or 0, 0, 1)
	self.Active = false

	self:StopChargeEmitters()
	self.GroundEmissionNextEmitAt = {}
	self.GroundEmissionTriggered = false
	self.CleanupToken += 1

	if self.SpiralPart then
		self.SpiralPart:Destroy()
		self.SpiralPart = nil
	end

	self.SpiralBeams = {}
	self.SpiralFading = false

	self:PlayJumpAsset(alpha, groundResult)

	if self.DissipationHolder then
		local holder = self.DissipationHolder
		self.DissipationHolder = nil
		Debris:AddItem(holder, 1.5)
	end
	self.GroundEmissionAttachment = nil
	self.DissipationAttachment = nil
	return true
end

function JumpVFXController:CancelCharge()
	if self.Destroyed then
		return
	end

	self.Active = false
	self.CleanupToken += 1
	self:StopRumble()
	if self.PullRingPart then
		self.PullRingPart:Destroy()
	end
	if self.FadingPullRingPart then
		self.FadingPullRingPart:Destroy()
	end
	if self.SpiralPart then
		self.SpiralPart:Destroy()
	end
	if self.DissipationHolder then
		self.DissipationHolder:Destroy()
	end
	self.PullRingPart = nil
	self.FadingPullRingPart = nil
	self.SpiralPart = nil
	self.DissipationHolder = nil
	self.PullRingRotation = CFrame.identity
	self.SpiralBaseRotation = CFrame.identity
	self.GroundEmissionAttachment = nil
	self.DissipationAttachment = nil
	self.SpiralBeams = {}
	self.SpiralBeamBase = {}
	self.SpiralFading = false
	self.GroundEmissionBaseRates = {}
	self.GroundEmissionNextEmitAt = {}
	self.GroundEmissionTriggered = false
	self.DissipationEmitterBase = {}
end

function JumpVFXController:Destroy()
	if self.Destroyed then
		return
	end
	self:CancelCharge()
	self:StopRumble()
	self.Destroyed = true
	if self.JumpDust then
		self.JumpDust:Destroy()
		self.JumpDust = nil
	end
	self.Character = nil
	self.Humanoid = nil
	self.RootPart = nil
end

return JumpVFXController
