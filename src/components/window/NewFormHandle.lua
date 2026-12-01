local NewFormHandleModule = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween
local FrostedGlass = require("../ui/FrostedGlass")

local TRAFFIC_COLORS = {
	Color3.fromHex("#FF5F57"), -- Coral Red (Close / Destroy)
	Color3.fromHex("#FEBC2E"), -- Solar Amber (Hide / Minimize)
	Color3.fromHex("#28C840"), -- Emerald Green (Fullscreen / Zoom)
}

local function resolveHandleIcon(sfName, fallback)
	if Creator.Icon(sfName) then
		return sfName
	end
	return fallback
end

local function getIconLabel(iconObj)
	if not iconObj then
		return nil
	end
	if iconObj:IsA("ImageLabel") then
		return iconObj
	end
	return iconObj:FindFirstChildOfClass("ImageLabel")
end

function NewFormHandleModule.New(Window, NewFormDragBar)
	FrostedGlass.PreloadGlassAssets()

	-- Top-Center Dynamic Glass Pill (• • •) -> Frosted 2-Line Action Pill (ZERO CanvasGroups!)
	local NewFormHandleRoot = New("Frame", {
		Name = "NewFormWindowHandle",
		Size = UDim2.new(1, 0, 0, 56),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		Visible = Window.LayoutMode == "NewForm",
		ZIndex = 120,
		Parent = Window.UIElements.Main.Main,
	})

	local REST_PILL_W, REST_PILL_H = 50, 16
	local HOVER_PILL_W, HOVER_PILL_H = 62, 18
	local TRAY_W, TRAY_H = 138, 30

	local nfDots = {}
	local function makeDot(order)
		local dot = New("Frame", {
			Name = "Dot" .. tostring(order),
			Size = UDim2.fromOffset(5, 5),
			BackgroundColor3 = Color3.fromHex("#B6BECB"),
			BackgroundTransparency = 0.20,
			BorderSizePixel = 0,
			LayoutOrder = order,
			ZIndex = 4,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
		table.insert(nfDots, dot)
		return dot
	end

	local DotsLayout = New("UIListLayout", {
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		HorizontalAlignment = "Center",
		SortOrder = "LayoutOrder",
		Padding = UDim.new(0, 5),
	})

	local DotsTopGlint = New("Frame", {
		Name = "TopGlint",
		Size = UDim2.new(1, -16, 0, 1),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, {
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, 0.2),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.75, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})

	local DotsPill = New("Frame", {
		Name = "DotsPill",
		Size = UDim2.fromOffset(REST_PILL_W, REST_PILL_H),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BackgroundColor3 = Color3.fromRGB(24, 27, 34),
		BackgroundTransparency = 0.68,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		DotsTopGlint,
		New("Frame", {
			Name = "DotsRow",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 4,
		}, {
			DotsLayout,
			makeDot(1),
			makeDot(2),
			makeDot(3),
		}),
	})

	-- Signature 2-line optical bevel on the resting • • • capsule
	local DotsDoubleStroke = FrostedGlass.ApplyDoubleStroke(DotsPill, 99, {
		Variant = "Handle",
		InnerZIndex = 5,
	})

	local DotsHitArea = New("TextButton", {
		Name = "DotsHitArea",
		Size = UDim2.fromOffset(82, 24),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 3),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		ZIndex = 122,
		Parent = NewFormHandleRoot,
	}, {
		DotsPill,
	})

	-- Grounded shadow under expanded Dynamic Frosted Control Pill
	local TrayShadow = New("ImageLabel", {
		Name = "NewFormControlTrayShadow",
		Size = UDim2.fromOffset(TRAY_W + 28, TRAY_H + 22),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -2),
		BackgroundTransparency = 1,
		Image = "rbxassetid://8992230677",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(99, 99, 99, 99),
		Visible = false,
		ZIndex = 123,
		Parent = NewFormHandleRoot,
	})

	local TrayScale = New("UIScale", { Scale = 0.90 })

	local trayIconImgs = {}
	local function makeTrayIconBtn(name, iconName, iconPx, order, accentHex, onClick)
		local btnScale = New("UIScale", { Scale = 1 })
		local accentCol = Color3.fromHex(accentHex)
		local iconObj = Creator.Image(
			iconName,
			"NewForm_" .. name,
			0,
			Window.Folder,
			"NewFormHandle",
			true,
			false,
			"Icon"
		)
		iconObj.Size = UDim2.fromOffset(iconPx, iconPx)
		iconObj.AnchorPoint = Vector2.new(0.5, 0.5)
		iconObj.Position = UDim2.fromScale(0.5, 0.5)
		local iconImg = getIconLabel(iconObj)
		if iconImg then
			iconImg.ImageColor3 = Color3.fromHex("#EBEBF0")
			iconImg.ImageTransparency = 1
			table.insert(trayIconImgs, { Name = name, Img = iconImg, Accent = accentCol })
		end

		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(26, 22),
			BackgroundColor3 = accentCol,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			LayoutOrder = order,
			ZIndex = 8,
		}, {
			btnScale,
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			iconObj,
		})

		Creator.AddSignal(btn.MouseEnter, function()
			if iconImg then
				Tween(iconImg, 0.12, { ImageColor3 = accentCol, ImageTransparency = 0 }):Play()
			end
			Tween(btn, 0.12, { BackgroundTransparency = 0.82 }):Play()
		end)
		Creator.AddSignal(btn.MouseLeave, function()
			local light = FrostedGlass.IsLightTheme()
			if iconImg then
				Tween(iconImg, 0.12, {
					ImageColor3 = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#EBEBF0"),
					ImageTransparency = light and 0.10 or 0.06,
				}):Play()
			end
			Tween(btn, 0.12, { BackgroundTransparency = 1 }):Play()
			Tween(btnScale, 0.12, { Scale = 1 }):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Down, function()
			Tween(btnScale, 0.08, { Scale = 0.86 }):Play()
		end)
		Creator.AddSignal(btn.InputEnded, function()
			Tween(btnScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Click, function()
			if onClick then
				onClick()
			end
		end)

		return btn, iconImg
	end

	local nfTrayExpanded = false
	local nfTrayToken = 0
	local collapseNewFormTray
	local expandNewFormTray

	local hideIconName = resolveHandleIcon("sfsymbols:eyeSlash", "eye-off")
	local destroyIconName = resolveHandleIcon("sfsymbols:xmark", "x")
	local fsExpandIconName = resolveHandleIcon("sfsymbols:arrowUpLeftAndArrowDownRight", "maximize-2")
	local fsCollapseIconName = resolveHandleIcon("sfsymbols:arrowDownRightAndArrowUpLeft", "minimize-2")
	local keybindIconName = resolveHandleIcon("sfsymbols:command", "keyboard")

	local DestroyTrayBtn = makeTrayIconBtn("DestroyBtn", destroyIconName, 12, 1, "#FF5F57", function()
		collapseNewFormTray(true)
		if Window._RequestDestroy then
			Window:_RequestDestroy()
		else
			Window:Destroy()
		end
	end)

	local HideTrayBtn = makeTrayIconBtn("HideBtn", hideIconName, 13, 2, "#FEBC2E", function()
		collapseNewFormTray(true)
		if Window.LayoutMode == "NewForm" and Window.NavBar and Window.NavBar.Enabled and Window.SetLibraryHidden then
			Window:SetLibraryHidden(true)
		elseif Window.Close then
			Window:Close()
		end
	end)

	local FullscreenTrayBtn, FullscreenTrayIconImg = makeTrayIconBtn("FullscreenBtn", fsExpandIconName, 12, 3, "#28C840", function()
		collapseNewFormTray(true)
		if Window.ToggleFullscreen then
			Window:ToggleFullscreen()
		end
	end)

	local TrayDivider = New("Frame", {
		Name = "ActionDivider",
		Size = UDim2.fromOffset(1, 13),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 4,
		ZIndex = 8,
	})

	local KeybindTrayBtn = makeTrayIconBtn("KeybindBtn", keybindIconName, 12, 5, "#0A84FF", function()
		collapseNewFormTray(true)
		if Window.ToggleKeybindMenu then
			Window:ToggleKeybindMenu()
		end
	end)

	local function syncFullscreenTrayIcon()
		if not FullscreenTrayIconImg then
			return
		end
		local targetIcon = Creator.Icon(Window.IsFullscreen and fsCollapseIconName or fsExpandIconName)
		if targetIcon and targetIcon[1] then
			FullscreenTrayIconImg.Image = targetIcon[1]
			if targetIcon[2] then
				FullscreenTrayIconImg.ImageRectSize = targetIcon[2].ImageRectSize
				FullscreenTrayIconImg.ImageRectOffset = targetIcon[2].ImageRectPosition
			end
		end
	end

	local TrayActionsRow = New("Frame", {
		Name = "ActionsRow",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 8,
	}, {
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 4),
		}),
		DestroyTrayBtn,
		HideTrayBtn,
		FullscreenTrayBtn,
		TrayDivider,
		KeybindTrayBtn,
	})

	-- PURE NATIVE Frame (ZERO CanvasGroup!) with Frosted Condensation Surface + 2-Line Bevel
	local ControlTray = New("Frame", {
		Name = "NewFormControlTray",
		Size = UDim2.fromOffset(TRAY_W, TRAY_H),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -4),
		BackgroundColor3 = Color3.fromRGB(24, 27, 34),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = false,
		Active = true,
		ZIndex = 125,
		Parent = NewFormHandleRoot,
	}, {
		TrayScale,
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		TrayActionsRow,
	})

	local TrayGlass = FrostedGlass.ApplyCondensationSurface(ControlTray, 99, {
		Variant = "Handle",
		LayerZIndex = 2,
		InnerZIndex = 12,
		StartHidden = true,
	})

	local nfHovered = false
	local nfPulling = false

	local function setDotsVisual(engaged, duration)
		local dur = duration or 0.16
		local light = FrostedGlass.IsLightTheme()
		local restDotCol = light and Color3.fromHex("#6C7280") or Color3.fromHex("#B6BECB")
		local restBgT = light and 0.56 or 0.68
		local activeBgT = light and 0.30 or 0.42

		DotsDoubleStroke:SetHover(engaged and 0.9 or 0, dur)
		Tween(DotsPill, dur, {
			Size = engaged and UDim2.fromOffset(HOVER_PILL_W, HOVER_PILL_H) or UDim2.fromOffset(REST_PILL_W, REST_PILL_H),
			BackgroundTransparency = engaged and activeBgT or restBgT,
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		DotsLayout.Padding = UDim.new(0, engaged and 7 or 5)

		for i, dot in ipairs(nfDots) do
			Tween(dot, dur, {
				Size = engaged and UDim2.fromOffset(6, 6) or UDim2.fromOffset(5, 5),
				BackgroundColor3 = engaged and TRAFFIC_COLORS[i] or restDotCol,
				BackgroundTransparency = engaged and 0.02 or 0.22,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end

	local function applyNewFormHandleTheme()
		if Window.Destroyed then
			return
		end
		local light = FrostedGlass.IsLightTheme()
		DotsPill.BackgroundColor3 = light and Color3.fromRGB(248, 250, 254) or Color3.fromRGB(24, 27, 34)
		DotsTopGlint.BackgroundTransparency = light and 0.28 or 0.72
		DotsDoubleStroke:ApplyTheme(false)
		TrayGlass:ApplyTheme(false)
		TrayDivider.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)

		if not nfHovered and not nfPulling then
			local restDotCol = light and Color3.fromHex("#6C7280") or Color3.fromHex("#B6BECB")
			DotsPill.BackgroundTransparency = light and 0.56 or 0.68
			for _, d in ipairs(nfDots) do
				d.BackgroundColor3 = restDotCol
			end
		end

		local icoCol = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#EBEBF0")
		local icoT = nfTrayExpanded and (light and 0.10 or 0.06) or 1
		for _, entry in ipairs(trayIconImgs) do
			if entry.Img and entry.Img.Parent then
				entry.Img.ImageColor3 = icoCol
				entry.Img.ImageTransparency = icoT
			end
		end
		if nfTrayExpanded then
			TrayDivider.BackgroundTransparency = light and 0.86 or 0.82
		end
	end
	applyNewFormHandleTheme()
	if Creator.OnThemeChange then
		Creator:OnThemeChange(applyNewFormHandleTheme)
	end

	expandNewFormTray = function(animate)
		if Window.Destroyed or Window.LayoutMode ~= "NewForm" then
			return
		end
		nfTrayToken = nfTrayToken + 1
		nfTrayExpanded = true
		nfHovered = false
		syncFullscreenTrayIcon()

		DotsHitArea.Visible = false
		DotsHitArea.Position = UDim2.new(0.5, 0, 0, 3)

		ControlTray.Visible = true
		TrayShadow.Visible = true
		local light = FrostedGlass.IsLightTheme()
		local shadowTargetT = light and 0.80 or 0.62
		local icoCol = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#EBEBF0")
		local icoTargetT = light and 0.10 or 0.06
		local divTargetT = light and 0.86 or 0.82

		if animate == false then
			ControlTray.Size = UDim2.fromOffset(TRAY_W, TRAY_H)
			ControlTray.Position = UDim2.new(0.5, 0, 0, 5)
			TrayScale.Scale = 1
			TrayGlass:SetVisibleState(true, 0)
			TrayShadow.Position = UDim2.new(0.5, 0, 0, -2)
			TrayShadow.ImageTransparency = shadowTargetT
			TrayDivider.BackgroundTransparency = divTargetT
			for _, entry in ipairs(trayIconImgs) do
				if entry.Img and entry.Img.Parent then
					entry.Img.ImageColor3 = icoCol
					entry.Img.ImageTransparency = icoTargetT
				end
			end
		else
			ControlTray.Size = UDim2.fromOffset(66, 22)
			ControlTray.Position = UDim2.new(0.5, 0, 0, -2)
			TrayScale.Scale = 0.90
			TrayShadow.Position = UDim2.new(0.5, 0, 0, -9)
			TrayShadow.ImageTransparency = 1
			TrayDivider.BackgroundTransparency = 1

			TrayGlass:SetVisibleState(true, 0.20)
			Tween(ControlTray, 0.24, {
				Size = UDim2.fromOffset(TRAY_W, TRAY_H),
				Position = UDim2.new(0.5, 0, 0, 5),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(TrayScale, 0.26, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
			Tween(TrayShadow, 0.22, {
				Position = UDim2.new(0.5, 0, 0, -2),
				ImageTransparency = shadowTargetT,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(TrayDivider, 0.20, { BackgroundTransparency = divTargetT }):Play()

			for _, entry in ipairs(trayIconImgs) do
				if entry.Img and entry.Img.Parent then
					entry.Img.ImageColor3 = icoCol
					entry.Img.ImageTransparency = 1
					Tween(entry.Img, 0.18, { ImageTransparency = icoTargetT }):Play()
				end
			end
		end
	end

	collapseNewFormTray = function(animate)
		if Window.Destroyed then
			return
		end
		nfTrayToken = nfTrayToken + 1
		local myTok = nfTrayToken
		nfTrayExpanded = false
		nfHovered = false

		DotsHitArea.Visible = true
		DotsHitArea.Position = UDim2.new(0.5, 0, 0, 3)
		setDotsVisual(false, animate == false and 0 or 0.16)

		if animate == false or not ControlTray.Visible then
			ControlTray.Visible = false
			TrayGlass:SetVisibleState(false, 0)
			TrayScale.Scale = 0.90
			TrayShadow.Visible = false
			TrayShadow.ImageTransparency = 1
			TrayDivider.BackgroundTransparency = 1
			for _, entry in ipairs(trayIconImgs) do
				if entry.Img then
					entry.Img.ImageTransparency = 1
				end
			end
		else
			TrayGlass:SetVisibleState(false, 0.15)
			Tween(ControlTray, 0.16, {
				Size = UDim2.fromOffset(66, 20),
				Position = UDim2.new(0.5, 0, 0, -3),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
			Tween(TrayScale, 0.16, { Scale = 0.90 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
			Tween(TrayShadow, 0.14, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
			Tween(TrayDivider, 0.12, { BackgroundTransparency = 1 }):Play()
			for _, entry in ipairs(trayIconImgs) do
				if entry.Img and entry.Img.Parent then
					Tween(entry.Img, 0.12, { ImageTransparency = 1 }):Play()
				end
			end

			task.delay(0.17, function()
				if nfTrayToken == myTok and not nfTrayExpanded and not Window.Destroyed then
					ControlTray.Visible = false
					TrayShadow.Visible = false
				end
			end)
		end
	end

	-- Pull-down drag gesture + tap toggle + hover Traffic-Light micro-dot bloom
	local nfPullInput = nil
	local nfPullStartY = 0
	local nfSuppressDotClickUntil = 0

	Creator.AddSignal(DotsHitArea.MouseEnter, function()
		if not nfTrayExpanded then
			nfHovered = true
			setDotsVisual(true, 0.15)
		end
	end)
	Creator.AddSignal(DotsHitArea.MouseLeave, function()
		nfHovered = false
		if not nfPulling and not nfTrayExpanded then
			setDotsVisual(false, 0.16)
		end
	end)

	Creator.AddSignal(DotsHitArea.InputBegan, function(input)
		if Window.LayoutMode ~= "NewForm" or nfTrayExpanded then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			nfPulling = true
			nfPullInput = input
			nfPullStartY = input.Position.Y
			setDotsVisual(true, 0.10)
		end
	end)

	-- Dragging UP on expanded ControlTray tucks it back smoothly
	local nfTrayDraggingUp = false
	local nfTrayDragInput = nil
	local nfTrayDragStartY = 0

	Creator.AddSignal(ControlTray.InputBegan, function(input)
		if not nfTrayExpanded then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			nfTrayDraggingUp = true
			nfTrayDragInput = input
			nfTrayDragStartY = input.Position.Y
		end
	end)

	Creator.AddSignal(UserInputService.InputChanged, function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if nfPulling and not nfTrayExpanded then
			if nfPullInput and nfPullInput.UserInputType == Enum.UserInputType.Touch and input ~= nfPullInput then
				return
			end
			local dy = input.Position.Y - nfPullStartY
			local pullPx = math.clamp(dy, 0, 24)
			DotsHitArea.Position = UDim2.new(0.5, 0, 0, 3 + math.floor(pullPx * 0.45))
			if dy >= 10 then
				nfPulling = false
				nfPullInput = nil
				nfSuppressDotClickUntil = tick() + 0.22
				expandNewFormTray(true)
			end
		elseif nfTrayDraggingUp and nfTrayExpanded then
			if nfTrayDragInput and nfTrayDragInput.UserInputType == Enum.UserInputType.Touch and input ~= nfTrayDragInput then
				return
			end
			local dy = input.Position.Y - nfTrayDragStartY
			if dy <= -8 then
				nfTrayDraggingUp = false
				nfTrayDragInput = nil
				collapseNewFormTray(true)
			end
		end
	end)

	Creator.AddSignal(UserInputService.InputEnded, function(input)
		if nfPulling then
			local same = (input == nfPullInput)
				or (
					nfPullInput
					and nfPullInput.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseButton1
				)
			if same then
				nfPulling = false
				nfPullInput = nil
				if not nfTrayExpanded then
					Tween(DotsHitArea, 0.18, { Position = UDim2.new(0.5, 0, 0, 3) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
					setDotsVisual(nfHovered, 0.14)
				end
			end
		end
		if nfTrayDraggingUp then
			local same = (input == nfTrayDragInput)
				or (
					nfTrayDragInput
					and nfTrayDragInput.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseButton1
				)
			if same then
				nfTrayDraggingUp = false
				nfTrayDragInput = nil
			end
		end
	end)

	Creator.AddSignal(DotsHitArea.MouseButton1Click, function()
		if tick() < nfSuppressDotClickUntil then
			return
		end
		if nfTrayExpanded then
			collapseNewFormTray(true)
		else
			expandNewFormTray(true)
		end
	end)

	Creator.AddSignal(UserInputService.InputBegan, function(input)
		if not nfTrayExpanded or Window.Destroyed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local pos = input.Position
		if pos and ControlTray.AbsoluteSize.X > 0 and ControlTray.AbsoluteSize.Y > 0 then
			local tp = ControlTray.AbsolutePosition
			local ts = ControlTray.AbsoluteSize
			local insideTray = pos.X >= tp.X - 6
				and pos.X <= tp.X + ts.X + 6
				and pos.Y >= tp.Y - 6
				and pos.Y <= tp.Y + ts.Y + 6
			if not insideTray then
				collapseNewFormTray(true)
			end
		end
	end)

	return {
		Expand = function(_, anim)
			expandNewFormTray(anim)
		end,
		Collapse = function(_, anim)
			collapseNewFormTray(anim)
		end,
		Toggle = function(_, anim)
			if nfTrayExpanded then
				collapseNewFormTray(anim)
			else
				expandNewFormTray(anim)
			end
		end,
		IsExpanded = function()
			return nfTrayExpanded
		end,
		SetVisible = function(_, visible)
			NewFormHandleRoot.Visible = visible and true or false
			if not visible and nfTrayExpanded then
				collapseNewFormTray(false)
			end
		end,
		SyncFullscreenLabel = function()
			syncFullscreenTrayIcon()
		end,
		UIElements = {
			Root = NewFormHandleRoot,
			DragBar = NewFormDragBar,
			DotsHitArea = DotsHitArea,
			DotsPill = DotsPill,
			DotsDoubleStroke = DotsDoubleStroke,
			Dots = nfDots,
			Tray = ControlTray,
			TrayGlass = TrayGlass,
			TrayShadow = TrayShadow,
			DestroyBtn = DestroyTrayBtn,
			HideBtn = HideTrayBtn,
			FullscreenBtn = FullscreenTrayBtn,
			KeybindBtn = KeybindTrayBtn,
		},
	}
end

return NewFormHandleModule
