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
	local initialVisible = Window.LayoutMode == "Tahoe"

	local initialW = 0
	if Window.LayoutMode == "Tahoe" and not Window.SidebarCollapsed then
		initialW = Window.SidebarMode == "IconOnly" and (Window.SidebarIconWidth or 76) or (Window.SideBarWidth or 212)
	end

	local Header = {
		Compact = false,
		Destroyed = false,
		ActiveTabIndex = nil,
		Collapsed = (initialW == 0),
		SidebarWidth = initialW,
		WelcomeMode = (Window._WelcomeTopbarHidden == true),
	}

	-- 1. macOS 26 Tahoe Floating Inset Left Sidebar Card
	local SidebarStrokeGradient = New("UIGradient", {
		Name = "SidebarStrokeGradient",
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, 0.42),
			NumberSequenceKeypoint.new(1, 0.72),
		}),
	})

	local SidebarStroke = New("UIStroke", {
		Name = "SidebarStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.fromHex("#FFFFFF"),
		Transparency = 0.91,
	}, {
		SidebarStrokeGradient,
	})

	local SidebarShadow = parentRoot and Creator.NewShadow({
		Name = "TahoeSidebarShadow",
		Size = UDim2.new(0, math.max(0, initialW - 10) + 24, 1, 8),
		Position = UDim2.fromOffset(-4, -1),
		AnchorPoint = Vector2.new(0, 0),
		ZIndex = 1,
		LightTransparency = 0.82,
		DarkTransparency = 0.56,
		Visible = initialVisible and initialW > 0,
		Parent = parentRoot,
	}) or nil
	Header.SidebarShadow = SidebarShadow

	local SidebarCardGradient = New("UIGradient", {
		Name = "SidebarCardGradient",
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.55, Color3.fromHex("#F4F5F9")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#E6E8F0")),
		}),
	})

	local SidebarCard = New("Frame", {
		Name = "TahoeSidebarCard",
		Size = UDim2.new(0, math.max(0, initialW - 10), 1, -16),
		Position = UDim2.fromOffset(8, 8),
		BackgroundColor3 = Color3.fromHex("#23242A"),
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = initialVisible and initialW > 0,
		ZIndex = 2,
		Parent = parentRoot,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 12) }),
		SidebarStroke,
		SidebarCardGradient,
	})
	Header.SidebarCard = SidebarCard

	-- Sidebar top bar: Y = 8..44 (center at Y = 26px from Window top, aligned 1:1 with TahoeHeader!)
	local SidebarDragBar = New("Frame", {
		Name = "TahoeSidebarDragBar",
		Size = UDim2.new(1, 0, 0, 36),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 6,
		Parent = SidebarCard,
	})
	Header.SidebarDragBar = SidebarDragBar

	local function createTrafficDots(parent, name, layoutOrder)
		local group = New("Frame", {
			Name = name,
			Size = UDim2.fromOffset(45, 16),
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
		local specs = {
			{ "CloseDot", "#FF5F57", 1, function() if Window.Close then Window:Close() end end },
			{ "MinDot", "#FEBC2E", 2, function() if Window.Close then Window:Close() end end },
			{ "FullDot", "#28C840", 3, function() if Window.ToggleFullscreen then Window:ToggleFullscreen() end end },
		}
		for _, spec in ipairs(specs) do
			local dot = New("TextButton", {
				Name = spec[1],
				Size = UDim2.fromOffset(11, 11),
				BackgroundColor3 = Color3.fromHex(spec[2]),
				BorderSizePixel = 0,
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = spec[3],
				Parent = group,
			}, {
				New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			})
			Creator.AddSignal(dot.MouseButton1Click, spec[4])
			table.insert(dots, dot)
		end

		return group, list, dots
	end

	local SidebarDots, SidebarDotsList, sidebarDotBtns = createTrafficDots(SidebarDragBar, "TrafficLights", 1)
	SidebarDots.Position = UDim2.new(0, 12, 0.5, 0)
	SidebarDots.AnchorPoint = Vector2.new(0, 0.5)

	local function onSidebarToggleClick()
		if Window.SidebarCollapsed then
			Window:SetSidebarCollapsed(false)
		elseif Window.Topbar and Window.Topbar.SidebarToggleAction == "Collapse" then
			Window:ToggleSidebar()
		else
			Window:ToggleSidebarMode()
		end
	end

	local function createCollapseBtn(parent, name, layoutOrder)
		local icData = Creator.Icon("panel-left") or Creator.Icon("sidebar")
		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(24, 24),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = layoutOrder or 2,
			ThemeTag = { BackgroundColor3 = "Text" },
			Parent = parent,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 7) }),
			New("ImageLabel", {
				Size = UDim2.fromOffset(14, 14),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = icData and icData[1] or "",
				ImageRectOffset = icData and icData[2] and icData[2].ImageRectPosition or Vector2.zero,
				ImageRectSize = icData and icData[2] and icData[2].ImageRectSize or Vector2.zero,
				ImageTransparency = 0.22,
				ThemeTag = { ImageColor3 = "Text" },
			}),
		})
		Creator.AddSignal(btn.MouseEnter, function()
			Tween(btn, 0.12, { BackgroundTransparency = 0.9 }):Play()
		end)
		Creator.AddSignal(btn.MouseLeave, function()
			Tween(btn, 0.12, { BackgroundTransparency = 1 }):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Click, onSidebarToggleClick)
		Creator.AddSignal(btn.MouseButton2Click, function()
			if Window.ToggleSidebar then
				Window:ToggleSidebar()
			end
		end)
		return btn
	end

	local SidebarCollapseBtn = createCollapseBtn(SidebarDragBar, "SidebarCollapseBtn", 2)
	SidebarCollapseBtn.Position = UDim2.new(1, -10, 0.5, 0)
	SidebarCollapseBtn.AnchorPoint = Vector2.new(1, 0.5)

	-- 2. Right Content Topbar: Height = 48 with PaddingTop = 4 (center at Y = 26px, matching SidebarDragBar!)
	-- ZERO tabs in topbar!
	local Root = New("Frame", {
		Name = "TahoeHeader",
		Size = UDim2.new(1, -initialW, 0, 48),
		Position = UDim2.new(0, initialW, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = initialVisible,
		Active = initialVisible,
		ZIndex = 12,
		Parent = parentRoot,
	})
	Header.Root = Root

	local HeaderPad = New("UIPadding", {
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 0),
		Parent = Root,
	})

	local ContentDivider = New("Frame", {
		Name = "ContentDivider",
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0.94,
		BorderSizePixel = 0,
		Visible = not Header.WelcomeMode,
		ZIndex = 2,
		Parent = Root,
	})

	local LeftGroup = New("Frame", {
		Name = "LeftGroup",
		Size = UDim2.new(1, -108, 1, 0),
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
	ContentDots.Visible = Header.Collapsed

	local ContentToggleBtn = createCollapseBtn(LeftGroup, "ContentSidebarToggle", 2)
	ContentToggleBtn.Visible = Header.Collapsed or (initialW > 0 and initialW < 120)

	local PageTitle = New("TextLabel", {
		Name = "TahoePageTitle",
		Size = UDim2.new(0, 0, 0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = tostring(Window.Title or "WindUI"),
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		Visible = not Header.WelcomeMode,
		LayoutOrder = 3,
		ThemeTag = { TextColor3 = "Text" },
		Parent = LeftGroup,
	}, {
		New("UISizeConstraint", { MaxSize = Vector2.new(260, 24) }),
	})
	Header.PageTitle = PageTitle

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
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			Padding = UDim.new(0, 6),
			SortOrder = "LayoutOrder",
		}),
	})

	local actionButtons = {}
	local function makeActionBtn(name, sfIcon, fallbackIcon, order, onClick)
		local icData = Creator.Icon(sfIcon) or Creator.Icon(fallbackIcon)
		local stroke = New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Color3.fromHex("#FFFFFF"),
			Transparency = 0.88,
		})
		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = Color3.fromHex("#282930"),
			BackgroundTransparency = 0.12,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = order,
			Parent = RightGroup,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			stroke,
			New("ImageLabel", {
				Size = UDim2.fromOffset(13, 13),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = icData and icData[1] or "",
				ImageRectOffset = icData and icData[2] and icData[2].ImageRectPosition or Vector2.zero,
				ImageRectSize = icData and icData[2] and icData[2].ImageRectSize or Vector2.zero,
				ImageTransparency = 0.14,
				ThemeTag = { ImageColor3 = "Text" },
			}),
		})
		if onClick then
			Creator.AddSignal(btn.MouseButton1Click, onClick)
		end
		table.insert(actionButtons, { Btn = btn, Stroke = stroke })
		return btn
	end

	makeActionBtn("SearchAction", "sfsymbols:magnifyingglass", "search", 1, function()
		if Window.OpenSearch then
			Window:OpenSearch()
		end
	end)

	local SettingsActionBtn = makeActionBtn("SettingsAction", "sfsymbols:gearshape", "settings", 2, function()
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

	makeActionBtn("HideAction", "sfsymbols:minus", "minus", 3, function()
		if Window.Close then
			Window:Close()
		end
	end)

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

	function Header:RefreshTheme()
		if Header.Destroyed then
			return
		end
		local l = isLightTheme()
		SidebarCard.BackgroundColor3 = l and Color3.fromHex("#F5F6FA") or Color3.fromHex("#222329")
		SidebarCard.BackgroundTransparency = l and 0.03 or 0.04
		SidebarStroke.Color = l and Color3.fromHex("#D4D8E2") or Color3.fromHex("#FFFFFF")
		SidebarStroke.Transparency = l and 0.30 or 0.91

		SidebarCardGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.55, l and Color3.fromHex("#F8F9FC") or Color3.fromHex("#F4F5F9")),
			ColorSequenceKeypoint.new(1, l and Color3.fromHex("#EEF0F6") or Color3.fromHex("#E6E8F0")),
		})
		SidebarStrokeGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, l and 0.28 or 0.42),
			NumberSequenceKeypoint.new(1, l and 0.52 or 0.72),
		})

		ContentDivider.BackgroundColor3 = l and Color3.fromHex("#D4D8E2") or Color3.fromHex("#FFFFFF")
		ContentDivider.BackgroundTransparency = l and 0.55 or 0.94

		for _, ab in ipairs(actionButtons) do
			ab.Btn.BackgroundColor3 = l and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2A2B32")
			ab.Btn.BackgroundTransparency = l and 0.04 or 0.10
			ab.Stroke.Color = l and Color3.fromHex("#D4D8E2") or Color3.fromHex("#FFFFFF")
			ab.Stroke.Transparency = l and 0.25 or 0.89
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
	end

	function Header:UpdateLayout(sidebarW, collapsed, animate)
		if Header.Destroyed then
			return
		end
		local isCollapsed = collapsed == true or (tonumber(sidebarW) or 0) <= 0
		local effW = isCollapsed and 0 or (tonumber(sidebarW) or 212)
		Header.Collapsed = isCollapsed
		Header.SidebarWidth = effW

		local isTahoe = Window.LayoutMode == "Tahoe"
		local isIconOnly = (not isCollapsed) and effW < 120

		SidebarCard.Visible = isTahoe and (not isCollapsed)
		if SidebarShadow then
			SidebarShadow.Visible = SidebarCard.Visible
		end
		SidebarDots.Visible = not isCollapsed
		SidebarCollapseBtn.Visible = (not isCollapsed) and (not isIconOnly)
		ContentDots.Visible = isCollapsed
		ContentToggleBtn.Visible = isCollapsed or isIconOnly

		if isIconOnly then
			SidebarDots.Size = UDim2.fromOffset(35, 14)
			SidebarDots.Position = UDim2.new(0.5, 0, 0.5, 0)
			SidebarDots.AnchorPoint = Vector2.new(0.5, 0.5)
			SidebarDotsList.Padding = UDim.new(0, 4)
			SidebarDotsList.HorizontalAlignment = Enum.HorizontalAlignment.Center
			for _, dot in ipairs(sidebarDotBtns) do
				dot.Size = UDim2.fromOffset(9, 9)
			end
		else
			SidebarDots.Size = UDim2.fromOffset(45, 16)
			SidebarDots.Position = UDim2.new(0, 12, 0.5, 0)
			SidebarDots.AnchorPoint = Vector2.new(0, 0.5)
			SidebarDotsList.Padding = UDim.new(0, 6)
			SidebarDotsList.HorizontalAlignment = Enum.HorizontalAlignment.Left
			for _, dot in ipairs(sidebarDotBtns) do
				dot.Size = UDim2.fromOffset(11, 11)
			end
		end

		local cardW = math.max(0, effW - 10)
		local targetCardSize = UDim2.new(0, cardW, 1, -16)
		local targetShadowSize = UDim2.new(0, cardW + 24, 1, 8)
		local targetRootPos = UDim2.new(0, effW, 0, 0)
		local targetRootSize = UDim2.new(1, -effW, 0, 48)

		if animate then
			Tween(SidebarCard, 0.22, { Size = targetCardSize }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if SidebarShadow then
				Tween(SidebarShadow, 0.22, { Size = targetShadowSize }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			Tween(Root, 0.22, { Position = targetRootPos, Size = targetRootSize }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		else
			SidebarCard.Size = targetCardSize
			if SidebarShadow then
				SidebarShadow.Size = targetShadowSize
			end
			Root.Position = targetRootPos
			Root.Size = targetRootSize
		end
	end

	function Header:SetActiveTab(tabIndex)
		Header.ActiveTabIndex = tabIndex
		PageTitle.Text = resolveTabTitle(tabIndex)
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
	end

	function Header:SetCompact(isCompact)
		Header.Compact = isCompact == true
		local padX = Header.Compact and 10 or 14
		HeaderPad.PaddingLeft = UDim.new(0, padX)
		HeaderPad.PaddingRight = UDim.new(0, padX)
	end

	function Header:SetVisible(vis, animate)
		local show = vis == true
		Root.Visible = show
		Root.Active = show
		SidebarCard.Visible = show and (not Header.Collapsed) and ((Header.SidebarWidth or 0) > 0)
		if SidebarShadow then
			SidebarShadow.Visible = SidebarCard.Visible
		end
		if show then
			Header:SetWelcomeMode(Window._WelcomeTopbarHidden == true)
			Header:SyncTabs()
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
	return Header
end

return TahoeHeader
