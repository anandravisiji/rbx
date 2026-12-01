-- DashAuthorizationService.luau
-- ServerScriptService.Movement.Modules
-- ModuleScript
--
-- The single server-side gate for starting a dash.
--
-- A dash is only authorised when BOTH systems agree:
--   1. MovementVerificationService  (cooldown, grounded, stun, landing
--                                    recovery, combat restriction)
--   2. StaminaService               (enough stamina for the "Dash" action)
--
-- Every check runs BEFORE anything is changed, so:
--   - a rejected dash never costs stamina
--   - a dash with no stamina never burns the dash cooldown
--   - stamina is only spent for a dash that was really granted
--
-- Granting a dash also grants the extra movement distance the verifier
-- allows for it. A client that dashes WITHOUT being authorised gets no
-- bonus distance, so MovementVerificationService rolls it back.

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

local STAMINA_ACTION = "Dash"

local DashAuthorizationService = {}

-- Returns (true) when the dash is granted, or (false, reason).
-- `now` is an os.clock() value; it defaults to the current time.
function DashAuthorizationService:Authorize(player, now)
	now = now or os.clock()

	--------------------------------------------------
	-- CHECK (nothing is modified here)
	--------------------------------------------------

	local movementOk, movementReason =
		MovementVerificationService:CanAuthorizeDash(player, now)

	if not movementOk then
		return false, movementReason or "MovementRejected"
	end

	local staminaOk, _, _, staminaReason =
		StaminaService:CanSpend(player, STAMINA_ACTION)

	if not staminaOk then
		return false, staminaReason or "InsufficientStamina"
	end

	--------------------------------------------------
	-- COMMIT
	--------------------------------------------------
	-- There must be no yielding between the checks above and the two
	-- calls below, otherwise another request could slip in between
	-- and the player could dash without paying.

	local committed, commitReason =
		MovementVerificationService:CommitDash(player, now)

	if not committed then
		return false, commitReason or "CommitFailed"
	end

	local spent, _, _, spendReason =
		StaminaService:Spend(player, STAMINA_ACTION)

	if not spent then
		-- Cannot happen after CanSpend with no yield, but never hand
		-- out a free dash if it somehow does.
		return false, spendReason or "SpendFailed"
	end

	return true
end

return DashAuthorizationService
