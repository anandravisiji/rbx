
-- LandingVFXController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local LandingVFXController = {}
LandingVFXController.__index = LandingVFXController

local DUST_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GroundCrackTemplate = ReplicatedStorage
	:WaitForChild("Assets")
	:WaitForChild("VFX")
	:WaitForChild("Land")

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function LandingVFXController.new(characterState)
	local self = setmetatable({}, LandingVFXController)

	self.CharacterState = characterState
	self.Destroyed = false

	return self
end

--------------------------------------------------
-- FIND GROUND POSITION
--------------------------------------------------

function LandingVFXController:GetGroundPosition(origin)
	if self.Destroyed then
		return nil
	end

	local characterState = self.CharacterState
	local character = characterState and characterState.Character

	if not character or not origin then
		return nil
	end

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true

	local result = workspace:Raycast(
		origin + Vector3.new(0, 2, 0),
		Vector3.new(0, -10, 0),
		params
	)

	if result then
		return result.Position, result.Normal
	end

	return nil
end

--------------------------------------------------
-- SPAWN ONE DUST PUFF
--------------------------------------------------

function LandingVFXController:SpawnDustPuff(
	position,
	normal,
	sizeMultiplier,
	lifetimeMultiplier,
	emitCount
)
	if self.Destroyed or not position or not normal then
		return
	end

	-- Allow callers to omit optional particle settings.
	sizeMultiplier = sizeMultiplier or 1
	lifetimeMultiplier = lifetimeMultiplier or 1
	emitCount = emitCount or 8

	local holder = Instance.new("Part")
	holder.Name = "LandingDustPoint"
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.CastShadow = false

	local surfacePosition = position + normal * 0.05

	holder.CFrame = CFrame.lookAt(
		surfacePosition,
		surfacePosition + normal
	)

	holder.Parent = workspace

	local attachment = Instance.new("Attachment")
	attachment.Parent = holder

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "LandingDust"
	emitter.Texture = DUST_TEXTURE

	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(
			0,
			Color3.fromRGB(166, 151, 128)
		),
		ColorSequenceKeypoint.new(
			1,
			Color3.fromRGB(110, 101, 88)
		),
	})

	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45 * sizeMultiplier),
		NumberSequenceKeypoint.new(0.45, 0.8 * sizeMultiplier),
		NumberSequenceKeypoint.new(1, 1.1 * sizeMultiplier),
	})

	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.6, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})

	emitter.Lifetime = NumberRange.new(
		0.3 * lifetimeMultiplier,
		0.55 * lifetimeMultiplier
	)

	emitter.Speed = NumberRange.new(2, 5)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-100, 100)
	emitter.Acceleration = Vector3.new(0, 2, 0)
	emitter.Drag = 4
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Parent = attachment

	emitter:Emit(emitCount)

	-- Keep the holder alive long enough for its particles to finish.
	Debris:AddItem(
		holder,
		math.max(2, 0.55 * lifetimeMultiplier + 0.5)
	)
end

--------------------------------------------------
-- NORMAL LANDING
--------------------------------------------------

function LandingVFXController:PlayNormalLanding()
	if self.Destroyed then
		return
	end

	local character = self.CharacterState
		and self.CharacterState.Character

	if not character then
		return
	end

	-- R15 feet, with R6 legs as fallback.
	local leftFoot = character:FindFirstChild("LeftFoot")
		or character:FindFirstChild("Left Leg")

	local rightFoot = character:FindFirstChild("RightFoot")
		or character:FindFirstChild("Right Leg")

	local function emitAtFoot(foot)
		if not foot or not foot:IsA("BasePart") then
			return
		end

		local groundPosition, groundNormal =
			self:GetGroundPosition(foot.Position)

		if groundPosition and groundNormal then
			self:SpawnDustPuff(
				groundPosition,
				groundNormal,
				2,
				1.5,
				8
			)
		end
	end

	emitAtFoot(leftFoot)
	emitAtFoot(rightFoot)
