-- AirTrailsVFXController.luau
-- ReplicatedStorage.Shared.CharacterVFX
-- Reuses AirTrails templates on the character from takeoff until landing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AirTrailsAssets = ReplicatedStorage
	:WaitForChild("Assets")
	:WaitForChild("VFX")
	:WaitForChild("AirTrails")

local AirTrailsVFXController = {}
AirTrailsVFXController.__index = AirTrailsVFXController

local PART_MAP = {
	Head = { "Head" },
	LeftHand = { "LeftHand", "Lefthand", "Left Arm" },
	RightHand = { "RightHand", "Righthand", "Right Arm" },
	LeftFoot = { "LeftFoot", "Left Leg" },
	RightFoot = { "RightFoot", "RighFoot", "Right Leg" },
}

local function normalize(name)
	return string.lower((name:gsub("[^%w]", "")))
end

local function findCharacterPart(character, candidates)
	for _, candidate in candidates do
		local part = character:FindFirstChild(candidate)
		if part and part:IsA("BasePart") then
			return part
		end
	end

	local wanted = {}
	for _, candidate in candidates do
		wanted[normalize(candidate)] = true
	end
	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and wanted[normalize(child.Name)] then
			return child
		end
	end
	return nil
end

function AirTrailsVFXController.new(character)
	local self = setmetatable({}, AirTrailsVFXController)
	self.Character = character
	self.Active = false
	self.Destroyed = false
	self.Clones = {}
	return self
end

function AirTrailsVFXController:Start()
	if self.Destroyed or self.Active then
		return false
	end
	local character = self.Character
	if not character then
		return false
	end

	self.Active = true
	for templateName, candidates in PART_MAP do
		local template = AirTrailsAssets:FindFirstChild(templateName)
		if not template then
			-- Accept common capitalization/legacy spelling variants.
			for _, child in AirTrailsAssets:GetChildren() do
				if normalize(child.Name) == normalize(templateName)
					or (templateName == "RightFoot" and normalize(child.Name) == "righfoot")
				then
					template = child
					break
				end
			end
		end

		local targetPart = findCharacterPart(character, candidates)
		if template and targetPart then
			local clone = template:Clone()
			clone.Name = "AirTrail_" .. templateName

			local attachments = {}
			local trails = {}
			for _, item in clone:GetDescendants() do
				if item:IsA("Attachment") then
					table.insert(attachments, item)
				elseif item:IsA("Trail") then
					table.insert(trails, item)
				end
			end

			-- Attachments must be direct descendants of a BasePart/Bone to
			-- render correctly. Trail references survive Clone() and remain
			-- connected to the cloned attachments.
			for _, attachment in attachments do
				attachment.Parent = targetPart
				table.insert(self.Clones, attachment)
			end
			for _, trail in trails do
				trail.Parent = targetPart
				trail.Enabled = true
				table.insert(self.Clones, trail)
			end

			clone:Destroy()

			if #trails == 0 then
				warn("[AirTrailsVFX] No Trail found in template:", template:GetFullName())
			else
				for _, trail in trails do
					if not trail.Attachment0 or not trail.Attachment1 then
						warn(
							"[AirTrailsVFX] Trail needs both Attachment0 and Attachment1:",
							template:GetFullName()
						)
					end
				end
			end
		elseif not template then
			warn("[AirTrailsVFX] Missing AirTrails template:", templateName)
		elseif not targetPart then
			warn("[AirTrailsVFX] Character part missing for:", templateName)
		end
	end

	return true
end

function AirTrailsVFXController:Stop()
	if self.Destroyed then
		return
	end
	self.Active = false

	local oldClones = self.Clones
	self.Clones = {}
	local cleanupDelay = 0

	for _, object in oldClones do
		if object and object.Parent then
			if object:IsA("Trail") then
				object.Enabled = false
				cleanupDelay = math.max(cleanupDelay, object.Lifetime)
			end
		end
	end

	-- Let the final trail segments fade naturally after landing.
	task.delay(cleanupDelay + 0.1, function()
		for _, object in oldClones do
			if object and object.Parent then
				object:Destroy()
			end
		end
	end)
end

function AirTrailsVFXController:Destroy()
	if self.Destroyed then
		return
	end
	self:Stop()
	self.Destroyed = true
	self.Character = nil
end

return AirTrailsVFXController
