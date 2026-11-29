local OpenButton = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

function OpenButton.New(Window)
	local OpenButtonMain = {
		Button = nil,
		Container = nil,
		OnRestoreCallback = nil,
		OnSearchCallback = nil,
		BaseScale = 1,
		OnlyIcon = false,
		SearchEnabled = not Window.HideSearchBar,
		_visible = false,
	}

	local Icon = nil

	local cleanInitTitle = tostring(Window.Title or "W"):gsub("<[^>]+>", "")
	local monogramChar = string.upper(string.sub(cleanInitTitle, 1, 1))
	if monogramChar == "" then
		monogramChar = "W"
	end

	local Monogram = New("TextLabel", {
		Name = "Monogram",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = monogramChar,
		TextSize = 14,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		TextXAlignment = "Center",
		TextYAlignment = "Center",
		Visible = (Window.Icon == nil or Window.Icon == ""),
		ThemeTag = {
			TextColor3 = "Text",
		},
	})

	local AppTileScale = New("UIScale", { Scale = 1 })

	-- Zone 1: Clean App Icon Tile (transparent icon background, zero running dot)
	local AppTile = New("TextButton", {
		Name = "AppTile",
		Size = UDim2.fromOffset(32, 32),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		LayoutOrder = 1,
		ThemeTag = {
			BackgroundColor3 = "Text",
		},
	}, {
		AppTileScale,
		New("UICorner", { CornerRadius = UDim.new(0, 9) }),
		Monogram,
	})

	-- macOS Dock vertical hairline separator between App zone and Utility zone
	local DockDivider = New("Frame", {
		Name = "DockDivider",
		Size = UDim2.fromOffset(1, 20),
		BorderSizePixel = 0,
		LayoutOrder = 2,
		ThemeTag = {
			BackgroundColor3 = "WindowDivider",
			BackgroundTransparency = "WindowDividerTransparency",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	-- Zone 2A: Compact Minimized Window Chip (Title + maximize-2 glyph)
	local Title = New("TextLabel", {
		Name = "Title",
		Text = Window.Title or "WindUI",
		TextSize = 12,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		BackgroundTransparency = 1,
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 1, 0),
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
		LayoutOrder = 1,
		ThemeTag = {
			TextColor3 = "Text",
		},
	}, {
		New("UISizeConstraint", {
			MaxSize = Vector2.new(132, 30),
		}),
	})

	local function resolveMacIcon(sfName, lucideFallback)
		if Creator.Icon(sfName) then
			return sfName
		end
		return lucideFallback
	end

	local RestoreIcon = Creator.Image(
		resolveMacIcon("sfsymbols:arrowUpLeftAndArrowDownRight", "maximize-2"),
		"DockRestore",
		0,
		Window.Folder,
		"OpenButton",
		true,
		false,
		"Icon"
	)
	RestoreIcon.Size = UDim2.fromOffset(12, 12)
	RestoreIcon.LayoutOrder = 2
	if RestoreIcon:FindFirstChild("ImageLabel") then
		RestoreIcon.ImageLabel.ImageTransparency = 0.25
	end

	local RestoreChipScale = New("UIScale", { Scale = 1 })

	-- Named "TextButton" for backward compatibility with legacy Window wiring
	local RestoreChip = New("TextButton", {
		Name = "TextButton",
		Size = UDim2.new(0, 0, 0, 30),
		AutomaticSize = "X",
		BackgroundTransparency = 0.93,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		LayoutOrder = 3,
		ThemeTag = {
			BackgroundColor3 = "Text",
		},
	}, {
		RestoreChipScale,
		New("UICorner", { CornerRadius = UDim.new(0, 8) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.91,
			ThemeTag = { Color = "Outline" },
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 6),
		}),
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 9),
			PaddingRight = UDim.new(0, 8),
		}),
		Title,
		RestoreIcon,
	})

	-- Zone 2B: Quick Spotlight Search Button
	local SearchIcon = Creator.Image(
		resolveMacIcon("sfsymbols:magnifyingglass", "search"),
		"DockSearch",
		0,
		Window.Folder,
		"OpenButton",
		true,
		false,
		"Icon"
	)
	SearchIcon.Size = UDim2.fromOffset(14, 14)
	SearchIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	SearchIcon.Position = UDim2.new(0.5, 0, 0.5, 0)

	local SearchBtnScale = New("UIScale", { Scale = 1 })

	local SearchBtn = New("TextButton", {
		Name = "SearchButton",
		Size = UDim2.fromOffset(30, 30),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		Visible = OpenButtonMain.SearchEnabled,
		LayoutOrder = 4,
		ThemeTag = {
			BackgroundColor3 = "Text",
		},
	}, {
		SearchBtnScale,
		New("UICorner", { CornerRadius = UDim.new(0, 8) }),
		SearchIcon,
	})

	local Container = New("Frame", {
		Name = "MacMiniDockContainer",
		Size = UDim2.fromOffset(0, 0),
		AutomaticSize = "XY",
		Position = UDim2.new(0.5, 0, 1, -30),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = Window.Parent,
		BackgroundTransparency = 1,
		Active = true,
		Visible = false,
		ZIndex = 99,
	})

	local DockScale = New("UIScale", {
		Scale = 1,
	})

	local StrokeGradient = New("UIGradient", {
		Enabled = false,
		Color = ColorSequence.new(Color3.fromHex("0A84FF"), Color3.fromHex("5E5CE6")),
	})

	local ButtonStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		ThemeTag = {
			Color = "WindowBorder",
		},
		Transparency = 0.78,
	}, {
		StrokeGradient,
	})

	local DockCorner = New("UICorner", {
		CornerRadius = UDim.new(0, 14),
	})

	local DockPadding = New("UIPadding", {
		PaddingLeft = UDim.new(0, 7),
		PaddingRight = UDim.new(0, 7),
	})

	local DockLayout = New("UIListLayout", {
		Padding = UDim.new(0, 7),
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		HorizontalAlignment = "Center",
		SortOrder = "LayoutOrder",
	})

	local Button = New("Frame", {
		Name = "MacMiniDock",
		Size = UDim2.new(0, 0, 0, 44),
		AutomaticSize = "X",
		Parent = Container,
		Active = true,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		ZIndex = 99,
		ThemeTag = {
			BackgroundColor3 = "DialogBackground",
		},
	}, {
		DockScale,
		DockCorner,
		ButtonStroke,
		DockLayout,
		DockPadding,
		AppTile,
		DockDivider,
		RestoreChip,
		SearchBtn,
	})

	OpenButtonMain.Container = Container
	OpenButtonMain.Button = Button

	local function refreshZoneVisibility()
		local onlyIcon = OpenButtonMain.OnlyIcon == true
		DockDivider.Visible = not onlyIcon
		RestoreChip.Visible = not onlyIcon
		SearchBtn.Visible = (not onlyIcon) and (OpenButtonMain.SearchEnabled == true)
		if onlyIcon then
			DockPadding.PaddingLeft = UDim.new(0, 6)
			DockPadding.PaddingRight = UDim.new(0, 6)
			DockLayout.Padding = UDim.new(0, 0)
		else
			DockPadding.PaddingLeft = UDim.new(0, 7)
			DockPadding.PaddingRight = UDim.new(0, 7)
			DockLayout.Padding = UDim.new(0, 7)
		end
	end

	function OpenButtonMain:SetIcon(newIcon)
		if Icon then
			Icon:Destroy()
			Icon = nil
		end
		if newIcon and newIcon ~= "" then
			Icon = Creator.Image(
				newIcon,
				Window.Title or "WindUI",
				0,
				Window.Folder,
				"OpenButton",
				true,
				Window.IconThemed
			)
			Icon.Size = UDim2.fromOffset(18, 18)
			Icon.AnchorPoint = Vector2.new(0.5, 0.5)
			Icon.Position = UDim2.new(0.5, 0, 0.5, 0)
			Icon.Parent = AppTile
			Monogram.Visible = false
		else
			Monogram.Visible = true
		end
	end

	if Window.Icon then
		OpenButtonMain:SetIcon(Window.Icon)
	end

	-- Whole-dock smooth drag with 6px click-vs-drag threshold (zero ugly grip handle)
	local dragStartedPos = nil
	local movedDuringPress = false
	local DragModule = Creator.Drag(Container, { Button, AppTile, RestoreChip, SearchBtn }, function(isDragging)
		if isDragging then
			dragStartedPos = Container.Position
			movedDuringPress = false
		elseif dragStartedPos then
			local dx = Container.Position.X.Offset - dragStartedPos.X.Offset
			local dy = Container.Position.Y.Offset - dragStartedPos.Y.Offset
			movedDuringPress = (dx * dx + dy * dy) > 36
		end
	end)

	local function consumeTap()
		if movedDuringPress then
			movedDuringPress = false
			return false
		end
		return true
	end

	-- Subtle tactile hover & press states
	Creator.AddSignal(AppTile.MouseEnter, function()
		Tween(AppTile, 0.12, { BackgroundTransparency = 0.91 }):Play()
		Tween(AppTileScale, 0.14, { Scale = 1.06 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end)
	Creator.AddSignal(AppTile.MouseLeave, function()
		Tween(AppTile, 0.12, { BackgroundTransparency = 1 }):Play()
		Tween(AppTileScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end)
	Creator.AddSignal(AppTile.MouseButton1Down, function()
		Tween(AppTileScale, 0.08, { Scale = 0.92 }):Play()
	end)
	Creator.AddSignal(AppTile.InputEnded, function()
		Tween(AppTileScale, 0.14, { Scale = 1 }):Play()
	end)

	Creator.AddSignal(RestoreChip.MouseEnter, function()
		Tween(RestoreChip, 0.12, { BackgroundTransparency = 0.86 }):Play()
	end)
	Creator.AddSignal(RestoreChip.MouseLeave, function()
		Tween(RestoreChip, 0.12, { BackgroundTransparency = 0.93 }):Play()
	end)
	Creator.AddSignal(RestoreChip.MouseButton1Down, function()
		Tween(RestoreChipScale, 0.08, { Scale = 0.96 }):Play()
	end)
	Creator.AddSignal(RestoreChip.InputEnded, function()
		Tween(RestoreChipScale, 0.14, { Scale = 1 }):Play()
	end)

	Creator.AddSignal(SearchBtn.MouseEnter, function()
		Tween(SearchBtn, 0.12, { BackgroundTransparency = 0.91 }):Play()
	end)
	Creator.AddSignal(SearchBtn.MouseLeave, function()
		Tween(SearchBtn, 0.12, { BackgroundTransparency = 1 }):Play()
	end)
	Creator.AddSignal(SearchBtn.MouseButton1Down, function()
		Tween(SearchBtnScale, 0.08, { Scale = 0.92 }):Play()
	end)
	Creator.AddSignal(SearchBtn.InputEnded, function()
		Tween(SearchBtnScale, 0.14, { Scale = 1 }):Play()
	end)

	-- Restore trigger on AppTile & RestoreChip; Quick Spotlight Search on SearchBtn
	local function triggerRestore()
		if not consumeTap() then
			return
		end
		if OpenButtonMain.OnRestoreCallback then
			Creator.SafeCallback(OpenButtonMain.OnRestoreCallback)
		elseif Window and Window.Open then
			Window:Open()
		end
	end

	Creator.AddSignal(AppTile.MouseButton1Click, triggerRestore)
	Creator.AddSignal(RestoreChip.MouseButton1Click, triggerRestore)

	Creator.AddSignal(SearchBtn.MouseButton1Click, function()
		if not consumeTap() then
			return
		end
		if OpenButtonMain.OnSearchCallback then
			Creator.SafeCallback(OpenButtonMain.OnSearchCallback)
		elseif Window and Window.Open then
			Window:Open()
		end
	end)

	function OpenButtonMain:OnRestore(fn)
		OpenButtonMain.OnRestoreCallback = fn
	end

	function OpenButtonMain:OnSearch(fn)
		OpenButtonMain.OnSearchCallback = fn
	end

	function OpenButtonMain:GetAnchorPosition()
		return Container.Position
	end

	local visToken = 0
	function OpenButtonMain:Visible(v, instant)
		local target = v and true or false
		OpenButtonMain._visible = target
		visToken = visToken + 1
		local myToken = visToken

		if target then
			Container.Visible = true
			if instant then
				DockScale.Scale = OpenButtonMain.BaseScale
				Button.BackgroundTransparency = 0.08
				ButtonStroke.Transparency = 0.78
			else
				DockScale.Scale = OpenButtonMain.BaseScale * 0.84
				Button.BackgroundTransparency = 0.45
				ButtonStroke.Transparency = 1
				Tween(DockScale, 0.24, { Scale = OpenButtonMain.BaseScale }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
				Tween(Button, 0.18, { BackgroundTransparency = 0.08 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(ButtonStroke, 0.18, { Transparency = 0.78 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
		else
			if instant or not Container.Visible then
				Container.Visible = false
				DockScale.Scale = OpenButtonMain.BaseScale
			else
				Tween(DockScale, 0.14, { Scale = OpenButtonMain.BaseScale * 0.86 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
				Tween(Button, 0.14, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
				Tween(ButtonStroke, 0.12, { Transparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
				task.delay(0.15, function()
					if visToken == myToken and not OpenButtonMain._visible then
						Container.Visible = false
					end
				end)
			end
		end
	end

	function OpenButtonMain:SetScale(scale)
		OpenButtonMain.BaseScale = scale or 1
		DockScale.Scale = OpenButtonMain.BaseScale
	end

	function OpenButtonMain:Edit(OpenButtonConfig)
		OpenButtonConfig = OpenButtonConfig or {}

		if OpenButtonConfig.Enabled ~= nil then
			Window.IsOpenButtonEnabled = OpenButtonConfig.Enabled
		end

		if OpenButtonConfig.OnlyMobile ~= nil then
			Window.OpenButtonOnlyMobile = OpenButtonConfig.OnlyMobile
		end

		if OpenButtonConfig.Draggable ~= nil and DragModule then
			DragModule:Set(OpenButtonConfig.Draggable)
		end

		if OpenButtonConfig.Position and Container then
			Container.Position = OpenButtonConfig.Position
		end

		if OpenButtonConfig.OnlyIcon ~= nil then
			OpenButtonMain.OnlyIcon = OpenButtonConfig.OnlyIcon == true
		end

		if OpenButtonConfig.SearchButton ~= nil then
			OpenButtonMain.SearchEnabled = OpenButtonConfig.SearchButton == true
		end

		refreshZoneVisibility()

		if Title and OpenButtonConfig.Title then
			Title.Text = OpenButtonConfig.Title
			Creator:ChangeTranslationKey(Title, OpenButtonConfig.Title)
			local ch = string.upper(string.sub(tostring(OpenButtonConfig.Title):gsub("<[^>]+>", ""), 1, 1))
			if ch ~= "" then
				Monogram.Text = ch
			end
		end

		if OpenButtonConfig.Icon ~= nil then
			OpenButtonMain:SetIcon(OpenButtonConfig.Icon)
		end

		if OpenButtonConfig.CornerRadius then
			DockCorner.CornerRadius = OpenButtonConfig.CornerRadius
		end

		if OpenButtonConfig.StrokeThickness ~= nil then
			ButtonStroke.Thickness = OpenButtonConfig.StrokeThickness
			ButtonStroke.Enabled = OpenButtonConfig.StrokeThickness > 0
		end

		if OpenButtonConfig.Scale ~= nil then
			OpenButtonMain:SetScale(OpenButtonConfig.Scale)
		end

		if OpenButtonConfig.Color then
			StrokeGradient.Color = OpenButtonConfig.Color
			StrokeGradient.Enabled = true
			ButtonStroke.Color = Color3.fromRGB(255, 255, 255)
			ButtonStroke.Transparency = 0.25
		end
	end

	refreshZoneVisibility()
	return OpenButtonMain
end

return OpenButton