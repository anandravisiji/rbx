
-- NPCMovementController.lua
-- ServerScriptService.NPC.Modules
-- ModuleScript

--------------------------------------------------
-- MOVEMENT CONTROLLER
--------------------------------------------------

local NPCMovementController = {}

NPCMovementController.__index =
	NPCMovementController

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function NPCMovementController.new(
	npcState,
	npcStateMachine
)

	assert(
		npcState,
		"NPCMovementController requires NPCState"
	)

	assert(
		npcStateMachine,
		"NPCMovementController requires NPCStateMachine"
	)

	local self =
		setmetatable(
			{},
			NPCMovementController
		)

	self.NPCState =
		npcState

	self.NPCStateMachine =
		npcStateMachine

	self.Destroyed =
		false

	return self

end

--------------------------------------------------
-- FACE TARGET
--------------------------------------------------

function NPCMovementController:FaceTarget(
	targetRoot
)

	local root =
		self.NPCState.RootPart

	if not root or not targetRoot then
		return
	end

	local rootPosition =
		root.Position

	local targetPosition =
		targetRoot.Position

	local direction =
		targetPosition - rootPosition

	direction =
		Vector3.new(
			direction.X,
			0,
			direction.Z
		)

	if direction.Magnitude <= 0 then
		return
	end

	root.CFrame =
		CFrame.lookAt(
			rootPosition,
			rootPosition + direction
		)

end

--------------------------------------------------
-- UPDATE
--------------------------------------------------

function NPCMovementController:Update()

	if self.Destroyed then
		return
	end

	if not self.NPCState:IsAlive() then
		return
	end

	--------------------------------------------------
	-- PRESERVE PHYSICAL KNOCKBACK
	--------------------------------------------------

	local model =
		self.NPCState.Model

	if model then
		local knockbackUntil =
			model:GetAttribute("KnockbackUntil") or 0

		if workspace:GetServerTimeNow() < knockbackUntil then
			return
		end
	end

	--------------------------------------------------
	-- DO NOT ALLOW MOVEMENT WHILE STUNNED
	--------------------------------------------------

	if self.NPCState.Stunned
		or self.NPCStateMachine:IsState("Stunned")
	then

		local humanoid =
			self.NPCState.Humanoid

		local root =
			self.NPCState.RootPart

		if humanoid and root then
			humanoid:Move(Vector3.zero)
			humanoid:MoveTo(root.Position)
		end

		return
	end

	--------------------------------------------------
	-- GET TARGET
	--------------------------------------------------

	local target =
		self.NPCState:GetTarget()

	if not target then

		local humanoid =
			self.NPCState.Humanoid

		local root =
			self.NPCState.RootPart

		if humanoid and root then
			humanoid:MoveTo(root.Position)
		end

		return
	end

	--------------------------------------------------
	-- VALIDATE TARGET
	--------------------------------------------------

	local targetHumanoid =
		target:FindFirstChildOfClass("Humanoid")

	local targetRoot =
		target:FindFirstChild("HumanoidRootPart")

	if not targetHumanoid
		or not targetRoot
		or targetHumanoid.Health <= 0
	then
		return
	end

	--------------------------------------------------
	-- DISTANCE AND FACING
	--------------------------------------------------

	local root =
		self.NPCState.RootPart

	local humanoid =
		self.NPCState.Humanoid

	if not root or not humanoid then
		return
	end

	local distance =
		(targetRoot.Position - root.Position).Magnitude

	self:FaceTarget(targetRoot)

	--------------------------------------------------
	-- MOVEMENT
	--------------------------------------------------

	if self.NPCStateMachine:IsState("Combat") then

		humanoid:MoveTo(root.Position)

	elseif distance > self.NPCState.AttackRange then

		humanoid:MoveTo(targetRoot.Position)

	else

		humanoid:MoveTo(root.Position)

	end

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function NPCMovementController:Destroy()

	if self.Destroyed then
		return
	end

	self.NPCState =
		nil

	self.NPCStateMachine =
		nil

	self.Destroyed =
		true

end

return NPCMovementController