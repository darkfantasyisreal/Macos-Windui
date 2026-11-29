local Tag = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

function Tag:New(TagConfig, Parent)
	local folderName = (typeof(TagConfig.Window) == "table" and TagConfig.Window.Folder)
		or (typeof(TagConfig.Window) == "string" and TagConfig.Window)
		or "Temp"

	local TagModule = {
		Title = TagConfig.Title or "Tag",
		Icon = TagConfig.Icon,
		Color = TagConfig.Color or Color3.fromHex("#0A84FF"),
		Radius = TagConfig.Radius or 999,
		Border = TagConfig.Border or false,

		TagFrame = nil,
		Height = 24,
		Padding = 9,
		TextSize = 12,
		IconSize = 14,
	}

	local function resolveTextColor(colorValue, gradientObj)
		if typeof(colorValue) == "Color3" then
			return Creator.GetTextColorForHSB(colorValue)
		elseif typeof(colorValue) == "table" then
			local target = gradientObj or colorValue
			return Creator.GetTextColorForHSB(Creator.GetAverageColor(target))
		elseif typeof(colorValue) == "string" then
			if string.sub(colorValue, 1, 1) == "#" then
				local ok, parsed = pcall(Color3.fromHex, colorValue)
				if ok then
					return Creator.GetTextColorForHSB(parsed)
				end
			end
			local prop = Creator.GetThemeProperty(colorValue, Creator.Theme)
			if typeof(prop) == "Color3" then
				return Creator.GetTextColorForHSB(prop)
			end
		end
		return Color3.new(1, 1, 1)
	end

	local function resolveBgColor(colorValue)
		if typeof(colorValue) == "Color3" then
			return colorValue, false
		elseif typeof(colorValue) == "table" then
			return Color3.new(1, 1, 1), false
		elseif typeof(colorValue) == "string" then
			if string.sub(colorValue, 1, 1) == "#" then
				local ok, parsed = pcall(Color3.fromHex, colorValue)
				if ok then
					return parsed, false
				end
			end
			return nil, true
		end
		return Color3.fromHex("#0A84FF"), false
	end

	local BackgroundGradient
	if typeof(TagModule.Color) == "table" then
		BackgroundGradient = New("UIGradient")
		for key, value in next, TagModule.Color do
			BackgroundGradient[key] = value
		end
	end

	local resolvedTextColor = resolveTextColor(TagModule.Color, BackgroundGradient)
	local resolvedBgColor, isThemeToken = resolveBgColor(TagModule.Color)

	local TagIcon
	if TagModule.Icon then
		TagIcon = Creator.Image(TagModule.Icon, TagModule.Icon, 0, folderName, "Tag", false)
		if TagIcon then
			TagIcon.Size = UDim2.new(0, TagModule.IconSize, 0, TagModule.IconSize)
			if TagIcon:FindFirstChild("ImageLabel") then
				TagIcon.ImageLabel.ImageColor3 = resolvedTextColor
			end
		end
	end

	local TagTitle = New("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = "XY",
		TextSize = TagModule.TextSize,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		Text = TagModule.Title,
		TextColor3 = resolvedTextColor,
		LayoutOrder = 9999,
	})

	local ContentListLayout = New("UIListLayout", {
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		HorizontalAlignment = "Center",
		Padding = UDim.new(0, math.floor(TagModule.Padding * 0.6)),
	})

	local function estimateTagWidth()
		local textW = math.ceil(#tostring(TagModule.Title or "") * 6.8)
		local iconW = TagIcon and (TagModule.IconSize + math.floor(TagModule.Padding * 0.6)) or 0
		return math.max(28, textW + iconW + TagModule.Padding * 2)
	end

	local TagFrame = Creator.NewRoundFrame(TagModule.Radius, "Squircle", {
		AutomaticSize = "None",
		Size = UDim2.new(0, estimateTagWidth(), 0, TagModule.Height),
		Parent = Parent,
		ImageColor3 = not isThemeToken and resolvedBgColor or nil,
		ThemeTag = isThemeToken and {
			ImageColor3 = TagModule.Color,
		} or nil,
	}, {
		BackgroundGradient,
		Creator.NewRoundFrame(TagModule.Radius + 1, "SquircleGlass", {
			Size = UDim2.new(1, 0, 1, 0),
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.new(0, 0, 0, 0),
			ThemeTag = {
				ImageColor3 = "White",
			},
			ImageTransparency = 0.78,
		}),
		New("Frame", {
			Size = UDim2.fromScale(1, 1),
			Name = "Content",
			BackgroundTransparency = 1,
		}, {
			TagIcon,
			TagTitle,
			New("UIPadding", {
				PaddingLeft = UDim.new(0, TagModule.Padding),
				PaddingRight = UDim.new(0, TagModule.Padding),
			}),
			ContentListLayout,
		}),
	})

	local function syncTagWidth()
		if not TagFrame or not TagFrame.Parent then
			return
		end
		local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
		local contentW = ContentListLayout.AbsoluteContentSize.X / scale
		local targetW = contentW > 0 and math.max(28, math.ceil(contentW + TagModule.Padding * 2)) or estimateTagWidth()
		TagFrame.Size = UDim2.new(0, targetW, 0, TagModule.Height)
	end

	Creator.AddSignal(ContentListLayout:GetPropertyChangedSignal("AbsoluteContentSize"), syncTagWidth)
	Creator.AddSignal(TagTitle:GetPropertyChangedSignal("AbsoluteSize"), syncTagWidth)
	task.defer(syncTagWidth)

	TagModule.TagFrame = TagFrame

	function TagModule:SetTitle(text)
		TagModule.Title = text
		TagTitle.Text = text
		syncTagWidth()
		task.defer(syncTagWidth)

		return TagModule
	end

	function TagModule:SetColor(color)
		TagModule.Color = color
		if typeof(color) == "table" then
			local gradient = TagFrame:FindFirstChildOfClass("UIGradient") or New("UIGradient", { Parent = TagFrame })
			for k, v in next, color do
				gradient[k] = v
			end
			BackgroundGradient = gradient
			local txtColor = resolveTextColor(color, gradient)
			Tween(TagTitle, 0.08, { TextColor3 = txtColor }):Play()
			if TagIcon and TagIcon:FindFirstChild("ImageLabel") then
				Tween(TagIcon.ImageLabel, 0.08, { ImageColor3 = txtColor }):Play()
			end
			Tween(TagFrame, 0.08, { ImageColor3 = Color3.new(1, 1, 1) }):Play()
		else
			if BackgroundGradient then
				BackgroundGradient:Destroy()
				BackgroundGradient = nil
			end
			local bg, isToken = resolveBgColor(color)
			local txtColor = resolveTextColor(color)
			Tween(TagTitle, 0.08, { TextColor3 = txtColor }):Play()
			if TagIcon and TagIcon:FindFirstChild("ImageLabel") then
				Tween(TagIcon.ImageLabel, 0.08, { ImageColor3 = txtColor }):Play()
			end
			if isToken then
				Creator.SetThemeTag(TagFrame, { ImageColor3 = color }, 0.08)
			elseif bg then
				Tween(TagFrame, 0.08, { ImageColor3 = bg }):Play()
			end
		end

		return TagModule
	end

	function TagModule:SetIcon(icon)
		TagModule.Icon = icon

		if TagIcon then
			TagIcon:Destroy()
			TagIcon = nil
		end

		if icon then
			TagIcon = Creator.Image(icon, icon, 0, folderName, "Tag", false)
			if TagIcon then
				TagIcon.Size = UDim2.new(0, TagModule.IconSize, 0, TagModule.IconSize)
				TagIcon.Parent = TagFrame:FindFirstChild("Content")
				if TagIcon:FindFirstChild("ImageLabel") then
					TagIcon.ImageLabel.ImageColor3 = resolveTextColor(TagModule.Color, BackgroundGradient)
				end
			end
		end
		return TagModule
	end

	local disconnectTheme = Creator:OnThemeChange(function()
		if not TagFrame or not TagFrame.Parent then
			return
		end
		if typeof(TagModule.Color) == "string" and string.sub(TagModule.Color, 1, 1) ~= "#" then
			local txtColor = resolveTextColor(TagModule.Color)
			TagTitle.TextColor3 = txtColor
			if TagIcon and TagIcon:FindFirstChild("ImageLabel") then
				TagIcon.ImageLabel.ImageColor3 = txtColor
			end
		end
	end)

	TagFrame.Destroying:Once(function()
		if disconnectTheme then
			disconnectTheme:Disconnect()
			disconnectTheme = nil
		end
	end)

	function TagModule:Destroy()
		if disconnectTheme then
			disconnectTheme:Disconnect()
			disconnectTheme = nil
		end
		if TagFrame then
			TagFrame:Destroy()
		end
		return TagModule
	end

	return TagModule
end

return Tag
