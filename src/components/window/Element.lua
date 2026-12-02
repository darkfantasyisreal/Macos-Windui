local Creator = require("../../modules/Creator")
local DynamicShapeModule = require("../../modules/DynamicShape")
local New = Creator.New
local NewRoundFrame = Creator.NewRoundFrame
local Tween = Creator.Tween

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))

local TagModule = require("../ui/Tag")

local function resolveElementColor(colorValue)
	if typeof(colorValue) == "Color3" then
		return colorValue
	elseif typeof(colorValue) == "string" then
		if string.sub(colorValue, 1, 1) == "#" then
			local ok, parsed = pcall(Color3.fromHex, colorValue)
			if ok then
				return parsed
			end
		elseif Creator.Colors[colorValue] then
			return Color3.fromHex(Creator.Colors[colorValue])
		end
	end
	return nil
end

local function Color3ToHSB(color)
	local r, g, b = color.R, color.G, color.B
	local max = math.max(r, g, b)
	local min = math.min(r, g, b)
	local delta = max - min

	local h = 0
	if delta ~= 0 then
		if max == r then
			h = (g - b) / delta % 6
		elseif max == g then
			h = (b - r) / delta + 2
		else
			h = (r - g) / delta + 4
		end
		h = h * 60
	else
		h = 0
	end

	local s = (max == 0) and 0 or (delta / max)
	local v = max

	return {
		h = math.floor(h + 0.5),
		s = s,
		b = v,
	}
end

local function GetPerceivedBrightness(color)
	local r = color.R
	local g = color.G
	local b = color.B
	return 0.299 * r + 0.587 * g + 0.114 * b
end

local function GetTextColorForHSB(color)
	local hsb = Color3ToHSB(color)
	local h = hsb.h
	if GetPerceivedBrightness(color) > 0.5 then
		return Color3.fromHSV(h / 360, 0, 0.05)
	else
		return Color3.fromHSV(h / 360, 0, 0.98)
	end
end