end

--------------------------------------------------
-- HEAVY LANDING
--------------------------------------------------

function LandingVFXController:PlayHeavyLanding()
	if self.Destroyed then
		return
	end

	local character = self.CharacterState
		and self.CharacterState.Character

	local root = character
		and character:FindFirstChild("HumanoidRootPart")

	if not root then
		return
	end

	local groundPosition, groundNormal =
		self:GetGroundPosition(root.Position)

	if not groundPosition or not groundNormal then
		return
	end

	local center = groundPosition
	local ringCount = 18
	local ringRadii = { 1.5, 3.5, 5.5 }

	for ringIndex, radius in ipairs(ringRadii) do
		task.delay((ringIndex - 1) * 0.08, function()
			if self.Destroyed then
				return
			end

			for i = 1, ringCount do
				local baseAngle = (i / ringCount) * math.pi * 2

				-- Randomize the angle and distance from the center.
				local angle = baseAngle + math.rad(math.random(-12, 12))

				local radiusVariation = ringIndex == #ringRadii and 1.0 or 0.4
				local actualRadius = radius + math.random(
					-radiusVariation * 100,
					radiusVariation * 100
				) / 100

				local offset = Vector3.new(
					math.cos(angle) * actualRadius,
					0,
					math.sin(angle) * actualRadius
				)

				local point, pointNormal =
					self:GetGroundPosition(center + offset)

				if point and pointNormal then
					local isOuterRing = ringIndex == #ringRadii

					local sizeMultiplier
					local lifetimeMultiplier
					local emitCount

					if isOuterRing then
						-- Outer ring: bigger, more varied, longer-lasting dust.
						sizeMultiplier = math.random(160, 260) / 100
						lifetimeMultiplier = math.random(140, 240) / 100
						emitCount = math.random(10, 16)
					else
						-- Inner rings: smaller, shorter-lived impact dust.
						sizeMultiplier = math.random(100, 160) / 100
						lifetimeMultiplier = math.random(80, 140) / 100
						emitCount = math.random(6, 11)
					end

					self:SpawnDustPuff(
						point,
						pointNormal,
						sizeMultiplier,
						lifetimeMultiplier,
						emitCount
					)
				end
			end
		end)
	end
end

--------------------------------------------------
-- SPAWN HEROIC DEBRIS
--------------------------------------------------

function LandingVFXController:SpawnHeroicDebris(
	position,
	direction,
	groundNormal
)
	if self.Destroyed or not position or not groundNormal then
		return
	end

	local normal = groundNormal.Unit

	-- Project the outward direction onto the ground surface.
	local outward = direction or Vector3.new(1, 0, 0)

	outward = outward - normal * outward:Dot(normal)

	if outward.Magnitude < 0.01 then
		outward = Vector3.xAxis
		- normal * Vector3.xAxis:Dot(normal)
	end

	if outward.Magnitude < 0.01 then
		outward = Vector3.zAxis
		- normal * Vector3.zAxis:Dot(normal)
	end

	outward = outward.Unit

	-- Add variation while preserving the outward impact motion.
	local tangent = normal:Cross(outward)

	if tangent.Magnitude > 0.01 then
		tangent = tangent.Unit

		local variation = math.random(-60, 60) / 100

		outward = (outward + tangent * variation).Unit
	end

	local rock = Instance.new("Part")
	rock.Name = "HeroicLandingDebris"

	local size = math.random(35, 150) / 100

	rock.Size = Vector3.new(
		size,
		size * math.random(7, 13) / 10,
		size
	)

	rock.Material = Enum.Material.Ground

	rock.Color = Color3.fromRGB(
		math.random(85, 125),
		math.random(75, 105),
		math.random(60, 85)
	)

	rock.Anchored = false
	rock.CanCollide = false
	rock.CanTouch = false
	rock.CanQuery = false
	rock.CastShadow = false

	rock.CFrame = CFrame.new(position + normal * 0.2)
		* CFrame.Angles(
			math.rad(math.random(0, 360)),
			math.rad(math.random(0, 360)),
			math.rad(math.random(0, 360))
		)

	rock.Parent = workspace

	local outwardSpeed = math.random(8, 30)
	local upwardSpeed = math.random(12, 34)

	rock.AssemblyLinearVelocity =
		outward * outwardSpeed
		+ normal * upwardSpeed

	rock.AssemblyAngularVelocity = Vector3.new(
		math.random(-20, 20),
		math.random(-20, 20),
		math.random(-20, 20)
	)

	Debris:AddItem(rock, 2.5)
