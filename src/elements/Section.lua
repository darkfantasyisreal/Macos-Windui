local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local Element = {}

function Element:New(Config)
	local isMac = Config.Window and Config.Window.IsMacOS
	local Section = {
		__type = "Section",
		Title = Config.Title or "Section",
		Desc = Config.Desc,
		Icon = Config.Icon,
		IconThemed = Config.IconThemed,
		TextXAlignment = Config.TextXAlignment or "Left",
		TextSize = Config.TextSize or (isMac and 15 or 19),
		DescTextSize = Config.DescTextSize or (isMac and 13 or 16),
		Box = Config.Box or false,
		BoxBorder = Config.BoxBorder or false,
		Linked = Config.Linked,
		FontWeight = Config.FontWeight or Enum.FontWeight.SemiBold,
		DescFontWeight = Config.DescFontWeight or (isMac and Enum.FontWeight.Regular or Enum.FontWeight.Medium),
		TextTransparency = Config.TextTransparency or 0.05,
		DescTextTransparency = Config.DescTextTransparency or 0.4,
		Opened = Config.Opened or false,
		UIElements = {},

		HeaderSize = isMac and 38 or 48,
		IconSize = isMac and 18 or 20,
		Padding = 10,

		Elements = {},

		Expandable = false,
	}

	local Icon
	local Main
	local UpdateTitleSize

	function Section:SetIcon(i)
		Section.Icon = i or nil
		if Icon then
			Icon:Destroy()
			Icon = nil
		end
		if i then
			Icon = Creator.Image(
				i,
				i .. ":" .. Section.Title,
				0,
				Config.Window.Folder,
				Section.__type,
				true,
				Section.IconThemed,
				"SectionIcon"
			)
			Icon.Size = UDim2.new(0, Section.IconSize, 0, Section.IconSize)
			Icon.LayoutOrder = -1
			if Main and Main:FindFirstChild("Outline") and Main.Outline:FindFirstChild("Top") then
				Icon.Parent = Main.Outline.Top
			end
		end
		if UpdateTitleSize then
			UpdateTitleSize()
		end
	end

	local ChevronIconData = Creator.Icon("sfsymbols:chevronDown") or Creator.Icon("chevron-down")
	local ChevronIconFrame = New("Frame", {
		Size = UDim2.new(0, Section.IconSize, 0, Section.IconSize),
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
				ImageTransparency = "SectionExpandIconTransparency",
				ImageColor3 = "SectionExpandIcon",
			},
		}),
	})

	if Section.Icon then
		Section:SetIcon(Section.Icon)
	end

	local TitleListLayout = New("UIListLayout", {
		FillDirection = "Vertical",
		HorizontalAlignment = Section.TextXAlignment,
		VerticalAlignment = "Center",
		Padding = UDim.new(0, 3),
	})

	local TitleContainer = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
	}, {
		TitleListLayout,
	})

	local TitleFrame, DescFrame

	local function createTitle(Text, Type)
		return New("TextLabel", {
			BackgroundTransparency = 1,
			TextXAlignment = Section.TextXAlignment,
			AutomaticSize = "Y",
			TextSize = Type == "Title" and Section.TextSize or Section.DescTextSize,
			TextTransparency = Type == "Title" and Section.TextTransparency or Section.DescTextTransparency,
			ThemeTag = {
				TextColor3 = "Text",
			},
			FontFace = Font.new(Creator.Font, Type == "Title" and Section.FontWeight or Section.DescFontWeight),
			Text = Text,
			Size = UDim2.new(1, 0, 0, 0),
			TextWrapped = true,
			Parent = TitleContainer,
		})
	end

	TitleFrame = createTitle(Section.Title, "Title")
	if Section.Desc then
		DescFrame = createTitle(Section.Desc, "Desc")
	end

	local function isGroupedMode()
		return (not Section.Box) and (Section.Linked ~= false)
	end

	local function isWin11Style()
		return Config.Window and Config.Window.IsWindows11 == true
	end

	UpdateTitleSize = function()
		local grouped = isGroupedMode()
		local iconSz = grouped and 12 or Section.IconSize
		local offset = 0
		if Icon then
			offset = offset - (iconSz + 8)
		end
		if ChevronIconFrame.Visible then
			offset = offset - (iconSz + 8)
		end
		TitleContainer.Size = UDim2.new(1, offset, 0, 0)
	end

	local TopPadding = not Section.Box and New("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 0),
		PaddingRight = UDim.new(0, 0),
	}) or nil

	local BoxTopPadding = Section.Box and New("UIPadding", {
		PaddingTop = UDim.new(
			0,
			Config.Window.ElementConfig.UIPadding + (Config.Window.NewElements and 4 or 0)
		),
		PaddingLeft = UDim.new(
			0,
			Config.Window.ElementConfig.UIPadding + (Config.Window.NewElements and 4 or 0)
		),
		PaddingRight = UDim.new(
			0,
			Config.Window.ElementConfig.UIPadding + (Config.Window.NewElements and 4 or 0)
		),
		PaddingBottom = UDim.new(
			0,
			Config.Window.ElementConfig.UIPadding + (Config.Window.NewElements and 4 or 0)
		),
	}) or nil

	local ContentStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Enabled = false,
		ThemeTag = {
			Color = "ElementBorder",
			Transparency = "ElementBorderTransparency",
		},
	})

	local ContentCorner = New("UICorner", {
		CornerRadius = UDim.new(0, isWin11Style() and 6 or 12),
	})

	local ContentGradient = New("UIGradient", {
		Name = "CardSurfaceGradient",
		Rotation = 90,
		Enabled = not isWin11Style(),
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#EEF1F8")),
		}),
	})

	local ContentList = New("UIListLayout", {
		FillDirection = "Vertical",
		Padding = UDim.new(0, Config.Tab.Gap),
		VerticalAlignment = "Top",
		SortOrder = "LayoutOrder",
	})

	local ContentFrame = New("Frame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		Name = "Content",
		Visible = false,
		ClipsDescendants = false,
		Position = UDim2.new(0, 0, 0, Section.HeaderSize + 10),
	}, {
		ContentCorner,
		ContentStroke,
		ContentGradient,
		Section.Box and New("UIPadding", {
			PaddingLeft = UDim.new(0, Config.Window.ElementConfig.UIPadding / 1.5),
			PaddingRight = UDim.new(0, Config.Window.ElementConfig.UIPadding / 1.5),
			PaddingBottom = UDim.new(0, Config.Window.ElementConfig.UIPadding / 1.5),
		}) or nil,
		ContentList,
	})

	local TopButton = New("TextButton", {
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		AutomaticSize = "Y",
		Text = "",
		Name = "Top",
	}, {
		BoxTopPadding or TopPadding,
		Icon,
		TitleContainer,
		New("UIListLayout", {
			Padding = UDim.new(0, 8),
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
		}),
		ChevronIconFrame,
	})

	if Section.Box then
		Main = Creator.NewRoundFrame(Config.Window.ElementConfig.UICorner, "Squircle", {
			Size = UDim2.new(1, 0, 0, Section.HeaderSize),
			BackgroundTransparency = 1,
			Parent = Config.Parent,
			AutomaticSize = "None",
			ThemeTag = {
				ImageTransparency = "SectionBoxBackgroundTransparency",
				ImageColor3 = "SectionBoxBackground",
			},
		}, {
			Creator.NewRoundFrame(Config.Window.ElementConfig.UICorner - 1, "SquircleOutline", {
				Size = UDim2.new(1, 0, 1, 0),
				ThemeTag = {
					ImageColor3 = "SectionBoxBorder",
				},
				ImageTransparency = Section.BoxBorder and 0.92 or 1,
				Name = "Outline",
				ClipsDescendants = true,
			}, {
				TopButton,
				ContentFrame,
			}),
		})
	else
		Main = New("Frame", {
			Size = UDim2.new(1, 0, 0, Section.HeaderSize),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = Config.Parent,
		}, {
			New("Frame", {
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Name = "Outline",
				ClipsDescendants = true,
			}, {
				TopButton,
				ContentFrame,
			}),
		})
	end

	Section.ElementFrame = Main

	local function getContentGap()
		return isGroupedMode() and 5 or 6
	end

	local function getLiveScale()
		if Creator.GetLiveScale then
			return Creator.GetLiveScale()
		end
		local live = Config.WindUI and Config.WindUI.UIScaleObj and Config.WindUI.UIScaleObj.Scale
		return math.max(live or Creator.UIScale or Config.UIScale or 1, 0.1)
	end

	local function getTopHeight()
		local grouped = isGroupedMode()
		local minHeaderH = grouped and 24 or 30
		local scale = getLiveScale()
		local padObj = BoxTopPadding or TopPadding
		local padY = padObj and (padObj.PaddingTop.Offset + padObj.PaddingBottom.Offset) or 0
		local titleH = TitleListLayout.AbsoluteContentSize.Y / scale
		local measuredTop = Main and Main:FindFirstChild("Outline") and Main.Outline:FindFirstChild("Top")
				and (Main.Outline.Top.AbsoluteSize.Y / scale)
			or 0
		local iconH = (Icon or ChevronIconFrame.Visible) and (grouped and 12 or Section.IconSize) or 0
		local contentBased = titleH > 0 and (math.max(titleH, iconH) + padY) or 0
		local best = math.max(measuredTop, contentBased)
		if best <= 0 then
			local est = TitleFrame.TextSize + 4 + (DescFrame and (DescFrame.TextSize + 7) or 0) + padY
			return math.max(minHeaderH, math.ceil(est))
		end
		return math.max(minHeaderH, math.ceil(best))
	end

	local function getContentHeight()
		local scale = getLiveScale()
		local padBottom = Section.Box and (Config.Window.ElementConfig.UIPadding / 1.5) or 0
		local listH = ContentList.AbsoluteContentSize.Y / scale
		if listH > 0 then
			return math.ceil(listH + padBottom)
		end
		return math.ceil(ContentFrame.AbsoluteSize.Y / scale)
	end

	local function syncSectionLayout(IsNotAnim)
		if not Main or not Main.Parent then
			return
		end
		local grouped = isGroupedMode()
		local topH = getTopHeight()
		local gap = getContentGap()
		ContentFrame.Position = UDim2.new(0, grouped and 1 or 0, 0, topH + gap)

		if Section.Expandable then
			if Section.Opened then
				Section:Open(IsNotAnim ~= false)
			else
				Section:Close(IsNotAnim ~= false)
			end
		else
			Main.Size = UDim2.new(Main.Size.X.Scale, Main.Size.X.Offset, 0, topH)
		end
	end

	local function hasOnlyControlBars()
		if #Section.Elements == 0 then
			return false
		end
		for _, el in ipairs(Section.Elements) do
			if not el or el.__type ~= "ControlBar" then
				return false
			end
		end
		return true
	end

	local function applySectionMacStyle()
		if not Main or not Main.Parent then
			return
		end
		local grouped = isGroupedMode()
		local win11 = isWin11Style()
		local onlyCB = hasOnlyControlBars()
		local useGroupedCard = grouped and Section.Expandable and not onlyCB
		local cardR = (Config.Window and Config.Window.ElementsRadius) or (win11 and 6 or 12)

		-- Header typography (MacOS System Settings caption vs Windows 11 Fluent section heading)
		TitleFrame.TextSize = grouped and (win11 and 12 or 12) or Section.TextSize
		TitleFrame.TextTransparency = grouped and (win11 and 0.24 or 0.36) or Section.TextTransparency
		if DescFrame then
			DescFrame.TextSize = grouped and 11 or Section.DescTextSize
			DescFrame.TextTransparency = grouped and 0.44 or Section.DescTextTransparency
		end
		if TopPadding then
			TopPadding.PaddingTop = UDim.new(0, grouped and 8 or 6)
			TopPadding.PaddingBottom = UDim.new(0, grouped and 3 or 6)
			TopPadding.PaddingLeft = UDim.new(0, grouped and (win11 and 4 or 8) or 0)
			TopPadding.PaddingRight = UDim.new(0, grouped and 8 or 0)
		end
		local chevSz = grouped and 11 or Section.IconSize
		ChevronIconFrame.Size = UDim2.fromOffset(chevSz, chevSz)
		local chevImg = ChevronIconFrame:FindFirstChildOfClass("ImageLabel")
		if chevImg then
			local defT = Creator.GetThemeProperty and Creator.GetThemeProperty("SectionExpandIconTransparency", Creator.Theme)
			chevImg.ImageTransparency = defT ~= nil and defT or 0.42
		end
		Main.Outline.Top.Size = UDim2.new(1, 0, 0, 0)
		Main.Outline.Top.AutomaticSize = "Y"

		-- Unified Linked Grouped Card in BOTH Classic & NewForm (never double-wrap standalone ControlBar pills!)
		if not Section.Box then
			ContentCorner.CornerRadius = UDim.new(0, cardR)
			ContentStroke.Enabled = useGroupedCard
			ContentStroke.Parent = useGroupedCard and ContentFrame or nil
			ContentCorner.Parent = useGroupedCard and ContentFrame or nil
			ContentGradient.Enabled = useGroupedCard and (not win11)
			ContentFrame.ClipsDescendants = useGroupedCard
			ContentList.Padding = UDim.new(0, useGroupedCard and 0 or (onlyCB and 8 or Config.Tab.Gap))
			ContentFrame.Size = UDim2.new(1, useGroupedCard and -2 or 0, 0, 0)
			if useGroupedCard then
				local bgT = Creator.GetThemeProperty("ElementBackgroundTransparency", Creator.Theme)
				ContentFrame.BackgroundTransparency = bgT ~= nil and bgT or 0.08
				Creator.SetThemeTag(ContentFrame, {
					BackgroundColor3 = "ElementBackground",
					BackgroundTransparency = "ElementBackgroundTransparency",
				}, 0)
			else
				if Creator.Objects and Creator.Objects[ContentFrame] then
					Creator.Objects[ContentFrame] = nil
				end
				ContentFrame.BackgroundTransparency = 1
			end
		end

		UpdateTitleSize()
		syncSectionLayout(true)
		task.defer(function()
			if Main and Main.Parent then
				syncSectionLayout(true)
			end
		end)
	end

	Creator.AddSignal(Main.Outline.Top:GetPropertyChangedSignal("AbsoluteSize"), function()
		syncSectionLayout(true)
	end)

	Creator.AddSignal(TitleListLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		syncSectionLayout(true)
	end)

	local ElementsModule = Config.ElementsModule

	local lastOnlyControlBars = false
	ElementsModule.Load(Section, ContentFrame, ElementsModule.Elements, Config.Window, Config.WindUI, function()
		if not Section.Expandable then
			Section.Expandable = true
			ChevronIconFrame.Visible = true
			ContentFrame.Visible = true
			UpdateTitleSize()
			lastOnlyControlBars = hasOnlyControlBars()
			applySectionMacStyle()
		else
			local curOnlyCB = hasOnlyControlBars()
			if curOnlyCB ~= lastOnlyControlBars then
				lastOnlyControlBars = curOnlyCB
				applySectionMacStyle()
			end
		end
	end, ElementsModule, Config.UIScale, Config.Tab)

	UpdateTitleSize()

	local disconnectLayout = nil
	if Config.Window and Config.Window.OnLayoutModeChanged then
		disconnectLayout = Config.Window:OnLayoutModeChanged(function()
			applySectionMacStyle()
		end)
	end

	local disconnectStyle = nil
	if Config.Window and Config.Window.OnStyleChanged then
		disconnectStyle = Config.Window:OnStyleChanged(function()
			applySectionMacStyle()
		end)
	end

	local disconnectTheme = nil
	if Creator.OnThemeChange then
		disconnectTheme = Creator:OnThemeChange(function()
			applySectionMacStyle()
		end)
	end

	local tabVisConn = nil
	local tabContainer = Config.Tab and ((Config.Tab.UIElements and Config.Tab.UIElements.ContainerFrame) or Config.Tab.ContainerFrame)
	if tabContainer and tabContainer.GetPropertyChangedSignal then
		tabVisConn = Creator.AddSignal(tabContainer:GetPropertyChangedSignal("Visible"), function()
			if tabContainer.Visible and Main and Main.Parent then
				applySectionMacStyle()
				task.defer(function()
					if Main and Main.Parent and Section.Expandable and Section.Opened then
						Section:Open(true)
					end
				end)
			end
		end)
	end

	function Section:SetTitle(Title)
		Section.Title = Title
		TitleFrame.Text = Title
		syncSectionLayout(true)
		task.defer(function()
			syncSectionLayout(true)
		end)
	end

	function Section:SetDesc(Desc)
		Section.Desc = Desc
		if not DescFrame then
			DescFrame = createTitle(Desc, "Desc")
		end
		DescFrame.Text = Desc
		applySectionMacStyle()
	end

	function Section:Destroy()
		if disconnectLayout then
			disconnectLayout()
			disconnectLayout = nil
		end
		if disconnectStyle then
			disconnectStyle()
			disconnectStyle = nil
		end
		if disconnectTheme then
			if typeof(disconnectTheme) == "table" and disconnectTheme.Disconnect then
				pcall(function()
					disconnectTheme:Disconnect()
				end)
			elseif typeof(disconnectTheme) == "function" then
				pcall(disconnectTheme)
			end
			disconnectTheme = nil
		end
		if tabVisConn then
			pcall(function()
				tabVisConn:Disconnect()
			end)
			tabVisConn = nil
		end
		for i = #Section.Elements, 1, -1 do
			local element = Section.Elements[i]
			if element and element.Destroy then
				element:Destroy()
			end
		end
		table.clear(Section.Elements)

		if ContentStroke then
			ContentStroke:Destroy()
		end
		if ContentCorner then
			ContentCorner:Destroy()
		end
		if Main then
			Main:Destroy()
			Main = nil
		end
	end

	local animToken = 0

	function Section:Open(IsNotAnim)
		if Section.Expandable and Main and Main.Parent then
			Section.Opened = true
			animToken = animToken + 1
			local tok = animToken
			ContentFrame.Visible = true
			local topH = getTopHeight()
			local gap = getContentGap()
			local extraPad = isGroupedMode() and 4 or 0
			ContentFrame.Position = UDim2.new(0, isGroupedMode() and 1 or 0, 0, topH + gap)
			local targetH = topH + getContentHeight() + gap + extraPad
			if IsNotAnim then
				Main.Outline.ClipsDescendants = false
				Main.Size = UDim2.new(Main.Size.X.Scale, Main.Size.X.Offset, 0, targetH)
				ChevronIconFrame.ImageLabel.Rotation = 180
			else
				Main.Outline.ClipsDescendants = true
				Tween(Main, 0.33, {
					Size = UDim2.new(Main.Size.X.Scale, Main.Size.X.Offset, 0, targetH),
				}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

				Tween(
					ChevronIconFrame.ImageLabel,
					0.2,
					{ Rotation = 180 },
					Enum.EasingStyle.Quint,
					Enum.EasingDirection.Out
				):Play()

				task.delay(0.35, function()
					if animToken == tok and Section.Opened and Main and Main.Parent and Main:FindFirstChild("Outline") then
						Main.Outline.ClipsDescendants = false
					end
				end)
			end
		end
	end
	function Section:Close(IsNotAnim)
		if Section.Expandable and Main and Main.Parent then
			Section.Opened = false
			animToken = animToken + 1
			local tok = animToken
			Main.Outline.ClipsDescendants = true
			local targetH = getTopHeight()
			if IsNotAnim then
				Main.Size = UDim2.new(Main.Size.X.Scale, Main.Size.X.Offset, 0, targetH)
				ChevronIconFrame.ImageLabel.Rotation = 0
				ContentFrame.Visible = false
			else
				Tween(Main, 0.26, {
					Size = UDim2.new(Main.Size.X.Scale, Main.Size.X.Offset, 0, targetH),
				}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(
					ChevronIconFrame.ImageLabel,
					0.2,
					{ Rotation = 0 },
					Enum.EasingStyle.Quint,
					Enum.EasingDirection.Out
				):Play()
				task.delay(0.28, function()
					if animToken == tok and not Section.Opened and ContentFrame and ContentFrame.Parent then
						ContentFrame.Visible = false
					end
				end)
			end
		end
	end

	Creator.AddSignal(Main.Outline.Top.MouseButton1Click, function()
		if Section.Expandable then
			if Section.Opened then
				Section:Close()
			else
				Section:Open()
			end
		end
	end)

	Creator.AddSignal(ContentList:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		if Section.Opened then
			Section:Open(true)
		else
			Section:Close(true)
		end
	end)

	task.defer(function()
		if not Main or not Main.Parent then
			return
		end
		if Section.Expandable then
			ContentFrame.Visible = true
		end
		applySectionMacStyle()
		if Section.Expandable then
			if Section.Opened then
				Section:Open(true)
			else
				Section:Close(true)
			end
		end
	end)

	return Section.__type, Section
end

return Element
