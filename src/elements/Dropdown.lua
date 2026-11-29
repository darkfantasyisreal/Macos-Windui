local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))
local Mouse = cloneref(game:GetService("Players")).LocalPlayer:GetMouse()
local Camera = cloneref(game:GetService("Workspace")).CurrentCamera

local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local CreateLabel = require("../components/ui/Label").New
local CreateInput = require("../components/ui/Input").New
local CreateDropdown = require("../components/ui/Dropdown").New

local CurrentCamera = workspace.CurrentCamera

local Element = {
	UICorner = 10,
	UIPadding = 12,
	MenuCorner = 10,
	MenuPadding = 5,
	TabPadding = 9,
	SearchBarHeight = 36,
	TabIcon = 16,
}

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

	local Dropdown = {
		__type = "Dropdown",
		Title = Config.Title or "Dropdown",
		Desc = Config.Desc or nil,
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Values = Config.Values or {},
		MenuWidth = Config.MenuWidth or 180,
		Value = Config.Value,
		AllowNone = Config.AllowNone,
		SearchBarEnabled = Config.SearchBarEnabled or false,
		Multi = Config.Multi,
		MultiActions = Config.MultiActions ~= false,
		ValuesProvider = Config.ValuesProvider,
		Callback = Config.Callback or nil,
		IsMenu = isMenu,

		UIElements = {},

		Opened = false,
		Tabs = {},

		Width = Config.Width or 130,
	}

	if Dropdown.Multi and not Dropdown.Value then
		Dropdown.Value = {}
	end
	if Dropdown.Values and typeof(Dropdown.Value) == "number" then
		Dropdown.Value = Dropdown.Values[Dropdown.Value]
	end

	Dropdown.DropdownFrame = require("../components/window/Element")({
		Title = Dropdown.Title,
		Desc = Dropdown.Desc,
		Parent = Config.Parent,
		TextOffset = not isMenu and (Dropdown.Width + 8) or 20,
		Hover = isMenu,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = Dropdown,
		ParentConfig = Config,
		Tags = Config.Tags,
	})

	local dropdownControlParent = Dropdown.DropdownFrame.UIElements.Content or Dropdown.DropdownFrame.UIElements.Main
	if not isMenu then
		Dropdown.UIElements.Dropdown =
			CreateLabel("", nil, dropdownControlParent, nil, 6)

		Dropdown.UIElements.Dropdown.Frame.Frame.TextLabel.TextTruncate = "AtEnd"
		Dropdown.UIElements.Dropdown.Frame.Frame.TextLabel.Size =
			UDim2.new(1, -24, 0, 0)

		Dropdown.UIElements.Dropdown.Size = UDim2.new(0, Dropdown.Width, 0, 24)
		Dropdown.UIElements.Dropdown.Position = UDim2.new(1, 0, 0.5, 0)
		Dropdown.UIElements.Dropdown.AnchorPoint = Vector2.new(1, 0.5)
	end

	Dropdown.DropdownMenu = CreateDropdown(Config, Dropdown, Element, isMenu and "Menu" or "Dropdown")

	Dropdown.Display = Dropdown.DropdownMenu.Display
	Dropdown.Refresh = Dropdown.DropdownMenu.Refresh
	Dropdown.Select = Dropdown.DropdownMenu.Select
	Dropdown.SelectAll = Dropdown.DropdownMenu.SelectAll
	Dropdown.ClearSelection = Dropdown.DropdownMenu.ClearSelection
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

	local DropdownIconData = Creator.Icon("sfsymbols:chevronUpChevronDown") or Creator.Icon("chevrons-up-down")
	if Dropdown.UIElements.Dropdown then
		-- Iconic macOS Sequoia NSPopUpButton trailing dual-chevron pill
		local popBadge = New("Frame", {
			Name = "PopUpBadge",
			Size = UDim2.fromOffset(16, 16),
			Position = UDim2.new(1, -4, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BorderSizePixel = 0,
			BackgroundTransparency = 0.85,
			ZIndex = 3,
			ThemeTag = { BackgroundColor3 = "Text" },
			Parent = Dropdown.UIElements.Dropdown.Frame,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 4) }),
			New("ImageLabel", {
				Image = DropdownIconData and DropdownIconData[1] or "",
				ImageRectOffset = DropdownIconData and DropdownIconData[2] and DropdownIconData[2].ImageRectPosition or Vector2.zero,
				ImageRectSize = DropdownIconData and DropdownIconData[2] and DropdownIconData[2].ImageRectSize or Vector2.zero,
				Size = UDim2.fromOffset(10, 10),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				ThemeTag = { ImageColor3 = "Text" },
			}),
		})
		Creator.AddSignal(Dropdown.UIElements.Dropdown.MouseEnter, function()
			Tween(popBadge, 0.12, { BackgroundTransparency = 0.76 }):Play()
		end)
		Creator.AddSignal(Dropdown.UIElements.Dropdown.MouseLeave, function()
			Tween(popBadge, 0.12, { BackgroundTransparency = 0.85 }):Play()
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

	function Dropdown:Lock()
		Dropdown.Locked = true
		if Dropdown.Opened or Dropdown.UIElements.MenuCanvas.Visible then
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
