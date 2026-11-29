local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))

local SearchBar = {
	Margin = 8,
	Padding = 9,
}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local SHADOW_SLICE_ASSET = "rbxassetid://8992230677"
local SHADOW_SLICE_CENTER = Rect.new(99, 99, 99, 99)

local SF_TYPE_ICONS = {
	Tab = { "sfsymbols:rectangleStack", "table-of-contents" },
	Workspace = { "sfsymbols:macwindow", "layout-grid" },
	Toggle = { "sfsymbols:switch2", "toggle-right" },
	Slider = { "sfsymbols:sliderHorizontal3", "sliders-horizontal" },
	RangeSlider = { "sfsymbols:sliderHorizontal3", "sliders-horizontal" },
	Dropdown = { "sfsymbols:chevronUpChevronDown", "chevrons-up-down" },
	Button = { "sfsymbols:handTap", "square-mouse-pointer" },
	Keybind = { "sfsymbols:command", "command" },
	Input = { "sfsymbols:characterCursorIbeam", "text-cursor-input" },
	Colorpicker = { "sfsymbols:paintpalette", "palette" },
	Segmented = { "sfsymbols:squareGrid2x2", "layout-grid" },
	ProgressBar = { "sfsymbols:chartBar", "chart-bar" },
	Paragraph = { "sfsymbols:docText", "type" },
	Code = { "sfsymbols:chevronLeftForwardslashChevronRight", "terminal" },
	Console = { "sfsymbols:terminal", "terminal" },
	StatCard = { "sfsymbols:waveformPathEcg", "activity" },
	Image = { "sfsymbols:photo", "image" },
	Viewport = { "sfsymbols:cube", "box" },
	Section = { "sfsymbols:folder", "folder" },
}

local SKIP_TYPES = {
	Space = true,
	Divider = true,
	Section = true,
	Group = true,
	HStack = true,
	VStack = true,
}

local function trimStr(s)
	if type(s) ~= "string" then
		return ""
	end
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

local function isLightTheme()
	if Creator.IsThemeDark then
		return not Creator.IsThemeDark(Creator.Theme)
	end
	local name = string.lower(tostring(Creator.Theme or ""))
	return string.find(name, "light", 1, true) ~= nil
end

local function resolveAccentColor(light)
	if Creator.GetThemeProperty and Creator.Theme then
		local p = Creator.GetThemeProperty("Primary", Creator.Theme)
			or Creator.GetThemeProperty("Slider", Creator.Theme)
			or Creator.GetThemeProperty("Accent", Creator.Theme)
		if typeof(p) == "Color3" then
			local sat = math.max(p.R, p.G, p.B) - math.min(p.R, p.G, p.B)
			if sat >= 0.08 then
				return p
			end
		end
	end
	return light and Color3.fromHex("#007AFF") or Color3.fromHex("#0A84FF")
end

local function resolveSpotlightBg(light)
	local neutral = light and Color3.fromHex("#F1F3F7") or Color3.fromHex("#1E1F24")
	if Creator.GetThemeProperty and Creator.Theme then
		local wb = Creator.GetThemeProperty("WindowBackground", Creator.Theme)
			or Creator.GetThemeProperty("Background", Creator.Theme)
		if typeof(wb) == "Color3" then
			local blended = neutral:Lerp(wb, light and 0.16 or 0.26)
			if light then
				return Color3.new(
					math.clamp(blended.R, 0.89, 0.97),
					math.clamp(blended.G, 0.90, 0.97),
					math.clamp(blended.B, 0.92, 0.98)
				)
			else
				return Color3.new(
					math.clamp(blended.R, 0.09, 0.18),
					math.clamp(blended.G, 0.09, 0.18),
					math.clamp(blended.B, 0.11, 0.21)
				)
			end
		end
	end
	return neutral
end

local function resolveIconData(elemType, customIcon)
	if type(customIcon) == "string" and customIcon ~= "" then
		if
			string.find(customIcon, "^rbxassetid://")
			or string.find(customIcon, "^rbxasset://")
			or string.find(customIcon, "^rbxthumb://")
		then
			return { customIcon, nil }, false
		end
		local ok, data = pcall(Creator.Icon, customIcon)
		if ok and typeof(data) == "table" and data[1] then
			return data, true
		end
	end
	local pair = SF_TYPE_ICONS[elemType]
	if pair then
		local ok1, d1 = pcall(Creator.Icon, pair[1])
		if ok1 and typeof(d1) == "table" and d1[1] then
			return d1, true
		end
		local ok2, d2 = pcall(Creator.Icon, pair[2])
		if ok2 and typeof(d2) == "table" and d2[1] then
			return d2, true
		end
	end
	local ok3, d3 = pcall(Creator.Icon, "circle-dot")
	return (ok3 and typeof(d3) == "table" and d3[1]) and d3 or nil, true
