local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))

local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local Element = {
	UICorner = 6,
	UIPadding = 8,
}

local CreateLabel = require("../components/ui/Label").New

local MOUSE_NAMES_BY_TYPE = {
	[Enum.UserInputType.MouseButton1] = "MouseLeftButton",
	[Enum.UserInputType.MouseButton2] = "MouseRightButton",
	[Enum.UserInputType.MouseButton3] = "MouseMiddleButton",
}

local MOUSE_ALIASES = {
	MouseLeft = "MouseLeftButton",
	MouseRight = "MouseRightButton",
	MouseMiddle = "MouseMiddleButton",
	MouseButton1 = "MouseLeftButton",
	MouseButton2 = "MouseRightButton",
	MouseButton3 = "MouseMiddleButton",
}

local VALID_MODES = {
	Toggle = true,
	Hold = true,
	Always = true,
}

local MODE_ORDER = { "Toggle", "Hold", "Always" }
local MODE_SHORT = {
	Toggle = "TGL",
	Hold = "HLD",
	Always = "ALW",
}

local SHORT_KEY_LABELS = {
	MouseLeftButton = "MB1",
	MouseRightButton = "MB2",
	MouseMiddleButton = "MB3",
	RightShift = "⇧R",
	LeftShift = "⇧L",
	RightControl = "⌃R",
	LeftControl = "⌃L",
	RightAlt = "⌥R",
	LeftAlt = "⌥L",
	RightMeta = "⌘R",
	LeftMeta = "⌘L",
	RightSuper = "⌘R",
	LeftSuper = "⌘L",
	Backspace = "⌫",
	Delete = "Del",
	Return = "↵",
	Space = "␣",
	Tab = "Tab",
	Escape = "Esc",
	CapsLock = "Caps",
	Up = "↑",
	Down = "↓",
	Left = "←",
	Right = "→",
	PageUp = "PgUp",
	PageDown = "PgDn",
	Home = "Home",
	End = "End",
	Insert = "Ins",
	Zero = "0",
	One = "1",
	Two = "2",
	Three = "3",
	Four = "4",
	Five = "5",
	Six = "6",
	Seven = "7",
	Eight = "8",
	Nine = "9",
	Minus = "-",
	Equals = "=",
	LeftBracket = "[",
	RightBracket = "]",
	BackSlash = "\\",
	Semicolon = ";",
	Quote = "'",
	Comma = ",",
	Period = ".",
	Slash = "/",
	Backquote = "`",
}

local function NormalizeKeyCode(value)
	if value == nil or value == "" or value == "None" then
		return "None"
	end
	if typeof(value) == "EnumItem" then
		return MOUSE_NAMES_BY_TYPE[value] or value.Name
	elseif type(value) == "string" then
		return MOUSE_ALIASES[value] or value
	end
	return "F"
end

local function NormalizeMode(mode)
	if type(mode) == "string" and VALID_MODES[mode] then
		return mode
	end
	return "Toggle"
end

local function FormatShortKey(keyName)
	return SHORT_KEY_LABELS[keyName] or tostring(keyName or "None")
end

local function GetInputKeyName(input)
	if input.UserInputType == Enum.UserInputType.Keyboard then
		if input.KeyCode == Enum.KeyCode.Unknown then
			return nil
		end
		return input.KeyCode.Name
	end
	return MOUSE_NAMES_BY_TYPE[input.UserInputType]
end

Element.NormalizeKeyCode = NormalizeKeyCode
Element.NormalizeMode = NormalizeMode
Element.FormatShortKey = FormatShortKey
Element.GetInputKeyName = GetInputKeyName
Element.MODE_ORDER = MODE_ORDER
Element.MODE_SHORT = MODE_SHORT

