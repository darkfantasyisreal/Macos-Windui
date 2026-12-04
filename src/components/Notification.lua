local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local RunService = cloneref(game:GetService("RunService"))
local UserInputService = cloneref(game:GetService("UserInputService"))

local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local NotificationModule = {
	Width = 286,
	TopOffset = 46,
	TopOffsetLower = 14,
	SideMargin = 14,
	BottomMargin = 16,
	UICorner = 12,
	UIPadding = 9,
	Holder = nil,
	NotificationIndex = 0,
	Notifications = {},
}

local NOTIFICATION_TYPES = {
	Success = { Icon = "check", Color = Color3.fromHex("#30D158") },
	Warning = { Icon = "alert-triangle", Color = Color3.fromHex("#FF9F0A") },
	Error = { Icon = "x", Color = Color3.fromHex("#FF453A") },
	Info = { Icon = "info", Color = Color3.fromHex("#0A84FF") },
}

local POSITION_ALIASES = {
	Top = "TopRight",
	MacOS = "TopRight",
	Default = "TopRight",
	Bottom = "BottomCenter",
	Bottoms = "BottomCenter",
	DynamicIsland = "BottomCenter",
	Island = "BottomCenter",
}

local POSITION_PRESETS = {
	TopRight = {
		Pos = UDim2.new(1, -16, 0, 50),
		PosLower = UDim2.new(1, -16, 0, 16),
		Anchor = Vector2.new(1, 0),
		HAlign = "Right",
		VAlign = "Top",
		IsBottom = false,
		SlideDir = 1,
		IslandAnchorX = 1,
	},
	TopCenter = {
		Pos = UDim2.new(0.5, 0, 0, 50),
		PosLower = UDim2.new(0.5, 0, 0, 16),
		Anchor = Vector2.new(0.5, 0),
		HAlign = "Center",
		VAlign = "Top",
		IsBottom = false,
		SlideDir = 0,
		IslandAnchorX = 0.5,
	},
	TopLeft = {
		Pos = UDim2.new(0, 16, 0, 50),
		PosLower = UDim2.new(0, 16, 0, 16),
		Anchor = Vector2.new(0, 0),
		HAlign = "Left",
		VAlign = "Top",
		IsBottom = false,
		SlideDir = -1,
		IslandAnchorX = 0,
	},
	BottomRight = {
		Pos = UDim2.new(1, -16, 1, -18),
		PosLower = UDim2.new(1, -16, 1, -12),
		Anchor = Vector2.new(1, 1),
		HAlign = "Right",
		VAlign = "Bottom",
		IsBottom = true,
		SlideDir = 1,
		IslandAnchorX = 1,
	},
	BottomCenter = {
		Pos = UDim2.new(0.5, 0, 1, -18),
		PosLower = UDim2.new(0.5, 0, 1, -12),
		Anchor = Vector2.new(0.5, 1),
		HAlign = "Center",
		VAlign = "Bottom",
		IsBottom = true,
		SlideDir = 0,
		IslandAnchorX = 0.5,
	},
	BottomLeft = {
		Pos = UDim2.new(0, 16, 1, -18),
		PosLower = UDim2.new(0, 16, 1, -12),
		Anchor = Vector2.new(0, 1),
		HAlign = "Left",
		VAlign = "Bottom",
		IsBottom = true,
		SlideDir = -1,
		IslandAnchorX = 0,
	},
}

local function isRawImageAsset(icon)
	if type(icon) ~= "string" then
		return false
	end
	return string.find(icon, "^rbxassetid://") ~= nil
		or string.find(icon, "^rbxthumb://") ~= nil
		or string.find(icon, "^https?://") ~= nil
end

local function resolvePositionName(positionName)
	if type(positionName) ~= "string" then
		return "TopRight"
	end
	local canonical = POSITION_ALIASES[positionName] or positionName
	if POSITION_PRESETS[canonical] then
		return canonical
	end
	return nil
end

local function resolveStyleName(styleName)
	if type(styleName) ~= "string" then
		return nil
	end
	local lowered = string.lower((styleName:gsub("[%s%-_]+", "")))
	if lowered == "macos" or lowered == "banner" or lowered == "card" or lowered == "default" then
		return "MacOS"
	elseif lowered == "windows11" or lowered == "win11" or lowered == "windows" or lowered == "fluent" or lowered == "toast" then
		return "Windows11"
	elseif lowered == "dynamicisland" or lowered == "island" then
		return "DynamicIsland"
	end
	return nil
end

function NotificationModule.Init(Parent)
	local NotModule = {
		Lower = false,
		PositionName = "TopRight",
		StyleName = "MacOS",
	}

	local ListLayout = New("UIListLayout", {
		HorizontalAlignment = "Right",
		SortOrder = "LayoutOrder",
		VerticalAlignment = "Top",
		Padding = UDim.new(0, 8),
	})

	local HolderPadding = New("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 2),
		PaddingBottom = UDim.new(0, 6),
	})

	NotModule.Frame = New("Frame", {
		Name = "NotificationHolder",
		Position = POSITION_PRESETS.TopRight.Pos,
		AnchorPoint = POSITION_PRESETS.TopRight.Anchor,
		Size = UDim2.new(0, NotificationModule.Width + 8, 1, -72),
		Parent = Parent,
		BackgroundTransparency = 1,
		ClipsDescendants = false,
	}, {
		ListLayout,
		HolderPadding,
	})

	local function applyHolderLayout()
		local preset = POSITION_PRESETS[NotModule.PositionName] or POSITION_PRESETS.TopRight
		NotModule.Frame.Position = NotModule.Lower and preset.PosLower or preset.Pos
		NotModule.Frame.AnchorPoint = preset.Anchor
		ListLayout.HorizontalAlignment = preset.HAlign
		ListLayout.VerticalAlignment = preset.VAlign

		local holderWidth = (NotModule.StyleName == "DynamicIsland") and 360
			or (NotModule.StyleName == "Windows11" and 316 or (NotificationModule.Width + 8))
		local verticalInset = NotModule.Lower and 28 or 72
		NotModule.Frame.Size = UDim2.new(0, holderWidth, 1, -verticalInset)
	end

	function NotModule.SetLower(val)
		NotModule.Lower = val and true or false
		applyHolderLayout()
	end

	function NotModule.SetPosition(positionName)
		local canonical = resolvePositionName(positionName)
		if not canonical then
			return false
		end
		NotModule.PositionName = canonical
		applyHolderLayout()
		return true
	end

	function NotModule.GetPosition()
		return NotModule.PositionName
	end

	function NotModule.SetStyle(styleName)
		local canonical = resolveStyleName(styleName)
		if not canonical then
			return false
		end
		NotModule.StyleName = canonical
		applyHolderLayout()
		return true
	end

	function NotModule.GetStyle()
		return NotModule.StyleName
	end

	applyHolderLayout()
	NotificationModule.Holder = NotModule
	return NotModule
end

function NotificationModule.ClearAll()
	local snapshot = {}
	for _, notif in pairs(NotificationModule.Notifications) do
		table.insert(snapshot, notif)
	end
	for _, notif in ipairs(snapshot) do
		if notif and notif.Close then
			notif:Close()
		end
	end
end

local function formatElapsed(seconds)
	if seconds < 45 then
		return "now"
	elseif seconds < 3600 then
		return tostring(math.max(1, math.floor(seconds / 60))) .. "m ago"
	else
		return tostring(math.max(1, math.floor(seconds / 3600))) .. "h ago"
	end
end

