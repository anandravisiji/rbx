
-- NPCKnockbackController.lua
-- ServerScriptService.NPC.Modules
-- ModuleScript

local RunService = game:GetService("RunService")

local NPCKnockbackController = {}

-- One active update connection per NPC model.
local ActiveConnections = {}

--------------------------------------------------
-- CLEAR
--------------------------------------------------

function NPCKnockbackController:Clear(npc)
	local connection = ActiveConnections[npc]

	if connection then
		connection:Disconnect()
		ActiveConnections[npc] = nil
	end
end

--------------------------------------------------
-- APPLY
--------------------------------------------------

function NPCKnockbackController:Apply(npc, velocity, duration)
	if not npc or not npc:IsA("Model") then
		return false
	end

	if typeof(velocity) ~= "Vector3"
		or typeof(duration) ~= "number"
		or duration <= 0 then
		return false
	end

	local humanoid = npc:FindFirstChildOfClass("Humanoid")
	local root = npc:FindFirstChild("HumanoidRootPart")

	if not humanoid or humanoid.Health <= 0
		or not root or not root:IsA("BasePart") then
		return false
	end

	-- Interrupt any previous knockback.
	self:Clear(npc)

	local horizontal = Vector3.new(
		velocity.X,
		0,
		velocity.Z
	)

	-- Apply the upward launch once. Gravity handles the rest.
	local current = root.AssemblyLinearVelocity

	if velocity.Y > 0 then
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)

		root.AssemblyLinearVelocity = Vector3.new(
			current.X,
			velocity.Y,
			current.Z
		)
	end

	local start = os.clock()
	local connection

	-- Apply the initial horizontal push immediately.
	current = root.AssemblyLinearVelocity

	root.AssemblyLinearVelocity = Vector3.new(
		horizontal.X,
		current.Y,
		horizontal.Z
	)

	connection = RunService.Heartbeat:Connect(function()
		if not npc.Parent
			or not root.Parent
			or humanoid.Health <= 0 then

			self:Clear(npc)
			return
		end

		-- Ignore callbacks from a replaced knockback.
		if ActiveConnections[npc] ~= connection then
			connection:Disconnect()
			return
		end

		local elapsed = os.clock() - start
		local t = elapsed / duration

		if t >= 1 then
			self:Clear(npc)
			return
		end

		-- Same easing curve as the player controller.
		local scale = (1 - t) ^ 2
		local currentVelocity = root.AssemblyLinearVelocity

		root.AssemblyLinearVelocity = Vector3.new(
			horizontal.X * scale,
			currentVelocity.Y,
			horizontal.Z * scale
		)
	end)

	ActiveConnections[npc] = connection

	return true
end

return NPCKnockbackController
