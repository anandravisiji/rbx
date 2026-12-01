-- DashController.lua
-- StarterCharacterScripts.SharedCharacter
-- ModuleScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local ReplicatedStorage =
	game:GetService(
		"ReplicatedStorage"
	)

--------------------------------------------------
-- SHARED
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild(
		"Shared"
	)

local MovementConfig =
	require(
		Shared:WaitForChild(
			"MovementConfig"
		)
	)
local StaminaConfig =
	require(
		Shared:WaitForChild(
			"StaminaConfig"
		)
	)

local DashVFXController =
	require(
		Shared
		:WaitForChild("CharacterVFX")
		:WaitForChild("DashVFXController")
	)

local MovementVFXRelay =
	require(
		script.Parent:WaitForChild(
			"MovementVFXRelay"
		)
	)

--------------------------------------------------
-- STAMINA (display / pre-check only)
--------------------------------------------------
-- The server is the authority on stamina. This only stops an honest
-- client from starting a dash the server is going to refuse, which
-- would otherwise end in a rollback.

local Players =
	game:GetService(
		"Players"
	)

local staminaController = nil

local function getStaminaController()

	if staminaController then
		return staminaController
	end

	local playerScripts =
		Players.LocalPlayer
		and Players.LocalPlayer:FindFirstChild(
			"PlayerScripts"
		)

	local module =
		playerScripts
		and playerScripts:FindFirstChild(
			"StaminaController"
		)

	if not module then
		return nil
	end

	local ok, result =
		pcall(require, module)

	if not ok then
		warn(
			"[DashController] Could not load StaminaController:",
			result
		)

		return nil
	end

	staminaController = result

	-- Start() is idempotent. It yields on the first call, so run it
	-- off the caller's thread.
	task.spawn(function()
		staminaController:Start()
	end)

	return staminaController

end

--------------------------------------------------
-- CONTROLLER
--------------------------------------------------

local DashController = {}
DashController.__index = DashController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function DashController.new(
	characterState,
	landingRecoveryController
)

	assert(
		characterState,
		"DashController requires CharacterState"
	)

	assert(
		landingRecoveryController,
		"DashController requires LandingRecoveryController"
	)

	local self =
		setmetatable(
			{},
			DashController
		)

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		characterState

	self.LandingRecoveryController =
		landingRecoveryController

	self.Humanoid =
		characterState:GetHumanoid()

	self.RootPart =
		characterState:GetRootPart()

	--------------------------------------------------
	-- DASH VFX
	--------------------------------------------------

	self.DashVFX = nil

	local character = self.Humanoid and self.Humanoid.Parent

	if character then
		self.DashVFX =
			DashVFXController.new(character)

		self.DashVFX:Initialize()

	else
		warn(
			"[DashController] Cannot initialize Dash VFX: "
				.. "character not found"
		)
	end

	--------------------------------------------------
	-- CONFIG
	--------------------------------------------------

	self.Enabled =
		MovementConfig.Dash.Enabled

	self.Speed =
		MovementConfig.Dash.Speed

	self.Duration =
		MovementConfig.Dash.Duration

	self.Cooldown =
		MovementConfig.Dash.Cooldown

	--------------------------------------------------
	-- RUNTIME
	--------------------------------------------------

	self.Active =
		false

	self.LastDashTime =
		- math.huge

	self.DashDirection =
		Vector3.zero

	self.DashStartTime =
		0

	self.Destroyed =
		false

	--------------------------------------------------
	-- PHYSICS
	--------------------------------------------------

	self.Attachment =
		nil

	self.LinearVelocity =
		nil

	--------------------------------------------------
	-- END TOKEN
	--------------------------------------------------
	-- Prevents an old delayed callback from ending
	-- a newer dash.

	self.DashToken =
		0

	return self

end

--------------------------------------------------
-- CAN DASH
--------------------------------------------------