-- Authentic macOS Right-Side Action Column (for 1-2 actions, separated by 1px hairline dividers)
-- With individual right-corner clipping (TR for top button, BR for bottom button, TR+BR for single button)
local function buildMacRightActionColumn(Notification, cornerRadius, accentColor, isDark, track)
	local buttons = Notification.Buttons
	local count = #buttons
	local colWidth = 82
	local overshoot = cornerRadius * 2

	local ActionColumn = New("Frame", {
		Name = "RightActions",
		Size = UDim2.new(0, colWidth, 1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		ZIndex = 5,
	}, {
		-- Full-height 1px vertical hairline divider separating content and action column
		New("Frame", {
			Name = "VerticalDivider",
			Size = UDim2.new(0, 1, 1, 0),
			Position = UDim2.new(0, 0, 0, 0),
			BorderSizePixel = 0,
			BackgroundTransparency = 0.85,
			ZIndex = 6,
			ThemeTag = {
				BackgroundColor3 = "NotificationBorder",
			},
		}),
	})

	for idx, btnCfg in ipairs(buttons) do
		local variant = btnCfg.Variant or (idx == 1 and count > 1 and "Primary" or "Secondary")
		local isPrimary = variant == "Primary"
		local isDestructive = variant == "Destructive"

		local slotSize = count == 1 and UDim2.new(1, -1, 1, 0)
			or (idx == 1 and UDim2.new(1, -1, 0.5, 0) or UDim2.new(1, -1, 0.5, -1))
		local slotPos = count == 1 and UDim2.new(0, 1, 0, 0)
			or (idx == 1 and UDim2.new(0, 1, 0, 0) or UDim2.new(0, 1, 0.5, 1))

		-- Individual corner hover fill:
		-- Shifts left by -overshoot so TL & BL are clipped straight at the vertical divider.
		-- For 2 buttons: top button extends down by +overshoot (clipping BR straight, leaving ONLY TR rounded);
		-- bottom button extends up by -overshoot (clipping TR straight, leaving ONLY BR rounded).
		local hoverFillSize = count == 1 and UDim2.new(1, overshoot, 1, 0)
			or UDim2.new(1, overshoot, 1, overshoot)
		local hoverFillPos = count == 1 and UDim2.new(0, -overshoot, 0, 0)
			or (idx == 1 and UDim2.new(0, -overshoot, 0, 0) or UDim2.new(0, -overshoot, 0, -overshoot))

		local hoverFill = New("Frame", {
			Name = "HoverFill",
			Size = hoverFillSize,
			Position = hoverFillPos,
			BackgroundColor3 = isDark and Color3.new(1, 1, 1) or Color3.new(0, 0, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, cornerRadius),
			}),
		})

		local textColor = isDestructive and Color3.fromHex("#FF453A")
			or (isPrimary and (accentColor or Color3.fromHex("#0A84FF")) or nil)

		local slotBtn = New("TextButton", {
			Name = "ActionSlot_" .. tostring(idx),
			Size = slotSize,
			Position = slotPos,
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 6,
			Parent = ActionColumn,
		}, {
			hoverFill,
			New("TextLabel", {
				Name = "Label",
				Size = UDim2.new(1, -10, 1, 0),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundTransparency = 1,
				Text = tostring(btnCfg.Title or "OK"),
				TextSize = 12,
				TextTruncate = "AtEnd",
				FontFace = Font.new(
					Creator.Font,
					(isPrimary or isDestructive) and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium
				),
				TextColor3 = textColor,
				TextTransparency = (isPrimary or isDestructive) and 0 or 0.18,
				ThemeTag = not textColor and {
					TextColor3 = "NotificationTitle",
				} or nil,
				ZIndex = 7,
			}),
		})

		track(slotBtn.MouseEnter:Connect(function()
			Tween(hoverFill, 0.12, {
				BackgroundTransparency = isDark and 0.91 or 0.93,
			}):Play()
		end))
		track(slotBtn.MouseLeave:Connect(function()
			Tween(hoverFill, 0.14, {
				BackgroundTransparency = 1,
			}):Play()
		end))
		track(slotBtn.MouseButton1Click:Connect(function()
			if btnCfg.Callback then
				Creator.SafeCallback(btnCfg.Callback)
			end
			if btnCfg.CloseOnClick ~= false and Notification.Close then
				Notification:Close()
			end
		end))
	end

	if count == 2 then
		New("Frame", {
			Name = "HorizontalDivider",
			Size = UDim2.new(1, -1, 0, 1),
			Position = UDim2.new(0, 1, 0.5, 0),
			BorderSizePixel = 0,
			BackgroundTransparency = 0.85,
			ZIndex = 7,
			ThemeTag = {
				BackgroundColor3 = "NotificationBorder",
			},
			Parent = ActionColumn,
		})
	end

	return ActionColumn, colWidth
end

-- Fallback inline buttons when 3+ buttons are passed
local function buildInlineActionRow(Notification, parent, accentColor, isDark, track)
	local ButtonsRow = New("Frame", {
		Name = "Buttons",
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		LayoutOrder = 5,
		Parent = parent,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, 2),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			Padding = UDim.new(0, 6),
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
		}),
	})

	for _, btnCfg in ipairs(Notification.Buttons) do
		local variant = btnCfg.Variant or "Secondary"
		local isPrimary = variant == "Primary"
		local isDestructive = variant == "Destructive"
		local baseBgColor = isPrimary and (accentColor or Color3.fromHex("#0A84FF"))
			or (isDestructive and Color3.fromHex("#FF453A") or (isDark and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)))
		local baseBgTrans = (isPrimary or isDestructive) and 0.12 or (isDark and 0.89 or 0.92)
		local textColor = (isPrimary or isDestructive) and Color3.new(1, 1, 1)
			or (isDark and Color3.fromHex("#F5F5F7") or Color3.fromHex("#1D1D1F"))

		local actionBtn = New("TextButton", {
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = "X",
			BackgroundColor3 = baseBgColor,
			BackgroundTransparency = baseBgTrans,
			AutoButtonColor = false,
			Text = tostring(btnCfg.Title or "OK"),
			TextSize = 11,
			TextColor3 = textColor,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			Parent = ButtonsRow,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, 6),
			}),
			New("UIPadding", {
				PaddingLeft = UDim.new(0, 9),
				PaddingRight = UDim.new(0, 9),
			}),
		})

		track(actionBtn.MouseEnter:Connect(function()
			Tween(actionBtn, 0.12, {
				BackgroundTransparency = (isPrimary or isDestructive) and 0.02 or (isDark and 0.82 or 0.86),
			}):Play()
		end))
		track(actionBtn.MouseLeave:Connect(function()
			Tween(actionBtn, 0.12, {
				BackgroundTransparency = baseBgTrans,
			}):Play()
		end))
		track(actionBtn.MouseButton1Click:Connect(function()
			if btnCfg.Callback then
				Creator.SafeCallback(btnCfg.Callback)
			end
			if btnCfg.CloseOnClick ~= false and Notification.Close then
				Notification:Close()
			end
		end))
	end

	return ButtonsRow
end

