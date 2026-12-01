
-- VFXController.luau
-- StarterPlayer.StarterPlayerScripts

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage =
	game:GetService("ReplicatedStorage")

local Shared =
	ReplicatedStorage:WaitForChild("Shared")

local Remotes =
	ReplicatedStorage:WaitForChild("Remotes")

local VFXConfig =
	require(Shared:WaitForChild("VFXConfig"))

local VFXEvent =
	Remotes:WaitForChild("VFXEvent")

local Assets =
	ReplicatedStorage:WaitForChild("Assets")

local VFXAssets =
	Assets:WaitForChild("VFX")

local VFXController = {}

function VFXController:Play(effectName, position)
	if typeof(position) ~= "Vector3" then
		return false
	end

	local config = VFXConfig.Effects[effectName]

	if not config or not config.Enabled then
		return false
	end

	if effectName == "BlockBreak" then
		return self:PlayBlockBreak(position, config)
	end

	local template =
		VFXAssets:FindFirstChild(effectName)

	if not template then
		warn(
			"[VFXController] Missing asset:",
			effectName
		)
		return false
	end

	if not (
		template:IsA("BasePart")
			or template:IsA("Model")
		) then
		warn(
			"[VFXController] Asset must be a BasePart or Model:",
			effectName
		)
		return false
	end

	local effect = template:Clone()

	if effect:IsA("BasePart") then
		effect.CFrame = CFrame.new(position)
	else
		effect:PivotTo(CFrame.new(position))
	end

	for _, item in effect:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
		end
	end

	effect.Parent = workspace

	for _, item in effect:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			item.Enabled = false
			item:Emit(config.EmitCount or 10)

		elseif item:IsA("Trail")
			or item:IsA("Beam") then
			item.Enabled = true
		end
	end

	Debris:AddItem(
		effect,
		math.clamp(
			config.Lifetime or 1,
			0.1,
			VFXConfig.MaxEffectLifetime
		)
	)

	return true
end

function VFXController:PlayBlockBreak(position, config)
	-- Procedural client-side glass shards: no replicated physics or extra asset required.
	local shardCount = math.clamp(config.ShardCount or 14, 4, 28)
	local lifetime = math.clamp(config.Lifetime or 0.55, 0.2, 1.2)
	local palette = {
		Color3.fromRGB(190, 240, 255),
		Color3.fromRGB(225, 250, 255),
		Color3.fromRGB(150, 220, 245),
	}

	for i = 1, shardCount do
		local shard = Instance.new("Part")
		shard.Name = "BlockBreakGlassShard"
		shard.Shape = Enum.PartType.Wedge
		shard.Material = Enum.Material.Glass
		shard.Color = palette[math.random(1, #palette)]
		shard.Transparency = 0.18
		shard.Size = Vector3.new(
			math.random(12, 24) / 100,
			math.random(18, 38) / 100,
			math.random(5, 12) / 100
		)
		shard.Anchored = true
		shard.CanCollide = false
		shard.CanTouch = false
		shard.CanQuery = false

		local direction = Vector3.new(
			math.random(-100, 100) / 100,
			math.random(20, 100) / 100,
			math.random(-100, 100) / 100
		).Unit
		local startPosition = position + Vector3.new(0, 1.5, 0)
		local distance = math.random(18, 42) / 10
		shard.CFrame = CFrame.new(startPosition)
			* CFrame.Angles(
				math.rad(math.random(0, 360)),
				math.rad(math.random(0, 360)),
				math.rad(math.random(0, 360))
			)
		shard.Parent = workspace

		local goal = {
			CFrame = shard.CFrame
				+ direction * distance
				+ Vector3.new(0, math.random(-10, 10) / 10, 0),
			Transparency = 1,
			Size = shard.Size * 0.35,
		}
		local tween = TweenService:Create(
			shard,
			TweenInfo.new(lifetime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			goal
		)
		tween:Play()
		Debris:AddItem(shard, lifetime + 0.05)
	end

	return true
end

local function PlayCharacterHighlight(character, effectName)
	if typeof(character) ~= "Instance"
		or not character:IsA("Model")
		or not character:IsDescendantOf(workspace) then
		return false
	end

	local config = VFXConfig.Effects[effectName]
	if not config or not config.Enabled then
		return false
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = effectName
	highlight.Adornee = character
	highlight.FillColor = config.FillColor
	highlight.OutlineColor = config.OutlineColor
	highlight.FillTransparency = config.FillTransparency
	highlight.OutlineTransparency = config.OutlineTransparency
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = character

	Debris:AddItem(
		highlight,
		math.clamp(config.Lifetime or 0.2, 0.05, VFXConfig.MaxEffectLifetime)
	)
	return true
end

VFXEvent.OnClientEvent:Connect(function(effectName, payload)
	if effectName == "HitHighlight"
		or effectName == "ParryHighlight"
		or effectName == "BlockHighlight"
		or effectName == "BlockBreakHighlight" then
		PlayCharacterHighlight(payload, effectName)
		return
	end

	local success = VFXController:Play(effectName, payload)

end)

return VFXController
