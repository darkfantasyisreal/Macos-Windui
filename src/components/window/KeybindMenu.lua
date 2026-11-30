local KeybindMenu = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local KeybindElement = require("../../elements/Keybind")
local FormatShortKey = KeybindElement.FormatShortKey
local MODE_SHORT = KeybindElement.MODE_SHORT

local SHADOW_SLICE_ASSET = "rbxassetid://8992230677"
local SHADOW_SLICE_CENTER = Rect.new(99, 99, 99, 99)

local DEFAULT_WIDTH = 204
local HEADER_HEIGHT = 28
local ROW_HEIGHT = 23
local ROW_GAP = 2
local LIST_PAD_TOP = 4
local LIST_PAD_BOTTOM = 5
local MAX_LIST_HEIGHT = 186
local CORNER_RADIUS = 11

local ACTIVE_DOT_COLOR = Color3.fromHex("#30D158")
local IDLE_DOT_COLOR = Color3.fromHex("#8E8E93")

local function isLightTheme()
	if Creator.IsThemeDark then
		return not Creator.IsThemeDark(Creator.Theme)
	end
	local name = string.lower(tostring(Creator.Theme or ""))
	return string.find(name, "light", 1, true) ~= nil
end

local function resolveMacPanelBaseColor(light)
	local neutral = light and Color3.fromHex("#F4F5F9") or Color3.fromHex("#1A1B20")
	local themeBg = nil
	if Creator.GetThemeProperty and Creator.Theme then
		local wb = Creator.GetThemeProperty("WindowBackground", Creator.Theme)
		if typeof(wb) == "Color3" then
			themeBg = wb
		else
			local b = Creator.GetThemeProperty("Background", Creator.Theme)
			if typeof(b) == "Color3" then
				themeBg = b
			end
		end
	end
	if typeof(themeBg) == "Color3" then
		local blended = neutral:Lerp(themeBg, light and 0.16 or 0.24)
		if light then
			return Color3.new(
				math.clamp(blended.R, 0.90, 0.98),
				math.clamp(blended.G, 0.91, 0.98),
				math.clamp(blended.B, 0.93, 0.99)
			)
		else
			return Color3.new(
				math.clamp(blended.R, 0.08, 0.16),
				math.clamp(blended.G, 0.08, 0.16),
				math.clamp(blended.B, 0.10, 0.19)
			)
		end
	end
	return neutral
end

local function resolvePrimaryColor(light)
	if Creator.GetThemeProperty and Creator.Theme then
		local p = Creator.GetThemeProperty("Primary", Creator.Theme)
		if typeof(p) == "Color3" then
			return p
		end
	end
	return light and Color3.fromHex("#007AFF") or Color3.fromHex("#0A84FF")
end

local function resolveIcon(primary, fallback)
	local data = Creator.Icon(primary)
	if data and type(data[1]) == "string" and data[1] ~= "" then
		return data
	end
	return Creator.Icon(fallback)
end

local function iconImageProps(iconData)
	local rect = iconData and iconData[2]
	return iconData and iconData[1] or "",
		rect and rect.ImageRectSize or Vector2.zero,
		rect and rect.ImageRectPosition or Vector2.zero
end

local function createHeaderIconButton(name, iconData, iconPx, layoutOrder, initialRotation, btnSize)
	local img, rectSize, rectOffset = iconImageProps(iconData)
	local icon = New("ImageLabel", {
		Name = "Icon",
		Image = img,
		ImageRectSize = rectSize,
		ImageRectOffset = rectOffset,
		Size = UDim2.fromOffset(iconPx, iconPx),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ImageTransparency = 0.12,
		Rotation = initialRotation or 0,
	})

	local side = btnSize or 18
	local btn = New("TextButton", {
		Name = name,
		Size = UDim2.fromOffset(side, side),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		LayoutOrder = layoutOrder,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, 5),
		}),
		icon,
	})

	return btn, icon
end

