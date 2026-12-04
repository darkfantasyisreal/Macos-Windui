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
	Color3.fromHex("#FF5F57"), -- Coral Red (Close)
	Color3.fromHex("#FEBC2E"), -- Solar Amber (Hide)
	Color3.fromHex("#28C840"), -- Emerald Green (Fullscreen)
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

local function syncFrameCorners(container, radiusPx, excludeNames)
	for _, child in ipairs(container:GetChildren()) do
		if child:IsA("UICorner") then
			child.CornerRadius = UDim.new(0, radiusPx)
		elseif child:IsA("Frame") and (not excludeNames or not excludeNames[child.Name]) then
			local innerCorner = child:FindFirstChildOfClass("UICorner")
			if innerCorner then
				innerCorner.CornerRadius = UDim.new(0, math.max(0, radiusPx - 1))
			end
		end
	end
end

function NewFormHandleModule.New(Window, NewFormDragBar)
	FrostedGlass.PreloadGlassAssets()

	local currentStyle = Window.IsWindows11 and "Windows11" or "MacOS"
	local isWin11 = (currentStyle == "Windows11")

	-- Top-Center Dynamic Handle:
	--   MacOS: Liquid Glass (• • •) pill -> Frosted Action Pill (Destroy | Hide | Fullscreen | Keybinds)
	--   Windows11: Fluent Micro-Caption Pill (▾ | ─ □ ✕) -> Fluent Mica Command Tray
	local NewFormHandleRoot = New("Frame", {
		Name = "NewFormWindowHandle",
		Size = UDim2.new(1, 0, 0, 58),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		Visible = Window.LayoutMode == "NewForm",
		ZIndex = 120,
		Parent = Window.UIElements.Main.Main,
	})

	local MAC_REST_W, MAC_REST_H = 62, 19
	local MAC_HOVER_W, MAC_HOVER_H = 76, 21
	local WIN_REST_W, WIN_REST_H = 104, 22
	local WIN_HOVER_W, WIN_HOVER_H = 108, 24
	local TRAY_W, TRAY_H = 148, 28

	local function getPillRestSize()
		if currentStyle == "Windows11" then
			return WIN_REST_W, WIN_REST_H
		end
		return MAC_REST_W, MAC_REST_H
	end

	local function getPillHoverSize()
		if currentStyle == "Windows11" then
			return WIN_HOVER_W, WIN_HOVER_H
		end
		return MAC_HOVER_W, MAC_HOVER_H
	end

	local nfDots = {}
	local function makeDot(order)
		local dot = New("Frame", {
			Name = "Dot" .. tostring(order),
			Size = UDim2.fromOffset(5, 5),
			BackgroundColor3 = Color3.fromHex("#CBD3E0"),
			BackgroundTransparency = 0.14,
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
		Padding = UDim.new(0, 6),
	})

	local DotsRow = New("Frame", {
		Name = "DotsRow",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = not isWin11,
		ZIndex = 4,
	}, {
		DotsLayout,
		makeDot(1),
		makeDot(2),
		makeDot(3),
	})

	local DotsTopGlint = New("Frame", {
		Name = "TopGlint",
		Size = UDim2.new(1, -18, 0, 1),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.68,
		BorderSizePixel = 0,
		Visible = not isWin11,
		ZIndex = 3,
	}, {
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.22, 0.2),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.78, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})

	local nfTrayExpanded = false
	local nfTrayToken = 0
	local collapseNewFormTray
	local expandNewFormTray

	-- Windows 11 Compact Fluent Caption Row (inside resting handle pill when Style == "Windows11")
	local win11MiniGlyphs = {}
	local win11MiniCloseGlyphs = {}
	local win11MiniCloseHovered = false

	local function getWin11MiniInk()
		return FrostedGlass.IsLightTheme() and Color3.fromHex("#1A1A1A") or Color3.fromHex("#F3F3F3")
	end

	local function makeWin11MiniBtn(name, widthPx, order, isClose, onClick)
		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(widthPx, 18),
			BackgroundColor3 = isClose and Color3.fromHex("#C42B1C") or Color3.fromHex("#FFFFFF"),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			LayoutOrder = order,
			ZIndex = 6,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 4) }),
		})
		Creator.AddSignal(btn.MouseEnter, function()
			local light = FrostedGlass.IsLightTheme()
			if isClose then
				win11MiniCloseHovered = true
				btn.BackgroundColor3 = Color3.fromHex("#C42B1C")
				Tween(btn, 0.10, { BackgroundTransparency = 0 }):Play()
				for _, g in ipairs(win11MiniCloseGlyphs) do
					g.BackgroundColor3 = Color3.fromHex("#FFFFFF")
				end
			else
				btn.BackgroundColor3 = light and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
				Tween(btn, 0.10, { BackgroundTransparency = light and 0.92 or 0.88 }):Play()
			end
		end)
		Creator.AddSignal(btn.MouseLeave, function()
			if isClose then
				win11MiniCloseHovered = false
				Tween(btn, 0.10, { BackgroundTransparency = 1 }):Play()
				local ink = getWin11MiniInk()
				for _, g in ipairs(win11MiniCloseGlyphs) do
					g.BackgroundColor3 = ink
				end
			else
				Tween(btn, 0.10, { BackgroundTransparency = 1 }):Play()
			end
		end)
		Creator.AddSignal(btn.MouseButton1Click, function()
			if onClick then
				onClick()
			end
		end)
		return btn
	end

	local Win11MiniExpandBtn = makeWin11MiniBtn("Win11MiniExpand", 20, 1, false, function()
		if nfTrayExpanded then
			collapseNewFormTray(true)
		else
			expandNewFormTray(true)
		end
	end)
	local expandIconData = Creator.Icon("sfsymbols:chevronDown") or Creator.Icon("chevron-down")
	local miniExpandIcon = New("ImageLabel", {
		Name = "GripChevron",
		Size = UDim2.fromOffset(10, 10),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = expandIconData and expandIconData[1] or "",
		ImageRectOffset = expandIconData and expandIconData[2] and expandIconData[2].ImageRectPosition or Vector2.zero,
		ImageRectSize = expandIconData and expandIconData[2] and expandIconData[2].ImageRectSize or Vector2.zero,
		ImageColor3 = getWin11MiniInk(),
		ImageTransparency = 0.22,
		Parent = Win11MiniExpandBtn,
	})
	table.insert(win11MiniGlyphs, { Inst = miniExpandIcon, Prop = "ImageColor3" })

	local Win11MiniSep = New("Frame", {
		Name = "Win11MiniSep",
		Size = UDim2.fromOffset(1, 10),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0.85,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		ZIndex = 6,
	})

	local Win11MiniHideBtn = makeWin11MiniBtn("Win11MiniHide", 22, 3, false, function()
		if Window.LayoutMode == "NewForm" and Window.NavBar and Window.NavBar.Enabled and Window.SetLibraryHidden then
			Window:SetLibraryHidden(true)
		elseif Window.Close then
			Window:Close()
		end
	end)
	local miniMinBar = New("Frame", {
		Name = "MinBar",
		Size = UDim2.fromOffset(8, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 1),
		BackgroundColor3 = getWin11MiniInk(),
		BorderSizePixel = 0,
		Parent = Win11MiniHideBtn,
	})
	table.insert(win11MiniGlyphs, { Inst = miniMinBar, Prop = "BackgroundColor3" })

	local Win11MiniMaxBtn = makeWin11MiniBtn("Win11MiniMax", 22, 4, false, function()
		if Window.ToggleFullscreen then
			Window:ToggleFullscreen()
		end
	end)
	local miniMaxStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = getWin11MiniInk(),
	})
	local Win11MiniMaxSingle = New("Frame", {
		Name = "MaxSingle",
		Size = UDim2.fromOffset(7, 7),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = not Window.IsFullscreen,
		Parent = Win11MiniMaxBtn,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 1) }),
		miniMaxStroke,
	})
	table.insert(win11MiniGlyphs, { Inst = miniMaxStroke, Prop = "Color" })

	local miniRestoreStrokeA = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = getWin11MiniInk(),
	})
	local miniRestoreStrokeB = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = getWin11MiniInk(),
	})
	local Win11MiniRestoreFront = New("Frame", {
		Name = "Front",
		Size = UDim2.fromOffset(6, 6),
		Position = UDim2.fromOffset(0, 2),
		BackgroundColor3 = Color3.fromRGB(28, 30, 36),
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 1) }),
		miniRestoreStrokeB,
	})
	local Win11MiniMaxRestore = New("Frame", {
		Name = "MaxRestore",
		Size = UDim2.fromOffset(8, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = Window.IsFullscreen == true,
		Parent = Win11MiniMaxBtn,
	}, {
		New("Frame", {
			Name = "Back",
			Size = UDim2.fromOffset(6, 6),
			Position = UDim2.fromOffset(2, 0),
			BackgroundTransparency = 1,
			ZIndex = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 1) }),
			miniRestoreStrokeA,
		}),
		Win11MiniRestoreFront,
	})
	table.insert(win11MiniGlyphs, { Inst = miniRestoreStrokeA, Prop = "Color" })
	table.insert(win11MiniGlyphs, { Inst = miniRestoreStrokeB, Prop = "Color" })

	local Win11MiniCloseBtn = makeWin11MiniBtn("Win11MiniClose", 22, 5, true, function()
		if Window._RequestDestroy then
			Window:_RequestDestroy()
		else
			Window:Destroy()
		end
	end)
	for _, rot in ipairs({ 45, -45 }) do
		local line = New("Frame", {
			Name = "CloseX" .. tostring(rot),
			Size = UDim2.fromOffset(9, 1.25),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Rotation = rot,
			BackgroundColor3 = getWin11MiniInk(),
			BorderSizePixel = 0,
			Parent = Win11MiniCloseBtn,
		})
		table.insert(win11MiniCloseGlyphs, line)
	end

	local Win11CompactRow = New("Frame", {
		Name = "Win11CompactRow",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = isWin11,
		ZIndex = 6,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 2),
		}),
		Win11MiniExpandBtn,
		Win11MiniSep,
		Win11MiniHideBtn,
		Win11MiniMaxBtn,
		Win11MiniCloseBtn,
	})

	local initPillW, initPillH = getPillRestSize()
	local initPillR = isWin11 and 6 or 99

	-- Subtle floating shadow directly under the resting handle pill
	local DotsShadow = New("ImageLabel", {
		Name = "DotsShadow",
		Size = UDim2.fromOffset(initPillW + 18, initPillH + 14),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 2),
		BackgroundTransparency = 1,
		Image = "rbxassetid://8992230677",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 0.78,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(99, 99, 99, 99),
		ZIndex = 1,
	})

	local DotsCorner = New("UICorner", { CornerRadius = UDim.new(0, initPillR) })

	-- Resting capsule: crisp Liquid Glass (MacOS) or Fluent Mica Pill (Windows 11)
	local DotsPill = New("Frame", {
		Name = "DotsPill",
		Size = UDim2.fromOffset(initPillW, initPillH),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(24, 27, 34),
		BackgroundTransparency = 0.42,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
	}, {
		DotsCorner,
		New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(224, 230, 240)),
			}),
		}),
		DotsTopGlint,
		DotsRow,
		Win11CompactRow,
	})

	local DotsDoubleStroke = FrostedGlass.ApplyDoubleStroke(DotsPill, initPillR, {
		Variant = "Handle",
		InnerZIndex = 5,
		Inset = 2,
	})

	local DotsHitArea = New("TextButton", {
		Name = "DotsHitArea",
		Size = UDim2.fromOffset(isWin11 and 116 or 92, isWin11 and 28 or 26),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		ZIndex = 122,
		Parent = NewFormHandleRoot,
	}, {
		DotsShadow,
		DotsPill,
	})

	-- Grounded shadow under expanded Dynamic Frosted Control Pill
	local TrayShadow = New("ImageLabel", {
		Name = "NewFormControlTrayShadow",
		Size = UDim2.fromOffset(TRAY_W + 28, TRAY_H + 22),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -1),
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
	local trayBtnEntries = {}
	local function makeTrayIconBtn(name, iconName, iconPx, order, accentHex, isClose, onClick)
		local btnScale = New("UIScale", { Scale = 1 })
		local btnCorner = New("UICorner", { CornerRadius = UDim.new(0, isWin11 and 5 or 99) })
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
			table.insert(trayIconImgs, { Name = name, Img = iconImg, Accent = accentCol, IsClose = isClose })
		end

		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(28, 22),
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
			btnCorner,
			iconObj,
		})

		Creator.AddSignal(btn.MouseEnter, function()
			local light = FrostedGlass.IsLightTheme()
			if currentStyle == "Windows11" then
				if isClose then
					btn.BackgroundColor3 = Color3.fromHex("#C42B1C")
					Tween(btn, 0.11, { BackgroundTransparency = 0 }):Play()
					if iconImg then
						Tween(iconImg, 0.11, { ImageColor3 = Color3.fromHex("#FFFFFF"), ImageTransparency = 0 }):Play()
					end
				else
					btn.BackgroundColor3 = light and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
					Tween(btn, 0.11, { BackgroundTransparency = light and 0.92 or 0.89 }):Play()
					if iconImg then
						Tween(iconImg, 0.11, {
							ImageColor3 = light and Color3.fromHex("#0067C0") or Color3.fromHex("#60CDFF"),
							ImageTransparency = 0,
						}):Play()
					end
				end
			else
				btn.BackgroundColor3 = accentCol
				if iconImg then
					Tween(iconImg, 0.12, { ImageColor3 = accentCol, ImageTransparency = 0 }):Play()
				end
				Tween(btn, 0.12, { BackgroundTransparency = 0.82 }):Play()
			end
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

		table.insert(trayBtnEntries, { Btn = btn, Corner = btnCorner })
		return btn, iconImg
	end

	local hideIconName = resolveHandleIcon("sfsymbols:eyeSlash", "eye-off")
	local destroyIconName = resolveHandleIcon("sfsymbols:xmark", "x")
	local fsExpandIconName = resolveHandleIcon("sfsymbols:arrowUpLeftAndArrowDownRight", "maximize-2")
	local fsCollapseIconName = resolveHandleIcon("sfsymbols:arrowDownRightAndArrowUpLeft", "minimize-2")
	local keybindIconName = resolveHandleIcon("sfsymbols:command", "keyboard")

	local DestroyTrayBtn = makeTrayIconBtn("DestroyBtn", destroyIconName, 12, isWin11 and 5 or 1, "#FF5F57", true, function()
		collapseNewFormTray(true)
		if Window._RequestDestroy then
			Window:_RequestDestroy()
		else
			Window:Destroy()
		end
	end)

	local HideTrayBtn = makeTrayIconBtn("HideBtn", hideIconName, 13, isWin11 and 3 or 2, "#FEBC2E", false, function()
		collapseNewFormTray(true)
		if Window.LayoutMode == "NewForm" and Window.NavBar and Window.NavBar.Enabled and Window.SetLibraryHidden then
			Window:SetLibraryHidden(true)
		elseif Window.Close then
			Window:Close()
		end
	end)

	local FullscreenTrayBtn, FullscreenTrayIconImg = makeTrayIconBtn(
		"FullscreenBtn",
		fsExpandIconName,
		12,
		isWin11 and 4 or 3,
		"#28C840",
		false,
		function()
			collapseNewFormTray(true)
			if Window.ToggleFullscreen then
				Window:ToggleFullscreen()
			end
		end
	)

	local TrayDivider = New("Frame", {
		Name = "ActionDivider",
		Size = UDim2.fromOffset(1, 13),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = isWin11 and 2 or 4,
		ZIndex = 8,
	})

	local KeybindTrayBtn = makeTrayIconBtn("KeybindBtn", keybindIconName, 12, isWin11 and 1 or 5, "#0A84FF", false, function()
		collapseNewFormTray(true)
		if Window.ToggleKeybindMenu then
			Window:ToggleKeybindMenu()
		end
	end)

	local function syncFullscreenTrayIcon()
		local isFs = Window.IsFullscreen == true
		Win11MiniMaxSingle.Visible = not isFs
		Win11MiniMaxRestore.Visible = isFs
		if not FullscreenTrayIconImg then
			return
		end
		local targetIcon = Creator.Icon(isFs and fsCollapseIconName or fsExpandIconName)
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
			PaddingLeft = UDim.new(0, 8),
			PaddingRight = UDim.new(0, 8),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 5),
		}),
		DestroyTrayBtn,
		HideTrayBtn,
		FullscreenTrayBtn,
		TrayDivider,
		KeybindTrayBtn,
	})

	local initTrayR = isWin11 and 8 or 99
	local TrayCorner = New("UICorner", { CornerRadius = UDim.new(0, initTrayR) })

	-- PURE NATIVE Frame (ZERO CanvasGroup!) with Clean Frosted Mirror Glass / Fluent Mica
	local ControlTray = New("Frame", {
		Name = "NewFormControlTray",
		Size = UDim2.fromOffset(TRAY_W, TRAY_H),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -2),
		BackgroundColor3 = Color3.fromRGB(22, 24, 30),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = false,
		Active = true,
		ZIndex = 125,
		Parent = NewFormHandleRoot,
	}, {
		TrayScale,
		TrayCorner,
		TrayActionsRow,
	})

	local TrayGlass = FrostedGlass.ApplyCondensationSurface(ControlTray, initTrayR, {
		Variant = "Handle",
		LayerZIndex = 2,
		InnerZIndex = 12,
		Inset = 2,
		StartHidden = true,
	})

	local nfHovered = false
	local nfPulling = false

	local function setDotsVisual(engaged, duration)
		local dur = duration or 0.16
		local light = FrostedGlass.IsLightTheme()
		local rw, rh = getPillRestSize()
		local hw, hh = getPillHoverSize()
		local restBgT = currentStyle == "Windows11" and (light and 0.12 or 0.18) or (light and 0.30 or 0.42)
		local activeBgT = currentStyle == "Windows11" and (light and 0.04 or 0.10) or (light and 0.14 or 0.22)

		DotsDoubleStroke:SetHover(engaged and 0.95 or 0, dur)
		Tween(DotsPill, dur, {
			Size = engaged and UDim2.fromOffset(hw, hh) or UDim2.fromOffset(rw, rh),
			BackgroundTransparency = engaged and activeBgT or restBgT,
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		Tween(DotsShadow, dur, {
			Size = engaged and UDim2.fromOffset(hw + 20, hh + 16) or UDim2.fromOffset(rw + 18, rh + 14),
			ImageTransparency = engaged and (light and 0.80 or 0.66) or (light and 0.88 or 0.78),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		if currentStyle ~= "Windows11" then
			local restDotCol = light and Color3.fromHex("#646B78") or Color3.fromHex("#CBD3E0")
			DotsLayout.Padding = UDim.new(0, engaged and 8 or 6)
			for i, dot in ipairs(nfDots) do
				Tween(dot, dur, {
					Size = engaged and UDim2.fromOffset(6, 6) or UDim2.fromOffset(5, 5),
					BackgroundColor3 = engaged and TRAFFIC_COLORS[i] or restDotCol,
					BackgroundTransparency = engaged and 0 or 0.14,
				}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
		end
	end

	local function applyNewFormHandleTheme()
		if Window.Destroyed then
			return
		end
		local light = FrostedGlass.IsLightTheme()
		local win11 = currentStyle == "Windows11"

		if win11 then
			DotsPill.BackgroundColor3 = light and Color3.fromHex("#F5F5F5") or Color3.fromHex("#242424")
			ControlTray.BackgroundColor3 = light and Color3.fromHex("#F5F5F5") or Color3.fromHex("#242424")
		else
			DotsPill.BackgroundColor3 = light and Color3.fromRGB(248, 250, 254) or Color3.fromRGB(24, 27, 34)
		end
		DotsTopGlint.BackgroundTransparency = light and 0.24 or 0.68
		DotsDoubleStroke:ApplyTheme(false)
		TrayGlass:ApplyTheme(false)
		if win11 then
			if DotsDoubleStroke.InnerRing then
				DotsDoubleStroke.InnerRing.Visible = false
			end
			if DotsDoubleStroke.OuterStroke then
				DotsDoubleStroke.OuterStroke.Color = light and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
				DotsDoubleStroke.OuterStroke.Transparency = light and 0.86 or 0.86
			end
			if TrayGlass.DoubleStroke and TrayGlass.DoubleStroke.InnerRing then
				TrayGlass.DoubleStroke.InnerRing.Visible = false
			end
			if TrayGlass.DoubleStroke and TrayGlass.DoubleStroke.OuterStroke and nfTrayExpanded then
				TrayGlass.DoubleStroke.OuterStroke.Color = light and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
				TrayGlass.DoubleStroke.OuterStroke.Transparency = light and 0.86 or 0.86
			end
			if TrayGlass.TopMeniscus then
				TrayGlass.TopMeniscus.Visible = false
			end
			if TrayGlass.FallbackGlaze then
				TrayGlass.FallbackGlaze.Visible = false
			end
			if TrayGlass.GlassClip then
				TrayGlass.GlassClip.Visible = false
			end
			ControlTray.BackgroundColor3 = light and Color3.fromHex("#F5F5F5") or Color3.fromHex("#242424")
		else
			if DotsDoubleStroke.InnerRing then
				DotsDoubleStroke.InnerRing.Visible = true
			end
			if TrayGlass.DoubleStroke and TrayGlass.DoubleStroke.InnerRing then
				TrayGlass.DoubleStroke.InnerRing.Visible = true
			end
			if TrayGlass.TopMeniscus then
				TrayGlass.TopMeniscus.Visible = true
			end
			if TrayGlass.FallbackGlaze then
				TrayGlass.FallbackGlaze.Visible = true
			end
			if TrayGlass.GlassClip then
				TrayGlass.GlassClip.Visible = true
			end
		end
		TrayDivider.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		Win11MiniSep.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		Win11MiniRestoreFront.BackgroundColor3 = light and Color3.fromHex("#F5F5F5") or Color3.fromHex("#242424")

		local ink = getWin11MiniInk()
		for _, item in ipairs(win11MiniGlyphs) do
			item.Inst[item.Prop] = ink
		end
		if not win11MiniCloseHovered then
			for _, g in ipairs(win11MiniCloseGlyphs) do
				g.BackgroundColor3 = ink
			end
		end

		if not nfHovered and not nfPulling then
			local restDotCol = light and Color3.fromHex("#646B78") or Color3.fromHex("#CBD3E0")
			DotsPill.BackgroundTransparency = win11 and (light and 0.12 or 0.18) or (light and 0.30 or 0.42)
			DotsShadow.ImageTransparency = light and 0.88 or 0.78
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

	local function applyStyle(style, animate)
		local win11 = (style == "Windows11")
		currentStyle = win11 and "Windows11" or "MacOS"

		local pillR = win11 and 6 or 99
		local trayR = win11 and 8 or 99
		local btnR = win11 and 5 or 99

		DotsRow.Visible = not win11
		DotsTopGlint.Visible = not win11
		Win11CompactRow.Visible = win11

		DotsCorner.CornerRadius = UDim.new(0, pillR)
		syncFrameCorners(DotsPill, pillR, { DotsRow = true, Win11CompactRow = true, TopGlint = true })
		if DotsDoubleStroke and DotsDoubleStroke.SetCornerRadius then
			DotsDoubleStroke:SetCornerRadius(pillR)
		end
		TrayCorner.CornerRadius = UDim.new(0, trayR)
		syncFrameCorners(ControlTray, trayR, { ActionsRow = true })
		if TrayGlass and TrayGlass.SetCornerRadius then
			TrayGlass:SetCornerRadius(trayR)
		end

		for _, item in ipairs(trayBtnEntries) do
			item.Corner.CornerRadius = UDim.new(0, btnR)
		end

		-- Authentic button order per OS (MacOS: Close/Hide/Full | Keybind, Windows11: Keybind | Hide/Full/Close)
		DestroyTrayBtn.LayoutOrder = win11 and 5 or 1
		HideTrayBtn.LayoutOrder = win11 and 3 or 2
		FullscreenTrayBtn.LayoutOrder = win11 and 4 or 3
		TrayDivider.LayoutOrder = win11 and 2 or 4
		KeybindTrayBtn.LayoutOrder = win11 and 1 or 5

		DotsHitArea.Size = UDim2.fromOffset(win11 and 116 or 92, win11 and 28 or 26)
		applyNewFormHandleTheme()
		syncFullscreenTrayIcon()
		setDotsVisual(nfHovered or nfPulling, animate == false and 0 or 0.16)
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
		DotsHitArea.Position = UDim2.new(0.5, 0, 0, 5)

		ControlTray.Visible = true
		TrayShadow.Visible = true
		local light = FrostedGlass.IsLightTheme()
		local shadowTargetT = light and 0.78 or 0.58
		local icoCol = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#EBEBF0")
		local icoTargetT = light and 0.10 or 0.06
		local divTargetT = light and 0.86 or 0.82

		if animate == false then
			ControlTray.Size = UDim2.fromOffset(TRAY_W, TRAY_H)
			ControlTray.Position = UDim2.new(0.5, 0, 0, 4)
			TrayScale.Scale = 1
			if currentStyle == "Windows11" then
				ControlTray.BackgroundColor3 = light and Color3.fromHex("#F5F5F5") or Color3.fromHex("#242424")
				ControlTray.BackgroundTransparency = light and 0.04 or 0.08
				if TrayGlass.DoubleStroke and TrayGlass.DoubleStroke.OuterStroke then
					TrayGlass.DoubleStroke.OuterStroke.Color = light and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
					TrayGlass.DoubleStroke.OuterStroke.Transparency = 0.86
				end
				if TrayGlass.DoubleStroke and TrayGlass.DoubleStroke.InnerRing then
					TrayGlass.DoubleStroke.InnerRing.Visible = false
				end
			else
				TrayGlass:SetVisibleState(true, 0)
			end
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
			ControlTray.Size = UDim2.fromOffset(72, 22)
			ControlTray.Position = UDim2.new(0.5, 0, 0, 2)
			TrayScale.Scale = 0.92
			TrayShadow.Position = UDim2.new(0.5, 0, 0, -6)
			TrayShadow.ImageTransparency = 1
			TrayDivider.BackgroundTransparency = 1

			if currentStyle == "Windows11" then
				ControlTray.BackgroundColor3 = light and Color3.fromHex("#F5F5F5") or Color3.fromHex("#242424")
				ControlTray.BackgroundTransparency = 1
				Tween(ControlTray, 0.18, { BackgroundTransparency = light and 0.04 or 0.08 }):Play()
				if TrayGlass.DoubleStroke and TrayGlass.DoubleStroke.OuterStroke then
					TrayGlass.DoubleStroke.OuterStroke.Color = light and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
					Tween(TrayGlass.DoubleStroke.OuterStroke, 0.18, { Transparency = 0.86 }):Play()
				end
				if TrayGlass.DoubleStroke and TrayGlass.DoubleStroke.InnerRing then
					TrayGlass.DoubleStroke.InnerRing.Visible = false
				end
			else
				TrayGlass:SetVisibleState(true, 0.20)
			end
			Tween(ControlTray, 0.24, {
				Size = UDim2.fromOffset(TRAY_W, TRAY_H),
				Position = UDim2.new(0.5, 0, 0, 4),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(TrayScale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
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
		DotsHitArea.Position = UDim2.new(0.5, 0, 0, 5)
		setDotsVisual(false, animate == false and 0 or 0.16)

		if animate == false or not ControlTray.Visible then
			ControlTray.Visible = false
			TrayGlass:SetVisibleState(false, 0)
			TrayScale.Scale = 0.92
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
				Size = UDim2.fromOffset(72, 20),
				Position = UDim2.new(0.5, 0, 0, 0),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
			Tween(TrayScale, 0.16, { Scale = 0.92 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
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

	-- Pull-down drag gesture + tap toggle + hover bloom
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
			DotsHitArea.Position = UDim2.new(0.5, 0, 0, 5 + math.floor(pullPx * 0.45))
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
					Tween(DotsHitArea, 0.18, { Position = UDim2.new(0.5, 0, 0, 5) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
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
		SetStyle = function(_, style, animate)
			applyStyle(style, animate)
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
			Win11CompactRow = Win11CompactRow,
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
