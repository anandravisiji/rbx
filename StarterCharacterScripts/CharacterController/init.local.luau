-- CharacterController.lua
-- StarterCharacterScripts
-- LocalScript

--------------------------------------------------
-- SERVICES
--------------------------------------------------

local RunService =
	game:GetService(
		"RunService"
	)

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

local MovementEnums =
	require(
		Shared:WaitForChild(
			"MovementEnums"
		)
	)

local MovementConfig =
	require(
		Shared:WaitForChild(
			"MovementConfig"
		)
	)

local CombatEnums =
	require(
		Shared:WaitForChild(
			"CombatEnums"
		)
	)

local CombatConfig =
	require(
		Shared:WaitForChild(
			"CombatConfig"
		)
	)

--------------------------------------------------
-- CHARACTER
--------------------------------------------------

local character =
	script.Parent

--------------------------------------------------
-- REMOVE DEFAULT ANIMATE
--------------------------------------------------

local animate =
	character:FindFirstChild(
		"Animate"
	)

if animate then

	animate:Destroy()

end

--------------------------------------------------
-- CORE
--------------------------------------------------

local CharacterState =
	require(
		script:WaitForChild(
			"CharacterState"
		)
	)

local StateMachine =
	require(
		script:WaitForChild(
			"StateMachine"
		)
	)

local CombatStateMachine =
	require(
		script:WaitForChild(
			"CombatStateMachine"
		)
	)

--------------------------------------------------
-- INPUT
--------------------------------------------------

local InputController =
	require(
		script:WaitForChild(
			"InputController"
		)
	)

local MobileControlsController =
	require(
		script:WaitForChild(
			"MobileControlsController"
		)
	)

local MobileHUDLayoutController =
	require(
		script:WaitForChild("MobileHUDLayoutController")
	)

local LandingRecoveryController =
	require(
		script:WaitForChild(
			"LandingRecoveryController"
		)
	)

--------------------------------------------------
-- JUMP
--------------------------------------------------

local JumpController =
	require(
		script:WaitForChild(
			"JumpController"
		)
	)

--------------------------------------------------
-- MOVEMENT
--------------------------------------------------

local MovementController =
	require(
		script:WaitForChild(
			"MovementController"
		)
	)

--------------------------------------------------
-- COMBAT
--------------------------------------------------

local CombatController =
	require(
		script:WaitForChild(
			"CombatController"
		)
	)

--------------------------------------------------
-- ANIMATION
--------------------------------------------------

local AnimationController =
	require(
		script:WaitForChild(
			"AnimationController"
		)
	)

--------------------------------------------------
-- IMPACT
--------------------------------------------------

local ImpactController =
	require(
		script:WaitForChild(
			"ImpactController"
		)
	)

--------------------------------------------------
-- KNOCKBACK
--------------------------------------------------

local KnockbackController =
	require(
		script:WaitForChild(
			"KnockbackController"
		)
	)

local MovementCorrectionController =
	require(
		script:WaitForChild(
			"MovementCorrectionController"
		)
	)

--------------------------------------------------
-- CAMERA
--------------------------------------------------

local ShiftLockController =
	require(
		script:WaitForChild(
			"ShiftLockController"
		)
	)

local CameraController =
	require(
		script:WaitForChild(
			"CameraController"
		)
	)

--------------------------------------------------
-- CHARACTER STATE
--------------------------------------------------

local characterState =
	CharacterState.new(
		character
	)

local landingRecoveryController =
	LandingRecoveryController.new()

--------------------------------------------------
-- MOVEMENT STATE MACHINE
--------------------------------------------------

local movementStateMachine =
	StateMachine.new(
		characterState,
		MovementEnums.State.Idle,
		MovementConfig.ValidTransitions
	)

--------------------------------------------------
-- COMBAT STATE MACHINE
--------------------------------------------------

local combatStateMachine =
	CombatStateMachine.new(
		characterState,
		CombatEnums.State.Idle,
		CombatConfig.ValidTransitions
	)

