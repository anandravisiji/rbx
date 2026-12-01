-- MovementVFXProtocol.luau
-- ReplicatedStorage.Shared
-- ModuleScript
--
-- Shared contract for replicating movement VFX
-- (dash, landing, footsteps) to other players.

local MovementVFXProtocol = {}

MovementVFXProtocol.RemoteName = "MovementVFXEvent"

-- CollectionService tag the server puts on NPC models. Clients give every
-- tagged model the same distance-driven footstep dust as other players.
MovementVFXProtocol.NPCTag = "MovementVFXNPC"

-- Prints every hop (client send -> server -> client receive).
-- Set to false once everything works.
MovementVFXProtocol.Debug = false

-- Once-per-second diagnostics for NPC footstep dust (speed, stride, why a
-- step was skipped). Turn off when the NPC dust works.
MovementVFXProtocol.NPCDebug = false

-- Client -> Server requests and Server -> Client broadcasts
-- use the same action names.
MovementVFXProtocol.Action = {
	DashStart = "DashStart", -- payload: Vector3 world direction
	DashEnd = "DashEnd",     -- payload: none
	Land = "Land",           -- client: no payload | broadcast: landing type string
	JumpHoldStart = "JumpHoldStart", -- client: no payload | broadcast: no payload
	JumpHoldCancel = "JumpHoldCancel", -- client: no payload | broadcast: no payload
	JumpTakeoff = "JumpTakeoff", -- client: charge alpha | broadcast: validated charge alpha
}

--------------------------------------------------
-- SERVER VALIDATION / RELAY
--------------------------------------------------

MovementVFXProtocol.Server = {
	-- Players farther than this from the source never receive the effect.
	RelayDistance = 250,

	-- Requests per player per second before the server starts dropping.
	MaxRequestsPerSecond = 12,

	-- Dash must be at least Cooldown * this apart (leaves room for latency jitter).
	DashCooldownTolerance = 0.8,

	-- Landing validation.
	LandMinInterval = 0.2,
	-- The server's copy of the character lags behind the client, so after a
	-- Land report it waits (up to LandMaxWait) until it sees the player on the
	-- ground, then LandSettleDelay more so the final position is stable.
	LandMaxWait = 1.5,
	LandPollInterval = 0.03,
	LandSettleDelay = 0.1,
	GroundTolerance = 1.5,  -- studs below the feet that still count as grounded
	SampleInterval = 0.05,  -- airborne tracking rate

	-- Failsafe so a dash never stays "active" if DashEnd is lost.
	DashEndGrace = 0.1,
}

--------------------------------------------------
-- CLIENT (REMOTE CHARACTER) PLAYBACK
--------------------------------------------------

MovementVFXProtocol.Client = {
	-- Footsteps for other players are driven by distance travelled.
	MinFootstepSpeed = 3,
	MaxFootstepSpeed = 26, -- above this it's a dash/knockback/teleport, not running
	FootstepMaxDistance = 120,

	StepDistance = {
		Walk = 2.6,
		Sprint = 4.8,
	},

	-- Client-side failsafe for DashEnd.
	DashFailsafeGrace = 0.5,
}

return MovementVFXProtocol
