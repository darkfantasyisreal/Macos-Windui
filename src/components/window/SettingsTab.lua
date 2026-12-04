local SettingsTab = {}

local Creator = require("../../modules/Creator")
local CursorModule = require("../ui/Cursor")
local ToggleUI = require("../ui/Toggle")
local New = Creator.New
local Tween = Creator.Tween

local function resolveColor(themeTable, key, fallback)
	if typeof(themeTable) == "table" then
		local v = themeTable[key]
		if typeof(v) == "Color3" then
			return v
		elseif typeof(v) == "table" and v.Color and typeof(v.Color) == "ColorSequence" then
			local kp = v.Color.Keypoints
			if kp and kp[1] then
				return kp[1].Value
			end
		elseif type(v) == "string" and string.sub(v, 1, 1) == "#" then
			local ok, parsed = pcall(Color3.fromHex, v)
			if ok then
				return parsed
			end
		end
	end
	return fallback
end

local function isColorLight(c)
	if typeof(c) ~= "Color3" then
		return false
	end
	return (0.299 * c.R + 0.587 * c.G + 0.114 * c.B) > 0.56
end

local function getThemePalette(themeTable)
	local bg = resolveColor(themeTable, "WindowBackground", resolveColor(themeTable, "Background", Color3.fromHex("#1E1F24")))
	local light = isColorLight(bg)
	local sidebar = resolveColor(themeTable, "Sidebar", light and Color3.fromHex("#ECEEF3") or Color3.fromHex("#18191E"))
	local elem = resolveColor(themeTable, "ElementBackground", light and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2A2B32"))
	local accent = resolveColor(themeTable, "Primary", resolveColor(themeTable, "Toggle", resolveColor(themeTable, "Accent", Color3.fromHex("#0A84FF"))))
	local toggle = resolveColor(themeTable, "Toggle", Color3.fromHex("#30D158"))
	local text = resolveColor(themeTable, "Text", light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F5F5F7"))
	local border = resolveColor(themeTable, "WindowBorder", light and Color3.fromHex("#C8CBD4") or Color3.fromHex("#42444E"))
	return {
		Bg = bg,
		Light = light,
		Sidebar = sidebar,
		Element = elem,
		Accent = accent,
		Toggle = toggle,
		Text = text,
		Border = border,
	}
end

local function isCurrentLight()
	if Creator.IsThemeDark then
		return not Creator.IsThemeDark(Creator.Theme)
	end
	local name = string.lower(tostring(Creator.Theme or ""))
	return string.find(name, "light", 1, true) ~= nil
end

local function getCurrentAccent()
	local p = Creator.GetThemeProperty and Creator.GetThemeProperty("Primary", Creator.Theme)
	if typeof(p) == "Color3" then
		return p
	end
	local t = Creator.GetThemeProperty and Creator.GetThemeProperty("Toggle", Creator.Theme)
	if typeof(t) == "Color3" then
		return t
	end
	return Color3.fromHex("#0A84FF")
end

local function getSectionContentParent(section)
	if section and section.ElementFrame then
		local outline = section.ElementFrame:FindFirstChild("Outline")
		local content = outline and outline:FindFirstChild("Content")
		if content then
			return content
		end
	end
	return nil
end

local function makePreviewWrapper(parent, name, heightPx)
	local wrap = New("Frame", {
		Name = name,
		Size = UDim2.new(1, 0, 0, heightPx),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = -10,
		Parent = parent,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 10),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}),
	})
	-- Subtle 1px macOS inset divider beneath the visual preview strip
	New("Frame", {
		Name = "PreviewDivider",
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, 9),
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		ThemeTag = {
			BackgroundColor3 = "WindowDivider",
		},
		Parent = wrap,
	})
	return wrap
end

