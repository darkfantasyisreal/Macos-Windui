local Section = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local TabModule = require("./Tab")

function Section.New(SectionConfig, Parent, Folder, UIScale, Window)
	local isMac = Window and Window.IsMacOS == true
	local SectionModule = {
		Title = SectionConfig.Title or "Section",
		Icon = SectionConfig.Icon,
		IconThemed = SectionConfig.IconThemed,
		Opened = SectionConfig.Opened or false,
		IconOnly = false,
		_savedOpened = nil,

		HeaderSize = isMac and 30 or 42,
		DividerHeaderSize = 14,
		IconSize = isMac and 14 or 18,

		Expandable = false,
	}

	local IconFrame
	if SectionModule.Icon then
		IconFrame = Creator.Image(
			SectionModule.Icon,
			SectionModule.Icon,
			0,
			Folder,
			"Section",
			true,
			SectionModule.IconThemed,
			"TabSectionIcon"
		)

		IconFrame.Size = UDim2.new(0, SectionModule.IconSize, 0, SectionModule.IconSize)
		IconFrame.ImageLabel.ImageTransparency = 0.35
	end

	local ChevronIconData = Creator.Icon("chevron-down")
	local ChevronIconFrame = New("Frame", {
		Size = UDim2.new(0, SectionModule.IconSize, 0, SectionModule.IconSize),
		BackgroundTransparency = 1,
		Visible = false,
	}, {
		New("ImageLabel", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			Image = ChevronIconData and ChevronIconData[1],
			ImageRectSize = ChevronIconData and ChevronIconData[2] and ChevronIconData[2].ImageRectSize,
			ImageRectOffset = ChevronIconData and ChevronIconData[2] and ChevronIconData[2].ImageRectPosition,
			ThemeTag = {
				ImageColor3 = "Icon",
			},
			ImageTransparency = 0.22,
		}),
	})

	local HeaderBtn = New("TextButton", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, SectionModule.HeaderSize),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = 1,
	}, {
		IconFrame,
		New("TextLabel", {
			Text = SectionModule.Title,
			TextXAlignment = "Left",
			Size = UDim2.new(
				1,
				IconFrame and (-SectionModule.IconSize - 8) * 2 or (-SectionModule.IconSize - 8),
				1,
				0
			),
			ThemeTag = {
				TextColor3 = "Text",
			},
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			TextSize = isMac and 12 or 14,
			BackgroundTransparency = 1,
			TextTransparency = isMac and 0.48 or 0.7,
			TextWrapped = true,
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 8),
		}),
		ChevronIconFrame,
		New("UIPadding", {
			PaddingLeft = UDim.new(0, isMac and 9 or 11),
			PaddingRight = UDim.new(0, isMac and 10 or 11),
		}),
	})

	-- Authentic macOS subtle horizontal hairline divider shown in Icon-Only sidebar mode
	local MacDividerBar = New("Frame", {
		Name = "Hairline",
		Size = UDim2.fromOffset(26, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BorderSizePixel = 0,
		ThemeTag = {
			BackgroundColor3 = "WindowDivider",
			BackgroundTransparency = "WindowDividerTransparency",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	local IconOnlyDivider = New("Frame", {
		Name = "MacSectionDivider",
		Size = UDim2.new(1, 0, 0, SectionModule.DividerHeaderSize),
		BackgroundTransparency = 1,
		Visible = false,
		LayoutOrder = 2,
	}, {
		MacDividerBar,
	})

	local ContentLayout = New("UIListLayout", {
		FillDirection = "Vertical",
		Padding = UDim.new(0, isMac and 3 or Window.Gap),
		VerticalAlignment = "Top",
		HorizontalAlignment = "Left",
	})

	local ContentFrame = New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		Name = "Content",
		Visible = true,
		LayoutOrder = 3,
	}, {
		ContentLayout,
	})

	local SectionFrame = New("Frame", {
		Name = "SidebarSection_" .. tostring(SectionModule.Title),
		Size = UDim2.new(1, 0, 0, SectionModule.HeaderSize),
		BackgroundTransparency = 1,
		Parent = Parent,
		ClipsDescendants = true,
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 0),
		}),
		HeaderBtn,
		IconOnlyDivider,
		ContentFrame,
	})

	SectionModule.UIElements = {
		Main = SectionFrame,
		Header = HeaderBtn,
		Divider = IconOnlyDivider,
		Content = ContentFrame,
	}

	local function getLiveScale()
		if Creator.GetLiveScale then
			return Creator.GetLiveScale()
		end
		return math.max(Creator.UIScale or UIScale or 1, 0.1)
	end

	local function hasVisibleSiblingBefore()
		if not Parent then
			return true
		end
		for _, child in ipairs(Parent:GetChildren()) do
			if child == SectionFrame then
				return false
			end
			if child:IsA("GuiObject") and child.Visible then
				return true
			end
		end
		return false
	end

	local function getActiveHeaderHeight()
		if SectionModule.IconOnly then
			local showDiv = hasVisibleSiblingBefore()
			IconOnlyDivider.Visible = showDiv
			return showDiv and SectionModule.DividerHeaderSize or 0
		end
		IconOnlyDivider.Visible = false
		return SectionModule.HeaderSize
	end

	local function updateSectionHeight(animate)
		local hdrH = getActiveHeaderHeight()

		if SectionModule.IconOnly then
			SectionFrame.ClipsDescendants = false
			SectionFrame.AutomaticSize = Enum.AutomaticSize.Y
			SectionFrame.Size = UDim2.new(1, 0, 0, 0)
			return
		end

		SectionFrame.AutomaticSize = Enum.AutomaticSize.None
		SectionFrame.ClipsDescendants = true

		local targetH = hdrH
		if SectionModule.Expandable and SectionModule.Opened then
			local contentHeight = ContentLayout.AbsoluteContentSize.Y / getLiveScale()
			targetH = hdrH + contentHeight + 2
		end

		local targetSize = UDim2.new(1, 0, 0, targetH)
		if animate then
			Tween(SectionFrame, 0.24, { Size = targetSize }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		else
			SectionFrame.Size = targetSize
		end
	end

	function SectionModule:Tab(TabConfig)
		if not SectionModule.Expandable then
			SectionModule.Expandable = true
			ChevronIconFrame.Visible = true
		end
		TabConfig.Parent = ContentFrame
		local tab = TabModule.New(TabConfig, getLiveScale())
		if SectionModule.IconOnly or SectionModule.Opened then
			task.defer(function()
				updateSectionHeight(false)
			end)
		end
		return tab
	end

	function SectionModule:Open()
		if SectionModule.Expandable then
			SectionModule.Opened = true
			updateSectionHeight(true)
			Tween(ChevronIconFrame.ImageLabel, 0.16, { Rotation = 180 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end

	function SectionModule:Close()
		if SectionModule.Expandable and not SectionModule.IconOnly then
			SectionModule.Opened = false
			updateSectionHeight(true)
			Tween(ChevronIconFrame.ImageLabel, 0.16, { Rotation = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end

	function SectionModule:SetIconOnly(iconOnly)
		local isCompact = iconOnly and true or false
		if SectionModule.IconOnly == isCompact then
			updateSectionHeight(false)
			return SectionModule
		end
		SectionModule.IconOnly = isCompact

		if isCompact then
			SectionModule._savedOpened = SectionModule.Opened
			HeaderBtn.Visible = false
			ContentLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			ContentLayout.Padding = UDim.new(0, 4)
		else
			HeaderBtn.Visible = true
			IconOnlyDivider.Visible = false
			ContentLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			ContentLayout.Padding = UDim.new(0, isMac and 3 or Window.Gap)
			if SectionModule._savedOpened ~= nil then
				SectionModule.Opened = SectionModule._savedOpened
				SectionModule._savedOpened = nil
			end
			Tween(
				ChevronIconFrame.ImageLabel,
				0.16,
				{ Rotation = SectionModule.Opened and 180 or 0 },
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			):Play()
		end

		updateSectionHeight(false)
		task.defer(function()
			updateSectionHeight(true)
		end)
		return SectionModule
	end

	Creator.AddSignal(HeaderBtn.MouseButton1Click, function()
		if SectionModule.Expandable and not SectionModule.IconOnly then
			if SectionModule.Opened then
				SectionModule:Close()
			else
				SectionModule:Open()
			end
		end
	end)

	Creator.AddSignal(ContentLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		if SectionModule.Opened or SectionModule.IconOnly then
			updateSectionHeight(not SectionModule.IconOnly)
		end
	end)

	if Window then
		Window.Sections = Window.Sections or {}
		table.insert(Window.Sections, SectionModule)
	end

	if Window and Window.SidebarMode == "IconOnly" then
		SectionModule:SetIconOnly(true)
	elseif SectionModule.Opened then
		task.spawn(function()
			task.wait()
			SectionModule:Open()
		end)
	end

	return SectionModule
end

return Section