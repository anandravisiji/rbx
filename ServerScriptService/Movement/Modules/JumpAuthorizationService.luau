-- JumpAuthorizationService.luau
-- ServerScriptService.Movement.Modules
-- ModuleScript
--
-- The single server-side gate for paying for a charged jump.
-- Mirrors DashAuthorizationService.
--
-- A jump is only "paid for" when BOTH systems agree:
--   1. MovementVerificationService  (grounded, not stunned, not in
--                                    landing recovery, combat rules)
--   2. StaminaService               (enough stamina to start a jump)
--
-- Every check runs BEFORE anything is changed, so:
--   - a rejected jump never costs stamina
--   - stamina is only spent for a jump that really got a ticket
--
-- Granting a jump gives the movement verifier a "jump ticket". The
-- verifier needs that ticket to accept a voluntary jump: a client that
-- jumps WITHOUT one (no stamina, or it never reported the takeoff) is
-- flagged and rolled back. The ticket also records how much charge was
-- paid for, so the verifier can reject a jump that goes higher than the
-- charge that was paid.
--
-- Unlike a dash, the jump has already happened on the client by the time
-- the server hears about it. The server cannot refuse it, only refuse to
-- cover it, and let the verifier deal with the movement.

local ServerScriptService = game:GetService("ServerScriptService")

local MovementVerificationService = require(
	script.Parent:WaitForChild("MovementVerificationService")
)

local StaminaService = require(
	ServerScriptService
		:WaitForChild("Stamina")
		:WaitForChild("Modules")
		:WaitForChild("StaminaService")
)

local JumpAuthorizationService = {}

-- Returns (true, spentAmount) when the jump is paid for, or
-- (false, reason).
-- `chargeAlpha` is the server-validated charge (0-1).
-- `now` is an os.clock() value; it defaults to the current time.
function JumpAuthorizationService:Authorize(player, chargeAlpha, now)
	now = now or os.clock()

	--------------------------------------------------
	-- CHECK (nothing is modified here)
	--------------------------------------------------

	local movementOk, movementReason =
		MovementVerificationService:CanAuthorizeJump(player, now)

	if not movementOk then
		return false, movementReason or "MovementRejected"
	end

	local staminaOk, _, _, staminaReason =
		StaminaService:CanSpendJump(player)

	if not staminaOk then
		return false, staminaReason or "InsufficientStamina"
	end

	--------------------------------------------------
	-- COMMIT
	--------------------------------------------------
	-- No yielding between the checks above and the calls below.

	local committed, commitReason =
		MovementVerificationService:CommitJump(player, now, chargeAlpha)

	if not committed then
		return false, commitReason or "CommitFailed"
	end

	local spent = StaminaService:SpendJump(player, chargeAlpha)

	return true, spent
end

return JumpAuthorizationService
