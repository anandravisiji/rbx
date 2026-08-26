-- CharacterState.lua
-- StarterCharacterScripts.SharedCharacter
-- Module

local CharacterState = {}
CharacterState.__index = CharacterState

--------------------------------------------------
-- Services
--------------------------------------------------

local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

--------------------------------------------------
-- Shared
--------------------------------------------------

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local MovementEnums =
	require(
		Shared:WaitForChild("MovementEnums")
	)

local CombatEnums =
	require(
		Shared:WaitForChild("CombatEnums")
	)

--------------------------------------------------
-- Constants
--------------------------------------------------

local MOVE_THRESHOLD = 0.05
local DIRECTION_THRESHOLD = 0.35

--------------------------------------------------
-- Constructor
--------------------------------------------------

function CharacterState.new(character)

	local self =
		setmetatable(
			{},
			CharacterState
		)

	--------------------------------------------------
	-- Character
	--------------------------------------------------

	self.Character =
		character

	self.Humanoid =
		character:WaitForChild("Humanoid")

	self.RootPart =
		character:WaitForChild("HumanoidRootPart")

	--------------------------------------------------
	-- Movement
	--------------------------------------------------

	self.MoveDirection =
		MovementEnums.Direction.None

	--------------------------------------------------
	-- Dash
	--------------------------------------------------

	self.DashActive =
		false

	self.DashDirection =
		MovementEnums.Direction.None

	--------------------------------------------------
	-- Run / Sprint
	--------------------------------------------------

	self.Running =
		false

	self.Sprinting =
		false

	--------------------------------------------------
	-- Shift Lock
	--------------------------------------------------

	self.ShiftLock =
		false

	--------------------------------------------------
	-- Combat
	--------------------------------------------------

	self.Attacking =
		false

	self.Blocking =
		false

	self.Weapon =
		CombatEnums.Weapon.Fist

	--------------------------------------------------
	-- Combo
	--------------------------------------------------

	self.Combo =
		0

	self.AttackIndex =
		0

	self.LastAttackTime =
		0

	self.AttackBuffer =
		false

	--------------------------------------------------
	-- Signals
	--------------------------------------------------

	self.DirectionChanged =
		Instance.new("BindableEvent")

	return self

end

--------------------------------------------------
-- Update
--------------------------------------------------

function CharacterState:Update()

	if not self.Humanoid then
		return
	end

	if self.Humanoid.Health <= 0 then

		self:SetMoveDirection(
			MovementEnums.Direction.None
		)

		return

	end

	self:UpdateMoveDirection()

end

--------------------------------------------------
-- Character
--------------------------------------------------

function CharacterState:GetCharacter()

	return self.Character

end

function CharacterState:GetHumanoid()

	return self.Humanoid

end

function CharacterState:GetRootPart()

	return self.RootPart

end

--------------------------------------------------
-- Movement Direction
--------------------------------------------------

function CharacterState:SetMoveDirection(
	direction
)

	if direction == nil then

		direction =
			MovementEnums.Direction.None

	end

	if self.MoveDirection == direction then
		return
	end

	local oldDirection =
		self.MoveDirection

	self.MoveDirection =
		direction

	self.DirectionChanged:Fire(
		oldDirection,
		direction
	)

end

function CharacterState:GetMoveDirection()

	return self.MoveDirection

end

--------------------------------------------------
-- Moving
--------------------------------------------------

function CharacterState:IsMoving()

	if not self.Humanoid then
		return false
	end

	return self.Humanoid.MoveDirection.Magnitude
		> MOVE_THRESHOLD

end

--------------------------------------------------
-- Dash
--------------------------------------------------

function CharacterState:SetDashing(value)

	self.DashActive =
		value == true

	--------------------------------------------------
	-- Dash ended
	--------------------------------------------------

	if not self.DashActive then

		self.DashDirection =
			MovementEnums.Direction.None

	end

end

function CharacterState:IsDashing()

	return self.DashActive

end

--------------------------------------------------
-- Dash Direction
--------------------------------------------------