function KeybindMenu.New(Window, WindUI, Config)
	Config = typeof(Config) == "table" and Config or {}
	local isMobileTouch = Window and Window.IsPC == false
	local defaultVisible = Config.Visible ~= false and Config.Enabled ~= false
	if isMobileTouch and Config.ShowOnMobile ~= true then
		defaultVisible = false
	end

	local menu = {
		Title = Config.Title or "Keybinds",
		Visible = defaultVisible,
		ShowOnlyActive = Config.ShowOnlyActive == true,
		ShowToggleKey = Config.ShowToggleKey ~= false,
		Collapsed = Config.Collapsed == true,
		Width = Config.Width or DEFAULT_WIDTH,
		Position = Config.Position or UDim2.new(0, 20, 0.35, 0),
		UIElements = {},
		Destroyed = false,
	}

	local menuConns = {}
	local function trackConn(conn)
		if conn then
			table.insert(menuConns, conn)
		end
		return conn
	end

	local commandIcon = Creator.Icon("command") or resolveIcon("sfsymbols:command", "keyboard")
	local chevronIcon = Creator.Icon("chevron-up") or resolveIcon("sfsymbols:chevronUp", "chevron-up")
	local closeIcon = Creator.Icon("x") or resolveIcon("sfsymbols:xmark", "x")

	local cmdImg, cmdRectSize, cmdRectOff = iconImageProps(commandIcon)

	local cmdIconLabel = New("ImageLabel", {
		Name = "Icon",
		Image = cmdImg,
		ImageRectSize = cmdRectSize,
		ImageRectOffset = cmdRectOff,
		Size = UDim2.fromOffset(13, 13),
		BackgroundTransparency = 1,
		ImageTransparency = 0.12,
		LayoutOrder = 1,
	})

	local titleLabel = New("TextLabel", {
		Name = "Title",
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = menu.Title,
		TextSize = 11.5,
		TextXAlignment = "Left",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		LayoutOrder = 2,
	})

	local countLabel = New("TextLabel", {
		Name = "Count",
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "0/0",
		TextSize = 10,
		TextTransparency = 0.48,
		TextXAlignment = "Left",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		LayoutOrder = 3,
	})

	local filterBtn = New("TextButton", {
		Name = "FilterBtn",
		AutomaticSize = "X",
		Size = UDim2.fromOffset(0, 18),
		BackgroundTransparency = 1,
		TextTransparency = 0.42,
		AutoButtonColor = false,
		Text = menu.ShowOnlyActive and "Active" or "All",
		TextSize = 10,
		FontFace = Font.new(Creator.Font, menu.ShowOnlyActive and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium),
		LayoutOrder = 1,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, 5),
		}),
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 5),
			PaddingRight = UDim.new(0, 5),
		}),
	})

	local headerBtnSize = isMobileTouch and 24 or 18
	local collapseBtn, collapseImg = createHeaderIconButton(
		"CollapseBtn",
		chevronIcon,
		12,
		2,
		menu.Collapsed and 180 or 0,
		headerBtnSize
	)
	local closeBtn, closeImg = createHeaderIconButton("CloseBtn", closeIcon, 11, 3, 0, headerBtnSize)

	local headerLeft = New("Frame", {
		Name = "Left",
		Size = UDim2.new(1, -86, 1, 0),
		Position = UDim2.new(0, 9, 0, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 5),
		}),
		cmdIconLabel,
		titleLabel,
		countLabel,
	})

	local headerRight = New("Frame", {
		Name = "Right",
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.new(1, -6, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Right",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 2),
		}),
		filterBtn,
		collapseBtn,
		closeBtn,
	})

	local header = New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
		BackgroundTransparency = 1,
		Active = true,
		ZIndex = 3,
	}, {
		headerLeft,
		headerRight,
	})

	local headerDivider = New("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, -12, 0, 1),
		Position = UDim2.new(0.5, 0, 0, HEADER_HEIGHT),
		AnchorPoint = Vector2.new(0.5, 0),
		BorderSizePixel = 0,
		BackgroundTransparency = 0.90,
		ZIndex = 3,
		Visible = not menu.Collapsed,
	})

	local listScroll = New("ScrollingFrame", {
		Name = "List",
		Size = UDim2.new(1, 0, 0, 32),
		Position = UDim2.new(0, 0, 0, HEADER_HEIGHT + 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 2,
		ScrollBarImageTransparency = 0.65,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = "Y",
		ScrollingDirection = "Y",
		ClipsDescendants = true,
		ZIndex = 3,
		Visible = not menu.Collapsed,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, LIST_PAD_TOP),
			PaddingBottom = UDim.new(0, LIST_PAD_BOTTOM),
			PaddingLeft = UDim.new(0, 5),
			PaddingRight = UDim.new(0, 5),
		}),
		New("UIListLayout", {
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, ROW_GAP),
		}),
	})

	local surfaceFrostGrad = New("UIGradient", {
		Rotation = 90,
	})

	local surfaceFrost = New("Frame", {
		Name = "SurfaceFrost",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, CORNER_RADIUS),
		}),
		surfaceFrostGrad,
	})

	local topMeniscus = New("Frame", {
		Name = "TopMeniscus",
		Size = UDim2.new(1, -20, 0, 1),
		Position = UDim2.new(0.5, 0, 0, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.56,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 1),
				NumberSequenceKeypoint.new(0.18, 0),
				NumberSequenceKeypoint.new(0.82, 0),
				NumberSequenceKeypoint.new(1.0, 1),
			}),
		}),
	})

	local rimGrad = New("UIGradient", {
		Rotation = 90,
	})

	local rimStroke = New("UIStroke", {
		Name = "OpticalRim",
		Thickness = 1,
		Transparency = 0.18,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, {
		rimGrad,
	})

	local surface = New("Frame", {
		Name = "Surface",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 1,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, CORNER_RADIUS),
		}),
		rimStroke,
		surfaceFrost,
		topMeniscus,
		header,
		headerDivider,
		listScroll,
	})

	local shadow = New("ImageLabel", {
		Name = "Shadow",
		Image = SHADOW_SLICE_ASSET,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = SHADOW_SLICE_CENTER,
		Size = UDim2.new(1, 28, 1, 28),
		Position = UDim2.new(0.5, 0, 0.5, 4),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 0.58,
		ZIndex = 0,
	})

	local cardScale = New("UIScale", {
		Scale = menu.Visible and 1 or 0.94,
	})

	local root = New("Frame", {
		Name = "WindUI_KeybindMenu",
		Size = UDim2.fromOffset(menu.Width, HEADER_HEIGHT),
		Position = menu.Position,
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		Visible = menu.Visible,
		Active = true,
		ZIndex = 115,
		Parent = Config.Parent or WindUI.ScreenGui,
	}, {
		cardScale,
		shadow,
		surface,
	})

	menu.UIElements.Root = root
	menu.UIElements.Surface = surface
	menu.UIElements.Shadow = shadow
	menu.UIElements.Header = header
	menu.UIElements.List = listScroll
	menu.UIElements.FilterButton = filterBtn
	menu.UIElements.CollapseButton = collapseBtn
	menu.UIElements.CloseButton = closeBtn

	local dragModule = Creator.Drag(root, { header }, function(isDragging)
		if not isDragging then
			menu.Position = root.Position
		end
	end)

	local function syncHeaderLeftWidth()
		local rightW = headerRight.AbsoluteSize.X
		local reserve = (rightW > 0 and rightW or 70) + 18
		headerLeft.Size = UDim2.new(1, -reserve, 1, 0)
	end
	trackConn(headerRight:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncHeaderLeftWidth))

	local function getThemeOpacities(light)
		return light and 0.08 or 0.12,
			light and 0.80 or 0.58,
			light and 0.22 or 0.18,
			light and 0.20 or 0.56
	end

	local function updateFilterButtonVisual(hovered)
		local light = isLightTheme()
		local primary = resolvePrimaryColor(light)
		local ink = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F2F3F7")
		local hoverTint = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)

		filterBtn.Text = menu.ShowOnlyActive and "Active" or "All"
		filterBtn.FontFace = Font.new(
			Creator.Font,
			menu.ShowOnlyActive and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium
		)
		if menu.ShowOnlyActive then
			filterBtn.BackgroundColor3 = primary
			filterBtn.BackgroundTransparency = hovered and 0.82 or 0.88
			filterBtn.TextColor3 = primary
			filterBtn.TextTransparency = 0.04
		else
			filterBtn.BackgroundColor3 = hoverTint
			filterBtn.BackgroundTransparency = hovered and (light and 0.92 or 0.90) or 1
			filterBtn.TextColor3 = ink
			filterBtn.TextTransparency = hovered and 0.16 or 0.44
		end
	end

	local function bindIconHover(btn, img)
		trackConn(btn.MouseEnter:Connect(function()
			local light = isLightTheme()
			btn.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
			Tween(btn, 0.1, { BackgroundTransparency = light and 0.92 or 0.90 }):Play()
			Tween(img, 0.1, { ImageTransparency = 0.04 }):Play()
		end))
		trackConn(btn.MouseLeave:Connect(function()
			Tween(btn, 0.12, { BackgroundTransparency = 1 }):Play()
			Tween(img, 0.12, { ImageTransparency = 0.28 }):Play()
		end))
	end

	bindIconHover(collapseBtn, collapseImg)
	bindIconHover(closeBtn, closeImg)

	trackConn(filterBtn.MouseEnter:Connect(function()
		updateFilterButtonVisual(true)
	end))
	trackConn(filterBtn.MouseLeave:Connect(function()
		updateFilterButtonVisual(false)
	end))

	local function applySurfaceTheme(skipRowRefresh)
		if menu.Destroyed then
			return
		end
		local light = isLightTheme()
		local surfaceT, shadowT, rimT, meniscusT = getThemeOpacities(light)
		local ink = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F5F5F7")
		local mutedInk = light and Color3.fromHex("#3A3A40") or Color3.fromHex("#DCDFE8")

		surface.BackgroundColor3 = resolveMacPanelBaseColor(light)
		if menu.Visible then
			surface.BackgroundTransparency = surfaceT
			shadow.ImageTransparency = shadowT
			rimStroke.Transparency = rimT
			topMeniscus.BackgroundTransparency = meniscusT
		end

		if light then
			surfaceFrostGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.55, Color3.fromHex("#EEF1F7")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
			})
			surfaceFrostGrad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.46),
				NumberSequenceKeypoint.new(0.42, 0.90),
				NumberSequenceKeypoint.new(0.85, 0.95),
				NumberSequenceKeypoint.new(1.0, 0.82),
			})
			topMeniscus.BackgroundColor3 = Color3.new(1, 1, 1)
			rimStroke.Color = Color3.new(1, 1, 1)
			rimGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.50, Color3.fromHex("#A8AFBC")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#C8CEDB")),
			})
			rimGrad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.16),
				NumberSequenceKeypoint.new(0.50, 0.60),
				NumberSequenceKeypoint.new(1.0, 0.44),
			})
			headerDivider.BackgroundColor3 = Color3.new(0, 0, 0)
			headerDivider.BackgroundTransparency = 0.90
			listScroll.ScrollBarImageColor3 = Color3.fromHex("#6E6E73")
		else
			surfaceFrostGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.45, Color3.fromHex("#E6ECF8")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
			})
			surfaceFrostGrad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.93),
				NumberSequenceKeypoint.new(0.28, 0.985),
				NumberSequenceKeypoint.new(0.78, 1.0),
				NumberSequenceKeypoint.new(1.0, 0.98),
			})
			topMeniscus.BackgroundColor3 = Color3.new(1, 1, 1)
			rimStroke.Color = Color3.new(1, 1, 1)
			rimGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.50, Color3.fromHex("#9DA3B2")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#D5DBE8")),
			})
			rimGrad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.38),
				NumberSequenceKeypoint.new(0.50, 0.84),
				NumberSequenceKeypoint.new(1.0, 0.66),
			})
			headerDivider.BackgroundColor3 = Color3.new(1, 1, 1)
			headerDivider.BackgroundTransparency = 0.91
			listScroll.ScrollBarImageColor3 = Color3.fromHex("#AEAEB2")
		end

		cmdIconLabel.ImageColor3 = mutedInk
		titleLabel.TextColor3 = ink
		countLabel.TextColor3 = mutedInk
		collapseImg.ImageColor3 = mutedInk
		closeImg.ImageColor3 = mutedInk
		updateFilterButtonVisual(false)

		if not skipRowRefresh then
			menu:Refresh(true)
		end
	end

	local function clearListRows()
		for _, child in ipairs(listScroll:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function createRow(opts, light, primary)
		local isActive = opts.Active == true
		local isPicking = opts.Picking == true
		local isUnbound = not isPicking and (opts.KeyText == nil or opts.KeyText == "" or opts.KeyText == "None")

		local ink = light and Color3.fromHex("#141416") or Color3.fromHex("#F5F5F7")
		local hoverColor = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		local hoverAlpha = light and 0.93 or 0.92

		local row = New("Frame", {
			Name = "KeybindRow",
			Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
			BackgroundColor3 = hoverColor,
			BackgroundTransparency = 1,
			LayoutOrder = opts.Order or 1,
			Parent = listScroll,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, 6),
			}),
			New("UIPadding", {
				PaddingLeft = UDim.new(0, 6),
				PaddingRight = UDim.new(0, 4),
			}),
		})

		row.MouseEnter:Connect(function()
			Tween(row, 0.09, { BackgroundTransparency = hoverAlpha }):Play()
		end)
		row.MouseLeave:Connect(function()
			Tween(row, 0.12, { BackgroundTransparency = 1 }):Play()
		end)

		New("Frame", {
			Name = "Dot",
			Size = UDim2.fromOffset(4, 4),
			Position = UDim2.new(0, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = isActive and ACTIVE_DOT_COLOR or IDLE_DOT_COLOR,
			BackgroundTransparency = isActive and 0 or 0.68,
			Parent = row,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(1, 0),
			}),
		})

		local rightControls = New("Frame", {
			Name = "Right",
			AutomaticSize = "X",
			Size = UDim2.new(0, 0, 1, 0),
			Position = UDim2.new(1, 0, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundTransparency = 1,
			Parent = row,
		}, {
			New("UIListLayout", {
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				HorizontalAlignment = "Right",
				SortOrder = "LayoutOrder",
				Padding = UDim.new(0, 4),
			}),
		})

		local titleBtn = New("TextButton", {
			Name = "TitleBtn",
			Size = UDim2.new(1, -(opts.ModeText and 66 or 38), 1, 0),
			Position = UDim2.new(0, 10, 0, 0),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = tostring(opts.Title or "Keybind"),
			TextSize = 11.5,
			TextXAlignment = "Left",
			TextTruncate = "AtEnd",
			TextColor3 = ink,
			TextTransparency = isActive and 0.02 or 0.44,
			FontFace = Font.new(Creator.Font, isActive and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium),
			Parent = row,
		})

		local function syncTitleWidth()
			local rightW = rightControls.AbsoluteSize.X
			if rightW > 0 then
				titleBtn.Size = UDim2.new(1, -(rightW + 15), 1, 0)
			end
		end
		rightControls:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncTitleWidth)

		if opts.OnToggle then
			titleBtn.MouseButton1Click:Connect(function()
				opts.OnToggle()
			end)
		end

		if opts.ModeText then
			local modeRestTextT = isActive and 0.34 or 0.60
			local modeBtn = New("TextButton", {
				Name = "ModePill",
				AutomaticSize = "X",
				Size = UDim2.fromOffset(0, 17),
				BackgroundColor3 = hoverColor,
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Text = opts.ModeText,
				TextSize = 9.5,
				TextColor3 = ink,
				TextTransparency = modeRestTextT,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
				LayoutOrder = 1,
				Parent = rightControls,
			}, {
				New("UICorner", {
					CornerRadius = UDim.new(0, 4),
				}),
				New("UIPadding", {
					PaddingLeft = UDim.new(0, 3),
					PaddingRight = UDim.new(0, 3),
				}),
			})
			if opts.OnCycleMode then
				modeBtn.MouseEnter:Connect(function()
					Tween(modeBtn, 0.09, {
						BackgroundTransparency = light and 0.91 or 0.89,
						TextTransparency = 0.08,
					}):Play()
				end)
				modeBtn.MouseLeave:Connect(function()
					Tween(modeBtn, 0.12, {
						BackgroundTransparency = 1,
						TextTransparency = modeRestTextT,
					}):Play()
				end)
				modeBtn.MouseButton1Click:Connect(function()
					opts.OnCycleMode()
				end)
			end
		end

		local keyText = isPicking and "..." or (isUnbound and "—" or FormatShortKey(opts.KeyText))
		local keyBgColor = isPicking and primary or Color3.new(1, 1, 1)
		local keyRestBgT = isPicking and 0.08 or (light and 0.08 or 0.90)
		local keyHoverBgT = isPicking and 0.04 or (light and 0.0 or 0.84)
		local keyBorderColor = isPicking and primary or (light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1))
		local keyBorderT = isPicking and 0.15 or (light and 0.84 or (isUnbound and 0.87 or 0.80))
		local keyTextColor = isPicking and Color3.new(1, 1, 1) or ink
		local keyTextT = isPicking and 0 or (isUnbound and 0.52 or (isActive and 0.04 or 0.22))

		local keyBtn = New("TextButton", {
			Name = "KeyPill",
			AutomaticSize = "X",
			Size = UDim2.fromOffset(0, 17),
			BackgroundColor3 = keyBgColor,
			BackgroundTransparency = keyRestBgT,
			AutoButtonColor = false,
			Text = keyText,
			TextSize = 10.5,
			TextColor3 = keyTextColor,
			TextTransparency = keyTextT,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			LayoutOrder = 2,
			Parent = rightControls,
		}, {
			New("UISizeConstraint", {
				MinSize = Vector2.new(20, 17),
			}),
			New("UICorner", {
				CornerRadius = UDim.new(0, 5),
			}),
			New("UIStroke", {
				Color = keyBorderColor,
				Transparency = keyBorderT,
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
			New("UIPadding", {
				PaddingLeft = UDim.new(0, 5),
				PaddingRight = UDim.new(0, 5),
			}),
		})

		if opts.OnRebind then
			keyBtn.MouseEnter:Connect(function()
				Tween(keyBtn, 0.09, { BackgroundTransparency = keyHoverBgT }):Play()
			end)
			keyBtn.MouseLeave:Connect(function()
				Tween(keyBtn, 0.12, { BackgroundTransparency = keyRestBgT }):Play()
			end)
			keyBtn.MouseButton1Click:Connect(function()
				opts.OnRebind()
			end)
		end

		if opts.CanClear and opts.OnClear then
			keyBtn.MouseButton2Click:Connect(function()
				opts.OnClear()
			end)
		end

		return row
	end

	local lastTargetHeight = nil
	local visToken = 0
	local collapseToken = 0

	local function notifyNavUtilityState()
		if Window and Window.NavBar and Window.NavBar.RefreshUtilityState then
			pcall(function()
				Window.NavBar:RefreshUtilityState()
			end)
		end
	end

	function menu:Refresh(instantHeight)
		if menu.Destroyed then
			return
		end
		clearListRows()

		local light = isLightTheme()
		local primary = resolvePrimaryColor(light)
		local totalCount = 0
		local activeCount = 0
		local rowCount = 0
		local order = 0

		if menu.ShowToggleKey and Window and Window.ToggleKey then
			local toggleKeyName = typeof(Window.ToggleKey) == "EnumItem" and Window.ToggleKey.Name
				or tostring(Window.ToggleKey)
			if toggleKeyName ~= "" and toggleKeyName ~= "None" then
				order = order + 1
				rowCount = rowCount + 1
				createRow({
					Order = order,
					Title = "Menu Toggle",
					KeyText = toggleKeyName,
					ModeText = "UI",
					Active = not Window.Closed,
					OnToggle = function()
						if Window.Toggle then
							Window:Toggle()
						end
					end,
				}, light, primary)
			end
		end

		local list = (Window and Window.Keybinds) or {}
		for _, kb in ipairs(list) do
			if kb and kb.ShowInMenu ~= false then
				totalCount = totalCount + 1
				local kbActive = kb.GetState and kb:GetState() or kb.Active == true
				if kbActive then
					activeCount = activeCount + 1
				end

				local include = (not menu.ShowOnlyActive) or kbActive or kb.Picking
				if include then
					order = order + 1
					rowCount = rowCount + 1
					createRow({
						Order = order,
						Title = kb.Title or "Keybind",
						KeyText = kb.Value or "None",
						ModeText = MODE_SHORT[kb.Mode] or "TGL",
						Active = kbActive,
						Picking = kb.Picking,
						CanClear = kb.AllowNone ~= false and kb.Value ~= "None" and kb.CanChange ~= false,
						OnToggle = function()
							if kb.SetState and not kb.Locked then
								kb:SetState(not kbActive, true)
							end
						end,
						OnCycleMode = kb.AllowModeChange ~= false and function()
							if kb.CycleMode and not kb.Locked then
								kb:CycleMode()
							end
						end or nil,
						OnRebind = kb.CanChange ~= false and function()
							if kb.StartPicking and not kb.Locked then
								kb:StartPicking()
							end
						end or nil,
						OnClear = function()
							if kb.Clear and not kb.Locked then
								kb:Clear()
							end
						end,
					}, light, primary)
				end
			end
		end

		if rowCount == 0 then
			New("TextLabel", {
				Name = "EmptyHint",
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundTransparency = 1,
				Text = menu.ShowOnlyActive and "No active binds" or "No keybinds",
				TextSize = 11,
				TextColor3 = light and Color3.fromHex("#3A3A40") or Color3.fromHex("#D4D6DC"),
				TextTransparency = 0.50,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				Parent = listScroll,
			})
			rowCount = 1
		end

		countLabel.Text = tostring(activeCount) .. "/" .. tostring(totalCount)
		updateFilterButtonVisual(false)

		local contentH = (rowCount * ROW_HEIGHT) + math.max(rowCount - 1, 0) * ROW_GAP + LIST_PAD_TOP + LIST_PAD_BOTTOM
		local listHeight = math.min(contentH, MAX_LIST_HEIGHT)
		listScroll.Size = UDim2.new(1, 0, 0, listHeight)

		local targetHeight = menu.Collapsed and HEADER_HEIGHT or (HEADER_HEIGHT + 1 + listHeight)
		if lastTargetHeight == nil or instantHeight then
			root.Size = UDim2.fromOffset(menu.Width, targetHeight)
		elseif targetHeight ~= lastTargetHeight then
			Tween(
				root,
				0.18,
				{ Size = UDim2.fromOffset(menu.Width, targetHeight) },
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			):Play()
		end
		lastTargetHeight = targetHeight
	end

	function menu:SetCollapsed(collapsed)
		menu.Collapsed = collapsed and true or false
		collapseToken = collapseToken + 1
		local myToken = collapseToken

		Tween(
			collapseImg,
			0.18,
			{ Rotation = menu.Collapsed and 180 or 0 },
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.Out
		):Play()

		if menu.Collapsed then
			headerDivider.Visible = false
			menu:Refresh()
			task.delay(0.18, function()
				if collapseToken == myToken and menu.Collapsed and not menu.Destroyed then
					listScroll.Visible = false
				end
			end)
		else
			headerDivider.Visible = true
			listScroll.Visible = true
			menu:Refresh()
		end
	end

	function menu:SetShowOnlyActive(onlyActive)
		menu.ShowOnlyActive = onlyActive and true or false
		menu:Refresh()
	end

	function menu:SetVisible(visible)
		if menu.Destroyed then
			return
		end
		local nextVisible = visible and true or false
		local wasVisible = menu.Visible
		menu.Visible = nextVisible
		visToken = visToken + 1
		local myToken = visToken

		local light = isLightTheme()
		local surfaceT, shadowT, rimT, meniscusT = getThemeOpacities(light)

		if nextVisible then
			if not wasVisible or not root.Visible then
				cardScale.Scale = 0.94
				surface.BackgroundTransparency = 0.42
				surfaceFrost.BackgroundTransparency = 1
				shadow.ImageTransparency = 1
				rimStroke.Transparency = 1
				topMeniscus.BackgroundTransparency = 1
			end
			root.Visible = true
			menu:Refresh(true)
			Tween(cardScale, 0.20, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(surface, 0.16, { BackgroundTransparency = surfaceT }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(surfaceFrost, 0.16, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(shadow, 0.18, { ImageTransparency = shadowT }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(rimStroke, 0.16, { Transparency = rimT }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(topMeniscus, 0.16, { BackgroundTransparency = meniscusT }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		else
			Tween(cardScale, 0.14, { Scale = 0.95 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(surface, 0.13, { BackgroundTransparency = 0.55 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(surfaceFrost, 0.12, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(shadow, 0.12, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(rimStroke, 0.12, { Transparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(topMeniscus, 0.12, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			task.delay(0.14, function()
				if visToken == myToken and not menu.Visible and not menu.Destroyed then
					root.Visible = false
				end
			end)
		end

		notifyNavUtilityState()
	end

	function menu:Show()
		menu:SetVisible(true)
	end
	function menu:Open()
		menu:SetVisible(true)
	end
	function menu:Hide()
		menu:SetVisible(false)
	end
	function menu:Close()
		menu:SetVisible(false)
	end
	function menu:Toggle()
		menu:SetVisible(not menu.Visible)
		return menu.Visible
	end

	function menu:SetPosition(pos)
		if typeof(pos) == "UDim2" then
			menu.Position = pos
			root.Position = pos
		end
	end

	function menu:Destroy()
		if menu.Destroyed then
			return
		end
		menu.Destroyed = true
		for i = #menuConns, 1, -1 do
			local conn = menuConns[i]
			pcall(function()
				if type(conn) == "function" then
					conn()
				elseif conn and conn.Disconnect then
					conn:Disconnect()
				end
			end)
		end
		table.clear(menuConns)
		if dragModule and dragModule.Destroy then
			dragModule:Destroy()
		end
		if root and root.Parent then
			root:Destroy()
		end
	end

	trackConn(filterBtn.MouseButton1Click:Connect(function()
		menu:SetShowOnlyActive(not menu.ShowOnlyActive)
	end))
	trackConn(collapseBtn.MouseButton1Click:Connect(function()
		menu:SetCollapsed(not menu.Collapsed)
	end))
	trackConn(closeBtn.MouseButton1Click:Connect(function()
		menu:Hide()
	end))

	if Creator.OnThemeChange then
		trackConn(Creator:OnThemeChange(function()
			applySurfaceTheme(false)
		end))
	end

	applySurfaceTheme(true)
	menu:Refresh(true)
	return menu
end

return KeybindMenu
