local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local CreateDropdown = require("../components/ui/Dropdown").New

local Element = {
	UICorner = 99,
	UIPadding = 12,
	MenuCorner = 12,
	MenuPadding = 6,
	TabPadding = 8,
	SearchBarHeight = 28,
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

local function isLightTheme()
	if Creator.IsThemeDark then
		return not Creator.IsThemeDark(Creator.Theme)
	end
	local name = string.lower(tostring(Creator.Theme or ""))
	return string.find(name, "light", 1, true) ~= nil
end

function Element:New(Config)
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
		Title = Creator.NormalizeDisplayValue(Config.Title, "Dropdown"),
		Desc = Config.Desc ~= nil and Creator.NormalizeDisplayValue(Config.Desc, "") or nil,
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Values = valuesList,
		MenuWidth = Config.MenuWidth or 214,
		Value = Config.Value,
		DefaultValue = cloneValue(Config.Value),
		AllowNone = Config.AllowNone,
		SearchBarEnabled = autoSearch,
		_SearchExplicit = searchConfig,
		Multi = Config.Multi,
		MultiActions = Config.MultiActions ~= false,
		KeepOpen = Config.KeepOpen,
		ValuesProvider = Config.ValuesProvider,
		Callback = Config.Callback or nil,
		IsMenu = isMenu,

		UIElements = {},

		Opened = false,
		Tabs = {},

		Width = Config.Width or 148,
	}

	if Dropdown.Multi and not Dropdown.Value then
		Dropdown.Value = {}
	end
	if Dropdown.Values and typeof(Dropdown.Value) == "number" then
		Dropdown.Value = Dropdown.Values[Dropdown.Value]
	elseif not Dropdown.Multi and typeof(Dropdown.Value) == "table" and Dropdown.Value.Title == nil then
		local resolved = Creator.NormalizeDisplayValue(Dropdown.Value, "")
		Dropdown.Value = (resolved ~= "" and resolved) or nil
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
	local DropdownIconData = Creator.Icon("chevron-down") or Creator.Icon("sfsymbols:chevronDown")

	if not isMenu then
		-- =====================================================================
		-- STANDARD MACOS NSPOPUPBUTTON CAPSULE PILL (Corner 99 + Clean Single Stroke)
		-- Matches Reference Image 2: raised clean pill + single downward chevron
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
		})

		local valueTextLabel = New("TextLabel", {
			Name = "TextLabel",
			BackgroundTransparency = 1,
			TextSize = 13,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			Size = UDim2.new(1, 0, 1, 0),
			TextXAlignment = "Left",
			TextTruncate = "AtEnd",
			LayoutOrder = 2,
			ThemeTag = {
				TextColor3 = "Text",
			},
			Text = "--",
		})

		local innerPadding = New("UIPadding", {
			PaddingLeft = UDim.new(0, 13),
			PaddingRight = UDim.new(0, 29),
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
			Size = UDim2.fromOffset(18, 16),
			Position = UDim2.new(1, -28, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BorderSizePixel = 0,
			BackgroundTransparency = 0.14,
			Visible = false,
			ZIndex = 5,
			ThemeTag = { BackgroundColor3 = "Primary" },
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			multiCountLabel,
		})

		local chevronIcon = New("ImageLabel", {
			Name = "Chevron",
			Image = DropdownIconData and DropdownIconData[1] or "",
			ImageRectOffset = DropdownIconData and DropdownIconData[2] and DropdownIconData[2].ImageRectPosition or Vector2.zero,
			ImageRectSize = DropdownIconData and DropdownIconData[2] and DropdownIconData[2].ImageRectSize or Vector2.zero,
			Size = UDim2.fromOffset(14, 14),
			Position = UDim2.new(1, -11, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundTransparency = 1,
			Rotation = 0,
			ImageTransparency = 0.10,
			ZIndex = 5,
			ThemeTag = { ImageColor3 = "Text" },
		})

		local pillStroke = New("UIStroke", {
			Name = "DropdownStroke",
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Color3.fromHex("#D2D6E0"),
			Transparency = 0.25,
		})

		local initWin11 = Config.Window and Config.Window.IsWindows11 == true
		local pillCorner = New("UICorner", { CornerRadius = UDim.new(0, initWin11 and 5 or 99) })
		local innerPill = New("Frame", {
			Name = "Frame",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("#FFFFFF"),
			BackgroundTransparency = 0.02,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 1,
		}, {
			pillCorner,
			pillStroke,
			innerPadding,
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

		if Config.Window and Config.Window.OnStyleChanged then
			local unsubStyle = Config.Window:OnStyleChanged(function(st)
				if pillCorner and pillCorner.Parent then
					pillCorner.CornerRadius = UDim.new(0, st == "Windows11" and 5 or 99)
				end
			end)
			innerPill.Destroying:Once(function()
				if unsubStyle then
					pcall(unsubStyle)
					unsubStyle = nil
				end
			end)
		end

		local pillHolder = New("Frame", {
			Name = "Frame",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, {
			innerPill,
			multiCountBadge,
			chevronIcon,
		})

		local pillScale = New("UIScale", { Scale = 1 })

		Dropdown.UIElements.Dropdown = New("TextButton", {
			Name = "MacDropdownPill",
			Size = UDim2.new(0, Dropdown.Width, 0, 30),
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

		Dropdown.UIElements.PillHolder = pillHolder
		Dropdown.UIElements.PillInner = innerPill
		Dropdown.UIElements.PillInnerPadding = innerPadding
		Dropdown.UIElements.DropdownStroke = pillStroke
		Dropdown.UIElements.Chevron = chevronIcon
		Dropdown.UIElements.MultiCountBadge = multiCountBadge
		Dropdown.UIElements.MultiCountLabel = multiCountLabel
		Dropdown.UIElements.PillColorDot = pillColorDot

		local function syncPillTheme(animate)
			if not innerPill or not innerPill.Parent then
				return
			end
			local light = isLightTheme()
			local bg = light and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2C2D33")
			local bgT = light and 0.01 or 0.04
			local strokeCol = light and Color3.fromHex("#D6DAE4") or Color3.fromHex("#FFFFFF")
			local strokeT = light and 0.25 or 0.90
			if Dropdown.Opened then
				strokeCol = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")
				strokeT = 0.28
			end
			if animate then
				Tween(innerPill, 0.14, { BackgroundColor3 = bg, BackgroundTransparency = bgT }):Play()
				Tween(pillStroke, 0.14, { Color = strokeCol, Transparency = strokeT }):Play()
			else
				innerPill.BackgroundColor3 = bg
				innerPill.BackgroundTransparency = bgT
				pillStroke.Color = strokeCol
				pillStroke.Transparency = strokeT
			end
		end
		syncPillTheme(false)
		if Creator.OnThemeChange then
			local pillThemeConn = Creator:OnThemeChange(function()
				syncPillTheme(false)
			end)
			if pillThemeConn and pillThemeConn.Disconnect then
				Dropdown.UIElements.Dropdown.Destroying:Once(function()
					if pillThemeConn and pillThemeConn.Disconnect then
						pcall(function()
							pillThemeConn:Disconnect()
						end)
						pillThemeConn = nil
					end
				end)
			end
		end

		function Dropdown:_SetTriggerOpenState(isOpen)
			local light = isLightTheme()
			if isOpen then
				local primary = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")
				Tween(chevronIcon, 0.18, { Rotation = 180, ImageTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(pillStroke, 0.14, { Color = primary, Transparency = 0.28 }):Play()
			else
				local strokeCol = light and Color3.fromHex("#D6DAE4") or Color3.fromHex("#FFFFFF")
				local strokeT = light and 0.25 or 0.90
				Tween(chevronIcon, 0.16, { Rotation = 0, ImageTransparency = 0.10 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(pillStroke, 0.14, { Color = strokeCol, Transparency = strokeT }):Play()
			end
		end

		Creator.AddSignal(Dropdown.UIElements.Dropdown.MouseEnter, function()
			if Dropdown.Locked or Dropdown.Opened then
				return
			end
			local light = isLightTheme()
			Tween(pillStroke, 0.12, { Transparency = light and 0.12 or 0.72 }):Play()
		end)
		Creator.AddSignal(Dropdown.UIElements.Dropdown.MouseLeave, function()
			Tween(pillScale, 0.12, { Scale = 1 }):Play()
			if not Dropdown.Opened then
				syncPillTheme(true)
			end
		end)
		Creator.AddSignal(Dropdown.UIElements.Dropdown.MouseButton1Down, function()
			if not Dropdown.Locked then
				Tween(pillScale, 0.08, { Scale = 0.98 }):Play()
			end
		end)
		Creator.AddSignal(Dropdown.UIElements.Dropdown.InputEnded, function()
			Tween(pillScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out):Play()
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
