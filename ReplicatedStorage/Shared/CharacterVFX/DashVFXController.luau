
-- DashVFXController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VFXConfig = require(Shared:WaitForChild("VFXConfig"))
local DashConfig = VFXConfig.Effects.Dash

local DashVFXController = {}
DashVFXController.__index = DashVFXController

local DashAssets = ReplicatedStorage
	:WaitForChild("Assets")
	:WaitForChild("VFX")
	:WaitForChild("Dash")

local SHOCKWAVE_CONFIG = {
	EmitCount = 1,
	Offset = 0.15,
	Lifetime = 0.4,
}

local DUST_ARC_CONFIG = {
	PuffCount = 2,
	EmitCount = 5,
	Width = 5,
	BackOffset = 1.5,
	Lifetime = 0.8,
}

local TRAIL_PARTS = {
	Head = "Head",
	RightHand = "RightHand",
	LeftHand = "LeftHand",
	RightFoot = "RightFoot",
	LeftFoot = "LeftFoot",
}

function DashVFXController.new(character)
	local self = setmetatable({}, DashVFXController)

	self.Character = character
	self.CreatedObjects = {}
	self.Active = false
	self.Destroyed = false
	self.Enabled = DashConfig.Enabled
	self.DashDirection = nil
	self.DustEffects = {}

	return self
end

--------------------------------------------------
-- HELPERS
--------------------------------------------------

local function getEmitter(part)
	return part:FindFirstChildWhichIsA("ParticleEmitter", true)
end

local function prepareEffectPart(part, name)
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
end

function DashVFXController:GetDashGroundPosition()
	local character = self.Character
	if not character then
		return nil
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")

	if not rootPart or not humanoid then
		return nil
	end

	local groundOffset = humanoid.HipHeight + rootPart.Size.Y / 2

	return rootPart.Position - Vector3.new(0, groundOffset, 0)
end

function DashVFXController:GetHorizontalDashDirection()
	local rootPart = self.Character
		and self.Character:FindFirstChild("HumanoidRootPart")

	if not rootPart then
		return nil
	end

	local direction = self.DashDirection

	if not direction or direction.Magnitude < 0.001 then
		direction = rootPart.CFrame.LookVector
	end

	direction = Vector3.new(direction.X, 0, direction.Z)

	if direction.Magnitude < 0.001 then
		return nil
	end

	return direction.Unit
end

function DashVFXController:TrackTemporaryEffect(part, lifetime)
	table.insert(self.DustEffects, part)
	Debris:AddItem(part, lifetime)
end

--------------------------------------------------
-- DASH SHOCKWAVE
--------------------------------------------------

function DashVFXController:EmitDashShockwave()
	local character = self.Character
	local rootPart = character
		and character:FindFirstChild("HumanoidRootPart")

	local direction = self:GetHorizontalDashDirection()

	if not rootPart or not direction then
		return
	end

	-- Position the shockwave around the character's body.
	local effectPosition =
		rootPart.Position + Vector3.new(0, 0.5, 0)

	local template = DashAssets:FindFirstChild("DashShockwave")

	if not template or not template:IsA("BasePart") then
		warn("[DashVFX] DashShockwave Part is missing")
		return
	end

	local effectPart = template:Clone()
	prepareEffectPart(effectPart, "DashShockwave_Active")

	-- Keep the dash direction horizontal.
	-- The cloned Attachment's rotation determines emission direction.
	effectPart.CFrame = CFrame.lookAt(
		effectPosition,
		effectPosition + direction
	)

	local emitter = getEmitter(effectPart)

	if not emitter then
		warn("[DashVFX] DashShockwave has no ParticleEmitter")
		effectPart:Destroy()
		return
	end

	-- One-shot effect.
	emitter.Enabled = false
	emitter.Rate = 0

	effectPart.Parent = workspace

	emitter:Emit(SHOCKWAVE_CONFIG.EmitCount)

	self:TrackTemporaryEffect(
		effectPart,
		math.max(
			SHOCKWAVE_CONFIG.Lifetime,
			emitter.Lifetime.Max
		) + 0.5
	)
end

--------------------------------------------------
-- BACKWARD DUST ARC
--------------------------------------------------


