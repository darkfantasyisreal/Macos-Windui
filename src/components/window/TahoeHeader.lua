local TahoeHeader = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local function isLightTheme()
	if Creator.IsThemeDark then
		return not Creator.IsThemeDark(Creator.Theme)
	end
	local name = string.lower(tostring(Creator.Theme or ""))
	return string.find(name, "light", 1, true) ~= nil
end

function TahoeHeader.New(Window, WindUI)
	local parentRoot = Window.UIElements and Window.UIElements.Main and Window.UIElements.Main.Main
	local initialVisible = Window.LayoutMode ~= "NewForm"
	local initialWin11 = Window.IsWindows11 == true

	local initialW = 0
	if initialVisible and not Window.SidebarCollapsed then
		initialW = Window.SidebarMode == "IconOnly" and (Window.SidebarIconWidth or 76) or (Window.SideBarWidth or 212)
	end

	local Header = {
		Style = initialWin11 and "Windows11" or "MacOS",
		Compact = false,
		Destroyed = false,
		ActiveTabIndex = nil,
		Collapsed = (initialW == 0),
		SidebarWidth = initialW,
		WelcomeMode = (Window._WelcomeTopbarHidden == true),
	}

	local lastControlClickAt = 0
	local function markControlClick()
		lastControlClickAt = tick()
	end

	local function bindDoubleClickFullscreen(frame)
		local lastTapTime = 0
		local lastTapPos = nil
		Creator.AddSignal(frame.InputBegan, function(input)
			if Header.Destroyed or not frame.Visible then
				return
			end
			if
				input.UserInputType ~= Enum.UserInputType.MouseButton1
				and input.UserInputType ~= Enum.UserInputType.Touch
			then
				return
			end
			local now = tick()
			if now - lastControlClickAt < 0.08 then
				lastTapTime = 0
				lastTapPos = nil
				return
			end
			local pos = input.Position
			if lastTapTime > 0 and (now - lastTapTime) <= 0.34 and lastTapPos and pos then
				local dx = math.abs(pos.X - lastTapPos.X)
				local dy = math.abs(pos.Y - lastTapPos.Y)
				if dx <= 10 and dy <= 10 then
					lastTapTime = 0
					lastTapPos = nil
					if Window.ToggleFullscreen then
						Window:ToggleFullscreen()
					end
					return
				end
			end
			lastTapTime = now
			lastTapPos = pos
		end)
	end

	-- 1. Unified Sidebar Container:
	--    MacOS: Floating Liquid Glass Inset Card (CornerRadius = 14, 135° Fresnel rim, dome sheen, ambient shadow)
	--    Windows11: Integrated Flush WinUI 3 NavigationView Pane (CornerRadius = 0, Mica fill, 1px right separator)
	local SidebarCorner = New("UICorner", {
		Name = "SidebarCorner",
		CornerRadius = UDim.new(0, initialWin11 and 0 or 14),
	})

	local SidebarStrokeGradient = New("UIGradient", {
		Name = "SidebarStrokeGradient",
		Rotation = 135,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.28, 0.56),
			NumberSequenceKeypoint.new(0.5, 0.72),
			NumberSequenceKeypoint.new(0.75, 0.48),
			NumberSequenceKeypoint.new(1, 0.16),
		}),
	})

	local SidebarStroke = New("UIStroke", {
		Name = "SidebarStroke",
		Thickness = 1.15,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.fromHex("#FFFFFF"),
		Transparency = initialWin11 and 1 or 0.76,
	}, {
		SidebarStrokeGradient,
	})

	local SidebarShadow = parentRoot and Creator.NewShadow({
		Name = "TahoeSidebarShadow",
		Size = UDim2.new(0, math.max(0, initialW - 10) + 24, 1, 8),
		Position = UDim2.fromOffset(-4, -1),
		AnchorPoint = Vector2.new(0, 0),
		ZIndex = 1,
		LightTransparency = 0.80,
		DarkTransparency = 0.54,
		Visible = initialVisible and (not initialWin11) and initialW > 0,
		Parent = parentRoot,
	}) or nil
	Header.SidebarShadow = SidebarShadow

	local SidebarCardGradient = New("UIGradient", {
		Name = "SidebarCardGradient",
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.55, Color3.fromHex("#F4F6FA")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#E6E9F2")),
		}),
	})

	local SidebarDomeSheenCorner = New("UICorner", {
		CornerRadius = UDim.new(0, initialWin11 and 0 or 14),
	})

	local SidebarDomeSheen = New("Frame", {
		Name = "SidebarDomeSheen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = not initialWin11,
		ZIndex = 1,
	}, {
		SidebarDomeSheenCorner,
		New("UIGradient", {
			Name = "DomeSheenGradient",
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.90),
				NumberSequenceKeypoint.new(0.24, 0.97),
				NumberSequenceKeypoint.new(0.6, 1),
				NumberSequenceKeypoint.new(1, 0.96),
			}),
		}),
	})

	local Win11RightDivider = New("Frame", {
		Name = "Win11RightDivider",
		Size = UDim2.new(0, 1, 1, 0),
		Position = UDim2.new(1, -1, 0, 0),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		Visible = initialWin11,
		ZIndex = 5,
	})

	local initCardW = initialWin11 and initialW or math.max(0, initialW - 10)
	local initCardSize = initialWin11 and UDim2.new(0, initCardW, 1, -44) or UDim2.new(0, initCardW, 1, -16)
	local initCardPos = initialWin11 and UDim2.fromOffset(0, 44) or UDim2.fromOffset(8, 8)

	local SidebarCard = New("Frame", {
		Name = "TahoeSidebarCard",
		Size = initCardSize,
		Position = initCardPos,
		BackgroundColor3 = Color3.fromHex("#1F2128"),
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = initialVisible and initialW > 0,
		ZIndex = 2,
		Parent = parentRoot,
	}, {
		SidebarCorner,
		SidebarStroke,
		SidebarCardGradient,
		SidebarDomeSheen,
		Win11RightDivider,
	})
	Header.SidebarCard = SidebarCard

	-- MacOS Sidebar top bar: Y = 8..44 (center at Y = 26px from Window top, aligned 1:1 with TahoeHeader!)
	local SidebarDragBar = New("Frame", {
		Name = "TahoeSidebarDragBar",
		Size = UDim2.new(1, 0, 0, 36),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		Visible = not initialWin11,
		ZIndex = 6,
		Parent = SidebarCard,
	})
	Header.SidebarDragBar = SidebarDragBar
	bindDoubleClickFullscreen(SidebarDragBar)

	-- Refined macOS Glossy Traffic Lights with cluster-hover glyph reveal (× / – / +) + tactile press scale
	local trafficDotClusters = {}
	local function createTrafficDots(parent, name, layoutOrder)
		local group = New("Frame", {
			Name = name,
			Size = UDim2.fromOffset(48, 18),
			BackgroundTransparency = 1,
			LayoutOrder = layoutOrder or 1,
			Parent = parent,
		})
		local list = New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
			Padding = UDim.new(0, 6),
			SortOrder = "LayoutOrder",
			Parent = group,
		})

		local dots = {}
		local glyphBars = {}
		local fullVertBar = nil
		local hoverDepth = 0

		local function setClusterGlyphsVisible(show)
			local targetT = show and 0.18 or 1
			for _, bar in ipairs(glyphBars) do
				Tween(bar, 0.11, { BackgroundTransparency = targetT }):Play()
			end
		end

		local specs = {
			{
				Name = "CloseDot",
				Color = "#FF5F57",
				Ink = "#4D0000",
				Kind = "Close",
				Order = 1,
				OnClick = function()
					if Window._RequestDestroy then
						Window:_RequestDestroy()
					elseif Window.Close then
						Window:Close()
					end
				end,
			},
			{
				Name = "MinDot",
				Color = "#FEBC2E",
				Ink = "#6B4200",
				Kind = "Min",
				Order = 2,
				OnClick = function()
					if Window.Close then
						Window:Close()
					end
				end,
			},
			{
				Name = "FullDot",
				Color = "#28C840",
				Ink = "#004D0A",
				Kind = "Full",
				Order = 3,
				OnClick = function()
					if Window.ToggleFullscreen then
						Window:ToggleFullscreen()
					end
				end,
			},
		}

		for _, spec in ipairs(specs) do
			local dotScale = New("UIScale", { Scale = 1 })
			local inkCol = Color3.fromHex(spec.Ink)
			local glyphHolder = New("Frame", {
				Name = "Glyph",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 3,
			})
			local function addGlyphBar(bName, w, h, rot)
				local bar = New("Frame", {
					Name = bName,
					Size = UDim2.fromOffset(w, h),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Rotation = rot or 0,
					BackgroundColor3 = inkCol,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ZIndex = 3,
					Parent = glyphHolder,
				})
				table.insert(glyphBars, bar)
				return bar
			end
			if spec.Kind == "Close" then
				addGlyphBar("BarA", 6, 1.3, 45)
				addGlyphBar("BarB", 6, 1.3, -45)
			elseif spec.Kind == "Min" then
				addGlyphBar("BarMin", 6, 1.3, 0)
			else
				addGlyphBar("BarHoriz", 6, 1.3, 0)
				fullVertBar = addGlyphBar("BarVert", 1.3, 6, 0)
			end
			local dotStroke = New("UIStroke", {
				Thickness = 0.75,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Color3.fromHex("#000000"),
				Transparency = 0.78,
			})
			local dot = New("TextButton", {
				Name = spec.Name,
				Size = UDim2.fromOffset(12, 12),
				BackgroundColor3 = Color3.fromHex(spec.Color),
				BorderSizePixel = 0,
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = spec.Order,
				ZIndex = 2,
				Parent = group,
			}, {
				dotScale,
				New("UICorner", { CornerRadius = UDim.new(1, 0) }),
				dotStroke,
				New("UIGradient", {
					Rotation = 90,
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(232, 232, 232)),
					}),
				}),
				glyphHolder,
			})

			Creator.AddSignal(dot.MouseEnter, function()
				hoverDepth = hoverDepth + 1
				setClusterGlyphsVisible(true)
			end)
			Creator.AddSignal(dot.MouseLeave, function()
				hoverDepth = math.max(0, hoverDepth - 1)
				if hoverDepth == 0 then
					setClusterGlyphsVisible(false)
				end
				Tween(dotScale, 0.12, { Scale = 1 }):Play()
			end)
			Creator.AddSignal(dot.MouseButton1Down, function()
				markControlClick()
				Tween(dotScale, 0.08, { Scale = 0.86 }):Play()
			end)
			Creator.AddSignal(dot.InputEnded, function()
				Tween(dotScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
			end)
			Creator.AddSignal(dot.MouseButton1Click, function()
				markControlClick()
				spec.OnClick()
			end)

			table.insert(dots, dot)
		end

		Creator.AddSignal(group.MouseEnter, function()
			setClusterGlyphsVisible(true)
		end)
		Creator.AddSignal(group.MouseLeave, function()
			hoverDepth = 0
			setClusterGlyphsVisible(false)
		end)

		table.insert(trafficDotClusters, { Group = group, Dots = dots, FullVertBar = fullVertBar })
		return group, list, dots, glyphBars
	end

	local SidebarDots, SidebarDotsList, sidebarDotBtns = createTrafficDots(SidebarDragBar, "TrafficLights", 1)
	SidebarDots.Position = UDim2.new(0, 12, 0.5, 0)
	SidebarDots.AnchorPoint = Vector2.new(0, 0.5)

	local function onSidebarToggleClick()
		markControlClick()
		if Window.SidebarCollapsed then
			Window:SetSidebarCollapsed(false)
		elseif Window.Topbar and Window.Topbar.SidebarToggleAction == "Collapse" then
			Window:ToggleSidebar()
		else
			Window:ToggleSidebarMode()
		end
	end

	local function createCollapseBtn(parent, name, layoutOrder, iconName, sizeW, sizeH)
		local icData = Creator.Icon(iconName or "panel-left") or Creator.Icon("sidebar") or Creator.Icon("menu")
		local btnScale = New("UIScale", { Scale = 1 })
		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(sizeW or 26, sizeH or 26),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = layoutOrder or 2,
			ThemeTag = { BackgroundColor3 = "Text" },
			Parent = parent,
		}, {
			btnScale,
			New("UICorner", { CornerRadius = UDim.new(0, 6) }),
			New("ImageLabel", {
				Name = "Icon",
				Size = UDim2.fromOffset(14, 14),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = icData and icData[1] or "",
				ImageRectOffset = icData and icData[2] and icData[2].ImageRectPosition or Vector2.zero,
				ImageRectSize = icData and icData[2] and icData[2].ImageRectSize or Vector2.zero,
				ImageTransparency = 0.20,
				ThemeTag = { ImageColor3 = "Text" },
			}),
		})
		Creator.AddSignal(btn.MouseEnter, function()
			Tween(btn, 0.12, { BackgroundTransparency = 0.91 }):Play()
		end)
		Creator.AddSignal(btn.MouseLeave, function()
			Tween(btn, 0.12, { BackgroundTransparency = 1 }):Play()
			Tween(btnScale, 0.12, { Scale = 1 }):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Down, function()
			markControlClick()
			Tween(btnScale, 0.08, { Scale = 0.90 }):Play()
		end)
		Creator.AddSignal(btn.InputEnded, function()
			Tween(btnScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Click, onSidebarToggleClick)
		Creator.AddSignal(btn.MouseButton2Click, function()
			markControlClick()
			if Window.ToggleSidebar then
				Window:ToggleSidebar()
			end
		end)
		return btn
	end

	local SidebarCollapseBtn = createCollapseBtn(SidebarDragBar, "SidebarCollapseBtn", 2, "panel-left", 24, 24)
	SidebarCollapseBtn.Position = UDim2.new(1, -10, 0.5, 0)
	SidebarCollapseBtn.AnchorPoint = Vector2.new(1, 0.5)

	-- 2. Content Topbar / Windows 11 Full-Width Mica Titlebar
	local initRootWOffset = initialWin11 and 0 or -initialW
	local initRootX = initialWin11 and 0 or initialW
	local initRootH = initialWin11 and 44 or 48

	local Root = New("Frame", {
		Name = "TahoeHeader",
		Size = UDim2.new(1, initRootWOffset, 0, initRootH),
		Position = UDim2.new(0, initRootX, 0, 0),
		BackgroundColor3 = Color3.fromHex("#202020"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = initialVisible,
		Active = initialVisible,
		ZIndex = 12,
		Parent = parentRoot,
	})
	Header.Root = Root
	bindDoubleClickFullscreen(Root)

	local HeaderPad = New("UIPadding", {
		PaddingLeft = UDim.new(0, initialWin11 and 8 or 14),
		PaddingRight = UDim.new(0, initialWin11 and 6 or 14),
		PaddingTop = UDim.new(0, initialWin11 and 0 or 4),
		PaddingBottom = UDim.new(0, 0),
		Parent = Root,
	})

	local ContentDivider = New("Frame", {
		Name = "ContentDivider",
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0.93,
		BorderSizePixel = 0,
		Visible = not Header.WelcomeMode,
		ZIndex = 2,
		Parent = Root,
	})

	local LeftGroup = New("Frame", {
		Name = "LeftGroup",
		Size = UDim2.new(1, initialWin11 and -232 or -142, 1, 0),
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Parent = Root,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 8),
			SortOrder = "LayoutOrder",
		}),
	})

	local ContentDots = createTrafficDots(LeftGroup, "TrafficLights", 1)
	ContentDots.Visible = (not initialWin11) and Header.Collapsed

	local ContentToggleBtn = createCollapseBtn(LeftGroup, "ContentSidebarToggle", 2, "panel-left", 26, 26)
	ContentToggleBtn.Visible = (not initialWin11) and (Header.Collapsed or (initialW > 0 and initialW < 120))

	-- Windows 11 Left Hamburger Toggle (36×32 Fluent NavigationView toggle)
	local Win11HamburgerBtn = createCollapseBtn(LeftGroup, "Win11HamburgerToggle", 2, "menu", 34, 30)
	Win11HamburgerBtn.Visible = initialWin11

	-- Windows 11 Accent App Badge (tiny crisp Fluent titlebar emblem)
	local Win11AppBadge = New("Frame", {
		Name = "Win11AppBadge",
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromHex("#60CDFF"),
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Visible = initialWin11 and not Header.WelcomeMode,
		LayoutOrder = 3,
		Parent = LeftGroup,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 4) }),
		New("UIGradient", {
			Rotation = 135,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(1, Color3.fromHex("#B8E6FF")),
			}),
		}),
	})

	local Win11WindowTitle = New("TextLabel", {
		Name = "Win11WindowTitle",
		Size = UDim2.new(0, 0, 0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = tostring(Window.Title or "WindUI"),
		TextSize = 12,
		TextTransparency = 0.42,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		Visible = initialWin11 and not Header.WelcomeMode,
		LayoutOrder = 4,
		ThemeTag = { TextColor3 = "Text" },
		Parent = LeftGroup,
	}, {
		New("UISizeConstraint", { MaxSize = Vector2.new(120, 22) }),
	})

	local Win11TitleSep = New("TextLabel", {
		Name = "Win11TitleSep",
		Size = UDim2.fromOffset(8, 22),
		BackgroundTransparency = 1,
		Text = "/",
		TextSize = 11,
		TextTransparency = 0.65,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
		Visible = initialWin11 and not Header.WelcomeMode,
		LayoutOrder = 5,
		ThemeTag = { TextColor3 = "Text" },
		Parent = LeftGroup,
	})

	local PageTitle = New("TextLabel", {
		Name = "TahoePageTitle",
		Size = UDim2.new(0, 0, 0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = tostring(Window.Title or "WindUI"),
		TextSize = initialWin11 and 13 or 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		Visible = not Header.WelcomeMode,
		LayoutOrder = 6,
		ThemeTag = { TextColor3 = "Text" },
		Parent = LeftGroup,
	}, {
		New("UISizeConstraint", { MaxSize = Vector2.new(260, 24) }),
	})
	Header.PageTitle = PageTitle

	local RightGroupLayout = New("UIListLayout", {
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		Padding = UDim.new(0, initialWin11 and 4 or 6),
		SortOrder = "LayoutOrder",
	})

	local RightGroup = New("Frame", {
		Name = "RightGroup",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Visible = not Header.WelcomeMode,
		Parent = Root,
	}, {
		RightGroupLayout,
	})

	-- Refined Liquid Glass Circular Toolbar Buttons (MacOS) -> Morph smoothly into Fluent Icon Buttons (Windows 11)
	local actionButtons = {}
	local function makeActionBtn(name, sfIcon, fallbackIcon, order, onClick)
		local icData = Creator.Icon(sfIcon) or Creator.Icon(fallbackIcon)
		local btnScale = New("UIScale", { Scale = 1 })
		local corner = New("UICorner", { CornerRadius = UDim.new(0, initialWin11 and 5 or 99) })
		local strokeGrad = New("UIGradient", {
			Rotation = 135,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(0.48, 0.66),
				NumberSequenceKeypoint.new(1, 0.22),
			}),
		})
		local stroke = New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Color3.fromHex("#FFFFFF"),
			Transparency = initialWin11 and 1 or 0.78,
		}, {
			strokeGrad,
		})
		local sheenGrad = New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(1, Color3.fromHex("#DDE2EE")),
			}),
		})
		local iconImg = New("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(13, 13),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = icData and icData[1] or "",
			ImageRectOffset = icData and icData[2] and icData[2].ImageRectPosition or Vector2.zero,
			ImageRectSize = icData and icData[2] and icData[2].ImageRectSize or Vector2.zero,
			ImageTransparency = 0.14,
			ThemeTag = { ImageColor3 = "Text" },
		})

		local btn = New("TextButton", {
			Name = name,
			Size = initialWin11 and UDim2.fromOffset(32, 28) or UDim2.fromOffset(28, 28),
			BackgroundColor3 = Color3.fromHex("#282A33"),
			BackgroundTransparency = initialWin11 and 1 or 0.16,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = order,
			Parent = RightGroup,
		}, {
			btnScale,
			corner,
			stroke,
			sheenGrad,
			iconImg,
		})

		local entry = {
			Name = name,
			Btn = btn,
			Corner = corner,
			Stroke = stroke,
			Sheen = sheenGrad,
			Icon = iconImg,
			Scale = btnScale,
			Hovered = false,
		}

		local function applyBtnVisual(hovered, dur)
			local l = isLightTheme()
			local win11 = Header.Style == "Windows11"
			local t = dur or 0.12
			if win11 then
				local bgCol = l and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
				local bgT = hovered and (l and 0.94 or 0.92) or 1
				btn.BackgroundColor3 = bgCol
				stroke.Transparency = 1
				if t > 0 then
					Tween(btn, t, { BackgroundTransparency = bgT }):Play()
				else
					btn.BackgroundTransparency = bgT
				end
			else
				local bgCol = l and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2A2C36")
				local bgT = hovered and (l and 0.02 or 0.06) or (l and 0.12 or 0.22)
				local stCol = l and Color3.fromHex("#C8CFD9") or Color3.fromHex("#FFFFFF")
				local stT = hovered and (l and 0.14 or 0.56) or (l and 0.30 or 0.74)
				btn.BackgroundColor3 = bgCol
				stroke.Color = stCol
				if t > 0 then
					Tween(btn, t, { BackgroundTransparency = bgT }):Play()
					Tween(stroke, t, { Transparency = stT }):Play()
				else
					btn.BackgroundTransparency = bgT
					stroke.Transparency = stT
				end
			end
		end
		entry.ApplyVisual = applyBtnVisual

		Creator.AddSignal(btn.MouseEnter, function()
			entry.Hovered = true
			applyBtnVisual(true, 0.11)
		end)
		Creator.AddSignal(btn.MouseLeave, function()
			entry.Hovered = false
			applyBtnVisual(false, 0.12)
			Tween(btnScale, 0.12, { Scale = 1 }):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Down, function()
			markControlClick()
			Tween(btnScale, 0.08, { Scale = 0.88 }):Play()
		end)
		Creator.AddSignal(btn.InputEnded, function()
			Tween(btnScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		end)
		if onClick then
			Creator.AddSignal(btn.MouseButton1Click, function()
				markControlClick()
				onClick()
			end)
		end

		table.insert(actionButtons, entry)
		return btn, entry
	end

	local SearchActionBtn = makeActionBtn("SearchAction", "sfsymbols:magnifyingglass", "search", 1, function()
		if Window.OpenSearch then
			Window:OpenSearch()
		end
	end)

	local KeybindsActionBtn = makeActionBtn("KeybindsAction", "sfsymbols:command", "keyboard", 2, function()
		if Window.ToggleKeybindMenu then
			Window:ToggleKeybindMenu()
		end
	end)
	KeybindsActionBtn.Visible = (typeof(Window.ToggleKeybindMenu) == "function")

	local SettingsActionBtn = makeActionBtn("SettingsAction", "sfsymbols:gearshape", "settings", 3, function()
		if Window.TabModule and Window.TabModule.Tabs then
			for _, tab in pairs(Window.TabModule.Tabs) do
				if tab and tab._IsSettingsTab and Window.SelectTab then
					Window:SelectTab(tab.Index)
					return
				end
			end
		end
	end)
	SettingsActionBtn.Visible = false

	local HideActionBtn = makeActionBtn("HideAction", "sfsymbols:minus", "minus", 4, function()
		if Window.Close then
			Window:Close()
		end
	end)
	HideActionBtn.Visible = not initialWin11

	-- 3. Authentic Windows 11 Caption Controls (38×32: ─ Minimize, □/❐ Maximize/Restore, ✕ Close with #C42B1C crimson hover!)
	local Win11CaptionDivider = New("Frame", {
		Name = "Win11CaptionDivider",
		Size = UDim2.fromOffset(1, 16),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		Visible = initialWin11,
		LayoutOrder = 10,
		Parent = RightGroup,
	})

	local Win11CaptionCluster = New("Frame", {
		Name = "Win11CaptionCluster",
		Size = UDim2.fromOffset(118, 32),
		BackgroundTransparency = 1,
		Visible = initialWin11,
		LayoutOrder = 11,
		Parent = RightGroup,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 2),
			SortOrder = "LayoutOrder",
		}),
	})
	Header.Win11CaptionCluster = Win11CaptionCluster

	local win11CaptionGlyphParts = {}
	local win11CloseGlyphParts = {}
	local win11CloseHovered = false

	local function getWin11GlyphColor()
		return isLightTheme() and Color3.fromHex("#1A1A1A") or Color3.fromHex("#F3F3F3")
	end

	local function makeWin11CaptionBtn(name, order, isClose, onClick)
		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(38, 32),
			BackgroundColor3 = isClose and Color3.fromHex("#C42B1C") or Color3.fromHex("#FFFFFF"),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = order,
			Parent = Win11CaptionCluster,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 5) }),
		})

		Creator.AddSignal(btn.MouseEnter, function()
			local l = isLightTheme()
			if isClose then
				win11CloseHovered = true
				btn.BackgroundColor3 = Color3.fromHex("#C42B1C")
				Tween(btn, 0.10, { BackgroundTransparency = 0 }):Play()
				for _, part in ipairs(win11CloseGlyphParts) do
					part.BackgroundColor3 = Color3.fromHex("#FFFFFF")
				end
			else
				btn.BackgroundColor3 = l and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
				Tween(btn, 0.10, { BackgroundTransparency = l and 0.94 or 0.91 }):Play()
			end
		end)

		Creator.AddSignal(btn.MouseLeave, function()
			if isClose then
				win11CloseHovered = false
				Tween(btn, 0.11, { BackgroundTransparency = 1 }):Play()
				local col = getWin11GlyphColor()
				for _, part in ipairs(win11CloseGlyphParts) do
					part.BackgroundColor3 = col
				end
			else
				Tween(btn, 0.11, { BackgroundTransparency = 1 }):Play()
			end
		end)

		Creator.AddSignal(btn.MouseButton1Down, function()
			markControlClick()
			local l = isLightTheme()
			if isClose then
				btn.BackgroundColor3 = Color3.fromHex("#B22518")
				btn.BackgroundTransparency = 0
			else
				btn.BackgroundColor3 = l and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
				btn.BackgroundTransparency = l and 0.90 or 0.87
			end
		end)

		Creator.AddSignal(btn.MouseButton1Click, function()
			markControlClick()
			if onClick then
				onClick()
			end
		end)

		return btn
	end

	-- Minimize (─)
	local Win11MinBtn = makeWin11CaptionBtn("Win11MinimizeBtn", 1, false, function()
		if Window.Close then
			Window:Close()
		end
	end)
	local minBar = New("Frame", {
		Name = "MinGlyph",
		Size = UDim2.fromOffset(10, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 1),
		BackgroundColor3 = getWin11GlyphColor(),
		BorderSizePixel = 0,
		Parent = Win11MinBtn,
	})
	table.insert(win11CaptionGlyphParts, { Inst = minBar, Prop = "BackgroundColor3" })

	-- Maximize (□) / Restore (❐)
	local Win11MaxBtn = makeWin11CaptionBtn("Win11MaximizeBtn", 2, false, function()
		if Window.ToggleFullscreen then
			Window:ToggleFullscreen()
		end
	end)
	local maxBoxStroke = New("UIStroke", {
		Thickness = 1.15,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = getWin11GlyphColor(),
	})
	local MaxSingleGlyph = New("Frame", {
		Name = "MaxSingleGlyph",
		Size = UDim2.fromOffset(9, 9),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = not Window.IsFullscreen,
		Parent = Win11MaxBtn,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 1) }),
		maxBoxStroke,
	})
	table.insert(win11CaptionGlyphParts, { Inst = maxBoxStroke, Prop = "Color" })

	local restoreBackStroke = New("UIStroke", {
		Thickness = 1.1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = getWin11GlyphColor(),
	})
	local restoreFrontStroke = New("UIStroke", {
		Thickness = 1.1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = getWin11GlyphColor(),
	})
	local RestoreFrontBox = New("Frame", {
		Name = "FrontBox",
		Size = UDim2.fromOffset(7, 7),
		Position = UDim2.fromOffset(0, 3),
		BackgroundColor3 = Color3.fromHex("#202020"),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 1) }),
		restoreFrontStroke,
	})
	local MaxRestoreGlyph = New("Frame", {
		Name = "MaxRestoreGlyph",
		Size = UDim2.fromOffset(10, 10),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Visible = Window.IsFullscreen == true,
		Parent = Win11MaxBtn,
	}, {
		New("Frame", {
			Name = "BackBox",
			Size = UDim2.fromOffset(7, 7),
			Position = UDim2.fromOffset(3, 0),
			BackgroundTransparency = 1,
			ZIndex = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 1) }),
			restoreBackStroke,
		}),
		RestoreFrontBox,
	})
	table.insert(win11CaptionGlyphParts, { Inst = restoreBackStroke, Prop = "Color" })
	table.insert(win11CaptionGlyphParts, { Inst = restoreFrontStroke, Prop = "Color" })

	-- Close (✕)
	local Win11CloseBtn = makeWin11CaptionBtn("Win11CloseBtn", 3, true, function()
		if Window._RequestDestroy then
			Window:_RequestDestroy()
		elseif Window.Close then
			Window:Close()
		end
	end)
	for _, rot in ipairs({ 45, -45 }) do
		local bar = New("Frame", {
			Name = "CloseLine" .. tostring(rot),
			Size = UDim2.fromOffset(12, 1.35),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Rotation = rot,
			BackgroundColor3 = getWin11GlyphColor(),
			BorderSizePixel = 0,
			Parent = Win11CloseBtn,
		})
		table.insert(win11CloseGlyphParts, bar)
	end

	Header.Win11MinBtn = Win11MinBtn
	Header.Win11MaxBtn = Win11MaxBtn
	Header.Win11CloseBtn = Win11CloseBtn
	Header.Win11HamburgerBtn = Win11HamburgerBtn
	Header.SearchActionBtn = SearchActionBtn
	Header.KeybindsActionBtn = KeybindsActionBtn
	Header.SettingsActionBtn = SettingsActionBtn
	Header.HideActionBtn = HideActionBtn

	local function resolveTabTitle(tabIndex)
		if not Window.TabModule or not Window.TabModule.Tabs then
			return tostring(Window.Title or "WindUI")
		end
		local tabs = Window.TabModule.Tabs
		local target = tabIndex and tabs[tabIndex] or nil
		if not target and tabIndex ~= nil then
			for _, t in pairs(tabs) do
				if t and t.Index == tabIndex then
					target = t
					break
				end
			end
		end
		if target and not target._IsWelcomeTab then
			return tostring(target.Title or Window.Title or "WindUI")
		end
		if Window.TabModule.SelectedTab and Window.TabModule.SelectedTab ~= tabIndex then
			local sel = tabs[Window.TabModule.SelectedTab]
			if sel and not sel._IsWelcomeTab then
				return tostring(sel.Title or Window.Title or "WindUI")
			end
		end
		return tostring(Window.Title or "WindUI")
	end

	local function updateTitleMetaVisibility()
		local isWin11 = Header.Style == "Windows11"
		local showMeta = isWin11 and (not Header.WelcomeMode) and (not Header.Compact)
		local sameTitle = (PageTitle.Text == tostring(Window.Title or "WindUI"))
		Win11AppBadge.Visible = isWin11 and (not Header.WelcomeMode)
		Win11WindowTitle.Visible = showMeta and (not sameTitle)
		Win11TitleSep.Visible = showMeta and (not sameTitle)
	end

	function Header:SyncFullscreenState()
		if Header.Destroyed then
			return
		end
		local isFs = Window.IsFullscreen == true
		MaxSingleGlyph.Visible = not isFs
		MaxRestoreGlyph.Visible = isFs
		for _, cluster in ipairs(trafficDotClusters) do
			if cluster.FullVertBar then
				cluster.FullVertBar.Visible = not isFs
			end
		end
	end

	function Header:RefreshTheme()
		if Header.Destroyed then
			return
		end
		local l = isLightTheme()
		local win11 = Header.Style == "Windows11"

		if win11 then
			SidebarCard.BackgroundColor3 = l and Color3.fromHex("#F3F3F3") or Color3.fromHex("#1C1C1C")
			SidebarCard.BackgroundTransparency = l and 0.02 or 0.04
			SidebarStroke.Transparency = 1
			SidebarDomeSheen.Visible = false
			Win11RightDivider.Visible = true
			Win11RightDivider.BackgroundColor3 = l and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
			Win11RightDivider.BackgroundTransparency = l and 0.90 or 0.92
			SidebarCardGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(1, l and Color3.fromHex("#F5F6F8") or Color3.fromHex("#F7F8FA")),
			})
			Win11AppBadge.BackgroundColor3 = l and Color3.fromHex("#0067C0") or Color3.fromHex("#60CDFF")
			RestoreFrontBox.BackgroundColor3 = l and Color3.fromHex("#F3F3F3") or Color3.fromHex("#202020")
		else
			-- Clean neutral obsidian / alabaster glass sidebar (zero muddy blue-slate cast)
			SidebarCard.BackgroundColor3 = l and Color3.fromHex("#F3F5F9") or Color3.fromHex("#1B1C21")
			SidebarCard.BackgroundTransparency = l and 0.06 or 0.08
			SidebarStroke.Thickness = 1
			SidebarStroke.Color = l and Color3.fromHex("#D2D8E4") or Color3.fromHex("#FFFFFF")
			SidebarStroke.Transparency = l and 0.30 or 0.80
			SidebarDomeSheen.Visible = true
			Win11RightDivider.Visible = false
			SidebarCardGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.55, l and Color3.fromHex("#FAFBFD") or Color3.fromHex("#F8F9FA")),
				ColorSequenceKeypoint.new(1, l and Color3.fromHex("#F1F4F8") or Color3.fromHex("#EFEFF2")),
			})
			SidebarStrokeGradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, l and 0.10 or 0.12),
				NumberSequenceKeypoint.new(0.35, l and 0.52 or 0.68),
				NumberSequenceKeypoint.new(0.68, l and 0.62 or 0.78),
				NumberSequenceKeypoint.new(1, l and 0.22 or 0.28),
			})
		end

		ContentDivider.BackgroundColor3 = l and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
		ContentDivider.BackgroundTransparency = win11 and (l and 0.90 or 0.92) or (l and 0.88 or 0.94)

		Win11CaptionDivider.BackgroundColor3 = l and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
		Win11CaptionDivider.BackgroundTransparency = l and 0.88 or 0.88

		local glyphCol = getWin11GlyphColor()
		for _, item in ipairs(win11CaptionGlyphParts) do
			item.Inst[item.Prop] = glyphCol
		end
		if not win11CloseHovered then
			for _, bar in ipairs(win11CloseGlyphParts) do
				bar.BackgroundColor3 = glyphCol
			end
		end

		for _, ab in ipairs(actionButtons) do
			ab.ApplyVisual(ab.Hovered, 0)
		end
	end

	function Header:SetWelcomeMode(isWelcome)
		if Header.Destroyed then
			return
		end
		local welcome = isWelcome == true
		Header.WelcomeMode = welcome
		PageTitle.Visible = not welcome
		RightGroup.Visible = not welcome
		ContentDivider.Visible = not welcome
		updateTitleMetaVisibility()
	end

	function Header:UpdateLayout(sidebarW, collapsed, animate)
		if Header.Destroyed then
			return
		end
		local isCollapsed = collapsed == true or (tonumber(sidebarW) or 0) <= 0
		local effW = isCollapsed and 0 or (tonumber(sidebarW) or 212)
		Header.Collapsed = isCollapsed
		Header.SidebarWidth = effW

		local isClassic = Window.LayoutMode ~= "NewForm"
		local isWin11 = Header.Style == "Windows11"
		local isIconOnly = (not isCollapsed) and effW < 120

		SidebarCard.Visible = isClassic and (not isCollapsed)
		if SidebarShadow then
			SidebarShadow.Visible = SidebarCard.Visible and (not isWin11)
		end
		SidebarDragBar.Visible = (not isWin11) and (not isCollapsed)
		SidebarDots.Visible = (not isWin11) and (not isCollapsed)
		SidebarCollapseBtn.Visible = (not isWin11) and (not isCollapsed) and (not isIconOnly)
		ContentDots.Visible = (not isWin11) and isCollapsed
		ContentToggleBtn.Visible = (not isWin11) and (isCollapsed or isIconOnly)
		Win11HamburgerBtn.Visible = isWin11

		if not isWin11 then
			if isIconOnly then
				SidebarDots.Size = UDim2.fromOffset(36, 14)
				SidebarDots.Position = UDim2.new(0.5, 0, 0.5, 0)
				SidebarDots.AnchorPoint = Vector2.new(0.5, 0.5)
				SidebarDotsList.Padding = UDim.new(0, 4)
				SidebarDotsList.HorizontalAlignment = Enum.HorizontalAlignment.Center
				for _, dot in ipairs(sidebarDotBtns) do
					dot.Size = UDim2.fromOffset(9, 9)
				end
			else
				SidebarDots.Size = UDim2.fromOffset(48, 18)
				SidebarDots.Position = UDim2.new(0, 12, 0.5, 0)
				SidebarDots.AnchorPoint = Vector2.new(0, 0.5)
				SidebarDotsList.Padding = UDim.new(0, 6)
				SidebarDotsList.HorizontalAlignment = Enum.HorizontalAlignment.Left
				for _, dot in ipairs(sidebarDotBtns) do
					dot.Size = UDim2.fromOffset(12, 12)
				end
			end
		end

		local cardW = isWin11 and effW or math.max(0, effW - 10)
		local targetCardSize = isWin11 and UDim2.new(0, cardW, 1, -44) or UDim2.new(0, cardW, 1, -16)
		local targetCardPos = isWin11 and UDim2.fromOffset(0, 44) or UDim2.fromOffset(8, 8)
		local targetShadowSize = UDim2.new(0, math.max(0, effW - 10) + 24, 1, 8)
		local targetRootPos = isWin11 and UDim2.new(0, 0, 0, 0) or UDim2.new(0, effW, 0, 0)
		local targetRootSize = isWin11 and UDim2.new(1, 0, 0, 44) or UDim2.new(1, -effW, 0, 48)

		if animate then
			Tween(
				SidebarCard,
				0.22,
				{ Size = targetCardSize, Position = targetCardPos },
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			):Play()
			if SidebarShadow then
				Tween(SidebarShadow, 0.22, { Size = targetShadowSize }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			Tween(
				Root,
				0.22,
				{ Position = targetRootPos, Size = targetRootSize },
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			):Play()
		else
			SidebarCard.Size = targetCardSize
			SidebarCard.Position = targetCardPos
			if SidebarShadow then
				SidebarShadow.Size = targetShadowSize
			end
			Root.Position = targetRootPos
			Root.Size = targetRootSize
		end
	end

	function Header:SetStyle(style, animate)
		if Header.Destroyed then
			return
		end
		local isWin11 = (style == "Windows11")
		Header.Style = isWin11 and "Windows11" or "MacOS"

		local cornerR = isWin11 and 0 or 14
		SidebarCorner.CornerRadius = UDim.new(0, cornerR)
		SidebarDomeSheenCorner.CornerRadius = UDim.new(0, cornerR)

		HeaderPad.PaddingLeft = UDim.new(0, isWin11 and 8 or (Header.Compact and 10 or 14))
		HeaderPad.PaddingRight = UDim.new(0, isWin11 and 6 or (Header.Compact and 10 or 14))
		HeaderPad.PaddingTop = UDim.new(0, isWin11 and 0 or 4)
		RightGroupLayout.Padding = UDim.new(0, isWin11 and 4 or 6)
		LeftGroup.Size = UDim2.new(1, isWin11 and -232 or -142, 1, 0)
		PageTitle.TextSize = isWin11 and 13 or 15

		HideActionBtn.Visible = not isWin11
		Win11CaptionDivider.Visible = isWin11
		Win11CaptionCluster.Visible = isWin11

		for _, ab in ipairs(actionButtons) do
			ab.Corner.CornerRadius = UDim.new(0, isWin11 and 5 or 99)
			ab.Btn.Size = isWin11 and UDim2.fromOffset(32, 28) or UDim2.fromOffset(28, 28)
		end

		updateTitleMetaVisibility()
		Header:RefreshTheme()
		Header:SyncFullscreenState()

		local effW = Window.SidebarCollapsed and 0
			or (Window.SidebarMode == "IconOnly" and (Window.SidebarIconWidth or 76) or (Window.SideBarWidth or 212))
		Header:UpdateLayout(effW, Window.SidebarCollapsed, animate == true)
	end

	function Header:SetActiveTab(tabIndex)
		Header.ActiveTabIndex = tabIndex
		PageTitle.Text = resolveTabTitle(tabIndex)
		updateTitleMetaVisibility()
	end

	function Header:SyncTabs()
		if Header.Destroyed or not Window.TabModule or not Window.TabModule.Tabs then
			return
		end
		local hasSettings = false
		for _, tab in pairs(Window.TabModule.Tabs) do
			if tab and tab._IsSettingsTab then
				hasSettings = true
				break
			end
		end
		SettingsActionBtn.Visible = hasSettings

		if Window.TabModule.SelectedTab then
			Header.ActiveTabIndex = Window.TabModule.SelectedTab
		end
		PageTitle.Text = resolveTabTitle(Header.ActiveTabIndex)
		updateTitleMetaVisibility()
	end

	function Header:SetCompact(isCompact)
		Header.Compact = isCompact == true
		local isWin11 = Header.Style == "Windows11"
		HeaderPad.PaddingLeft = UDim.new(0, isWin11 and 8 or (Header.Compact and 10 or 14))
		HeaderPad.PaddingRight = UDim.new(0, isWin11 and 6 or (Header.Compact and 10 or 14))
		updateTitleMetaVisibility()
	end

	function Header:SetVisible(vis, animate)
		local show = vis == true
		Root.Visible = show
		Root.Active = show
		local isWin11 = Header.Style == "Windows11"
		SidebarCard.Visible = show and (not Header.Collapsed) and ((Header.SidebarWidth or 0) > 0)
		if SidebarShadow then
			SidebarShadow.Visible = SidebarCard.Visible and (not isWin11)
		end
		if show then
			Header:SetWelcomeMode(Window._WelcomeTopbarHidden == true)
			Header:SyncTabs()
			Header:SyncFullscreenState()
			local effW = Window.SidebarCollapsed and 0
				or (Window.SidebarMode == "IconOnly" and (Window.SidebarIconWidth or 76) or (Window.SideBarWidth or 212))
			Header:UpdateLayout(effW, Window.SidebarCollapsed, animate == true)
		end
	end

	local themeConn = nil
	if Creator.OnThemeChange then
		themeConn = Creator:OnThemeChange(function()
			Header:RefreshTheme()
		end)
	end

	function Header:Destroy()
		if Header.Destroyed then
			return
		end
		Header.Destroyed = true
		if themeConn then
			if typeof(themeConn) == "table" and themeConn.Disconnect then
				pcall(function()
					themeConn:Disconnect()
				end)
			elseif typeof(themeConn) == "function" then
				pcall(themeConn)
			end
			themeConn = nil
		end
	end

	Root.Destroying:Once(function()
		Header:Destroy()
	end)

	Header:RefreshTheme()
	Header:SyncFullscreenState()
	updateTitleMetaVisibility()
	return Header
end

return TahoeHeader
