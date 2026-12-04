local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local RunService = cloneref(game:GetService("RunService"))
local UserInputService = cloneref(game:GetService("UserInputService"))

local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local ToggleUI = require("../components/ui/Toggle")
local CreateInput = require("../components/ui/Input").New
local ColorpickerElem = require("./Colorpicker")
local CreateDropdown = require("../components/ui/Dropdown").New

local Element = {}

local function isLightTheme()
	if Creator.IsThemeDark then
		return not Creator.IsThemeDark(Creator.Theme)
	end
	local name = string.lower(tostring(Creator.Theme or ""))
	return string.find(name, "light", 1, true) ~= nil
end

local function approxTextWidth(text, textSize)
	local s = tostring(text or "")
	if #s == 0 then
		return 0
	end
	return math.ceil(#s * ((textSize or 13) * 0.56)) + 2
end

function Element:New(Config)
	local ControlBar = {
		__type = "ControlBar",
		Dividers = Config.Dividers ~= false,
		Items = {},
		Elements = {},
		UIElements = {},
		Height = math.clamp(tonumber(Config.Height) or 46, 38, 60),
	}

	local lightInit = isLightTheme()
	local BarStroke = New("UIStroke", {
		Name = "BarStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = lightInit and Color3.fromHex("#D6DAE4") or Color3.fromHex("#FFFFFF"),
		Transparency = lightInit and 0.42 or 0.92,
	})

	local function makeBarGradColor(isLight)
		if isLight then
			return ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.55, Color3.fromHex("#F8F9FC")),
				ColorSequenceKeypoint.new(1, Color3.fromHex("#ECEFF6")),
			})
		end
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.55, Color3.fromHex("#F2F4F8")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#DFE3EC")),
		})
	end

	local BarGradient = New("UIGradient", {
		Name = "BarGradient",
		Rotation = 90,
		Color = makeBarGradColor(lightInit),
	})

	local CapsuleGradient = New("UIGradient", {
		Name = "CapsuleGradient",
		Rotation = 90,
		Color = makeBarGradColor(lightInit),
	})

	local BarShadow = Creator.NewShadow({
		Name = "BarShadow",
		Size = UDim2.new(1, 14, 1, 14),
		Position = UDim2.new(0.5, 0, 0.5, 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 0,
		LightTransparency = 0.84,
		DarkTransparency = 0.58,
	})

	local initWin11 = Config.Window and Config.Window.IsWindows11 == true
	local CapsuleCorner = New("UICorner", { CornerRadius = UDim.new(0, initWin11 and 8 or 99) })
	local BarFrameCorner = New("UICorner", { CornerRadius = UDim.new(0, initWin11 and 8 or 99) })

	local CapsuleFill = New("Frame", {
		Name = "BarCapsule",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, 0),
		BackgroundColor3 = lightInit and Color3.fromHex("#F3F4F8") or Color3.fromHex("#202126"),
		BackgroundTransparency = lightInit and 0.02 or 0.04,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
		CapsuleCorner,
		BarStroke,
		CapsuleGradient,
	})

	local BarFrame = New("Frame", {
		Name = "TahoeControlBar",
		Size = UDim2.new(1, 0, 0, ControlBar.Height),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		ZIndex = 1,
		Parent = Config.Parent,
	}, {
		BarFrameCorner,
		BarGradient,
		BarShadow,
		CapsuleFill,
	})

	ControlBar.ElementFrame = BarFrame
	ControlBar.UIElements.Main = BarFrame
	ControlBar.UIElements.Capsule = CapsuleFill
	ControlBar.UIElements.Shadow = BarShadow
	ControlBar.UIElements.Gradient = BarGradient
	ControlBar.UIElements.Stroke = BarStroke

	local themedPills = {}
	local activeDragCleanups = {}

	local function syncTheme()
		if not BarFrame or not BarFrame.Parent then
			return
		end
		local l = isLightTheme()
		local win11 = Config.Window and Config.Window.IsWindows11 == true
		local barR = win11 and 8 or 99
		CapsuleCorner.CornerRadius = UDim.new(0, barR)
		BarFrameCorner.CornerRadius = UDim.new(0, barR)
		BarShadow.Visible = not win11

		if win11 then
			CapsuleFill.BackgroundColor3 = l and Color3.fromHex("#FBFBFB") or Color3.fromHex("#282828")
			CapsuleFill.BackgroundTransparency = l and 0.02 or 0.06
			BarStroke.Color = l and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
			BarStroke.Transparency = l and 0.90 or 0.92
		else
			CapsuleFill.BackgroundColor3 = l and Color3.fromHex("#F3F4F8") or Color3.fromHex("#202126")
			CapsuleFill.BackgroundTransparency = l and 0.02 or 0.04
			BarStroke.Color = l and Color3.fromHex("#D6DAE4") or Color3.fromHex("#FFFFFF")
			BarStroke.Transparency = l and 0.42 or 0.92
		end

		local hasLibGrad = (BarFrame:FindFirstChild("LibraryGradient") ~= nil) or (CapsuleFill:FindFirstChild("LibraryGradient") ~= nil)
		local gradSeq = makeBarGradColor(l)
		BarGradient.Color = gradSeq
		BarGradient.Enabled = (not hasLibGrad) and (not win11)
		CapsuleGradient.Color = gradSeq
		CapsuleGradient.Enabled = (not hasLibGrad) and (not win11)

		for _, tp in ipairs(themedPills) do
			if tp.Frame and tp.Frame.Parent then
				tp.Frame.BackgroundColor3 = l and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2B2C32")
				tp.Frame.BackgroundTransparency = l and 0.02 or (tp.DarkTrans or 0.08)
			end
			if tp.Stroke and tp.Stroke.Parent then
				tp.Stroke.Color = l and Color3.fromHex("#D2D6E0") or Color3.fromHex("#FFFFFF")
				tp.Stroke.Transparency = l and 0.25 or 0.85
			end
		end
	end
	syncTheme()
	if Config.Window and Config.Window.OnStyleChanged then
		local styleConn = Config.Window:OnStyleChanged(syncTheme)
		BarFrame.Destroying:Once(function()
			if styleConn then
				pcall(styleConn)
				styleConn = nil
			end
		end)
	end
	if Creator.OnThemeChange then
		local themeConn = Creator:OnThemeChange(syncTheme)
		BarFrame.Destroying:Once(function()
			if type(themeConn) == "table" and themeConn.Disconnect then
				pcall(function()
					themeConn:Disconnect()
				end)
			elseif type(themeConn) == "function" then
				pcall(themeConn)
			end
			for _, fn in ipairs(activeDragCleanups) do
				pcall(fn)
			end
			table.clear(activeDragCleanups)
		end)
	end

	local orderCounter = 0
	local orderedEntries = {}
	local fixedEntries = {}
	local flexEntries = {}
	local dividerCount = 0

	local function nextOrder()
		orderCounter = orderCounter + 1
		return orderCounter
	end

	local function registerFlag(itemCfg, itemObj)
		local flag = itemCfg and itemCfg.Flag
		if typeof(flag) ~= "string" or flag == "" then
			return
		end
		itemObj.Flag = flag
		if Config.WindUI and Config.WindUI.Flags then
			Config.WindUI.Flags[flag] = itemObj
		end
		if Config.Window and Config.Window.CurrentConfig and Config.Window.CurrentConfig.Register then
			Config.Window.CurrentConfig:Register(flag, itemObj)
		end
	end

	local function syncFlexWidths()
		if not BarFrame or not BarFrame.Parent then
			return
		end
		local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
		local hasAbs = BarFrame.AbsoluteSize.X > 0
		local absW = hasAbs and (BarFrame.AbsoluteSize.X / scale) or 460
		local tight = absW < 380
		local padSide = tight and 12 or 16
		local listGap = tight and 9 or 12

		local innerW = math.max(120, absW - padSide * 2)
		local totalChildren = #orderedEntries
		local gapTotal = math.max(0, totalChildren - 1) * listGap
		local usedW = dividerCount * 1 + gapTotal
		for _, entry in ipairs(fixedEntries) do
			local realW = (entry.Frame and entry.Frame.AbsoluteSize.X > 0) and (entry.Frame.AbsoluteSize.X / scale) or nil
			usedW = usedW + (realW or entry.width or 0)
		end
		if #flexEntries > 0 then
			local minEach = hasAbs and 36 or 84
			local remainW = math.max(minEach * #flexEntries, innerW - usedW)
			local eachW = math.floor(remainW / #flexEntries)
			for _, fEntry in ipairs(flexEntries) do
				local w = fEntry.ExplicitWidth or math.max(minEach, eachW)
				fEntry.computedW = w
				if fEntry.Frame and fEntry.Frame.Parent then
					fEntry.Frame.Size = UDim2.new(0, w, 0, fEntry.Height or 28)
				end
			end
		end

		-- Position all items & dividers cleanly left-to-right at ZIndex=2 (zero UIListLayout displacement from BarShadow/CapsuleFill!)
		local cursorX = padSide
		for _, entry in ipairs(orderedEntries) do
			if entry.Frame and entry.Frame.Parent then
				entry.Frame.AnchorPoint = Vector2.new(0, 0.5)
				entry.Frame.Position = UDim2.new(0, math.floor(cursorX + 0.5), 0.5, 0)
				local w = entry.computedW
				if not w then
					local realW = (entry.Frame.AbsoluteSize.X > 0) and (entry.Frame.AbsoluteSize.X / scale) or nil
					w = realW or entry.width or 0
				end
				cursorX = cursorX + w + listGap
			end
		end
	end

	Creator.AddSignal(BarFrame:GetPropertyChangedSignal("AbsoluteSize"), syncFlexWidths)
	if Config.Window and Config.Window.OnLayoutModeChanged then
		local unsubLayout = Config.Window:OnLayoutModeChanged(function()
			task.defer(syncFlexWidths)
		end)
		BarFrame.Destroying:Once(function()
			if unsubLayout then
				pcall(unsubLayout)
			end
		end)
	end

	local function maybeAddDivider()
		if not ControlBar.Dividers or #ControlBar.Items == 0 then
			return
		end
		dividerCount = dividerCount + 1
		local div = New("Frame", {
			Name = "BarDivider_" .. tostring(dividerCount),
			Size = UDim2.fromOffset(1, 20),
			BorderSizePixel = 0,
			BackgroundTransparency = 0.84,
			LayoutOrder = nextOrder(),
			ZIndex = 2,
			Parent = BarFrame,
			ThemeTag = {
				BackgroundColor3 = "WindowDivider",
			},
		})
		table.insert(orderedEntries, { width = 1, Frame = div })
	end

	function ControlBar:Toggle(cfg)
		cfg = cfg or {}
		maybeAddDivider()
		local titleText = Creator.NormalizeDisplayValue(cfg.Title, "Switch")
		local labelW = approxTextWidth(titleText, 13)
		local slotW = labelW + 8 + 48

		local slot = New("Frame", {
			Name = "BarToggle_" .. titleText,
			Size = UDim2.new(0, 0, 0, 28),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			ZIndex = 2,
			Parent = BarFrame,
		}, {
			New("UIListLayout", {
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				Padding = UDim.new(0, 8),
				SortOrder = "LayoutOrder",
			}),
			New("TextLabel", {
				Name = "Title",
				Size = UDim2.new(0, 0, 0, 22),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Text = titleText,
				TextSize = 13,
				TextXAlignment = "Left",
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				LayoutOrder = 1,
				ThemeTag = { TextColor3 = "Text" },
			}),
		})
		Creator.AddSignal(slot:GetPropertyChangedSignal("AbsoluteSize"), syncFlexWidths)

		local itemObj = {
			__type = "Toggle",
			Value = (cfg.Value ~= nil and cfg.Value) or (cfg.Default ~= nil and cfg.Default) or false,
			Callback = cfg.Callback or function() end,
			Frame = slot,
		}

		local toggleContainer, toggleObj = ToggleUI.New(itemObj.Value, cfg.Icon, 12, slot, function(val)
			itemObj.Value = val
			Creator.SafeCallback(itemObj.Callback, val)
		end, true, { Window = Config.Window, WindUI = Config.WindUI })
		if toggleContainer then
			toggleContainer.LayoutOrder = 2
		end

		function itemObj:Set(val, isCallback, isInstant)
			itemObj.Value = val and true or false
			toggleObj:Set(itemObj.Value, isCallback ~= false, isInstant)
		end
		function itemObj:Get()
			return itemObj.Value
		end

		itemObj:Set(itemObj.Value, false, true)
		registerFlag(cfg, itemObj)
		local entry = { width = slotW, Frame = slot }
		table.insert(fixedEntries, entry)
		table.insert(orderedEntries, entry)
		table.insert(ControlBar.Items, itemObj)
		table.insert(ControlBar.Elements, itemObj)
		syncFlexWidths()
		return itemObj
	end

	function ControlBar:Colorpicker(cfg)
		cfg = cfg or {}
		maybeAddDivider()
		local titleText = Creator.NormalizeDisplayValue(cfg.Title, "Color")
		local labelW = approxTextWidth(titleText, 13)
		local wellW = 48
		local slotW = labelW + 8 + wellW

		local slot = New("Frame", {
			Name = "BarColor_" .. titleText,
			Size = UDim2.new(0, 0, 0, 28),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			ZIndex = 2,
			Parent = BarFrame,
		}, {
			New("UIListLayout", {
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				Padding = UDim.new(0, 8),
				SortOrder = "LayoutOrder",
			}),
			New("TextLabel", {
				Name = "Title",
				Size = UDim2.new(0, 0, 0, 22),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Text = titleText,
				TextSize = 13,
				TextXAlignment = "Left",
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				LayoutOrder = 1,
				ThemeTag = { TextColor3 = "Text" },
			}),
		})
		Creator.AddSignal(slot:GetPropertyChangedSignal("AbsoluteSize"), syncFlexWidths)

		local itemObj = {
			__type = "Colorpicker",
			Title = titleText,
			Default = cfg.Value or cfg.Default or Color3.new(1, 1, 1),
			Transparency = cfg.Transparency,
			Callback = cfg.Callback or function() end,
			IsShowed = false,
			UIElements = {},
			Frame = slot,
		}

		local well = ColorpickerElem._CreatePaletteWell({
			Name = "BarColorWell",
			Width = wellW,
			Height = 26,
			Color = itemObj.Default,
			Transparency = itemObj.Transparency,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(0, 0),
			LayoutOrder = 2,
			Parent = slot,
		})
		itemObj.UIElements.Colorpicker = well.Button
		itemObj.UIElements.PaletteIcon = well.PaletteIcon
		itemObj.UIElements.WellStroke = well.Stroke

		function itemObj:Update(color, trans, fireCallback)
			local nextTrans = trans ~= nil and trans or itemObj.Transparency
			well.SyncVisual(color, nextTrans or 0)
			itemObj.Default = color
			if trans ~= nil then
				itemObj.Transparency = trans
			end
			if fireCallback then
				Creator.SafeCallback(itemObj.Callback, color, trans)
			end
		end
		function itemObj:Set(c, t, fireCallback)
			return itemObj:Update(c, t, fireCallback)
		end

		Creator.AddSignal(well.Button.MouseButton1Click, function()
			if not itemObj.IsShowed then
				itemObj.IsShowed = true
				ColorpickerElem:Colorpicker(
					itemObj,
					Config.Window,
					Config.WindUI,
					function(c, t)
						itemObj:Update(c, t, true)
					end,
					function(lc, lt)
						well.SyncVisual(lc, lt or 0)
					end
				).ColorpickerFrame:Open()
			end
		end)

		registerFlag(cfg, itemObj)
		local entry = { width = slotW, Frame = slot }
		table.insert(fixedEntries, entry)
		table.insert(orderedEntries, entry)
		table.insert(ControlBar.Items, itemObj)
		table.insert(ControlBar.Elements, itemObj)
		syncFlexWidths()
		return itemObj
	end

	function ControlBar:Slider(cfg)
		cfg = cfg or {}
		maybeAddDivider()
		local valCfg = typeof(cfg.Value) == "table" and cfg.Value or {}
		local minVal = valCfg.Min or cfg.Min or 0
		local maxVal = valCfg.Max or cfg.Max or 100
		local step = cfg.Step or valCfg.Step or 1
		local initVal = valCfg.Default or cfg.Default or minVal
		local normTitle = cfg.Title ~= nil and Creator.NormalizeDisplayValue(cfg.Title, "") or ""
		local hasTitle = normTitle ~= ""
		local titleText = hasTitle and normTitle or nil
		local labelW = hasTitle and approxTextWidth(titleText, 13) or 0

		local function calcRatio(v)
			local span = maxVal - minVal
			if span == 0 then
				return v >= maxVal and 1 or 0
			end
			return math.clamp((v - minVal) / span, 0, 1)
		end
		local function quantize(raw)
			local q = math.floor(raw / step + 0.5) * step
			if step % 1 ~= 0 then
				q = tonumber(string.format("%.2f", q)) or q
			else
				q = math.floor(q + 0.5)
			end
			return math.clamp(q, minVal, maxVal)
		end

		local currentVal = quantize(initVal)
		local initRatio = calcRatio(currentVal)

		local restThumbW, restThumbH = 24, 15
		local dragThumbW, dragThumbH = 27, 16

		local Thumb = New("Frame", {
			Name = "Thumb",
			Size = UDim2.fromOffset(restThumbW, restThumbH),
			Position = UDim2.new(1, 0, 0.5, 0),
			AnchorPoint = Vector2.new(initRatio, 0.5),
			BackgroundColor3 = Color3.fromHex("#FFFFFF"),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 3,
			ThemeTag = { BackgroundColor3 = "SliderThumb" },
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			New("UIStroke", {
				Name = "ThumbStroke",
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Color3.new(0, 0, 0),
				Transparency = 0.84,
			}),
		})

		local TrackFill = New("Frame", {
			Name = "Frame",
			Size = UDim2.new(initRatio, 0, 1, 0),
			BorderSizePixel = 0,
			ThemeTag = { BackgroundColor3 = "Slider" },
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			Thumb,
		})

		local Track = New("Frame", {
			Name = "BarSliderTrack",
			Size = UDim2.new(1, hasTitle and -(labelW + 8) or 0, 0, 5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = hasTitle and UDim2.new(1, 0, 0.5, 0) or UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 0.80,
			BorderSizePixel = 0,
			LayoutOrder = 2,
			ThemeTag = { BackgroundColor3 = "Text" },
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			TrackFill,
		})

		local initW = tonumber(cfg.Width) or 116
		local slot = New("TextButton", {
			Name = "BarSliderSlot",
			Size = UDim2.fromOffset(initW, 28),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = nextOrder(),
			Parent = BarFrame,
		}, {
			New("UIListLayout", {
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				HorizontalAlignment = "Center",
				Padding = UDim.new(0, 8),
				SortOrder = "LayoutOrder",
			}),
			hasTitle and New("TextLabel", {
				Name = "Title",
				Size = UDim2.fromOffset(labelW, 22),
				BackgroundTransparency = 1,
				Text = titleText,
				TextSize = 13,
				TextXAlignment = "Left",
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				LayoutOrder = 1,
				ThemeTag = { TextColor3 = "Text" },
			}) or nil,
			Track,
		})

		local itemObj = {
			__type = "Slider",
			Value = { Min = minVal, Max = maxVal, Default = currentVal },
			Callback = cfg.Callback or function() end,
			Frame = slot,
			Track = Track,
			Thumb = Thumb,
		}

		function itemObj:Set(val)
			local q = quantize(tonumber(val) or currentVal)
			currentVal = q
			itemObj.Value.Default = q
			local ratio = calcRatio(q)
			TrackFill.Size = UDim2.new(ratio, 0, 1, 0)
			Thumb.AnchorPoint = Vector2.new(ratio, 0.5)
			Creator.SafeCallback(itemObj.Callback, q)
		end
		function itemObj:Get()
			return currentVal
		end

		local holding = false
		local moveConn, endConn
		Creator.AddSignal(slot.InputBegan, function(input)
			if holding then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				holding = true
				local isTouch = input.UserInputType == Enum.UserInputType.Touch
				Tween(Thumb, 0.16, { Size = UDim2.fromOffset(dragThumbW, dragThumbH) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				local function sample(act)
					local w = Track.AbsoluteSize.X
					if w <= 0 then
						return
					end
					local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
					local thumbPx = restThumbW * scale
					local usableW = math.max(1, w - thumbPx)
					local px = isTouch and act.Position.X or UserInputService:GetMouseLocation().X
					local r = math.clamp((px - (Track.AbsolutePosition.X + thumbPx * 0.5)) / usableW, 0, 1)
					local nextV = quantize(minVal + r * (maxVal - minVal))
					if nextV ~= currentVal then
						itemObj:Set(nextV)
					end
				end
				sample(input)
				moveConn = RunService.RenderStepped:Connect(function()
					sample(input)
				end)
				endConn = UserInputService.InputEnded:Connect(function(ei)
					if ei == input then
						holding = false
						if moveConn then moveConn:Disconnect() end
						if endConn then endConn:Disconnect() end
						Tween(Thumb, 0.16, { Size = UDim2.fromOffset(restThumbW, restThumbH) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
					end
				end)
				table.insert(activeDragCleanups, function()
					holding = false
					if moveConn then moveConn:Disconnect() moveConn = nil end
					if endConn then endConn:Disconnect() endConn = nil end
				end)
			end
		end)

		registerFlag(cfg, itemObj)
		slot.ZIndex = 2
		local fEntry = { Frame = slot, Height = 28, ExplicitWidth = tonumber(cfg.Width) }
		table.insert(flexEntries, fEntry)
		table.insert(orderedEntries, fEntry)
		table.insert(ControlBar.Items, itemObj)
		table.insert(ControlBar.Elements, itemObj)
		syncFlexWidths()
		return itemObj
	end

	function ControlBar:Input(cfg)
		cfg = cfg or {}
		maybeAddDivider()
		local w = tonumber(cfg.Width) or 124
		local holder = New("Frame", {
			Name = "BarInputSlot",
			Size = UDim2.fromOffset(w, 28),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
			ZIndex = 2,
			Parent = BarFrame,
		})
		local itemObj = {
			__type = "Input",
			Value = Creator.NormalizeDisplayValue(cfg.Value, ""),
			Callback = cfg.Callback or function() end,
			Frame = holder,
		}
		local comp = CreateInput(
			Creator.NormalizeDisplayValue(cfg.Placeholder, "Input"),
			cfg.InputIcon or cfg.Icon,
			holder,
			"Input",
			function(v)
				itemObj.Value = v
				Creator.SafeCallback(itemObj.Callback, v)
			end,
			cfg.OnChange == true,
			99,
			false,
			false
		)
		comp.Size = UDim2.fromScale(1, 1)
		if itemObj.Value ~= "" and comp.Frame and comp.Frame.Frame and comp.Frame.Frame.TextBox then
			comp.Frame.Frame.TextBox.Text = itemObj.Value
		end
		function itemObj:Set(v)
			itemObj.Value = Creator.NormalizeDisplayValue(v, "")
			if comp.Frame and comp.Frame.Frame and comp.Frame.Frame.TextBox then
				comp.Frame.Frame.TextBox.Text = itemObj.Value
			end
		end
		registerFlag(cfg, itemObj)
		local entry = { width = w, Frame = holder }
		table.insert(fixedEntries, entry)
		table.insert(orderedEntries, entry)
		table.insert(ControlBar.Items, itemObj)
		table.insert(ControlBar.Elements, itemObj)
		syncFlexWidths()
		return itemObj
	end

	function ControlBar:Button(cfg)
		cfg = cfg or {}
		maybeAddDivider()
		local title = Creator.NormalizeDisplayValue(cfg.Title, "Action")
		local w = tonumber(cfg.Width) or math.max(72, approxTextWidth(title, 12) + 22)
		local light = isLightTheme()
		local btnStroke = New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = light and Color3.fromHex("#D2D6E0") or Color3.fromHex("#FFFFFF"),
			Transparency = light and 0.25 or 0.85,
		})
		local btn = New("TextButton", {
			Name = "BarBtn_" .. title,
			Size = UDim2.fromOffset(w, 28),
			BackgroundColor3 = light and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2B2C32"),
			BackgroundTransparency = light and 0.02 or 0.08,
			BorderSizePixel = 0,
			Text = title,
			TextSize = 12,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			AutoButtonColor = false,
			LayoutOrder = nextOrder(),
			ZIndex = 2,
			ThemeTag = { TextColor3 = "Text" },
			Parent = BarFrame,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			btnStroke,
		})
		table.insert(themedPills, { Frame = btn, Stroke = btnStroke, DarkTrans = 0.08 })
		if cfg.Callback then
			Creator.AddSignal(btn.MouseButton1Click, function()
				Creator.SafeCallback(cfg.Callback)
			end)
		end
		local itemObj = { __type = "Button", Frame = btn }
		local entry = { width = w, Frame = btn }
		table.insert(fixedEntries, entry)
		table.insert(orderedEntries, entry)
		table.insert(ControlBar.Items, itemObj)
		table.insert(ControlBar.Elements, itemObj)
		syncFlexWidths()
		return itemObj
	end

	function ControlBar:Dropdown(cfg)
		cfg = cfg or {}
		maybeAddDivider()
		local w = tonumber(cfg.Width) or 124
		local ddTitle = Creator.NormalizeDisplayValue(cfg.Title, "Dropdown")
		local initVal = cfg.Value
		if not cfg.Multi and typeof(initVal) == "table" and initVal.Title == nil then
			local resolved = Creator.NormalizeDisplayValue(initVal, "")
			initVal = (resolved ~= "" and resolved) or nil
		end
		local dd = {
			__type = "Dropdown",
			Title = ddTitle,
			Values = cfg.Values or {},
			MenuWidth = cfg.MenuWidth or 210,
			Value = initVal,
			AllowNone = cfg.AllowNone,
			Multi = cfg.Multi,
			Callback = cfg.Callback,
			UIElements = {},
			Opened = false,
			Tabs = {},
			Width = w,
		}
		local chevData = Creator.Icon("sfsymbols:chevronDown") or Creator.Icon("chevron-down")
		local light = isLightTheme()
		local chevImg = New("ImageLabel", {
			Name = "Chevron",
			Image = chevData and chevData[1] or "",
			ImageRectOffset = chevData and chevData[2] and chevData[2].ImageRectPosition or Vector2.zero,
			ImageRectSize = chevData and chevData[2] and chevData[2].ImageRectSize or Vector2.zero,
			Size = UDim2.fromOffset(12, 12),
			Position = UDim2.new(1, -10, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundTransparency = 1,
			ThemeTag = { ImageColor3 = "Text" },
		})
		local lbl = New("TextLabel", {
			Name = "TextLabel",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			Text = ddTitle,
			TextSize = 12,
			TextXAlignment = "Left",
			TextTruncate = "AtEnd",
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			ThemeTag = { TextColor3 = "Text" },
		})
		local innerStroke = New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = light and Color3.fromHex("#D2D6E0") or Color3.fromHex("#FFFFFF"),
			Transparency = light and 0.25 or 0.85,
		})
		local inner = New("Frame", {
			Name = "Frame",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = light and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2B2C32"),
			BackgroundTransparency = light and 0.02 or 0.06,
			BorderSizePixel = 0,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			innerStroke,
			New("UIPadding", { PaddingLeft = UDim.new(0, 11), PaddingRight = UDim.new(0, 24) }),
			lbl,
		})
		table.insert(themedPills, { Frame = inner, Stroke = innerStroke, DarkTrans = 0.06 })
		local holder = New("Frame", {
			Name = "Frame",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, {
			inner,
			chevImg,
		})
		local btn = New("TextButton", {
			Name = "BarDropdownPill",
			Size = UDim2.fromOffset(w, 28),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = nextOrder(),
			ZIndex = 2,
			Parent = BarFrame,
		}, {
			holder,
		})
		dd.UIElements.Dropdown = btn
		function dd:_SetTriggerOpenState(open)
			Tween(chevImg, 0.16, { Rotation = open and 180 or 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
		dd.DropdownMenu = CreateDropdown(Config, dd, { MenuCorner = 12, MenuPadding = 6, SearchBarHeight = 28, TabIcon = 15 }, "Dropdown")
		dd.Select = dd.DropdownMenu.Select
		dd.Open = dd.DropdownMenu.Open
		dd.Close = dd.DropdownMenu.Close
		registerFlag(cfg, dd)
		local entry = { width = w, Frame = btn }
		table.insert(fixedEntries, entry)
		table.insert(orderedEntries, entry)
		table.insert(ControlBar.Items, dd)
		table.insert(ControlBar.Elements, dd)
		syncFlexWidths()
		return dd
	end

	-- Declarative Items convenience support
	if typeof(Config.Items) == "table" then
		for _, item in ipairs(Config.Items) do
			if typeof(item) == "table" then
				local t = item.Type or "Toggle"
				if t == "Toggle" or t == "Switch" then
					ControlBar:Toggle(item)
				elseif t == "Colorpicker" or t == "Color" then
					ControlBar:Colorpicker(item)
				elseif t == "Slider" then
					ControlBar:Slider(item)
				elseif t == "Input" then
					ControlBar:Input(item)
				elseif t == "Button" then
					ControlBar:Button(item)
				elseif t == "Dropdown" then
					ControlBar:Dropdown(item)
				end
			end
		end
	end

	return ControlBar.__type, ControlBar
end

return Element
