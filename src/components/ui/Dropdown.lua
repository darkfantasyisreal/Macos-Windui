local DropdownMenu = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Players = cloneref(game:GetService("Players"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer and LocalPlayer:GetMouse()

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween
local FrostedGlass = require("./FrostedGlass")

local function cloneValue(v)
	if typeof(v) ~= "table" then
		return v
	end
	local copy = {}
	for k, item in pairs(v) do
		copy[k] = item
	end
	return copy
end

-- Lightweight fuzzy + substring matcher
local function fuzzyMatch(haystack, query)
	if query == "" then
		return true
	end
	local h = string.lower(tostring(haystack or ""))
	if string.find(h, query, 1, true) then
		return true
	end
	local qi = 1
	local qlen = #query
	for hi = 1, #h do
		if string.byte(h, hi) == string.byte(query, qi) then
			qi = qi + 1
			if qi > qlen then
				return true
			end
		end
	end
	return false
end

function DropdownMenu.New(Config, Dropdown, Element, Type)
	local DropdownModule = {}

	if Dropdown.IsMenu == true then
		Type = "Menu"
	elseif Dropdown.IsMenu == false then
		Type = Type or "Dropdown"
	elseif not Dropdown.Callback and not Dropdown.Multi and Dropdown.Value == nil and not Dropdown.AllowNone then
		Type = "Menu"
	end

	local showMultiActions = (Type == "Dropdown" and Dropdown.Multi == true and Dropdown.MultiActions == true)
	local multiBarHeight = 22
	local menuCorner = Element.MenuCorner or 14
	local menuPad = Element.MenuPadding or 6
	local searchH = Element.SearchBarHeight or 28
	local openToken = 0
	local backdropHandle = nil
	local destroyed = false
	local currentQuery = ""
	local focusedTabIndex = nil

	local checkIconData = Creator.Icon("sfsymbols:checkmark") or Creator.Icon("check")
	local searchIconData = Creator.Icon("sfsymbols:magnifyingglass") or Creator.Icon("search")
	local clearIconData = Creator.Icon("sfsymbols:xmark") or Creator.Icon("x")

	local function isSearchActive()
		if Dropdown._SearchExplicit == false then
			return false
		end
		if Dropdown._SearchExplicit == true or Dropdown.SearchBarEnabled == true then
			return true
		end
		return Type == "Dropdown" and #(Dropdown.Values or {}) >= 6
	end

	Dropdown.UIElements.UIListLayout = New("UIListLayout", {
		Padding = UDim.new(0, 2),
		FillDirection = "Vertical",
		HorizontalAlignment = "Center",
		SortOrder = "LayoutOrder",
	})

	local MenuShadow = New("ImageLabel", {
		Name = "Shadow",
		Size = UDim2.new(1, 32, 1, 32),
		Position = UDim2.new(0.5, 0, 0.5, 7),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = "rbxassetid://8992230677",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(99, 99, 99, 99),
		ZIndex = 0,
	})

	local MenuScale = New("UIScale", {
		Scale = math.max(Creator.UIScale or 1, 0.1),
	})

	local EmptyStateLabel = New("TextLabel", {
		Name = "EmptyState",
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		Text = "No matching items",
		TextSize = 12,
		TextTransparency = 0.48,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		Visible = false,
		LayoutOrder = 99999,
		ThemeTag = { TextColor3 = "Text" },
	})

	local ScrollList = New("ScrollingFrame", {
		Name = "ScrollingFrame",
		Size = UDim2.new(1, 0, 1, 0),
		ScrollBarThickness = 2,
		ScrollingDirection = "Y",
		AutomaticCanvasSize = "Y",
		CanvasSize = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		ScrollBarImageTransparency = 0.72,
		ZIndex = 4,
		ThemeTag = {
			ScrollBarImageColor3 = "Text",
		},
	}, {
		Dropdown.UIElements.UIListLayout,
		EmptyStateLabel,
	})

	local ListFrame = New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		ClipsDescendants = true,
		LayoutOrder = 999,
		Name = "Frame",
		ZIndex = 4,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, math.max(6, menuCorner - menuPad)),
		}),
		ScrollList,
	})

	local ContentContainer = New("Frame", {
		Name = "Content",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, menuPad),
			PaddingLeft = UDim.new(0, menuPad),
			PaddingRight = UDim.new(0, menuPad),
			PaddingBottom = UDim.new(0, menuPad),
		}),
		New("UIListLayout", {
			FillDirection = "Vertical",
			Padding = UDim.new(0, 4),
			SortOrder = "LayoutOrder",
		}),
		ListFrame,
	})

	local MenuCorner = New("UICorner", { CornerRadius = UDim.new(0, menuCorner) })

	-- Pure native Frame (zero CanvasGroup!) with Clean Frosted Glass + 2-line stroke
	Dropdown.UIElements.Menu = New("Frame", {
		Name = "ProDropdownPanel",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Visible = false,
		ZIndex = 2,
	}, {
		MenuCorner,
		ContentContainer,
	})

	local condensationSurface = FrostedGlass.ApplyCondensationSurface(Dropdown.UIElements.Menu, menuCorner, {
		Variant = "Panel",
		LayerZIndex = 2,
		InnerZIndex = 12,
		Inset = 2,
		StartHidden = true,
	})
	Dropdown.UIElements.CondensationSurface = condensationSurface
	local GlassClipCorner = condensationSurface.GlassClip and condensationSurface.GlassClip:FindFirstChildOfClass("UICorner")
	local InnerRingCorner = condensationSurface.DoubleStroke
		and condensationSurface.DoubleStroke.InnerRing
		and condensationSurface.DoubleStroke.InnerRing:FindFirstChildOfClass("UICorner")

	local baseMenuWidth = math.max(226, (Dropdown.MenuWidth or 214) + 28)

	Dropdown.UIElements.MenuCanvas = New("Frame", {
		Name = "ProDropdownCanvas",
		Size = UDim2.new(0, baseMenuWidth, 0, 240),
		BackgroundTransparency = 1,
		Position = UDim2.new(-10, 0, -10, 0),
		Visible = false,
		Active = false,
		Parent = Config.WindUI.DropdownGui,
		AnchorPoint = Vector2.new(1, 0),
		ZIndex = 50,
	}, {
		MenuScale,
		MenuShadow,
		Dropdown.UIElements.Menu,
	})

	local function syncMenuTheme()
		if destroyed or not Dropdown.UIElements.Menu or not Dropdown.UIElements.Menu.Parent then
			return
		end
		condensationSurface:ApplyTheme(false)
	end
	if Creator.OnThemeChange then
		Creator:OnThemeChange(syncMenuTheme)
	end

	local SearchBarFrame, SearchTextBox, SearchCountLabel, SearchClearBtn
	local MultiActionsBar, MultiCountText

	local function getHeaderOffset()
		local off = 0
		if SearchBarFrame and SearchBarFrame.Visible then
			off = off + searchH + 4
		end
		if MultiActionsBar and MultiActionsBar.Visible then
			off = off + multiBarHeight + 4
		end
		return off
	end

	local function syncListFrameHeight()
		ListFrame.Size = UDim2.new(1, 0, 1, -getHeaderOffset())
	end

	local function getEstimatedContentY()
		local pad = Dropdown.UIElements.UIListLayout.Padding.Offset
		local total = 0
		local count = 0
		for _, child in next, ScrollList:GetChildren() do
			if child:IsA("GuiObject") and child.Visible then
				count += 1
				local h = child.Size.Y.Offset
				if h <= 0 then
					h = 34
				end
				total += h
			end
		end
		if count > 1 then
			total += (count - 1) * pad
		end
		return total
	end

	local function RecalculateCanvasSize()
		if ScrollList and ScrollList.Parent then
			local liveScale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
			local measuredY = math.floor(Dropdown.UIElements.UIListLayout.AbsoluteContentSize.Y / liveScale)
			local contentY = measuredY > 0 and measuredY or getEstimatedContentY()
			ScrollList.CanvasSize = UDim2.fromOffset(0, contentY)
		end
	end

	local function getSafeBottomReserve()
		if Config.Window and Config.Window.LayoutMode == "NewForm" then
			return 64
		end
		return 18
	end

	local lastTargetW, lastTargetH = baseMenuWidth, 200
	local lastOpenAbove = false
	local isMorphing = false

	local function computeMenuDimensions()
		syncListFrameHeight()
		local liveScale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
		MenuScale.Scale = liveScale

		local guiHeight = Config.WindUI.DropdownGui.AbsoluteSize.Y
		local reservePx = getSafeBottomReserve() + 28
		local maxLogicalFromScreen = guiHeight > 0 and math.floor((guiHeight - reservePx) / liveScale) or 248
		local MaxHeight = math.clamp(maxLogicalFromScreen, 130, 248)

		local measuredY = Dropdown.UIElements.UIListLayout.AbsoluteContentSize.Y / liveScale
		local ContentY = measuredY > 0 and measuredY or getEstimatedContentY()
		local headerOffset = getHeaderOffset() + (menuPad * 2)
		local TotalY = math.max(46, math.ceil(ContentY + headerOffset))

		local targetWidth = math.max(226, (Dropdown.MenuWidth or 214) + 28)
		local guiWidth = Config.WindUI.DropdownGui.AbsoluteSize.X
		if guiWidth > 0 then
			local maxLogicalWidth = math.max(160, math.floor((guiWidth - 24) / liveScale))
			targetWidth = math.min(targetWidth, maxLogicalWidth)
		end
		local targetHeight = math.min(TotalY, MaxHeight)
		lastTargetW, lastTargetH = targetWidth, targetHeight
		return targetWidth, targetHeight, liveScale
	end

	local function computeMorphGeometry(targetW, targetH, liveScale)
		local button = Dropdown.UIElements.Dropdown or (Dropdown.DropdownFrame and Dropdown.DropdownFrame.UIElements.Main)
		local dropdownGui = Config.WindUI.DropdownGui
		if not button or not button.Parent or not dropdownGui then
			return nil
		end

		local guiPos = dropdownGui.AbsolutePosition
		local guiSize = dropdownGui.AbsoluteSize
		local btnPos = button.AbsolutePosition
		local btnSize = button.AbsoluteSize

		local menuWidthPx = targetW * liveScale
		local menuHeightPx = targetH * liveScale

		local margin = 12
		local bottomMargin = getSafeBottomReserve()

		local screenLeft = guiPos.X + margin
		local screenRight = guiPos.X + guiSize.X - margin
		local screenTop = math.max(margin, guiPos.Y + margin)
		local screenBottom = guiPos.Y + guiSize.Y - bottomMargin

		-- Trigger pill's exact coordinates relative to DropdownGui
		local trigRightPx = math.floor((btnPos.X + btnSize.X) - guiPos.X + 0.5)
		local trigTopPx = math.floor(btnPos.Y - guiPos.Y + 0.5)
		local trigBotPx = math.floor((btnPos.Y + btnSize.Y) - guiPos.Y + 0.5)
		local trigLogW = math.clamp(
			btnSize.X > 0 and math.floor(btnSize.X / liveScale + 0.5) or (Dropdown.Width or 154),
			72,
			targetW
		)
		local trigLogH = math.clamp(
			btnSize.Y > 0 and math.floor(btnSize.Y / liveScale + 0.5) or 28,
			24,
			46
		)

		-- Container Transform origin: menu expands directly FROM the trigger pill's own top/bottom edge!
		local desiredRightX = btnPos.X + btnSize.X
		local minRightX = screenLeft + menuWidthPx
		local maxRightX = math.max(minRightX, screenRight)
		local clampedRightX = math.clamp(desiredRightX, minRightX, maxRightX)

		local spaceBelow = screenBottom - btnPos.Y
		local spaceAbove = (btnPos.Y + btnSize.Y) - screenTop

		local openAbove = false
		if spaceBelow < menuHeightPx and spaceAbove > spaceBelow then
			openAbove = true
		end
		lastOpenAbove = openAbove

		local anchorY = openAbove and 1 or 0
		local targetRightPx = math.floor(clampedRightX - guiPos.X + 0.5)
		local startY, targetY
		if openAbove then
			local desiredBotY = btnPos.Y + btnSize.Y
			local minBotY = screenTop + menuHeightPx
			local clampedBotY = math.clamp(desiredBotY, minBotY, math.max(minBotY, screenBottom))
			startY = trigBotPx
			targetY = math.floor(clampedBotY - guiPos.Y + 0.5)
		else
			local desiredTopY = btnPos.Y
			local maxTopY = math.max(screenTop, screenBottom - menuHeightPx)
			local clampedTopY = math.clamp(desiredTopY, screenTop, maxTopY)
			startY = trigTopPx
			targetY = math.floor(clampedTopY - guiPos.Y + 0.5)
		end

		return {
			anchorY = anchorY,
			openAbove = openAbove,
			trigLogW = trigLogW,
			trigLogH = trigLogH,
			startPos = UDim2.fromOffset(trigRightPx, startY),
			targetPos = UDim2.fromOffset(targetRightPx, targetY),
			startSize = UDim2.fromOffset(trigLogW, trigLogH),
			targetSize = UDim2.fromOffset(targetW, targetH),
		}
	end

	local function RecalculateListSize(animateResize)
		local targetW, targetH = computeMenuDimensions()
		ContentContainer.Size = UDim2.fromOffset(targetW, targetH)
		if isMorphing then
			return
		end
		if animateResize and Dropdown.UIElements.MenuCanvas.Visible then
			Tween(Dropdown.UIElements.MenuCanvas, 0.14, {
				Size = UDim2.fromOffset(targetW, targetH),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		else
			Dropdown.UIElements.MenuCanvas.Size = UDim2.fromOffset(targetW, targetH)
		end
	end

	local function UpdatePosition()
		if isMorphing then
			return
		end
		local targetW, targetH, liveScale = computeMenuDimensions()
		local geom = computeMorphGeometry(targetW, targetH, liveScale)
		if not geom then
			return
		end
		Dropdown.UIElements.MenuCanvas.AnchorPoint = Vector2.new(1, geom.anchorY)
		Dropdown.UIElements.Menu.AnchorPoint = Vector2.new(1, geom.anchorY)
		Dropdown.UIElements.Menu.Position = UDim2.new(1, 0, geom.anchorY, 0)
		ContentContainer.AnchorPoint = Vector2.new(1, geom.anchorY)
		ContentContainer.Position = UDim2.new(1, 0, geom.anchorY, 0)
		ContentContainer.Size = geom.targetSize
		Dropdown.UIElements.MenuCanvas.Position = geom.targetPos
	end

	function DropdownModule:GetSelectedCount()
		if Dropdown.Multi then
			return typeof(Dropdown.Value) == "table" and #Dropdown.Value or 0
		end
		return Dropdown.Value ~= nil and 1 or 0
	end

	local function syncMultiCounter()
		local count = DropdownModule:GetSelectedCount()
		if MultiCountText then
			MultiCountText.Text = tostring(count) .. " selected"
		end
		local showBadge = Dropdown.Multi and count > 0
		if Dropdown.UIElements.MultiCountBadge and Dropdown.UIElements.MultiCountLabel then
			Dropdown.UIElements.MultiCountBadge.Visible = showBadge
			Dropdown.UIElements.MultiCountLabel.Text = tostring(count)
		end
		if Dropdown.UIElements.PillInnerPadding then
			Dropdown.UIElements.PillInnerPadding.PaddingRight = UDim.new(0, showBadge and 50 or 28)
		end
		if Dropdown.UIElements.Dropdown then
			local tl = Dropdown.UIElements.Dropdown.Frame.Frame.TextLabel
			local hasDot = Dropdown.UIElements.PillColorDot and Dropdown.UIElements.PillColorDot.Visible
			tl.Size = UDim2.new(1, hasDot and -13 or 0, 1, 0)
		end
	end

	function DropdownModule:Display()
		local Values = Dropdown.Values or {}
		local Str = ""
		local activeSwatchColor = nil

		if Dropdown.Multi then
			local selected = {}
			if typeof(Dropdown.Value) == "table" then
				for _, item in ipairs(Dropdown.Value) do
					local title = typeof(item) == "table" and item.Title or item
					selected[title] = true
				end
			end

			for _, value in ipairs(Values) do
				if typeof(value) ~= "table" or (value.Type ~= "Divider" and value.Type ~= "Header") then
					local title = typeof(value) == "table" and value.Title or value
					if selected[title] then
						Str = Str .. tostring(title) .. ", "
						if not activeSwatchColor and typeof(value) == "table" and typeof(value.Color) == "Color3" then
							activeSwatchColor = value.Color
						end
					end
				end
			end

			if #Str > 0 then
				Str = Str:sub(1, #Str - 2)
			end
		else
			local val = typeof(Dropdown.Value) == "table" and (Dropdown.Value.Title or Dropdown.Value[1])
				or Dropdown.Value
			Str = val ~= nil and tostring(val) or ""
			if typeof(Dropdown.Value) == "table" and typeof(Dropdown.Value.Color) == "Color3" then
				activeSwatchColor = Dropdown.Value.Color
			else
				for _, v in ipairs(Values) do
					if typeof(v) == "table" and v.Title == val and typeof(v.Color) == "Color3" then
						activeSwatchColor = v.Color
						break
					end
				end
			end
		end

		if Dropdown.UIElements.PillColorDot then
			if activeSwatchColor then
				Dropdown.UIElements.PillColorDot.BackgroundColor3 = activeSwatchColor
				Dropdown.UIElements.PillColorDot.Visible = true
			else
				Dropdown.UIElements.PillColorDot.Visible = false
			end
		end

		if Dropdown.UIElements.Dropdown then
			Dropdown.UIElements.Dropdown.Frame.Frame.TextLabel.Text = (Str == "" and "--" or Str)
		end

		syncMultiCounter()
	end

	local function Callback(customCallback)
		DropdownModule:Display()
		if Config.Window and Config.Window.MarkConfigDirty then
			Config.Window:MarkConfigDirty(Dropdown)
		end
		if Dropdown.Locked then
			return
		end

		if Dropdown.Callback then
			task.spawn(function()
				if Dropdown.Locked then
					return
				end
				Creator.SafeCallback(Dropdown.Callback, Dropdown.Value)
			end)
		elseif customCallback then
			task.spawn(function()
				if Dropdown.Locked then
					return
				end
				Creator.SafeCallback(customCallback)
			end)
		end
	end

	-- Authentic restrained macOS NSMenu row visual (NO loud stacked bordered blue cards!)
	local function applyTabVisual(tab, animate, isHovered, isKeyFocused)
		if not tab or not tab.UIElements or not tab.UIElements.TabItem then
			return
		end
		local dur = animate and 0.1 or 0
		local item = tab.UIElements.TabItem
		local stroke = tab.UIElements.TabStroke
		local titleLabel = tab.UIElements.TitleLabel
		local iconObj = tab.UIElements.TabIcon
		local checkIcon = tab.UIElements.CheckIcon
		local isLight = FrostedGlass.IsLightTheme()
		local primary = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")

		local function setProp(obj, props)
			if not obj then
				return
			end
			if dur > 0 then
				Tween(obj, dur, props):Play()
			else
				for k, v in pairs(props) do
					obj[k] = v
				end
			end
		end

		if tab.Locked then
			setProp(item, { BackgroundTransparency = 1 })
			setProp(stroke, { Transparency = 1 })
			setProp(titleLabel, { TextTransparency = 0.64 })
			if iconObj and iconObj.ImageLabel then
				setProp(iconObj.ImageLabel, { ImageTransparency = 0.64 })
			end
			setProp(checkIcon, { ImageTransparency = 1 })
			item.Active = false
			return
		end

		item.Active = true
		if isKeyFocused then
			item.BackgroundColor3 = primary
			setProp(item, { BackgroundTransparency = isLight and 0.84 or 0.82 })
			if stroke then
				stroke.Color = primary
				setProp(stroke, { Transparency = 0.64 })
			end
			setProp(titleLabel, { TextTransparency = 0 })
			if iconObj and iconObj.ImageLabel then
				setProp(iconObj.ImageLabel, { ImageTransparency = 0 })
			end
			setProp(checkIcon, { ImageTransparency = tab.Selected and 0 or 1 })
		elseif tab.Selected then
			item.BackgroundColor3 = isLight and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255)
			setProp(item, { BackgroundTransparency = isHovered and (isLight and 0.90 or 0.89) or (isLight and 0.93 or 0.92) })
			setProp(stroke, { Transparency = 1 })
			setProp(titleLabel, { TextTransparency = 0 })
			if iconObj and iconObj.ImageLabel then
				setProp(iconObj.ImageLabel, { ImageTransparency = 0 })
			end
			setProp(checkIcon, { ImageTransparency = 0 })
		elseif isHovered then
			item.BackgroundColor3 = isLight and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255)
			setProp(item, { BackgroundTransparency = isLight and 0.92 or 0.91 })
			setProp(stroke, { Transparency = 1 })
			setProp(titleLabel, { TextTransparency = 0.04 })
			if iconObj and iconObj.ImageLabel then
				setProp(iconObj.ImageLabel, { ImageTransparency = 0.04 })
			end
			setProp(checkIcon, { ImageTransparency = 1 })
		else
			local idleTitleTrans = Type == "Dropdown" and 0.14 or 0.04
			local idleIconTrans = Type == "Dropdown" and 0.16 or 0.04
			setProp(item, { BackgroundTransparency = 1 })
			setProp(stroke, { Transparency = 1 })
			setProp(titleLabel, { TextTransparency = idleTitleTrans })
			if iconObj and iconObj.ImageLabel then
				setProp(iconObj.ImageLabel, { ImageTransparency = idleIconTrans })
			end
			setProp(checkIcon, { ImageTransparency = 1 })
		end
	end

	local isMenuDirty = true
	local pendingLockedValues = nil
	local orderedTabs = {}
	local sectionHeaders = {}

	local function updateFilter(query)
		currentQuery = string.lower(tostring(query or "")):gsub("^%s+", ""):gsub("%s+$", "")
		local total = #orderedTabs
		local matched = 0

		for _, tab in ipairs(orderedTabs) do
			local visible = currentQuery == ""
				or fuzzyMatch(tab.Name, currentQuery)
				or (tab.Desc and fuzzyMatch(tab.Desc, currentQuery))
				or (tab.Badge and fuzzyMatch(tab.Badge, currentQuery))
			if tab.UIElements and tab.UIElements.TabItem then
				tab.UIElements.TabItem.Visible = visible
			end
			if visible then
				matched += 1
			end
		end

		for _, hdr in ipairs(sectionHeaders) do
			if hdr and hdr.Parent then
				hdr.Visible = (currentQuery == "")
			end
		end

		EmptyStateLabel.Visible = (total > 0 and matched == 0)

		if SearchCountLabel then
			if currentQuery ~= "" then
				SearchCountLabel.Text = tostring(matched) .. "/" .. tostring(total)
				SearchCountLabel.Visible = true
			else
				SearchCountLabel.Text = ""
				SearchCountLabel.Visible = false
			end
		end
		if SearchClearBtn then
			SearchClearBtn.Visible = currentQuery ~= ""
		end

		focusedTabIndex = nil
		RecalculateListSize(true)
		RecalculateCanvasSize()
		if Dropdown.UIElements.MenuCanvas and Dropdown.UIElements.MenuCanvas.Visible then
			UpdatePosition()
		end
	end

	function DropdownModule:SetSearch(query)
		if SearchTextBox then
			SearchTextBox.Text = tostring(query or "")
		end
		updateFilter(query)
	end

	function DropdownModule:LockValues(lockedItems)
		if not lockedItems then
			return
		end
		pendingLockedValues = lockedItems
		if isMenuDirty then
			return
		end

		for _, tab in next, Dropdown.Tabs do
			if tab and tab.UIElements and tab.UIElements.TabItem then
				local itemName = tab.Name
				local isLocked = false
				for _, lockedItem in next, lockedItems do
					if itemName == lockedItem then
						isLocked = true
						break
					end
				end
				tab.Locked = isLocked
				applyTabVisual(tab, true)
			end
		end
	end

	local function selectTab(TabMain)
		if Dropdown.Locked or not TabMain or TabMain.Locked then
			return
		end
		if Type == "Dropdown" then
			if Dropdown.Multi then
				if typeof(Dropdown.Value) ~= "table" then
					Dropdown.Value = {}
				end
				if not TabMain.Selected then
					TabMain.Selected = true
					applyTabVisual(TabMain, true)
					table.insert(Dropdown.Value, TabMain.Original)
				else
					if not Dropdown.AllowNone and #Dropdown.Value == 1 then
						return
					end
					TabMain.Selected = false
					applyTabVisual(TabMain, true)

					for i, v in next, Dropdown.Value do
						if (typeof(v) == "table" and v.Title == TabMain.Name) or (v == TabMain.Name) then
							table.remove(Dropdown.Value, i)
							break
						end
					end
				end
			else
				for _, other in next, Dropdown.Tabs do
					if other ~= TabMain and other.Selected then
						other.Selected = false
						applyTabVisual(other, true)
					end
				end
				TabMain.Selected = true
				applyTabVisual(TabMain, true)
				Dropdown.Value = TabMain.Original
				if Dropdown.KeepOpen ~= true then
					DropdownModule:Close()
				end
			end
			Callback()
		elseif Type == "Menu" then
			Callback(typeof(TabMain.Original) == "table" and TabMain.Original.Callback or function() end)
			DropdownModule:Close()
		end
	end

	local function ensureSearchBar()
		local shouldShow = isSearchActive()
		if not shouldShow then
			if SearchBarFrame then
				SearchBarFrame.Visible = false
			end
			return
		end

		if SearchBarFrame then
			SearchBarFrame.Visible = true
			return
		end

		local searchStroke = New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.84,
			ThemeTag = { Color = "Outline" },
		})

		local searchIcon = New("ImageLabel", {
			Name = "SearchIcon",
			Size = UDim2.fromOffset(12, 12),
			BackgroundTransparency = 1,
			Image = searchIconData and searchIconData[1] or "",
			ImageRectSize = searchIconData and searchIconData[2] and searchIconData[2].ImageRectSize or Vector2.zero,
			ImageRectOffset = searchIconData and searchIconData[2] and searchIconData[2].ImageRectPosition or Vector2.zero,
			ImageTransparency = 0.42,
			LayoutOrder = 1,
			ThemeTag = { ImageColor3 = "Text" },
		})

		SearchTextBox = New("TextBox", {
			Name = "SearchInput",
			Size = UDim2.new(1, -64, 1, 0),
			BackgroundTransparency = 1,
			Text = "",
			PlaceholderText = "Search",
			TextSize = 12,
			TextXAlignment = "Left",
			ClearTextOnFocus = false,
			ClipsDescendants = true,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			LayoutOrder = 2,
			ThemeTag = {
				TextColor3 = "Text",
				PlaceholderColor3 = "Placeholder",
			},
		})

		SearchCountLabel = New("TextLabel", {
			Name = "MatchCount",
			Size = UDim2.fromOffset(28, 16),
			BackgroundTransparency = 1,
			Text = "",
			TextSize = 10,
			TextXAlignment = "Right",
			TextTransparency = 0.45,
			Visible = false,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			LayoutOrder = 3,
			ThemeTag = { TextColor3 = "Text" },
		})

		SearchClearBtn = New("TextButton", {
			Name = "ClearSearch",
			Size = UDim2.fromOffset(16, 16),
			BackgroundTransparency = 0.86,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Visible = false,
			LayoutOrder = 4,
			ThemeTag = { BackgroundColor3 = "Text" },
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("ImageLabel", {
				Size = UDim2.fromOffset(8, 8),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				Image = clearIconData and clearIconData[1] or "",
				ImageRectSize = clearIconData and clearIconData[2] and clearIconData[2].ImageRectSize or Vector2.zero,
				ImageRectOffset = clearIconData and clearIconData[2] and clearIconData[2].ImageRectPosition or Vector2.zero,
				ThemeTag = { ImageColor3 = "Text" },
			}),
		})

		SearchBarFrame = New("Frame", {
			Name = "SearchBar",
			Size = UDim2.new(1, 0, 0, searchH),
			BorderSizePixel = 0,
			LayoutOrder = 1,
			ZIndex = 5,
			ThemeTag = {
				BackgroundColor3 = "LabelBackground",
				BackgroundTransparency = "LabelBackgroundTransparency",
			},
			Parent = ContentContainer,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			searchStroke,
			New("UIPadding", {
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 7),
			}),
			New("UIListLayout", {
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				Padding = UDim.new(0, 6),
				SortOrder = "LayoutOrder",
			}),
			searchIcon,
			SearchTextBox,
			SearchCountLabel,
			SearchClearBtn,
		})

		Creator.AddSignal(SearchTextBox.Focused, function()
			local primary = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")
			Tween(searchStroke, 0.12, { Color = primary, Transparency = 0.28 }):Play()
		end)
		Creator.AddSignal(SearchTextBox.FocusLost, function()
			local outline = Creator.GetThemeProperty("Outline", Creator.Theme) or Color3.new(1, 1, 1)
			Tween(searchStroke, 0.14, { Color = outline, Transparency = 0.84 }):Play()
		end)
		Creator.AddSignal(SearchTextBox:GetPropertyChangedSignal("Text"), function()
			updateFilter(SearchTextBox.Text)
		end)
		Creator.AddSignal(SearchClearBtn.MouseButton1Click, function()
			SearchTextBox.Text = ""
			updateFilter("")
		end)
	end

	-- Clean quiet macOS inline Multi-Select toolbar (zero bulky bubble buttons!)
	local function ensureMultiActionsBar()
		if not showMultiActions or MultiActionsBar then
			return
		end

		local function makeTextAction(label, width, order, onClick)
			local btn = New("TextButton", {
				Name = "Multi_" .. label,
				Size = UDim2.new(0, width, 1, 0),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Text = label,
				TextSize = 11,
				TextTransparency = 0.34,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				AutoButtonColor = false,
				LayoutOrder = order,
				ThemeTag = { TextColor3 = "Text" },
			})
			Creator.AddSignal(btn.MouseEnter, function()
				local primary = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")
				Tween(btn, 0.10, { TextColor3 = primary, TextTransparency = 0 }):Play()
			end)
			Creator.AddSignal(btn.MouseLeave, function()
				local textCol = Creator.GetThemeProperty("Text", Creator.Theme) or Color3.new(1, 1, 1)
				Tween(btn, 0.10, { TextColor3 = textCol, TextTransparency = 0.34 }):Play()
			end)
			Creator.AddSignal(btn.MouseButton1Click, onClick)
			return btn
		end

		local function makeDotSep(order)
			return New("TextLabel", {
				Size = UDim2.fromOffset(8, 16),
				BackgroundTransparency = 1,
				Text = "·",
				TextSize = 11,
				TextTransparency = 0.62,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Bold),
				LayoutOrder = order,
				ThemeTag = { TextColor3 = "Text" },
			})
		end

		MultiCountText = New("TextLabel", {
			Name = "SelectedCounter",
			Size = UDim2.new(1, -138, 1, 0),
			BackgroundTransparency = 1,
			Text = "0 selected",
			TextSize = 10,
			TextXAlignment = "Right",
			TextTransparency = 0.46,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			LayoutOrder = 10,
			ThemeTag = { TextColor3 = "Text" },
		})

		MultiActionsBar = New("Frame", {
			Name = "MultiActions",
			Size = UDim2.new(1, 0, 0, multiBarHeight),
			BackgroundTransparency = 1,
			LayoutOrder = 2,
			ZIndex = 5,
			Parent = ContentContainer,
		}, {
			New("Frame", {
				Name = "Row",
				Size = UDim2.new(1, 0, 1, -1),
				BackgroundTransparency = 1,
			}, {
				New("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
				New("UIListLayout", {
					FillDirection = "Horizontal",
					Padding = UDim.new(0, 1),
					VerticalAlignment = "Center",
					SortOrder = "LayoutOrder",
				}),
				makeTextAction("All", 22, 1, function()
					if DropdownModule.SelectAll then DropdownModule:SelectAll() end
				end),
				makeDotSep(2),
				makeTextAction("Invert", 36, 3, function()
					if DropdownModule.InvertSelection then DropdownModule:InvertSelection() end
				end),
				makeDotSep(4),
				makeTextAction("Clear", 34, 5, function()
					if DropdownModule.ClearSelection then DropdownModule:ClearSelection() end
				end),
				MultiCountText,
			}),
			New("Frame", {
				Name = "BottomLine",
				Size = UDim2.new(1, -8, 0, 1),
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, 0),
				BorderSizePixel = 0,
				BackgroundTransparency = 0.88,
				ThemeTag = { BackgroundColor3 = "Outline" },
			}),
		})
	end

	local function buildMenuItems()
		if Config.Window.Destroyed or destroyed then
			return
		end
		local Values = Dropdown.Values or {}
		isMenuDirty = false

		for _, child in next, ScrollList:GetChildren() do
			if not child:IsA("UIListLayout") and child ~= EmptyStateLabel then
				child:Destroy()
			end
		end

		Dropdown.Tabs = {}
		orderedTabs = {}
		sectionHeaders = {}
		focusedTabIndex = nil

		ensureSearchBar()
		ensureMultiActionsBar()
		syncListFrameHeight()

		local itemCorner = 8
		local rowOrder = 0

		for Index, Tab in next, Values do
			rowOrder += 1
			if typeof(Tab) == "table" and Tab.Type == "Divider" then
				local div = New("Frame", {
					Name = "Divider_" .. tostring(rowOrder),
					Size = UDim2.new(1, -12, 0, 7),
					BackgroundTransparency = 1,
					LayoutOrder = rowOrder,
					Parent = ScrollList,
				}, {
					New("Frame", {
						Size = UDim2.new(1, 0, 0, 1),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						BorderSizePixel = 0,
						BackgroundTransparency = 0.88,
						ThemeTag = { BackgroundColor3 = "Outline" },
					}),
				})
				table.insert(sectionHeaders, div)
			elseif typeof(Tab) == "table" and Tab.Type == "Header" then
				local hdr = New("TextLabel", {
					Name = "Header_" .. tostring(rowOrder),
					Size = UDim2.new(1, 0, 0, 19),
					BackgroundTransparency = 1,
					Text = tostring(Tab.Title or ""),
					TextSize = 10,
					TextXAlignment = "Left",
					TextTransparency = 0.48,
					FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
					LayoutOrder = rowOrder,
					ThemeTag = { TextColor3 = "Text" },
					Parent = ScrollList,
				}, {
					New("UIPadding", {
						PaddingLeft = UDim.new(0, 10),
						PaddingTop = UDim.new(0, 4),
					}),
				})
				table.insert(sectionHeaders, hdr)
			else
				local TabMain = {
					Name = typeof(Tab) == "table" and Tab.Title or Tab,
					Desc = typeof(Tab) == "table" and Tab.Desc or nil,
					Icon = typeof(Tab) == "table" and Tab.Icon or nil,
					IconSize = typeof(Tab) == "table" and Tab.IconSize or nil,
					Color = typeof(Tab) == "table" and typeof(Tab.Color) == "Color3" and Tab.Color or nil,
					Badge = typeof(Tab) == "table" and (Tab.Badge or Tab.Tag) or nil,
					Original = Tab,
					Selected = false,
					Locked = typeof(Tab) == "table" and (Tab.Locked or Tab.Disabled) or false,
					UIElements = {},
				}

				local SwatchDot = nil
				if TabMain.Color then
					SwatchDot = New("Frame", {
						Name = "ColorSwatch",
						Size = UDim2.fromOffset(7, 7),
						BackgroundColor3 = TabMain.Color,
						BorderSizePixel = 0,
						LayoutOrder = 1,
					}, {
						New("UICorner", { CornerRadius = UDim.new(1, 0) }),
					})
				end

				local TabIcon = nil
				if TabMain.Icon then
					TabIcon = Creator.Image(TabMain.Icon, TabMain.Icon, 0, Config.Window.Folder, "Dropdown", true)
					local isz = TabMain.IconSize or Element.TabIcon or 15
					TabIcon.Size = UDim2.fromOffset(isz, isz)
					if TabIcon.ImageLabel then
						TabIcon.ImageLabel.ImageTransparency = Type == "Dropdown" and 0.16 or 0.04
					end
					TabIcon.LayoutOrder = 2
					TabMain.UIElements.TabIcon = TabIcon
				end

				-- Right-aligned trailing slot (Badge + Checkmark aligned cleanly on every row!)
				local BadgeFrame = nil
				local badgeWidth = 0
				if TabMain.Badge and tostring(TabMain.Badge) ~= "" then
					local bText = tostring(TabMain.Badge)
					badgeWidth = math.clamp(#bText * 6 + 10, 22, 46)
					BadgeFrame = New("Frame", {
						Name = "ItemBadge",
						Size = UDim2.fromOffset(badgeWidth, 15),
						BackgroundTransparency = 0.90,
						BorderSizePixel = 0,
						LayoutOrder = 1,
						ThemeTag = { BackgroundColor3 = "Text" },
					}, {
						New("UICorner", { CornerRadius = UDim.new(0, 99) }),
						New("TextLabel", {
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Text = bText,
							TextSize = 9,
							TextTransparency = 0.30,
							TextTruncate = "AtEnd",
							FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
							ThemeTag = { TextColor3 = "Text" },
						}),
					})
				end

				local CheckIcon = nil
				local checkSlotW = 0
				if Type == "Dropdown" and checkIconData then
					checkSlotW = 14
					CheckIcon = New("ImageLabel", {
						Name = "CheckIcon",
						Size = UDim2.fromOffset(12, 12),
						BackgroundTransparency = 1,
						Image = checkIconData[1],
						ImageRectSize = checkIconData[2].ImageRectSize,
						ImageRectOffset = checkIconData[2].ImageRectPosition,
						ImageTransparency = 1,
						LayoutOrder = 2,
						ThemeTag = { ImageColor3 = "Primary" },
					})
					TabMain.UIElements.CheckIcon = CheckIcon
				end

				local rightSlotW = (badgeWidth > 0 and badgeWidth or 0)
					+ (checkSlotW > 0 and checkSlotW or 0)
					+ ((badgeWidth > 0 and checkSlotW > 0) and 6 or 0)

				local RightSlot = nil
				if rightSlotW > 0 then
					RightSlot = New("Frame", {
						Name = "RightSlot",
						Size = UDim2.fromOffset(rightSlotW, 18),
						BackgroundTransparency = 1,
						LayoutOrder = 999,
					}, {
						New("UIListLayout", {
							FillDirection = "Horizontal",
							HorizontalAlignment = "Right",
							VerticalAlignment = "Center",
							Padding = UDim.new(0, 6),
							SortOrder = "LayoutOrder",
						}),
						BadgeFrame,
						CheckIcon,
					})
				end

				local padStep = 8
				local titleReserve = (SwatchDot and (padStep + 7) or 0)
					+ (TabIcon and (padStep + (TabMain.IconSize or Element.TabIcon or 15)) or 0)
					+ (rightSlotW > 0 and (padStep + rightSlotW) or 0)

				local tabStroke = New("UIStroke", {
					Name = "ItemStroke",
					Thickness = 1,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Transparency = 1,
					Color = Color3.new(1, 1, 1),
				})
				TabMain.UIElements.TabStroke = tabStroke

				local titleLabel = New("TextLabel", {
					Name = "TextLabel",
					Text = tostring(TabMain.Name),
					TextXAlignment = "Left",
					FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
					ThemeTag = { TextColor3 = "Text" },
					TextSize = 13,
					BackgroundTransparency = 1,
					TextTransparency = Type == "Dropdown" and 0.14 or 0.04,
					TextTruncate = "AtEnd",
					LayoutOrder = 1,
					AutomaticSize = "Y",
					Size = UDim2.new(1, 0, 0, 0),
				})
				TabMain.UIElements.TitleLabel = titleLabel

				TabMain.UIElements.TabItem = New("TextButton", {
					Name = "Option_" .. tostring(Index),
					Size = UDim2.new(1, 0, 0, TabMain.Desc and 0 or 29),
					AutomaticSize = TabMain.Desc and "Y" or "None",
					BackgroundColor3 = Color3.new(1, 1, 1),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Text = "",
					AutoButtonColor = false,
					Active = not TabMain.Locked,
					LayoutOrder = rowOrder,
					ZIndex = 5,
					Parent = ScrollList,
				}, {
					New("UICorner", { CornerRadius = UDim.new(0, itemCorner) }),
					tabStroke,
					New("Frame", {
						Name = "Frame",
						Size = TabMain.Desc and UDim2.new(1, 0, 0, 0) or UDim2.new(1, 0, 1, 0),
						AutomaticSize = TabMain.Desc and "Y" or "None",
						BackgroundTransparency = 1,
					}, {
						TabMain.Desc and New("UISizeConstraint", {
							MinSize = Vector2.new(0, 34),
						}) or nil,
						New("UIListLayout", {
							Padding = UDim.new(0, padStep),
							FillDirection = "Horizontal",
							VerticalAlignment = "Center",
							SortOrder = "LayoutOrder",
						}),
						New("UIPadding", {
							PaddingTop = UDim.new(0, 5),
							PaddingLeft = UDim.new(0, 10),
							PaddingRight = UDim.new(0, 9),
							PaddingBottom = UDim.new(0, 5),
						}),
						SwatchDot,
						TabIcon,
						New("Frame", {
							Size = UDim2.new(1, -titleReserve, 0, 0),
							BackgroundTransparency = 1,
							AutomaticSize = "Y",
							LayoutOrder = 3,
							Name = "Title",
						}, {
							titleLabel,
							New("TextLabel", {
								Text = TabMain.Desc or "",
								TextXAlignment = "Left",
								FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
								ThemeTag = { TextColor3 = "Text" },
								TextSize = 11,
								BackgroundTransparency = 1,
								TextTransparency = Type == "Dropdown" and 0.48 or 0.36,
								LayoutOrder = 2,
								AutomaticSize = "Y",
								TextWrapped = true,
								Size = UDim2.new(1, 0, 0, 0),
								Visible = TabMain.Desc and true or false,
								Name = "Desc",
							}),
							New("UIListLayout", {
								Padding = UDim.new(0, 1),
								FillDirection = "Vertical",
								SortOrder = "LayoutOrder",
							}),
						}),
						RightSlot,
					}),
				})

				if Dropdown.Multi and typeof(Dropdown.Value) == "string" then
					for _, i in next, Dropdown.Values do
						if typeof(i) == "table" then
							if i.Title == Dropdown.Value then
								Dropdown.Value = { i }
							end
						else
							if i == Dropdown.Value then
								Dropdown.Value = { Dropdown.Value }
							end
						end
					end
				end

				if Dropdown.Multi then
					local found = false
					if typeof(Dropdown.Value) == "table" then
						for _, item in ipairs(Dropdown.Value) do
							local itemName = typeof(item) == "table" and item.Title or item
							if itemName == TabMain.Name then
								found = true
								break
							end
						end
					end
					TabMain.Selected = found
				else
					local currentValue = typeof(Dropdown.Value) == "table" and Dropdown.Value.Title or Dropdown.Value
					TabMain.Selected = currentValue == TabMain.Name
				end

				applyTabVisual(TabMain, false)

				Dropdown.Tabs[Index] = TabMain
				table.insert(orderedTabs, TabMain)

				if not TabMain.Locked then
					Creator.AddSignal(TabMain.UIElements.TabItem.MouseEnter, function()
						if not TabMain.Locked then
							applyTabVisual(TabMain, true, true, false)
						end
					end)
					Creator.AddSignal(TabMain.UIElements.TabItem.MouseLeave, function()
						if not TabMain.Locked then
							applyTabVisual(TabMain, true, false, false)
						end
					end)
				end

				Creator.AddSignal(TabMain.UIElements.TabItem.MouseButton1Click, function()
					selectTab(TabMain)
				end)
			end
		end

		if pendingLockedValues then
			DropdownModule:LockValues(pendingLockedValues)
		end

		updateFilter(currentQuery)
		syncMultiCounter()
	end

	function DropdownModule:Refresh(Values, skipCallback)
		if Config.Window.Destroyed or destroyed then
			return
		end
		Dropdown.Values = Values or {}
		if Dropdown._SearchExplicit == nil then
			Dropdown.SearchBarEnabled = (Type == "Dropdown" and #Dropdown.Values >= 6)
		end

		if Dropdown.Multi and typeof(Dropdown.Value) == "string" then
			for _, item in next, Dropdown.Values do
				if typeof(item) == "table" and item.Title == Dropdown.Value then
					Dropdown.Value = { item }
					break
				elseif item == Dropdown.Value then
					Dropdown.Value = { Dropdown.Value }
					break
				end
			end
		end

		isMenuDirty = true
		if Dropdown.UIElements.MenuCanvas and Dropdown.UIElements.MenuCanvas.Visible then
			buildMenuItems()
		end

		if skipCallback then
			DropdownModule:Display()
		else
			Callback()
		end
	end

	DropdownModule:Refresh(Dropdown.Values, true)

	function DropdownModule:Select(Items, skipCallback)
		if Items ~= nil then
			Dropdown.Value = Items
		else
			if Dropdown.Multi then
				Dropdown.Value = {}
			else
				Dropdown.Value = nil
			end
		end
		DropdownModule:Refresh(Dropdown.Values, skipCallback)
	end

	function DropdownModule:SelectAll(skipCallback)
		if not Dropdown.Multi then
			return
		end
		local all = {}
		for _, v in next, (Dropdown.Values or {}) do
			if typeof(v) ~= "table" or (v.Type ~= "Divider" and v.Type ~= "Header" and not v.Locked and not v.Disabled) then
				table.insert(all, v)
			end
		end
		Dropdown.Value = all
		if not isMenuDirty then
			for _, tab in next, (Dropdown.Tabs or {}) do
				if tab and not tab.Locked then
					tab.Selected = true
					applyTabVisual(tab, true)
				end
			end
		end
		if skipCallback then
			DropdownModule:Display()
		else
			Callback()
		end
	end

	function DropdownModule:InvertSelection(skipCallback)
		if not Dropdown.Multi then
			return
		end
		local selectedSet = {}
		if typeof(Dropdown.Value) == "table" then
			for _, item in ipairs(Dropdown.Value) do
				local title = typeof(item) == "table" and item.Title or item
				selectedSet[title] = true
			end
		end

		local nextVal = {}
		for _, v in ipairs(Dropdown.Values or {}) do
			if typeof(v) ~= "table" or (v.Type ~= "Divider" and v.Type ~= "Header" and not v.Locked and not v.Disabled) then
				local title = typeof(v) == "table" and v.Title or v
				if not selectedSet[title] then
					table.insert(nextVal, v)
				end
			end
		end
		if not Dropdown.AllowNone and #nextVal == 0 and typeof(Dropdown.Value) == "table" and #Dropdown.Value > 0 then
			return
		end
		Dropdown.Value = nextVal

		if not isMenuDirty then
			local newSet = {}
			for _, item in ipairs(nextVal) do
				local title = typeof(item) == "table" and item.Title or item
				newSet[title] = true
			end
			for _, tab in next, (Dropdown.Tabs or {}) do
				if tab and not tab.Locked then
					tab.Selected = newSet[tab.Name] == true
					applyTabVisual(tab, true)
				end
			end
		end

		if skipCallback then
			DropdownModule:Display()
		else
			Callback()
		end
	end

	function DropdownModule:ClearSelection(skipCallback)
		if Dropdown.Multi then
			Dropdown.Value = {}
		else
			Dropdown.Value = nil
		end
		if not isMenuDirty then
			for _, tab in next, (Dropdown.Tabs or {}) do
				if tab and tab.Selected then
					tab.Selected = false
					applyTabVisual(tab, true)
				end
			end
		end
		if skipCallback then
			DropdownModule:Display()
		else
			Callback()
		end
	end

	function DropdownModule:Reset(skipCallback)
		DropdownModule:Select(cloneValue(Dropdown.DefaultValue), skipCallback)
	end

	Creator.AddSignal(Dropdown.UIElements.UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		if isMenuDirty then
			return
		end
		RecalculateCanvasSize()
		RecalculateListSize()
		if Dropdown.UIElements.MenuCanvas and Dropdown.UIElements.MenuCanvas.Visible then
			UpdatePosition()
		end
	end)

	local function releaseBackdrop(immediate)
		if backdropHandle then
			local h = backdropHandle
			backdropHandle = nil
			h.Release(immediate)
		end
	end

	local function setPanelCorners(radiusPx, dur)
		local outerUD = UDim.new(0, radiusPx)
		local innerUD = UDim.new(0, math.max(4, radiusPx - 2))
		if dur and dur > 0 then
			Tween(MenuCorner, dur, { CornerRadius = outerUD }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if GlassClipCorner then
				Tween(GlassClipCorner, dur, { CornerRadius = outerUD }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			if InnerRingCorner then
				Tween(InnerRingCorner, dur, { CornerRadius = innerUD }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
		else
			MenuCorner.CornerRadius = outerUD
			if GlassClipCorner then
				GlassClipCorner.CornerRadius = outerUD
			end
			if InnerRingCorner then
				InnerRingCorner.CornerRadius = innerUD
			end
		end
	end

	function DropdownModule:Open()
		if Dropdown.Locked or destroyed then
			return
		end
		if isMenuDirty then
			buildMenuItems()
		end
		openToken += 1
		local token = openToken

		if Dropdown.BackdropBlur ~= false and not backdropHandle then
			backdropHandle = FrostedGlass.AcquireBackdropBlur(Config.Window, {
				BlurSize = 9,
				ZIndex = 910,
				VeilTransparency = FrostedGlass.IsLightTheme() and 0.44 or 0.46,
				BlockClicks = false,
			})
		end

		if Dropdown._SetTriggerOpenState then
			Dropdown:_SetTriggerOpenState(true)
		end

		RecalculateCanvasSize()
		local targetW, targetH, liveScale = computeMenuDimensions()
		local geom = computeMorphGeometry(targetW, targetH, liveScale)

		Dropdown.UIElements.Menu.Visible = true
		Dropdown.UIElements.Menu.Size = UDim2.fromScale(1, 1)
		Dropdown.UIElements.MenuCanvas.Visible = true
		Dropdown.UIElements.MenuCanvas.Active = true

		if geom then
			isMorphing = true
			local anchorY = geom.anchorY
			local pillCornerStart = math.clamp(math.floor(geom.trigLogH * 0.5), menuCorner, 22)

			-- Place floating glass container PIXEL-FOR-PIXEL on top of the trigger pill!
			Dropdown.UIElements.MenuCanvas.AnchorPoint = Vector2.new(1, anchorY)
			Dropdown.UIElements.MenuCanvas.Position = geom.startPos
			Dropdown.UIElements.MenuCanvas.Size = geom.startSize
			Dropdown.UIElements.Menu.AnchorPoint = Vector2.new(1, anchorY)
			Dropdown.UIElements.Menu.Position = UDim2.new(1, 0, anchorY, 0)

			-- Lock ContentContainer to full expanded width so text NEVER squishes while morphing!
			ContentContainer.AnchorPoint = Vector2.new(1, anchorY)
			ContentContainer.Size = geom.targetSize
			ContentContainer.Position = UDim2.new(1, 0, anchorY, geom.openAbove and 8 or -8)

			setPanelCorners(pillCornerStart, 0)

			-- Seamless zero-blink handoff: glass capsule appears instantaneously on the
			-- exact trigger pill rect, replaces the pill on the same frame, then morphs open!
			condensationSurface:SetVisibleState(true, 0)
			if Dropdown._SetMorphHidden and not Dropdown.IsMenu then
				Dropdown:_SetMorphHidden(true)
			end
			setPanelCorners(menuCorner, 0.24)

			Tween(Dropdown.UIElements.MenuCanvas, 0.26, {
				Position = geom.targetPos,
				Size = geom.targetSize,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(ContentContainer, 0.24, {
				Position = UDim2.new(1, 0, anchorY, 0),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(MenuShadow, 0.24, {
				ImageTransparency = FrostedGlass.IsLightTheme() and 0.76 or 0.52,
			}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()

			task.delay(0.27, function()
				if token == openToken then
					isMorphing = false
				end
			end)
		else
			Dropdown.UIElements.MenuCanvas.Size = UDim2.fromOffset(targetW, targetH)
			ContentContainer.Size = UDim2.fromOffset(targetW, targetH)
			condensationSurface:SetVisibleState(true, 0.15)
			Tween(MenuShadow, 0.18, {
				ImageTransparency = FrostedGlass.IsLightTheme() and 0.76 or 0.52,
			}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
		end

		task.spawn(function()
			task.wait(0.08)
			if token ~= openToken or Dropdown.Locked or destroyed then
				return
			end
			Dropdown.Opened = true
		end)
	end

	function DropdownModule:Close()
		openToken += 1
		local token = openToken
		Dropdown.Opened = false
		focusedTabIndex = nil

		releaseBackdrop(false)

		if Dropdown._SetTriggerOpenState then
			Dropdown:_SetTriggerOpenState(false)
		end

		local liveScale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
		local geom = computeMorphGeometry(lastTargetW, lastTargetH, liveScale)

		if geom and Dropdown.UIElements.MenuCanvas and Dropdown.UIElements.MenuCanvas.Visible then
			isMorphing = true
			local pillCornerEnd = math.clamp(math.floor(geom.trigLogH * 0.5), menuCorner, 22)
			setPanelCorners(pillCornerEnd, 0.18)

			Tween(Dropdown.UIElements.MenuCanvas, 0.20, {
				Position = geom.startPos,
				Size = geom.startSize,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(ContentContainer, 0.14, {
				Position = UDim2.new(1, 0, geom.anchorY, geom.openAbove and 8 or -8),
			}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
			Tween(MenuShadow, 0.14, { ImageTransparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()

			-- Seamless zero-blink handoff back to trigger pill at exact convergence!
			task.delay(0.20, function()
				if token ~= openToken then
					return
				end
				isMorphing = false
				if Dropdown._SetMorphHidden then
					Dropdown:_SetMorphHidden(false)
				end
				condensationSurface:SetVisibleState(false, 0)
				if Dropdown.UIElements.Menu then
					Dropdown.UIElements.Menu.Visible = false
				end
				if Dropdown.UIElements.MenuCanvas then
					Dropdown.UIElements.MenuCanvas.Visible = false
					Dropdown.UIElements.MenuCanvas.Active = false
				end
			end)
		else
			isMorphing = false
			if Dropdown._SetMorphHidden then
				Dropdown:_SetMorphHidden(false)
			end
			condensationSurface:SetVisibleState(false, 0.12)
			Tween(MenuShadow, 0.12, { ImageTransparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
			if Dropdown.UIElements.Menu then
				Dropdown.UIElements.Menu.Visible = false
			end
			if Dropdown.UIElements.MenuCanvas then
				Dropdown.UIElements.MenuCanvas.Visible = false
				Dropdown.UIElements.MenuCanvas.Active = false
			end
		end
	end

	local DropdownButton = Dropdown.UIElements.Dropdown or Dropdown.DropdownFrame.UIElements.Main

	Creator.AddSignal(DropdownButton.MouseButton1Click, function()
		if Dropdown.Opened then
			DropdownModule:Close()
		else
			DropdownModule:Open()
		end
	end)

	Creator.AddSignal(UserInputService.InputBegan, function(Input)
		if destroyed then
			return
		end

		if Input.UserInputType == Enum.UserInputType.Keyboard then
			if not Dropdown.Opened then
				return
			end
			if Input.KeyCode == Enum.KeyCode.Escape then
				DropdownModule:Close()
				return
			end
			if Input.KeyCode == Enum.KeyCode.Down or Input.KeyCode == Enum.KeyCode.Up then
				local visibleList = {}
				for _, tab in ipairs(orderedTabs) do
					if tab and not tab.Locked and tab.UIElements.TabItem and tab.UIElements.TabItem.Visible then
						table.insert(visibleList, tab)
					end
				end
				if #visibleList == 0 then
					return
				end
				local prevTab = focusedTabIndex and visibleList[focusedTabIndex] or nil
				if prevTab then
					applyTabVisual(prevTab, true, false, false)
				end
				if Input.KeyCode == Enum.KeyCode.Down then
					focusedTabIndex = (focusedTabIndex or 0) + 1
					if focusedTabIndex > #visibleList then
						focusedTabIndex = 1
					end
				else
					focusedTabIndex = (focusedTabIndex or (#visibleList + 1)) - 1
					if focusedTabIndex < 1 then
						focusedTabIndex = #visibleList
					end
				end
				local nextTab = visibleList[focusedTabIndex]
				if nextTab then
					applyTabVisual(nextTab, true, false, true)
				end
				return
			elseif (Input.KeyCode == Enum.KeyCode.Return or Input.KeyCode == Enum.KeyCode.KeypadEnter) and focusedTabIndex then
				local visibleList = {}
				for _, tab in ipairs(orderedTabs) do
					if tab and not tab.Locked and tab.UIElements.TabItem and tab.UIElements.TabItem.Visible then
						table.insert(visibleList, tab)
					end
				end
				local target = visibleList[focusedTabIndex]
				if target then
					selectTab(target)
				end
				return
			end
		end

		if
			Input.UserInputType == Enum.UserInputType.MouseButton1
			or Input.UserInputType == Enum.UserInputType.Touch
		then
			if not Dropdown.Opened or not Config.Window.CanDropdown then
				return
			end

			local px = Input.UserInputType == Enum.UserInputType.Touch and Input.Position.X
				or (Mouse and Mouse.X or Input.Position.X)
			local py = Input.UserInputType == Enum.UserInputType.Touch and Input.Position.Y
				or (Mouse and Mouse.Y or Input.Position.Y)

			local menuCanvas = Dropdown.UIElements.MenuCanvas
			local AbsPos, AbsSize = menuCanvas.AbsolutePosition, menuCanvas.AbsoluteSize

			local ButtonAbsPos = DropdownButton.AbsolutePosition
			local ButtonAbsSize = DropdownButton.AbsoluteSize

			local isClickOnDropdown = px >= ButtonAbsPos.X
				and px <= ButtonAbsPos.X + ButtonAbsSize.X
				and py >= ButtonAbsPos.Y
				and py <= ButtonAbsPos.Y + ButtonAbsSize.Y

			local isClickOnMenu = px >= AbsPos.X
				and px <= AbsPos.X + AbsSize.X
				and py >= AbsPos.Y
				and py <= AbsPos.Y + AbsSize.Y

			if not isClickOnDropdown and not isClickOnMenu then
				DropdownModule:Close()
			end
		end
	end)

	Creator.AddSignal(DropdownButton:GetPropertyChangedSignal("AbsolutePosition"), function()
		if Dropdown.UIElements.MenuCanvas and Dropdown.UIElements.MenuCanvas.Visible then
			UpdatePosition()
		end
	end)

	DropdownButton.Destroying:Once(function()
		destroyed = true
		isMorphing = false
		if Dropdown._SetMorphHidden then
			Dropdown:_SetMorphHidden(false)
		end
		releaseBackdrop(true)
		if Dropdown.UIElements.MenuCanvas then
			Dropdown.UIElements.MenuCanvas:Destroy()
		end
	end)

	return DropdownModule
end

return DropdownMenu