local function buildMacOSBannerNotification(Notification, Config, preset, notifIndex)
	local isDark = Creator.IsThemeDark()
	local accentColor = Notification.IconColor
		or Creator.GetThemeProperty("Primary", Creator.Theme)
		or Color3.fromHex("#0A84FF")
	local hasSubtitle = Notification.Subtitle ~= nil and tostring(Notification.Subtitle) ~= ""
	local hasContent = Notification.Content ~= nil and tostring(Notification.Content) ~= ""
	local buttonCount = typeof(Notification.Buttons) == "table" and #Notification.Buttons or 0
	local useRightActionColumn = buttonCount == 1 or buttonCount == 2
	local showIcon = Config.HideIcon ~= true
	local folderName = (Config.Window and Config.Window.Folder) or "Temp"
	local cornerRadius = NotificationModule.UICorner

	local conns = {}
	local function track(conn)
		if conn then
			table.insert(conns, conn)
		end
		return conn
	end

	-- Leading 24x24 macOS Notification Icon (invisible background, zero colored box/border!)
	local appIconFrame = nil
	if showIcon then
		local iconSource = Notification.Icon
			or (Config.Window and Config.Window.Icon)
			or "bell"
		local isRawImage = isRawImageAsset(iconSource)

		local iconNode = Creator.Image(
			iconSource,
			tostring(Notification.Title) .. ":" .. tostring(iconSource),
			isRawImage and 6 or 0,
			folderName,
			"Notification",
			not isRawImage and Notification.IconColor == nil,
			not isRawImage and Notification.IconColor == nil,
			"NotificationTitle"
		)
		if isRawImage then
			iconNode.Size = UDim2.new(0, 24, 0, 24)
			iconNode.Position = UDim2.new(0.5, 0, 0.5, 0)
			iconNode.AnchorPoint = Vector2.new(0.5, 0.5)
		else
			iconNode.Size = UDim2.new(0, 20, 0, 20)
			iconNode.Position = UDim2.new(0.5, 0, 0.5, 0)
			iconNode.AnchorPoint = Vector2.new(0.5, 0.5)
			if Notification.IconColor and iconNode:FindFirstChild("ImageLabel") then
				iconNode.ImageLabel.ImageColor3 = Notification.IconColor
			end
		end

		appIconFrame = New("Frame", {
			Name = "AppIcon",
			Size = UDim2.new(0, 24, 0, 24),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = 1,
		}, {
			iconNode,
		})
	end

	local initialTimeText = Notification.Time and tostring(Notification.Time) or "now"
	local timeLabel = New("TextLabel", {
		Name = "Timestamp",
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		Text = initialTimeText,
		TextSize = 11,
		TextXAlignment = "Right",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
		ThemeTag = {
			TextColor3 = "NotificationTime",
			TextTransparency = "NotificationTimeTransparency",
		},
	})

	local titleLabel = New("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, -34, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		Text = tostring(Notification.Title),
		TextSize = 13,
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
		RichText = true,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		ThemeTag = {
			TextColor3 = "NotificationTitle",
		},
	})

	local headerRow = New("Frame", {
		Name = "HeaderRow",
		Size = UDim2.new(1, 0, 0, 15),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
	}, {
		titleLabel,
		timeLabel,
	})

	local iconOffset = showIcon and 33 or 0
	local textStack = New("Frame", {
		Name = "TextStack",
		Size = UDim2.new(1, -iconOffset, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		LayoutOrder = 2,
	}, {
		New("UIListLayout", {
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 2),
		}),
		headerRow,
	})

	if hasSubtitle then
		New("TextLabel", {
			Name = "Subtitle",
			AutomaticSize = "Y",
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			Text = tostring(Notification.Subtitle),
			TextSize = 11,
			TextXAlignment = "Left",
			TextWrapped = true,
			RichText = true,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			LayoutOrder = 2,
			ThemeTag = {
				TextColor3 = "NotificationSubtitle",
				TextTransparency = "NotificationSubtitleTransparency",
			},
			Parent = textStack,
		})
	end

	if hasContent then
		New("TextLabel", {
			Name = "Content",
			AutomaticSize = "Y",
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			Text = tostring(Notification.Content),
			TextSize = 12,
			LineHeight = 1.08,
			TextXAlignment = "Left",
			TextWrapped = true,
			RichText = true,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
			LayoutOrder = 3,
			ThemeTag = {
				TextColor3 = "NotificationContent",
				TextTransparency = "NotificationContentTransparency",
			},
			Parent = textStack,
		})
	end

	local hasExplicitProgress = typeof(Config.Progress) == "number"
	local initialProgress = hasExplicitProgress and math.clamp(Config.Progress, 0, 1) or 0
	local progressFill = New("Frame", {
		Name = "ProgressFill",
		Size = UDim2.new(initialProgress, 0, 1, 0),
		BackgroundColor3 = accentColor,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
	})

	local progressTrack = New("Frame", {
		Name = "ProgressTrack",
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = isDark and Color3.new(1, 1, 1) or Color3.new(0, 0, 0),
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		LayoutOrder = 4,
		Visible = hasExplicitProgress,
		Parent = textStack,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
		progressFill,
	})

	if buttonCount > 2 then
		buildInlineActionRow(Notification, textStack, accentColor, isDark, track)
	end

	local rightActionColumn, rightColWidth = nil, 0
	if useRightActionColumn then
		rightActionColumn, rightColWidth = buildMacRightActionColumn(Notification, cornerRadius, accentColor, isDark, track)
	end

	local bodyRow = New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, -rightColWidth, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, 9),
			PaddingBottom = UDim.new(0, 9),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 9),
		}),
		appIconFrame,
		textStack,
	})

	local cardStroke = New("UIStroke", {
		Thickness = 1,
		ThemeTag = {
			Color = "NotificationBorder",
			Transparency = "NotificationBorderTransparency",
		},
	}, {
		New("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.5, 0.32),
				NumberSequenceKeypoint.new(1, 0.55),
			}),
		}),
	})

	local backgroundImg = Notification.Background and New("ImageLabel", {
		Name = "Background",
		Image = Notification.Background,
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		ScaleType = "Crop",
		ImageTransparency = Notification.BackgroundImageTransparency or 0.35,
		ZIndex = 1,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, cornerRadius),
		}),
	}) or nil

	local Card = New("CanvasGroup", {
		Name = "MacOSNotificationCard",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		GroupColor3 = Color3.new(1, 1, 1),
		GroupTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 2,
		ThemeTag = {
			BackgroundColor3 = "Notification",
			BackgroundTransparency = "NotificationTransparency",
		},
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, cornerRadius),
		}),
		New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(232, 232, 238)),
			}),
		}),
		cardStroke,
		backgroundImg,
		bodyRow,
		rightActionColumn,
	})

	local slideOffsetX = preset.SlideDir == 1 and 1.12 or (preset.SlideDir == -1 and -1.12 or 0)
	local slideOffsetY = preset.SlideDir == 0 and (preset.IsBottom and 24 or -24) or 0

	local BannerScale = New("UIScale", {
		Scale = 0.96,
	})

	local BannerShadow = Creator.NewShadow({
		Name = "BannerShadow",
		Size = UDim2.new(1, 26, 1, 24),
		Position = UDim2.new(0.5, 0, 0.5, 4),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 1,
		Transparency = 1,
	})

	local BannerWrapper = New("Frame", {
		Name = "MacOSBannerWrapper",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		Position = UDim2.new(slideOffsetX, 0, 0, slideOffsetY),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		Active = true,
	}, {
		BannerShadow,
		BannerScale,
		Card,
	})

	local MainContainer = New("Frame", {
		Name = "NotificationContainer",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		ClipsDescendants = false,
		Parent = Config.Holder,
	}, {
		BannerWrapper,
	})

	Notification.UIElements.Container = MainContainer
	Notification.UIElements.CanvasGroup = Card
	Notification.UIElements.Main = Card
	Notification.UIElements.Wrapper = BannerWrapper

	local opened = false
	local isHovered = false
	local isDragging = false

	local function disconnectAll()
		for i = #conns, 1, -1 do
			local c = table.remove(conns, i)
			if c then
				pcall(function()
					c:Disconnect()
				end)
			end
		end
	end

	track(BannerWrapper.MouseEnter:Connect(function()
		isHovered = true
	end))
	track(BannerWrapper.MouseLeave:Connect(function()
		isHovered = false
	end))

	-- Horizontal swipe-to-dismiss & click-to-dismiss (no close button clutter)
	local dragStartX = nil
	local activeDragInput = nil
	track(Card.InputBegan:Connect(function(input)
		if Notification.Closed then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragStartX = input.Position.X
			activeDragInput = input
			isDragging = false
		end
	end))

	track(UserInputService.InputChanged:Connect(function(input)
		if not activeDragInput or Notification.Closed then
			return
		end
		if
			input == activeDragInput
			or input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		then
			local dx = input.Position.X - (dragStartX or input.Position.X)
			if math.abs(dx) > 6 then
				isDragging = true
				local allowedDx = preset.SlideDir == 1 and math.max(-14, dx)
					or (preset.SlideDir == -1 and math.min(14, dx) or dx)
				BannerWrapper.Position = UDim2.new(0, allowedDx, 0, 0)
			end
		end
	end))

	track(UserInputService.InputEnded:Connect(function(input)
		if not activeDragInput or input ~= activeDragInput then
			return
		end
		local dx = input.Position.X - (dragStartX or input.Position.X)
		activeDragInput = nil
		dragStartX = nil

		if isDragging then
			isDragging = false
			local shouldDismiss = (preset.SlideDir == 1 and dx > 48)
				or (preset.SlideDir == -1 and dx < -48)
				or (preset.SlideDir == 0 and math.abs(dx) > 55)
			if shouldDismiss and Notification.CanClose then
				Notification:Close()
			else
				Tween(BannerWrapper, 0.22, {
					Position = UDim2.new(0, 0, 0, 0),
				}, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
			end
		else
			if Notification.Callback then
				Creator.SafeCallback(Notification.Callback, Notification)
			end
			if Config.CloseOnClick ~= false and buttonCount == 0 and Notification.CanClose then
				Notification:Close()
			end
		end
	end))

	local function measureHeight()
		local measured = bodyRow.AbsoluteSize.Y
		if measured and measured > 10 then
			return math.max(measured, 44)
		end
		return 48
	end

	track(bodyRow:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if opened and not Notification.Closed then
			local h = measureHeight()
			MainContainer.Size = UDim2.new(1, 0, 0, h)
		end
	end))

	if Creator.OnThemeChange then
		track(Creator:OnThemeChange(function()
			if opened and not Notification.Closed and BannerShadow and BannerShadow.Parent then
				local dark = if Creator.IsThemeDark then Creator.IsThemeDark() else true
				BannerShadow.ImageTransparency = dark and 0.56 or 0.80
			end
		end))
	end

	function Notification:Close()
		if Notification.Closed then
			return
		end
		Notification.Closed = true
		opened = false
		disconnectAll()
		NotificationModule.Notifications[notifIndex] = nil

		Tween(BannerScale, 0.2, { Scale = 0.96 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
		Tween(BannerShadow, 0.18, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(Card, 0.2, { GroupTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(BannerWrapper, 0.24, {
			Position = UDim2.new(slideOffsetX, 0, 0, slideOffsetY),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
		Tween(MainContainer, 0.26, {
			Size = UDim2.new(1, 0, 0, 0),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		task.spawn(function()
			task.wait(0.28)
			if MainContainer and MainContainer.Parent then
				MainContainer:Destroy()
			end
		end)
	end

	function Notification:SetTitle(newTitle)
		Notification.Title = tostring(newTitle or "")
		titleLabel.Text = Notification.Title
	end

	function Notification:SetSubtitle(newSubtitle)
		Notification.Subtitle = tostring(newSubtitle or "")
		local lbl = textStack:FindFirstChild("Subtitle")
		if lbl then
			lbl.Text = Notification.Subtitle
		end
	end
	Notification.SetSubTitle = Notification.SetSubtitle

	function Notification:SetContent(newContent)
		Notification.Content = tostring(newContent or "")
		local lbl = textStack:FindFirstChild("Content")
		if lbl then
			lbl.Text = Notification.Content
		end
	end

	function Notification:SetProgress(ratio)
		local r = math.clamp(tonumber(ratio) or 0, 0, 1)
		progressTrack.Visible = true
		Tween(progressFill, 0.14, {
			Size = UDim2.new(r, 0, 1, 0),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end

	task.spawn(function()
		task.wait()
		if Notification.Closed then
			return
		end

		local targetH = measureHeight()
		Tween(MainContainer, 0.28, {
			Size = UDim2.new(1, 0, 0, targetH),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(BannerWrapper, 0.32, {
			Position = UDim2.new(0, 0, 0, 0),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(BannerScale, 0.3, {
			Scale = 1,
		}, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		local dark = if Creator.IsThemeDark then Creator.IsThemeDark() else true
		Tween(BannerShadow, 0.2, {
			ImageTransparency = dark and 0.56 or 0.80,
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(Card, 0.2, {
			GroupTransparency = 0,
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		opened = true

		local startClock = os.clock()
		local useAutoTimestamp = (Notification.Time == nil)

		if Notification.Duration and Notification.Duration > 0 then
			local remaining = Notification.Duration
			local lastTick = os.clock()

			local hbConn
			hbConn = RunService.Heartbeat:Connect(function()
				if Notification.Closed then
					if hbConn then
						hbConn:Disconnect()
					end
					return
				end

				local now = os.clock()
				local dt = now - lastTick
				lastTick = now

				if useAutoTimestamp then
					local elapsed = now - startClock
					if elapsed >= 45 then
						timeLabel.Text = formatElapsed(elapsed)
					end
				end

				local paused = (Notification.PauseOnHover and isHovered) or isDragging
				if not paused then
					remaining = math.max(0, remaining - dt)
					if remaining <= 0 then
						if hbConn then
							hbConn:Disconnect()
						end
						Notification:Close()
					end
				end
			end)
			track(hbConn)
		elseif useAutoTimestamp then
			task.spawn(function()
				while not Notification.Closed do
					task.wait(15)
					if Notification.Closed or not timeLabel or not timeLabel.Parent then
						break
					end
					timeLabel.Text = formatElapsed(os.clock() - startClock)
				end
			end)
		end
	end)

	return Notification
end

-- Authentic Apple Dynamic Island Capsule (OLED pitch-black #08080A directly on CanvasGroup, zero corner leak!)
local function buildDynamicIslandNotification(Notification, Config, preset, notifIndex)
	local accentColor = Notification.IconColor
		or Creator.GetThemeProperty("Primary", Creator.Theme)
		or Color3.fromHex("#0A84FF")
	local hasSubtitle = Notification.Subtitle ~= nil and tostring(Notification.Subtitle) ~= ""
	local hasContent = Notification.Content ~= nil and tostring(Notification.Content) ~= ""
	local hasButtons = typeof(Notification.Buttons) == "table" and #Notification.Buttons > 0
	local isExpanded = hasButtons or hasSubtitle or (hasContent and #tostring(Notification.Content) > 36)

	local conns = {}
	local function track(conn)
		if conn then
			table.insert(conns, conn)
		end
		return conn
	end

	local titleLen = #tostring(Notification.Title or "")
	local contentLen = hasContent and #tostring(Notification.Content) or 0
	local compactWidth = math.clamp(104 + math.max(titleLen, contentLen) * 6.5, 195, 290)
	local targetWidth = isExpanded and 296 or compactWidth
	local cornerRadius = isExpanded and 20 or 999

	local iconSource = Notification.Icon
		or (Config.Window and Config.Window.Icon)
		or "sparkles"
	local isRawImage = isRawImageAsset(iconSource)
	local iconNode = Creator.Image(
		iconSource,
		tostring(Notification.Title) .. ":" .. tostring(iconSource),
		isRawImage and 99 or 0,
		(Config.Window and Config.Window.Folder) or "Temp",
		"Notification",
		false,
		false
	)
	local badgeSize = isExpanded and 22 or 18
	local iconSize = isExpanded and 18 or 15
	iconNode.Size = isRawImage and UDim2.new(1, 0, 1, 0) or UDim2.new(0, iconSize, 0, iconSize)
	iconNode.Position = UDim2.new(0.5, 0, 0.5, 0)
	iconNode.AnchorPoint = Vector2.new(0.5, 0.5)
	if not isRawImage and iconNode:FindFirstChild("ImageLabel") then
		iconNode.ImageLabel.ImageColor3 = Notification.IconColor or Color3.fromHex("#F5F5F7")
	end

	local leftBadge = New("Frame", {
		Name = "IconBadge",
		Size = UDim2.new(0, badgeSize, 0, badgeSize),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 1,
	}, {
		iconNode,
	})

	-- Sleek right live-activity indicator pill on compact Dynamic Island
	local rightIndicatorWidth = (not isExpanded) and 22 or 0
	local rightIndicator = not isExpanded and New("Frame", {
		Name = "ActivityIndicator",
		Size = UDim2.new(0, 18, 0, 18),
		BackgroundTransparency = 1,
		LayoutOrder = 3,
	}, {
		New("Frame", {
			Size = UDim2.new(0, 14, 0, 14),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = accentColor,
			BackgroundTransparency = 0.82,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(1, 0),
			}),
			New("Frame", {
				Size = UDim2.new(0, 6, 0, 6),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = accentColor,
			}, {
				New("UICorner", {
					CornerRadius = UDim.new(1, 0),
				}),
			}),
		}),
	}) or nil

	local textStack = New("Frame", {
		Name = "TextStack",
		Size = UDim2.new(1, -(badgeSize + rightIndicatorWidth + (isExpanded and 12 or 20)), 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		LayoutOrder = 2,
	}, {
		New("UIListLayout", {
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, isExpanded and 2 or 1),
		}),
		New("TextLabel", {
			Name = "Title",
			AutomaticSize = "Y",
			Size = UDim2.new(1, 0, 0, 0),
			TextWrapped = isExpanded,
			TextTruncate = isExpanded and "None" or "AtEnd",
			TextXAlignment = "Left",
			RichText = true,
			BackgroundTransparency = 1,
			TextSize = 13,
			LayoutOrder = 1,
			TextColor3 = Color3.fromHex("#F5F5F7"),
			Text = tostring(Notification.Title),
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		}),
	})

	if hasSubtitle then
		New("TextLabel", {
			Name = "Subtitle",
			AutomaticSize = "Y",
			Size = UDim2.new(1, 0, 0, 0),
			TextWrapped = true,
			TextXAlignment = "Left",
			RichText = true,
			BackgroundTransparency = 1,
			TextSize = 11,
			LayoutOrder = 2,
			TextColor3 = accentColor,
			Text = tostring(Notification.Subtitle),
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			Parent = textStack,
		})
	end

	if hasContent then
		New("TextLabel", {
			Name = "Content",
			AutomaticSize = "Y",
			Size = UDim2.new(1, 0, 0, 0),
			TextWrapped = isExpanded,
			TextTruncate = isExpanded and "None" or "AtEnd",
			TextXAlignment = "Left",
			RichText = true,
			BackgroundTransparency = 1,
			TextSize = 12,
			LineHeight = 1.12,
			LayoutOrder = 3,
			TextColor3 = Color3.fromHex("#98989F"),
			Text = tostring(Notification.Content),
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			Parent = textStack,
		})
	end

	local hasExplicitProgress = typeof(Config.Progress) == "number"
	local initialProgress = hasExplicitProgress and math.clamp(Config.Progress, 0, 1) or 0
	local progressFill = New("Frame", {
		Name = "ProgressFill",
		Size = UDim2.new(initialProgress, 0, 1, 0),
		BackgroundColor3 = accentColor,
		BorderSizePixel = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
	})

	local progressTrack = New("Frame", {
		Name = "ProgressTrack",
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		LayoutOrder = 4,
		Visible = hasExplicitProgress,
		Parent = textStack,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
		progressFill,
	})

	-- Sleek Dynamic Island capsule action pills
	if hasButtons then
		local ButtonsRow = New("Frame", {
			Name = "Buttons",
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundTransparency = 1,
			LayoutOrder = 5,
			Parent = textStack,
		}, {
			New("UIPadding", {
				PaddingTop = UDim.new(0, 3),
			}),
			New("UIListLayout", {
				FillDirection = "Horizontal",
				Padding = UDim.new(0, 6),
				VerticalAlignment = "Center",
				HorizontalAlignment = "Left",
			}),
		})

		for _, btnCfg in ipairs(Notification.Buttons) do
			local variant = btnCfg.Variant or "Secondary"
			local isPrimary = variant == "Primary"
			local isDestructive = variant == "Destructive"
			local pillColor = isPrimary and accentColor
				or (isDestructive and Color3.fromHex("#FF453A") or Color3.fromHex("#FFFFFF"))
			local pillTrans = (isPrimary or isDestructive) and 0.14 or 0.9

			local pillBtn = New("TextButton", {
				Size = UDim2.new(0, 0, 1, 0),
				AutomaticSize = "X",
				BackgroundColor3 = pillColor,
				BackgroundTransparency = pillTrans,
				AutoButtonColor = false,
				Text = tostring(btnCfg.Title or "OK"),
				TextSize = 11,
				TextColor3 = Color3.fromHex("#F5F5F7"),
				FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
				Parent = ButtonsRow,
			}, {
				New("UICorner", {
					CornerRadius = UDim.new(1, 0),
				}),
				New("UIPadding", {
					PaddingLeft = UDim.new(0, 11),
					PaddingRight = UDim.new(0, 11),
				}),
			})

			track(pillBtn.MouseEnter:Connect(function()
				Tween(pillBtn, 0.12, {
					BackgroundTransparency = (isPrimary or isDestructive) and 0.02 or 0.82,
				}):Play()
			end))
			track(pillBtn.MouseLeave:Connect(function()
				Tween(pillBtn, 0.12, {
					BackgroundTransparency = pillTrans,
				}):Play()
			end))
			track(pillBtn.MouseButton1Click:Connect(function()
				if btnCfg.Callback then
					Creator.SafeCallback(btnCfg.Callback)
				end
				if btnCfg.CloseOnClick ~= false and Notification.Close then
					Notification:Close()
				end
			end))
		end
	end

	local bodyRow = New("Frame", {
		Name = "Body",
		Size = UDim2.new(0, targetWidth, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, isExpanded and 11 or 7),
			PaddingBottom = UDim.new(0, isExpanded and 11 or 7),
			PaddingLeft = UDim.new(0, isExpanded and 12 or 8),
			PaddingRight = UDim.new(0, isExpanded and 12 or 10),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 10),
		}),
		leftBadge,
		textStack,
		rightIndicator,
	})

	local islandScale = New("UIScale", {
		Scale = 0.88,
	})

	local islandStroke = New("UIStroke", {
		Color = Color3.fromHex("#FFFFFF"),
		Transparency = 0.86,
		Thickness = 1,
	})

	local islandCorner = New("UICorner", {
		CornerRadius = UDim.new(0, 999),
	})

	local anchorX = preset.IslandAnchorX or 0.5
	local anchorY = preset.IsBottom and 1 or 0
	local startYOffset = preset.IsBottom and 12 or -12

	-- Pure pitch-black #08080A directly on Main (NO inner un-rounded Frame that could leak corners!)
	local Main = New("CanvasGroup", {
		Name = "DynamicIslandNotification",
		Size = UDim2.new(0, 88, 0, 30),
		Position = UDim2.new(anchorX, 0, anchorY, startYOffset),
		AnchorPoint = Vector2.new(anchorX, anchorY),
		BackgroundColor3 = Color3.fromHex("#08080A"),
		BackgroundTransparency = 0.02,
		GroupColor3 = Color3.new(1, 1, 1),
		GroupTransparency = 1,
		ClipsDescendants = true,
		Active = true,
		ZIndex = 2,
	}, {
		islandCorner,
		islandStroke,
		islandScale,
		bodyRow,
	})

	local IslandShadow = Creator.NewShadow({
		Name = "IslandShadow",
		Size = UDim2.fromOffset(114, 50),
		Position = UDim2.new(anchorX, 0, anchorY, startYOffset),
		AnchorPoint = Vector2.new(anchorX, anchorY),
		ZIndex = 0,
		Transparency = 1,
	})

	local MainContainer = New("Frame", {
		Name = "NotificationContainer",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		ClipsDescendants = false,
		Parent = Config.Holder,
	}, {
		IslandShadow,
		Main,
	})

	Notification.UIElements.Container = MainContainer
	Notification.UIElements.CanvasGroup = Main
	Notification.UIElements.Main = Main

	local opened = false
	local isHovered = false

	track(Main.MouseEnter:Connect(function()
		isHovered = true
		if not Notification.Closed and opened then
			Tween(islandScale, 0.16, { Scale = 1.02 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end))
	track(Main.MouseLeave:Connect(function()
		isHovered = false
		if not Notification.Closed and opened then
			Tween(islandScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end))

	track(Main.InputBegan:Connect(function(input)
		if Notification.Closed then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			if Notification.Callback then
				Creator.SafeCallback(Notification.Callback, Notification)
			end
			if not hasButtons and Notification.CanClose then
				Notification:Close()
			end
		end
	end))

	local function measureTargetHeight()
		local measured = bodyRow.AbsoluteSize.Y
		if measured and measured > 10 then
			return math.max(measured, isExpanded and 54 or 40)
		end
		return isExpanded and 60 or 40
	end

	track(bodyRow:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if opened and not Notification.Closed then
			local h = measureTargetHeight()
			MainContainer.Size = UDim2.new(1, 0, 0, h)
			Main.Size = UDim2.new(0, targetWidth, 0, h)
			IslandShadow.Size = UDim2.fromOffset(targetWidth + 26, h + 20)
		end
	end))

	function Notification:Close()
		if Notification.Closed then
			return
		end
		Notification.Closed = true
		opened = false
		NotificationModule.Notifications[notifIndex] = nil
		for i = #conns, 1, -1 do
			local c = table.remove(conns, i)
			if c then
				pcall(function()
					c:Disconnect()
				end)
			end
		end

		Tween(islandScale, 0.22, { Scale = 0.86 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
		Tween(islandCorner, 0.22, { CornerRadius = UDim.new(0, 999) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
		Tween(IslandShadow, 0.22, {
			Size = UDim2.fromOffset(108, 48),
			Position = UDim2.new(anchorX, 0, anchorY, startYOffset),
			ImageTransparency = 1,
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
		Tween(Main, 0.24, {
			Size = UDim2.new(0, 82, 0, 28),
			Position = UDim2.new(anchorX, 0, anchorY, startYOffset),
			GroupTransparency = 1,
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
		Tween(MainContainer, 0.26, { Size = UDim2.new(1, 0, 0, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		task.spawn(function()
			task.wait(0.28)
			if MainContainer and MainContainer.Parent then
				MainContainer:Destroy()
			end
		end)
	end

	function Notification:SetTitle(newTitle)
		Notification.Title = tostring(newTitle or "")
		local lbl = textStack:FindFirstChild("Title")
		if lbl then
			lbl.Text = Notification.Title
		end
	end

	function Notification:SetSubtitle(newSubtitle)
		Notification.Subtitle = tostring(newSubtitle or "")
		local lbl = textStack:FindFirstChild("Subtitle")
		if lbl then
			lbl.Text = Notification.Subtitle
		end
	end
	Notification.SetSubTitle = Notification.SetSubtitle

	function Notification:SetContent(newContent)
		Notification.Content = tostring(newContent or "")
		local lbl = textStack:FindFirstChild("Content")
		if lbl then
			lbl.Text = Notification.Content
		end
	end

	function Notification:SetProgress(ratio)
		local r = math.clamp(tonumber(ratio) or 0, 0, 1)
		progressTrack.Visible = true
		Tween(progressFill, 0.14, {
			Size = UDim2.new(r, 0, 1, 0),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end

	task.spawn(function()
		task.wait()
		if Notification.Closed then
			return
		end
		local targetHeight = measureTargetHeight()

		Tween(MainContainer, 0.34, { Size = UDim2.new(1, 0, 0, targetHeight) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(islandCorner, 0.34, { CornerRadius = UDim.new(0, cornerRadius) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(Main, 0.38, {
			Size = UDim2.new(0, targetWidth, 0, targetHeight),
			Position = UDim2.new(anchorX, 0, anchorY, 0),
		}, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		Tween(IslandShadow, 0.38, {
			Size = UDim2.fromOffset(targetWidth + 26, targetHeight + 20),
			Position = UDim2.new(anchorX, 0, anchorY, 0),
			ImageTransparency = 0.52,
		}, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		Tween(Main, 0.22, { GroupTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(islandScale, 0.32, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		opened = true

		if Notification.Duration and Notification.Duration > 0 then
			local remaining = Notification.Duration
			local lastTick = os.clock()
			local hbConn
			hbConn = RunService.Heartbeat:Connect(function()
				if Notification.Closed then
					if hbConn then
						hbConn:Disconnect()
					end
					return
				end
				local now = os.clock()
				local dt = now - lastTick
				lastTick = now
				if not (Notification.PauseOnHover and isHovered) then
					remaining = math.max(0, remaining - dt)
					if remaining <= 0 then
						if hbConn then
							hbConn:Disconnect()
						end
						Notification:Close()
					end
				end
			end)
			track(hbConn)
		end
	end)

	return Notification
end

-- Authentic Windows 11 Fluent 2 Toast Notification (Acrylic surface + subtle Glass Oil glaze + 2px live progress)
local WIN11_TOAST_OIL_DARK = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromHex("#F6DDA8")),
	ColorSequenceKeypoint.new(0.36, Color3.fromHex("#D0C1FA")),
	ColorSequenceKeypoint.new(0.70, Color3.fromHex("#9ADDF8")),
	ColorSequenceKeypoint.new(1.0, Color3.fromHex("#F6DDA8")),
})
local WIN11_TOAST_OIL_LIGHT = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromHex("#F3CF86")),
	ColorSequenceKeypoint.new(0.36, Color3.fromHex("#BEAAFA")),
	ColorSequenceKeypoint.new(0.70, Color3.fromHex("#7BCEF5")),
	ColorSequenceKeypoint.new(1.0, Color3.fromHex("#F3CF86")),
})

local function buildWindows11Notification(Notification, Config, preset, notifIndex)
	local isDark = if Creator.IsThemeDark then Creator.IsThemeDark() else true
	local defaultAccent = isDark and Color3.fromHex("#60CDFF") or Color3.fromHex("#0067C0")
	local accentColor = Notification.IconColor or defaultAccent
	local hasSubtitle = Notification.Subtitle ~= nil and tostring(Notification.Subtitle) ~= ""
	local hasContent = Notification.Content ~= nil and tostring(Notification.Content) ~= ""
	local hasButtons = typeof(Notification.Buttons) == "table" and #Notification.Buttons > 0
	local folderName = (Config.Window and Config.Window.Folder) or "Temp"
	local appName = tostring(Config.AppName or (Config.Window and Config.Window.Title) or "WindUI")
	local cornerRadius = 8 -- Fluent 2 borderRadiusXLarge

	local conns = {}
	local function track(conn)
		if conn then
			table.insert(conns, conn)
		end
		return conn
	end

	local function disconnectAll()
		for i = #conns, 1, -1 do
			local c = table.remove(conns, i)
			if c then
				pcall(function()
					if typeof(c) == "table" and c.Disconnect then
						c:Disconnect()
					elseif typeof(c) == "function" then
						c()
					else
						c:Disconnect()
					end
				end)
			end
		end
	end

	-- 14x14 Fluent App Emblem (crisp rounded square with icon or accent tint)
	local appBadge = New("Frame", {
		Name = "AppBadge",
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = accentColor,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		LayoutOrder = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 4) }),
	})

	local iconSource = Notification.Icon or (Config.Window and Config.Window.Icon)
	if iconSource and iconSource ~= "" then
		local isRaw = isRawImageAsset(iconSource)
		local miniIcon = Creator.Image(
			iconSource,
			"Win11Toast:" .. tostring(iconSource),
			isRaw and 4 or 0,
			folderName,
			"Notification",
			false,
			false
		)
		miniIcon.Size = isRaw and UDim2.fromScale(1, 1) or UDim2.fromOffset(10, 10)
		miniIcon.Position = UDim2.fromScale(0.5, 0.5)
		miniIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		if not isRaw and miniIcon:FindFirstChild("ImageLabel") then
			miniIcon.ImageLabel.ImageColor3 = isDark and Color3.fromHex("#0E1116") or Color3.fromHex("#FFFFFF")
		end
		miniIcon.Parent = appBadge
	end

	local initialTimeText = Notification.Time and tostring(Notification.Time) or "now"
	local metaLabel = New("TextLabel", {
		Name = "AppMeta",
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = appName .. "  ·  " .. initialTimeText,
		TextSize = 11,
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextColor3 = isDark and Color3.fromHex("#A8AEB8") or Color3.fromHex("#5D6169"),
		LayoutOrder = 2,
	})

	local leftMeta = New("Frame", {
		Name = "LeftMeta",
		Size = UDim2.new(1, -28, 1, 0),
		BackgroundTransparency = 1,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 7),
		}),
		appBadge,
		metaLabel,
	})

	-- Native vector Fluent ✕ Dismiss Button (zero Unicode font tofu!)
	local dismissBars = {}
	local dismissBtn = New("TextButton", {
		Name = "DismissButton",
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.new(1, 2, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = isDark and Color3.new(1, 1, 1) or Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Visible = Notification.CanClose,
		ZIndex = 6,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 4) }),
	})

	for _, rot in ipairs({ 45, -45 }) do
		local bar = New("Frame", {
			Name = "CloseBar_" .. tostring(rot),
			Size = UDim2.fromOffset(10, 1.25),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Rotation = rot,
			BackgroundColor3 = isDark and Color3.fromHex("#B4B8C2") or Color3.fromHex("#5D6169"),
			BorderSizePixel = 0,
			Parent = dismissBtn,
		})
		table.insert(dismissBars, bar)
	end

	track(dismissBtn.MouseEnter:Connect(function()
		Tween(dismissBtn, 0.10, { BackgroundTransparency = isDark and 0.91 or 0.93 }):Play()
		for _, bar in ipairs(dismissBars) do
			bar.BackgroundColor3 = isDark and Color3.fromHex("#FFFFFF") or Color3.fromHex("#1A1A1A")
		end
	end))
	track(dismissBtn.MouseLeave:Connect(function()
		Tween(dismissBtn, 0.10, { BackgroundTransparency = 1 }):Play()
		for _, bar in ipairs(dismissBars) do
			bar.BackgroundColor3 = isDark and Color3.fromHex("#B4B8C2") or Color3.fromHex("#5D6169")
		end
	end))
	track(dismissBtn.MouseButton1Click:Connect(function()
		if Notification.Close then
			Notification:Close()
		end
	end))

	local headerRow = New("Frame", {
		Name = "ToastHeader",
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
	}, {
		leftMeta,
		dismissBtn,
	})

	local titleLabel = New("TextLabel", {
		Name = "Title",
		AutomaticSize = "Y",
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		Text = tostring(Notification.Title),
		TextSize = 13,
		TextXAlignment = "Left",
		TextWrapped = true,
		RichText = true,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		TextColor3 = isDark and Color3.fromHex("#F5F5F7") or Color3.fromHex("#1A1A1A"),
		LayoutOrder = 2,
	})

	local bodyStack = New("Frame", {
		Name = "ToastBody",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, 10),
			PaddingBottom = UDim.new(0, 11),
			PaddingLeft = UDim.new(0, 13),
			PaddingRight = UDim.new(0, 13),
		}),
		New("UIListLayout", {
			FillDirection = "Vertical",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 4),
		}),
		headerRow,
		titleLabel,
	})

	local subtitleLabel = nil
	if hasSubtitle then
		subtitleLabel = New("TextLabel", {
			Name = "Subtitle",
			AutomaticSize = "Y",
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			Text = tostring(Notification.Subtitle),
			TextSize = 11,
			TextXAlignment = "Left",
			TextWrapped = true,
			RichText = true,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			TextColor3 = accentColor,
			LayoutOrder = 3,
			Parent = bodyStack,
		})
	end

	local contentLabel = nil
	if hasContent then
		contentLabel = New("TextLabel", {
			Name = "Content",
			AutomaticSize = "Y",
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			Text = tostring(Notification.Content),
			TextSize = 12,
			LineHeight = 1.16,
			TextXAlignment = "Left",
			TextWrapped = true,
			RichText = true,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
			TextColor3 = isDark and Color3.fromHex("#C4C8D0") or Color3.fromHex("#555860"),
			LayoutOrder = 4,
			Parent = bodyStack,
		})
	end

	-- Fluent 2 Action Buttons Row (4px borderRadiusMedium, crisp Fluent hover/stroke)
	local fluentBtnRefs = {}
	if hasButtons then
		local btnCount = #Notification.Buttons
		local buttonsRow = New("Frame", {
			Name = "Buttons",
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundTransparency = 1,
			LayoutOrder = 5,
			Parent = bodyStack,
		}, {
			New("UIPadding", { PaddingTop = UDim.new(0, 4) }),
			New("UIListLayout", {
				FillDirection = "Horizontal",
				HorizontalAlignment = "Left",
				VerticalAlignment = "Center",
				SortOrder = "LayoutOrder",
				Padding = UDim.new(0, 6),
			}),
		})

		local equalScale = btnCount > 0 and (1 / btnCount) or 1
		local gapTotal = math.max(0, btnCount - 1) * 6
		local offsetPer = math.floor(gapTotal / math.max(1, btnCount))

		for idx, btnCfg in ipairs(Notification.Buttons) do
			local variant = btnCfg.Variant or (idx == 1 and "Primary" or "Secondary")
			local isPrimary = variant == "Primary"
			local isDestructive = variant == "Destructive"

			local bgCol = isPrimary and accentColor
				or (isDestructive and Color3.fromHex("#E81123") or (isDark and Color3.fromHex("#FFFFFF") or Color3.fromHex("#000000")))
			local bgT = (isPrimary or isDestructive) and 0.04 or (isDark and 0.92 or 0.95)
			local txtCol = isPrimary and (isDark and Color3.fromHex("#0D1117") or Color3.fromHex("#FFFFFF"))
				or (isDestructive and Color3.fromHex("#FFFFFF") or (isDark and Color3.fromHex("#F5F5F7") or Color3.fromHex("#1A1A1A")))

			local btnStroke = New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = isDark and Color3.new(1, 1, 1) or Color3.new(0, 0, 0),
				Transparency = (isPrimary or isDestructive) and 1 or (isDark and 0.88 or 0.86),
			})

			local actionBtn = New("TextButton", {
				Name = "FluentAction_" .. tostring(idx),
				Size = UDim2.new(equalScale, -offsetPer, 1, 0),
				BackgroundColor3 = bgCol,
				BackgroundTransparency = bgT,
				BorderSizePixel = 0,
				AutoButtonColor = false,
				Text = tostring(btnCfg.Title or "OK"),
				TextSize = 11,
				TextTruncate = "AtEnd",
				TextColor3 = txtCol,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
				LayoutOrder = idx,
				Parent = buttonsRow,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 4) }),
				btnStroke,
			})

			table.insert(fluentBtnRefs, {
				Btn = actionBtn,
				Stroke = btnStroke,
				Primary = isPrimary,
				Destructive = isDestructive,
			})

			track(actionBtn.MouseEnter:Connect(function()
				local hoverT = (isPrimary or isDestructive) and 0.14 or (isDark and 0.87 or 0.91)
				Tween(actionBtn, 0.10, { BackgroundTransparency = hoverT }):Play()
			end))
			track(actionBtn.MouseLeave:Connect(function()
				Tween(actionBtn, 0.10, { BackgroundTransparency = bgT }):Play()
			end))
			track(actionBtn.MouseButton1Click:Connect(function()
				if btnCfg.Callback then
					Creator.SafeCallback(btnCfg.Callback)
				end
				if btnCfg.CloseOnClick ~= false and Notification.Close then
					Notification:Close()
				end
			end))
		end
	end

	-- 2px Fluent 2 bottom progress track (live countdown or explicit progress)
	local hasExplicitProgress = typeof(Config.Progress) == "number"
	local showAutoCountdown = (not hasExplicitProgress) and (Notification.Duration ~= nil and Notification.Duration > 0)
	local initialProgress = hasExplicitProgress and math.clamp(Config.Progress, 0, 1) or (showAutoCountdown and 1 or 0)

	local progressFill = New("Frame", {
		Name = "ProgressFill",
		Size = UDim2.new(initialProgress, 0, 1, 0),
		BackgroundColor3 = accentColor,
		BorderSizePixel = 0,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	local progressTrack = New("Frame", {
		Name = "ProgressTrack",
		Size = UDim2.new(1, -26, 0, 2),
		Position = UDim2.new(0, 13, 1, -5),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = isDark and Color3.new(1, 1, 1) or Color3.new(0, 0, 0),
		BackgroundTransparency = 0.90,
		BorderSizePixel = 0,
		Visible = hasExplicitProgress or showAutoCountdown,
		ZIndex = 4,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		progressFill,
	})

	-- Whisper-soft animated pearlescent Glass Oil surface sheen matching Win11 NavBar
	local oilGrad = New("UIGradient", {
		Name = "Win11ToastOilGrad",
		Rotation = 28,
		Color = isDark and WIN11_TOAST_OIL_DARK or WIN11_TOAST_OIL_LIGHT,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, isDark and 0.89 or 0.91),
			NumberSequenceKeypoint.new(0.45, isDark and 0.95 or 0.96),
			NumberSequenceKeypoint.new(1.0, isDark and 0.91 or 0.93),
		}),
	})
	local oilSheen = New("Frame", {
		Name = "Win11ToastOilSheen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, cornerRadius) }),
		oilGrad,
	})

	local cardStroke = New("UIStroke", {
		Name = "FluentToastStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = isDark and Color3.fromHex("#FFFFFF") or Color3.fromHex("#D1D1D1"),
		Transparency = isDark and 0.88 or 0.16,
	})

	local toastScale = New("UIScale", { Scale = 0.96 })

	local Card = New("CanvasGroup", {
		Name = "Windows11ToastCard",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = isDark and Color3.fromHex("#242426") or Color3.fromHex("#F9F9FA"),
		BackgroundTransparency = isDark and 0.05 or 0.03,
		GroupColor3 = Color3.new(1, 1, 1),
		GroupTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, cornerRadius) }),
		cardStroke,
		oilSheen,
		bodyStack,
		progressTrack,
	})

	local ToastShadow = Creator.NewShadow({
		Name = "ToastShadow",
		Size = UDim2.new(1, 24, 1, 22),
		Position = UDim2.new(0.5, 0, 0.5, 4),
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 0,
		Transparency = 1,
	})

	local slideOffsetX = preset.SlideDir ~= 0 and (preset.SlideDir * 1.10) or 0
	local slideOffsetY = preset.SlideDir == 0 and (preset.IsBottom and 28 or -28) or 0

	local ToastWrapper = New("Frame", {
		Name = "ToastWrapper",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(slideOffsetX, 0, 0, slideOffsetY),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
	}, {
		toastScale,
		ToastShadow,
		Card,
	})

	local MainContainer = New("Frame", {
		Name = "NotificationContainer",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		ClipsDescendants = false,
		Parent = Config.Holder,
	}, {
		ToastWrapper,
	})

	Notification.UIElements.Container = MainContainer
	Notification.UIElements.CanvasGroup = Card
	Notification.UIElements.Main = Card
	Notification.UIElements.DismissButton = dismissBtn
	Notification.UIElements.ProgressTrack = progressTrack
	Notification.UIElements.ProgressFill = progressFill
	Notification.UIElements.OilSheen = oilSheen
	Notification.UIElements.OilGrad = oilGrad

	local function refreshToastTheme()
		if Notification.Closed then
			return
		end
		isDark = if Creator.IsThemeDark then Creator.IsThemeDark() else true
		local effAccent = Notification.IconColor or (isDark and Color3.fromHex("#60CDFF") or Color3.fromHex("#0067C0"))
		Card.BackgroundColor3 = isDark and Color3.fromHex("#242426") or Color3.fromHex("#F9F9FA")
		Card.BackgroundTransparency = isDark and 0.05 or 0.03
		cardStroke.Color = isDark and Color3.fromHex("#FFFFFF") or Color3.fromHex("#D1D1D1")
		cardStroke.Transparency = isDark and 0.88 or 0.16
		oilGrad.Color = isDark and WIN11_TOAST_OIL_DARK or WIN11_TOAST_OIL_LIGHT
		appBadge.BackgroundColor3 = effAccent
		metaLabel.TextColor3 = isDark and Color3.fromHex("#A8AEB8") or Color3.fromHex("#5D6169")
		titleLabel.TextColor3 = isDark and Color3.fromHex("#F5F5F7") or Color3.fromHex("#1A1A1A")
		if subtitleLabel then
			subtitleLabel.TextColor3 = effAccent
		end
		if contentLabel then
			contentLabel.TextColor3 = isDark and Color3.fromHex("#C4C8D0") or Color3.fromHex("#555860")
		end
		progressTrack.BackgroundColor3 = isDark and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
		progressFill.BackgroundColor3 = effAccent
		dismissBtn.BackgroundColor3 = isDark and Color3.new(1, 1, 1) or Color3.new(0, 0, 0)
		for _, bar in ipairs(dismissBars) do
			bar.BackgroundColor3 = isDark and Color3.fromHex("#B4B8C2") or Color3.fromHex("#5D6169")
		end
	end

	if Creator.OnThemeChange then
		track(Creator:OnThemeChange(refreshToastTheme))
	end

	local opened = false
	local isHovered = false
	local isDragging = false
	local dragStart = nil
	local dragStartX = 0
	local manualProgressOverride = hasExplicitProgress

	local function measureHeight()
		local measured = bodyStack.AbsoluteSize.Y
		if measured and measured > 12 then
			return math.max(measured + 6, 68)
		end
		local est = 58
		if hasSubtitle then
			est = est + 16
		end
		if hasContent then
			local lines = math.max(1, math.ceil(#tostring(Notification.Content) / 38))
			est = est + (lines * 15)
		end
		if hasButtons then
			est = est + 34
		end
		return math.max(est, 68)
	end

	track(bodyStack:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if opened and not Notification.Closed then
			MainContainer.Size = UDim2.new(1, 0, 0, measureHeight())
		end
	end))

	track(Card.MouseEnter:Connect(function()
		isHovered = true
	end))
	track(Card.MouseLeave:Connect(function()
		isHovered = false
	end))

	track(Card.InputBegan:Connect(function(input)
		if Notification.Closed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragStart = input.Position
			dragStartX = ToastWrapper.Position.X.Offset
			isDragging = true
		end
	end))

	track(UserInputService.InputChanged:Connect(function(input)
		if not isDragging or Notification.Closed or not dragStart then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			local dx = input.Position.X - dragStart.X
			ToastWrapper.Position = UDim2.new(0, dragStartX + dx, 0, 0)
			Card.GroupTransparency = math.clamp(math.abs(dx) / 170, 0, 0.72)
		end
	end))

	track(UserInputService.InputEnded:Connect(function(input)
		if not isDragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			isDragging = false
			local dx = dragStart and (input.Position.X - dragStart.X) or 0
			dragStart = nil
			if Notification.Closed then
				return
			end
			if math.abs(dx) >= 72 and Notification.CanClose then
				Notification:Close()
			else
				if math.abs(dx) < 6 and Notification.Callback then
					Creator.SafeCallback(Notification.Callback, Notification)
				end
				Tween(ToastWrapper, 0.18, { Position = UDim2.new(0, 0, 0, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(Card, 0.18, { GroupTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
		end
	end))

	function Notification:Close()
		if Notification.Closed then
			return
		end
		Notification.Closed = true
		opened = false
		disconnectAll()
		NotificationModule.Notifications[notifIndex] = nil

		Tween(toastScale, 0.18, { Scale = 0.96 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
		Tween(ToastShadow, 0.16, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(Card, 0.18, { GroupTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(ToastWrapper, 0.22, {
			Position = UDim2.new(slideOffsetX, 0, 0, slideOffsetY),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
		Tween(MainContainer, 0.24, {
			Size = UDim2.new(1, 0, 0, 0),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		task.spawn(function()
			task.wait(0.26)
			if MainContainer and MainContainer.Parent then
				MainContainer:Destroy()
			end
		end)
	end

	function Notification:SetTitle(newTitle)
		Notification.Title = tostring(newTitle or "")
		titleLabel.Text = Notification.Title
	end

	function Notification:SetSubtitle(newSubtitle)
		Notification.Subtitle = tostring(newSubtitle or "")
		if subtitleLabel then
			subtitleLabel.Text = Notification.Subtitle
		end
	end
	Notification.SetSubTitle = Notification.SetSubtitle

	function Notification:SetContent(newContent)
		Notification.Content = tostring(newContent or "")
		if contentLabel then
			contentLabel.Text = Notification.Content
		end
	end

	function Notification:SetProgress(ratio)
		manualProgressOverride = true
		local r = math.clamp(tonumber(ratio) or 0, 0, 1)
		progressTrack.Visible = true
		Tween(progressFill, 0.14, {
			Size = UDim2.new(r, 0, 1, 0),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end

	task.spawn(function()
		task.wait()
		if Notification.Closed then
			return
		end

		local targetH = measureHeight()
		Tween(MainContainer, 0.24, { Size = UDim2.new(1, 0, 0, targetH) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(ToastWrapper, 0.26, { Position = UDim2.new(0, 0, 0, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(toastScale, 0.24, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(ToastShadow, 0.20, { ImageTransparency = isDark and 0.56 or 0.84 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(Card, 0.20, { GroupTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		opened = true

		local startClock = os.clock()
		local useAutoTimestamp = (Notification.Time == nil)
		local totalDuration = (Notification.Duration and Notification.Duration > 0) and Notification.Duration or nil
		local remaining = totalDuration or 0
		local lastTick = os.clock()
		local toastOilAngle = 28

		local hbConn
		hbConn = RunService.Heartbeat:Connect(function(stepDt)
			if Notification.Closed then
				if hbConn then
					hbConn:Disconnect()
				end
				return
			end

			local now = os.clock()
			local dt = math.clamp(
				(type(stepDt) == "number" and stepDt > 0) and stepDt or (now - lastTick),
				0.001,
				0.1
			)
			lastTick = now

			-- Gentle pearlescent oil shimmer on the toast surface
			toastOilAngle = (toastOilAngle + dt * 24) % 360
			oilGrad.Rotation = toastOilAngle

			if useAutoTimestamp then
				local elapsed = now - startClock
				if elapsed >= 45 then
					metaLabel.Text = appName .. "  ·  " .. formatElapsed(elapsed)
				end
			end

			if totalDuration then
				local paused = (Notification.PauseOnHover and isHovered) or isDragging
				if not paused then
					remaining = math.max(0, remaining - dt)
					if not manualProgressOverride then
						progressFill.Size = UDim2.new(math.clamp(remaining / totalDuration, 0, 1), 0, 1, 0)
					end
					if remaining <= 0 then
						if hbConn then
							hbConn:Disconnect()
						end
						Notification:Close()
					end
				end
			end
		end)
		track(hbConn)
	end)

	return Notification
end

function NotificationModule.New(Config)
	Config = Config or {}
	local typePreset = Config.Type and NOTIFICATION_TYPES[Config.Type] or nil
	local rawPos = Config.Position or (NotificationModule.Holder and NotificationModule.Holder.PositionName) or "TopRight"
	local posName = resolvePositionName(rawPos) or "TopRight"
	local preset = POSITION_PRESETS[posName] or POSITION_PRESETS.TopRight

	local holderStyle = NotificationModule.Holder and NotificationModule.Holder.StyleName or "MacOS"
	local requestedStyle = resolveStyleName(Config.Style)
	local resolvedStyle
	if Config.DynamicIsland == true or requestedStyle == "DynamicIsland" then
		resolvedStyle = "DynamicIsland"
	elseif requestedStyle == "Windows11" then
		resolvedStyle = "Windows11"
	elseif requestedStyle == "MacOS" then
		resolvedStyle = "MacOS"
	elseif Config.DynamicIsland ~= false and holderStyle == "DynamicIsland" then
		resolvedStyle = "DynamicIsland"
	elseif holderStyle == "Windows11" then
		resolvedStyle = "Windows11"
	else
		resolvedStyle = "MacOS"
	end

	local useDynamicIsland = (resolvedStyle == "DynamicIsland")
	local useWindows11 = (resolvedStyle == "Windows11")

	local Notification = {
		Title = Config.Title or (Config.AppName or "Notification"),
		Subtitle = Config.Subtitle or Config.SubTitle or nil,
		Content = Config.Content or Config.Desc or nil,
		Time = Config.Time or nil,
		Type = Config.Type,
		Position = posName,
		Style = resolvedStyle,
		IsDynamicIsland = useDynamicIsland,
		IsWindows11 = useWindows11,
		Icon = Config.Icon or (typePreset and typePreset.Icon) or nil,
		IconColor = Config.IconColor or (typePreset and typePreset.Color) or nil,
		IconThemed = Config.IconThemed,
		Background = Config.Background,
		BackgroundImageTransparency = Config.BackgroundImageTransparency,
		Duration = Config.Duration ~= nil and Config.Duration or 5,
		Buttons = Config.Buttons or {},
		CanClose = Config.CanClose ~= false,
		PauseOnHover = Config.PauseOnHover ~= false,
		ShowProgress = typeof(Config.Progress) == "number",
		Callback = Config.OnClick or Config.Callback,
		UIElements = {},
		Closed = false,
	}

	NotificationModule.NotificationIndex = NotificationModule.NotificationIndex + 1
	local idx = NotificationModule.NotificationIndex
	NotificationModule.Notifications[idx] = Notification

	if useDynamicIsland then
		return buildDynamicIslandNotification(Notification, Config, preset, idx)
	elseif useWindows11 then
		return buildWindows11Notification(Notification, Config, preset, idx)
	end
	return buildMacOSBannerNotification(Notification, Config, preset, idx)
end

return NotificationModule
