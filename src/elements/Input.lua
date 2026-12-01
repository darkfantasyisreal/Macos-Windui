local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local Element = {
	UICorner = 8,
	UIPadding = 8,
}

local CreateButton = require("../components/ui/Button").New
local CreateInput = require("../components/ui/Input").New

function Element:New(Config)
	local isStepper = Config.Stepper == true
	local isNumeric = Config.Numeric == true or isStepper
	local onChangeCallback = type(Config.OnChange) == "function" and Config.OnChange or nil
	local fireOnChange = (Config.OnChange == true) or (Config.TriggerOn == "Changed") or (onChangeCallback ~= nil)

	local Input = {
		__type = "Input",
		Title = Config.Title or "Input",
		Desc = Config.Desc or nil,
		Type = Config.Type or "Input", -- Input or Textarea
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		InputIcon = Config.InputIcon or false,
		Placeholder = Config.Placeholder or (isNumeric and "0" or "Enter Text..."),
		Value = Config.Value ~= nil and Config.Value or (isNumeric and (Config.Min or 0) or ""),
		OnChange = fireOnChange,
		OnChangeCallback = onChangeCallback,
		Masked = Config.Masked == true or Config.Password == true,
		Numeric = isNumeric,
		Stepper = isStepper,
		Min = Config.Min,
		Max = Config.Max,
		Step = Config.Step or 1,
		ClearButton = Config.ClearButton ~= false and Config.ClearButton or false,
		Callback = Config.Callback or function() end,
		ClearTextOnFocus = Config.ClearTextOnFocus or false,
		UIElements = {},

		Width = Config.Width or (isStepper and 136 or 148),
	}

	local CanCallback = true

	local function clampNumeric(val)
		local n = tonumber(val)
		if not n or n ~= n or math.abs(n) == math.huge then
			n = tonumber(Input.Value) or Input.Min or 0
		end
		if Input.Min ~= nil then
			n = math.max(n, Input.Min)
		end
		if Input.Max ~= nil then
			n = math.min(n, Input.Max)
		end
		if Input.Step and Input.Step % 1 == 0 then
			n = math.floor(n + 0.5)
		else
			n = tonumber(string.format("%.4f", n)) or n
		end
		return n
	end

	Input.InputFrame = require("../components/window/Element")({
		Title = Input.Title,
		Desc = Input.Desc,
		Parent = Config.Parent,
		TextOffset = Input.Type == "Textarea" and 0 or (Input.Width + 8),
		Hover = false,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = Input,
		ParentConfig = Config,
		Tags = Config.Tags,
	})

	local controlParent = Input.Type == "Textarea" and Input.InputFrame.UIElements.Container
		or (Input.InputFrame.UIElements.Content or Input.InputFrame.UIElements.Main)

	local StepperHolder
	local InputParent = controlParent
	if isStepper and Input.Type ~= "Textarea" then
		StepperHolder = New("Frame", {
			Size = UDim2.new(0, Input.Width, 0, 26),
			Position = UDim2.new(1, 0, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundTransparency = 1,
			Parent = controlParent,
		}, {
			New("UIListLayout", {
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				Padding = UDim.new(0, 4),
			}),
		})
		InputParent = StepperHolder
	end

	local function makeStepButton(sfName, fallbackName, order, deltaSign)
		local d = Creator.Icon(sfName) or Creator.Icon(fallbackName)
		local btn = New("TextButton", {
			Name = deltaSign < 0 and "StepMinus" or "StepPlus",
			Size = UDim2.fromOffset(24, 24),
			LayoutOrder = order,
			Text = "",
			AutoButtonColor = false,
			BorderSizePixel = 0,
			Active = true,
			ThemeTag = {
				BackgroundColor3 = "LabelBackground",
				BackgroundTransparency = "LabelBackgroundTransparency",
			},
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, 6),
			}),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				ThemeTag = {
					Color = "ElementBorder",
					Transparency = "ElementBorderTransparency",
				},
			}),
			New("ImageLabel", {
				Size = UDim2.fromOffset(10, 10),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = d and d[1] or "",
				ImageRectSize = d and d[2] and d[2].ImageRectSize or Vector2.zero,
				ImageRectOffset = d and d[2] and d[2].ImageRectPosition or Vector2.zero,
				ThemeTag = {
					ImageColor3 = "Icon",
				},
			}),
		})
		btn.Parent = StepperHolder
		Creator.AddSignal(btn.MouseEnter, function()
			if CanCallback then
				Tween(btn, 0.1, { BackgroundTransparency = 0.04 }):Play()
			end
		end)
		Creator.AddSignal(btn.MouseLeave, function()
			local baseT = Creator.GetThemeProperty("LabelBackgroundTransparency", Creator.Theme)
			Tween(btn, 0.12, { BackgroundTransparency = baseT ~= nil and baseT or 0.18 }):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Click, function()
			if CanCallback then
				local current = tonumber(Input.Value) or Input.Min or 0
				Input:Set(clampNumeric(current + (Input.Step * deltaSign)), false)
			end
		end)
		return btn
	end

	if isStepper and Input.Type ~= "Textarea" then
		makeStepButton("sfsymbols:minus", "minus", 1, -1)
	end

	local inputRadius = (Input.Type == "Textarea") and 10 or (Config.Radius or 99)
	local InputComponent = CreateInput(
		Input.Placeholder,
		Input.InputIcon,
		InputParent,
		Input.Type,
		function(v)
			Input:Set(v, true)
		end,
		Input.OnChange,
		inputRadius,
		Input.ClearTextOnFocus,
		false,
		{
			Masked = Input.Masked,
			ClearButton = Input.ClearButton,
		}
	)

	if isStepper and Input.Type ~= "Textarea" then
		InputComponent.LayoutOrder = 2
		InputComponent.Size = UDim2.new(1, -(24 * 2) - 8, 0, 28)
		makeStepButton("sfsymbols:plus", "plus", 3, 1)
		InputComponent.Frame.Frame.TextBox.TextXAlignment = "Center"
	elseif Input.Type ~= "Textarea" then
		InputComponent.Size = UDim2.new(0, Input.Width, 0, 30)
		InputComponent.Position = UDim2.new(1, 0, 0.5, 0)
		InputComponent.AnchorPoint = Vector2.new(1, 0.5)
	else
		InputComponent.Size = UDim2.new(1, 0, 0, 118)
	end

	function Input:Lock()
		Input.Locked = true
		CanCallback = false
		return Input.InputFrame:Lock(Input.LockedTitle)
	end
	function Input:Unlock()
		Input.Locked = false
		CanCallback = true
		return Input.InputFrame:Unlock()
	end

	function Input:Set(v, IsUserInput, skipCallback)
		if not CanCallback and not skipCallback then
			return
		end

		local nextValue = v
		if Input.Numeric then
			nextValue = clampNumeric(v)
			if Input.OnChange and IsUserInput and tostring(v) == "" then
				return
			end
		end

		Input.Value = nextValue
		if not IsUserInput or Input.Numeric then
			InputComponent.Frame.Frame.TextBox.Text = tostring(nextValue)
		end

		if not skipCallback then
			if Input.OnChangeCallback then
				Creator.SafeCallback(Input.OnChangeCallback, nextValue)
			end
			Creator.SafeCallback(Input.Callback, nextValue)
		end
		if Config.Window and Config.Window.MarkConfigDirty then
			Config.Window:MarkConfigDirty(Input)
		end
	end

	function Input:SetPlaceholder(v)
		InputComponent.Frame.Frame.TextBox.PlaceholderText = v
		Input.Placeholder = v
	end

	local shouldFireInit = (Config.FireOnInit == true) or (Config.Value ~= nil)
	Input:Set(Input.Value, false, not shouldFireInit)

	if Input.Locked then
		Input:Lock()
	end

	return Input.__type, Input
end

return Element