function CharacterState:SetDashDirection(
	direction
)

	if direction == nil then

		direction =
			MovementEnums.Direction.None

	end

	self.DashDirection =
		direction

end

function CharacterState:GetDashDirection()

	return self.DashDirection

end

--------------------------------------------------
-- Run
--------------------------------------------------

function CharacterState:SetRunning(value)

	self.Running =
		value == true

end

function CharacterState:IsRunning()

	return self.Running

end

--------------------------------------------------
-- Sprint
--------------------------------------------------

function CharacterState:SetSprinting(value)

	self.Sprinting =
		value == true

end

function CharacterState:IsSprinting()

	return self.Sprinting

end

--------------------------------------------------
-- Shift Lock
--------------------------------------------------

function CharacterState:SetShiftLock(value)

	self.ShiftLock =
		value == true

end

function CharacterState:IsShiftLock()

	return self.ShiftLock

end

--------------------------------------------------
-- Combat
--------------------------------------------------

function CharacterState:SetAttacking(value)

	self.Attacking =
		value == true

	if self.Character then

		self.Character:SetAttribute(
			"Attacking",
			self.Attacking
		)

	end

end

function CharacterState:IsAttacking()

	return self.Attacking

end

--------------------------------------------------
-- Blocking
--------------------------------------------------

function CharacterState:SetBlocking(value)

	self.Blocking =
		value == true

	if self.Character then

		self.Character:SetAttribute(
			"Blocking",
			self.Blocking
		)

	end

end

function CharacterState:IsBlocking()

	return self.Blocking

end

--------------------------------------------------
-- Weapon
--------------------------------------------------

function CharacterState:SetWeapon(weapon)

	if weapon == nil then
		return
	end

	self.Weapon =
		weapon

end

function CharacterState:GetWeapon()

	return self.Weapon

end

--------------------------------------------------
-- Combo
--------------------------------------------------

function CharacterState:SetCombo(combo)

	if typeof(combo) ~= "number" then
		return
	end

	self.Combo =
		combo

end

function CharacterState:GetCombo()

	return self.Combo

end

--------------------------------------------------
-- Attack Index
--------------------------------------------------

function CharacterState:SetAttackIndex(index)

	if typeof(index) ~= "number" then
		return
	end

	self.AttackIndex =
		index

end

function CharacterState:GetAttackIndex()

	return self.AttackIndex

end

--------------------------------------------------
-- Last Attack Time
--------------------------------------------------

function CharacterState:SetLastAttackTime(
	timestamp
)

	if typeof(timestamp) ~= "number" then
		return
	end

	self.LastAttackTime =
		timestamp

end

function CharacterState:GetLastAttackTime()

	return self.LastAttackTime

end

--------------------------------------------------
-- Attack Buffer
--------------------------------------------------

function CharacterState:SetAttackBuffer(value)

	self.AttackBuffer =
		value == true

end

function CharacterState:GetAttackBuffer()

	return self.AttackBuffer

end

--------------------------------------------------
-- External Character Conditions
--------------------------------------------------

function CharacterState:IsStunned()

	if not self.Character then
		return false
	end

	return self.Character:GetAttribute(
		"Stunned"
	) == true

end

function CharacterState:IsRagdolled()

	if not self.Character then
		return false
	end

	return self.Character:GetAttribute(
		"Ragdolled"
	) == true

end

function CharacterState:IsDead()

	if not self.Humanoid then
		return true
	end

	return self.Humanoid.Health <= 0

end

--------------------------------------------------
-- Direction Changed Signal
--------------------------------------------------

function CharacterState:GetDirectionChangedSignal()

	if not self.DirectionChanged then
		return nil
	end

	return self.DirectionChanged.Event

end

--------------------------------------------------
-- Update Move Direction
--------------------------------------------------

