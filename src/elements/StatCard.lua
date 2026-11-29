local Creator = require("../modules/Creator")
local New = Creator.New

local Element = {}

local function resolveItemColor(col)
	if typeof(col) == "Color3" then
		return col
	elseif type(col) == "string" and col ~= "" then
		local ok, c = pcall(Color3.fromHex, col)
		if ok then
			return c
		end
	end
	return nil
end

function Element:New(Config)
	local StatCard = {
		__type = "StatCard",
		Title = Config.Title or "Status",
		Desc = Config.Desc or nil,
		Columns = math.max(1, tonumber(Config.Columns) or 2),
		Items = Config.Items or {},
		UIElements = {},
	}

	StatCard.StatCardFrame = require("../components/window/Element")({
		Title = StatCard.Title,
		Desc = StatCard.Desc,
		Parent = Config.Parent,
		TextOffset = 0,
		Hover = false,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = StatCard,
		ParentConfig = Config,
		Tags = Config.Tags,
		IsButtons = true,
	})

	local hasSubtitle = false
	for _, item in ipairs(StatCard.Items) do
		if item and (item.Subtitle or item.Desc) then
			hasSubtitle = true
			break
		end
	end

	local GridLayout = New("UIGridLayout", {
		CellPadding = UDim2.new(0, 8, 0, 8),
		CellSize = UDim2.new(
			1 / StatCard.Columns,
			-math.floor((8 * (StatCard.Columns - 1)) / StatCard.Columns),
			0,
			hasSubtitle and 66 or 54
		),
		SortOrder = "LayoutOrder",
	})

	local GridContainer = New("Frame", {
		Name = "StatCardGrid",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "None",
		BackgroundTransparency = 1,
		Parent = StatCard.StatCardFrame.UIElements.Container,
	}, {
		GridLayout,
	})

	local ValueLabels = {}
	local SubtitleLabels = {}
	local radius = Config.Window.NewElements and 12 or 10

	local function rebuild(items)
		for _, child in next, GridContainer:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		ValueLabels = {}
		SubtitleLabels = {}

		local anySub = false
		for _, it in ipairs(items or {}) do
			if it and (it.Subtitle or it.Desc) then
				anySub = true
				break
			end
		end
		local cellH = anySub and 66 or 54
		GridLayout.CellSize = UDim2.new(
			1 / StatCard.Columns,
			-math.floor((8 * (StatCard.Columns - 1)) / StatCard.Columns),
			0,
			cellH
		)
		local itemCount = #(items or {})
		local rows = itemCount > 0 and math.ceil(itemCount / StatCard.Columns) or 0
		local gridH = rows > 0 and (rows * cellH + math.max(0, rows - 1) * 8) or 0
		GridContainer.Size = UDim2.new(1, 0, 0, gridH)

		for idx, item in ipairs(items or {}) do
			local titleText = tostring(item.Title or item.Label or ("Metric " .. idx))
			local valText = tostring(item.Value ~= nil and item.Value or "--")
			local subText = item.Subtitle or item.Desc
			local customColor = resolveItemColor(item.Color)

			local valueLabel = New("TextLabel", {
				Name = "Value",
				Size = UDim2.new(1, 0, 0, 21),
				BackgroundTransparency = 1,
				Text = valText,
				TextSize = 17,
				TextXAlignment = "Left",
				TextTruncate = "AtEnd",
				FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
				TextColor3 = customColor,
				ThemeTag = not customColor and {
					TextColor3 = "Text",
				} or nil,
			})

			local subLabel = subText and New("TextLabel", {
				Name = "Subtitle",
				Size = UDim2.new(1, 0, 0, 13),
				BackgroundTransparency = 1,
				Text = tostring(subText),
				TextSize = 11,
				TextTransparency = 0.44,
				TextXAlignment = "Left",
				TextTruncate = "AtEnd",
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
				ThemeTag = {
					TextColor3 = "Text",
				},
			}) or nil

			local iconFrame = nil
			if item.Icon then
				iconFrame = Creator.Image(
					item.Icon,
					tostring(item.Icon),
					0,
					Config.Window and Config.Window.Folder,
					"StatCardIcon",
					true,
					true,
					"Icon"
				)
				if iconFrame then
					iconFrame.Size = UDim2.new(0, 12, 0, 12)
					if iconFrame:FindFirstChild("ImageLabel") then
						iconFrame.ImageLabel.ImageTransparency = 0.32
					end
				end
			end

			local headerRow = New("Frame", {
				Size = UDim2.new(1, 0, 0, 14),
				BackgroundTransparency = 1,
			}, {
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					Padding = UDim.new(0, 5),
				}),
				iconFrame,
				New("TextLabel", {
					Size = UDim2.new(1, iconFrame and -17 or 0, 1, 0),
					BackgroundTransparency = 1,
					Text = titleText,
					TextSize = 11,
					TextTransparency = 0.36,
					TextXAlignment = "Left",
					TextTruncate = "AtEnd",
					FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
					ThemeTag = {
						TextColor3 = "Text",
					},
				}),
			})

			local ContentFrame = New("Frame", {
				Size = UDim2.new(1, 0, 1, 0),
				BackgroundTransparency = 1,
			}, {
				New("UIPadding", {
					PaddingTop = UDim.new(0, 8),
					PaddingBottom = UDim.new(0, 8),
					PaddingLeft = UDim.new(0, 10),
					PaddingRight = UDim.new(0, 10),
				}),
				New("UIListLayout", {
					FillDirection = "Vertical",
					Padding = UDim.new(0, 2),
				}),
				headerRow,
				valueLabel,
				subLabel,
			})

			local cell = New("Frame", {
				Name = "MetricTile_" .. tostring(idx),
				LayoutOrder = idx,
				BorderSizePixel = 0,
				ThemeTag = {
					BackgroundColor3 = "LabelBackground",
					BackgroundTransparency = "LabelBackgroundTransparency",
				},
			}, {
				New("UICorner", {
					CornerRadius = UDim.new(0, 9),
				}),
				New("UIStroke", {
					Thickness = 1,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					ThemeTag = {
						Color = "ElementBorder",
						Transparency = "ElementBorderTransparency",
					},
				}),
				ContentFrame,
			})

			cell.Parent = GridContainer
			ValueLabels[titleText] = valueLabel
			if subLabel then
				SubtitleLabels[titleText] = subLabel
			end
		end
	end

	function StatCard:Set(items)
		StatCard.Items = items or {}
		rebuild(StatCard.Items)
	end

	function StatCard:SetItem(title, value, color, subtitle)
		local key = tostring(title)
		local lbl = ValueLabels[key]
		if lbl then
			lbl.Text = tostring(value)
			local resolved = resolveItemColor(color)
			if resolved then
				lbl.TextColor3 = resolved
			end
			if subtitle ~= nil and SubtitleLabels[key] then
				SubtitleLabels[key].Text = tostring(subtitle)
			end
			return true
		end
		return false
	end

	rebuild(StatCard.Items)

	return StatCard.__type, StatCard
end

return Element
