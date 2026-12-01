
-- ShieldEnduranceClient.local.luau
-- StarterPlayer.StarterPlayerScripts
--
-- Client-only visual. Reads replicated attributes set by BlockEnduranceService:
--   IsBlocking, BlockEndurance, MaxBlockEndurance
-- Works for players AND NPCs: any Model tagged "BlockEndurance" gets a shield.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

--------------------------------------------------
-- CONFIG
--------------------------------------------------

local CONFIG = {
	Tag = "BlockEndurance",
	ShowOnSelf = true,
	MaxDistance = 80,

	-- Scale-based world dimensions (studs).
	Size = UDim2.fromScale(1.5, 1.5),
	StudsOffset = Vector3.new(0, 2, 0),

	PopInTime = 0.2,
	PopOutTime = 0.12,
	FillTweenTime = 0.12,
	GhostDelay = 0.35,
	GhostTweenTime = 0.3,

	Colors = {
		Full = Color3.fromRGB(100, 225, 255),
		Mid = Color3.fromRGB(255, 220, 85),
		Low = Color3.fromRGB(255, 85, 85),

		Ghost = Color3.fromRGB(220, 250, 255),
		Stroke = Color3.fromRGB(255, 255, 255),
		Break = Color3.fromRGB(255, 25, 35),
	},
}

--------------------------------------------------
-- HELPERS
--------------------------------------------------

local tracked = {}

local function getRatio(model)
	local max = model:GetAttribute("MaxBlockEndurance") or 0
	if max <= 0 then
		return 0
	end

	local current = model:GetAttribute("BlockEndurance") or 0
	return math.clamp(current / max, 0, 1)
end

local function colorForRatio(ratio)
	local c = CONFIG.Colors

	if ratio > 0.5 then
		return c.Mid:Lerp(c.Full, (ratio - 0.5) * 2)
	end

	return c.Low:Lerp(c.Mid, ratio * 2)
end

local function tween(instance, time, goal, style, direction)
	local t = TweenService:Create(
		instance,
		TweenInfo.new(
			time,
			style or Enum.EasingStyle.Quad,
			direction or Enum.EasingDirection.Out
		),
		goal
	)

	t:Play()
	return t
end

local SHIELD_IMAGE = "rbxassetid://106999122556025"
local FILL_ROWS = 120

-- Y is measured from top to bottom.
-- Width is a fraction of the shield GUI.
local SHIELD_PROFILE = {
	{0.08, 0.02},
	{0.16, 0.64},
	{0.25, 0.78},
	{0.38, 0.78},
	{0.50, 0.75},
	{0.62, 0.65},
	{0.74, 0.53},
	{0.84, 0.36},
	{0.93, 0.18},
	{0.98, 0.03},
}