-- =========================================================================
-- 1. APPEARANCE & LIVE DISPLAY THEME PREVIEW GALLERY + TAHOE LIQUID TOGGLE
-- =========================================================================
local function buildAppearanceSection(tab, Window, WindUI, Options, registerRefresh)
	local uiSection = tab:Section({
		Title = Options.AppearanceTitle or "Appearance & Theme",
		Opened = true,
	})

	local allThemesMap = WindUI:GetThemes() or {}
	local preferredOrder = {
		"MacOS",
		"MacOSLight",
		"Windows11",
		"Windows11Light",
		"Midnight",
		"Crimson",
		"Emerald",
		"Indigo",
		"Violet",
		"Rose",
		"Amber",
		"Sky",
		"Dark",
		"Light",
	}
	local seen = {}
	local orderedThemes = {}
	for _, name in ipairs(preferredOrder) do
		if allThemesMap[name] then
			table.insert(orderedThemes, name)
			seen[name] = true
		end
	end
	local extras = {}
	for name in pairs(allThemesMap) do
		if not seen[name] then
			table.insert(extras, name)
		end
	end
	table.sort(extras)
	for _, name in ipairs(extras) do
		table.insert(orderedThemes, name)
	end

	local themeDropdown = nil
	local cardRefs = {}

	local contentParent = getSectionContentParent(uiSection)
	if contentParent and Options.ShowThemePreview ~= false then
		local wrap = makePreviewWrapper(contentParent, "ThemeDisplayPreview", 104)
		local CARD_W, CARD_H, CARD_GAP = 94, 82, 8
		local totalW = #orderedThemes * CARD_W + math.max(0, #orderedThemes - 1) * CARD_GAP + 4

		local scroller = New("ScrollingFrame", {
			Name = "ThemeCardsScroll",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(totalW, 0),
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 2,
			ScrollBarImageTransparency = 0.65,
			ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
			ClipsDescendants = true,
			Parent = wrap,
		}, {
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				HorizontalAlignment = Enum.HorizontalAlignment.Left,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, CARD_GAP),
			}),
			New("UIPadding", {
				PaddingLeft = UDim.new(0, 2),
				PaddingRight = UDim.new(0, 2),
			}),
		})

		for idx, tName in ipairs(orderedThemes) do
			local pal = getThemePalette(allThemesMap[tName])
			local wallBg = pal.Light and pal.Bg:Lerp(Color3.fromHex("#DCE4F4"), 0.45)
				or pal.Bg:Lerp(pal.Accent, 0.14):Lerp(Color3.fromHex("#0A0B0F"), 0.35)

			local stroke = New("UIStroke", {
				Name = "SelectRing",
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = pal.Border,
				Transparency = 0.65,
			})

			local cardBtn = New("TextButton", {
				Name = "ThemeCard_" .. tName,
				Size = UDim2.fromOffset(CARD_W, CARD_H),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = idx,
				Parent = scroller,
			})

			local display = New("Frame", {
				Name = "MiniDisplay",
				Size = UDim2.fromOffset(CARD_W - 2, 58),
				Position = UDim2.fromOffset(1, 2),
				BackgroundColor3 = wallBg,
				BorderSizePixel = 0,
				ClipsDescendants = true,
				Parent = cardBtn,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 8) }),
				stroke,
				New("UIGradient", {
					Rotation = 135,
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
						ColorSequenceKeypoint.new(1, Color3.fromRGB(205, 212, 226)),
					}),
				}),
			})

			-- Miniature macOS window inside the wallpaper display
			local miniWin = New("Frame", {
				Name = "MiniWin",
				Size = UDim2.fromOffset(74, 42),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = pal.Bg,
				BorderSizePixel = 0,
				ClipsDescendants = true,
				Parent = display,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 5) }),
				New("UIStroke", {
					Thickness = 1,
					Color = pal.Border,
					Transparency = 0.58,
				}),
			})

			-- Mini Sidebar + 3 macOS Traffic Lights
			New("Frame", {
				Name = "MiniSidebar",
				Size = UDim2.new(0, 20, 1, 0),
				BackgroundColor3 = pal.Sidebar,
				BorderSizePixel = 0,
				Parent = miniWin,
			}, {
				New("Frame", {
					Size = UDim2.fromOffset(3, 3),
					Position = UDim2.fromOffset(4, 4),
					BackgroundColor3 = Color3.fromHex("#FF5F57"),
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				New("Frame", {
					Size = UDim2.fromOffset(3, 3),
					Position = UDim2.fromOffset(8, 4),
					BackgroundColor3 = Color3.fromHex("#FEBC2E"),
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				New("Frame", {
					Size = UDim2.fromOffset(3, 3),
					Position = UDim2.fromOffset(12, 4),
					BackgroundColor3 = Color3.fromHex("#28C840"),
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				-- Active tab pill in sidebar
				New("Frame", {
					Size = UDim2.fromOffset(14, 4),
					Position = UDim2.fromOffset(3, 12),
					BackgroundColor3 = pal.Accent,
					BackgroundTransparency = 0.15,
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(0, 2) }) }),
				New("Frame", {
					Size = UDim2.fromOffset(11, 3),
					Position = UDim2.fromOffset(3, 19),
					BackgroundColor3 = pal.Text,
					BackgroundTransparency = 0.72,
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(0, 2) }) }),
			})

			-- Mini Content Row + Live Accent Toggle Pill
			local miniRow = New("Frame", {
				Name = "MiniRow",
				Size = UDim2.fromOffset(46, 12),
				Position = UDim2.fromOffset(24, 10),
				BackgroundColor3 = pal.Element,
				BorderSizePixel = 0,
				Parent = miniWin,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 3) }),
				New("Frame", {
					Size = UDim2.fromOffset(20, 3),
					Position = UDim2.new(0, 4, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = pal.Text,
					BackgroundTransparency = 0.55,
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				New("Frame", {
					Size = UDim2.fromOffset(12, 6),
					Position = UDim2.new(1, -3, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					BackgroundColor3 = pal.Toggle,
					BorderSizePixel = 0,
				}, {
					New("UICorner", { CornerRadius = UDim.new(1, 0) }),
					New("Frame", {
						Size = UDim2.fromOffset(4, 4),
						Position = UDim2.new(1, -1, 0.5, 0),
						AnchorPoint = Vector2.new(1, 0.5),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BorderSizePixel = 0,
					}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				}),
			})
			local _ = miniRow

			New("Frame", {
				Name = "MiniRow2",
				Size = UDim2.fromOffset(46, 11),
				Position = UDim2.fromOffset(24, 25),
				BackgroundColor3 = pal.Element,
				BorderSizePixel = 0,
				Parent = miniWin,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 3) }),
				New("Frame", {
					Size = UDim2.fromOffset(28, 3),
					Position = UDim2.new(0, 4, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = pal.Accent,
					BackgroundTransparency = 0.25,
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			})

			local label = New("TextLabel", {
				Name = "ThemeLabel",
				Size = UDim2.new(1, -2, 0, 16),
				Position = UDim2.fromOffset(1, 64),
				BackgroundTransparency = 1,
				Text = tName,
				TextSize = 10,
				TextTruncate = Enum.TextTruncate.AtEnd,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				ThemeTag = { TextColor3 = "Text" },
				TextTransparency = 0.28,
				Parent = cardBtn,
			})

			cardRefs[tName] = { Stroke = stroke, Label = label, Palette = pal, Button = cardBtn }

			Creator.AddSignal(cardBtn.MouseButton1Click, function()
				WindUI:SetTheme(tName)
				if themeDropdown and themeDropdown.Select then
					pcall(function()
						themeDropdown:Select(tName, true)
					end)
				end
			end)
		end
	end

	local function refreshThemeCards()
		local cur = WindUI:GetCurrentTheme()
		local accent = getCurrentAccent()
		for tName, ref in pairs(cardRefs) do
			local selected = (tName == cur)
			ref.Stroke.Thickness = selected and 2 or 1
			ref.Stroke.Color = selected and accent or ref.Palette.Border
			ref.Stroke.Transparency = selected and 0.02 or 0.66
			ref.Label.FontFace = Font.new(Creator.Font, selected and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium)
			ref.Label.TextTransparency = selected and 0 or 0.34
		end
	end
	refreshThemeCards()
	registerRefresh("Theme", refreshThemeCards)

	local sortedNames = {}
	for _, n in ipairs(orderedThemes) do
		table.insert(sortedNames, n)
	end
	table.sort(sortedNames)

	themeDropdown = uiSection:Dropdown({
		Title = "Theme",
		Values = sortedNames,
		Value = WindUI:GetCurrentTheme(),
		Flag = Options.ThemeFlag or "_WindUI_Theme",
		Callback = function(selected)
			WindUI:SetTheme(selected)
			refreshThemeCards()
		end,
	})

	uiSection:Segmented({
		Title = "Toggle Style",
		Desc = "Switch between Glass and Classic toggle styles",
		Values = { "Glass", "Classic" },
		Value = ToggleUI.GetGlobalStyle() == "Classic" and "Classic" or "Glass",
		Flag = Options.ToggleStyleFlag or "_WindUI_ToggleStyle",
		Callback = function(style)
			ToggleUI.SetGlobalStyle(style)
		end,
	})

	uiSection:Toggle({
		Title = "Transparent Background",
		Value = WindUI:GetTransparency(),
		Flag = Options.TransparentFlag or "_WindUI_Transparent",
		Callback = function(v)
			Window:ToggleTransparency(v)
		end,
	})

	uiSection:Slider({
		Title = "UI Scale",
		Step = 0.05,
		Value = {
			Min = 0.4,
			Max = 1.4,
			Default = math.clamp(math.floor((Window:GetUIScale() or 1) * 20 + 0.5) / 20, 0.4, 1.4),
		},
		Flag = Options.ScaleFlag or "_WindUI_UIScale",
		Callback = function(v)
			Window:SetUIScale(v)
		end,
	})

	if Window.SetScreenAdapt and Window.GetScreenAdapt then
		local initState = Window:GetScreenAdapt()
		local initVp = initState and initState.ViewportSize
		local adaptSeg
		local function fmtAdaptDesc(st)
			if not st then
				return "Automatic viewport UI & layout adaptation"
			end
			local vp = st.ViewportSize
			local vpText = vp and (tostring(math.floor(vp.X)) .. "×" .. tostring(math.floor(vp.Y))) or ""
			return string.format(
				"Detected: %s (%s) · Scale %.2fx",
				tostring(st.DeviceClass or "Desktop"),
				vpText,
				tonumber(st.AppliedScale) or 1
			)
		end
		adaptSeg = uiSection:Segmented({
			Title = "Screen Size Adapt",
			Desc = fmtAdaptDesc(initState),
			Values = { "Auto", "Compact", "Standard", "Large", "Off" },
			Value = (initState and initState.Mode) or "Auto",
			Flag = Options.ScreenAdaptFlag or "_WindUI_ScreenAdapt",
			Callback = function(mode)
				Window:SetScreenAdapt(mode, true)
				if adaptSeg and adaptSeg.SetDesc then
					adaptSeg:SetDesc(fmtAdaptDesc(Window:GetScreenAdapt()))
				end
			end,
		})
		if Window.OnScreenAdaptChanged then
			Window:OnScreenAdaptChanged(function(st)
				if adaptSeg and adaptSeg.SetDesc then
					adaptSeg:SetDesc(fmtAdaptDesc(st))
				end
			end)
		end
	end
end

-- =========================================================================
-- 2. LAYOUT, TOPBAR & 4-DIRECTION NAVIGATE BAR LIVE INTERACTIVE PREVIEW
-- =========================================================================
local function buildChromeSection(tab, Window, WindUI, Options, registerRefresh)
	if Options.ShowLayoutPreview == false and Options.ShowNavBarPosition == false then
		return
	end

	local chromeSection = tab:Section({
		Title = Options.ChromeTitle or "Layout, Topbar & Navigate Bar",
		Opened = true,
	})

	local previewRefs = nil
	local contentParent = getSectionContentParent(chromeSection)
	if contentParent and Options.ShowLayoutPreview ~= false then
		local wrap = makePreviewWrapper(contentParent, "ChromeDisplayPreview", 122)

		local stage = New("Frame", {
			Name = "DisplayStage",
			Size = UDim2.fromOffset(224, 100),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromHex("#14161D"),
			BorderSizePixel = 0,
			ClipsDescendants = true,
			Parent = wrap,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 9) }),
			New("UIStroke", {
				Thickness = 1,
				Color = Color3.new(1, 1, 1),
				Transparency = 0.84,
			}),
			New("UIGradient", {
				Rotation = 132,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(190, 202, 224)),
				}),
			}),
		})

		-- Miniature Window inside the Display Stage
		local miniWin = New("Frame", {
			Name = "MiniWindow",
			Size = UDim2.fromOffset(154, 68),
			Position = UDim2.new(0.5, 0, 0.5, -5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.fromHex("#1F2026"),
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 2,
			Parent = stage,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 6) }),
			New("UIStroke", {
				Name = "WinStroke",
				Thickness = 1,
				Color = Color3.new(1, 1, 1),
				Transparency = 0.82,
			}),
		})

		-- Classic Windows 11 Topbar Preview (right-aligned ─ □ ✕ captions)
		local miniTopbar = New("Frame", {
			Name = "MiniTopbar",
			Size = UDim2.new(1, 0, 0, 14),
			BackgroundColor3 = Color3.fromHex("#25262E"),
			BorderSizePixel = 0,
			ZIndex = 4,
			Parent = miniWin,
		}, {
			New("Frame", {
				Name = "WinHamburger",
				Size = UDim2.fromOffset(7, 5),
				Position = UDim2.new(0, 6, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.50,
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(0, 1) }) }),
			New("Frame", {
				Name = "WinTitleBar",
				Size = UDim2.fromOffset(30, 3),
				Position = UDim2.new(0, 18, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.48,
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			New("Frame", {
				Name = "WinMin",
				Size = UDim2.fromOffset(5, 1),
				Position = UDim2.new(1, -24, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.35,
				BorderSizePixel = 0,
			}),
			New("Frame", {
				Name = "WinMax",
				Size = UDim2.fromOffset(5, 5),
				Position = UDim2.new(1, -16, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
			}, { New("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.35 }) }),
			New("Frame", {
				Name = "WinClose",
				Size = UDim2.fromOffset(6, 5),
				Position = UDim2.new(1, -8, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Color3.fromHex("#C42B1C"),
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(0, 1) }) }),
			New("Frame", {
				Size = UDim2.new(1, 0, 0, 1),
				Position = UDim2.new(0, 0, 1, -1),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.90,
				BorderSizePixel = 0,
			}),
		})

		-- Classic Mode Sidebar Preview (morphs between Full 42px and IconOnly 16px!)
		local miniSidebar = New("Frame", {
			Name = "MiniSidebar",
			Size = UDim2.new(0, 42, 1, -14),
			Position = UDim2.fromOffset(0, 14),
			BackgroundColor3 = Color3.fromHex("#191A20"),
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = miniWin,
		}, {
			New("Frame", {
				Name = "ActiveBar",
				Size = UDim2.new(1, -8, 0, 8),
				Position = UDim2.fromOffset(4, 6),
				BackgroundColor3 = Color3.fromHex("#0A84FF"),
				BackgroundTransparency = 0.20,
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(0, 3) }) }),
			New("Frame", {
				Name = "IdleBar1",
				Size = UDim2.new(1, -10, 0, 6),
				Position = UDim2.fromOffset(4, 18),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.84,
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(0, 3) }) }),
			New("Frame", {
				Name = "IdleBar2",
				Size = UDim2.new(1, -12, 0, 6),
				Position = UDim2.fromOffset(4, 28),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.88,
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(0, 3) }) }),
		})

		-- NewForm Top-Center 3-Dot Handle Preview (• • •)
		local miniDots = New("Frame", {
			Name = "MiniNewFormDots",
			Size = UDim2.fromOffset(18, 4),
			Position = UDim2.new(0.5, 0, 0, 4),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Parent = miniWin,
		}, {
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 3),
			}),
			New("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, BorderSizePixel = 0 }, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			New("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, BorderSizePixel = 0 }, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			New("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.45, BorderSizePixel = 0 }, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
		})

		-- Tahoe Floating Inset Left Sidebar Preview
		local miniTahoeSidebar = New("Frame", {
			Name = "MiniTahoeSidebar",
			Size = UDim2.new(0, 40, 1, -8),
			Position = UDim2.fromOffset(4, 4),
			BackgroundColor3 = Color3.fromHex("#252730"),
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 5,
			Parent = miniWin,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 5) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.88 }),
			New("Frame", {
				Name = "Dots",
				Size = UDim2.fromOffset(16, 5),
				Position = UDim2.fromOffset(4, 4),
				BackgroundTransparency = 1,
			}, {
				New("UIListLayout", { FillDirection = "Horizontal", VerticalAlignment = "Center", Padding = UDim.new(0, 2) }),
				New("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.fromHex("#FF5F57"), BorderSizePixel = 0 }, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				New("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.fromHex("#FEBC2E"), BorderSizePixel = 0 }, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				New("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.fromHex("#28C840"), BorderSizePixel = 0 }, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			}),
			New("Frame", {
				Name = "ActiveTab",
				Size = UDim2.new(1, -8, 0, 7),
				Position = UDim2.fromOffset(4, 13),
				BackgroundColor3 = Color3.fromHex("#0A84FF"),
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(0, 3) }) }),
			New("Frame", {
				Name = "IdleTab",
				Size = UDim2.new(1, -8, 0, 7),
				Position = UDim2.fromOffset(4, 23),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.88,
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(0, 3) }) }),
		})

		-- Mini Content Cards inside Window
		local miniBody = New("Frame", {
			Name = "MiniBody",
			Size = UDim2.new(1, -14, 1, -18),
			Position = UDim2.fromOffset(7, 13),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Parent = miniWin,
		}, {
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Vertical,
				Padding = UDim.new(0, 4),
			}),
			New("Frame", {
				Name = "Row1",
				Size = UDim2.new(1, 0, 0, 14),
				BackgroundColor3 = Color3.fromHex("#2B2D36"),
				BorderSizePixel = 0,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 4) }),
				New("Frame", {
					Size = UDim2.fromOffset(14, 7),
					Position = UDim2.new(1, -4, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					BackgroundColor3 = Color3.fromHex("#30D158"),
					BorderSizePixel = 0,
				}, {
					New("UICorner", { CornerRadius = UDim.new(1, 0) }),
					New("Frame", {
						Size = UDim2.fromOffset(5, 5),
						Position = UDim2.new(1, -1, 0.5, 0),
						AnchorPoint = Vector2.new(1, 0.5),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BorderSizePixel = 0,
					}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				}),
			}),
			New("Frame", {
				Name = "Row2",
				Size = UDim2.new(1, 0, 0, 14),
				BackgroundColor3 = Color3.fromHex("#2B2D36"),
				BorderSizePixel = 0,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 4) }),
				New("Frame", {
					Size = UDim2.new(0.45, 0, 0, 3),
					Position = UDim2.new(0, 5, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = Color3.fromHex("#0A84FF"),
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			}),
		})

		-- Live 4-Direction 3-Island Frosted Navigate Bar inside the Stage
		local dockLayout = New("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4),
		})
		local miniDock = New("Frame", {
			Name = "MiniNavBarPreview",
			Size = UDim2.fromOffset(124, 11),
			Position = UDim2.new(0.5, 0, 1, -5),
			AnchorPoint = Vector2.new(0.5, 1),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Parent = stage,
		}, {
			dockLayout,
		})

		local dockLeft = New("Frame", {
			Name = "DockLeft",
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = Color3.fromHex("#1E1F24"),
			BackgroundTransparency = 0.24,
			BorderSizePixel = 0,
			LayoutOrder = 1,
			Parent = miniDock,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.72 }),
		})
		local dockLens = New("Frame", {
			Name = "DockLens",
			Size = UDim2.fromOffset(24, 12),
			Position = UDim2.new(0, 3, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.62,
			BorderSizePixel = 0,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.35 }),
		})
		local dockCenter = New("Frame", {
			Name = "DockCenter",
			Size = UDim2.fromOffset(68, 10),
			BackgroundColor3 = Color3.fromHex("#1E1F24"),
			BackgroundTransparency = 0.24,
			BorderSizePixel = 0,
			ClipsDescendants = false,
			LayoutOrder = 2,
			Parent = miniDock,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.72 }),
			dockLens,
		})
		local dockRight = New("Frame", {
			Name = "DockRight",
			Size = UDim2.fromOffset(10, 10),
			BackgroundColor3 = Color3.fromHex("#1E1F24"),
			BackgroundTransparency = 0.24,
			BorderSizePixel = 0,
			LayoutOrder = 3,
			Parent = miniDock,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.72 }),
		})

		local statusBadge = New("TextLabel", {
			Name = "PreviewStatus",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 14),
			Position = UDim2.new(1, -6, 0, 5),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.52,
			BorderSizePixel = 0,
			Text = "NewForm · Bottom",
			TextSize = 8,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			TextColor3 = Color3.fromHex("#F5F5F7"),
			ZIndex = 10,
			Parent = stage,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 4) }),
			New("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5) }),
		})

		previewRefs = {
			Stage = stage,
			MiniWin = miniWin,
			MiniTopbar = miniTopbar,
			MiniSidebar = miniSidebar,
			MiniDots = miniDots,
			MiniTahoeSidebar = miniTahoeSidebar,
			MiniBody = miniBody,
			MiniDock = miniDock,
			DockLayout = dockLayout,
			DockLeft = dockLeft,
			DockCenter = dockCenter,
			DockRight = dockRight,
			DockLens = dockLens,
			StatusBadge = statusBadge,
		}
	end

	local function refreshChromePreview()
		if not previewRefs then
			return
		end
		local themes = WindUI:GetThemes() or {}
		local pal = getThemePalette(themes[WindUI:GetCurrentTheme()])
		local mode = Window.LayoutMode or "Classic"
		local isNF = mode == "NewForm"
		local isWin11 = Window.IsWindows11 == true
		local styleName = isWin11 and "Windows11" or "MacOS"
		local navPos = (Window.GetNavBarPosition and Window:GetNavBarPosition()) or "Bottom"
		local sideMode = (Window.GetSidebarMode and Window:GetSidebarMode()) or "Full"

		previewRefs.Stage.BackgroundColor3 = pal.Light and pal.Bg:Lerp(Color3.fromHex("#DCE4F4"), 0.45)
			or pal.Bg:Lerp(pal.Accent, 0.12):Lerp(Color3.fromHex("#090A0F"), 0.35)
		previewRefs.MiniWin.BackgroundColor3 = pal.Bg
		local winCorner = previewRefs.MiniWin:FindFirstChildOfClass("UICorner")
		if winCorner then
			winCorner.CornerRadius = UDim.new(0, isWin11 and 3 or 6)
		end
		previewRefs.MiniTopbar.BackgroundColor3 = pal.Sidebar
		previewRefs.MiniSidebar.BackgroundColor3 = pal.Sidebar
		local dockBg = pal.Light and Color3.fromHex("#EAECF0") or Color3.fromHex("#1F2026")
		local dockR = isWin11 and UDim.new(0, 3) or UDim.new(1, 0)
		for _, d in ipairs({ previewRefs.DockLeft, previewRefs.DockCenter, previewRefs.DockRight, previewRefs.DockLens }) do
			local c = d:FindFirstChildOfClass("UICorner")
			if c then
				c.CornerRadius = dockR
			end
		end
		previewRefs.DockLeft.BackgroundColor3 = dockBg
		previewRefs.DockCenter.BackgroundColor3 = dockBg
		previewRefs.DockRight.BackgroundColor3 = dockBg
		previewRefs.DockLens.BackgroundColor3 = isWin11 and (pal.Light and Color3.fromHex("#0067C0") or Color3.fromHex("#60CDFF"))
			or (pal.Light and Color3.fromHex("#1D1D1F") or Color3.new(1, 1, 1))

		previewRefs.MiniTopbar.Visible = (not isNF) and isWin11
		previewRefs.MiniSidebar.Visible = (not isNF) and isWin11
		previewRefs.MiniDots.Visible = isNF
		previewRefs.MiniDock.Visible = isNF
		if previewRefs.MiniTahoeSidebar then
			previewRefs.MiniTahoeSidebar.Visible = (not isNF) and (not isWin11)
			previewRefs.MiniTahoeSidebar.BackgroundColor3 = pal.Sidebar
		end

		if isNF then
			previewRefs.MiniBody.Size = UDim2.new(1, -14, 1, -18)
			previewRefs.MiniBody.Position = UDim2.fromOffset(7, 13)
			local isVert = (navPos == "Left" or navPos == "Right")
			previewRefs.DockLayout.FillDirection = isVert and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal

			if navPos == "Top" then
				previewRefs.MiniDock.AnchorPoint = Vector2.new(0.5, 0)
				previewRefs.MiniDock.Size = UDim2.fromOffset(96, 11)
				Tween(previewRefs.MiniDock, 0.22, { Position = UDim2.new(0.5, 0, 0, 5) }):Play()
				Tween(previewRefs.MiniWin, 0.22, { Position = UDim2.new(0.5, 0, 0.5, 6), Size = UDim2.fromOffset(154, 68) }):Play()
			elseif navPos == "Left" then
				previewRefs.MiniDock.AnchorPoint = Vector2.new(0, 0.5)
				previewRefs.MiniDock.Size = UDim2.fromOffset(11, 62)
				Tween(previewRefs.MiniDock, 0.22, { Position = UDim2.new(0, 6, 0.5, 0) }):Play()
				Tween(previewRefs.MiniWin, 0.22, { Position = UDim2.new(0.5, 8, 0.5, 0), Size = UDim2.fromOffset(150, 72) }):Play()
			elseif navPos == "Right" then
				previewRefs.MiniDock.AnchorPoint = Vector2.new(1, 0.5)
				previewRefs.MiniDock.Size = UDim2.fromOffset(11, 62)
				Tween(previewRefs.MiniDock, 0.22, { Position = UDim2.new(1, -6, 0.5, 0) }):Play()
				Tween(previewRefs.MiniWin, 0.22, { Position = UDim2.new(0.5, -8, 0.5, 0), Size = UDim2.fromOffset(150, 72) }):Play()
			else
				previewRefs.MiniDock.AnchorPoint = Vector2.new(0.5, 1)
				previewRefs.MiniDock.Size = UDim2.fromOffset(96, 11)
				Tween(previewRefs.MiniDock, 0.22, { Position = UDim2.new(0.5, 0, 1, -5) }):Play()
				Tween(previewRefs.MiniWin, 0.22, { Position = UDim2.new(0.5, 0, 0.5, -6), Size = UDim2.fromOffset(154, 68) }):Play()
			end

			previewRefs.DockLeft.Size = UDim2.fromOffset(10, 10)
			previewRefs.DockCenter.Size = isVert and UDim2.fromOffset(10, 34) or UDim2.fromOffset(68, 10)
			previewRefs.DockRight.Size = UDim2.fromOffset(10, 10)
			previewRefs.DockLens.Size = isVert and UDim2.fromOffset(12, 13) or UDim2.fromOffset(24, 12)
			previewRefs.DockLens.AnchorPoint = isVert and Vector2.new(0.5, 0) or Vector2.new(0, 0.5)
			previewRefs.DockLens.Position = isVert and UDim2.new(0.5, 0, 0, 3) or UDim2.new(0, 3, 0.5, 0)
			previewRefs.StatusBadge.Text = "NewForm · " .. styleName .. " · " .. navPos
		elseif not isWin11 then
			local sbW = (sideMode == "IconOnly") and 16 or 40
			if previewRefs.MiniTahoeSidebar then
				Tween(previewRefs.MiniTahoeSidebar, 0.20, { Size = UDim2.new(0, sbW, 1, -8) }):Play()
			end
			Tween(previewRefs.MiniWin, 0.22, { Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(166, 76) }):Play()
			previewRefs.MiniBody.Size = UDim2.new(1, -(sbW + 14), 1, -16)
			previewRefs.MiniBody.Position = UDim2.fromOffset(sbW + 8, 12)
			previewRefs.StatusBadge.Text = "Classic · MacOS · " .. sideMode
		else
			local sbW = (sideMode == "IconOnly") and 16 or 42
			Tween(previewRefs.MiniSidebar, 0.20, { Size = UDim2.new(0, sbW, 1, -14) }):Play()
			Tween(previewRefs.MiniWin, 0.22, { Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.fromOffset(166, 76) }):Play()
			previewRefs.MiniBody.Size = UDim2.new(1, -(sbW + 10), 1, -20)
			previewRefs.MiniBody.Position = UDim2.fromOffset(sbW + 5, 18)
			previewRefs.StatusBadge.Text = "Classic · Windows11 · " .. sideMode
		end
	end

	refreshChromePreview()
	registerRefresh("Chrome", refreshChromePreview)

	if Window.SetStyle then
		chromeSection:Segmented({
			Title = "Window Style",
			Desc = "Switch between MacOS Liquid Glass and Windows 11 Fluent Mica chrome",
			Values = { "MacOS", "Windows11" },
			Value = (Window.GetStyle and Window:GetStyle()) or "MacOS",
			Flag = Options.WindowStyleFlag or "_WindUI_WindowStyle",
			Callback = function(style)
				Window:SetStyle(style, true)
				refreshChromePreview()
			end,
		})
	end

	if Window.SetLayoutMode then
		chromeSection:Segmented({
			Title = "Layout Mode",
			Desc = "Classic (unified sidebar + header) or NewForm (floating Liquid Glass / Fluent dock)",
			Values = { "Classic", "NewForm" },
			Value = Window.LayoutMode == "NewForm" and "NewForm" or "Classic",
			Flag = Options.LayoutModeFlag or "_WindUI_LayoutMode",
			Callback = function(mode)
				Window:SetLayoutMode(mode, true)
				refreshChromePreview()
			end,
		})
	end

	if Options.ShowNavBarPosition ~= false and Window.SetNavBarPosition then
		chromeSection:Dropdown({
			Title = "Navigate Bar Position",
			Desc = "Dock edge for the NewForm Navigate Bar (Bottom, Top, Left, Right)",
			Values = { "Bottom", "Top", "Left", "Right" },
			Value = Window.GetNavBarPosition and Window:GetNavBarPosition() or "Bottom",
			Flag = Options.NavBarPositionFlag or "_WindUI_NavBarPosition",
			Callback = function(pos)
				Window:SetNavBarPosition(pos, true)
				refreshChromePreview()
			end,
		})
	end

	if Window.SetSidebarMode then
		chromeSection:Segmented({
			Title = "Classic Sidebar Style",
			Desc = "Full text rail or compact macOS Icon-Only rail",
			Values = { "Full", "IconOnly" },
			Value = Window.GetSidebarMode and Window:GetSidebarMode() or "Full",
			Flag = Options.SidebarModeFlag or "_WindUI_SidebarMode",
			Callback = function(mode)
				Window:SetSidebarMode(mode)
				refreshChromePreview()
			end,
		})
	end

	if Window.NavBar and Window.NavBar.SetLiquidOil then
		chromeSection:Toggle({
			Title = "NavBar Glass Oil",
			Desc = "Animated iridescent Glass Oil sheen on Windows 11 Navigate Bar",
			Value = Window.NavBar.LiquidOil ~= false,
			Flag = Options.NavBarSheenFlag or "_WindUI_NavBarSheen",
			Callback = function(v)
				if Window.NavBar and Window.NavBar.SetLiquidOil then
					Window.NavBar:SetLiquidOil(v)
				end
			end,
		})
	end