function DashVFXController:EmitDashDustArc()
	local groundPosition = self:GetDashGroundPosition()
	local direction = self:GetHorizontalDashDirection()

	if not groundPosition or not direction then
		return
	end

	local template = DashAssets:FindFirstChild("DashDustCloud")

	if not template or not template:IsA("BasePart") then
		warn("[DashVFX] DashDustCloud Part is missing")
		return
	end

	-- Spawn one concentrated cloud behind the character.
	local effectPosition =
		groundPosition - direction * DUST_ARC_CONFIG.BackOffset

	local effectPart = template:Clone()
	prepareEffectPart(effectPart, "DashDustCloud_Active")

	-- Point the emitter backward, opposite to the dash.
	effectPart.CFrame =
		CFrame.lookAt(
			effectPosition,
			effectPosition - direction
		)
		* CFrame.Angles(math.rad(-90), 0, 0)

	local emitter = getEmitter(effectPart)

	if not emitter then
		warn("[DashVFX] DashDustCloud has no ParticleEmitter")
		effectPart:Destroy()
		return
	end

	effectPart.Parent = workspace

	-- One burst; the emitter's particle properties control the spread.
	emitter.Enabled = false
	emitter.Rate = 0
	emitter:Emit(DUST_ARC_CONFIG.EmitCount)

	self:TrackTemporaryEffect(
		effectPart,
		math.max(
			DUST_ARC_CONFIG.Lifetime,
			emitter.Lifetime.Max
		) + 0.5
	)
end

--------------------------------------------------
-- DASH START EFFECTS
--------------------------------------------------

function DashVFXController:EmitDashStartDust()
	if self.Destroyed or not self.Enabled then
		return
	end

	local character = self.Character

	if not character or not character.Parent then
		return
	end

	self:EmitDashShockwave()
	self:EmitDashDustArc()
end

--------------------------------------------------
-- CHARACTER TRAILS
--------------------------------------------------

function DashVFXController:AttachPartEffect(
	templateName,
	characterPartName
)
	local template = DashAssets:FindFirstChild(templateName)
	local targetPart = self.Character:FindFirstChild(characterPartName)

	if not template or not template:IsA("BasePart") then
		warn("[DashVFX] Missing template part:", templateName)
		return false
	end

	if not targetPart or not targetPart:IsA("BasePart") then
		warn("[DashVFX] Missing character part:", characterPartName)
		return false
	end

	local attachments = {}

	for _, object in ipairs(template:GetChildren()) do
		if object:IsA("Attachment") then
			local clone = object:Clone()
			clone.Parent = targetPart

			attachments[object.Name] = clone
			table.insert(self.CreatedObjects, clone)
		end
	end

	for _, object in ipairs(template:GetChildren()) do
		if object:IsA("Trail") then
			local trail = object:Clone()

			trail.Attachment0 = attachments[
			object.Attachment0
				and object.Attachment0.Name
				or "TrailStart"
			]

			trail.Attachment1 = attachments[
			object.Attachment1
				and object.Attachment1.Name
				or "TrailEnd"
			]

			if not trail.Attachment0 or not trail.Attachment1 then
				warn("[DashVFX] Trail needs two attachments:", templateName)
				trail:Destroy()
				continue
			end

			trail.Enabled = false
			trail.Parent = targetPart

			table.insert(self.CreatedObjects, trail)
		end
	end

	return true
end

--------------------------------------------------
-- TORSO STREAK EMITTER
--------------------------------------------------

function DashVFXController:AttachTorsoEmitter()
	local template = DashAssets:FindFirstChild("UpperTorso")
	local rootPart = self.Character:FindFirstChild("HumanoidRootPart")

	if not template or not template:IsA("BasePart") then
		warn("[DashVFX] UpperTorso template missing")
		return false
	end

	if not rootPart or not rootPart:IsA("BasePart") then
		warn("[DashVFX] HumanoidRootPart missing")
		return false
	end

	local emitterPart = template:Clone()
	emitterPart.Name = "DashStreakEmitterPart"

	local emitter = emitterPart:FindFirstChild("StreakEmitter")

	if not emitter or not emitter:IsA("ParticleEmitter") then
		warn("[DashVFX] StreakEmitter must be a direct child of UpperTorso")
		emitterPart:Destroy()
		return false
	end

	emitterPart.Transparency = 1
	emitterPart.Anchored = false
	emitterPart.CanCollide = false
	emitterPart.CanTouch = false
	emitterPart.CanQuery = false
	emitterPart.Massless = true

	emitter.Enabled = false
	emitter.Rate = 0

	emitterPart.CFrame = rootPart.CFrame
	emitterPart.Parent = self.Character

	local weld = Instance.new("Weld")
	weld.Name = "DashStreakWeld"
	weld.Part0 = rootPart
	weld.Part1 = emitterPart
	weld.C0 = CFrame.identity
	weld.C1 = CFrame.identity
	weld.Parent = rootPart

	self.StreakWeld = weld
	self.StreakEmitterPart = emitterPart
	self.StreakEmitter = emitter

	table.insert(self.CreatedObjects, emitter)
	table.insert(self.CreatedObjects, emitterPart)

	return true
