-- MovementVerificationProtocol.luau
-- ReplicatedStorage.Shared
-- ModuleScript
--
-- Shared contract between MovementVerificationService (server) and
-- MovementCorrectionController (client).
--
-- Only the remote's name lives here. The thresholds the server uses to
-- decide a player is cheating are deliberately NOT shared; they live in
-- ServerScriptService.Movement.Modules.MovementVerificationConfig.

local MovementVerificationProtocol = {}

-- Server -> owning client: (CFrame target, string reason)
-- Sent after the server rolled the character back, so the client can
-- cancel dash / sprint and snap its own simulation to the same place.
MovementVerificationProtocol.CorrectionRemoteName = "MovementCorrectionEvent"

return MovementVerificationProtocol
