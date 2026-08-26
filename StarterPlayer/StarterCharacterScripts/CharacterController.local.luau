-- CharacterController.lua
-- StarterCharacterScripts
-- Client

local character = script.Parent

--------------------------------------------------
-- SHARED CHARACTER
--------------------------------------------------

local SharedCharacter =
	character:WaitForChild("SharedCharacter")

local CharacterState =
	require(
		SharedCharacter:WaitForChild("CharacterState")
	)

local StateMachine =
	require(
		SharedCharacter:WaitForChild("StateMachine")
	)

local InputController =
	require(
		SharedCharacter:WaitForChild("InputController")
	)

local ShiftLockController =
	require(
		SharedCharacter:WaitForChild("ShiftLockController")
	)

local StunController =
	require(
		SharedCharacter:WaitForChild("StunController")
	)

local CombatModeController =
	require(
		SharedCharacter:WaitForChild("CombatModeController")
	)

--------------------------------------------------
-- CAMERA
--------------------------------------------------

local Camera =
	character:WaitForChild("Camera")

local CameraController =
	require(
		Camera:WaitForChild("CameraController")
	)

local CameraEffectsController =
	require(
		Camera:WaitForChild("CameraEffectsController")
	)

--------------------------------------------------
-- MOVEMENT
--------------------------------------------------

local Movement =
	character:WaitForChild("Movement")

local MovementController =
	require(
		Movement:WaitForChild("MovementController")
	)

--------------------------------------------------
-- COMBAT
--------------------------------------------------

local Combat =
	character:WaitForChild("Combat")

local CombatController =
	require(
		Combat:WaitForChild("CombatController")
	)

--------------------------------------------------
-- CHARACTER STATE
--------------------------------------------------

local characterState =
	CharacterState.new(
		character
	)

--------------------------------------------------
-- INPUT
--------------------------------------------------

local input =
	InputController.new()

--------------------------------------------------
-- STATE MACHINES
--------------------------------------------------

local movementStateMachine =
	StateMachine.new()

local combatStateMachine =
	StateMachine.new()

--------------------------------------------------
-- COMBAT MODE
--------------------------------------------------
-- Temporary combat readiness state.
--
-- Activates on:
--   M1
--   Being hit
--
-- Remains active for 10 seconds.
--
-- Each M1 / hit refreshes the timer.

local combatMode =
	CombatModeController.new(
		characterState,
		10
	)

--------------------------------------------------
-- SHIFT LOCK
--------------------------------------------------

local shiftLock =
	ShiftLockController.new(
		characterState
	)

--------------------------------------------------
-- CAMERA
--------------------------------------------------

local camera =
	CameraController.new(
		characterState,
		shiftLock
	)

local cameraEffects =
	CameraEffectsController.new()

--------------------------------------------------
-- COMBAT CONTROLLER
--------------------------------------------------
-- Combat receives CombatMode so attacks can
-- activate / refresh the 10-second combat timer.

local combat =
	CombatController.new(
		characterState,
		combatStateMachine,
		movementStateMachine,
		input,
		combatMode
	)

--------------------------------------------------
-- SHARED STUN CONTROLLER
--------------------------------------------------
-- Create this after CombatController because
-- StunController requires the combat controllers.

local stun =
	StunController.new(
		characterState,
		input,
		combat.Attack,
		combat.Block
	)

--------------------------------------------------
-- MOVEMENT CONTROLLER
--------------------------------------------------
-- Pass the actual StunController instance.

local movement =
	MovementController.new(
		characterState,
		movementStateMachine,
		input,
		stun,
		combatMode
	)

--------------------------------------------------
-- INITIALIZE
--------------------------------------------------

combat:Initialize()

movement:Initialize()

stun:Initialize()

--------------------------------------------------
-- STUN -> COMBAT STATE
--------------------------------------------------
-- CancelAttack() puts the combat StateMachine into
-- Stunned. Nothing else was resetting it back to
-- Idle when the stun actually ended, which is why
-- combat idle stopped playing permanently after the
-- first stun. Reset it here.
--
-- (Movement AnimationController already owns
-- StunController's Set*Callback slots, so this uses
-- the signal instead of overwriting that.)

stun:GetStunEndedSignal():Connect(function()

	combat.Attack:EndStun()

end)

--------------------------------------------------
-- START SHARED SYSTEMS
--------------------------------------------------

input:Start()

shiftLock:Start()

cameraEffects:Start()

camera:Start()

--------------------------------------------------
-- START MOVEMENT
--------------------------------------------------

movement:Start()

--------------------------------------------------
-- START COMBAT
--------------------------------------------------

combat:Start()