return function(Config)
	local isMac = Config.Window and Config.Window.IsMacOS == true
	local Element = {
		Title = Config.Title,
		Desc = Config.Desc or nil,
		Hover = Config.Hover,
		Thumbnail = Config.Thumbnail,
		ThumbnailSize = Config.ThumbnailSize or 80,
		Image = Config.Image,
		IconThemed = Config.IconThemed or false,
		ImageSize = Config.ImageSize or 30,
		Color = Config.Color,
		Scalable = Config.Scalable,
		Parent = Config.Parent,
		Justify = Config.Justify or "Between", -- Center or Between
		UIPadding = Config.Window.ElementConfig.UIPadding,
		UICorner = Config.Window.ElementConfig.UICorner,
		Size = Config.Size or "Default", -- Small, Default, Large
		Tags = Config.Tags or {},
		UIElements = {},

		Index = Config.Index,
	}

	local resolvedColor = resolveElementColor(Element.Color)

	local AddPaddingX = Element.Size == "Small" and -4 or Element.Size == "Large" and 4 or 0
	local AddPaddingY = Element.Size == "Small" and -4 or Element.Size == "Large" and 4 or 0

	local ImageSize = Element.ImageSize
	local ThumbnailSize = Element.ThumbnailSize
	local CanHover = true
	local Hovering = false
	local flatHoverTween = nil
	local hoverTween = nil
	local hoverOutlineTween = nil

	local IconOffset = 0

	local ThumbnailFrame
	local ImageFrame
	if Element.Thumbnail then
		ThumbnailFrame = Creator.Image(
			Element.Thumbnail,
			Element.Title,
			math.max(4, Config.Window.NewElements and Element.UICorner - 4 or (Element.UICorner - 4)),
			Config.Window.Folder,
			"Thumbnail",
			false,
			Element.IconThemed
		)
		ThumbnailFrame.Size = UDim2.new(1, 0, 0, ThumbnailSize)
	end
	if Element.Image then
		ImageFrame = Creator.Image(
			Element.Image,
			Element.Title,
			math.max(4, Config.Window.NewElements and Element.UICorner - 4 or (Element.UICorner - 4)),
			Config.Window.Folder,
			"Image",
			Element.IconThemed,
			not resolvedColor and true or false,
			"ElementIcon"
		)
		if resolvedColor and not string.find(tostring(Element.Image), "rbxthumb") then
			ImageFrame.ImageLabel.ImageColor3 = GetTextColorForHSB(resolvedColor)
		end

		ImageFrame.Size = UDim2.new(0, ImageSize, 0, ImageSize)

		IconOffset = ImageSize
	end

	local function CreateText(TitleText, Type)
		local TextColor = resolvedColor and GetTextColorForHSB(resolvedColor) or nil

		return New("TextLabel", {
			BackgroundTransparency = 1,
			Text = TitleText or "",
			TextSize = Type == "Desc" and (isMac and 12 or 15) or (isMac and 14 or 17),
			TextXAlignment = "Left",
			ThemeTag = {
				TextColor3 = not resolvedColor and ("Element" .. Type) or nil,
			},
			TextColor3 = resolvedColor and TextColor or nil,
			TextTransparency = Type == "Desc" and 0.38 or 0,
			TextWrapped = true,
			Size = UDim2.new(Element.Justify == "Between" and 1 or 0, 0, 0, 0),
			AutomaticSize = Element.Justify == "Between" and "Y" or "XY",
			FontFace = Font.new(Creator.Font, Type == "Desc" and Enum.FontWeight.Regular or Enum.FontWeight.SemiBold),
		})
	end

	local Title = CreateText(Element.Title, "Title")
	local Desc = CreateText(Element.Desc, "Desc")
	if not Element.Title or Element.Title == "" then
		Title.Visible = false
	end
	if not Element.Desc or Element.Desc == "" then
		Desc.Visible = false
	end

	Element.UIElements.Title = Title
	Element.UIElements.Desc = Desc

	local TitleInnerPadding = New("UIPadding", {
		PaddingTop = UDim.new(0, (Config.Window.NewElements and Element.UIPadding / 2 or 0) + AddPaddingY),
		PaddingLeft = UDim.new(0, (Config.Window.NewElements and Element.UIPadding / 2 or 0) + AddPaddingX),
		PaddingRight = UDim.new(
			0,
			(Config.Window.NewElements and Element.UIPadding / 2 or 0) + AddPaddingX
		),
		PaddingBottom = UDim.new(
			0,
			(Config.Window.NewElements and Element.UIPadding / 2 or 0) + AddPaddingY
		),
	})

	local TitleListLayout = New("UIListLayout", {
		Padding = UDim.new(0, 6),
		FillDirection = "Vertical",
		VerticalAlignment = "Center",
		HorizontalAlignment = "Left",
	})

	local ContainerListLayout = New("UIListLayout", {
		Padding = UDim.new(0, Element.UIPadding),
		FillDirection = "Vertical",
		VerticalAlignment = "Top",
		HorizontalAlignment = Element.Justify == "Between" and "Left" or "Center",
	})

	local TagsScrollingFrame = New("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		LayoutOrder = -99,
		BackgroundTransparency = 1,
		ScrollingDirection = "X",
		CanvasSize = UDim2.new(0, 0, 0, 0),
		ScrollBarThickness = 0,
		Visible = false,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
			Padding = UDim.new(0, Config.Window.UIPadding / 2),
		}),
	})

	local InnerTitleFrame = New("Frame", {
		BackgroundTransparency = 1,
		AutomaticSize = Element.Justify == "Between" and "Y" or "XY",
		Size = UDim2.new(
			Element.Justify == "Between" and 1 or 0,
			Element.Justify == "Between" and (ImageFrame and -IconOffset - Element.UIPadding or -IconOffset)
				or 0,
			0,
			0
		),
		Name = "TitleFrame",
	}, {
		TitleInnerPadding,
		TitleListLayout,
		TagsScrollingFrame,
		New("Frame", {
			Name = "Space",
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			Visible = false,
		}),
		Title,
		Desc,
	})

	local OuterTitleFrame = New("Frame", {
		Size = UDim2.new(
			Element.Justify == "Between" and 1 or 0,
			Element.Justify == "Between" and -Config.TextOffset or 0,
			0,
			0
		),
		AutomaticSize = Element.Justify == "Between" and "Y" or "XY",
		BackgroundTransparency = 1,
		Name = "TitleFrame",
	}, {
		New("UIListLayout", {
			Padding = UDim.new(0, Element.UIPadding),
			FillDirection = "Horizontal",
			VerticalAlignment = Config.Window.NewElements and (Element.Justify == "Between" and "Top" or "Center")
				or "Center",
			HorizontalAlignment = Element.Justify ~= "Between" and Element.Justify or "Center",
		}),
		ImageFrame,
		InnerTitleFrame,
	})

	local function syncOuterTitleVisibility()
		local hasImage = ImageFrame ~= nil and ImageFrame.Visible
		local hasTags = TagsScrollingFrame.Visible
		OuterTitleFrame.Visible = Title.Visible or Desc.Visible or hasImage or hasTags
	end

	Element.UIElements.Container = New("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		BackgroundTransparency = 1,
	}, {
		ContainerListLayout,
		ThumbnailFrame,
		OuterTitleFrame,
	})

	for _, TagConfig in next, Config.Tags or {} do
		if not TagsScrollingFrame.Visible then
			TagsScrollingFrame.Visible = true
			InnerTitleFrame.Space.Visible = true
		end
		local Tag = TagModule:New(TagConfig, TagsScrollingFrame)
	end

	syncOuterTitleVisibility()

	Creator.AddSignal(
		TagsScrollingFrame.UIListLayout:GetPropertyChangedSignal(
			"AbsoluteContentSize"
		),
		function()
			local currentScale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
			TagsScrollingFrame.Size = UDim2.new(
				1,
				0,
				0,
				TagsScrollingFrame.UIListLayout.AbsoluteContentSize.Y
					/ currentScale
			)
		end
	)

	local lockIconName = (isMac and Creator.Icon("sfsymbols:lockFill")) and "sfsymbols:lockFill" or "lock"
	local LockedIcon, LockedTitle

	local ElementFullFrame = New("Frame", {
		Name = "ElementFullFrame",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0),
		Position = UDim2.new(0, 0, 0, 0),
		ZIndex = 50,
	})

	-- macOS Sequoia System Settings symmetric inset hairline divider between grouped rows (14px L/R inset)
	local RowDivider = New("Frame", {
		Name = "MacRowDivider",
		Size = UDim2.new(1, -28, 0, 1),
		Position = UDim2.new(0, 14, 0, 0),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 5,
		ThemeTag = {
			BackgroundColor3 = "WindowDivider",
			BackgroundTransparency = "WindowDividerTransparency",
		},
		Parent = ElementFullFrame,
	})

	-- Subtle flat macOS row hover tint for NewForm & Tahoe (clipped wrapper + individual-corner fill, ZIndex=2 under ContentSlot)
	local FlatHoverCorner = New("UICorner", {
		Name = "FlatHoverCorner",
		CornerRadius = UDim.new(0, 0),
	})
	local MacFlatHoverFill = New("Frame", {
		Name = "MacFlatHoverFill",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ThemeTag = { BackgroundColor3 = "Text" },
	}, {
		FlatHoverCorner,
	})
	local MacFlatHover = New("Frame", {
		Name = "MacFlatHover",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
	}, {
		MacFlatHoverFill,
	})

	-- Clean soft capsule backdrop card shown only in LayoutMode == "Tahoe" (matches Reference Images 1 & 2)
	local function isLightTahoe()
		if Creator.IsThemeDark then
			return not Creator.IsThemeDark(Creator.Theme)
		end
		local name = string.lower(tostring(Creator.Theme or ""))
		return string.find(name, "light", 1, true) ~= nil
	end
	local function isLinkedInCurrentMode()
		local mode = (Config.Window and Config.Window.LayoutMode) or "Classic"
		if mode ~= "Tahoe" then
			return true
		end
		local parentTbl = Config.ParentConfig and Config.ParentConfig.ParentTable
		return Config.Linked == true
			or (Config.ParentConfig ~= nil and Config.ParentConfig.Linked == true)
			or (parentTbl ~= nil and parentTbl.Linked == true)
	end

	local tahoeLightInit = isLightTahoe()
	local TahoeCardShadow = Creator.NewShadow({
		Name = "TahoeCardShadow",
		Size = UDim2.new(1, 8, 1, 8),
		Position = UDim2.new(0.5, 0, 0.5, 1.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 0,
		Transparency = 0.88,
		Visible = false,
	})
	local TahoeStrokeGradient = New("UIGradient", {
		Name = "TahoeStrokeGradient",
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, tahoeLightInit and 0.30 or 0.45),
			NumberSequenceKeypoint.new(1, tahoeLightInit and 0.55 or 0.75),
		}),
	})
	local TahoeCardStroke = New("UIStroke", {
		Name = "TahoeCardStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = tahoeLightInit and Color3.fromHex("#D6DAE4") or Color3.fromHex("#FFFFFF"),
		Transparency = tahoeLightInit and 0.42 or 0.92,
	}, {
		TahoeStrokeGradient,
	})
	local TahoeCardGradient = New("UIGradient", {
		Name = "TahoeCardGradient",
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.55, tahoeLightInit and Color3.fromHex("#FAFAFD") or Color3.fromHex("#F5F6FA")),
			ColorSequenceKeypoint.new(1, tahoeLightInit and Color3.fromHex("#F0F2F7") or Color3.fromHex("#E9EBF2")),
		}),
	})
	local TahoeCard = New("Frame", {
		Name = "TahoeCard",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = tahoeLightInit and Color3.fromHex("#F3F4F8") or Color3.fromHex("#202126"),
		BackgroundTransparency = tahoeLightInit and 0.02 or 0.04,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 22) }),
		TahoeCardStroke,
		TahoeCardGradient,
	})
	local Main, MainTable
	local currentShapeType = "Squircle"
	local function syncTahoeCardTheme()
		if not TahoeCard or not TahoeCard.Parent then
			return
		end
		local l = isLightTahoe()
		TahoeCard.BackgroundColor3 = l and Color3.fromHex("#F3F4F8") or Color3.fromHex("#202126")
		TahoeCard.BackgroundTransparency = l and 0.02 or 0.04
		TahoeCardStroke.Color = l and Color3.fromHex("#D6DAE4") or Color3.fromHex("#FFFFFF")
		TahoeCardStroke.Transparency = l and 0.42 or 0.92
		TahoeCardGradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.55, l and Color3.fromHex("#FAFAFD") or Color3.fromHex("#F5F6FA")),
			ColorSequenceKeypoint.new(1, l and Color3.fromHex("#F0F2F7") or Color3.fromHex("#E9EBF2")),
		})
		TahoeStrokeGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.5, l and 0.30 or 0.45),
			NumberSequenceKeypoint.new(1, l and 0.55 or 0.75),
		})
		local isTahoeUnlinked = (Config.Window and Config.Window.LayoutMode == "Tahoe")
			and (not resolvedColor)
			and (not isLinkedInCurrentMode())
		if TahoeCardShadow then
			TahoeCardShadow.Visible = isTahoeUnlinked and l
		end
		if Main and isTahoeUnlinked then
			Main.ImageTransparency = 1
		end
	end

	local MacBorder, MacBorderTable
	local function ensureMacBorder()
		if MacBorder then
			return MacBorder
		end
		if isMac and not resolvedColor and not Config.Window.NewElements then
			MacBorder, MacBorderTable = NewRoundFrame(Element.UICorner, "Squircle-Outline", {
				Size = UDim2.new(1, 0, 1, 0),
				Active = false,
				ThemeTag = {
					ImageColor3 = "ElementBorder",
					ImageTransparency = "ElementBorderTransparency",
				},
				Parent = ElementFullFrame,
			}, nil, nil, true)
		end
		return MacBorder
	end

	local Locked, LockedTable
	local HighlightOutline, HighlightOutlineTable
	local Highlight, HighlightTable
	local HighlightStroke
	local HoverOutline, HoverOutlineTable
	local Hover, HoverTable

	local inGroupedSection = (
		Config.ParentConfig
		and Config.ParentConfig.ParentType == "Section"
		and not (Config.ParentConfig.ParentTable and Config.ParentConfig.ParentTable.Box == true)
	) == true

	local function shouldUsePlainTahoeOverlay()
		local mode = (Config.Window and Config.Window.LayoutMode) or "Classic"
		return mode == "Tahoe" and not isLinkedInCurrentMode() and not resolvedColor
	end

	local function getOverlayRadius()
		local mode = (Config.Window and Config.Window.LayoutMode) or "Classic"
		if mode == "NewForm" and inGroupedSection and not resolvedColor then
			return 11
		end
		return Element.UICorner
	end

	local function ensureLocked()
		if Locked then
			return
		end
		if not LockedIcon then
			LockedIcon = Creator.Image(lockIconName, "lock", 0, Config.Window.Folder, "Lock", false)
			LockedIcon.Size = UDim2.new(0, isMac and 14 or 18, 0, isMac and 14 or 18)
			LockedIcon.ImageLabel.ImageColor3 = Color3.new(1, 1, 1)
			LockedIcon.ImageLabel.ImageTransparency = 0.25
		end
		if not LockedTitle then
			LockedTitle = New("TextLabel", {
				Text = "Locked",
				TextSize = isMac and 13 or 18,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				AutomaticSize = "XY",
				BackgroundTransparency = 1,
				TextColor3 = Color3.new(1, 1, 1),
				TextTransparency = 0.05,
			})
		end
		if shouldUsePlainTahoeOverlay() then
			Locked = New("Frame", {
				Name = "Locked",
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundTransparency = 0.25,
				BackgroundColor3 = Color3.new(0, 0, 0),
				BorderSizePixel = 0,
				Visible = false,
				Active = false,
				Parent = ElementFullFrame,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 22) }),
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					HorizontalAlignment = "Center",
					Padding = UDim.new(0, 8),
				}),
				LockedIcon,
				LockedTitle,
			})
		else
			Locked, LockedTable = NewRoundFrame(getOverlayRadius(), currentShapeType, {
				Name = "Locked",
				Size = UDim2.new(1, 0, 1, 0),
				ImageTransparency = 0.25,
				ImageColor3 = Color3.new(0, 0, 0),
				Visible = false,
				Active = false,
				Parent = ElementFullFrame,
			}, {
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					HorizontalAlignment = "Center",
					Padding = UDim.new(0, 8),
				}),
				LockedIcon,
				LockedTitle,
			}, nil, true)
		end
		Element.UIElements.Locked = Locked
	end

	local function syncLockedMode()
		if not Locked then
			return
		end
		local wantPlain = shouldUsePlainTahoeOverlay()
		if wantPlain then
			if LockedTable ~= nil then
				local wasVisible = Locked.Visible
				local wasActive = Locked.Active
				if LockedIcon then
					LockedIcon.Parent = nil
				end
				if LockedTitle then
					LockedTitle.Parent = nil
				end
				if Creator.Objects then
					Creator.Objects[Locked] = nil
				end
				Locked:Destroy()
				Locked = nil
				LockedTable = nil
				ensureLocked()
				if Locked then
					Locked.Visible = wasVisible
					Locked.Active = wasActive
				end
			end
		else
			if LockedTable == nil then
				local wasVisible = Locked.Visible
				local wasActive = Locked.Active
				if LockedIcon then
					LockedIcon.Parent = nil
				end
				if LockedTitle then
					LockedTitle.Parent = nil
				end
				if Creator.Objects then
					Creator.Objects[Locked] = nil
				end
				Locked:Destroy()
				Locked = nil
				ensureLocked()
				if Locked then
					Locked.Visible = wasVisible
					Locked.Active = wasActive
				end
			end
			if LockedTable then
				LockedTable:SetRadius(getOverlayRadius())
				LockedTable:SetType(currentShapeType)
			end
		end
	end

	local function ensureHighlight()
		if Highlight then
			return
		end
		if shouldUsePlainTahoeOverlay() then
			HighlightStroke = New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = 1,
				ThemeTag = { Color = "Text" },
			})
			Highlight = New("Frame", {
				Name = "Highlight",
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Active = false,
				ThemeTag = { BackgroundColor3 = "Text" },
				Parent = ElementFullFrame,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 22) }),
				HighlightStroke,
			})
		else
			local r = getOverlayRadius()
			HighlightOutline, HighlightOutlineTable = NewRoundFrame(r, currentShapeType, {
				Name = "HighlightOutline",
				Size = UDim2.new(1, 0, 1, 0),
				ImageTransparency = 1,
				Active = false,
				ThemeTag = {
					ImageColor3 = "Text",
				},
				Parent = ElementFullFrame,
			}, {
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					HorizontalAlignment = "Center",
					Padding = UDim.new(0, 8),
				}),
			}, nil, true)

			Highlight, HighlightTable = NewRoundFrame(r, currentShapeType, {
				Name = "Highlight",
				Size = UDim2.new(1, 0, 1, 0),
				ImageTransparency = 1,
				Active = false,
				ThemeTag = {
					ImageColor3 = "Text",
				},
				Parent = ElementFullFrame,
			}, {
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					HorizontalAlignment = "Center",
					Padding = UDim.new(0, 8),
				}),
			}, nil, true)
		end
	end

	local function syncHighlightMode()
		if not Highlight then
			return
		end
		local wantPlain = shouldUsePlainTahoeOverlay()
		if wantPlain then
			if HighlightTable ~= nil then
				if Creator.Objects then
					Creator.Objects[Highlight] = nil
					if HighlightOutline then
						Creator.Objects[HighlightOutline] = nil
					end
				end
				Highlight:Destroy()
				if HighlightOutline then
					HighlightOutline:Destroy()
				end
				Highlight = nil
				HighlightTable = nil
				HighlightOutline = nil
				HighlightOutlineTable = nil
				HighlightStroke = nil
				ensureHighlight()
			end
		else
			if HighlightTable == nil then
				if Creator.Objects then
					Creator.Objects[Highlight] = nil
					if HighlightStroke then
						Creator.Objects[HighlightStroke] = nil
					end
				end
				Highlight:Destroy()
				Highlight = nil
				HighlightStroke = nil
				ensureHighlight()
			end
			local r = getOverlayRadius()
			if HighlightTable then
				HighlightTable:SetRadius(r)
				HighlightTable:SetType(currentShapeType)
			end
			if HighlightOutlineTable then
				HighlightOutlineTable:SetRadius(r)
				HighlightOutlineTable:SetType(currentShapeType)
			end
		end
	end

	local function ensureClassicHover()
		if Hover and HoverOutline then
			return
		end
		if not HoverOutline then
			HoverOutline, HoverOutlineTable = NewRoundFrame(Element.UICorner, currentShapeType, {
				Size = UDim2.new(1, 0, 1, 0),
				ImageTransparency = 1,
				Visible = false,
				Active = false,
				ThemeTag = {
					ImageColor3 = "Text",
				},
				Parent = ElementFullFrame,
			}, {
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					HorizontalAlignment = "Center",
					Padding = UDim.new(0, 8),
				}),
				New("UIGradient", {
					Name = "HoverGradient",
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
					}),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.25, 0.9),
						NumberSequenceKeypoint.new(0.5, 0.3),
						NumberSequenceKeypoint.new(0.75, 0.9),
						NumberSequenceKeypoint.new(1, 1),
					}),
				}),
			}, nil, true)
		end
		if not Hover then
			Hover, HoverTable = NewRoundFrame(Element.UICorner, currentShapeType, {
				Size = UDim2.new(1, 0, 1, 0),
				ImageTransparency = 1,
				Active = false,
				ThemeTag = {
					ImageColor3 = "Text",
				},
				Parent = ElementFullFrame,
			}, {
				New("UIGradient", {
					Name = "HoverGradient",
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
						ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
					}),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1),
						NumberSequenceKeypoint.new(0.25, 0.9),
						NumberSequenceKeypoint.new(0.5, 0.3),
						NumberSequenceKeypoint.new(0.75, 0.9),
						NumberSequenceKeypoint.new(1, 1),
					}),
				}),
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					HorizontalAlignment = "Center",
					Padding = UDim.new(0, 8),
				}),
			}, nil, true)
		end
	end

	local MainPadding = New("UIPadding", {
		PaddingTop = UDim.new(0, Element.UIPadding),
		PaddingLeft = UDim.new(0, Element.UIPadding),
		PaddingRight = UDim.new(0, Element.UIPadding),
		PaddingBottom = UDim.new(0, Element.UIPadding),
	})

	-- Dedicated non-AutomaticSize padded slot so Main height is computed explicitly from
	-- ContainerListLayout + trailing controls + padding (zero Roblox AutomaticSize bloat loop).
	local ContentSlot = New("Frame", {
		Name = "ContentSlot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		MainPadding,
		Element.UIElements.Container,
	})

	local useElementThemeBg = Config.Window.NewElements or isMac
	local initMode = (Config.Window and Config.Window.LayoutMode) or "Classic"
	local usePlainMain = ((initMode == "Tahoe" and not isLinkedInCurrentMode()) or (initMode == "NewForm" and inGroupedSection))
		and not resolvedColor

	if usePlainMain then
		Main = New("ImageButton", {
			Size = UDim2.new(1, 0, 0, 44),
			AutomaticSize = "None",
			Image = "",
			BackgroundTransparency = 1,
			ImageTransparency = 1,
			Parent = Config.Parent,
			ThemeTag = {
				ImageColor3 = useElementThemeBg and "ElementBackground" or "Text",
			},
		}, {
			TahoeCardShadow,
			TahoeCard,
			MacFlatHover,
			ContentSlot,
			ElementFullFrame,
		})
	else
		Main, MainTable = NewRoundFrame(Element.UICorner, "Squircle", {
			Size = UDim2.new(1, 0, 0, 44),
			AutomaticSize = "None",
			ImageTransparency = resolvedColor and 0.05 or (not useElementThemeBg and 0.93 or nil),
			Parent = Config.Parent,
			ThemeTag = {
				ImageColor3 = not resolvedColor and (useElementThemeBg and "ElementBackground" or "Text") or nil,
				ImageTransparency = not resolvedColor
						and (useElementThemeBg and "ElementBackgroundTransparency" or nil)
					or nil,
			},
			ImageColor3 = resolvedColor or nil,
		}, {
			TahoeCardShadow,
			TahoeCard,
			MacFlatHover,
			ContentSlot,
			ElementFullFrame,
		}, true, true)
	end

	Element.UIElements.Main = Main
	Element.UIElements.Content = ContentSlot
	Element.UIElements.Locked = Locked

	local isHorizontalGroupChild = (
		Config.ParentConfig
		and (Config.ParentConfig.ParentType == "Group" or Config.ParentConfig.ParentType == "HStack")
	) == true
	local localConns = {}
	local lastAppliedH = nil

	local function trackConn(conn)
		if conn then
			table.insert(localConns, conn)
		end
		return conn
	end

	local ShapeFallbacks = {
		["Glass-0.7"] = "SquircleGlass",
		["Glass-1"] = "SquircleGlass",
		["Glass-1.4"] = "SquircleGlass",
		["Squircle-Outline"] = "SquircleOutline",
	}
	local function getDynamicShape(t)
		return DynamicShapeModule.Shapes[ShapeFallbacks[t] or t] or DynamicShapeModule.Shapes.Circle
	end
	local function ensureMainShape()
		if MainTable or not Main then
			return
		end
		local Wrapper = {
			Radius = Element.UICorner or 0,
			Type = currentShapeType or "Squircle",
		}
		Main.ScaleType = "Slice"
		Main.SliceScale = 1
		function Wrapper:SetRadius(newRadius)
			Wrapper.Radius = newRadius
			local s = getDynamicShape(Wrapper.Type)
			Main.SliceScale = math.max(newRadius / s.Radius, 0.0001)
			return Wrapper
		end
		function Wrapper:SetType(newType)
			Wrapper.Type = newType
			local s = getDynamicShape(newType)
			Main.Image = s.Image
			Main.SliceCenter = s.Rect
			Wrapper:SetRadius(Wrapper.Radius)
			return Wrapper
		end
		function Wrapper:GetRadius()
			return Wrapper.Radius
		end
		function Wrapper:GetType()
			return Wrapper.Type
		end
		Wrapper:SetType(Wrapper.Type)
		trackConn(Main:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			local s = getDynamicShape(Wrapper.Type)
			if s.AutoChange == false then
				return
			end
			if string.find(Wrapper.Type, "Squircle") then
				local Glass = string.find(Wrapper.Type, "Glass") and "Glass" or nil
				local Outline = string.find(Wrapper.Type, "Outline") and "Outline" or nil
				local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
				local X = math.round(Main.AbsoluteSize.X / scale)
				local Y = math.round(Main.AbsoluteSize.Y / scale)
				local minDim = math.min(X, Y)
				if minDim <= 0 then
					return
				end
				local effectiveRadius = Wrapper.Radius ~= 0 and Wrapper.Radius or minDim / 2
				local SquircleRatio = DynamicShapeModule.Shapes.Squircle.Radius / 1024
				local RadiusRatio = effectiveRadius / minDim
				local newType
				if X > Y then
					newType = (RadiusRatio >= SquircleRatio and "SquircleH" or "Squircle") .. (Outline or Glass or "")
				elseif X < Y then
					newType = (RadiusRatio >= SquircleRatio and "SquircleV" or "Squircle") .. (Outline or Glass or "")
				else
					newType = (RadiusRatio >= SquircleRatio and "Circle" or "Squircle") .. (Outline or Glass or "")
				end
				if newType ~= Wrapper:GetType() then
					Wrapper:SetType(newType)
				end
			end
		end))
		MainTable = Wrapper
	end

	local function getLiveScale()
		if Creator.GetLiveScale then
			return Creator.GetLiveScale()
		end
		return math.max(Creator.UIScale or 1, 0.1)
	end

	local function estimateFallbackInnerHeight()
		local h = 0
		if ThumbnailFrame and ThumbnailFrame.Visible then
			h = h + ThumbnailSize
		end
		if OuterTitleFrame.Visible then
			local innerPadY = TitleInnerPadding.PaddingTop.Offset + TitleInnerPadding.PaddingBottom.Offset
			local textH = 0
			if Title.Visible then
				textH = textH + Title.TextSize + 3
			end
			if Desc.Visible then
				if textH > 0 then
					textH = textH + TitleListLayout.Padding.Offset
				end
				textH = textH + Desc.TextSize + 3
			end
			local imgH = (ImageFrame and ImageFrame.Visible) and ImageSize or 0
			local titleBlockH = math.max(textH + innerPadY, imgH)
			if h > 0 then
				h = h + ContainerListLayout.Padding.Offset
			end
			h = h + titleBlockH
		end
		for _, child in ipairs(Element.UIElements.Container:GetChildren()) do
			if child:IsA("GuiObject") and child ~= ThumbnailFrame and child ~= OuterTitleFrame and child.Visible then
				local ch = child.Size.Y.Offset
				if ch > 0 then
					if h > 0 then
						h = h + ContainerListLayout.Padding.Offset
					end
					h = h + ch
				end
			end
		end
		return h
	end

	local function updateMainHeight()
		if not Main or not Main.Parent then
			return
		end
		local scale = getLiveScale()
		local containerH = ContainerListLayout.AbsoluteContentSize.Y / scale
		if containerH <= 0 then
			local absContainerH = Element.UIElements.Container.AbsoluteSize.Y / scale
			containerH = absContainerH > 0 and absContainerH or estimateFallbackInnerHeight()
		end

		local maxControlH = 0
		for _, child in ipairs(ContentSlot:GetChildren()) do
			if child:IsA("GuiObject") and child ~= Element.UIElements.Container and child.Visible then
				local ch = 0
				if child.Size.Y.Scale == 0 then
					ch = child.Size.Y.Offset
					if ch <= 0 and child.AbsoluteSize.Y > 0 then
						ch = child.AbsoluteSize.Y / scale
					end
				end
				if ch > maxControlH then
					maxControlH = ch
				end
			end
		end

		local padY = MainPadding.PaddingTop.Offset + MainPadding.PaddingBottom.Offset
		local innerH = math.max(containerH, maxControlH)
		local targetH = math.max(28, math.ceil(innerH + padY))

		Element._NaturalHeight = targetH

		if isHorizontalGroupChild then
			local parentTbl = Config.ParentConfig and Config.ParentConfig.ParentTable
			if parentTbl and parentTbl._SyncRowHeight then
				parentTbl:_SyncRowHeight()
			elseif lastAppliedH ~= targetH then
				lastAppliedH = targetH
				Main.Size = UDim2.new(Main.Size.X.Scale, Main.Size.X.Offset, 0, targetH)
			end
		elseif lastAppliedH ~= targetH or Main.Size.Y.Scale ~= 0 or Main.Size.Y.Offset ~= targetH then
			lastAppliedH = targetH
			Main.Size = UDim2.new(Main.Size.X.Scale, Main.Size.X.Offset, 0, targetH)
		end
	end

	Element._UpdateHeight = updateMainHeight

	function Element:SetTextOffset(newOffset)
		local offsetVal = tonumber(newOffset) or 0
		OuterTitleFrame.Size = UDim2.new(
			Element.Justify == "Between" and 1 or 0,
			Element.Justify == "Between" and -offsetVal or 0,
			0,
			0
		)
		updateMainHeight()
		task.defer(updateMainHeight)
	end

	trackConn(ContainerListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateMainHeight))
	trackConn(Element.UIElements.Container:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateMainHeight))
	trackConn(Title:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateMainHeight))
	trackConn(Desc:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateMainHeight))
	if Config.Window and Config.Window.UIElements and Config.Window.UIElements.MainBar then
		trackConn(Config.Window.UIElements.MainBar:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			updateMainHeight()
			task.delay(0.32, updateMainHeight)
		end))
	end
	trackConn(Element.UIElements.Container.ChildAdded:Connect(function()
		updateMainHeight()
	end))
	trackConn(Element.UIElements.Container.ChildRemoved:Connect(function()
		updateMainHeight()
	end))
	trackConn(ContentSlot.ChildAdded:Connect(function(child)
		if child:IsA("GuiObject") and child ~= Element.UIElements.Container then
			trackConn(child:GetPropertyChangedSignal("Visible"):Connect(updateMainHeight))
			trackConn(child:GetPropertyChangedSignal("Size"):Connect(updateMainHeight))
			if child.Size.Y.Scale == 0 then
				trackConn(child:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateMainHeight))
			end
			updateMainHeight()
		end
	end))
	trackConn(ContentSlot.ChildRemoved:Connect(function()
		updateMainHeight()
	end))

	local function syncCurrentIndex(parentTbl)
		local elements = parentTbl and parentTbl.Elements
		if elements and Config.ElementTable then
			for i, el in ipairs(elements) do
				if el == Config.ElementTable then
					Element.Index = i
					break
				end
			end
		end
	end

	local function isFirstInSection()
		local parentTbl = Config.ParentConfig and Config.ParentConfig.ParentTable
		if parentTbl and parentTbl.Elements and #parentTbl.Elements > 0 then
			return parentTbl.Elements[1] == Config.ElementTable
		end
		return (Config.Index or 1) <= 1
	end

	local function applyFlatHoverShape(shapeName, cornerRadius)
		local r = math.max(0, tonumber(cornerRadius) or 0)
		local shift = r + 1
		if shapeName == "Squircle" or shapeName == "SquircleH" then
			FlatHoverCorner.CornerRadius = UDim.new(0, r)
			MacFlatHoverFill.Size = UDim2.fromScale(1, 1)
			MacFlatHoverFill.Position = UDim2.fromOffset(0, 0)
		elseif shapeName == "Squircle-TL-TR" or shapeName == "SquircleH-TL-TR" then
			FlatHoverCorner.CornerRadius = UDim.new(0, r)
			MacFlatHoverFill.Size = UDim2.new(1, 0, 1, shift)
			MacFlatHoverFill.Position = UDim2.fromOffset(0, 0)
		elseif shapeName == "Squircle-BL-BR" or shapeName == "SquircleH-BL-BR" then
			FlatHoverCorner.CornerRadius = UDim.new(0, r)
			MacFlatHoverFill.Size = UDim2.new(1, 0, 1, shift)
			MacFlatHoverFill.Position = UDim2.fromOffset(0, -shift)
		else
			FlatHoverCorner.CornerRadius = UDim.new(0, 0)
			MacFlatHoverFill.Size = UDim2.fromScale(1, 1)
			MacFlatHoverFill.Position = UDim2.fromOffset(0, 0)
		end
	end

	local function syncNewFormGroupedRow()
		local parentTbl = Config.ParentConfig and Config.ParentConfig.ParentTable
		syncCurrentIndex(parentTbl)
		local elements = parentTbl and parentTbl.Elements
		local rowShape = nil
		if elements and Element.Index then
			rowShape = Creator:GetElementPosition(
				elements,
				Element.Index,
				parentTbl and (parentTbl.__type == "HStack" or parentTbl.__type == "Group") or false
			)
		end
		local firstInSec = isFirstInSection()
		local isSubFirst = (rowShape == "Squircle" or rowShape == "Squircle-TL-TR")
		RowDivider.Visible = not (firstInSec or isSubFirst)

		currentShapeType = rowShape or "Squircle"
		applyFlatHoverShape(rowShape, 11)
		if HoverTable then
			HoverTable:SetType(currentShapeType)
		end
		if HoverOutlineTable then
			HoverOutlineTable:SetType(currentShapeType)
		end
		syncLockedMode()
		syncHighlightMode()
	end

	local function cancelHoverTweens()
		if flatHoverTween then
			pcall(function()
				flatHoverTween:Cancel()
			end)
			flatHoverTween = nil
		end
		if hoverTween then
			pcall(function()
				hoverTween:Cancel()
			end)
			hoverTween = nil
		end
		if hoverOutlineTween then
			pcall(function()
				hoverOutlineTween:Cancel()
			end)
			hoverOutlineTween = nil
		end
	end

	local function resetActiveHover(isFlatMode)
		Hovering = false
		cancelHoverTweens()
		MacFlatHover.Visible = isFlatMode == true
		MacFlatHoverFill.BackgroundTransparency = 1
		if Hover then
			Hover.ImageTransparency = 1
			Hover.Visible = not isFlatMode
		end
		if HoverOutline then
			HoverOutline.ImageTransparency = 1
			if isFlatMode then
				HoverOutline.Visible = false
			end
		end
	end

	local hasInitializedStyle = false
	local function applyElementMacStyle()
		if not Main or not Main.Parent then
			return
		end
		local mode = (Config.Window and Config.Window.LayoutMode) or "Classic"
		local nf = mode == "NewForm"
		local isTahoe = mode == "Tahoe"
		local groupedNF = nf and inGroupedSection and not resolvedColor

		if isTahoe then
			resetActiveHover(true)
			-- macOS 26 Tahoe floating capsule pill row card (matches Reference Images 1 & 2)
			local padY = 9 + (Element.Size == "Small" and -2 or Element.Size == "Large" and 2 or 0)
			MainPadding.PaddingTop = UDim.new(0, padY)
			MainPadding.PaddingBottom = UDim.new(0, padY)
			MainPadding.PaddingLeft = UDim.new(0, 16)
			MainPadding.PaddingRight = UDim.new(0, 14)

			TitleInnerPadding.PaddingTop = UDim.new(0, 0)
			TitleInnerPadding.PaddingBottom = UDim.new(0, 0)
			TitleInnerPadding.PaddingLeft = UDim.new(0, 0)
			TitleInnerPadding.PaddingRight = UDim.new(0, 0)
			TitleListLayout.Padding = UDim.new(0, 2)
			ContainerListLayout.Padding = UDim.new(0, 8)

			Title.TextSize = 14
			Title.FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold)
			Desc.TextSize = 11
			Desc.TextTransparency = 0.42

			RowDivider.Visible = false
			if MacBorder then
				MacBorder.Visible = false
			end
			if isLinkedInCurrentMode() and not resolvedColor then
				ensureMainShape()
				TahoeCard.Visible = false
				if TahoeCardShadow then
					TahoeCardShadow.Visible = false
				end
				Creator.SetThemeTag(Main, {
					ImageColor3 = "ElementBackground",
					ImageTransparency = "ElementBackgroundTransparency",
				}, 0)
				local parentTbl = Config.ParentConfig and Config.ParentConfig.ParentTable
				if parentTbl and parentTbl.Elements and Element.UpdateShape then
					Element.UpdateShape(parentTbl)
				else
					applyFlatHoverShape(currentShapeType, Element.UICorner)
				end
			elseif not resolvedColor then
				currentShapeType = "Squircle"
				applyFlatHoverShape("Squircle", 22)
				if HoverTable then
					HoverTable:SetType("Squircle")
				end
				if HoverOutlineTable then
					HoverOutlineTable:SetType("Squircle")
				end
				if Creator.Objects and Creator.Objects[Main] and Creator.Objects[Main].Properties then
					Creator.Objects[Main].Properties.ImageTransparency = nil
				end
				Creator.SetThemeTag(Main, { ImageColor3 = "ElementBackground" }, 0)
				Main.ImageTransparency = 1
				TahoeCard.Visible = true
				syncTahoeCardTheme()
			else
				TahoeCard.Visible = false
				if TahoeCardShadow then
					TahoeCardShadow.Visible = false
				end
				if hasInitializedStyle then
					local parentTbl = Config.ParentConfig and Config.ParentConfig.ParentTable
					if parentTbl and parentTbl.Elements and Element.UpdateShape then
						Element.UpdateShape(parentTbl)
					else
						applyFlatHoverShape(currentShapeType, Element.UICorner)
					end
				else
					applyFlatHoverShape(currentShapeType, Element.UICorner)
				end
			end
		elseif nf then
			resetActiveHover(true)
			TahoeCard.Visible = false
			if TahoeCardShadow then
				TahoeCardShadow.Visible = false
			end
			-- Authentic macOS Sequoia System Settings row rhythm & SF Pro hierarchy
			local padY = 10 + (Element.Size == "Small" and -2 or Element.Size == "Large" and 2 or 0)
			local padX = 14
			MainPadding.PaddingTop = UDim.new(0, padY)
			MainPadding.PaddingBottom = UDim.new(0, padY)
			MainPadding.PaddingLeft = UDim.new(0, padX)
			MainPadding.PaddingRight = UDim.new(0, padX)

			TitleInnerPadding.PaddingTop = UDim.new(0, 0)
			TitleInnerPadding.PaddingBottom = UDim.new(0, 0)
			TitleInnerPadding.PaddingLeft = UDim.new(0, 0)
			TitleInnerPadding.PaddingRight = UDim.new(0, 0)
			TitleListLayout.Padding = UDim.new(0, 2)
			ContainerListLayout.Padding = UDim.new(0, 8)

			Title.TextSize = 13
			Title.FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium)
			Desc.TextSize = 11
			Desc.TextTransparency = 0.42

			if groupedNF then
				if MacBorder then
					MacBorder.Visible = false
				end
				syncNewFormGroupedRow()
				if Creator.Objects and Creator.Objects[Main] and Creator.Objects[Main].Properties then
					Creator.Objects[Main].Properties.ImageTransparency = nil
				end
				Creator.SetThemeTag(Main, { ImageColor3 = "ElementBackground" }, 0)
				Main.ImageTransparency = 1
			elseif not resolvedColor then
				if ensureMacBorder() then
					MacBorder.Visible = true
				end
				RowDivider.Visible = false
				ensureMainShape()
				Creator.SetThemeTag(Main, {
					ImageColor3 = "ElementBackground",
					ImageTransparency = "ElementBackgroundTransparency",
				}, 0)
				if hasInitializedStyle then
					local parentTbl = Config.ParentConfig and Config.ParentConfig.ParentTable
					if parentTbl and parentTbl.Elements and Element.UpdateShape then
						Element.UpdateShape(parentTbl)
					else
						applyFlatHoverShape(currentShapeType, Element.UICorner)
					end
				else
					applyFlatHoverShape(currentShapeType, Element.UICorner)
				end
			else
				if ensureMacBorder() then
					MacBorder.Visible = true
				end
				RowDivider.Visible = false
				if hasInitializedStyle then
					local parentTbl = Config.ParentConfig and Config.ParentConfig.ParentTable
					if parentTbl and parentTbl.Elements and Element.UpdateShape then
						Element.UpdateShape(parentTbl)
					else
						applyFlatHoverShape(currentShapeType, Element.UICorner)
					end
				else
					applyFlatHoverShape(currentShapeType, Element.UICorner)
				end
			end
		else
			resetActiveHover(false)
			TahoeCard.Visible = false
			if TahoeCardShadow then
				TahoeCardShadow.Visible = false
			end
			FlatHoverCorner.CornerRadius = UDim.new(0, 0)
			MacFlatHoverFill.Size = UDim2.fromScale(1, 1)
			MacFlatHoverFill.Position = UDim2.fromOffset(0, 0)
			-- Classic macOS card style (WindUI Squircle + crisp macOS typography)
			local classicPadY = isMac and 10 or Element.UIPadding
			local classicPadX = isMac and 13 or Element.UIPadding
			MainPadding.PaddingTop = UDim.new(0, classicPadY)
			MainPadding.PaddingBottom = UDim.new(0, classicPadY)
			MainPadding.PaddingLeft = UDim.new(0, classicPadX)
			MainPadding.PaddingRight = UDim.new(0, classicPadX)

			local baseInnerY = (Config.Window.NewElements and (isMac and 2 or (Element.UIPadding / 2)) or 0) + AddPaddingY
			local baseInnerX = (Config.Window.NewElements and (isMac and 2 or (Element.UIPadding / 2)) or 0) + AddPaddingX
			TitleInnerPadding.PaddingTop = UDim.new(0, math.max(0, baseInnerY))
			TitleInnerPadding.PaddingBottom = UDim.new(0, math.max(0, baseInnerY))
			TitleInnerPadding.PaddingLeft = UDim.new(0, math.max(0, baseInnerX))
			TitleInnerPadding.PaddingRight = UDim.new(0, math.max(0, baseInnerX))
			TitleListLayout.Padding = UDim.new(0, isMac and 3 or 6)
			ContainerListLayout.Padding = UDim.new(0, isMac and 9 or Element.UIPadding)

			Title.TextSize = isMac and 14 or 17
			Title.FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold)
			Desc.TextSize = isMac and 12 or 15
			Desc.TextTransparency = 0.40

			RowDivider.Visible = false
			if ensureMacBorder() then
				MacBorder.Visible = true
			end
			if not resolvedColor then
				ensureMainShape()
				if useElementThemeBg then
					Creator.SetThemeTag(Main, {
						ImageColor3 = "ElementBackground",
						ImageTransparency = "ElementBackgroundTransparency",
					}, 0)
				else
					if Creator.Objects and Creator.Objects[Main] and Creator.Objects[Main].Properties then
						Creator.Objects[Main].Properties.ImageTransparency = nil
					end
					Creator.SetThemeTag(Main, {
						ImageColor3 = "Text",
					}, 0)
					Main.ImageTransparency = 0.93
				end
			end
			if hasInitializedStyle then
				local parentTbl = Config.ParentConfig and Config.ParentConfig.ParentTable
				if parentTbl and parentTbl.Elements and Element.UpdateShape then
					Element.UpdateShape(parentTbl)
				elseif not Config.Window.NewElements then
					currentShapeType = "Squircle"
					if MainTable then
						MainTable:SetType("Squircle")
					end
					if HoverTable then
						HoverTable:SetType("Squircle")
					end
					if HoverOutlineTable then
						HoverOutlineTable:SetType("Squircle")
					end
				end
			end
		end
		syncLockedMode()
		syncHighlightMode()
		hasInitializedStyle = true
		updateMainHeight()
		task.defer(updateMainHeight)
		task.delay(0.32, updateMainHeight)
	end

	local disconnectLayout = nil
	if Config.Window and Config.Window.OnLayoutModeChanged then
		disconnectLayout = Config.Window:OnLayoutModeChanged(applyElementMacStyle)
	end
	local unsubTahoeTheme = nil
	if Creator.OnThemeChange then
		unsubTahoeTheme = Creator:OnThemeChange(syncTahoeCardTheme)
	end
	Main.Destroying:Once(function()
		cancelHoverTweens()
		if disconnectLayout then
			disconnectLayout()
			disconnectLayout = nil
		end
		if unsubTahoeTheme then
			if typeof(unsubTahoeTheme) == "table" and unsubTahoeTheme.Disconnect then
				pcall(function()
					unsubTahoeTheme:Disconnect()
				end)
			elseif typeof(unsubTahoeTheme) == "function" then
				pcall(unsubTahoeTheme)
			end
			unsubTahoeTheme = nil
		end
		for i = #localConns, 1, -1 do
			local conn = table.remove(localConns, i)
			if conn then
				pcall(function()
					conn:Disconnect()
				end)
			end
		end
	end)
	applyElementMacStyle()
	task.defer(updateMainHeight)

	if Element.Hover then
		Creator.AddSignal(Main.MouseEnter, function()
			if CanHover then
				Hovering = true
				cancelHoverTweens()
				local m = Config.Window and Config.Window.LayoutMode
				if m == "NewForm" or m == "Tahoe" then
					MacFlatHover.Visible = true
					flatHoverTween = Tween(MacFlatHoverFill, 0.12, { BackgroundTransparency = 0.95 })
					flatHoverTween:Play()
				else
					ensureClassicHover()
					if Hover then
						Hover.Visible = true
						hoverTween = Tween(Hover, 0.12, { ImageTransparency = isMac and 0.93 or 0.9 })
						hoverTween:Play()
					end
					if HoverOutline then
						hoverOutlineTween = Tween(HoverOutline, 0.12, { ImageTransparency = 0.82 })
						hoverOutlineTween:Play()
					end
				end
			end
		end)
		Creator.AddSignal(Main.MouseMoved, function(x)
			local m = Config.Window and Config.Window.LayoutMode
			if Hovering and CanHover and Main.AbsoluteSize.X > 0 and m ~= "NewForm" and m ~= "Tahoe" then
				if Hover and HoverOutline then
					local offset = Vector2.new(((x - Main.AbsolutePosition.X) / Main.AbsoluteSize.X) - 0.5, 0)
					Hover.HoverGradient.Offset = offset
					HoverOutline.HoverGradient.Offset = offset
				end
			end
		end)
		Creator.AddSignal(Main.MouseLeave, function()
			Hovering = false
			if CanHover then
				cancelHoverTweens()
				flatHoverTween = Tween(MacFlatHoverFill, 0.12, { BackgroundTransparency = 1 })
				flatHoverTween:Play()
				if Hover then
					hoverTween = Tween(Hover, 0.12, { ImageTransparency = 1 })
					hoverTween:Play()
				end
				if HoverOutline then
					hoverOutlineTween = Tween(HoverOutline, 0.12, { ImageTransparency = 1 })
					hoverOutlineTween:Play()
				end
			end
		end)
	end

	function Element:SetTitle(text)
		Element.Title = text
		Title.Text = text or ""
		Title.Visible = text ~= nil and text ~= ""
		syncOuterTitleVisibility()
		updateMainHeight()
		task.defer(updateMainHeight)
	end

	function Element:SetDesc(text)
		Element.Desc = text
		Desc.Text = text or ""
		if not text or text == "" then
			Desc.Visible = false
		elseif not Desc.Visible then
			Desc.Visible = true
		end
		syncOuterTitleVisibility()
		updateMainHeight()
		task.defer(updateMainHeight)
	end

	function Element:Colorize(obj, prop)
		local col = resolveElementColor(Element.Color)
		if col then
			obj[prop] = GetTextColorForHSB(col)
		end
	end

	if Config.ElementTable then
		Creator.AddSignal(Title:GetPropertyChangedSignal("Text"), function()
			if Element.Title ~= Title.Text then
				Element:SetTitle(Title.Text)
				Config.ElementTable.Title = Title.Text
			end
		end)
		Creator.AddSignal(Desc:GetPropertyChangedSignal("Text"), function()
			if Element.Desc ~= Desc.Text then
				Element:SetDesc(Desc.Text)
				Config.ElementTable.Desc = Desc.Text
			end
		end)
	end

	-- function Element:Show()

	-- end

	function Element:SetThumbnail(newThumbnail, newSize)
		Element.Thumbnail = newThumbnail
		if newSize then
			Element.ThumbnailSize = newSize
			ThumbnailSize = newSize
		end

		if ThumbnailFrame then
			if newThumbnail then
				ThumbnailFrame:Destroy()
				ThumbnailFrame = Creator.Image(
					newThumbnail,
					Element.Title,
					math.max(4, Element.UICorner - 3),
					Config.Window.Folder,
					"Thumbnail",
					false,
					Element.IconThemed
				)
				if ThumbnailFrame then
					ThumbnailFrame.Size = UDim2.new(1, 0, 0, ThumbnailSize)
					ThumbnailFrame.Parent = Element.UIElements.Container
					local layout = Element.UIElements.Container:FindFirstChild("UIListLayout")
					if layout then
						ThumbnailFrame.LayoutOrder = -1
					end
				end
			else
				ThumbnailFrame.Visible = false
			end
		else
			if newThumbnail then
				ThumbnailFrame = Creator.Image(
					newThumbnail,
					Element.Title,
					math.max(4, Element.UICorner - 3),
					Config.Window.Folder,
					"Thumbnail",
					false,
					Element.IconThemed
				)
				if ThumbnailFrame then
					ThumbnailFrame.Size = UDim2.new(1, 0, 0, ThumbnailSize)
					ThumbnailFrame.Parent = Element.UIElements.Container
					local layout = Element.UIElements.Container:FindFirstChild("UIListLayout")
					if layout then
						ThumbnailFrame.LayoutOrder = -1
					end
				end
			end
		end
		updateMainHeight()
		task.defer(updateMainHeight)
	end

	function Element:SetImage(newImage, newSize)
		Element.Image = newImage
		if newSize then
			Element.ImageSize = newSize
			ImageSize = newSize
		end

		if newImage then
			local OldImageParent = ImageFrame and ImageFrame.Parent or OuterTitleFrame
			if ImageFrame then
				ImageFrame:Destroy()
			end

			local col = resolveElementColor(Element.Color)
			ImageFrame = Creator.Image(
				newImage,
				newImage,
				math.max(4, Element.UICorner - 3),
				Config.Window.Folder,
				"Image",
				not col and true or false
			)
			if ImageFrame then
				if col and not string.find(tostring(Element.Image), "rbxthumb") then
					ImageFrame.ImageLabel.ImageColor3 = GetTextColorForHSB(col)
				end

				ImageFrame.Visible = true
				ImageFrame.Parent = OldImageParent
				ImageFrame.LayoutOrder = -99

				ImageFrame.Size = UDim2.new(0, ImageSize, 0, ImageSize)
				IconOffset = ImageSize + Element.UIPadding
			end
		else
			if ImageFrame then
				ImageFrame.Visible = false
			end
			IconOffset = 0
		end

		InnerTitleFrame.Size = UDim2.new(
			Element.Justify == "Between" and 1 or 0,
			Element.Justify == "Between" and -IconOffset or 0,
			0,
			0
		)
		syncOuterTitleVisibility()
		updateMainHeight()
		task.defer(updateMainHeight)
	end

	function Element:Destroy()
		Main:Destroy()
	end

	function Element:Lock(newtitle)
		CanHover = false
		local m = Config.Window and Config.Window.LayoutMode
		resetActiveHover(m == "NewForm" or m == "Tahoe")
		ensureLocked()
		if Locked then
			Locked.Active = true
			Locked.Visible = true
		end
		if LockedTitle then
			LockedTitle.Text = newtitle or "Locked"
		end
	end

	function Element:Unlock()
		CanHover = true
		if Locked then
			Locked.Active = false
			Locked.Visible = false
		end
	end

	function Element:Highlight()
		ensureHighlight()
		local OutlineGradient = (HighlightOutline or HighlightStroke) and New("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.1, 0.9),
				NumberSequenceKeypoint.new(0.5, 0.3),
				NumberSequenceKeypoint.new(0.9, 0.9),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Rotation = 0,
			Offset = Vector2.new(-1, 0),
			Parent = HighlightOutline or HighlightStroke,
		}) or nil

		local HighlightGradient = New("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(1, Color3.new(1, 1, 1)),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.15, 0.8),
				NumberSequenceKeypoint.new(0.5, 0.1),
				NumberSequenceKeypoint.new(0.85, 0.8),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Rotation = 0,
			Offset = Vector2.new(-1, 0),
			Parent = Highlight,
		})

		if HighlightOutline then
			HighlightOutline.ImageTransparency = 0.65
		elseif HighlightStroke then
			HighlightStroke.Transparency = 0.65
		end
		if Highlight:IsA("ImageLabel") then
			Highlight.ImageTransparency = 0.88
		else
			Highlight.BackgroundTransparency = 0.88
		end

		if OutlineGradient then
			Tween(OutlineGradient, 0.75, {
				Offset = Vector2.new(1, 0),
			}):Play()
		end

		Tween(HighlightGradient, 0.75, {
			Offset = Vector2.new(1, 0),
		}):Play()

		task.spawn(function()
			task.wait(0.75)
			if HighlightOutline and HighlightOutline.Parent then
				HighlightOutline.ImageTransparency = 1
			elseif HighlightStroke and HighlightStroke.Parent then
				HighlightStroke.Transparency = 1
			end
			if Highlight and Highlight.Parent then
				if Highlight:IsA("ImageLabel") then
					Highlight.ImageTransparency = 1
				else
					Highlight.BackgroundTransparency = 1
				end
			end
			if OutlineGradient then
				OutlineGradient:Destroy()
			end
			if HighlightGradient then
				HighlightGradient:Destroy()
			end
		end)
	end

	function Element.UpdateShape(Tab)
		local mode = (Config.Window and Config.Window.LayoutMode) or "Classic"
		local parentTbl = Config.ParentConfig and Config.ParentConfig.ParentTable
		if parentTbl and parentTbl ~= Tab then
			return
		end

		if mode == "Tahoe" and not isLinkedInCurrentMode() then
			currentShapeType = "Squircle"
			if not resolvedColor then
				TahoeCard.Visible = true
				syncTahoeCardTheme()
				if Main then
					Main.ImageTransparency = 1
				end
				applyFlatHoverShape("Squircle", 22)
			elseif Main then
				ensureMainShape()
				if MainTable then
					MainTable:SetType("Squircle")
				end
			end
			syncLockedMode()
			syncHighlightMode()
			if HoverTable then
				HoverTable:SetType("Squircle")
			end
			if HoverOutlineTable then
				HoverOutlineTable:SetType("Squircle")
			end
			return
		end

		if mode == "NewForm" and inGroupedSection and not resolvedColor then
			syncNewFormGroupedRow()
			return
		end

		if Config.Window.NewElements or mode == "NewForm" or (mode == "Tahoe" and isLinkedInCurrentMode()) then
			syncCurrentIndex(Tab)
			local newShape = Creator:GetElementPosition(
				Tab.Elements,
				Element.Index,
				parentTbl and (parentTbl.__type == "HStack" or parentTbl.__type == "Group") or false,
				mode == "Tahoe"
			)

			if newShape and Main then
				currentShapeType = newShape
				ensureMainShape()
				if MainTable then
					MainTable:SetType(newShape)
				end
				if mode == "Tahoe" or mode == "NewForm" then
					applyFlatHoverShape(newShape, Element.UICorner)
				end
				syncLockedMode()
				syncHighlightMode()
				if HoverTable then
					HoverTable:SetType(newShape)
				end
				if HoverOutlineTable then
					HoverOutlineTable:SetType(newShape)
				end
			end
		else
			currentShapeType = "Squircle"
			if Main then
				ensureMainShape()
				if MainTable then
					MainTable:SetType("Squircle")
				end
			end
			syncLockedMode()
			syncHighlightMode()
			if HoverTable then
				HoverTable:SetType("Squircle")
			end
			if HoverOutlineTable then
				HoverOutlineTable:SetType("Squircle")
			end
		end
	end

	--task.wait(.015)

	--Element:Show()

	return Element
end
