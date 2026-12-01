local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local CreateDropdown = require("../components/ui/Dropdown").New
local FrostedGlass = require("../components/ui/FrostedGlass")

local Element = {
	UICorner = 99,
	UIPadding = 12,
	MenuCorner = 14,
	MenuPadding = 6,
	TabPadding = 8,
	SearchBarHeight = 30,
	TabIcon = 15,
}

local function cloneValue(v)
	if typeof(v) ~= "table" then
		return v
	end
	local copy = {}
	for k, item in pairs(v) do
		copy[k] = item
	end
	return copy
end

function Element:New(Config)
	FrostedGlass.PreloadGlassAssets()

	local hasItemCallback = false
	for _, v in next, (Config.Values or {}) do
		if typeof(v) == "table" and typeof(v.Callback) == "function" then
			hasItemCallback = true
			break
		end
	end
	local isMenu = (Config.Menu == true or Config.Type == "Menu")
		or (
			not Config.Callback
			and not Config.Multi
			and Config.Value == nil
			and not Config.AllowNone
			and hasItemCallback
		)

	local valuesList = Config.Values or {}
	local searchConfig = Config.SearchBarEnabled
	local autoSearch = (searchConfig == true) or (searchConfig == nil and not isMenu and #valuesList >= 6)

	local Dropdown = {
		__type = "Dropdown",
		Title = Config.Title or "Dropdown",
		Desc = Config.Desc or nil,
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Values = valuesList,
		MenuWidth = Config.MenuWidth or 196,
		Value = Config.Value,
		DefaultValue = cloneValue(Config.Value),
		AllowNone = Config.AllowNone,
		SearchBarEnabled = autoSearch,
		_SearchExplicit = searchConfig,
		Multi = Config.Multi,
		MultiActions = Config.MultiActions ~= false,
		KeepOpen = Config.KeepOpen,
		ValuesProvider = Config.ValuesProvider,
		BackdropBlur = Config.BackdropBlur ~= false,
		Callback = Config.Callback or nil,
		IsMenu = isMenu,

		UIElements = {},

		Opened = false,
		Tabs = {},

		Width = Config.Width or 146,
	}

	if Dropdown.Multi and not Dropdown.Value then
		Dropdown.Value = {}
	end
	if Dropdown.Values and typeof(Dropdown.Value) == "number" then
		Dropdown.Value = Dropdown.Values[Dropdown.Value]
	end
	Dropdown.DefaultValue = cloneValue(Dropdown.Value)

	Dropdown.DropdownFrame = require("../components/window/Element")({
		Title = Dropdown.Title,
		Desc = Dropdown.Desc,
		Parent = Config.Parent,
		TextOffset = not isMenu and (Dropdown.Width + 10) or 22,
		Hover = isMenu,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = Dropdown,
		ParentConfig = Config,
		Tags = Config.Tags,
	})

	local dropdownControlParent = Dropdown.DropdownFrame.UIElements.Content or Dropdown.DropdownFrame.UIElements.Main
	local DropdownIconData = Creator.Icon("sfsymbols:chevronUpChevronDown") or Creator.Icon("chevrons-up-down")

	if not isMenu then
		-- =====================================================================
		-- MACOS PRO CAPSULE PILL TRIGGER (Corner 99 + Double-Line Fresnel Stroke)
		-- Preserves .Frame.Frame.TextLabel path for 100% backward compatibility
		-- =====================================================================
		local pillColorDot = New("Frame", {
			Name = "ColorDot",
			Size = UDim2.fromOffset(7, 7),
			BackgroundColor3 = Color3.fromHex("#0A84FF"),
			BorderSizePixel = 0,
			Visible = false,
			LayoutOrder = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", {
				Thickness = 1,
				Color = Color3.new(1, 1, 1),
				Transparency = 0.65,
			}),
		})

		local valueTextLabel = New("TextLabel", {
			Name = "TextLabel",
			BackgroundTransparency = 1,
			TextSize = 12,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			Size = UDim2.new(1, -24, 1, 0),
			TextXAlignment = "Left",
			TextTruncate = "AtEnd",
			LayoutOrder = 2,
			ThemeTag = {
				TextColor3 = "Text",
			},
			Text = "--",
		})

		local multiCountLabel = New("TextLabel", {
			Name = "CountText",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "0",
			TextSize = 10,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			TextColor3 = Color3.new(1, 1, 1),
		})

		local multiCountBadge = New("Frame", {
			Name = "MultiCountBadge",
			Size = UDim2.fromOffset(18, 15),
			Position = UDim2.new(1, -25, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BorderSizePixel = 0,
			BackgroundTransparency = 0.12,
			Visible = false,
			ZIndex = 4,
			ThemeTag = { BackgroundColor3 = "Primary" },
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			multiCountLabel,
		})

		local popBadgeIcon = New("ImageLabel", {
			Name = "Chevron",
			Image = DropdownIconData and DropdownIconData[1] or "",
			ImageRectOffset = DropdownIconData and DropdownIconData[2] and DropdownIconData[2].ImageRectPosition or Vector2.zero,
			ImageRectSize = DropdownIconData and DropdownIconData[2] and DropdownIconData[2].ImageRectSize or Vector2.zero,
			Size = UDim2.fromOffset(10, 10),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ThemeTag = { ImageColor3 = "Text" },
		})

		local popBadge = New("Frame", {
			Name = "PopUpBadge",
			Size = UDim2.fromOffset(18, 18),
			Position = UDim2.new(1, -4, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BorderSizePixel = 0,
			BackgroundTransparency = 0.86,
			ZIndex = 4,
			ThemeTag = { BackgroundColor3 = "Text" },
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = 0.86,
				ThemeTag = { Color = "Outline" },
			}),
			popBadgeIcon,
		})

		local pillGlint = New("Frame", {
			Name = "TopGlint",
			Size = UDim2.new(1, -22, 0, 1),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.78,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, {
			New("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.25, 0.15),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(0.75, 0.15),
					NumberSequenceKeypoint.new(1, 1),
				}),
			}),
		})

		local innerPill = New("Frame", {
			Name = "Frame",
			Size = UDim2.fromScale(1, 1),
			BorderSizePixel = 0,
			ZIndex = 1,
			ThemeTag = {
				BackgroundColor3 = "LabelBackground",
				BackgroundTransparency = "LabelBackgroundTransparency",
			},
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			New("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 242, 248)),
				}),
			}),
			New("UIPadding", {
				PaddingLeft = UDim.new(0, 11),
				PaddingRight = UDim.new(0, 8),
			}),
			New("UIListLayout", {
				FillDirection = "Horizontal",
				Padding = UDim.new(0, 6),
				VerticalAlignment = "Center",
				HorizontalAlignment = "Left",
				SortOrder = "LayoutOrder",
			}),
			pillColorDot,
			valueTextLabel,
		})

		-- Apply authentic 2-line optical Fresnel stroke around Corner-99 pill
		local pillDoubleStroke = FrostedGlass.ApplyDoubleStroke(innerPill, 99, {
			Variant = "Pill",
			InnerZIndex = 3,
		})

		local pillHolder = New("Frame", {
			Name = "Frame",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, {
			innerPill,
			pillGlint,
			multiCountBadge,
			popBadge,
		})

		local pillScale = New("UIScale", { Scale = 1 })

		Dropdown.UIElements.Dropdown = New("TextButton", {
			Name = "MacProDropdownPill",
			Size = UDim2.new(0, Dropdown.Width, 0, 26),
			Position = UDim2.new(1, 0, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			ZIndex = 2,
			Parent = dropdownControlParent,
		}, {
			pillScale,
			pillHolder,
		})

		Dropdown.UIElements.PillInner = innerPill
		Dropdown.UIElements.PillDoubleStroke = pillDoubleStroke
		Dropdown.UIElements.PopUpBadge = popBadge
		Dropdown.UIElements.PopUpBadgeIcon = popBadgeIcon
		Dropdown.UIElements.MultiCountBadge = multiCountBadge
		Dropdown.UIElements.MultiCountLabel = multiCountLabel
		Dropdown.UIElements.PillColorDot = pillColorDot

		local function syncPillTheme()
			if not innerPill or not innerPill.Parent then
				return
			end
			local isLight = FrostedGlass.IsLightTheme()
			pillDoubleStroke:ApplyTheme(false)
			pillGlint.BackgroundTransparency = isLight and 0.25 or 0.78
		end
		syncPillTheme()
		if Creator.OnThemeChange then
			Creator:OnThemeChange(syncPillTheme)
		end

		function Dropdown:_SetTriggerOpenState(isOpen)
			if isOpen then
				local primary = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")
				Tween(popBadge, 0.14, { BackgroundColor3 = primary, BackgroundTransparency = 0.14 }):Play()
				Tween(popBadgeIcon, 0.14, { ImageColor3 = Color3.new(1, 1, 1) }):Play()
				pillDoubleStroke:SetHover(1.0, 0.14)
				Tween(pillDoubleStroke.OuterStroke, 0.14, { Color = primary, Transparency = 0.34 }):Play()
			else
				local textCol = Creator.GetThemeProperty("Text", Creator.Theme) or Color3.new(1, 1, 1)
				Tween(popBadge, 0.14, { BackgroundColor3 = textCol, BackgroundTransparency = 0.86 }):Play()
				Tween(popBadgeIcon, 0.14, { ImageColor3 = textCol }):Play()
				pillDoubleStroke:SetHover(0, 0.14)
				pillDoubleStroke:ApplyTheme(true)
			end
		end

		Creator.AddSignal(Dropdown.UIElements.Dropdown.MouseEnter, function()
			if Dropdown.Locked then
				return
			end
			if not Dropdown.Opened then
				Tween(popBadge, 0.12, { BackgroundTransparency = 0.76 }):Play()
				pillDoubleStroke:SetHover(0.7, 0.12)
			end
		end)
		Creator.AddSignal(Dropdown.UIElements.Dropdown.MouseLeave, function()
			Tween(pillScale, 0.12, { Scale = 1 }):Play()
			if not Dropdown.Opened then
				Tween(popBadge, 0.12, { BackgroundTransparency = 0.86 }):Play()
				pillDoubleStroke:SetHover(0, 0.12)
			end
		end)
		Creator.AddSignal(Dropdown.UIElements.Dropdown.MouseButton1Down, function()
			if not Dropdown.Locked then
				Tween(pillScale, 0.08, { Scale = 0.97 }):Play()
			end
		end)
		Creator.AddSignal(Dropdown.UIElements.Dropdown.InputEnded, function()
			Tween(pillScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		end)
	else
		New("ImageLabel", {
			Image = DropdownIconData and DropdownIconData[1] or "",
			ImageRectOffset = DropdownIconData and DropdownIconData[2] and DropdownIconData[2].ImageRectPosition or Vector2.zero,
			ImageRectSize = DropdownIconData and DropdownIconData[2] and DropdownIconData[2].ImageRectSize or Vector2.zero,
			Size = UDim2.fromOffset(13, 13),
			Position = UDim2.new(1, 0, 0.5, 0),
			BackgroundTransparency = 1,
			ThemeTag = { ImageColor3 = "Icon" },
			AnchorPoint = Vector2.new(1, 0.5),
			Parent = dropdownControlParent,
		})
	end

	Dropdown.DropdownMenu = CreateDropdown(Config, Dropdown, Element, isMenu and "Menu" or "Dropdown")

	Dropdown.Display = Dropdown.DropdownMenu.Display
	Dropdown.Refresh = Dropdown.DropdownMenu.Refresh
	Dropdown.Select = Dropdown.DropdownMenu.Select
	Dropdown.SelectAll = Dropdown.DropdownMenu.SelectAll
	Dropdown.InvertSelection = Dropdown.DropdownMenu.InvertSelection
	Dropdown.ClearSelection = Dropdown.DropdownMenu.ClearSelection
	Dropdown.Reset = Dropdown.DropdownMenu.Reset
	Dropdown.SetSearch = Dropdown.DropdownMenu.SetSearch
	Dropdown.GetSelectedCount = Dropdown.DropdownMenu.GetSelectedCount
	Dropdown.LockValues = Dropdown.DropdownMenu.LockValues
	Dropdown.Open = Dropdown.DropdownMenu.Open
	Dropdown.Close = Dropdown.DropdownMenu.Close

	function Dropdown:RefreshFrom(provider)
		local fn = provider or Dropdown.ValuesProvider
		if typeof(fn) == "function" then
			local newValues = fn()
			if typeof(newValues) == "table" then
				Dropdown:Refresh(newValues)
			end
		end
	end

	function Dropdown:Lock()
		Dropdown.Locked = true
		if Dropdown.Opened or (Dropdown.UIElements.MenuCanvas and Dropdown.UIElements.MenuCanvas.Visible) then
			Dropdown:Close()
		end
		return Dropdown.DropdownFrame:Lock(Dropdown.LockedTitle)
	end
	function Dropdown:Unlock()
		Dropdown.Locked = false
		return Dropdown.DropdownFrame:Unlock()
	end

	if Dropdown.Locked then
		Dropdown:Lock()
	end

	return Dropdown.__type, Dropdown
end

return Element
