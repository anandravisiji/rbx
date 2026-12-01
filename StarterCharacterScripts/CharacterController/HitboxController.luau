-- HitboxController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local RunService =
	game:GetService(
		"RunService"
	)

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local HitboxController = {}

HitboxController.__index =
	HitboxController

--------------------------------------------------
-- CONFIG
--------------------------------------------------

local DEFAULT_SIZE =
	Vector3.new(
		5,
		5,
		5
	)

local DEFAULT_OFFSET =
	CFrame.new(
		0,
		0,
		-4
	)

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function HitboxController.new(
	characterState
)

	assert(
		characterState,
		"HitboxController requires CharacterState"
	)

	local self =
		setmetatable(
			{},
			HitboxController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	--------------------------------------------------
	-- HITBOX
	--------------------------------------------------

	self.Size =
		DEFAULT_SIZE

	self.Offset =
		DEFAULT_OFFSET

	self.Active =
		false

	--------------------------------------------------
	-- TARGET TRACKING
	--------------------------------------------------

	self.AlreadyHit =
		{}

	--------------------------------------------------
	-- DEBUG
	--------------------------------------------------

	self.Debug =
		true

	self.DebugPart =
		nil

	self.DebugConnection =
		nil

	--------------------------------------------------
	-- CALLBACK
	--------------------------------------------------

	self.OnHit =
		nil

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Initialized =
		false

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- SET HIT CALLBACK
--------------------------------------------------

function HitboxController:SetHitCallback(
	callback
)

	if self.Destroyed then
		return false
	end

	if
		callback ~= nil
		and typeof(callback) ~= "function"
	then

		return false

	end

	self.OnHit =
		callback

	return true

end

--------------------------------------------------
-- GET ROOT PART
--------------------------------------------------

function HitboxController:GetRootPart()

	if self.Destroyed then
		return nil
	end

	if not self.CharacterState then
		return nil
	end

	return self.CharacterState:
		GetRootPart()

end

--------------------------------------------------
-- CREATE DEBUG PART
--------------------------------------------------

function HitboxController:CreateDebugPart()

	if self.Destroyed then
		return nil
	end

	if self.DebugPart then
		return self.DebugPart
	end

	local part =
		Instance.new(
			"Part"
		)

	part.Name =
		"DebugHitbox"

	part.Size =
		self.Size

	part.Anchored =
		true

	part.CanCollide =
		false

	part.CanTouch =
		false

	part.CanQuery =
		false

	part.Transparency =
		0.7

	part.Material =
		Enum.Material.ForceField

	part.Parent =
		workspace

	self.DebugPart =
		part

	return part

end

--------------------------------------------------
-- DESTROY DEBUG PART
--------------------------------------------------

function HitboxController:DestroyDebugPart()

	if self.DebugPart then

		self.DebugPart:
			Destroy()

		self.DebugPart =
			nil

	end

end

--------------------------------------------------
-- UPDATE DEBUG PART
--------------------------------------------------

function HitboxController:UpdateDebugPart()

	if self.Destroyed then
		return
	end

	if not self.Active then
		return
	end

	if not self.Debug then
		return
	end

	local rootPart =
		self:GetRootPart()

	if not rootPart then
		return
	end

	local debugPart =
		self:CreateDebugPart()

	if not debugPart then
		return
	end

	debugPart.Size =
		self.Size

	debugPart.CFrame =
		rootPart.CFrame
		* self.Offset

end

--------------------------------------------------
-- GET OVERLAP PARAMS
--------------------------------------------------

function HitboxController:GetOverlapParams()

	local rootPart =
		self:GetRootPart()

	if not rootPart then
		return nil
	end

	local character =
		self.CharacterState:
		GetCharacter()

	if not character then
		return nil
	end

	local overlapParams =
		OverlapParams.new()

	overlapParams.FilterType =
		Enum.RaycastFilterType.Exclude

	overlapParams.FilterDescendantsInstances =
		{
			character
		}

	return overlapParams

end

--------------------------------------------------
-- GET HITBOX CFRAME
--------------------------------------------------

function HitboxController:GetCFrame()

	if self.Destroyed then
		return nil
	end

	local rootPart =
		self:GetRootPart()

	if not rootPart then
		return nil
	end

	return
		rootPart.CFrame
		* self.Offset

end

--------------------------------------------------
-- DETECT TARGETS
--------------------------------------------------

function HitboxController:Detect()

	if self.Destroyed then
		return
	end

	if not self.Active then
		return
	end

	if not self.CharacterState:IsAlive() then
		return
	end

	local hitboxCFrame =
		self:GetCFrame()

	if not hitboxCFrame then
		return
	end

	local overlapParams =
		self:GetOverlapParams()

	if not overlapParams then
		return
	end

	local parts =
		workspace:
		GetPartBoundsInBox(
			hitboxCFrame,
			self.Size,
			overlapParams
		)

	for _, part
		in ipairs(
			parts
		)
	do

		local model =
			part:FindFirstAncestorOfClass(
				"Model"
			)

		if model
			and model ~= self.CharacterState:GetCharacter()
			and not self.AlreadyHit[model]
		then

			local humanoid =
				model:FindFirstChildOfClass(
					"Humanoid"
				)

			if humanoid then

				self.AlreadyHit[model] =
					true

				if self.OnHit then

					self.OnHit(
						model
					)

				end

			end

		end

	end

end

--------------------------------------------------
-- START
--------------------------------------------------

function HitboxController:Start(
	size,
	offset
)

	if self.Destroyed then
		return false
	end

	if not self.Initialized then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	--------------------------------------------------
	-- CONFIG
	--------------------------------------------------

	if size then

		if typeof(size) ~= "Vector3" then
			return false
		end

		self.Size =
			size

	end

	if offset then

		if typeof(offset) ~= "CFrame" then
			return false
		end

		self.Offset =
			offset

	end

	--------------------------------------------------
	-- RESET TARGETS
	--------------------------------------------------

	table.clear(
		self.AlreadyHit
	)

	--------------------------------------------------
	-- ACTIVE
	--------------------------------------------------

	self.Active =
		true

	--------------------------------------------------
	-- DEBUG
	--------------------------------------------------

	if self.Debug then

		self:CreateDebugPart()

	end

	return true

end

--------------------------------------------------
-- STOP
--------------------------------------------------

function HitboxController:Stop()

	if self.Destroyed then
		return false
	end

	self.Active =
		false

	table.clear(
		self.AlreadyHit
	)

	self:DestroyDebugPart()

	return true

end

--------------------------------------------------
-- IS ACTIVE
--------------------------------------------------

function HitboxController:IsActive()

	if self.Destroyed then
		return false
	end

	return self.Active

end

--------------------------------------------------
-- SET DEBUG
--------------------------------------------------

function HitboxController:SetDebug(
	enabled
)

	if self.Destroyed then
		return false
	end

	self.Debug =
		enabled == true

	if not self.Debug then

		self:DestroyDebugPart()

	elseif self.Active then

		self:CreateDebugPart()

	end

	return true

end

--------------------------------------------------
-- SET SIZE
--------------------------------------------------

function HitboxController:SetSize(
	size
)

	if self.Destroyed then
		return false
	end

	if typeof(size) ~= "Vector3" then
		return false
	end

	self.Size =
		size

	if self.DebugPart then

		self.DebugPart.Size =
			size

	end

	return true

end

--------------------------------------------------
-- GET SIZE
--------------------------------------------------

function HitboxController:GetSize()

	if self.Destroyed then
		return nil
	end

	return self.Size

end

--------------------------------------------------
-- SET OFFSET
--------------------------------------------------

function HitboxController:SetOffset(
	offset
)

	if self.Destroyed then
		return false
	end

	if typeof(offset) ~= "CFrame" then
		return false
	end

	self.Offset =
		offset

	return true

end

--------------------------------------------------
-- GET OFFSET
--------------------------------------------------

function HitboxController:GetOffset()

	if self.Destroyed then
		return nil
	end

	return self.Offset

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function HitboxController:Reset()

	if self.Destroyed then
		return false
	end

	self:Stop()

	self.Size =
		DEFAULT_SIZE

	self.Offset =
		DEFAULT_OFFSET

	table.clear(
		self.AlreadyHit
	)

	return true

end

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

function HitboxController:Initialize()

	if self.Destroyed then
		return false
	end

	if self.Initialized then
		return false
	end

	self.Initialized =
		true

	--------------------------------------------------
	-- DETECTION LOOP
	--------------------------------------------------

	self.DebugConnection =
		RunService.Heartbeat:
		Connect(
			function()

				if self.Destroyed then
					return
				end

				if not self.Active then
					return
				end

				self:Detect()
				self:UpdateDebugPart()

			end
		)

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function HitboxController:Destroy()

	if self.Destroyed then
		return
	end

	self:Stop()

	if self.DebugConnection then

		self.DebugConnection:
			Disconnect()

		self.DebugConnection =
			nil

	end

	self.OnHit =
		nil

	self.CharacterState =
		nil

	self.Initialized =
		false

	self.Destroyed =
		true

end

--------------------------------------------------
-- RETURN
--------------------------------------------------

return HitboxController