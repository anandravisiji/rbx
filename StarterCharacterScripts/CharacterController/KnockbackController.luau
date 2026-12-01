-- KnockbackController.lua
-- StarterCharacterScripts / client-side controller

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KnockbackEvent = ReplicatedStorage
	:WaitForChild("Remotes")
	:WaitForChild("KnockbackEvent")

local KnockbackController = {}
KnockbackController.__index = KnockbackController

function KnockbackController.new(characterState)
	local self = setmetatable({}, KnockbackController)

	self.CharacterState = characterState
	self.Humanoid = characterState:GetHumanoid()
	self.Root = characterState.RootPart

	self.Connection = nil
	self.ActiveConnection = nil
	self.DebugId = 0

	self.Connection = KnockbackEvent.OnClientEvent:Connect(
		function(velocity, duration)

			self:Apply(velocity, duration)
		end
	)

	return self
end

function KnockbackController:Apply(velocity, duration)
	local root = self.Root
	local humanoid = self.Humanoid

	if not root or not root.Parent
		or not humanoid or humanoid.Health <= 0 then
		warn("[KB-DIAG] Apply aborted: invalid character")
		return
	end

	if typeof(velocity) ~= "Vector3"
		or typeof(duration) ~= "number"
		or duration <= 0 then
		warn("[KB-DIAG] Apply aborted: invalid knockback data")
		return
	end

	self.DebugId += 1
	local debugId = self.DebugId

	-- Cancel any previous knockback before starting another.
	self:Clear()

	local horizontal = Vector3.new(
		velocity.X,
		0,
		velocity.Z
	)

	-- Preserve the existing upward-launch behavior.
	if velocity.Y > 0 then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)

		local current = root.AssemblyLinearVelocity

		root.AssemblyLinearVelocity = Vector3.new(
			current.X,
			velocity.Y,
			current.Z
		)
	end

	-- Diagnostic fix:
	-- Reapply horizontal velocity directly instead of using LinearVelocity.
	local start = os.clock()
	local sampleTimer = 0
	local sampleCount = 0
	local connection

	connection = RunService.Heartbeat:Connect(function(deltaTime)
		if not root.Parent or humanoid.Health <= 0 then
			connection:Disconnect()

			if self.ActiveConnection == connection then
				self.ActiveConnection = nil
			end

			return
		end

		local elapsed = os.clock() - start
		local t = elapsed / duration

		if t >= 1 then
			connection:Disconnect()

			if self.ActiveConnection == connection then
				self.ActiveConnection = nil
			end

			return
		end

		-- Fast initial shove, then ease out.
		local scale = (1 - t) ^ 2
		local current = root.AssemblyLinearVelocity

		root.AssemblyLinearVelocity = Vector3.new(
			horizontal.X * scale,
			current.Y,
			horizontal.Z * scale
		)

		-- Log approximately every 0.05 seconds.
		sampleTimer += deltaTime

		if sampleTimer >= 0.05 then
			sampleTimer = 0
			sampleCount += 1
		end
	end)

	self.ActiveConnection = connection
end

function KnockbackController:Clear()
	if self.ActiveConnection then
		self.ActiveConnection:Disconnect()
		self.ActiveConnection = nil
	end
end

function KnockbackController:Destroy()
	self:Clear()

	if self.Connection then
		self.Connection:Disconnect()
		self.Connection = nil
	end
end

return KnockbackController