function DashController:CanDash()

	if self.Destroyed then
		return false
	end

	if not self.Enabled then
		return false
	end

	if self.Active then
		return false
	end

	if not self.CharacterState:IsAlive() then
		return false
	end

	if not self.CharacterState:IsGrounded() then
		return false
	end

	if self.LandingRecoveryController:IsDashRestricted() then
		return false
	end

	local stamina = getStaminaController()

	if stamina then
		local current = stamina:GetStamina()

		if current < StaminaConfig.Dash.MinimumRequired
			or current < StaminaConfig.Dash.Cost then

			return false
		end
	end

	if
		os.clock() - self.LastDashTime
		< self.Cooldown
	then

		return false

	end

	return true

end

--------------------------------------------------
-- GET DASH DIRECTION
--------------------------------------------------

function DashController:GetDashDirection()

	if self.Destroyed then
		return Vector3.zero
	end

	local root =
		self.CharacterState:GetRootPart()

	if not root then
		return Vector3.zero
	end

	--------------------------------------------------
	-- MOVEMENT DIRECTION
	--------------------------------------------------

	local direction =
		self.CharacterState:GetMoveDirection()

	direction =
		Vector3.new(
			direction.X,
			0,
			direction.Z
		)

	if direction.Magnitude > 0.001 then

		return direction.Unit

	end

	--------------------------------------------------
	-- FACING FALLBACK
	--------------------------------------------------

	direction =
		root.CFrame.LookVector

	direction =
		Vector3.new(
			direction.X,
			0,
			direction.Z
		)

	if direction.Magnitude <= 0.001 then
		return Vector3.zero
	end

	return direction.Unit

end

--------------------------------------------------
-- CREATE PHYSICS
--------------------------------------------------

function DashController:CreatePhysics(
	direction
)

	if self.Destroyed then
		return false
	end

	local root =
		self.CharacterState:GetRootPart()

	if not root then
		return false
	end

	--------------------------------------------------
	-- ATTACHMENT
	--------------------------------------------------

	local attachment =
		Instance.new("Attachment")

	attachment.Name =
		"MovementDashAttachment"

	attachment.Parent =
		root

	self.Attachment =
		attachment

	--------------------------------------------------
	-- LINEAR VELOCITY
	--------------------------------------------------

	local linearVelocity =
		Instance.new("LinearVelocity")

	linearVelocity.Name =
		"MovementDashVelocity"

	linearVelocity.Attachment0 =
		attachment

	linearVelocity.RelativeTo =
		Enum.ActuatorRelativeTo.World

	linearVelocity.VelocityConstraintMode =
		Enum.VelocityConstraintMode.Plane

	linearVelocity.PrimaryTangentAxis =
		Vector3.xAxis

	linearVelocity.SecondaryTangentAxis =
		Vector3.zAxis

	linearVelocity.PlaneVelocity =
		Vector2.new(
			direction.X * self.Speed,
			direction.Z * self.Speed
		)

	linearVelocity.MaxForce =
		math.huge

	linearVelocity.Parent =
		root

	self.LinearVelocity =
		linearVelocity

	return true

end

--------------------------------------------------
-- DESTROY PHYSICS
--------------------------------------------------

function DashController:DestroyPhysics()

	if self.LinearVelocity then

		self.LinearVelocity:Destroy()

		self.LinearVelocity =
			nil

	end

	if self.Attachment then

		self.Attachment:Destroy()

		self.Attachment =
			nil

	end

end

--------------------------------------------------
-- START
--------------------------------------------------

