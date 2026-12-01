-- MovementVerificationConfig.luau
-- ServerScriptService.Movement.Modules
-- ModuleScript
--
-- Server-only tuning for movement verification.
--
-- Kept OUT of ReplicatedStorage on purpose: the movement RULES (speeds,
-- durations, cooldowns) are shared through MovementConfig, but how much
-- slack the server allows must not be readable by exploiters.

return {

	--------------------------------------------------
	-- MASTER SWITCHES
	--------------------------------------------------

	Enabled = true,

	-- false = SHADOW MODE: everything is detected and logged, nobody is
	-- moved. Run a few playtests in shadow mode first to check for false
	-- positives, then switch to true.
	Enforce = true,

	-- warn() every time a player is corrected.
	LogCorrections = true,

	-- print() every individual violation (noisy; for tuning).
	Debug = false,

	--------------------------------------------------
	-- SAMPLING
	--------------------------------------------------

	SampleInterval = 0.1,

	-- A gap longer than this (server hitch, character reload) is not
	-- judged; the validator just re-baselines.
	MaxStepSeconds = 1,

	-- After spawning, the character is only re-baselined (it is still
	-- being placed / dropping onto the spawn).
	SpawnGrace = 1.5,

	--------------------------------------------------
	-- HORIZONTAL SPEED (distance budget)
	--------------------------------------------------
	--
	-- Every sample the player earns (allowedSpeed * dt) studs of movement
	-- into a budget that is capped at BudgetBurstSeconds of travel plus
	-- BudgetSlack. Real movement spends the budget. Spending more than
	-- the budget holds is a violation. This tolerates network jitter and
	-- lag bursts while still catching sustained speed hacks.

	-- Allowed speed = fastest shared ground speed * this.
	SpeedTolerance = 1.10,

	BudgetSlack = 3,
	BudgetBurstSeconds = 0.5,

	-- Allowed speed while stunned or in a Heroic landing recovery
	-- (the client sets WalkSpeed to 0; this absorbs sliding inertia).
	RestrictedSpeed = 3,

	--------------------------------------------------
	-- DASH
	--------------------------------------------------

	-- Extra distance granted by an authorised dash, as a multiple of
	-- Dash.Speed * Dash.Duration.
	DashDistanceTolerance = 1.25,

	-- The bonus stays claimable this long past Dash.Duration (latency,
	-- lag bursts, post-dash momentum). The distance is capped regardless.
	DashWindowGrace = 0.5,

	-- A dash must be at least Cooldown * this apart.
	DashCooldownTolerance = 0.8,

	-- A dash is still accepted this long after the server last saw the
	-- player on the ground (the client checks grounded locally, the
	-- server sees it late).
	DashGroundCoyote = 0.25,

	--------------------------------------------------
	-- JUMP STAMINA (jump tickets)
	--------------------------------------------------
	--
	-- A voluntary jump needs a "ticket", which JumpAuthorizationService
	-- grants when the player reports the takeoff AND has the stamina for
	-- it. A jump that rises without a ticket is a hard rule violation,
	-- and the height is capped by the charge that was paid for.
	--
	-- Needs the shared relay to be working, so try it in shadow mode
	-- (Enforce = false) first.

	EnforceJumpStamina = true,

	-- Debt added for a jump that was never paid for. Above MaxDebt =
	-- rolled back on the first one.
	JumpWithoutStaminaExcess = 11,

	-- A ticket is accepted this long BEFORE the server noticed the
	-- takeoff (the relay can beat the replicated position).
	JumpTicketLead = 0.5,

	-- After the server sees a jump rise, it waits this long for the
	-- ticket to show up (relay latency, or lost movement packets)
	-- before calling the jump unpaid.
	JumpTicketGrace = 0.6,

	-- Like DashGroundCoyote: the client checks "grounded" locally and
	-- the server sees it late.
	JumpGroundCoyote = 0.35,

	-- A paid jump may rise as high as the charge the server validated
	-- plus this much extra charge (latency allowance, same idea as the
	-- +0.2 in MovementVFXService).
	JumpAlphaSlack = 0.2,

	--------------------------------------------------
	-- SERVER-ISSUED IMPULSES (knockback)
	--------------------------------------------------

	ImpulseSpeedTolerance = 1.25,

	-- Seconds between the server issuing an impulse and the resulting
	-- movement showing up in the replicated position (round trip).
	ImpulseLatency = 0.4,

	ImpulseGrace = 0.25,

	--------------------------------------------------
	-- VERTICAL (ballistic bound)
	--------------------------------------------------
	--
	-- The highest a legitimate jump can be at time t after take-off is
	-- takeoffY + v*t - g*t^2/2 with v = the strongest jump in
	-- MovementConfig. Anything above that curve is a super-jump, a
	-- mid-air jump, flying or hovering.

	JumpVelocityTolerance = 1.05,
	VerticalHeightTolerance = 3,

	-- The server notices take-off up to one sample late.
	VerticalTimeUncertainty = 0.2,

	-- An airborne character whose replicated position is exactly
	-- unchanged is a lag stall, not a hover. Tolerated for this long
	-- (must stay below MaxStepSeconds).
	MaxStaleSeconds = 0.8,

	--------------------------------------------------
	-- GROUND DETECTION
	--------------------------------------------------

	GroundTolerance = 1.5,
	GroundRayRadius = 1,

	--------------------------------------------------
	-- LANDING
	--------------------------------------------------

	-- The server classifies landings leniently (it measures the drop at
	-- 10 Hz) so it never enforces a recovery the client did not start.
	LandingDropTolerance = 1,

	-- The server's recovery window ends this much earlier than the
	-- client's (the server notices the landing late).
	RecoveryTolerance = 0.25,

	--------------------------------------------------
	-- RESTRICTION RULES (stun / landing recovery / combat)
	--------------------------------------------------

	-- A restriction must have been active this long before the server
	-- enforces it (the client only learns about it a ping later).
	RestrictionGrace = 0.35,

	-- Jumping while restricted: rise above the take-off point that
	-- counts as "jumped", and how soon after take-off it is checked.
	JumpRiseThreshold = 3,
	JumpDetectWindow = 0.5,

	-- Debt added when a hard rule is broken (jump while stunned, ...).
	RuleViolationExcess = 6,

	-- Enforce "walk only, no dash, no jump" while the server believes the
	-- player is attacking / blocking / parrying.
	--
	-- OFF by default: the server's attack window (CombatHitReceiver's
	-- Recover timer) is not guaranteed to line up with the client's
	-- combat state machine, so enabling this can cause false positives
	-- until the two are aligned.
	EnforceCombatRestriction = false,

	--------------------------------------------------
	-- DEBT / CORRECTION
	--------------------------------------------------
	--
	-- Excess movement is added to a debt that drains over time. Crossing
	-- MaxDebt rolls the player back to the last known-good position.

	MaxDebt = 10,
	DebtDecayPerSecond = 2,

	-- A single step this far beyond the allowance is a teleport and is
	-- corrected immediately.
	TeleportDistance = 40,

	-- The rollback target is refreshed at most this often, and only while
	-- the player is grounded and well below MaxDebt.
	LastGoodInterval = 0.25,

	--------------------------------------------------
	-- ESCALATION
	--------------------------------------------------

	-- Kick after this many corrections inside KickWindowSeconds.
	-- nil = never kick (corrections only).
	KickAfterCorrections = nil,
	KickWindowSeconds = 60,
	KickMessage = "Movement verification failed.",
}
