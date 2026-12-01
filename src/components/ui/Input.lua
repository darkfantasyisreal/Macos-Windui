local Input = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

function Input.New(Placeholder, Icon, Parent, Type, Callback, OnChange, Radius, ClearTextOnFocus, RemoveGlass, Options)
	Type = Type or "Input"
	Radius = Radius or (Type == "Textarea" and 10 or 99)
	Options = typeof(Options) == "table" and Options or {}

	local isLight = Creator.IsThemeDark and (not Creator.IsThemeDark(Creator.Theme))
		or (string.find(string.lower(tostring(Creator.Theme or "")), "light", 1, true) ~= nil)
	local isCapsule = Type ~= "Textarea" and Radius >= 20

	local isMasked = Options.Masked == true
	local showClear = Options.ClearButton == true and Type ~= "Textarea"
	local showEye = isMasked and Options.EyeButton ~= false and Type ~= "Textarea"

	local IconInputFrame
	local IconData = Creator.Icon(Icon)
	if Icon and Icon ~= "" and IconData then
		local icSz = isCapsule and 15 or 14
		IconInputFrame = New("ImageLabel", {
			Image = IconData[1],
			ImageRectSize = IconData[2].ImageRectSize,
			ImageRectOffset = IconData[2].ImageRectPosition,
			Size = UDim2.new(0, icSz, 0, icSz),
			BackgroundTransparency = 1,
			ImageTransparency = isCapsule and 0.10 or 0.25,
			ThemeTag = {
				ImageColor3 = isCapsule and "Text" or "Icon",
			},
		})
	end

	local isMulti = Type == "Textarea"
	local trailingButtonsWidth = (showClear and 20 or 0) + (showEye and 20 or 0)
	local textOffset = (IconInputFrame and -22 or 0) - trailingButtonsWidth

	local TextBox = New("TextBox", {
		BackgroundTransparency = 1,
		TextSize = isCapsule and 13 or 12,
		FontFace = Font.new(Creator.Font, isCapsule and Enum.FontWeight.Medium or Enum.FontWeight.Regular),
		Size = UDim2.new(1, textOffset, 1, 0),
		PlaceholderText = Placeholder,
		ClearTextOnFocus = ClearTextOnFocus or false,
		ClipsDescendants = true,
		TextWrapped = isMulti,
		MultiLine = isMulti,
		TextXAlignment = "Left",
		TextYAlignment = Type ~= "Textarea" and "Center" or "Top",
		TextTransparency = isMasked and 1 or 0,
		ThemeTag = {
			PlaceholderColor3 = "Placeholder",
			TextColor3 = "Text",
		},
	})

	local MaskLabel
	if isMasked then
		MaskLabel = New("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			TextSize = 12,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
			TextXAlignment = "Left",
			TextYAlignment = "Center",
			ClipsDescendants = true,
			Text = "",
			Visible = true,
			ThemeTag = {
				TextColor3 = "Text",
			},
			Parent = TextBox,
		})
	end

	local maskVisible = isMasked
	local function syncMaskDisplay()
		if not MaskLabel then
			return
		end
		local txt = TextBox.Text or ""
		local hasText = txt ~= ""
		MaskLabel.Visible = maskVisible and hasText
		TextBox.TextTransparency = (maskVisible and hasText) and 1 or 0
		if maskVisible and hasText then
			local len = utf8.len(txt) or #txt
			MaskLabel.Text = string.rep("•", len)
		end
	end

	local EyeButton
	if showEye then
		local function getEyeIcon()
			if maskVisible then
				return Creator.Icon("sfsymbols:eyeSlash") or Creator.Icon("eye-off")
			end
			return Creator.Icon("sfsymbols:eye") or Creator.Icon("eye")
		end
		local eyeData = getEyeIcon()
		EyeButton = New("ImageButton", {
			Size = UDim2.new(0, 14, 0, 14),
			BackgroundTransparency = 1,
			LayoutOrder = 98,
			Image = eyeData and eyeData[1] or "",
			ImageRectSize = eyeData and eyeData[2] and eyeData[2].ImageRectSize or Vector2.zero,
			ImageRectOffset = eyeData and eyeData[2] and eyeData[2].ImageRectPosition or Vector2.zero,
			ImageTransparency = 0.25,
			ThemeTag = {
				ImageColor3 = "Icon",
			},
		})
		Creator.AddSignal(EyeButton.MouseButton1Click, function()
			maskVisible = not maskVisible
			local d = getEyeIcon()
			if d then
				EyeButton.Image = d[1]
				if d[2] then
					EyeButton.ImageRectSize = d[2].ImageRectSize
					EyeButton.ImageRectOffset = d[2].ImageRectPosition
				end
			end
			syncMaskDisplay()
		end)
	end

	local ClearBtn
	if showClear then
		local xData = Creator.Icon("sfsymbols:xmarkCircleFill") or Creator.Icon("x")
		ClearBtn = New("ImageButton", {
			Size = UDim2.new(0, 13, 0, 13),
			BackgroundTransparency = 1,
			LayoutOrder = 99,
			Visible = false,
			Image = xData and xData[1] or "",
			ImageRectSize = xData and xData[2] and xData[2].ImageRectSize or Vector2.zero,
			ImageRectOffset = xData and xData[2] and xData[2].ImageRectPosition or Vector2.zero,
			ImageTransparency = 0.32,
			ThemeTag = {
				ImageColor3 = "Icon",
			},
		})
		Creator.AddSignal(ClearBtn.MouseButton1Click, function()
			TextBox.Text = ""
			if Callback then
				Creator.SafeCallback(Callback, "")
			end
		end)
	end

	local FocusRingStroke = New("UIStroke", {
		Thickness = 2,
		Transparency = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		ThemeTag = {
			Color = "Primary",
		},
	})

	local FocusRingFrame = New("Frame", {
		Name = "FocusRing",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 10,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, Radius),
		}),
		FocusRingStroke,
	})

	local InputInner = New("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		Name = "Frame",
		BorderSizePixel = 0,
		BackgroundColor3 = isCapsule and (isLight and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2C2D33")) or nil,
		BackgroundTransparency = isCapsule and (isLight and 0.01 or 0.04) or nil,
		ThemeTag = not isCapsule and {
			BackgroundColor3 = "LabelBackground",
			BackgroundTransparency = "LabelBackgroundTransparency",
		} or nil,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, Radius),
		}),
		not RemoveGlass and New("UIStroke", {
			Name = "InputStroke",
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = isCapsule and (isLight and Color3.fromHex("#D6DAE4") or Color3.fromHex("#FFFFFF")) or nil,
			Transparency = isCapsule and (isLight and 0.25 or 0.90) or 0.85,
			ThemeTag = not isCapsule and {
				Color = "Outline",
			} or nil,
		}) or nil,
		New("UIPadding", {
			PaddingTop = UDim.new(0, Type ~= "Textarea" and 0 or 9),
			PaddingLeft = UDim.new(0, isCapsule and 14 or 9),
			PaddingRight = UDim.new(0, isCapsule and 14 or 9),
			PaddingBottom = UDim.new(0, Type ~= "Textarea" and 0 or 9),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			Padding = UDim.new(0, isCapsule and 6 or 7),
			VerticalAlignment = Type ~= "Textarea" and "Center" or "Top",
			HorizontalAlignment = "Left",
		}),
		IconInputFrame,
		TextBox,
		EyeButton,
		ClearBtn,
	})

	local InputFrame = New("Frame", {
		Size = UDim2.new(1, 0, 0, isCapsule and 30 or 26),
		Parent = Parent,
		BackgroundTransparency = 1,
	}, {
		New("Frame", {
			Name = "Frame",
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
		}, {
			InputInner,
			FocusRingFrame,
		}),
	})

	if isCapsule and Creator.OnThemeChange then
		local capsStroke = InputInner:FindFirstChild("InputStroke")
		Creator:OnThemeChange(function()
			if not InputInner or not InputInner.Parent then
				return
			end
			local l = Creator.IsThemeDark and (not Creator.IsThemeDark(Creator.Theme))
				or (string.find(string.lower(tostring(Creator.Theme or "")), "light", 1, true) ~= nil)
			InputInner.BackgroundColor3 = l and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2C2D33")
			InputInner.BackgroundTransparency = l and 0.01 or 0.04
			if capsStroke then
				capsStroke.Color = l and Color3.fromHex("#D6DAE4") or Color3.fromHex("#FFFFFF")
				capsStroke.Transparency = l and 0.25 or 0.90
			end
		end)
	end

	Creator.AddSignal(TextBox.Focused, function()
		Tween(FocusRingStroke, 0.14, { Transparency = 0.2 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end)

	Creator.AddSignal(TextBox.FocusLost, function()
		Tween(FocusRingStroke, 0.16, { Transparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		if not OnChange and Callback then
			Creator.SafeCallback(Callback, TextBox.Text)
		end
	end)

	Creator.AddSignal(TextBox:GetPropertyChangedSignal("Text"), function()
		syncMaskDisplay()
		if ClearBtn then
			ClearBtn.Visible = (TextBox.Text ~= "")
		end
		if OnChange and Callback then
			Creator.SafeCallback(Callback, TextBox.Text)
		end
	end)

	return InputFrame
end

return Input