function DashController:Start()

	if self.Destroyed then
		return false
	end

	if not self:CanDash() then
		return false
	end

	local direction =
		self:GetDashDirection()

	if direction.Magnitude <= 0.001 then
		return false
	end

	--------------------------------------------------
	-- CREATE PHYSICS FIRST
	--------------------------------------------------

	if not self:CreatePhysics(
		direction
		) then

		return false

	end

	--------------------------------------------------
	-- RUNTIME STATE
	--------------------------------------------------

	self.Active =
		true

	self.LastDashTime =
		os.clock()

	self.DashDirection =
		direction

	self.DashStartTime =
		self.LastDashTime

	--------------------------------------------------
	-- START DASH VFX
	--------------------------------------------------

	if self.DashVFX then
		self.DashVFX:SetDashDirection(self.DashDirection)
		self.DashVFX:Start()
	end

	-- Ask the server to validate and show this dash to other players.
	MovementVFXRelay.DashStart(self.DashDirection)

	--------------------------------------------------
	-- NEW TOKEN
	--------------------------------------------------

	self.DashToken += 1

	local token =
		self.DashToken

	--------------------------------------------------
	-- AUTOMATIC END
	--------------------------------------------------

	task.delay(
		self.Duration,
		function()

			if self.Destroyed then
				return
			end

			if token ~= self.DashToken then
				return
			end

			if not self.Active then
				return
			end

			self:End()

		end
	)

	return true

end

--------------------------------------------------
-- END
--------------------------------------------------

function DashController:End()

	if self.Destroyed then
		return false
	end

	if not self.Active then
		return false
	end

	--------------------------------------------------
	-- INVALIDATE OLD CALLBACK
	--------------------------------------------------

	self.DashToken += 1

	--------------------------------------------------
	-- PHYSICS
	--------------------------------------------------

	self:DestroyPhysics()

	--------------------------------------------------
	-- STOP DASH VFX
	--------------------------------------------------

	if self.DashVFX then
		self.DashVFX:Stop()
	end

	MovementVFXRelay.DashEnd()

	--------------------------------------------------
	-- RUNTIME
	--------------------------------------------------

	self.Active =
		false

	self.DashDirection =
		Vector3.zero

	self.DashStartTime =
		0

	return true

end

--------------------------------------------------
-- CANCEL
--------------------------------------------------

function DashController:Cancel()

	if self.Destroyed then
		return false
	end

	if not self.Active then
		return false
	end

	return self:End()

end

--------------------------------------------------
-- ACTIVE
--------------------------------------------------

function DashController:IsActive()

	if self.Destroyed then
		return false
	end

	return self.Active

end

--------------------------------------------------
-- DIRECTION
--------------------------------------------------

function DashController:GetDirection()

	if self.Destroyed then
		return Vector3.zero
	end

	return self.DashDirection

end

--------------------------------------------------
-- REMAINING TIME
--------------------------------------------------

function DashController:GetRemainingTime()

	if self.Destroyed then
		return 0
	end

	if not self.Active then
		return 0
	end

	return math.max(
		0,
		self.Duration
		-
			(
				os.clock()
				-
				self.DashStartTime
			)
	)

end

--------------------------------------------------
-- RESET
--------------------------------------------------

function DashController:Reset()

	if self.Destroyed then
		return false
	end

	--------------------------------------------------
	-- STOP CURRENT DASH
	--------------------------------------------------

	if self.Active then
		self:End()
	end

	--------------------------------------------------
	-- RESET COOLDOWN
	--------------------------------------------------

	self.LastDashTime =
		- math.huge

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function DashController:Destroy()

	if self.Destroyed then
		return
	end

	--------------------------------------------------
	-- INVALIDATE CALLBACK
	--------------------------------------------------

	self.DashToken += 1

	--------------------------------------------------
	-- PHYSICS
	--------------------------------------------------

	self:DestroyPhysics()

	--------------------------------------------------
	-- DASH VFX LIFETIME
	--------------------------------------------------

	if self.DashVFX then
		self.DashVFX:Destroy()
		self.DashVFX = nil
	end

	--------------------------------------------------
	-- STATE
	--------------------------------------------------

	self.Active =
		false

	self.DashDirection =
		Vector3.zero

	self.DashStartTime =
		0

	--------------------------------------------------
	-- LIFETIME
	--------------------------------------------------

	self.Destroyed =
		true

	--------------------------------------------------
	-- REFERENCES
	--------------------------------------------------

	self.CharacterState =
		nil

	self.LandingRecoveryController =
		nil

	self.Humanoid =
		nil

	self.RootPart =
		nil

end

return DashController