end

-- =========================================================================
-- 3. NOTIFICATIONS — macOS BANNER, WINDOWS 11 TOAST, DYNAMIC ISLAND + 6-ANCHOR MAP
-- =========================================================================
local function buildNotificationSection(tab, Window, WindUI, Options, registerRefresh)
	if Options.ShowNotificationPosition == false then
		return
	end

	local notifSection = tab:Section({
		Title = Options.NotificationTitle or "Notifications",
		Opened = true,
	})

	local styleDropdown = nil
	local posDropdown = nil
	local notifPreviewRefs = nil

	local POS_COORDS = {
		TopLeft = { anchor = Vector2.new(0, 0), pos = UDim2.fromOffset(4, 4), label = "TL" },
		TopCenter = { anchor = Vector2.new(0.5, 0), pos = UDim2.new(0.5, 0, 0, 4), label = "TC" },
		TopRight = { anchor = Vector2.new(1, 0), pos = UDim2.new(1, -4, 0, 4), label = "TR" },
		BottomLeft = { anchor = Vector2.new(0, 1), pos = UDim2.new(0, 4, 1, -4), label = "BL" },
		BottomCenter = { anchor = Vector2.new(0.5, 1), pos = UDim2.new(0.5, 0, 1, -4), label = "BC" },
		BottomRight = { anchor = Vector2.new(1, 1), pos = UDim2.new(1, -4, 1, -4), label = "BR" },
	}
	local POS_ORDER = { "TopLeft", "TopCenter", "TopRight", "BottomLeft", "BottomCenter", "BottomRight" }

	local contentParent = getSectionContentParent(notifSection)
	if contentParent and Options.ShowNotificationPreview ~= false then
		local wrap = makePreviewWrapper(contentParent, "NotificationDisplayPreview", 104)

		local row = New("Frame", {
			Name = "NotifPreviewRow",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Parent = wrap,
		}, {
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 6),
			}),
		})

		local function makeStyleCard(order, styleId, labelText)
			local stroke = New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Color3.new(1, 1, 1),
				Transparency = 0.80,
			})
			local btn = New("TextButton", {
				Name = "NotifStyleCard_" .. styleId,
				Size = UDim2.fromOffset(82, 82),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = order,
				Parent = row,
			})
			local screen = New("Frame", {
				Name = "Screen",
				Size = UDim2.fromOffset(80, 58),
				Position = UDim2.fromOffset(1, 2),
				BackgroundColor3 = Color3.fromHex("#181A22"),
				BorderSizePixel = 0,
				ClipsDescendants = true,
				Parent = btn,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 8) }),
				stroke,
			})
			local lbl = New("TextLabel", {
				Size = UDim2.new(1, 0, 0, 16),
				Position = UDim2.fromOffset(0, 64),
				BackgroundTransparency = 1,
				Text = labelText,
				TextSize = 9,
				TextTruncate = Enum.TextTruncate.AtEnd,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				ThemeTag = { TextColor3 = "Text" },
				TextTransparency = 0.26,
				Parent = btn,
			})
			return btn, screen, stroke, lbl
		end

		local macBtn, macScreen, macStroke, macLbl = makeStyleCard(1, "MacOS", "macOS Banner")
		local miniBanner = New("Frame", {
			Name = "MiniBanner",
			Size = UDim2.fromOffset(40, 15),
			Position = UDim2.new(1, -4, 0, 4),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundColor3 = Color3.fromHex("#282A33"),
			BorderSizePixel = 0,
			Parent = macScreen,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 4) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.78 }),
			New("Frame", {
				Size = UDim2.fromOffset(6, 6),
				Position = UDim2.new(0, 4, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Color3.fromHex("#0A84FF"),
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			New("Frame", {
				Size = UDim2.fromOffset(20, 3),
				Position = UDim2.fromOffset(13, 4),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.25,
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			New("Frame", {
				Size = UDim2.fromOffset(14, 2),
				Position = UDim2.fromOffset(13, 9),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.60,
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
		})

		-- Windows 11 Fluent 2 Toast Mini Preview Card
		local winBtn, winScreen, winStroke, winLbl = makeStyleCard(2, "Windows11", "Windows 11")
		local miniWinToast = New("Frame", {
			Name = "MiniWin11Toast",
			Size = UDim2.fromOffset(46, 20),
			Position = UDim2.new(1, -4, 1, -4),
			AnchorPoint = Vector2.new(1, 1),
			BackgroundColor3 = Color3.fromHex("#242426"),
			BorderSizePixel = 0,
			Parent = winScreen,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 3) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.82 }),
			New("Frame", {
				Size = UDim2.fromOffset(4, 4),
				Position = UDim2.fromOffset(4, 3),
				BackgroundColor3 = Color3.fromHex("#60CDFF"),
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(0, 1) }) }),
			New("Frame", {
				Size = UDim2.fromOffset(18, 2),
				Position = UDim2.fromOffset(10, 4),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.45,
				BorderSizePixel = 0,
			}),
			New("Frame", {
				Size = UDim2.fromOffset(30, 3),
				Position = UDim2.fromOffset(4, 9),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.22,
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			New("Frame", {
				Size = UDim2.fromOffset(26, 2),
				Position = UDim2.new(0, 4, 1, -3),
				AnchorPoint = Vector2.new(0, 1),
				BackgroundColor3 = Color3.fromHex("#60CDFF"),
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
		})

		local diBtn, diScreen, diStroke, diLbl = makeStyleCard(3, "DynamicIsland", "Dynamic Island")
		New("Frame", {
			Name = "MiniIslandPill",
			Size = UDim2.fromOffset(48, 13),
			Position = UDim2.new(0.5, 0, 0, 5),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Color3.fromHex("#09090C"),
			BorderSizePixel = 0,
			Parent = diScreen,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.80 }),
			New("Frame", {
				Size = UDim2.fromOffset(5, 5),
				Position = UDim2.new(0, 5, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Color3.fromHex("#30D158"),
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			New("Frame", {
				Size = UDim2.fromOffset(24, 3),
				Position = UDim2.new(0, 13, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.30,
				BorderSizePixel = 0,
			}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
		})

		-- 6-Anchor Position Mini Screen (clickable corner/edge dots!)
		local posWrap = New("Frame", {
			Name = "AnchorMapWrap",
			Size = UDim2.fromOffset(82, 82),
			BackgroundTransparency = 1,
			LayoutOrder = 4,
			Parent = row,
		})
		local posScreen = New("Frame", {
			Name = "AnchorScreen",
			Size = UDim2.fromOffset(80, 58),
			Position = UDim2.fromOffset(1, 2),
			BackgroundColor3 = Color3.fromHex("#181A22"),
			BorderSizePixel = 0,
			Parent = posWrap,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 8) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(1, 1, 1), Transparency = 0.82 }),
		})
		New("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			Position = UDim2.fromOffset(0, 64),
			BackgroundTransparency = 1,
			Text = "Anchor Corner",
			TextSize = 9,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			ThemeTag = { TextColor3 = "Text" },
			TextTransparency = 0.26,
			Parent = posWrap,
		})

		local posBtns = {}
		for _, posName in ipairs(POS_ORDER) do
			local cfg = POS_COORDS[posName]
			local dotBtn = New("TextButton", {
				Name = "Pos_" .. posName,
				Size = UDim2.fromOffset(20, 15),
				AnchorPoint = cfg.anchor,
				Position = cfg.pos,
				BackgroundColor3 = Color3.new(1, 1, 1),
				BackgroundTransparency = 0.88,
				BorderSizePixel = 0,
				Text = cfg.label,
				TextSize = 8,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
				TextColor3 = Color3.fromHex("#E6E8EE"),
				AutoButtonColor = false,
				Parent = posScreen,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 4) }),
			})
			posBtns[posName] = dotBtn
		end

		notifPreviewRefs = {
			MacScreen = macScreen,
			MacStroke = macStroke,
			MacLabel = macLbl,
			MiniBanner = miniBanner,
			WinScreen = winScreen,
			WinStroke = winStroke,
			WinLabel = winLbl,
			MiniWinToast = miniWinToast,
			DiScreen = diScreen,
			DiStroke = diStroke,
			DiLabel = diLbl,
			PosScreen = posScreen,
			PosBtns = posBtns,
		}

		local function selectStyle(nextStyle)
			if WindUI.SetNotificationStyle then
				WindUI:SetNotificationStyle(nextStyle)
			end
			if styleDropdown and styleDropdown.Select then
				pcall(function()
					styleDropdown:Select(nextStyle, true)
				end)
			end
			WindUI:Notify({
				Title = "Notification Style",
				Content = "Previewing " .. tostring(nextStyle) .. " style",
				Icon = "sfsymbols:bellFill",
				Duration = 2.5,
			})
		end

		Creator.AddSignal(macBtn.MouseButton1Click, function()
			selectStyle("MacOS")
			if notifPreviewRefs._refresh then
				notifPreviewRefs._refresh()
			end
		end)
		Creator.AddSignal(winBtn.MouseButton1Click, function()
			selectStyle("Windows11")
			if notifPreviewRefs._refresh then
				notifPreviewRefs._refresh()
			end
		end)
		Creator.AddSignal(diBtn.MouseButton1Click, function()
			selectStyle("DynamicIsland")
			if notifPreviewRefs._refresh then
				notifPreviewRefs._refresh()
			end
		end)

		for posName, dotBtn in pairs(posBtns) do
			Creator.AddSignal(dotBtn.MouseButton1Click, function()
				WindUI:SetNotificationPosition(posName)
				if posDropdown and posDropdown.Select then
					pcall(function()
						posDropdown:Select(posName, true)
					end)
				end
				if notifPreviewRefs._refresh then
					notifPreviewRefs._refresh()
				end
				WindUI:Notify({
					Title = "Notification Anchor",
					Content = "Moved to " .. posName,
					Icon = "sfsymbols:bellFill",
					Duration = 2.2,
				})
			end)
		end
	end

	local function refreshNotifPreview()
		if not notifPreviewRefs then
			return
		end
		local style = WindUI.GetNotificationStyle and WindUI:GetNotificationStyle() or "MacOS"
		local pos = WindUI.GetNotificationPosition and WindUI:GetNotificationPosition() or "TopRight"
		local light = isCurrentLight()
		local accent = getCurrentAccent()
		local screenBg = light and Color3.fromHex("#E3E7F0") or Color3.fromHex("#161820")

		notifPreviewRefs.MacScreen.BackgroundColor3 = screenBg
		if notifPreviewRefs.WinScreen then
			notifPreviewRefs.WinScreen.BackgroundColor3 = screenBg
		end
		notifPreviewRefs.DiScreen.BackgroundColor3 = screenBg
		notifPreviewRefs.PosScreen.BackgroundColor3 = screenBg

		local function styleHighlight(strokeObj, lblObj, active)
			if not strokeObj or not lblObj then
				return
			end
			strokeObj.Thickness = active and 2 or 1
			strokeObj.Color = active and accent or (light and Color3.fromHex("#BCC2CE") or Color3.new(1, 1, 1))
			strokeObj.Transparency = active and 0.04 or 0.80
			lblObj.FontFace = Font.new(Creator.Font, active and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium)
			lblObj.TextTransparency = active and 0 or 0.34
		end

		styleHighlight(notifPreviewRefs.MacStroke, notifPreviewRefs.MacLabel, style == "MacOS")
		styleHighlight(notifPreviewRefs.WinStroke, notifPreviewRefs.WinLabel, style == "Windows11")
		styleHighlight(notifPreviewRefs.DiStroke, notifPreviewRefs.DiLabel, style == "DynamicIsland")

		local pc = POS_COORDS[pos] or POS_COORDS.TopRight
		notifPreviewRefs.MiniBanner.AnchorPoint = pc.anchor
		Tween(notifPreviewRefs.MiniBanner, 0.20, { Position = pc.pos }):Play()
		if notifPreviewRefs.MiniWinToast then
			notifPreviewRefs.MiniWinToast.AnchorPoint = pc.anchor
			Tween(notifPreviewRefs.MiniWinToast, 0.20, { Position = pc.pos }):Play()
		end

		for pName, btn in pairs(notifPreviewRefs.PosBtns) do
			local active = (pName == pos)
			btn.BackgroundColor3 = active and accent or (light and Color3.fromHex("#1D1D1F") or Color3.new(1, 1, 1))
			btn.BackgroundTransparency = active and 0.08 or 0.88
			btn.TextColor3 = active and Color3.new(1, 1, 1) or (light and Color3.fromHex("#2C2C30") or Color3.fromHex("#DCDFE8"))
		end
	end

	if notifPreviewRefs then
		notifPreviewRefs._refresh = refreshNotifPreview
	end
	refreshNotifPreview()
	registerRefresh("Notifications", refreshNotifPreview)

	styleDropdown = notifSection:Dropdown({
		Title = "Notification Style",
		Desc = "Choose macOS Banner, Windows 11 Fluent Toast, or Dynamic Island",
		Values = { "MacOS", "Windows11", "DynamicIsland" },
		Value = WindUI.GetNotificationStyle and WindUI:GetNotificationStyle() or "MacOS",
		Callback = function(style)
			if WindUI.SetNotificationStyle then
				WindUI:SetNotificationStyle(style)
			end
			refreshNotifPreview()
			WindUI:Notify({
				Title = "Notification Style",
				Content = "Switched to " .. tostring(style) .. " notifications",
				Type = "Info",
				Duration = 2.5,
			})
		end,
	})

	posDropdown = notifSection:Dropdown({
		Title = "Notification Position",
		Desc = "Screen anchor corner for incoming notifications",
		Values = { "TopRight", "TopCenter", "TopLeft", "BottomRight", "BottomCenter", "BottomLeft" },
		Value = WindUI.GetNotificationPosition and WindUI:GetNotificationPosition() or "TopRight",
		Callback = function(pos)
			WindUI:SetNotificationPosition(pos)
			refreshNotifPreview()
			WindUI:Notify({
				Title = "Notification Position",
				Content = "Moved to " .. tostring(pos),
				Type = "Info",
				Duration = 2.5,
			})
		end,
	})

	notifSection:Button({
		Title = "Send Test Notification",
		Desc = "Preview current notification style and screen corner live",
		Variant = "Secondary",
		Icon = "sfsymbols:bellFill",
		Callback = function()
			WindUI:Notify({
				Title = "WindUI Preview",
				SubTitle = tostring(WindUI:GetNotificationStyle()) .. " • " .. tostring(WindUI:GetNotificationPosition()),
				Content = "Everything is aligned and animating cleanly.",
				Icon = "sfsymbols:sparkles",
				Duration = 3,
			})
		end,
	})
