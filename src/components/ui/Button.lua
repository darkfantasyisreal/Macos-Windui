local Button = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

function Button.New(Title, Icon, Callback, Variant, Parent, Dialog, FullRounded, Radius)
	Variant = Variant or "Primary"
	local cornerRadius = Radius or (not FullRounded and 7 or 999)
	local isAccent = Variant == "Primary" or Variant == "Destructive"
	local isWhite = Variant == "White"
	local isSecondary = Variant == "Secondary"
	local isTertiary = Variant == "Tertiary"

	local IconButtonFrame
	local IconData = Creator.Icon(Icon)
	if Icon and Icon ~= "" and IconData then
		IconButtonFrame = New("ImageLabel", {
			Image = IconData[1],
			ImageRectSize = IconData[2].ImageRectSize,
			ImageRectOffset = IconData[2].ImageRectPosition,
			Size = UDim2.new(0, 14, 0, 14),
			BackgroundTransparency = 1,
			ImageColor3 = isWhite and Color3.new(0, 0, 0) or (isAccent and Color3.new(1, 1, 1) or nil),
			ImageTransparency = isWhite and 0.2 or 0,
			ThemeTag = {
				ImageColor3 = (not isWhite and not isAccent) and "Icon" or nil,
			},
		})
	end

	local bgThemeTag = nil
	if Variant == "Primary" then
		bgThemeTag = "Primary"
	elseif Variant == "Destructive" then
		bgThemeTag = "Destructive"
	elseif not isWhite then
		bgThemeTag = "Button"
	end

	local bgTransparency = 0
	if isSecondary then
		bgTransparency = 0.06
	elseif isTertiary then
		bgTransparency = 1
	elseif not isAccent and not isWhite then
		bgTransparency = 0.88
	end

	local ButtonScale = New("UIScale", {
		Scale = 1,
	})

	local ButtonStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Transparency = isTertiary and 1 or (isAccent and 0.72 or 0.82),
		ThemeTag = {
			Color = isAccent and "White" or "Outline",
		},
	}, {
		not isTertiary and New("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.45, 0.35),
				NumberSequenceKeypoint.new(1, 0.72),
			}),
		}) or nil,
	})

	local InnerFrame = New("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = "X",
		Name = "Frame",
		BorderSizePixel = 0,
		BackgroundColor3 = isWhite and Color3.new(1, 1, 1) or nil,
		BackgroundTransparency = bgTransparency,
		ThemeTag = bgThemeTag and {
			BackgroundColor3 = bgThemeTag,
		} or nil,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, cornerRadius),
		}),
		ButtonStroke,
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			Padding = UDim.new(0, 6),
			VerticalAlignment = "Center",
			HorizontalAlignment = "Center",
		}),
		IconButtonFrame,
		New("TextLabel", {
			BackgroundTransparency = 1,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			Text = Title or "Button",
			ThemeTag = {
				TextColor3 = (not isAccent and not isWhite) and "Text" or nil,
			},
			TextColor3 = isAccent and Color3.new(1, 1, 1) or (isWhite and Color3.new(0, 0, 0) or nil),
			AutomaticSize = "XY",
			TextSize = 13,
		}),
	})

	local ButtonFrame = New("TextButton", {
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = "X",
		Parent = Parent,
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
	}, {
		ButtonScale,
		InnerFrame,
	})

	local function syncInnerFillMode()
		local auto = ButtonFrame.AutomaticSize
		local fixedWidth = auto == Enum.AutomaticSize.None
			or auto == "None"
			or ButtonFrame.Size.X.Scale > 0
			or ButtonFrame.Size.X.Offset > 0
		if fixedWidth then
			InnerFrame.AutomaticSize = Enum.AutomaticSize.None
			InnerFrame.Size = UDim2.fromScale(1, 1)
		else
			InnerFrame.Size = UDim2.new(0, 0, 1, 0)
			InnerFrame.AutomaticSize = Enum.AutomaticSize.X
		end
	end

	Creator.AddSignal(ButtonFrame:GetPropertyChangedSignal("AutomaticSize"), syncInnerFillMode)
	Creator.AddSignal(ButtonFrame:GetPropertyChangedSignal("Size"), syncInnerFillMode)

	local hoverTransparency = isTertiary and 0.9 or (isSecondary and 0 or (isAccent and 0.14 or (isWhite and 0.12 or 0.8)))

	Creator.AddSignal(ButtonFrame.MouseEnter, function()
		Tween(InnerFrame, 0.08, { BackgroundTransparency = hoverTransparency }):Play()
	end)
	Creator.AddSignal(ButtonFrame.MouseLeave, function()
		Tween(InnerFrame, 0.08, { BackgroundTransparency = bgTransparency }):Play()
		Tween(ButtonScale, 0.1, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end)
	Creator.AddSignal(ButtonFrame.MouseButton1Down, function()
		Tween(ButtonScale, 0.06, { Scale = 0.965 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end)
	Creator.AddSignal(ButtonFrame.MouseButton1Up, function()
		Tween(ButtonScale, 0.1, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
	end)
	Creator.AddSignal(ButtonFrame.MouseButton1Click, function()
		if Dialog then
			Dialog:Close()()
		end
		if Callback then
			Creator.SafeCallback(Callback)
		end
	end)

	return ButtonFrame
end

return Button
