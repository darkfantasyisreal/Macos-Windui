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

local function approxWidth(text, size)
	local s = tostring(text or "")
	return math.ceil(#s * ((size or 12) * 0.56)) + 2
end

function TahoeHeader.New(Window, WindUI)
	local parentRoot = Window.UIElements and Window.UIElements.Main and Window.UIElements.Main.Main
	local initialVisible = Window.LayoutMode == "Tahoe"

	local Header = {
		TabPills = {},
		Compact = false,
		Destroyed = false,
		ActiveTabIndex = nil,
	}

	local Root = New("Frame", {
		Name = "TahoeHeader",
		Size = UDim2.new(1, 0, 0, 50),
		Position = UDim2.new(0, 0, 0, 0),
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
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 4),
		Parent = Root,
	})

	-- 1. Left Group: Traffic Lights + Optional Title
	local LeftGroup = New("Frame", {
		Name = "LeftGroup",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		Parent = Root,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 10),
			SortOrder = "LayoutOrder",
		}),
	})

	local TrafficLights = New("Frame", {
		Name = "TrafficLights",
		Size = UDim2.fromOffset(48, 16),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = LeftGroup,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 6),
			SortOrder = "LayoutOrder",
		}),
	})

	local function makeTrafficDot(name, hex, order, onClick)
		local dot = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(11, 11),
			BackgroundColor3 = Color3.fromHex(hex),
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = order,
			Parent = TrafficLights,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
		if onClick then
			Creator.AddSignal(dot.MouseButton1Click, onClick)
		end
		return dot
	end

	makeTrafficDot("CloseDot", "#FF5F57", 1, function()
		if Window.Close then
			Window:Close()
		end
	end)
	makeTrafficDot("MinDot", "#FEBC2E", 2, function()
		if Window.Close then
			Window:Close()
		end
	end)
	makeTrafficDot("FullDot", "#28C840", 3, function()
		if Window.ToggleFullscreen then
			Window:ToggleFullscreen()
		end
	end)

	local TitleLabel = New("TextLabel", {
		Name = "TahoeTitle",
		Size = UDim2.new(0, 0, 0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = tostring(Window.Title or "WindUI"),
		TextSize = 13,
		TextTruncate = "AtEnd",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		LayoutOrder = 2,
		ThemeTag = { TextColor3 = "Text" },
		Parent = LeftGroup,
	}, {
		New("UISizeConstraint", { MaxSize = Vector2.new(132, 24) }),
	})

	-- 2. Center Floating Capsule Tab Track
	local TrackStroke = New("UIStroke", {
		Name = "TrackStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.fromHex("#D2D6E0"),
		Transparency = 0.25,
	})

	local TabTrack = New("Frame", {
		Name = "TahoeTabTrack",
		Size = UDim2.fromOffset(300, 34),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromHex("#EBECEF"),
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 4,
		Parent = Root,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		TrackStroke,
	})
	Header.TabTrack = TabTrack

	local TabScroll = New("ScrollingFrame", {
		Name = "TabScroll",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = "X",
		AutomaticCanvasSize = "X",
		CanvasSize = UDim2.new(0, 0, 0, 0),
		ClipsDescendants = true,
		ZIndex = 5,
		Parent = TabTrack,
	}, {
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 3),
			PaddingRight = UDim.new(0, 3),
			PaddingTop = UDim.new(0, 3),
			PaddingBottom = UDim.new(0, 3),
		}),
	})
	Header.TabScroll = TabScroll

	local TrackCanvas = New("Frame", {
		Name = "TrackCanvas",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = TabScroll,
	})

	local ActivePillStroke = New("UIStroke", {
		Name = "ActivePillStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.fromHex("#D2D6E0"),
		Transparency = 0.35,
	})

	local ActivePill = New("Frame", {
		Name = "ActivePill",
		Size = UDim2.fromOffset(68, 28),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0.02,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
		Parent = TrackCanvas,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		ActivePillStroke,
	})
	Header.ActivePill = ActivePill

	local PillsLayout = New("UIListLayout", {
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		Padding = UDim.new(0, 3),
		SortOrder = "LayoutOrder",
	})

	local PillsHolder = New("Frame", {
		Name = "PillsHolder",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = TrackCanvas,
	}, {
		PillsLayout,
	})

	-- 3. Right Action Buttons (Search + Settings + Hide)
	local RightGroup = New("Frame", {
		Name = "RightGroup",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Parent = Root,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Right",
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
			Color = Color3.fromHex("#D2D6E0"),
			Transparency = 0.25,
		})
		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = Color3.fromHex("#FFFFFF"),
			BackgroundTransparency = 0.04,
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
				ImageTransparency = 0.16,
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

	local function updateTrackWidth()
		if Header.Destroyed or not Root.Parent then
			return
		end
		local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
		local totalW = Root.AbsoluteSize.X > 0 and (Root.AbsoluteSize.X / scale) or 640
		local leftW = LeftGroup.AbsoluteSize.X > 0 and (LeftGroup.AbsoluteSize.X / scale) or (Header.Compact and 60 or 140)
		local rightW = RightGroup.AbsoluteSize.X > 0 and (RightGroup.AbsoluteSize.X / scale) or 80
		local maxCenterW = math.max(150, totalW - leftW - rightW - 44)
		local contentW = 12
		for _, pill in pairs(Header.TabPills) do
			contentW = contentW + (pill.Width or 70) + 3
		end
		local desiredW = math.clamp(contentW, 96, maxCenterW)
		TabTrack.Size = UDim2.fromOffset(desiredW, 34)
	end

	local function refreshActivePill(animate)
		local idx = Header.ActiveTabIndex or (Window.TabModule and Window.TabModule.SelectedTab)
		local targetPill = idx and Header.TabPills[idx] or nil
		if not targetPill then
			ActivePill.Visible = false
			return
		end
		ActivePill.Visible = true
		local xPos = targetPill.EstX or 0
		local w = targetPill.Width or 70
		if targetPill.Button and targetPill.Button.Parent and PillsHolder.AbsoluteSize.X > 0 then
			local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
			local dx = (targetPill.Button.AbsolutePosition.X - TrackCanvas.AbsolutePosition.X) / scale
			local bw = targetPill.Button.AbsoluteSize.X / scale
			if bw > 10 then
				xPos = dx
				w = bw
			end
		end
		if animate then
			Tween(ActivePill, 0.18, {
				Position = UDim2.fromOffset(xPos, 0),
				Size = UDim2.fromOffset(w, 28),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		else
			ActivePill.Position = UDim2.fromOffset(xPos, 0)
			ActivePill.Size = UDim2.fromOffset(w, 28)
		end
	end

	function Header:RefreshTheme()
		if Header.Destroyed then
			return
		end
		local l = isLightTheme()
		TabTrack.BackgroundColor3 = l and Color3.fromHex("#EBECEF") or Color3.fromHex("#15161B")
		TabTrack.BackgroundTransparency = l and 0.04 or 0.12
		TrackStroke.Color = l and Color3.fromHex("#D2D6E0") or Color3.fromHex("#FFFFFF")
		TrackStroke.Transparency = l and 0.28 or 0.88

		ActivePill.BackgroundColor3 = l and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2F313B")
		ActivePill.BackgroundTransparency = l and 0.01 or 0.06
		ActivePillStroke.Color = l and Color3.fromHex("#D2D6E0") or Color3.fromHex("#FFFFFF")
		ActivePillStroke.Transparency = l and 0.35 or 0.82

		for _, ab in ipairs(actionButtons) do
			ab.Btn.BackgroundColor3 = l and Color3.fromHex("#FFFFFF") or Color3.fromHex("#282930")
			ab.Btn.BackgroundTransparency = l and 0.04 or 0.12
			ab.Stroke.Color = l and Color3.fromHex("#D2D6E0") or Color3.fromHex("#FFFFFF")
			ab.Stroke.Transparency = l and 0.25 or 0.86
		end

		for idx, pill in pairs(Header.TabPills) do
			local isSel = (idx == Header.ActiveTabIndex)
			if pill.TitleLabel then
				pill.TitleLabel.TextTransparency = isSel and 0 or 0.36
			end
			if pill.IconImg then
				pill.IconImg.ImageTransparency = isSel and 0 or 0.36
			end
		end
	end

	function Header:SetActiveTab(tabIndex)
		Header.ActiveTabIndex = tabIndex
		for idx, pill in pairs(Header.TabPills) do
			local isSel = (idx == tabIndex)
			if pill.TitleLabel then
				Tween(pill.TitleLabel, 0.14, { TextTransparency = isSel and 0 or 0.36 }):Play()
			end
			if pill.IconImg then
				Tween(pill.IconImg, 0.14, { ImageTransparency = isSel and 0 or 0.36 }):Play()
			end
		end
		refreshActivePill(true)
	end

	function Header:SyncTabs()
		if Header.Destroyed or not Window.TabModule or not Window.TabModule.Tabs then
			return
		end
		for _, child in ipairs(PillsHolder:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end
		Header.TabPills = {}

		local orderedTabs = {}
		local hasSettings = false
		for _, tab in pairs(Window.TabModule.Tabs) do
			if tab then
				if tab._IsSettingsTab then
					hasSettings = true
				end
				if not tab._IsWelcomeTab and not tab._HideInNavBar and not tab.Hidden then
					table.insert(orderedTabs, tab)
				end
			end
		end
		SettingsActionBtn.Visible = hasSettings
		table.sort(orderedTabs, function(a, b)
			return (a.Index or 0) < (b.Index or 0)
		end)

		local curX = 0
		for orderIdx, tab in ipairs(orderedTabs) do
			local titleText = tostring(tab.Title or "Tab")
			local iconImg = nil
			local hasIcon = false
			if tab.Icon and tab.Icon ~= "" then
				local ic = Creator.Icon(tab.Icon)
				if ic then
					hasIcon = true
					iconImg = New("ImageLabel", {
						Name = "Icon",
						Size = UDim2.fromOffset(13, 13),
						BackgroundTransparency = 1,
						Image = ic[1],
						ImageRectOffset = ic[2] and ic[2].ImageRectPosition or Vector2.zero,
						ImageRectSize = ic[2] and ic[2].ImageRectSize or Vector2.zero,
						ImageTransparency = 0.36,
						LayoutOrder = 1,
						ThemeTag = { ImageColor3 = "Text" },
					})
				end
			end

			local estW = 20 + approxWidth(titleText, 12) + (hasIcon and 19 or 0)
			local titleLbl = New("TextLabel", {
				Name = "Title",
				Size = UDim2.new(0, 0, 1, 0),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Text = titleText,
				TextSize = 12,
				TextTransparency = 0.36,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
				LayoutOrder = 2,
				ThemeTag = { TextColor3 = "Text" },
			})

			local pillBtn = New("TextButton", {
				Name = "TahoeTab_" .. tostring(tab.Index),
				Size = UDim2.new(0, 0, 0, 28),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = orderIdx,
				Parent = PillsHolder,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 99) }),
				New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					Padding = UDim.new(0, 6),
					SortOrder = "LayoutOrder",
				}),
				iconImg,
				titleLbl,
			})

			local targetTabIdx = tab.Index
			Creator.AddSignal(pillBtn.MouseButton1Click, function()
				if Window.SelectTab then
					Window:SelectTab(targetTabIdx)
				end
			end)

			Header.TabPills[targetTabIdx] = {
				Button = pillBtn,
				TitleLabel = titleLbl,
				IconImg = iconImg,
				Width = estW,
				EstX = curX,
			}
			curX = curX + estW + 3
		end

		if Window.TabModule.SelectedTab then
			Header.ActiveTabIndex = Window.TabModule.SelectedTab
		end
		updateTrackWidth()
		Header:RefreshTheme()
		refreshActivePill(false)
	end

	function Header:SetCompact(isCompact)
		Header.Compact = isCompact == true
		TitleLabel.Visible = not Header.Compact
		updateTrackWidth()
	end

	function Header:SetVisible(vis, animate)
		local show = vis == true
		Root.Visible = show
		Root.Active = show
		if show then
			Header:SyncTabs()
			updateTrackWidth()
			refreshActivePill(false)
		end
	end

	Creator.AddSignal(Root:GetPropertyChangedSignal("AbsoluteSize"), updateTrackWidth)
	Creator.AddSignal(LeftGroup:GetPropertyChangedSignal("AbsoluteSize"), updateTrackWidth)
	Creator.AddSignal(RightGroup:GetPropertyChangedSignal("AbsoluteSize"), updateTrackWidth)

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
			pcall(themeConn)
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