end

-- =========================================================================
-- 4. POINTER & CUSTOM macOS CURSOR SECTION (Live Dual-Tone Cursor Pad)
-- =========================================================================
local function buildCursorSection(tab, Window, WindUI, Options, registerRefresh)
	if Options.ShowCursor == false then
		return
	end

	local cursorMgr = CursorModule.Get()
	local cursorSection = tab:Section({
		Title = Options.CursorTitle or "Pointer & Custom Cursor",
		Opened = true,
	})

	local presetOrder, presetDefs = cursorMgr:GetPresets()
	local cursorCards = {}
	local enableToggle = nil

	local contentParent = getSectionContentParent(cursorSection)
	if contentParent then
		local wrap = makePreviewWrapper(contentParent, "CursorPresetPreview", 94)
		local CARD_W, CARD_H, GAP = 76, 72, 7
		local totalW = #presetOrder * CARD_W + math.max(0, #presetOrder - 1) * GAP + 4

		local scroller = New("ScrollingFrame", {
			Name = "CursorCardsScroll",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.fromOffset(totalW, 0),
			ScrollingDirection = Enum.ScrollingDirection.X,
			ScrollBarThickness = 2,
			ScrollBarImageTransparency = 0.65,
			ClipsDescendants = true,
			Parent = wrap,
		}, {
			New("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				HorizontalAlignment = Enum.HorizontalAlignment.Left,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, GAP),
			}),
			New("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2) }),
		})

		for idx, pName in ipairs(presetOrder) do
			local pDef = presetDefs[pName]
			local stroke = New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = Color3.new(1, 1, 1),
				Transparency = 0.80,
			})

			local card = New("TextButton", {
				Name = "CursorCard_" .. pName,
				Size = UDim2.fromOffset(CARD_W, CARD_H),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				LayoutOrder = idx,
				Parent = scroller,
			})

			-- Dual-tone studio pad (Dark left half + Light right half) so cursor contrast is obvious!
			local pad = New("Frame", {
				Name = "Pad",
				Size = UDim2.fromOffset(CARD_W - 2, 48),
				Position = UDim2.fromOffset(1, 2),
				BackgroundColor3 = Color3.fromHex("#1E1F25"),
				BorderSizePixel = 0,
				ClipsDescendants = true,
				Parent = card,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 7) }),
				stroke,
				New("Frame", {
					Name = "LightHalf",
					Size = UDim2.fromScale(0.5, 1),
					Position = UDim2.fromScale(0.5, 0),
					BackgroundColor3 = Color3.fromHex("#E6E8EF"),
					BorderSizePixel = 0,
					ZIndex = 1,
				}),
			})

			local imgPreview = nil
			local glyphFallback = nil
			if pName == "Ring" then
				New("Frame", {
					Name = "RingIcon",
					Size = UDim2.fromOffset(18, 18),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					BackgroundColor3 = Color3.new(1, 1, 1),
					BackgroundTransparency = 0.82,
					BorderSizePixel = 0,
					ZIndex = 3,
					Parent = pad,
				}, {
					New("UICorner", { CornerRadius = UDim.new(1, 0) }),
					New("UIStroke", { Thickness = 1.6, Color = Color3.new(1, 1, 1), Transparency = 0.12 }),
					New("Frame", {
						Size = UDim2.fromOffset(3, 3),
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BorderSizePixel = 0,
					}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				})
			else
				imgPreview = New("ImageLabel", {
					Name = "PreviewImg",
					Size = UDim2.fromOffset(22, 22),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					BackgroundTransparency = 1,
					ScaleType = Enum.ScaleType.Fit,
					Image = "",
					Visible = false,
					ZIndex = 3,
					Parent = pad,
				})
				glyphFallback = New("TextLabel", {
					Name = "Glyph",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Text = pName == "Crosshair" and "+" or (pName == "Custom" and "IMG" or "↖"),
					TextSize = pName == "Custom" and 9 or 14,
					FontFace = Font.new(Creator.Font, Enum.FontWeight.Bold),
					TextColor3 = pName == "MacOSWhite" and Color3.fromHex("#FFFFFF") or Color3.fromHex("#111216"),
					ZIndex = 2,
					Parent = pad,
				})
				cursorMgr:ResolvePreviewImage(pName, function(assetId)
					if imgPreview and imgPreview.Parent then
						imgPreview.Image = assetId
						imgPreview.Visible = true
						if glyphFallback then
							glyphFallback.Visible = false
						end
					end
				end)
			end

			local lbl = New("TextLabel", {
				Name = "PresetLabel",
				Size = UDim2.new(1, 0, 0, 15),
				Position = UDim2.fromOffset(0, 54),
				BackgroundTransparency = 1,
				Text = pDef.Label or pName,
				TextSize = 9,
				TextTruncate = Enum.TextTruncate.AtEnd,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				ThemeTag = { TextColor3 = "Text" },
				TextTransparency = 0.28,
				Parent = card,
			})

			cursorCards[pName] = {
				Stroke = stroke,
				Label = lbl,
				Img = imgPreview,
				Glyph = glyphFallback,
			}

			Creator.AddSignal(card.MouseButton1Click, function()
				cursorMgr:SetPreset(pName)
				if not cursorMgr:IsEnabled() then
					cursorMgr:SetEnabled(true)
					if enableToggle and enableToggle.Set then
						enableToggle:Set(true, false)
					end
				end
			end)
		end
	end

	local function refreshCursorCards()
		local activePreset = cursorMgr:GetPreset()
		local accent = getCurrentAccent()
		local light = isCurrentLight()
		for pName, ref in pairs(cursorCards) do
			local selected = (pName == activePreset)
			ref.Stroke.Thickness = selected and 2 or 1
			ref.Stroke.Color = selected and accent or (light and Color3.fromHex("#B6BCC8") or Color3.new(1, 1, 1))
			ref.Stroke.Transparency = selected and 0.04 or 0.78
			ref.Label.FontFace = Font.new(Creator.Font, selected and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium)
			ref.Label.TextTransparency = selected and 0 or 0.34
		end
		local customRef = cursorCards.Custom
		if customRef and customRef.Img and cursorMgr:GetImage() ~= "" then
			cursorMgr:ResolvePreviewImage("Custom", function(assetId)
				if customRef.Img and customRef.Img.Parent then
					customRef.Img.Image = assetId
					customRef.Img.Visible = true
					if customRef.Glyph then
						customRef.Glyph.Visible = false
					end
				end
			end)
		end
	end
	refreshCursorCards()
	registerRefresh("Cursor", refreshCursorCards)

	local unsubCursor = cursorMgr:OnChange(refreshCursorCards)
	if tab.UIElements and tab.UIElements.Main then
		tab.UIElements.Main.Destroying:Once(function()
			if unsubCursor then
				pcall(unsubCursor)
			end
		end)
	end

	enableToggle = cursorSection:Toggle({
		Title = "Custom macOS Cursor",
		Desc = "Replaces system pointer with native macOS Arrow (auto-pauses in FPS LockCenter)",
		Value = cursorMgr:IsEnabled(),
		Flag = Options.CursorEnabledFlag or "_WindUI_CustomCursor",
		Callback = function(v)
			cursorMgr:SetEnabled(v)
		end,
	})

	cursorSection:Slider({
		Title = "Cursor Size",
		Step = 1,
		Value = {
			Min = 16,
			Max = 40,
			Default = cursorMgr:GetSize(),
		},
		Flag = Options.CursorSizeFlag or "_WindUI_CursorSize",
		Callback = function(v)
			cursorMgr:SetSize(v)
		end,
	})

	cursorSection:Toggle({
		Title = "Only Over WindUI",
		Desc = "Show custom cursor only while hovering WindUI windows and overlays",
		Value = cursorMgr:GetOnlyOverUI(),
		Flag = Options.CursorOnlyOverUIFlag or "_WindUI_CursorOnlyOverUI",
		Callback = function(v)
			cursorMgr:SetOnlyOverUI(v)
		end,
	})

	cursorSection:Input({
		Title = "Custom Cursor Asset / URL",
		Desc = "Paste rbxassetid://... or https://... PNG to use your own cursor",
		Placeholder = "rbxassetid://... or https://.../cursor.png",
		Value = cursorMgr:GetImage(),
		ClearButton = true,
		Flag = Options.CursorImageFlag or "_WindUI_CursorImage",
		Callback = function(val)
			local trimmed = string.gsub(tostring(val or ""), "^%s*(.-)%s*$", "%1")
			if trimmed == "" then
				cursorMgr:SetImage("")
				cursorMgr:SetPreset("MacOS")
			else
				cursorMgr:SetImage(trimmed)
				if not cursorMgr:IsEnabled() then
					cursorMgr:SetEnabled(true)
					if enableToggle and enableToggle.Set then
						enableToggle:Set(true, false)
					end
				end
			end
		end,
	})

	cursorSection:Colorpicker({
		Title = "Cursor Tint Color",
		Desc = "Applies tint to Precision, Glass Ring, and Custom cursors",
		Default = cursorMgr:GetColor(),
		Flag = Options.CursorColorFlag or "_WindUI_CursorColor",
		Callback = function(col)
			cursorMgr:SetColor(col)
		end,
	})
end

-- =========================================================================
-- 5. KEYBIND MENU SECTION
-- =========================================================================
local function buildKeybindSection(tab, Window, WindUI, Options)
	if Options.ShowKeybindMenu == false then
		return
	end
	local kbSection = tab:Section({
		Title = Options.KeybindTitle or "Keybind Menu",
		Opened = true,
	})

	local kmToggle = kbSection:Toggle({
		Title = "Show Keybind Menu HUD",
		Desc = "Draggable macOS glass overlay showing active & bound hotkeys",
		Value = Window.KeybindMenu ~= nil and Window.KeybindMenu.Visible == true,
		Flag = Options.KeybindMenuFlag or "_WindUI_KeybindMenu",
		Callback = function(v)
			if Window.SetKeybindMenuVisible then
				Window:SetKeybindMenuVisible(v)
			end
		end,
	})

	kbSection:Toggle({
		Title = "Active Keybinds Only",
		Desc = "Hide idle keybinds inside the Keybind Menu overlay",
		Value = Window.KeybindMenu ~= nil and Window.KeybindMenu.ShowOnlyActive == true,
		Flag = Options.KeybindActiveOnlyFlag or "_WindUI_KeybindActiveOnly",
		Callback = function(v)
			if Window.KeybindMenu and Window.KeybindMenu.SetShowOnlyActive then
				Window.KeybindMenu:SetShowOnlyActive(v)
			elseif Window.CreateKeybindMenu then
				local km = Window:CreateKeybindMenu({ Visible = kmToggle.Value, ShowOnlyActive = v })
				km:SetShowOnlyActive(v)
			end
		end,
	})

	local toggleKeyInitial = "None"
	if Window.ToggleKey then
		toggleKeyInitial = typeof(Window.ToggleKey) == "EnumItem" and Window.ToggleKey.Name or tostring(Window.ToggleKey)
	end

	kbSection:Keybind({
		Title = "Toggle Window Key",
		Desc = "Press this key anytime to show/hide the main window",
		Value = toggleKeyInitial,
		Mode = "Toggle",
		AllowModeChange = false,
		ShowInMenu = false,
		OnKeyChanged = function(newKey)
			if Window.SetToggleKey then
				Window:SetToggleKey(newKey)
			end
		end,
	})

	kbSection:Button({
		Title = "Reset All Keybinds",
		Desc = "Restore every registered keybind back to its default key & mode",
		Icon = "rotate-ccw",
		Confirm = true,
		ConfirmTitle = "Tap again to reset all keybinds",
		Callback = function()
			if Window.ResetAllKeybinds then
				Window:ResetAllKeybinds()
			end
			WindUI:Notify({
				Title = "Keybinds Reset",
				Content = "All keybinds restored to defaults.",
				Type = "Success",
				Duration = 3,
			})
		end,
	})
end

-- =========================================================================
-- 6. CONFIGURATION PROFILES SECTION
-- =========================================================================
local function buildConfigSection(tab, Window, WindUI, Options)
	if not Window.ConfigManager then
		return
	end
	local cfgSection = tab:Section({
		Title = Options.ConfigTitle or "Configuration",
		Opened = true,
	})

	local cm = Window.ConfigManager
	local activeName = Options.DefaultConfig or "default"

	local nameInput = cfgSection:Input({
		Title = "Profile Name",
		Placeholder = "default",
		Value = activeName,
		OnChange = true,
		ClearButton = true,
		Callback = function(v)
			if v and v ~= "" then
				activeName = v
			end
		end,
	})

	local function listConfigs()
		local list = cm:AllConfigs()
		return (#list > 0) and list or { activeName }
	end

	local autoLoadToggle
	local autoSaveToggle

	local profileDropdown = cfgSection:Dropdown({
		Title = "Saved Profiles",
		Values = listConfigs(),
		Value = activeName,
		Callback = function(selected)
			if selected and selected ~= "" then
				activeName = selected
				nameInput:Set(selected, false, true)
				local cfg = cm:GetConfig(selected)
				if cfg then
					if autoLoadToggle then
						autoLoadToggle:Set(cfg.AutoLoad or false, false)
					end
					if autoSaveToggle then
						autoSaveToggle:Set(cfg.AutoSave or false, false)
					end
				end
			end
		end,
	})

	autoLoadToggle = cfgSection:Toggle({
		Title = "Auto Load on Startup",
		Value = (cm:GetConfig(activeName) and cm:GetConfig(activeName).AutoLoad) or false,
		Callback = function(v)
			local cfg = cm:GetConfig(activeName) or cm:Config(activeName)
			if cfg then
				cfg:SetAutoLoad(v)
			end
		end,
	})

	autoSaveToggle = cfgSection:Toggle({
		Title = "Auto Save Changes",
		Value = (cm:GetConfig(activeName) and cm:GetConfig(activeName).AutoSave) or false,
		Callback = function(v)
			local cfg = cm:GetConfig(activeName) or cm:Config(activeName)
			if cfg then
				cfg:SetAutoSave(v)
			end
		end,
	})

	local actionsRow = cfgSection:HStack({ AutoSpace = false })
	actionsRow:Button({
		Title = "Save",
		Icon = "save",
		Callback = function()
			local cfg = cm:Config(activeName)
			if cfg then
				cfg:SetAutoLoad(autoLoadToggle and autoLoadToggle.Value or false)
				cfg:SetAutoSave(autoSaveToggle and autoSaveToggle.Value or false)
				cfg:Save()
				profileDropdown:Refresh(listConfigs(), true)
				WindUI:Notify({
					Title = "Config Saved",
					Content = "Saved profile '" .. activeName .. "'",
					Type = "Success",
					Duration = 3,
				})
			end
		end,
	})
	actionsRow:Button({
		Title = "Load",
		Icon = "download",
		Callback = function()
			local cfg = cm:CreateConfig(activeName)
			if cfg then
				local ok = cfg:Load()
				WindUI:Notify({
					Title = ok and "Config Loaded" or "Load Failed",
					Content = ok and ("Loaded profile '" .. activeName .. "'") or ("Missing profile '" .. activeName .. "'"),
					Type = ok and "Success" or "Error",
					Duration = 3,
				})
			end
		end,
	})

	local shareRow = cfgSection:HStack({ AutoSpace = false })
	shareRow:Button({
		Title = "Export",
		Icon = "copy",
		Callback = function()
			local cfg = cm:GetConfig(activeName) or cm:Config(activeName)
			if cfg then
				local raw = cfg:Export()
				pcall(function()
					if setclipboard then
						setclipboard(raw)
					elseif toclipboard then
						toclipboard(raw)
					end
				end)
				WindUI:Notify({
					Title = "Config Exported",
					Content = "Copied JSON profile to clipboard",
					Type = "Info",
					Duration = 3,
				})
			end
		end,
	})
	shareRow:Button({
		Title = "Import",
		Icon = "upload",
		Callback = function()
			Window:Prompt({
				Title = "Import Config JSON",
				Placeholder = "Paste exported JSON here...",
				ConfirmText = "Import",
				Callback = function(text)
					local cfg = cm:Config(activeName)
					local ok, err = cfg:Import(text, true)
					if ok then
						profileDropdown:Refresh(listConfigs(), true)
					end
					WindUI:Notify({
						Title = ok and "Imported" or "Import Error",
						Content = ok and ("Applied JSON to '" .. activeName .. "'") or tostring(err),
						Type = ok and "Success" or "Error",
						Duration = 3,
					})
				end,
			})
		end,
	})

	cfgSection:Button({
		Title = "Delete Profile",
		Icon = "trash-2",
		Confirm = true,
		ConfirmTitle = "Tap again to delete selected profile",
		Callback = function()
			local ok, msg = cm:DeleteConfig(activeName)
			profileDropdown:Refresh(listConfigs(), true)
			WindUI:Notify({
				Title = ok and "Deleted" or "Error",
				Content = tostring(msg),
				Type = ok and "Warning" or "Error",
				Duration = 3,
			})
		end,
	})
end

function SettingsTab.Create(Window, WindUI, Options)
	Options = typeof(Options) == "table" and Options or {}

	local defaultSettingsIcon = (WindUI and WindUI.Creator and WindUI.Creator.Icon and WindUI.Creator.Icon("sfsymbols:gearshapeFill"))
		and "sfsymbols:gearshapeFill"
		or "settings"

	local tab = Window:Tab({
		Title = Options.Title or "Settings",
		Icon = Options.Icon or defaultSettingsIcon,
		Desc = Options.Desc,
		_IsSettingsTab = true,
	})

	local refreshers = {}
	local function registerRefresh(key, fn)
		refreshers[key] = fn
	end
	local function refreshAllPreviews()
		for _, fn in pairs(refreshers) do
			pcall(fn)
		end
	end

	buildAppearanceSection(tab, Window, WindUI, Options, registerRefresh)
	buildChromeSection(tab, Window, WindUI, Options, registerRefresh)
	buildNotificationSection(tab, Window, WindUI, Options, registerRefresh)
	buildCursorSection(tab, Window, WindUI, Options, registerRefresh)
	buildKeybindSection(tab, Window, WindUI, Options)
	buildConfigSection(tab, Window, WindUI, Options)

	if Options.ShowUnload ~= false then
		local sysSection = tab:Section({
			Title = Options.SystemTitle or "System",
			Opened = true,
		})
		sysSection:Button({
			Title = "Unload WindUI",
			Icon = "power",
			Variant = "Destructive",
			Confirm = true,
			ConfirmTitle = "Confirm Unload UI?",
			Callback = function()
				Window:Destroy()
			end,
		})
	end

	-- Keep all live visual previews synchronized whenever Theme, LayoutMode, Style, or Tab visibility changes!
	local unsubTheme = Creator.OnThemeChange and Creator:OnThemeChange(refreshAllPreviews)
	local unsubLayout = Window.OnLayoutModeChanged and Window:OnLayoutModeChanged(refreshAllPreviews)
	local unsubStyle = Window.OnStyleChanged and Window:OnStyleChanged(refreshAllPreviews)
	if tab.UIElements and tab.UIElements.ContainerFrame then
		Creator.AddSignal(tab.UIElements.ContainerFrame:GetPropertyChangedSignal("Visible"), function()
			if tab.UIElements.ContainerFrame.Visible then
				refreshAllPreviews()
			end
		end)
	end
	if tab.UIElements and tab.UIElements.Main then
		tab.UIElements.Main.Destroying:Once(function()
			if unsubTheme then
				pcall(unsubTheme)
			end
			if unsubLayout then
				pcall(unsubLayout)
			end
			if unsubStyle then
				pcall(unsubStyle)
			end
		end)
	end

	tab.RefreshPreviews = refreshAllPreviews
	return tab
end

return SettingsTab