local function getShieldWidth(y)
	for i = 1, #SHIELD_PROFILE - 1 do
		local a = SHIELD_PROFILE[i]
		local b = SHIELD_PROFILE[i + 1]

		if y >= a[1] and y <= b[1] then
			local t = (y - a[1]) / (b[1] - a[1])
			return a[2] + (b[2] - a[2]) * t
		end
	end

	return y < SHIELD_PROFILE[1][1]
		and SHIELD_PROFILE[1][2]
		or SHIELD_PROFILE[#SHIELD_PROFILE][2]
end

local function updateShieldFill(state, ratio)
	ratio = math.clamp(ratio, 0, 1)

	local fillTop = 1 - ratio

	for i, row in ipairs(state.FillRows) do
		local y = (i - 0.5) / FILL_ROWS
		row.Visible = y >= fillTop
	end

	for i, row in ipairs(state.GhostRows) do
		local y = (i - 0.5) / FILL_ROWS
		row.Visible = y >= fillTop
	end

	state.Boundary.Visible = ratio > 0 and ratio < 1
	state.Boundary.Position = UDim2.fromScale(0.5, fillTop)
	state.Boundary.Size = UDim2.fromScale(
		math.max(getShieldWidth(fillTop) - 0.025, 0),
		0.006
	)
end

--------------------------------------------------
-- GUI CREATION
--------------------------------------------------

local function buildGui(state, root)
	local gui = Instance.new("BillboardGui")
	gui.Name = "ShieldEndurance"
	gui.Adornee = root
	gui.Size = CONFIG.Size
	gui.StudsOffsetWorldSpace = CONFIG.StudsOffset
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = CONFIG.MaxDistance
	gui.Enabled = false
	gui.Parent = PlayerGui

	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = gui

	local scale = Instance.new("UIScale")
	scale.Scale = 0.01
	scale.Parent = holder

	-- Glow behind the shield.
	local glow = Instance.new("ImageLabel")
	glow.Name = "ShieldGlow"
	glow.BackgroundTransparency = 1
	glow.Size = UDim2.fromScale(1.18, 1.18)
	glow.Position = UDim2.fromScale(-0.09, -0.09)
	glow.Image = SHIELD_IMAGE
	glow.ImageColor3 = CONFIG.Colors.Full
	glow.ImageTransparency = 0.55
	glow.ScaleType = Enum.ScaleType.Fit
	glow.ZIndex = 1
	glow.Parent = holder

	-- Transparent interior containing the fill rows.
	local interior = Instance.new("Frame")
	interior.Name = "Interior"
	interior.Size = UDim2.fromScale(1, 1)
	interior.BackgroundTransparency = 1
	interior.BorderSizePixel = 0
	interior.ZIndex = 2
	interior.Parent = holder

	local fillRows = {}
	local ghostRows = {}

	for i = 1, FILL_ROWS do
		local y = (i - 0.5) / FILL_ROWS
		local width = getShieldWidth(y)

		local function createRow(name, color, transparency)
			local row = Instance.new("Frame")
			row.Name = name
			row.AnchorPoint = Vector2.new(0.5, 0.5)
			row.Position = UDim2.fromScale(0.5, y)
			row.Size = UDim2.fromScale(
				width,
				1 / FILL_ROWS + 0.002
			)
			row.BackgroundColor3 = color
			row.BackgroundTransparency = transparency or 0
			row.BorderSizePixel = 0
			row.ZIndex = 2
			row.Visible = false
			row.Parent = interior

			return row
		end

		ghostRows[i] = createRow(
			"GhostRow",
			CONFIG.Colors.Ghost,
			0.4
		)

		fillRows[i] = createRow(
			"FillRow",
			CONFIG.Colors.Full
		)
	end

	-- Fill boundary.
	local boundary = Instance.new("Frame")
	boundary.Name = "FillBoundary"
	boundary.AnchorPoint = Vector2.new(0.5, 0.5)
	boundary.BackgroundColor3 = CONFIG.Colors.Stroke
	boundary.BorderSizePixel = 0
	boundary.ZIndex = 3
	boundary.Parent = holder

	-- Shield outline above the fill.
	local frame = Instance.new("ImageLabel")
	frame.Name = "ShieldFrame"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Image = SHIELD_IMAGE
	frame.ScaleType = Enum.ScaleType.Fit
	frame.ZIndex = 4
	frame.Parent = holder

	state.Gui = gui
	state.Holder = holder
	state.Scale = scale
	state.FillRows = fillRows
	state.GhostRows = ghostRows
	state.Glow = glow
	state.Boundary = boundary
	state.Interior = interior
	state.ShieldFrame = frame
end

--------------------------------------------------
-- VISUAL BEHAVIOUR
--------------------------------------------------

local function snapToCurrent(state)
	local ratio = getRatio(state.Model)
	state.LastRatio = ratio

	local color = colorForRatio(ratio)

	for _, row in ipairs(state.FillRows) do
		row.BackgroundColor3 = color
	end

	for _, row in ipairs(state.GhostRows) do
		row.BackgroundTransparency = 0.4
	end

	updateShieldFill(state, ratio)
end

local function pulse(state)
	if state.ScaleTween then
		state.ScaleTween:Cancel()
	end

	state.Scale.Scale = 1.18
	state.ScaleTween = tween(
		state.Scale,
		0.14,
		{ Scale = 1 }
	)

	if state.Glow then
		state.Glow.ImageTransparency = 0.15

		tween(state.Glow, 0.25, {
			ImageTransparency = 0.55,
		})
	end

	state.ShieldFrame.ImageColor3 = CONFIG.Colors.Break

	task.delay(0.2, function()
		if state.ShieldFrame and state.ShieldFrame.Parent then
			state.ShieldFrame.ImageColor3 = Color3.new(1, 1, 1)
		end
	end)
end

local function show(state)
	local root = state.Model:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	if not state.Gui then
		buildGui(state, root)
	end

	state.Visible = true
	state.Hiding = false
	state.Gui.Adornee = root
	state.Gui.Enabled = true

	snapToCurrent(state)

	if state.ScaleTween then
		state.ScaleTween:Cancel()
	end

	state.Scale.Scale = 0.3
	state.ScaleTween = tween(
		state.Scale,
		CONFIG.PopInTime,
		{ Scale = 1 },
		Enum.EasingStyle.Back,
		Enum.EasingDirection.Out
	)
end

local function hide(state)
	if not state.Visible or not state.Gui then
		return
	end

	state.Visible = false
	state.Hiding = true

	-- Invalidate pending ghost callbacks.
	state.GhostToken = (state.GhostToken or 0) + 1

	local broken = getRatio(state.Model) <= 0

	if state.ScaleTween then
		state.ScaleTween:Cancel()
	end

	local gui = state.Gui
	local frame = state.ShieldFrame

	if broken then
		-- Guard break: flash red and shake before expanding away.
		if frame then
			frame.ImageColor3 = CONFIG.Colors.Break
		end

		task.spawn(function()
			for i = 1, 6 do
				if not state.Hiding or not gui.Parent then
					return
				end

				state.Holder.Rotation =
					(i % 2 == 0) and 8 or -8

				task.wait(0.03)
			end

			state.Holder.Rotation = 0

			if not state.Hiding or not gui.Parent then
				return
			end

			local t = tween(
				state.Scale,
				0.15,
				{ Scale = 1.5 }
			)

			t.Completed:Wait()

			if state.Hiding and gui.Parent then
				gui.Enabled = false
				state.Hiding = false
				state.Holder.Rotation = 0

				if frame then
					frame.ImageColor3 = Color3.new(1, 1, 1)
				end

				state.Scale.Scale = 0.01
			end
		end)
	else
		local t = tween(
			state.Scale,
			CONFIG.PopOutTime,
			{ Scale = 0.01 },
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.In
		)

		state.ScaleTween = t

		t.Completed:Connect(function()
			if state.Hiding and gui.Parent then
				gui.Enabled = false
				state.Hiding = false
				state.Holder.Rotation = 0
				state.Scale.Scale = 0.01

				if frame then
					frame.ImageColor3 = Color3.new(1, 1, 1)
				end
			end
		end)
	end
end

local function onEnduranceChanged(state)
	if not state.Visible or not state.Gui then
		return
	end

	local ratio = getRatio(state.Model)
	local previous = state.LastRatio or ratio
	state.LastRatio = ratio

	local color = colorForRatio(ratio)

	for _, row in ipairs(state.FillRows) do
		tween(row, CONFIG.FillTweenTime, {
			BackgroundColor3 = color,
		})
	end

	updateShieldFill(state, ratio)

	if ratio < previous then
		pulse(state)

		state.GhostToken = (state.GhostToken or 0) + 1
		local token = state.GhostToken

		task.delay(CONFIG.GhostDelay, function()
			if state.GhostToken ~= token
				or not state.Gui
				or not state.Visible then
				return
			end

			for _, row in ipairs(state.GhostRows) do
				tween(row, CONFIG.GhostTweenTime, {
					BackgroundTransparency = 1,
				})
			end

			task.delay(CONFIG.GhostTweenTime, function()
				if state.GhostToken ~= token
					or not state.Gui
					or not state.Visible then
					return
				end

				for _, row in ipairs(state.GhostRows) do
					row.BackgroundTransparency = 0.4
				end

				updateShieldFill(state, getRatio(state.Model))
			end)
		end)
	else
		state.GhostToken = (state.GhostToken or 0) + 1

		for _, row in ipairs(state.GhostRows) do
			row.BackgroundTransparency = 0.4
		end

		updateShieldFill(state, ratio)
	end
end

local function onBlockingChanged(state)
	if state.Model:GetAttribute("IsBlocking") == true then
		show(state)
	else
		hide(state)
	end
end

--------------------------------------------------
-- TRACKING
--------------------------------------------------

local function untrack(model)
	local state = tracked[model]
	if not state then
		return
	end

	tracked[model] = nil

	for _, connection in state.Connections do
		connection:Disconnect()
	end

	if state.ScaleTween then
		state.ScaleTween:Cancel()
	end

	if state.Gui then
		state.Gui:Destroy()
	end
end

local function track(model)
	if tracked[model] or not model:IsA("Model") then
		return
	end

	if not CONFIG.ShowOnSelf and model == LocalPlayer.Character then
		return
	end

	local state = {
		Model = model,
		Visible = false,
		Hiding = false,
		Connections = {},
	}

	tracked[model] = state

	table.insert(
		state.Connections,
		model:GetAttributeChangedSignal("IsBlocking"):Connect(function()
			onBlockingChanged(state)
		end)
	)

	table.insert(
		state.Connections,
		model:GetAttributeChangedSignal("BlockEndurance"):Connect(function()
			onEnduranceChanged(state)
		end)
	)

	table.insert(
		state.Connections,
		model:GetAttributeChangedSignal("MaxBlockEndurance"):Connect(function()
			onEnduranceChanged(state)
		end)
	)

	table.insert(
		state.Connections,
		model.AncestryChanged:Connect(function(_, parent)
			if not parent then
				untrack(model)
			end
		end)
	)

	if model:GetAttribute("IsBlocking") == true then
		onBlockingChanged(state)
	end
end

CollectionService:GetInstanceAddedSignal(CONFIG.Tag):Connect(track)
CollectionService:GetInstanceRemovedSignal(CONFIG.Tag):Connect(untrack)

for _, model in CollectionService:GetTagged(CONFIG.Tag) do
	track(model)
end
