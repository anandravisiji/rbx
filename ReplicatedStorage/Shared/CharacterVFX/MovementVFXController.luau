
-- MovementVFXController.lua
-- StarterCharacterScripts.SharedCharacter

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MovementVFXController = {}
MovementVFXController.__index = MovementVFXController

local DUST_TEMPLATE = ReplicatedStorage
	:WaitForChild("Assets")
	:WaitForChild("VFX")
	:WaitForChild("MovementDust")

local FOOT_CONFIG = {
	Walk = {
		EmitCount = 3,
		Speed = NumberRange.new(1.5, 3),
	},

	Sprint = {
		EmitCount = 7,
		Speed = NumberRange.new(3, 5),
	},
}

local FOOT_NAMES = { "LeftFoot", "RightFoot" }

-- R15 rigs have feet; R6 rigs only have legs. NPC dummies are often R6.
local FOOT_ALIASES = {
	LeftFoot = { "LeftFoot", "Left Leg" },
	RightFoot = { "RightFoot", "Right Leg" },
}

local function findFoot(character, footName)
	for _, name in ipairs(FOOT_ALIASES[footName] or { footName }) do
		local part = character:FindFirstChild(name)

		if part and part:IsA("BasePart") then
			return part
		end
	end

	return nil
end

-- Polls instead of WaitForChild so a rig without the part fails loudly
-- instead of yielding forever.
local function waitForFoot(character, footName, timeout)
	local deadline = os.clock() + timeout

	repeat
		local foot = findFoot(character, footName)

		if foot then
			return foot
		end

		task.wait(0.1)
	until os.clock() > deadline or not character.Parent

	return nil
end

local function getAttachmentTemplate()
	if not DUST_TEMPLATE:IsA("BasePart") then
		error("[MovementVFXController] MovementDust must be a Part")
	end

	local attachmentTemplate =
		DUST_TEMPLATE:FindFirstChildWhichIsA("Attachment", true)

	if not attachmentTemplate then
		error("[MovementVFXController] No Attachment found in MovementDust")
	end

	return attachmentTemplate
end

-- Clones the dust attachment onto the character's CURRENT foot part.
local function attachToFoot(self, footName, foot)
	local attachment = getAttachmentTemplate():Clone()
	attachment.Name = "MovementDustAttachment"
	attachment.Position = Vector3.new(0, -foot.Size.Y / 2, 0)
	attachment.Parent = foot

	local emitter =
		attachment:FindFirstChildWhichIsA("ParticleEmitter", true)

	if not emitter then
		attachment:Destroy()
		error("[MovementVFXController] No ParticleEmitter found in the Attachment")
	end

	emitter.Enabled = false
	emitter.Rate = 0

	self.FootEmitters[footName] = {
		Attachment = attachment,
		Emitter = emitter,
		Foot = foot,
	}
end

function MovementVFXController.new(character)
	local self = setmetatable({}, MovementVFXController)

	self.Character = character
	self.Humanoid = character:WaitForChild("Humanoid")
	self.Destroyed = false
	self.FootEmitters = {}

	for _, footName in ipairs(FOOT_NAMES) do
		local foot = waitForFoot(character, footName, 5)

		if not foot then
			local names = {}

			for _, child in ipairs(character:GetChildren()) do
				if child:IsA("BasePart") then
					table.insert(names, child.Name)
				end
			end

			error(string.format(
				"[MovementVFXController] %s has no %s (parts: %s)",
				character.Name,
				footName,
				table.concat(names, ", ")
			))
		end

		attachToFoot(self, footName, foot)
	end

	return self
end

-- Body parts can be swapped after spawn (e.g. Humanoid:ApplyDescription).
-- When that happens the old foot and its dust emitter are destroyed, so
-- re-attach to whatever foot the character has now.
function MovementVFXController:EnsureAttached(footName)
	local character = self.Character
	local foot = character and findFoot(character, footName)

	if not foot then
		return false
	end

	local data = self.FootEmitters[footName]

	if data
		and data.Foot == foot
		and data.Attachment.Parent == foot
		and data.Emitter.Parent
	then
		return true
	end

	if data and data.Attachment then
		data.Attachment:Destroy()
	end

	local ok, err = pcall(attachToFoot, self, footName, foot)

	if not ok then
		warn("[MovementVFXController] Could not re-attach", footName, err)
		return false
	end

	warn("[MovementVFXController] " .. footName .. " was replaced; dust re-attached")

	return true
end

function MovementVFXController:EmitFootstep(footName, movementType)
	if self.Destroyed then
		return
	end

	local character = self.Character
	local humanoid = self.Humanoid

	if not character or not character.Parent then
		return
	end

	if not humanoid or humanoid.Health <= 0 then
		return
	end

	-- Remote characters set SkipFloorCheck (FloorMaterial isn't reliable
	-- on characters this client doesn't own) and ground-check themselves.
	if not self.SkipFloorCheck
		and humanoid.FloorMaterial == Enum.Material.Air
	then
		return
	end

	if not self:EnsureAttached(footName) then
		return
	end

	local footData = self.FootEmitters[footName]
	local config = FOOT_CONFIG[movementType]

	if not footData or not config then
		return
	end

	local emitter = footData.Emitter

	if not emitter or not emitter.Parent then
		return
	end

	emitter.Speed = config.Speed
	emitter:Emit(config.EmitCount)
end

function MovementVFXController:Destroy()
	if self.Destroyed then
		return
	end

	self.Destroyed = true

	for _, footData in pairs(self.FootEmitters) do
		if footData.Attachment then
			footData.Attachment:Destroy()
		end
	end

	table.clear(self.FootEmitters)

	self.Character = nil
	self.Humanoid = nil
end

return MovementVFXController
