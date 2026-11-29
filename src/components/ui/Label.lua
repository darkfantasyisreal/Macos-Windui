local Label = {}

local Creator = require("../../modules/Creator")
local New = Creator.New

function Label.New(Text, Icon, Parent, IsPlaceholder, Radius, RemoveGlass)
	local cornerRadius = Radius or 6
	local IconLabelFrame
	local IconData = Icon and Icon ~= "" and Creator.Icon(Icon) or nil
	if IconData then
		IconLabelFrame = New("ImageLabel", {
			Image = IconData[1],
			ImageRectSize = IconData[2].ImageRectSize,
			ImageRectOffset = IconData[2].ImageRectPosition,
			Size = UDim2.fromOffset(14, 14),
			BackgroundTransparency = 1,
			ImageTransparency = 0.25,
			ThemeTag = {
				ImageColor3 = "Icon",
			},
		})
	end

	local TextLabel = New("TextLabel", {
		BackgroundTransparency = 1,
		TextSize = 12,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		Size = UDim2.new(1, IconLabelFrame and -22 or 0, 1, 0),
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
		ThemeTag = {
			TextColor3 = IsPlaceholder and "Placeholder" or "Text",
		},
		Text = Text,
	})

	-- Clean pure-native macOS control surface (zero 3-layer 9-slice Squircle bloat)
	local LabelFrame = New("TextButton", {
		Size = UDim2.new(1, 0, 0, 26),
		Parent = Parent,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
	}, {
		New("Frame", {
			Name = "Frame",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, {
			New("Frame", {
				Size = UDim2.fromScale(1, 1),
				Name = "Frame",
				BorderSizePixel = 0,
				ThemeTag = {
					BackgroundColor3 = "LabelBackground",
					BackgroundTransparency = "LabelBackgroundTransparency",
				},
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, cornerRadius) }),
				not RemoveGlass and New("UIStroke", {
					Thickness = 1,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Transparency = 0.85,
					ThemeTag = { Color = "Outline" },
				}) or nil,
				New("UIPadding", {
					PaddingLeft = UDim.new(0, 9),
					PaddingRight = UDim.new(0, 9),
				}),
				New("UIListLayout", {
					FillDirection = "Horizontal",
					Padding = UDim.new(0, 7),
					VerticalAlignment = "Center",
					HorizontalAlignment = "Left",
				}),
				IconLabelFrame,
				TextLabel,
			}),
		}),
	})

	return LabelFrame
end

return Label
