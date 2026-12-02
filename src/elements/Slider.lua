local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))
local RunService = cloneref(game:GetService("RunService"))

local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local Element = {}

local IsSliderHolding = false

function Element:New(Config)
	local Slider = {
		__type = "Slider",
		Title = Config.Title or nil,
		Desc = Config.Desc or nil,
		Locked = Config.Locked or nil,
		LockedTitle = Config.LockedTitle,
		Value = Config.Value or {},
		Icons = Config.Icons or nil,
		IsTooltip = Config.IsTooltip or false,
		IsTextbox = Config.IsTextbox,
		Step = Config.Step or 1,
		Callback = Config.Callback or function() end,
		UIElements = {},
		IsFocusing = false,

		Width = Config.Width or 114,
		TextBoxWidth = Config.Window.NewElements and 40 or 30,
		ThumbSize = (Config.Window and Config.Window.IsMacOS and not Config.Window.NewElements) and 14 or 13,
		IconSize = 26,
	}
	if typeof(Slider.Icons) == "table" and next(Slider.Icons) == nil then
		Slider.Icons = {
			From = "sfsymbols:sunMinFill",
			To = "sfsymbols:sunMaxFill",
		}
	end
	if Slider.IsTextbox == nil and Slider.Title == nil then
		Slider.IsTextbox = false
	else
		Slider.IsTextbox = Slider.IsTextbox ~= false
	end

	local function GetSafeRatio(val, minVal, maxVal)
		local span = maxVal - minVal
		if span == 0 then
			return val >= maxVal and 1 or 0
		end
		return math.clamp((val - minVal) / span, 0, 1)
	end

	local isTouch
	local moveconnection
	local releaseconnection
	local Value = Slider.Value.Default or Slider.Value.Min or 0

	local LastValue = Value
	local delta = GetSafeRatio(Value, Slider.Value.Min or 0, Slider.Value.Max or 100)

	local CanCallback = true
	local IsFloat = Slider.Step % 1 ~= 0

	local function FormatValue(val)
		if IsFloat then
			return tonumber(string.format("%.2f", val))
		end
		return math.floor(val + 0.5)
	end

	local function CalculateValue(rawValue)
		return math.floor(rawValue / Slider.Step + 0.5) * Slider.Step
	end

	local IconFrom, IconTo
	local TotalSliderWidth = 32
	if Slider.Icons then
		if Slider.Icons.From then
			IconFrom = Creator.Image(
				Slider.Icons.From,
				Slider.Icons.From,
				0,
				Config.Window.Folder,
				"SliderIconFrom",
				true,
				true,
				"SliderIconFrom"
			)
			IconFrom.Size = UDim2.new(0, Slider.IconSize, 0, Slider.IconSize)
			TotalSliderWidth = TotalSliderWidth + Slider.IconSize - 2
		end
		if Slider.Icons.To then
			IconTo = Creator.Image(
				Slider.Icons.To,
				Slider.Icons.To,
				0,
				Config.Window.Folder,
				"SliderIconTo",
				true,
				true,
				"SliderIconTo"
			)
			IconTo.Size = UDim2.new(0, Slider.IconSize, 0, Slider.IconSize)
			TotalSliderWidth = TotalSliderWidth + Slider.IconSize - 2
		end
	end
	Slider.SliderFrame = require("../components/window/Element")({
		Title = Slider.Title,
		Desc = Slider.Desc,
		Parent = Config.Parent,
		TextOffset = Slider.Title ~= nil and (Slider.Width + 22) or 0,
		Hover = false,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = Slider,
		ParentConfig = Config,
		Tags = Config.Tags,
	})

	-- macOS 26 Tahoe horizontal white capsule pill thumb (28x18 rest -> 32x19 active)
	local restThumbW = 28
	local restThumbH = 18
	local dragThumbW = 32
	local dragThumbH = 19

	local ThumbShadow = New("Frame", {
		Name = "ThumbShadow",
		Size = UDim2.new(1, 4, 1, 4),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.84,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
	})

	local Thumb = New("Frame", {
		Name = "Thumb",
		Size = UDim2.fromOffset(restThumbW, restThumbH),
		Position = UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = Vector2.new(delta, 0.5),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 3,
		ThemeTag = {
			BackgroundColor3 = "SliderThumb",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		New("UIStroke", {
			Name = "ThumbStroke",
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Color3.new(0, 0, 0),
			Transparency = 0.84,
		}),
		ThumbShadow,
	})

	local FillGradient = New("UIGradient", {
		Name = "FillGradient",
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(224, 232, 246)),
			ColorSequenceKeypoint.new(0.65, Color3.fromRGB(246, 250, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
		}),
	})

	Slider.UIElements.SliderIcon = New("Frame", {
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
		Size = UDim2.new(1, not Slider.IsTextbox and -TotalSliderWidth or (-50), 0, 5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Name = "Frame",
		ThemeTag = {
			BackgroundColor3 = "Text",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		New("Frame", {
			Name = "Frame",
			Size = UDim2.new(delta, 0, 1, 0),
			BorderSizePixel = 0,
			BackgroundTransparency = 0,
			ThemeTag = {
				BackgroundColor3 = "Slider",
			},
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			FillGradient,
			Thumb,
		}),
	})

	local function syncFillGradient()
		local fill = Slider.UIElements.SliderIcon and Slider.UIElements.SliderIcon:FindFirstChild("Frame")
		if fill and FillGradient then
			FillGradient.Enabled = (fill:FindFirstChild("LibraryGradient") == nil)
		end
	end
	syncFillGradient()

	local isTouchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	Slider.UIElements.SliderContainer = New("Frame", {
		Size = UDim2.new(Slider.Title == nil and 1 or 0, Slider.Title == nil and 0 or (Slider.Width + 14), 0, isTouchOnly and 32 or 24),
		Position = UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Parent = Slider.SliderFrame.UIElements.Content or Slider.SliderFrame.UIElements.Main,
	}, {
		New("UIListLayout", {
			Padding = UDim.new(0, 10),
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = Slider.Icons
					and (Slider.Icons.From and (Slider.Icons.To and "Center" or "Left") or Slider.Icons.To and "Right")
				or "Right",
		}),
		IconFrom,
		Slider.UIElements.SliderIcon,
		IconTo,
		New("TextBox", {
			Size = UDim2.fromOffset(40, 22),
			TextXAlignment = "Center",
			Text = FormatValue(Value),
			ThemeTag = {
				TextColor3 = "Text",
				BackgroundColor3 = "LabelBackground",
				BackgroundTransparency = "LabelBackgroundTransparency",
			},
			TextTransparency = 0.08,
			TextSize = 11,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			BorderSizePixel = 0,
			LayoutOrder = 99,
			Visible = Slider.IsTextbox,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = 0.86,
				ThemeTag = { Color = "Outline" },
			}),
		}),
	})

	local Tooltip
	if Slider.IsTooltip then
		Tooltip = require("../components/ui/Tooltip").New(
			Value,
			Slider.UIElements.SliderIcon.Frame.Thumb,
			true,
			"Secondary",
			"Small",
			false
		)
		Tooltip.Container.AnchorPoint = Vector2.new(0.5, 1)
		Tooltip.Container.Position = UDim2.new(0.5, 0, 0, -8)
	end

	function Slider:Lock()
		Slider.Locked = true
		CanCallback = false
		return Slider.SliderFrame:Lock(Slider.LockedTitle)
	end
	function Slider:Unlock()
		Slider.Locked = false
		CanCallback = true
		return Slider.SliderFrame:Unlock()
	end

	if Slider.Locked then
		Slider:Lock()
	end

	--local ScrollingFrameParent = Slider.SliderFrame.Parent:IsA("ScrollingFrame") and Slider.SliderFrame.Parent or Slider.SliderFrame.Parent.Parent.Parent
	local ScrollingFrameParent = Config.Tab and Config.Tab.UIElements and Config.Tab.UIElements.ContainerFrame or nil
	local activeStopDrag = nil

	local themeGradConn = nil
	if Creator.OnThemeChange then
		themeGradConn = Creator:OnThemeChange(syncFillGradient)
	end

	Creator.AddSignal(Slider.SliderFrame.UIElements.Main.Destroying, function()
		if activeStopDrag then
			activeStopDrag()
		end
		if themeGradConn and themeGradConn.Disconnect then
			pcall(function()
				themeGradConn:Disconnect()
			end)
			themeGradConn = nil
		end
	end)

	function Slider:Set(Value, input)
		if CanCallback then
			if
				not Slider.IsFocusing
				and not IsSliderHolding
				and (
					not input
					or (
						input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					)
				)
			then
				if input then
					isTouch = (input.UserInputType == Enum.UserInputType.Touch)
					if ScrollingFrameParent then
						ScrollingFrameParent.ScrollingEnabled = false
					end
					IsSliderHolding = true

					local function applySliderValue(newVal, newDelta)
						if newVal ~= LastValue then
							local qDelta = GetSafeRatio(newVal, Slider.Value.Min or 0, Slider.Value.Max or 100)
							Tween(Slider.UIElements.SliderIcon.Frame, 0.05, { Size = UDim2.new(qDelta, 0, 1, 0) }):Play()
							Tween(Thumb, 0.05, { AnchorPoint = Vector2.new(qDelta, 0.5) }):Play()
							Slider.UIElements.SliderContainer.TextBox.Text = FormatValue(newVal)
							if Tooltip then
								Tooltip.TitleFrame.Text = FormatValue(newVal)
							end
							Slider.Value.Default = FormatValue(newVal)
							LastValue = newVal
							Creator.SafeCallback(Slider.Callback, FormatValue(newVal))
							if Config.Window and Config.Window.MarkConfigDirty then
								Config.Window:MarkConfigDirty(Slider)
							end
						end
					end

					local function samplePointerDelta(activeInput)
						local barWidth = Slider.UIElements.SliderIcon.AbsoluteSize.X
						if barWidth <= 0 then
							return GetSafeRatio(LastValue, Slider.Value.Min or 0, Slider.Value.Max or 100)
						end
						local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
						local thumbPx = restThumbW * scale
						local usableW = math.max(1, barWidth - thumbPx)
						local inputPosition = isTouch and activeInput.Position.X or UserInputService:GetMouseLocation().X
						local barLeft = Slider.UIElements.SliderIcon.AbsolutePosition.X + thumbPx * 0.5
						return math.clamp((inputPosition - barLeft) / usableW, 0, 1)
					end

					local minVal = Slider.Value.Min or 0
					local maxVal = Slider.Value.Max or 100
					local initialDelta = samplePointerDelta(input)
					local nextVal = math.clamp(CalculateValue(minVal + initialDelta * (maxVal - minVal)), minVal, maxVal)
					applySliderValue(nextVal, initialDelta)

					moveconnection = RunService.RenderStepped:Connect(function()
						local d = samplePointerDelta(input)
						local curMin = Slider.Value.Min or 0
						local curMax = Slider.Value.Max or 100
						local v = math.clamp(CalculateValue(curMin + d * (curMax - curMin)), curMin, curMax)
						applySliderValue(v, d)
					end)

					local function stopDrag()
						activeStopDrag = nil
						if moveconnection then
							moveconnection:Disconnect()
							moveconnection = nil
						end
						if releaseconnection then
							releaseconnection:Disconnect()
							releaseconnection = nil
						end
						IsSliderHolding = false
						if ScrollingFrameParent then
							ScrollingFrameParent.ScrollingEnabled = true
						end
						if Config.WindUI then
							Config.WindUI.CurrentInput = nil
						end
						Tween(Thumb, 0.18, {
							BackgroundTransparency = 0,
							Size = UDim2.fromOffset(restThumbW, restThumbH),
						}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
						Tween(ThumbShadow, 0.18, {
							BackgroundTransparency = 0.84,
						}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
						if Tooltip then
							Tooltip:Close(false)
						end
					end

					activeStopDrag = stopDrag

					-- release slider
					releaseconnection = UserInputService.InputEnded:Connect(function(endInput)
						if
							(
								endInput.UserInputType == Enum.UserInputType.MouseButton1
								or endInput.UserInputType == Enum.UserInputType.Touch
							) and input == endInput
						then
							stopDrag()
						end
					end)
				else
					local minVal = Slider.Value.Min or 0
					local maxVal = Slider.Value.Max or 100
					Value = math.clamp(tonumber(Value) or LastValue or minVal, minVal, maxVal)

					local newDelta = GetSafeRatio(Value, minVal, maxVal)
					Value = math.clamp(CalculateValue(minVal + newDelta * (maxVal - minVal)), minVal, maxVal)
					newDelta = GetSafeRatio(Value, minVal, maxVal)

					if Value ~= LastValue then
						Tween(Slider.UIElements.SliderIcon.Frame, 0.05, { Size = UDim2.new(newDelta, 0, 1, 0) }):Play()
						Tween(Thumb, 0.05, { AnchorPoint = Vector2.new(newDelta, 0.5) }):Play()
						Slider.UIElements.SliderContainer.TextBox.Text = FormatValue(Value)
						if Tooltip then
							Tooltip.TitleFrame.Text = FormatValue(Value)
						end
						Slider.Value.Default = FormatValue(Value)
						LastValue = Value
						Creator.SafeCallback(Slider.Callback, FormatValue(Value))
						if Config.Window and Config.Window.MarkConfigDirty then
							Config.Window:MarkConfigDirty(Slider)
						end
					end
				end
			end
		end
	end

	function Slider:SetMax(newMax)
		Slider.Value.Max = newMax

		local currentValue = tonumber(Slider.Value.Default) or LastValue
		if currentValue > newMax then
			Slider:Set(newMax)
		else
			local newDelta = GetSafeRatio(currentValue, Slider.Value.Min or 0, newMax)
			Tween(Slider.UIElements.SliderIcon.Frame, 0.1, { Size = UDim2.new(newDelta, 0, 1, 0) }):Play()
			Tween(Thumb, 0.1, { AnchorPoint = Vector2.new(newDelta, 0.5) }):Play()
		end
	end

	function Slider:SetMin(newMin)
		Slider.Value.Min = newMin

		local currentValue = tonumber(Slider.Value.Default) or LastValue
		if currentValue < newMin then
			Slider:Set(newMin)
		else
			local newDelta = GetSafeRatio(currentValue, newMin, Slider.Value.Max or 100)
			Tween(Slider.UIElements.SliderIcon.Frame, 0.1, { Size = UDim2.new(newDelta, 0, 1, 0) }):Play()
			Tween(Thumb, 0.1, { AnchorPoint = Vector2.new(newDelta, 0.5) }):Play()
		end
	end

	Creator.AddSignal(Slider.UIElements.SliderContainer.TextBox.FocusLost, function(enterPressed)
		local newValue = tonumber(Slider.UIElements.SliderContainer.TextBox.Text)
		if newValue then
			Slider:Set(newValue)
		else
			Slider.UIElements.SliderContainer.TextBox.Text = FormatValue(LastValue)
			if Tooltip then
				Tooltip.TitleFrame.Text = FormatValue(LastValue)
			end
		end
	end)

	local CurInput = Config.WindUI.GenerateGUID()

	Creator.AddSignal(Slider.UIElements.SliderContainer.InputBegan, function(input)
		if Slider.Locked or IsSliderHolding then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			if Config.WindUI.CurrentInput and Config.WindUI.CurrentInput ~= CurInput then
				return
			end
			Config.WindUI.CurrentInput = CurInput

			Slider:Set(Value, input)

			-- Tahoe pill thumb subtle expansion on active drag
			Tween(Thumb, 0.18, {
				BackgroundTransparency = 0.06,
				Size = UDim2.fromOffset(dragThumbW, dragThumbH),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(ThumbShadow, 0.18, {
				BackgroundTransparency = 0.78,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if Tooltip then
				Tooltip:Open()
			end
		end
	end)

	return Slider.__type, Slider
end

return Element
