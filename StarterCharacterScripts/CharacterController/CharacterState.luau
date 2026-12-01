-- CharacterState.lua
-- StarterCharacterScripts.CharacterController
-- ModuleScript

local CharacterState = {}
CharacterState.__index = CharacterState

--------------------------------------------------
-- CONSTRUCTOR
--------------------------------------------------

function CharacterState.new(
	character
)

	assert(
		character,
		"CharacterState requires a character"
	)

	local self =
		setmetatable(
			{},
			CharacterState
		)

	--------------------------------------------------
	-- CHARACTER REFERENCES
	--------------------------------------------------

	self.Character =
		character

	self.Humanoid =
		character:WaitForChild(
			"Humanoid"
		)

	self.RootPart =
		character:WaitForChild(
			"HumanoidRootPart"
		)

	--------------------------------------------------
	-- LIFECYCLE
	--------------------------------------------------

	self.Destroyed =
		false

	--------------------------------------------------
	-- MOVEMENT STATE
	--
	-- StateMachine owns this value.
	--------------------------------------------------

	self.MovementState =
		nil

	--------------------------------------------------
	-- LANDING CONTEXT
	--
	-- AirController determines the landing type.
	-- CharacterState stores the latest landing result.
	--------------------------------------------------

	self.LandingType =
		nil
	
	--------------------------------------------------
	-- COMBAT STATE
	--
	-- CombatStateMachine owns this value.
	--------------------------------------------------

	self.CombatState =
		nil

	--------------------------------------------------
	-- ATTACK CONTEXT
	--------------------------------------------------

	self.AttackIndex =
		nil

	self.AttackPhase =
		nil

	--------------------------------------------------
	-- COMBAT CONTEXT
	--------------------------------------------------

	self.CombatMode =
		false

	self.CombatReady =
		false

	return self

end

--------------------------------------------------
-- CHARACTER
--------------------------------------------------

function CharacterState:GetCharacter()

	if self.Destroyed then
		return nil
	end

	return self.Character

end

--------------------------------------------------
-- HUMANOID
--------------------------------------------------

function CharacterState:GetHumanoid()

	if self.Destroyed then
		return nil
	end

	return self.Humanoid

end

--------------------------------------------------
-- ROOT PART
--------------------------------------------------

function CharacterState:GetRootPart()

	if self.Destroyed then
		return nil
	end

	return self.RootPart

end

--------------------------------------------------
-- ALIVE
--------------------------------------------------

function CharacterState:IsAlive()

	if self.Destroyed then
		return false
	end

	if not self.Humanoid then
		return false
	end

	return self.Humanoid.Health > 0

end

--------------------------------------------------
-- MOVING
--------------------------------------------------

function CharacterState:IsMoving()

	if self.Destroyed then
		return false
	end

	if not self.Humanoid then
		return false
	end

	return
		self.Humanoid.MoveDirection.Magnitude
		> 0.001

end

--------------------------------------------------
-- MOVE DIRECTION
--------------------------------------------------

function CharacterState:GetMoveDirection()

	if self.Destroyed then
		return Vector3.zero
	end

	if not self.Humanoid then
		return Vector3.zero
	end

	return self.Humanoid.MoveDirection

end

--------------------------------------------------
-- VELOCITY
--------------------------------------------------

function CharacterState:GetVelocity()

	if self.Destroyed then
		return Vector3.zero
	end

	if not self.RootPart then
		return Vector3.zero
	end

	return self.RootPart.AssemblyLinearVelocity

end

--------------------------------------------------
-- GROUNDED
--------------------------------------------------

function CharacterState:IsGrounded()

	if self.Destroyed then
		return false
	end

	if not self.Humanoid then
		return false
	end

	return
		self.Humanoid.FloorMaterial
		~= Enum.Material.Air

end

--------------------------------------------------
-- AIRBORNE
--------------------------------------------------

function CharacterState:IsAirborne()

	if self.Destroyed then
		return false
	end

	return not self:IsGrounded()

end

--------------------------------------------------
-- ASCENDING
--------------------------------------------------