end

--------------------------------------------------
-- DASH DIRECTION
--------------------------------------------------

function DashVFXController:SetDashDirection(direction)
	if not direction or direction.Magnitude < 0.001 then
		return false
	end

	local rootPart = self.Character
		and self.Character:FindFirstChild("HumanoidRootPart")

	if not rootPart then
		return false
	end

	local worldDirection = direction.Unit

	self.DashDirection = worldDirection

	if self.StreakWeld then
		local desiredCFrame = CFrame.lookAt(
			rootPart.Position,
			rootPart.Position + worldDirection
		)

		self.StreakWeld.C0 =
			rootPart.CFrame:ToObjectSpace(desiredCFrame)
	end

	return true
end

--------------------------------------------------
-- LIFECYCLE
--------------------------------------------------

function DashVFXController:Initialize()
	if self.Destroyed or not self.Enabled then
		return false
	end

	for templateName, characterPartName in pairs(TRAIL_PARTS) do
		self:AttachPartEffect(templateName, characterPartName)
	end

	self:AttachTorsoEmitter()

	return true
end

-- Body parts can be swapped after spawn (e.g. Humanoid:ApplyDescription),
-- which destroys the trails/emitters attached to the old parts. If any
-- created object is no longer inside the character, rebuild them all.
function DashVFXController:EnsureAttached()
	local character = self.Character

	if not character or #self.CreatedObjects == 0 then
		return false
	end

	for _, object in ipairs(self.CreatedObjects) do
		if not object:IsDescendantOf(character) then
			warn("[DashVFXController] Character parts were replaced; rebuilding dash effects")

			for _, created in ipairs(self.CreatedObjects) do
				if created.Parent then
					created:Destroy()
				end
			end

			table.clear(self.CreatedObjects)

			if self.StreakWeld then
				self.StreakWeld:Destroy()
			end

			self.StreakWeld = nil
			self.StreakEmitterPart = nil
			self.StreakEmitter = nil

			self:Initialize()

			-- The new torso weld starts with no direction; re-apply it.
			if self.DashDirection then
				self:SetDashDirection(self.DashDirection)
			end

			return true
		end
	end

	return false
end

function DashVFXController:Start()
	if self.Destroyed or not self.Enabled or self.Active then
		return false
	end

	self:EnsureAttached()

	self.Active = true

	self:EmitDashStartDust()

	for _, object in ipairs(self.CreatedObjects) do
		if object:IsA("Trail") then
			object:Clear()
			object.Enabled = true

		elseif object:IsA("ParticleEmitter") then
			object.Enabled = false
			object:Clear()

			if object == self.StreakEmitter then
				object:Emit(DashConfig.EmitCount or 12)
			else
				object.Enabled = true
			end
		end
	end

	return true
end

function DashVFXController:Stop()
	if not self.Active then
		return
	end

	self.Active = false

	for _, object in ipairs(self.CreatedObjects) do
		if object:IsA("Trail") then
			object.Enabled = false

		elseif object:IsA("ParticleEmitter") then
			object.Enabled = false
		end
	end
end

function DashVFXController:Destroy()
	if self.Destroyed then
		return
	end

	self:Stop()
	self.Destroyed = true

	for _, effectPart in ipairs(self.DustEffects) do
		if effectPart and effectPart.Parent then
			effectPart:Destroy()
		end
	end

	table.clear(self.DustEffects)
	self.DashDirection = nil

	for _, object in ipairs(self.CreatedObjects) do
		if object and object.Parent then
			object:Destroy()
		end
	end

	table.clear(self.CreatedObjects)
end

return DashVFXController