--------------------------------------------------
-- INPUT CONTROLLER
--------------------------------------------------

local inputController =
	InputController.new()

inputController:Initialize()

--------------------------------------------------
-- MOBILE CONTROLS
--------------------------------------------------

local mobileControlsController =
	MobileControlsController.new(
		inputController
	)

mobileControlsController:Initialize()

--------------------------------------------------
-- MOBILE HUD LAYOUT
--------------------------------------------------

local mobileHUDLayoutController = nil

if mobileControlsController.MobileHUD then

	local actionControls =
		mobileControlsController.MobileHUD:WaitForChild("ActionControls")

	mobileHUDLayoutController =
		MobileHUDLayoutController.new(actionControls)

	mobileHUDLayoutController:Initialize()
end

--------------------------------------------------
-- JUMP CONTROLLER
--------------------------------------------------

local jumpController =
	JumpController.new(
		characterState,
		movementStateMachine,
		inputController,
		landingRecoveryController
	)

jumpController:Initialize()

--------------------------------------------------
-- ANIMATION CONTROLLER
--------------------------------------------------
--
-- AnimationController is shared by movement and
-- combat animation systems.
--
-- It must exist before AttackController because
-- AttackController uses it to play combat animations.
--
--------------------------------------------------

local animationController =
	AnimationController.new(
		characterState,
		movementStateMachine
	)

animationController:Initialize()

jumpController:SetAnimationController(
	animationController
)
--------------------------------------------------
-- MOVEMENT CONTROLLER
--------------------------------------------------

local movementController =
	MovementController.new(
		characterState,
		movementStateMachine,
		combatStateMachine,
		inputController,
		animationController,
		landingRecoveryController
	)

movementController:Initialize()

jumpController:SetMovementController(
	movementController
)

--------------------------------------------------
-- COMBAT CONTROLLER
--------------------------------------------------
--
-- CombatController is the combat composition/
-- coordination layer.
--
-- It owns ComboController and AttackController
-- internally (built during :Initialize()), so
-- they are not constructed here.
--
-- Current implemented dependencies:
--
-- CharacterState
-- CombatStateMachine
-- InputController
-- AnimationController
-- LandingRecoveryController
--
-- Integrated optional dependencies:
--
-- BlockController
-- CombatReadyController
-- CombatModeController
-- WeaponController
--
-- Those will be added here when their modules
-- are implemented.
--
--------------------------------------------------

local combatController =
	CombatController.new(
		characterState,
		combatStateMachine,
		inputController,
		animationController,
		landingRecoveryController
	)

combatController:Initialize()

--------------------------------------------------
-- IMPACT CONTROLLER
--------------------------------------------------

local impactController =
	ImpactController.new(
		characterState,
		combatStateMachine,
		movementController,
		combatController,
		animationController
	)

impactController:Initialize()

--------------------------------------------------
-- KNOCKBACK CONTROLLER
--------------------------------------------------
--
-- Player characters are network-owned by their own
-- client, so the server cannot push them. The server
-- fires KnockbackEvent and this controller applies
-- the push locally.
--
--------------------------------------------------

local knockbackController =
	KnockbackController.new(
		characterState
	)

local movementCorrectionController =
	MovementCorrectionController.new(
		characterState,
		movementController
	)

--------------------------------------------------
-- SHIFT LOCK
--------------------------------------------------

local shiftLockController =
	ShiftLockController.new(
		characterState
	)

shiftLockController:Start()

--------------------------------------------------
-- CAMERA
--------------------------------------------------

local cameraController =
	CameraController.new(
		characterState,
		movementStateMachine,
		combatStateMachine,
		shiftLockController
	)

cameraController:Start()

--------------------------------------------------
-- CLEANUP STATE
--------------------------------------------------

local cleanedUp =
	false

--------------------------------------------------
-- UPDATE LOOP
--------------------------------------------------