end

local function applyIcon(img, data, color, tintable)
	if not data or not data[1] then
		img.Visible = false
		return
	end
	img.Visible = true
	img.Image = data[1]
	if data[2] and data[2].ImageRectSize then
		img.ImageRectSize = data[2].ImageRectSize
		img.ImageRectOffset = data[2].ImageRectPosition or Vector2.zero
	else
		img.ImageRectSize = Vector2.zero
		img.ImageRectOffset = Vector2.zero
	end
	img.ImageColor3 = tintable and color or Color3.new(1, 1, 1)
end

local function localFallbackSearch(TabModule, Window, query)
	local trimmed = trimStr(query)
	local qLower = string.lower(trimmed)
	local items = {}
	if not TabModule or typeof(TabModule.Tabs) ~= "table" then
		return { Query = trimmed, Workspaces = {}, Items = items, TotalItems = 0 }
	end

	local orderedTabs = {}
	for idx, tab in pairs(TabModule.Tabs) do
		if typeof(tab) == "table" and not tab._IsWelcomeTab then
			table.insert(orderedTabs, { idx = idx, tab = tab })
		end
	end
	table.sort(orderedTabs, function(a, b)
		return (tonumber(a.idx) or 0) < (tonumber(b.idx) or 0)
	end)

	local seen = {}
	for _, wrap in ipairs(orderedTabs) do
		local tab = wrap.tab
		local tabTitle = tostring(tab.Title or "Tab")
		local tabLower = string.lower(tabTitle)
		local tabHit = qLower ~= "" and string.find(tabLower, qLower, 1, true) ~= nil
		if tabHit then
			table.insert(items, {
				Kind = "Tab",
				Score = string.sub(tabLower, 1, #qLower) == qLower and 90 or 65,
				Title = tabTitle,
				Desc = "",
				Subtitle = "Tab",
				TypeLabel = "Tab",
				IconName = tab.Icon,
				ElementType = "Tab",
				IsActiveWorkspace = true,
				Window = Window,
				Tab = tab,
				TabIndex = tab.Index or wrap.idx,
			})
		end
		if typeof(tab.Elements) == "table" then
			for _, elem in ipairs(tab.Elements) do
				if typeof(elem) == "table" and not seen[elem] and not SKIP_TYPES[elem.__type] then
					seen[elem] = true
					local title = type(elem.Title) == "string" and elem.Title or ""
					local desc = type(elem.Desc) == "string" and elem.Desc or ""
					local etype = type(elem.__type) == "string" and elem.__type or "Element"
					local tMatch = string.find(string.lower(title), qLower, 1, true)
					local dMatch = string.find(string.lower(desc), qLower, 1, true)
					local tyMatch = string.find(string.lower(etype), qLower, 1, true)
					if tMatch or dMatch or tyMatch or tabHit then
						table.insert(items, {
							Kind = "Element",
							Score = tMatch == 1 and 86 or (tMatch and 62 or (dMatch and 42 or 30)),
							Title = title ~= "" and title or etype,
							Desc = desc,
							Subtitle = tabTitle,
							TypeLabel = etype,
							ValueText = (etype == "Toggle") and (elem.Value == true and "ON" or "OFF") or nil,
							ToggleOn = (etype == "Toggle") and (elem.Value == true) or nil,
							ElementType = etype,
							IsActiveWorkspace = true,
							Window = Window,
							Tab = tab,
							TabIndex = tab.Index or wrap.idx,
							Element = elem,
						})
					end
				end
			end
		end
	end

	table.sort(items, function(a, b)
		if a.Score ~= b.Score then
			return a.Score > b.Score
		end
		return string.lower(a.Title) < string.lower(b.Title)
	end)

	return {
		Query = trimmed,
		Workspaces = {},
		Items = items,
		TotalItems = #items,
	}
end

function SearchBar.new(TabModule, Parent, OnClose, Options)
	Options = typeof(Options) == "table" and Options or {}
	local Window = Options.Window
	local WorkspaceManager = Options.WorkspaceManager

	local cam = workspace and workspace.CurrentCamera
	local vpX = (cam and cam.ViewportSize and cam.ViewportSize.X > 0 and cam.ViewportSize.X) or 1280
	local vpY = (cam and cam.ViewportSize and cam.ViewportSize.Y > 0 and cam.ViewportSize.Y) or 720

	local isShortViewport = vpY <= 520
	local panelW = math.clamp(math.floor(vpX - 36), 264, 424)
	local maxListH = isShortViewport
			and math.clamp(math.floor(vpY - 134), 124, 224)
		or math.clamp(math.floor(vpY - 190), 160, 286)
	local topAnchorPos = isShortViewport and UDim2.new(0.5, 0, 0, 18) or UDim2.new(0.5, 0, 0.16, 0)

	local SearchBarModule = {
		IconSize = 15,
		Padding = 12,
		Radius = 14,
		Width = panelW,
		MaxHeight = maxListH,
		Icons = require("./Icons"),
		IsOpen = true,
	}

	local light = isLightTheme()
	local bgCol = resolveSpotlightBg(light)
	local accentCol = resolveAccentColor(light)
	local primaryText = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F5F5F7")
	local mutedText = light and Color3.fromHex("#6E6E73") or Color3.fromHex("#98989F")
	local chromeTint = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)

	local isClosed = false
	local inputConn = nil
	local rowItems = {}
	local selectedIdx = 0

	local RootOverlay = New("Frame", {
		Name = "WindUI_SpotlightSearch",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 99999990,
		Parent = Parent,
	})

	local Scrim = New("TextButton", {
		Name = "Scrim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = light and Color3.fromRGB(16, 18, 24) or Color3.fromRGB(5, 6, 9),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 1,
		Parent = RootOverlay,
	})

	local PanelScale = New("UIScale", { Scale = 0.95 })

	local PanelShadow = New("ImageLabel", {
		Name = "Shadow",
		Size = UDim2.new(1, 44, 1, 44),
		Position = UDim2.new(0.5, 0, 0.5, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = SHADOW_SLICE_ASSET,
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = light and 0.72 or 0.44,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = SHADOW_SLICE_CENTER,
		ZIndex = 0,
	})

	local SearchIcon = New("ImageLabel", {
		Name = "SearchIcon",
		Size = UDim2.fromOffset(15, 15),
		Position = UDim2.new(0, 14, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		ImageTransparency = 0.14,
	})
	local sIconData, sIconTint = resolveIconData(nil, "sfsymbols:magnifyingglass")
	if not sIconData then
		sIconData, sIconTint = resolveIconData(nil, "search")
	end
	applyIcon(SearchIcon, sIconData, mutedText, sIconTint)

	local ClearIcon = New("ImageLabel", {
		Name = "Icon",
		Size = UDim2.fromOffset(9, 9),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
	})
	local xIconData, xIconTint = resolveIconData(nil, "sfsymbols:xmark")
	if not xIconData then
		xIconData, xIconTint = resolveIconData(nil, "x")
	end
	applyIcon(ClearIcon, xIconData, mutedText, xIconTint)

	local ClearBtn = New("TextButton", {
		Name = "ClearBtn",
		Size = UDim2.fromOffset(18, 18),
		Position = UDim2.new(1, -36, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = chromeTint,
		BackgroundTransparency = light and 0.90 or 0.88,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 4,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		ClearIcon,
	})

	local CloseIcon = New("ImageLabel", {
		Name = "Icon",
		Size = UDim2.fromOffset(12, 12),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
	})
	applyIcon(CloseIcon, xIconData, mutedText, xIconTint)

	local CloseBtn = New("TextButton", {
		Name = "CloseBtn",
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.new(1, -10, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = chromeTint,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 4,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 6) }),
		CloseIcon,
	})

	local hasMultiWorkspaces = WorkspaceManager and WorkspaceManager.GetCount and WorkspaceManager:GetCount() >= 2
	local TextBox = New("TextBox", {
		Name = "SearchInput",
		Text = "",
		PlaceholderText = hasMultiWorkspaces and "Search elements, tabs, workspaces..."
			or "Search elements, tabs...",
		PlaceholderColor3 = mutedText,
		TextColor3 = primaryText,
		Size = UDim2.new(1, -96, 1, 0),
		Position = UDim2.fromOffset(38, 0),
		ClipsDescendants = true,
		ClearTextOnFocus = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
		TextSize = 14,
		ZIndex = 3,
	})

	local HeaderRow = New("Frame", {
		Name = "HeaderRow",
		Size = UDim2.new(1, 0, 0, 42),
		BackgroundTransparency = 1,
		ZIndex = 3,
		LayoutOrder = 1,
	}, {
		SearchIcon,
		TextBox,
		ClearBtn,
		CloseBtn,
	})

	local Divider = New("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, -20, 0, 1),
		BackgroundColor3 = chromeTint,
		BackgroundTransparency = 0.90,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 3,
		LayoutOrder = 2,
	})

	local ResultsListLayout = New("UIListLayout", {
		Padding = UDim.new(0, 2),
		FillDirection = Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})

	local ScrollingFrame = New("ScrollingFrame", {
		Name = "ResultsScroll",
		Size = UDim2.new(1, 0, 0, 0),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ScrollBarThickness = 2,
		ScrollBarImageTransparency = 0.70,
		ScrollBarImageColor3 = chromeTint,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = false,
		ZIndex = 3,
		LayoutOrder = 3,
	}, {
		ResultsListLayout,
		New("UIPadding", {
			PaddingTop = UDim.new(0, 6),
			PaddingLeft = UDim.new(0, 6),
			PaddingRight = UDim.new(0, 6),
			PaddingBottom = UDim.new(0, 6),
		}),
	})

	local TopMeniscus = New("Frame", {
		Name = "TopMeniscus",
		Size = UDim2.new(1, -28, 0, 1),
		Position = UDim2.new(0.5, 0, 0, 1),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = light and 0.16 or 0.56,
		BorderSizePixel = 0,
		ZIndex = 6,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 1),
				NumberSequenceKeypoint.new(0.22, 0.28),
				NumberSequenceKeypoint.new(0.50, 0.0),
				NumberSequenceKeypoint.new(0.78, 0.28),
				NumberSequenceKeypoint.new(1.0, 1),
			}),
		}),
	})

	local SurfaceFrost = New("Frame", {
		Name = "MacSurfaceFrost",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, SearchBarModule.Radius) }),
		New("UIGradient", {
			Rotation = 90,
			Color = light
					and ColorSequence.new({
						ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
						ColorSequenceKeypoint.new(1.0, Color3.fromHex("#E6E9F0")),
					})
				or ColorSequence.new({
					ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
					ColorSequenceKeypoint.new(1.0, Color3.fromHex("#D4DAEA")),
				}),
			Transparency = light
					and NumberSequence.new({
						NumberSequenceKeypoint.new(0.0, 0.52),
						NumberSequenceKeypoint.new(0.55, 0.88),
						NumberSequenceKeypoint.new(1.0, 0.72),
					})
				or NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.93),
					NumberSequenceKeypoint.new(0.42, 0.985),
					NumberSequenceKeypoint.new(1.0, 0.965),
				}),
		}),
	})

	local ContentStack = New("Frame", {
		Name = "ContentStack",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		New("UIListLayout", {
			Padding = UDim.new(0, 0),
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		HeaderRow,
		Divider,
		ScrollingFrame,
	})

	-- Solid opaque macOS Sequoia frosted panel (ZERO cheap see-through transparency!)
	local SearchPanel = New("Frame", {
		Name = "SpotlightPanel",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = bgCol,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, SearchBarModule.Radius) }),
		New("UIStroke", {
			Thickness = 1,
			Color = chromeTint,
			Transparency = light and 0.86 or 0.83,
		}),
		SurfaceFrost,
		TopMeniscus,
		ContentStack,
	})

	local SearchFrameContainer = New("Frame", {
		Name = "SpotlightContainer",
		Size = UDim2.new(0, SearchBarModule.Width, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = topAnchorPos,
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 3,
		Parent = RootOverlay,
	}, {
		PanelScale,
		PanelShadow,
		SearchPanel,
	})

	local function setRowSelectedVisual(rowEntry, isSel)
		if not rowEntry or not rowEntry.Button or not rowEntry.Button.Parent then
			return
		end
		if isSel then
			rowEntry.Button.BackgroundColor3 = accentCol
			rowEntry.Button.BackgroundTransparency = light and 0.86 or 0.82
		else
			rowEntry.Button.BackgroundColor3 = chromeTint
			rowEntry.Button.BackgroundTransparency = 1
		end
	end

	local function selectRow(nextIdx)
		if #rowItems == 0 then
			selectedIdx = 0
			return
		end
		local wrapped = ((nextIdx - 1) % #rowItems) + 1
		if selectedIdx > 0 and rowItems[selectedIdx] then
			setRowSelectedVisual(rowItems[selectedIdx], false)
		end
		selectedIdx = wrapped
		local cur = rowItems[selectedIdx]
		if cur then
			setRowSelectedVisual(cur, true)
			-- Keep selected row scrolled cleanly inside ScrollingFrame
			local rowTop = cur.YOffset or 0
			local rowBot = rowTop + (cur.Height or 36)
			local viewH = ScrollingFrame.Size.Y.Offset
			local curScroll = ScrollingFrame.CanvasPosition.Y
			if rowTop < curScroll + 6 then
				ScrollingFrame.CanvasPosition = Vector2.new(0, math.max(0, rowTop - 6))
			elseif rowBot > curScroll + viewH - 6 then
				ScrollingFrame.CanvasPosition = Vector2.new(0, math.max(0, rowBot - viewH + 6))
			end
		end
	end

	local function executeItem(item)
		if isClosed or not item then
			return
		end
		SearchBarModule:Close(true)
		if item.Kind == "Workspace" and WorkspaceManager and item.WorkspaceId then
			WorkspaceManager:SwitchTo(item.WorkspaceId, true)
			return
		end
		if WorkspaceManager and WorkspaceManager.JumpTo and item.WorkspaceId then
			WorkspaceManager:JumpTo(item)
			return
		end
		if Window then
			if Window.Closed and Window.Open then
				pcall(function()
					Window:Open()
				end)
			elseif Window.LibraryHidden and Window.SetLibraryHidden then
				pcall(function()
					Window:SetLibraryHidden(false)
				end)
			end
		end
		if item.Tab then
			if item.Tab.Select then
				pcall(function()
					item.Tab:Select()
				end)
			elseif TabModule and TabModule.SelectTab and item.TabIndex then
				pcall(function()
					TabModule:SelectTab(item.TabIndex)
				end)
			end
			if item.Element and item.Tab.ScrollToTheElement then
				task.defer(function()
					if item.Tab and item.Tab.ScrollToTheElement then
						pcall(function()
							item.Tab:ScrollToTheElement(item.Element)
						end)
					end
				end)
			end
		end
	end

	local function addSectionHeader(labelText, order)
		New("TextLabel", {
			Name = "SectionHeader_" .. tostring(order),
			Size = UDim2.new(1, 0, 0, 20),
			BackgroundTransparency = 1,
			Text = labelText,
			TextSize = 10,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			TextColor3 = mutedText,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = order,
			Parent = ScrollingFrame,
		}, {
			New("UIPadding", {
				PaddingLeft = UDim.new(0, 8),
				PaddingTop = UDim.new(0, 4),
			}),
		})
		return 20
	end

	local function addResultRow(item, order, yCursor, showWorkspaceTag)
		local hasSub = (type(item.Subtitle) == "string" and item.Subtitle ~= "")
			or (type(item.Desc) == "string" and item.Desc ~= "")
		local rowH = hasSub and 42 or 34

		local rowBtn = New("TextButton", {
			Name = "Result_" .. tostring(order),
			Size = UDim2.new(1, 0, 0, rowH),
			BackgroundColor3 = chromeTint,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = order,
			Parent = ScrollingFrame,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 8) }),
		})

		-- Subtle macOS 24x24 icon well
		local iconWell = New("Frame", {
			Name = "IconWell",
			Size = UDim2.fromOffset(24, 24),
			Position = UDim2.new(0, 7, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = chromeTint,
			BackgroundTransparency = light and 0.94 or 0.93,
			BorderSizePixel = 0,
			Parent = rowBtn,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 6) }),
		})

		local iconImg = New("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(13, 13),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Parent = iconWell,
		})
		local iconData, tintable = resolveIconData(item.ElementType or item.Kind, item.IconName)
		applyIcon(iconImg, iconData, primaryText, tintable)

		-- Right compact metadata: [Value/State or Type] [HubTag if cross-workspace]
		local rightWrap = New("Frame", {
			Name = "RightMeta",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			Position = UDim2.new(1, -8, 0, 0),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
			Parent = rowBtn,
		}, {
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 4),
			}),
		})

		local rightReserveW = 16
		local badgeText = item.ValueText or item.TypeLabel
		if type(badgeText) == "string" and badgeText ~= "" then
			if #badgeText > 14 then
				badgeText = string.sub(badgeText, 1, 13) .. "…"
			end
			local badgeKids = {
				New("UICorner", { CornerRadius = UDim.new(0, 5) }),
				New("UIPadding", {
					PaddingLeft = UDim.new(0, 6),
					PaddingRight = UDim.new(0, 6),
				}),
				New("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 4),
				}),
			}
			if item.ToggleOn ~= nil then
				table.insert(
					badgeKids,
					New("Frame", {
						Name = "StateDot",
						Size = UDim2.fromOffset(5, 5),
						BackgroundColor3 = item.ToggleOn and Color3.fromHex("#30D158") or mutedText,
						BackgroundTransparency = item.ToggleOn and 0 or 0.45,
						BorderSizePixel = 0,
						LayoutOrder = 1,
					}, {
						New("UICorner", { CornerRadius = UDim.new(1, 0) }),
					})
				)
			end
			table.insert(
				badgeKids,
				New("TextLabel", {
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.new(0, 0, 1, 0),
					BackgroundTransparency = 1,
					Text = badgeText,
					TextSize = 10,
					FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
					TextColor3 = item.ToggleOn and (light and Color3.fromHex("#1F7A38") or Color3.fromHex("#63E683"))
						or mutedText,
					LayoutOrder = 2,
				})
			)
			New("Frame", {
				Name = "Badge",
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 18),
				BackgroundColor3 = chromeTint,
				BackgroundTransparency = light and 0.93 or 0.92,
				BorderSizePixel = 0,
				LayoutOrder = 1,
				Parent = rightWrap,
			}, badgeKids)
			rightReserveW = rightReserveW + math.min(88, #badgeText * 6 + 22)
		end

		if showWorkspaceTag and type(item.WorkspaceTitle) == "string" and item.WorkspaceTitle ~= "" then
			local wsText = item.WorkspaceTitle
			if #wsText > 14 then
				wsText = string.sub(wsText, 1, 13) .. "…"
			end
			New("Frame", {
				Name = "WorkspaceTag",
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 18),
				BackgroundColor3 = accentCol,
				BackgroundTransparency = 0.84,
				BorderSizePixel = 0,
				LayoutOrder = 2,
				Parent = rightWrap,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 5) }),
				New("UIPadding", {
					PaddingLeft = UDim.new(0, 6),
					PaddingRight = UDim.new(0, 6),
				}),
				New("TextLabel", {
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.new(0, 0, 1, 0),
					BackgroundTransparency = 1,
					Text = wsText,
					TextSize = 10,
					FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
					TextColor3 = primaryText,
				}),
			})
			rightReserveW = rightReserveW + math.min(96, #wsText * 6 + 16)
		end

		local textW = math.max(84, (SearchBarModule.Width - 12) - 40 - rightReserveW)
		local textWrap = New("Frame", {
			Name = "TextWrap",
			Size = UDim2.new(0, textW, 1, 0),
			Position = UDim2.fromOffset(39, 0),
			BackgroundTransparency = 1,
			Parent = rowBtn,
		}, {
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 1),
			}),
			New("TextLabel", {
				Name = "Title",
				Size = UDim2.new(1, 0, 0, 15),
				BackgroundTransparency = 1,
				Text = tostring(item.Title or ""),
				TextSize = 12,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				TextColor3 = primaryText,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				LayoutOrder = 1,
			}),
		})

		if hasSub then
			local subLine = item.Subtitle or ""
			if type(item.Desc) == "string" and item.Desc ~= "" then
				subLine = (subLine ~= "") and (subLine .. " · " .. item.Desc) or item.Desc
			end
			New("TextLabel", {
				Name = "Subtitle",
				Size = UDim2.new(1, 0, 0, 13),
				BackgroundTransparency = 1,
				Text = subLine,
				TextSize = 10,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
				TextColor3 = mutedText,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				LayoutOrder = 2,
				Parent = textWrap,
			})
		end

		local myRowIdx = #rowItems + 1
		local entry = {
			Button = rowBtn,
			Item = item,
			YOffset = yCursor,
			Height = rowH,
		}
		rowItems[myRowIdx] = entry

		Creator.AddSignal(rowBtn.MouseEnter, function()
			selectRow(myRowIdx)
		end)
		Creator.AddSignal(rowBtn.MouseButton1Click, function()
			executeItem(item)
		end)

		return rowH
	end

	local function buildQuickJumpResults()
		local items = {}
		if TabModule and typeof(TabModule.Tabs) == "table" then
			local ordered = {}
			for idx, tab in pairs(TabModule.Tabs) do
				if typeof(tab) == "table" and not tab._IsWelcomeTab then
					table.insert(ordered, { idx = idx, tab = tab })
				end
			end
			table.sort(ordered, function(a, b)
				return (tonumber(a.idx) or 0) < (tonumber(b.idx) or 0)
			end)
			for i = 1, math.min(#ordered, 6) do
				local tab = ordered[i].tab
				local elemCount = typeof(tab.Elements) == "table" and #tab.Elements or 0
				table.insert(items, {
					Kind = "Tab",
					Title = tostring(tab.Title or "Tab"),
					Subtitle = elemCount > 0 and (tostring(elemCount) .. " items") or "Tab",
					TypeLabel = "Tab",
					IconName = tab.Icon,
					ElementType = "Tab",
					IsActiveWorkspace = true,
					Window = Window,
					Tab = tab,
					TabIndex = tab.Index or ordered[i].idx,
				})
			end
		end

		local otherWs = {}
		if WorkspaceManager and WorkspaceManager.GetWorkspaces then
			local ok, list = pcall(function()
				return WorkspaceManager:GetWorkspaces()
			end)
			if ok and typeof(list) == "table" and #list >= 2 then
				for _, ws in ipairs(list) do
					if not ws.Active then
						table.insert(otherWs, {
							Kind = "Workspace",
							Title = tostring(ws.Title or "Workspace"),
							Subtitle = (ws.ActiveTabTitle and ws.ActiveTabTitle ~= "") and ws.ActiveTabTitle
								or (ws.LayoutMode or "Workspace"),
							TypeLabel = "Workspace",
							IconName = ws.Icon,
							ElementType = "Workspace",
							WorkspaceId = ws.Id,
							WorkspaceTitle = ws.Title,
							IsActiveWorkspace = false,
							Window = ws.Window,
						})
						if #otherWs >= 4 then
							break
						end
					end
				end
			end
		end

		return items, otherWs
	end

	function SearchBarModule:Search(query)
		query = type(query) == "string" and query or ""
		local trimmed = trimStr(query)
		ClearBtn.Visible = query ~= ""

		for _, child in ipairs(ScrollingFrame:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		rowItems = {}
		selectedIdx = 0

		local order = 0
		local totalH = 12 -- top + bottom UIPadding (6 + 6)

		if trimmed == "" then
			local quickTabs, otherWs = buildQuickJumpResults()
			if #quickTabs > 0 then
				order = order + 1
				totalH = totalH + addSectionHeader("Quick Jump", order) + 2
				for _, tItem in ipairs(quickTabs) do
					order = order + 1
					totalH = totalH + addResultRow(tItem, order, totalH, false) + 2
				end
			end
			if #otherWs > 0 then
				order = order + 1
				totalH = totalH + addSectionHeader("Workspaces", order) + 2
				for _, wItem in ipairs(otherWs) do
					order = order + 1
					totalH = totalH + addResultRow(wItem, order, totalH, false) + 2
				end
			end
		else
			local res
			if WorkspaceManager and WorkspaceManager.Search then
				res = WorkspaceManager:Search(trimmed, {
					Window = Window,
					IncludeOtherWorkspaces = true,
					Limit = 28,
				})
			else
				res = localFallbackSearch(TabModule, Window, trimmed)
			end

			local localItems = {}
			local remoteItems = {}
			for _, item in ipairs(res.Items or {}) do
				if item.IsActiveWorkspace or (Window and item.Window == Window) then
					table.insert(localItems, item)
				else
					table.insert(remoteItems, item)
				end
			end

			-- Also surface direct Workspace title matches for background hubs
			local remoteWorkspaces = {}
			for _, wsHit in ipairs(res.Workspaces or {}) do
				if not wsHit.IsActive and (wsHit.DirectScore or 0) > 0 then
					table.insert(remoteWorkspaces, {
						Kind = "Workspace",
						Title = wsHit.Meta.Title,
						Subtitle = wsHit.Meta.ActiveTabTitle ~= "" and wsHit.Meta.ActiveTabTitle or wsHit.Meta.LayoutMode,
						TypeLabel = "Workspace",
						IconName = wsHit.Meta.Icon,
						ElementType = "Workspace",
						WorkspaceId = wsHit.Entry.Id,
						WorkspaceTitle = wsHit.Meta.Title,
						IsActiveWorkspace = false,
						Window = wsHit.Entry.Window,
					})
				end
			end

			local showGroupHeaders = (#localItems > 0 and (#remoteItems > 0 or #remoteWorkspaces > 0))
				or (#remoteWorkspaces > 0 and #remoteItems > 0)

			if #localItems > 0 then
				if showGroupHeaders then
					order = order + 1
					totalH = totalH + addSectionHeader("Current Hub", order) + 2
				end
				for _, item in ipairs(localItems) do
					order = order + 1
					totalH = totalH + addResultRow(item, order, totalH, false) + 2
				end
			end

			if #remoteWorkspaces > 0 then
				order = order + 1
				totalH = totalH + addSectionHeader("Workspaces", order) + 2
				for _, wItem in ipairs(remoteWorkspaces) do
					order = order + 1
					totalH = totalH + addResultRow(wItem, order, totalH, false) + 2
				end
			end

			if #remoteItems > 0 then
				order = order + 1
				totalH = totalH + addSectionHeader("Other Workspaces", order) + 2
				for _, rItem in ipairs(remoteItems) do
					order = order + 1
					totalH = totalH + addResultRow(rItem, order, totalH, true) + 2
				end
			end

			if #rowItems == 0 then
				order = order + 1
				New("TextLabel", {
					Name = "NotFound",
					Size = UDim2.new(1, 0, 0, 52),
					BackgroundTransparency = 1,
					Text = 'No results for "' .. trimmed .. '"',
					TextSize = 12,
					FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
					TextColor3 = mutedText,
					TextXAlignment = Enum.TextXAlignment.Center,
					LayoutOrder = order,
					Parent = ScrollingFrame,
				})
				totalH = totalH + 54
			end
		end

		local hasContent = (totalH > 12)
		Divider.Visible = hasContent
		ScrollingFrame.Visible = hasContent

		if hasContent then
			local clampedH = math.min(totalH, SearchBarModule.MaxHeight)
			ScrollingFrame.Size = UDim2.new(1, 0, 0, clampedH)
			ScrollingFrame.CanvasSize = UDim2.fromOffset(0, totalH)
			ScrollingFrame.ScrollingEnabled = totalH > clampedH
			ScrollingFrame.ScrollBarThickness = (totalH > clampedH) and 2 or 0
			ScrollingFrame.CanvasPosition = Vector2.new(0, 0)
		else
			ScrollingFrame.Size = UDim2.new(1, 0, 0, 0)
			ScrollingFrame.CanvasSize = UDim2.fromOffset(0, 0)
		end

		if #rowItems > 0 then
			selectRow(1)
		end
	end

	function SearchBarModule:Open()
		SearchFrameContainer.Visible = true
		SearchBarModule:Search("")
		Tween(Scrim, 0.16, { BackgroundTransparency = light and 0.68 or 0.56 }):Play()
		Tween(PanelScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		task.defer(function()
			if not isClosed and TextBox and TextBox.Parent then
				pcall(function()
					TextBox:CaptureFocus()
				end)
			end
		end)
	end

	function SearchBarModule:Close(IsDestroy)
		if isClosed then
			return
		end
		isClosed = true
		SearchBarModule.IsOpen = false

		if inputConn then
			inputConn:Disconnect()
			inputConn = nil
		end

		pcall(function()
			TextBox:ReleaseFocus()
		end)

		if OnClose then
			pcall(OnClose)
		end

		if IsDestroy == false then
			if RootOverlay and RootOverlay.Parent then
				RootOverlay:Destroy()
			end
			return
		end

		Tween(Scrim, 0.13, { BackgroundTransparency = 1 }):Play()
		Tween(PanelScale, 0.13, { Scale = 0.95 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()

		task.delay(0.14, function()
			if RootOverlay and RootOverlay.Parent then
				RootOverlay:Destroy()
			end
		end)
	end

	inputConn = UserInputService.InputBegan:Connect(function(input)
		if isClosed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape then
			if TextBox.Text ~= "" then
				TextBox.Text = ""
			else
				SearchBarModule:Close(true)
			end
		elseif input.KeyCode == Enum.KeyCode.Down then
			if #rowItems > 0 then
				selectRow(selectedIdx + 1)
			end
		elseif input.KeyCode == Enum.KeyCode.Up then
			if #rowItems > 0 then
				selectRow(selectedIdx - 1)
			end
		elseif input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
			if #rowItems > 0 and rowItems[selectedIdx] then
				executeItem(rowItems[selectedIdx].Item)
			end
		end
	end)

	RootOverlay.Destroying:Once(function()
		isClosed = true
		SearchBarModule.IsOpen = false
		if inputConn then
			inputConn:Disconnect()
			inputConn = nil
		end
	end)

	Creator.AddSignal(Scrim.MouseButton1Click, function()
		SearchBarModule:Close(true)
	end)

	Creator.AddSignal(CloseBtn.MouseEnter, function()
		Tween(CloseBtn, 0.10, { BackgroundTransparency = light and 0.90 or 0.88 }):Play()
	end)
	Creator.AddSignal(CloseBtn.MouseLeave, function()
		Tween(CloseBtn, 0.10, { BackgroundTransparency = 1 }):Play()
	end)
	Creator.AddSignal(CloseBtn.MouseButton1Click, function()
		SearchBarModule:Close(true)
	end)

	Creator.AddSignal(ClearBtn.MouseButton1Click, function()
		TextBox.Text = ""
		pcall(function()
			TextBox:CaptureFocus()
		end)
	end)

	Creator.AddSignal(TextBox:GetPropertyChangedSignal("Text"), function()
		SearchBarModule:Search(TextBox.Text)
	end)

	Creator.AddSignal(TextBox.FocusLost, function(enterPressed)
		if enterPressed and not isClosed and #rowItems > 0 and rowItems[selectedIdx] then
			executeItem(rowItems[selectedIdx].Item)
		end
	end)

	SearchBarModule:Open()

	return SearchBarModule
end

return SearchBar
