--HitboxController.lua (StarterCharacterScripts.Combat.Modules)

local HitboxController = {}
HitboxController.__index = HitboxController

--------------------------------------------------
-- Services
--------------------------------------------------

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

--------------------------------------------------
-- Constructor
--------------------------------------------------

function HitboxController.new(characterState, damageController, weaponController, config)

	local self = setmetatable({}, HitboxController)

	self.CharacterState = characterState
	self.Damage = damageController
	self.Weapon = weaponController

	self.Active = false
	self.Connection = nil

	self.HitboxPart = nil
	self.AlreadyHit = {}

	self.OverlapParams = OverlapParams.new()
	self.OverlapParams.FilterType = Enum.RaycastFilterType.Exclude

	self:CreateDebugHitbox()

	return self

end

--------------------------------------------------
-- Debug Hitbox
--------------------------------------------------

function HitboxController:CreateDebugHitbox()

	local part = Instance.new("Part")

	part.Name = "CombatHitbox"

	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false

	part.Color = Color3.fromRGB(255,0,0)
	part.Transparency = 1

	part.Parent = Workspace
	part.CFrame = CFrame.new(0,-500,0)

	self.HitboxPart = part

end

--------------------------------------------------
-- Current Hitbox Data
--------------------------------------------------

function HitboxController:GetHitbox()

	return self.Weapon:GetHitbox()

end

--------------------------------------------------
-- Update
--------------------------------------------------

function HitboxController:Update()

	local root = self.CharacterState:GetRootPart()

	if not root then
		return
	end

	local hitbox = self:GetHitbox()

	local cf =
		root.CFrame * hitbox.Offset

	self.HitboxPart.CFrame = cf

	local parts =
		Workspace:GetPartBoundsInBox(
			cf,
			hitbox.Size,
			self.OverlapParams
		)

	for _, part in ipairs(parts) do

		local model = part:FindFirstAncestorOfClass("Model")

		if not model then
			continue
		end

		local humanoid = model:FindFirstChildOfClass("Humanoid")

		if not humanoid then
			continue
		end

		if humanoid == self.CharacterState:GetHumanoid() then
			continue
		end

		if humanoid.Health <= 0 then
			continue
		end

		if self.AlreadyHit[humanoid] then
			continue
		end

		self.AlreadyHit[humanoid] = true

		self:OnHit(model, humanoid)

	end

end

--------------------------------------------------
-- Start
--------------------------------------------------

function HitboxController:StartAttackHitbox()

	if self.Active then
		return
	end

	self.Active = true

	table.clear(self.AlreadyHit)

	self.OverlapParams.FilterDescendantsInstances = {
		self.CharacterState:GetCharacter()
	}

	local hitbox = self:GetHitbox()

	self.HitboxPart.Size = hitbox.Size

	self.HitboxPart.Transparency = 1

	self.Connection =
		RunService.Heartbeat:Connect(function()

			self:Update()

		end)

end

--------------------------------------------------
-- Stop
--------------------------------------------------

function HitboxController:StopAttackHitbox()

	if not self.Active then
		return
	end

	self.Active = false

	if self.Connection then

		self.Connection:Disconnect()
		self.Connection = nil

	end

	table.clear(self.AlreadyHit)

	self.HitboxPart.CFrame =
		CFrame.new(0,-500,0)

end

--------------------------------------------------
-- Hit
--------------------------------------------------

function HitboxController:OnHit(model, humanoid)

	self.Damage:SendHit(humanoid)

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function HitboxController:Destroy()

	self:StopAttackHitbox()

	if self.HitboxPart then

		self.HitboxPart:Destroy()
		self.HitboxPart = nil

	end

end

return HitboxController