local updateConnection =
	RunService.Heartbeat:Connect(
		function(
			deltaTime
		)

			if cleanedUp then
				return
			end

			--------------------------------------------------
			-- IMPACT
			--------------------------------------------------

			if impactController then

				impactController:Update()

			end

			--------------------------------------------------
			-- COMBAT
			--------------------------------------------------

			if combatController then

				combatController:Update(
					deltaTime
				)

			end

			--------------------------------------------------
			-- JUMP
			--------------------------------------------------

			if jumpController then

				jumpController:Update(
					deltaTime
				)

			end

			--------------------------------------------------
			-- MOVEMENT
			--------------------------------------------------

			if movementController then

				movementController:Update()

			end

		end
	)

--------------------------------------------------
-- CLEANUP
--------------------------------------------------

character.AncestryChanged:Connect(
	function(
		_,
		parent
	)

		if parent then
			return
		end

		if cleanedUp then
			return
		end

		cleanedUp =
			true

		--------------------------------------------------
		-- UPDATE CONNECTION
		--------------------------------------------------

		if updateConnection then

			updateConnection:Disconnect()

			updateConnection =
				nil

		end

		--------------------------------------------------
		-- CAMERA
		--------------------------------------------------

		if cameraController then

			cameraController:Destroy()

			cameraController =
				nil

		end

		--------------------------------------------------
		-- SHIFT LOCK
		--------------------------------------------------

		if shiftLockController then

			shiftLockController:Destroy()

			shiftLockController =
				nil

		end

		--------------------------------------------------
		-- KNOCKBACK CONTROLLER
		--------------------------------------------------

		if movementCorrectionController then

			movementCorrectionController:Destroy()

			movementCorrectionController =
				nil

		end

		if knockbackController then

			knockbackController:Destroy()

			knockbackController =
				nil

		end

		--------------------------------------------------
		-- IMPACT CONTROLLER
		--------------------------------------------------

		if impactController then

			impactController:Destroy()

			impactController =
				nil

		end

		--------------------------------------------------
		-- COMBAT CONTROLLER
		--------------------------------------------------
		--
		-- Destroy the coordinator first.
		--
		--------------------------------------------------

		if combatController then

			combatController:Destroy()

			combatController =
				nil

		end

		--------------------------------------------------
		-- JUMP CONTROLLER
		--------------------------------------------------

		if jumpController then

			jumpController:Destroy()

			jumpController =
				nil

		end

		--------------------------------------------------
		-- MOVEMENT
		--------------------------------------------------

		if movementController then

			movementController:Destroy()

			movementController =
				nil

		end

		if landingRecoveryController then

			landingRecoveryController:Destroy()

			landingRecoveryController =
				nil

		end

		--------------------------------------------------
		-- ANIMATION CONTROLLER
		--------------------------------------------------

		if animationController then

			animationController:Destroy()

			animationController =
				nil

		end

		--------------------------------------------------
		-- INPUT
		--------------------------------------------------

		if inputController then

			inputController:Destroy()

			inputController =
				nil

		end

		--------------------------------------------------
		-- MOBILE HUD LAYOUT
		--------------------------------------------------

		if mobileHUDLayoutController then

			mobileHUDLayoutController:Destroy()

			mobileHUDLayoutController = nil

		end

		--------------------------------------------------
		-- MOBILE CONTROLS
		--------------------------------------------------

		if mobileControlsController then

			mobileControlsController:Destroy()

			mobileControlsController = nil

		end
		
		--------------------------------------------------
		-- COMBAT STATE MACHINE
		--------------------------------------------------

		if combatStateMachine then

			combatStateMachine:Destroy()

			combatStateMachine =
				nil

		end

		--------------------------------------------------
		-- MOVEMENT STATE MACHINE
		--------------------------------------------------

		if movementStateMachine then

			movementStateMachine:Destroy()

			movementStateMachine =
				nil

		end

		--------------------------------------------------
		-- CHARACTER STATE
		--------------------------------------------------

		if characterState then

			characterState:Destroy()

			characterState =
				nil

		end

	end
)