end

function LandingVFXController:SinkGroundChunk(chunk, groundNormal)
	if not chunk or not chunk.Parent then
		return
	end

	-- Let the chunk settle and roll first.
	task.delay(1.5, function()
		if self.Destroyed or not chunk.Parent then
			return
		end

		-- Stop physics so the sinking animation is controlled.
		chunk.Anchored = true
		chunk.CanCollide = false

		local sinkDistance = math.max(chunk.Size.Y * 1.5, 1)
		local targetCFrame =
			chunk.CFrame - groundNormal.Unit * sinkDistance

		local tween = TweenService:Create(
			chunk,
			TweenInfo.new(
				0.8,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.In
			),
			{
				CFrame = targetCFrame,
				Transparency = 1,
			}
		)

		tween:Play()
		tween.Completed:Once(function()
			if chunk.Parent then
				chunk:Destroy()
			end
		end)
	end)
end

--------------------------------------------------
-- GET GROUND APPEARANCE
--------------------------------------------------

function LandingVFXController:GetGroundAppearance(position, normal)
	local character = self.CharacterState
		and self.CharacterState.Character

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = {
		character,
	}
	params.IgnoreWater = true

	local result = workspace:Raycast(
		position + normal * 0.5,
		-normal * 4,
		params
	)

	if result and result.Instance then
		local ground = result.Instance

		if ground:IsA("BasePart") then
			return ground.Material, ground.Color
		elseif ground:IsA("Terrain") then
			return ground.Material, ground:GetMaterialColor(
				ground.Material
			)
		end
	end

	-- Fallback if the ground cannot be identified.
	return Enum.Material.Ground, Color3.fromRGB(110, 90, 70)
end

--------------------------------------------------
-- SPAWN GROUND BREAK / CRATER DEBRIS
--------------------------------------------------

