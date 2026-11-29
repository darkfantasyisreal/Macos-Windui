local Checkbox = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

function Checkbox.New(Value, Icon, IconSize, Parent, Callback, Config)
	local CheckboxObj = {}

	local checkIconName = Icon
		or (Creator.Icon("sfsymbols:checkmark") and "sfsymbols:checkmark" or "check")
	local BoxSize = 18
	local InnerIconSize = math.clamp((IconSize or 13) - 2, 10, 12)

	local IconCheckboxFrame = Creator.Image(
		checkIconName,
		checkIconName,
		0,
		(Config and Config.Window and Config.Window.Folder or "Temp"),
		"Checkbox",
		true,
		false,
		"CheckboxIcon"
	)
	IconCheckboxFrame.Size = UDim2.fromOffset(InnerIconSize, InnerIconSize)
	IconCheckboxFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	IconCheckboxFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
	IconCheckboxFrame.ZIndex = 3
	if IconCheckboxFrame:FindFirstChild("ImageLabel") then
		IconCheckboxFrame.ImageLabel.ImageTransparency = Value and 0 or 1
	end

	local CheckScale = New("UIScale", {
		Scale = Value and 1 or 0.65,
		Parent = IconCheckboxFrame,
	})

	local FillLayer = New("Frame", {
		Name = "Layer",
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundTransparency = Value and 0 or 1,
		ZIndex = 2,
		ThemeTag = {
			BackgroundColor3 = "Checkbox",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 5) }),
	})

	local Stroke = New("UIStroke", {
		Name = "Stroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		ThemeTag = {
			Color = "CheckboxBorder",
			Transparency = "CheckboxBorderTransparency",
		},
	})

	-- Authentic macOS Sequoia NSButton Checkbox (18x18 rounded square, UICorner(5), crisp 1px border)
	local CheckboxFrame = New("TextButton", {
		Name = "MacCheckbox",
		Size = UDim2.fromOffset(BoxSize, BoxSize),
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Parent = Parent,
		ThemeTag = {
			BackgroundColor3 = "Text",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 5) }),
		Stroke,
		FillLayer,
		IconCheckboxFrame,
	})

	function CheckboxObj:Set(Toggled, isCallback)
		local imgLbl = IconCheckboxFrame:FindFirstChild("ImageLabel")
		if Toggled then
			Tween(FillLayer, 0.14, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if imgLbl then
				Tween(imgLbl, 0.12, { ImageTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			Tween(CheckScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		else
			Tween(FillLayer, 0.12, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if imgLbl then
				Tween(imgLbl, 0.1, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			Tween(CheckScale, 0.1, { Scale = 0.65 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end

		if isCallback ~= false then
			task.spawn(function()
				if Callback then
					Creator.SafeCallback(Callback, Toggled)
				end
			end)
		end
	end

	return CheckboxFrame, CheckboxObj
end

return Checkbox