function Element:New(Config)
	local initialValue = Config.Value ~= nil and NormalizeKeyCode(Config.Value) or "F"
	local initialMode = NormalizeMode(Config.Mode)

	local Keybind = {
		__type = "Keybind",
		Title = Config.Title or "Keybind",
		Desc = Config.Desc or nil,
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Value = initialValue,
		DefaultValue = initialValue,
		Mode = initialMode,
		DefaultMode = initialMode,
		Active = initialMode == "Always" or Config.Active == true,
		Callback = Config.Callback or function() end,
		OnStateChanged = Config.OnStateChanged,
		OnKeyChanged = Config.OnKeyChanged,
		CanChange = Config.CanChange ~= false,
		AllowNone = Config.AllowNone ~= false,
		AllowModeChange = Config.AllowModeChange ~= false,
		ShowInMenu = Config.ShowInMenu ~= false,
		Target = Config.Target,
		Blacklist = Config.Blacklist or {},
		Picking = false,
		UIElements = {},
	}

	local BlacklistedNames = {
		Escape = true,
	}
	for _, item in next, Keybind.Blacklist do
		BlacklistedNames[NormalizeKeyCode(item)] = true
	end

	local CanCallback = true

	local function notifyKeybindMenu()
		if Config.Window and Config.Window.UpdateKeybindMenu then
			Config.Window:UpdateKeybindMenu()
		end
	end

	Keybind.KeybindFrame = require("../components/window/Element")({
		Title = Keybind.Title,
		Desc = Keybind.Desc,
		Parent = Config.Parent,
		TextOffset = Keybind.AllowModeChange and 134 or 90,
		Hover = Keybind.CanChange,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = Keybind,
		ParentConfig = Config,
		Tags = Config.Tags,
	})

	local ControlsHolder = New("Frame", {
		Name = "KeybindControls",
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 0, 26),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BackgroundTransparency = 1,
		Parent = Keybind.KeybindFrame.UIElements.Content or Keybind.KeybindFrame.UIElements.Main,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Right",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 6),
		}),
	})

	local ActiveDot = New("Frame", {
		Name = "ActiveDot",
		Size = UDim2.fromOffset(6, 6),
		BackgroundColor3 = Keybind.Active and Color3.fromHex("#30D158") or Color3.fromHex("#636366"),
		BackgroundTransparency = Keybind.Active and 0 or 0.45,
		LayoutOrder = 1,
		Parent = ControlsHolder,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
	})

	local ModeButton
	if Keybind.AllowModeChange then
		ModeButton = New("TextButton", {
			Name = "ModeButton",
			Size = UDim2.fromOffset(30, 20),
			BackgroundTransparency = 0.89,
			AutoButtonColor = false,
			Text = MODE_SHORT[Keybind.Mode] or "TGL",
			TextSize = 10,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			LayoutOrder = 2,
			ThemeTag = {
				BackgroundColor3 = "Text",
				TextColor3 = "Text",
			},
			Parent = ControlsHolder,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, 5),
			}),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				ThemeTag = {
					Color = "ElementBorder",
					Transparency = "ElementBorderTransparency",
				},
			}),
		})
	end

	Keybind.UIElements.Keybind = CreateLabel(
		FormatShortKey(Keybind.Value),
		nil,
		ControlsHolder,
		nil,
		6
	)
	Keybind.UIElements.Keybind.LayoutOrder = 3
	Keybind.UIElements.Keybind.Frame.Frame.TextLabel.TextSize = 11
	Keybind.UIElements.Keybind.Frame.Frame.TextLabel.TextXAlignment = "Center"
	Keybind.UIElements.Keybind.Frame.Frame.TextLabel.FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold)
	Keybind.UIElements.Keybind.Size =
		UDim2.new(0, math.max(28, 18 + Keybind.UIElements.Keybind.Frame.Frame.TextLabel.TextBounds.X), 0, 22)
	Keybind.UIElements.Keybind.Interactable = false

	Keybind.UIElements.ActiveDot = ActiveDot
	Keybind.UIElements.ModeButton = ModeButton

	local function refreshVisualState()
		Tween(ActiveDot, 0.16, {
			BackgroundColor3 = Keybind.Active and Color3.fromHex("#30D158") or Color3.fromHex("#636366"),
			BackgroundTransparency = Keybind.Active and 0 or 0.45,
		}):Play()
		if ModeButton then
			ModeButton.Text = MODE_SHORT[Keybind.Mode] or "TGL"
		end
	end

	local function updateKeycapSize()
		Keybind.UIElements.Keybind.Size =
			UDim2.new(0, math.max(28, 18 + Keybind.UIElements.Keybind.Frame.Frame.TextLabel.TextBounds.X), 0, 22)
	end

	Creator.AddSignal(
		Keybind.UIElements.Keybind.Frame.Frame.TextLabel:GetPropertyChangedSignal("TextBounds"),
		updateKeycapSize
	)

	function Keybind:Lock()
		Keybind.Locked = true
		CanCallback = false
		return Keybind.KeybindFrame:Lock(Keybind.LockedTitle)
	end
	function Keybind:Unlock()
		Keybind.Locked = false
		CanCallback = true
		return Keybind.KeybindFrame:Unlock()
	end

	function Keybind:GetState()
		if Keybind.Mode == "Always" then
			return true
		end
		return Keybind.Active == true
	end

	function Keybind:SetState(active, fireCallback)
		local nextState = (Keybind.Mode == "Always") and true or (active and true or false)
		Keybind.Active = nextState
		refreshVisualState()
		if Keybind.Target and Keybind.Target.Set and Keybind.Target.Value ~= nextState then
			Keybind.Target:Set(nextState, fireCallback ~= false)
		end
		if fireCallback then
			if Keybind.OnStateChanged then
				Creator.SafeCallback(Keybind.OnStateChanged, nextState, Keybind.Value)
			end
			Creator.SafeCallback(Keybind.Callback, Keybind.Value, nextState)
		end
		notifyKeybindMenu()
		return nextState
	end

	function Keybind:GetMode()
		return Keybind.Mode
	end

	function Keybind:SetMode(mode, skipDirty)
		local nextMode = NormalizeMode(mode)
		Keybind.Mode = nextMode
		if nextMode == "Always" then
			Keybind.Active = true
		elseif nextMode == "Hold" then
			Keybind.Active = false
		end
		refreshVisualState()
		if not skipDirty and Config.Window and Config.Window.MarkConfigDirty then
			Config.Window:MarkConfigDirty(Keybind)
		end
		notifyKeybindMenu()
		return Keybind.Mode
	end

	function Keybind:CycleMode()
		local idx = table.find(MODE_ORDER, Keybind.Mode) or 1
		local nextMode = MODE_ORDER[(idx % #MODE_ORDER) + 1]
		return Keybind:SetMode(nextMode)
	end

	function Keybind:Set(v, mode)
		local nextKey = v
		local nextMode = mode
		if type(v) == "table" then
			nextKey = v.Value or v.Key
			nextMode = nextMode or v.Mode
		end
		local normalizedValue = (nextKey == "None" or nextKey == nil) and "None" or NormalizeKeyCode(nextKey)
		Keybind.Value = normalizedValue
		Keybind.UIElements.Keybind.Frame.Frame.TextLabel.Text = FormatShortKey(normalizedValue)
		updateKeycapSize()
		if normalizedValue == "None" and Keybind.Mode ~= "Always" then
			Keybind.Active = false
			refreshVisualState()
		end
		if nextMode ~= nil then
			Keybind:SetMode(nextMode, true)
		end
		if Keybind.OnKeyChanged then
			Creator.SafeCallback(Keybind.OnKeyChanged, normalizedValue, Keybind.Mode)
		end
		if Config.Window and Config.Window.MarkConfigDirty then
			Config.Window:MarkConfigDirty(Keybind)
		end
		notifyKeybindMenu()
	end

	function Keybind:Clear()
		Keybind:Set("None")
	end

	function Keybind:Reset()
		Keybind:Set(Keybind.DefaultValue, Keybind.DefaultMode)
		if Keybind.Mode ~= "Always" then
			Keybind:SetState(false, false)
		end
	end

	function Keybind:SetVisibleInMenu(visible)
		Keybind.ShowInMenu = visible and true or false
		notifyKeybindMenu()
	end

	if Keybind.Locked then
		Keybind:Lock()
	end

	local pickBeganConn = nil
	local pickEndedConn = nil

	local function stopPicking(nextValue)
		Keybind.Picking = false
		if pickBeganConn then
			pickBeganConn:Disconnect()
			pickBeganConn = nil
		end
		if pickEndedConn then
			pickEndedConn:Disconnect()
			pickEndedConn = nil
		end
		if nextValue ~= nil then
			Keybind:Set(nextValue)
		else
			Keybind.UIElements.Keybind.Frame.Frame.TextLabel.Text = FormatShortKey(Keybind.Value)
			updateKeycapSize()
			notifyKeybindMenu()
		end
	end

	function Keybind:StartPicking()
		if not CanCallback or not Keybind.CanChange then
			return
		end
		if Keybind.Picking then
			stopPicking(Keybind.AllowNone and "None" or nil)
			return
		end

		Keybind.Picking = true
		Keybind.UIElements.Keybind.Frame.Frame.TextLabel.Text = "..."
		updateKeycapSize()
		notifyKeybindMenu()

		local pendingKey = nil
		task.defer(function()
			if not Keybind.Picking then
				return
			end
			pickBeganConn = UserInputService.InputBegan:Connect(function(input)
				if not Keybind.Picking then
					stopPicking(nil)
					return
				end
				if input.UserInputType == Enum.UserInputType.Touch then
					return
				end

				local keyName = GetInputKeyName(input)
				if not keyName then
					return
				end

				if input.KeyCode == Enum.KeyCode.Escape then
					stopPicking(Keybind.AllowNone and "None" or nil)
					return
				end

				if BlacklistedNames[keyName] then
					return
				end

				pendingKey = keyName
				if pickEndedConn then
					pickEndedConn:Disconnect()
				end
				pickEndedConn = UserInputService.InputEnded:Connect(function(endInput)
					local endedName = GetInputKeyName(endInput)
					if pendingKey and endedName == pendingKey then
						stopPicking(pendingKey)
					end
				end)
			end)
		end)
	end

	if ModeButton then
		Creator.AddSignal(ModeButton.MouseButton1Click, function()
			if CanCallback and Keybind.AllowModeChange then
				Keybind:CycleMode()
			end
		end)
		Creator.AddSignal(ModeButton.MouseEnter, function()
			Tween(ModeButton, 0.12, { BackgroundTransparency = 0.8 }):Play()
		end)
		Creator.AddSignal(ModeButton.MouseLeave, function()
			Tween(ModeButton, 0.12, { BackgroundTransparency = 0.88 }):Play()
		end)
	end

	if Config.Window then
		Config.Window.Keybinds = Config.Window.Keybinds or {}
		table.insert(Config.Window.Keybinds, Keybind)
		notifyKeybindMenu()
	end

	Creator.AddSignal(Keybind.KeybindFrame.UIElements.Main.Destroying, function()
		stopPicking(nil)
		if Config.Window and Config.Window.Keybinds then
			for i = #Config.Window.Keybinds, 1, -1 do
				if Config.Window.Keybinds[i] == Keybind then
					table.remove(Config.Window.Keybinds, i)
				end
			end
			notifyKeybindMenu()
		end
	end)

	Creator.AddSignal(Keybind.KeybindFrame.UIElements.Main.MouseButton1Click, function()
		Keybind:StartPicking()
	end)

	Creator.AddSignal(Keybind.KeybindFrame.UIElements.Main.InputBegan, function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton2
			and CanCallback
			and Keybind.AllowModeChange
			and not Keybind.Picking
		then
			Keybind:CycleMode()
		end
	end)

	Creator.AddSignal(UserInputService.InputBegan, function(input, gpe)
		if gpe or UserInputService:GetFocusedTextBox() then
			return
		end
		if not CanCallback or Keybind.Picking or Keybind.Value == "None" then
			return
		end

		local pressed = GetInputKeyName(input)
		if pressed and pressed == Keybind.Value then
			if Keybind.Mode == "Always" then
				Keybind:SetState(true, true)
			elseif Keybind.Mode == "Hold" then
				Keybind:SetState(true, true)
			else
				Keybind:SetState(not Keybind.Active, true)
			end
		end
	end)

	Creator.AddSignal(UserInputService.InputEnded, function(input)
		if not CanCallback or Keybind.Picking or Keybind.Value == "None" or Keybind.Mode ~= "Hold" then
			return
		end
		local released = GetInputKeyName(input)
		if released and released == Keybind.Value and Keybind.Active then
			Keybind:SetState(false, true)
		end
	end)

	refreshVisualState()

	return Keybind.__type, Keybind
end

return Element