function CharacterState:UpdateMoveDirection()

	if not self.Humanoid
		or not self.RootPart then

		self:SetMoveDirection(
			MovementEnums.Direction.None
		)

		return

	end

	--------------------------------------------------
	-- Dead
	--------------------------------------------------

	if self:IsDead() then

		self:SetMoveDirection(
			MovementEnums.Direction.None
		)

		return

	end

	--------------------------------------------------
	-- Humanoid Movement
	--------------------------------------------------

	local move =
		self.Humanoid.MoveDirection

	--------------------------------------------------
	-- Not Moving
	--------------------------------------------------

	if move.Magnitude <= MOVE_THRESHOLD then

		self:SetMoveDirection(
			MovementEnums.Direction.None
		)

		return

	end

	--------------------------------------------------
	-- Character Relative Direction
	--------------------------------------------------

	local rootCF =
		self.RootPart.CFrame

	local forward =
		rootCF.LookVector

	local right =
		rootCF.RightVector

	--------------------------------------------------
	-- Horizontalize
	--
	-- Prevent vertical root orientation from
	-- affecting directional classification.
	--------------------------------------------------

	forward =
		Vector3.new(
			forward.X,
			0,
			forward.Z
		)

	right =
		Vector3.new(
			right.X,
			0,
			right.Z
		)

	if forward.Magnitude <= 0.001
		or right.Magnitude <= 0.001 then

		self:SetMoveDirection(
			MovementEnums.Direction.None
		)

		return

	end

	forward =
		forward.Unit

	right =
		right.Unit

	--------------------------------------------------
	-- Dot Products
	--------------------------------------------------

	local forwardDot =
		move:Dot(forward)

	local rightDot =
		move:Dot(right)

	--------------------------------------------------
	-- Forward / Backward
	--------------------------------------------------

	if forwardDot > DIRECTION_THRESHOLD then

		if rightDot > DIRECTION_THRESHOLD then

			self:SetMoveDirection(
				MovementEnums.Direction.ForwardRight
			)

		elseif rightDot < -DIRECTION_THRESHOLD then

			self:SetMoveDirection(
				MovementEnums.Direction.ForwardLeft
			)

		else

			self:SetMoveDirection(
				MovementEnums.Direction.Forward
			)

		end

		return

	end

	if forwardDot < -DIRECTION_THRESHOLD then

		if rightDot > DIRECTION_THRESHOLD then

			self:SetMoveDirection(
				MovementEnums.Direction.BackwardRight
			)

		elseif rightDot < -DIRECTION_THRESHOLD then

			self:SetMoveDirection(
				MovementEnums.Direction.BackwardLeft
			)

		else

			self:SetMoveDirection(
				MovementEnums.Direction.Backward
			)

		end

		return

	end

	--------------------------------------------------
	-- Sideways
	--------------------------------------------------

	if rightDot > 0 then

		self:SetMoveDirection(
			MovementEnums.Direction.Right
		)

	else

		self:SetMoveDirection(
			MovementEnums.Direction.Left
		)

	end

end

--------------------------------------------------
-- Destroy
--------------------------------------------------

function CharacterState:Destroy()

	if self.DirectionChanged then

		self.DirectionChanged:Destroy()

		self.DirectionChanged =
			nil

	end

	--------------------------------------------------
	-- References
	--------------------------------------------------

	self.Character =
		nil

	self.Humanoid =
		nil

	self.RootPart =
		nil

	--------------------------------------------------
	-- Movement
	--------------------------------------------------

	self.MoveDirection =
		MovementEnums.Direction.None

	--------------------------------------------------
	-- Dash
	--------------------------------------------------

	self.DashActive =
		false

	self.DashDirection =
		MovementEnums.Direction.None

	--------------------------------------------------
	-- Run / Sprint
	--------------------------------------------------

	self.Running =
		false

	self.Sprinting =
		false

	self.ShiftLock =
		false

	--------------------------------------------------
	-- Combat
	--------------------------------------------------

	self.Attacking =
		false

	self.Blocking =
		false

	self.Weapon =
		nil

	--------------------------------------------------
	-- Combo
	--------------------------------------------------

	self.Combo =
		0

	self.AttackIndex =
		0

	self.LastAttackTime =
		0

	self.AttackBuffer =
		false

end

return CharacterState