function LandingVFXController:SpawnGroundBreak(center, groundNormal)
	if self.Destroyed or not center or not groundNormal then
		return
	end

	local normal = groundNormal.Unit

	--------------------------------------------------
	-- SMALL CRATER
	--------------------------------------------------

	local crater = Instance.new("Part")
	crater.Name = "HeroicLandingCrater"
	crater.Shape = Enum.PartType.Ball
	crater.Size = Vector3.new(4.5, 0.18, 4.5)
	crater.Material = Enum.Material.Ground
	crater.Color = Color3.fromRGB(65, 54, 43)
	crater.Transparency = 0.2

	crater.Anchored = true
	crater.CanCollide = false
	crater.CanTouch = false
	crater.CanQuery = false
	crater.CastShadow = false

	crater.CFrame = CFrame.new(center + normal * 0.04)
	crater.Parent = workspace

	Debris:AddItem(crater, 2.5)

	--------------------------------------------------
	-- BROKEN GROUND CHUNKS
	--------------------------------------------------

	local chunkCount = 14
	local innerRadius = 1.2
	local outerRadius = 3.2

	for i = 1, chunkCount do
		-- Random placement around the impact.
		local angle = math.random() * math.pi * 2
		local radius = math.random(
			innerRadius * 100,
			outerRadius * 100
		) / 100

		local offset = Vector3.new(
			math.cos(angle) * radius,
			0,
			math.sin(angle) * radius
		)

		-- Find the actual ground height at this position.
		local point, pointNormal =
			self:GetGroundPosition(center + offset)

		if point and pointNormal then
			-- Pick a less regular rock shape.
			local shapeChoice = math.random(1, 3)
			local chunk

			if shapeChoice == 1 then
				chunk = Instance.new("WedgePart")
			elseif shapeChoice == 2 then
				chunk = Instance.new("CornerWedgePart")
			else
				chunk = Instance.new("Part")
				chunk.Shape = Enum.PartType.Block
			end

			chunk.Name = "GroundBreakChunk"

			local x = math.random(50, 250) / 100
			local y = math.random(50, 250) / 100
			local z = math.random(50, 250) / 100

			chunk.Size = Vector3.new(x, y, z)


			-- Match the ground beneath this individual chunk.
			local groundMaterial, groundColor =
				self:GetGroundAppearance(point, pointNormal)

			local useVariation = math.random(1, 100) <= 15

			if useVariation then
				-- Varied chunks retain the original random appearance.
				local variationChoice = math.random(1, 2)

				if variationChoice == 1 then
					-- Random brown color, retaining the ground material.
					chunk.Material = groundMaterial

					-- Avoid classic Plastic appearance on debris.
					if chunk.Material == Enum.Material.Plastic then
						chunk.Material = Enum.Material.SmoothPlastic
					end

					chunk.Color = Color3.fromRGB(
						math.random(75, 120),
						math.random(65, 100),
						math.random(50, 80)
					)
				else
					-- Alternative material and original random brown color.
					local alternateMaterials = {
						Enum.Material.Ground,
						Enum.Material.Slate,
						Enum.Material.Rock,
						Enum.Material.Sand,
					}

					chunk.Material = alternateMaterials[math.random(1, #alternateMaterials)]

					chunk.Color = Color3.fromRGB(
						math.random(75, 120),
						math.random(65, 100),
						math.random(50, 80)
					)
				end
			else
				-- Matching chunks inherit the actual ground color unchanged.
				chunk.Material = groundMaterial
				chunk.Color = groundColor

				-- Smooth out Plastic so it doesn't look like LEGO debris.
				if chunk.Material == Enum.Material.Plastic then
					chunk.Material = Enum.Material.SmoothPlastic
				end
			end


			chunk.Anchored = false
			chunk.CanCollide = true
			chunk.CanTouch = false
			chunk.CanQuery = false
			chunk.CastShadow = false

			-- Start slightly above the ground so physics
			-- can move the chunk naturally.
			chunk.CFrame = CFrame.new(
				point + pointNormal * (y * 0.5 + 0.08)
			) * CFrame.Angles(
				math.rad(math.random(0, 360)),
				math.rad(math.random(0, 360)),
				math.rad(math.random(0, 360))
			)

			chunk.Parent = workspace

			-- A small burst outward, followed by gravity.
			local outward = offset.Unit
			local outwardSpeed = math.random(20, 40)
			local upwardSpeed = math.random(10, 20)

			chunk.AssemblyLinearVelocity =
				outward * outwardSpeed
				+ normal * upwardSpeed

			chunk.AssemblyAngularVelocity = Vector3.new(
				math.random(-12, 12),
				math.random(-12, 12),
				math.random(-12, 12)
			)

			-- Allow the chunks to land and roll, then clean up.
			self:SinkGroundChunk(chunk, pointNormal)

			-- Fallback in case the sinking callback cannot run.
			Debris:AddItem(chunk, 5)
		end
	end
end

--------------------------------------------------
-- SPAWN HEROIC GROUND CRACKS
--------------------------------------------------

function LandingVFXController:SpawnHeroicCracks(center, groundNormal)
	if self.Destroyed or not center or not groundNormal then
		return
	end

	local crackPart = GroundCrackTemplate:Clone()
	crackPart.Name = "HeroicLandingCracks"

	crackPart.Anchored = true
	crackPart.CanCollide = false
	crackPart.CanTouch = false
	crackPart.CanQuery = false
	crackPart.CastShadow = false

	local normal = groundNormal.Unit
	local surfacePosition = center + normal * 0.3

	crackPart.CFrame = CFrame.lookAt(
		surfacePosition,
		surfacePosition + normal
	) * CFrame.Angles(math.rad(90), 0, 0)

	crackPart.Parent = workspace

	local attachment = crackPart:FindFirstChildWhichIsA(
		"Attachment",
		true
	)

	local emitter = attachment
		and attachment:FindFirstChild("GroundCrack")

	if not emitter or not emitter:IsA("ParticleEmitter") then
		crackPart:Destroy()
		warn("[LandingVFX] GroundCrack ParticleEmitter not found in Land template")
		return
	end

	emitter.Enabled = false
	emitter:Emit(1)

	Debris:AddItem(
		crackPart,
		emitter.Lifetime.Max + 1
	)
end

--------------------------------------------------
-- HEROIC LANDING
--------------------------------------------------

function LandingVFXController:PlayHeroicLanding()
	if self.Destroyed then
		return
	end

	local character = self.CharacterState
		and self.CharacterState.Character

	local root = character
		and character:FindFirstChild("HumanoidRootPart")

	if not root then
		return
	end

	local center, normal = self:GetGroundPosition(root.Position)

	if not center or not normal then
		return
	end

	self:SpawnHeroicCracks(center, normal)

	self:SpawnGroundBreak(center, normal)
	--------------------------------------------------
	-- EXPANDING DUST SHOCKWAVE
	--------------------------------------------------

	local ringCount = 18
	local ringRadii = { 3,6,9 }

	for ringIndex, radius in ipairs(ringRadii) do
		task.delay((ringIndex - 1) * 0.07, function()
			if self.Destroyed then
				return
			end

			for i = 1, ringCount do
				local baseAngle = (i / ringCount) * math.pi * 2

				-- Randomize the angle and distance from the center.
				local angle = baseAngle + math.rad(math.random(-12, 12))

				local radiusVariation = ringIndex == #ringRadii and 1.0 or 0.4
				local actualRadius = radius + math.random(
					-radiusVariation * 100,
					radiusVariation * 100
				) / 100

				local offset = Vector3.new(
					math.cos(angle) * actualRadius,
					0,
					math.sin(angle) * actualRadius
				)

				local pointOrigin = center + offset
				local direction = offset.Unit

				local point, pointNormal =
					self:GetGroundPosition(pointOrigin)

				if point and pointNormal then
					local isOuterRing = ringIndex == #ringRadii

					local sizeMultiplier
					local lifetimeMultiplier
					local emitCount

					if isOuterRing then
						-- Outer ring: bigger, more varied, longer-lasting dust.
						sizeMultiplier = math.random(160, 260) / 100
						lifetimeMultiplier = math.random(140, 240) / 100
						emitCount = math.random(10, 16)
					else
						-- Inner rings: smaller, shorter-lived impact dust.
						sizeMultiplier = math.random(100, 160) / 100
						lifetimeMultiplier = math.random(80, 140) / 100
						emitCount = math.random(6, 11)
					end

					self:SpawnDustPuff(
						point,
						pointNormal,
						sizeMultiplier,
						lifetimeMultiplier,
						emitCount
					)

					-- Debris only on the outer ring.
					if isOuterRing then
						self:SpawnHeroicDebris(
							point,
							direction,
							pointNormal
						)
					end
				end
			end
		end)
	end
end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function LandingVFXController:Destroy()
	if self.Destroyed then
		return
	end

	self.Destroyed = true
	self.CharacterState = nil
end

return LandingVFXController