function CharacterState:IsAscending()

	if self.Destroyed then
		return false
	end

	return self:GetVelocity().Y > 0.001

end

--------------------------------------------------
-- DESCENDING
--------------------------------------------------

function CharacterState:IsDescending()

	if self.Destroyed then
		return false
	end

	return self:GetVelocity().Y < -0.001

end

--------------------------------------------------
-- MOVEMENT STATE
--------------------------------------------------

function CharacterState:GetMovementState()

	if self.Destroyed then
		return nil
	end

	return self.MovementState

end

--------------------------------------------------
-- INTERNAL MOVEMENT STATE SETTER
--
-- Only StateMachine should use this.
--------------------------------------------------

function CharacterState:_SetMovementState(
	state
)

	if self.Destroyed then
		return false
	end

	self.MovementState =
		state

	return true

end

--------------------------------------------------
-- LANDING TYPE
--------------------------------------------------

function CharacterState:GetLandingType()

	if self.Destroyed then
		return nil
	end

	return self.LandingType

end

function CharacterState:SetLandingType(
	landingType
)

	if self.Destroyed then
		return false
	end

	self.LandingType =
		landingType

	return true

end

function CharacterState:ClearLandingType()

	if self.Destroyed then
		return false
	end

	self.LandingType =
		nil

	return true

end

--------------------------------------------------
-- COMBAT STATE
--------------------------------------------------

function CharacterState:GetCombatState()

	if self.Destroyed then
		return nil
	end

	return self.CombatState

end

--------------------------------------------------
-- INTERNAL COMBAT STATE SETTER
--
-- Only CombatStateMachine should use this.
--------------------------------------------------

function CharacterState:_SetCombatState(
	state
)

	if self.Destroyed then
		return false
	end

	self.CombatState =
		state

	return true

end

--------------------------------------------------
-- ATTACK CONTEXT
--------------------------------------------------

function CharacterState:GetAttackIndex()

	if self.Destroyed then
		return nil
	end

	return self.AttackIndex

end

function CharacterState:SetAttackIndex(
	index
)

	if self.Destroyed then
		return false
	end

	self.AttackIndex =
		index

	return true

end

--------------------------------------------------
-- ATTACK PHASE
--------------------------------------------------

function CharacterState:GetAttackPhase()

	if self.Destroyed then
		return nil
	end

	return self.AttackPhase

end

function CharacterState:SetAttackPhase(
	phase
)

	if self.Destroyed then
		return false
	end

	self.AttackPhase =
		phase

	return true

end

--------------------------------------------------
-- ATTACK CONTEXT RESET
--------------------------------------------------

function CharacterState:ClearAttackContext()

	if self.Destroyed then
		return false
	end

	self.AttackIndex =
		nil

	self.AttackPhase =
		nil

	return true

end

--------------------------------------------------
-- COMBAT MODE
--------------------------------------------------

function CharacterState:IsInCombatMode()

	if self.Destroyed then
		return false
	end

	return self.CombatMode

end

function CharacterState:SetCombatMode(
	active
)

	if self.Destroyed then
		return false
	end

	self.CombatMode =
		active == true

	return true

end

--------------------------------------------------
-- COMBAT READINESS
--------------------------------------------------

function CharacterState:IsCombatReady()

	if self.Destroyed then
		return false
	end

	return self.CombatReady

end

function CharacterState:SetCombatReady(
	ready
)

	if self.Destroyed then
		return false
	end

	self.CombatReady =
		ready == true

	return true

end

--------------------------------------------------
-- DESTROY
--------------------------------------------------

function CharacterState:Destroy()

	if self.Destroyed then
		return
	end

	self.Destroyed =
		true

	self.Character =
		nil

	self.Humanoid =
		nil

	self.RootPart =
		nil

	self.MovementState =
		nil

	self.LandingType =
		nil
	
	self.CombatState =
		nil

	self.AttackIndex =
		nil

	self.AttackPhase =
		nil

	self.CombatMode =
		false

	self.CombatReady =
		false

end

return CharacterState