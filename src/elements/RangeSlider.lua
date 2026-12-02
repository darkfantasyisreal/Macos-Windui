local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))
local RunService = cloneref(game:GetService("RunService"))

local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local Element = {}

function Element:New(Config)
	local valCfg = typeof(Config.Value) == "table" and Config.Value or {}
	local minBound = tonumber(valCfg.Min or Config.Min) or 0
	local maxBound = tonumber(valCfg.Max or Config.Max) or 100
	if minBound > maxBound then
		minBound, maxBound = maxBound, minBound
	end

	local rawDefault = valCfg.Default or Config.Default
	local defaultLow = minBound
	local defaultHigh = maxBound
	if typeof(rawDefault) == "table" then
		defaultLow = tonumber(rawDefault.Min or rawDefault[1]) or minBound
		defaultHigh = tonumber(rawDefault.Max or rawDefault[2]) or maxBound
	end
	defaultLow = math.clamp(defaultLow, minBound, maxBound)
	defaultHigh = math.clamp(defaultHigh, minBound, maxBound)
	if defaultLow > defaultHigh then
		defaultLow, defaultHigh = defaultHigh, defaultLow
	end

	local step = math.max(tonumber(Config.Step) or 1, 0.0001)
	local isFloat = step % 1 ~= 0

	local function formatVal(v)
		if isFloat then
			return tonumber(string.format("%.2f", v)) or v
		end
		return math.floor(v + 0.5)
	end

	local function quantize(v)
		return math.clamp(formatVal(math.floor(v / step + 0.5) * step), minBound, maxBound)
	end

	local function getRatio(v)
		local span = maxBound - minBound
		if span == 0 then
			return v >= maxBound and 1 or 0
		end
		return math.clamp((v - minBound) / span, 0, 1)
	end

	local RangeSlider = {
		__type = "RangeSlider",
		Title = Config.Title or "Range Slider",
		Desc = Config.Desc or nil,
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Step = step,
		Value = {
			Min = minBound,
			Max = maxBound,
			Default = { quantize(defaultLow), quantize(defaultHigh) },
		},
		Callback = Config.Callback or function() end,
		Width = Config.Width or 190,
		ThumbSize = (Config.Window and Config.Window.IsMacOS and not Config.Window.NewElements) and 16 or 14,
		UIElements = {},
	}

	local CanCallback = not RangeSlider.Locked

	RangeSlider.RangeSliderFrame = require("../components/window/Element")({
		Title = RangeSlider.Title,
		Desc = RangeSlider.Desc,
		Parent = Config.Parent,
		TextOffset = 0,
		Hover = false,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = RangeSlider,
		ParentConfig = Config,
		Tags = Config.Tags,
	})

	local FillGradient = New("UIGradient", {
		Name = "FillGradient",
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(228, 236, 248)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(228, 236, 248)),
		}),
	})

	local Fill = New("Frame", {
		Name = "Fill",
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BorderSizePixel = 0,
		BackgroundTransparency = 0,
		ThemeTag = {
			BackgroundColor3 = "Slider",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		FillGradient,
	})

	local function syncFillGradient()
		if Fill and FillGradient then
			FillGradient.Enabled = (Fill:FindFirstChild("LibraryGradient") == nil)
		end
	end
	syncFillGradient()

	-- Authentic macOS Sequoia circular range knobs (15x15 rest -> 22x17 Liquid Glass lens on drag)
	local restThumbW, restThumbH = 15, 15
	local dragThumbW, dragThumbH = 22, 17

	local function makeThumb(name)
		local highlight = Creator.NewRoundFrame(999, "SquircleGlass", {
			Size = UDim2.new(1, 1, 1, 1),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			ImageColor3 = Color3.new(1, 1, 1),
			Name = "Highlight",
			ImageTransparency = 0.48,
		})
		return Creator.NewRoundFrame(999, "Squircle", {
			Name = name,
			Size = UDim2.fromOffset(restThumbW, restThumbH),
			Position = UDim2.new(0, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ImageTransparency = 0,
			ZIndex = 3,
			ThemeTag = {
				ImageColor3 = "SliderThumb",
			},
		}, {
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Color3.new(0, 0, 0),
				Transparency = 0.80,
			}),
			highlight,
		})
	end

	local LowThumb = makeThumb("LowThumb")
	local HighThumb = makeThumb("HighThumb")

	local Track = New("Frame", {
		Name = "Track",
		Size = UDim2.new(1, -74, 0, 4),
		BorderSizePixel = 0,
		BackgroundTransparency = 0.84,
		ThemeTag = {
			BackgroundColor3 = "Text",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		Fill,
		LowThumb,
		HighThumb,
	})

	local ValueLabel = New("TextLabel", {
		Name = "RangeValue",
		Size = UDim2.fromOffset(60, 22),
		BorderSizePixel = 0,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextSize = 11,
		TextTransparency = 0.08,
		TextXAlignment = "Center",
		TextTruncate = "AtEnd",
		ThemeTag = {
			TextColor3 = "Text",
			BackgroundColor3 = "LabelBackground",
			BackgroundTransparency = "LabelBackgroundTransparency",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 6) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.86,
			ThemeTag = { Color = "Outline" },
		}),
	})

	local isTouchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local Container = New("Frame", {
		Name = "RangeSliderContainer",
		Size = UDim2.new(1, 0, 0, isTouchOnly and 32 or 26),
		LayoutOrder = 2,
		BackgroundTransparency = 1,
		Parent = RangeSlider.RangeSliderFrame.UIElements.Container,
	}, {
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 0),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			HorizontalAlignment = "Left",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 8),
		}),
		Track,
		ValueLabel,
	})

	RangeSlider.UIElements.Track = Track
	RangeSlider.UIElements.ValueLabel = ValueLabel

	local function renderVisual(low, high, instant)
		local r1 = getRatio(low)
		local r2 = getRatio(high)
		local span = math.max(0, r2 - r1)
		local fillPos = UDim2.new(r1, 0, 0, 0)
		local fillSize = UDim2.new(span, 0, 1, 0)
		local lowPos = UDim2.new(r1, 0, 0.5, 0)
		local highPos = UDim2.new(r2, 0, 0.5, 0)

		if instant then
			Fill.Position = fillPos
			Fill.Size = fillSize
			LowThumb.Position = lowPos
			HighThumb.Position = highPos
		else
			Tween(Fill, 0.06, { Position = fillPos, Size = fillSize }):Play()
			Tween(LowThumb, 0.06, { Position = lowPos }):Play()
			Tween(HighThumb, 0.06, { Position = highPos }):Play()
		end
		ValueLabel.Text = tostring(low) .. " – " .. tostring(high)
	end

	function RangeSlider:Set(pair, fireCallback)
		if typeof(pair) ~= "table" then
			return
		end
		local a = quantize(tonumber(pair.Min or pair[1]) or RangeSlider.Value.Default[1])
		local b = quantize(tonumber(pair.Max or pair[2]) or RangeSlider.Value.Default[2])
		if a > b then
			a, b = b, a
		end

		local changed = (a ~= RangeSlider.Value.Default[1]) or (b ~= RangeSlider.Value.Default[2])
		RangeSlider.Value.Default = { a, b }
		renderVisual(a, b, false)

		if changed and fireCallback ~= false then
			Creator.SafeCallback(RangeSlider.Callback, { Min = a, Max = b, [1] = a, [2] = b })
			if Config.Window and Config.Window.MarkConfigDirty then
				Config.Window:MarkConfigDirty(RangeSlider)
			end
		end
	end

	function RangeSlider:Get()
		return {
			Min = RangeSlider.Value.Default[1],
			Max = RangeSlider.Value.Default[2],
			RangeSlider.Value.Default[1],
			RangeSlider.Value.Default[2],
		}
	end

	function RangeSlider:Lock()
		RangeSlider.Locked = true
		CanCallback = false
		return RangeSlider.RangeSliderFrame:Lock(RangeSlider.LockedTitle)
	end

	function RangeSlider:Unlock()
		RangeSlider.Locked = false
		CanCallback = true
		return RangeSlider.RangeSliderFrame:Unlock()
	end

	renderVisual(RangeSlider.Value.Default[1], RangeSlider.Value.Default[2], true)

	if RangeSlider.Locked then
		RangeSlider:Lock()
	end

	local ScrollingFrameParent = Config.Tab and Config.Tab.UIElements and Config.Tab.UIElements.ContainerFrame
	local activeHandle = nil
	local moveConn = nil
	local endConn = nil

	local CurInput = Config.WindUI and Config.WindUI.GenerateGUID and Config.WindUI.GenerateGUID() or "RangeSlider"

	local function setThumbGlass(thumb, active)
		if not thumb then
			return
		end
		Tween(thumb, active and 0.22 or 0.18, {
			ImageTransparency = active and 0.85 or 0,
			Size = UDim2.fromOffset(active and dragThumbW or restThumbW, active and dragThumbH or restThumbH),
		}, Enum.EasingStyle.Quint, active and Enum.EasingDirection.Out or Enum.EasingDirection.InOut):Play()
		local hl = thumb:FindFirstChild("Highlight")
		if hl then
			Tween(hl, 0.2, { ImageTransparency = active and 0.12 or 0.45 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end

	local function stopDrag()
		if moveConn then
			moveConn:Disconnect()
			moveConn = nil
		end
		if endConn then
			endConn:Disconnect()
			endConn = nil
		end
		setThumbGlass(LowThumb, false)
		setThumbGlass(HighThumb, false)
		activeHandle = nil
		if ScrollingFrameParent then
			ScrollingFrameParent.ScrollingEnabled = true
		end
		if Config.WindUI and Config.WindUI.CurrentInput == CurInput then
			Config.WindUI.CurrentInput = nil
		end
	end

	local themeGradConn = nil
	if Creator.OnThemeChange then
		themeGradConn = Creator:OnThemeChange(syncFillGradient)
	end

	Creator.AddSignal(RangeSlider.RangeSliderFrame.UIElements.Main.Destroying, function()
		stopDrag()
		if themeGradConn and themeGradConn.Disconnect then
			pcall(function()
				themeGradConn:Disconnect()
			end)
			themeGradConn = nil
		end
	end)

	local function pointerToValue(input)
		local width = Track.AbsoluteSize.X
		if width <= 0 then
			return nil
		end
		local px = input.UserInputType == Enum.UserInputType.Touch and input.Position.X
			or UserInputService:GetMouseLocation().X
		local r = math.clamp((px - Track.AbsolutePosition.X) / width, 0, 1)
		return quantize(minBound + r * (maxBound - minBound))
	end

	Creator.AddSignal(Container.InputBegan, function(input)
		if not CanCallback or activeHandle then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		if Config.WindUI.CurrentInput and Config.WindUI.CurrentInput ~= CurInput then
			return
		end

		local v = pointerToValue(input)
		if not v then
			return
		end

		Config.WindUI.CurrentInput = CurInput
		if ScrollingFrameParent then
			ScrollingFrameParent.ScrollingEnabled = false
		end

		local curLow, curHigh = RangeSlider.Value.Default[1], RangeSlider.Value.Default[2]
		if math.abs(v - curLow) <= math.abs(v - curHigh) then
			activeHandle = "Low"
			setThumbGlass(LowThumb, true)
		else
			activeHandle = "High"
			setThumbGlass(HighThumb, true)
		end

		local function applyPointer()
			local nextV = pointerToValue(input)
			if not nextV then
				return
			end
			local low, high = RangeSlider.Value.Default[1], RangeSlider.Value.Default[2]
			if activeHandle == "Low" then
				low = math.min(nextV, high)
			else
				high = math.max(nextV, low)
			end
			RangeSlider:Set({ low, high }, true)
		end

		applyPointer()
		moveConn = RunService.RenderStepped:Connect(applyPointer)
		endConn = UserInputService.InputEnded:Connect(function(endInput)
			if
				endInput == input
				or (
					input.UserInputType == Enum.UserInputType.MouseButton1
					and endInput.UserInputType == Enum.UserInputType.MouseButton1
				)
			then
				stopDrag()
			end
		end)
	end)

	return RangeSlider.__type, RangeSlider
end

return Element
