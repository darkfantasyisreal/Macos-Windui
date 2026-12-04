local NavBar = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local RunService = cloneref(game:GetService("RunService"))
local UserInputService = cloneref(game:GetService("UserInputService"))

local Creator = require("../../modules/Creator")
local LiquidBlurEngine = require("../../modules/LiquidBlurEngine")
local EdgeHandle = require("../ui/EdgeHandle")
local FrostedGlass = require("../ui/FrostedGlass")
local New = Creator.New
local Tween = Creator.Tween

local SHADOW_SLICE_ASSET = "rbxassetid://8992230677"
local SHADOW_SLICE_CENTER = Rect.new(99, 99, 99, 99)

local ISLAND_HEIGHT = 44
local LENS_HEIGHT = 34
local LENS_BULGE_EXTRA_H = 18 -- 34px rest -> 52px peak bulge (+4px above & +4px below 44px dock, 100% unclipped!)
local LENS_BULGE_EXTRA_W = 14
local ORB_COLLAPSED_W = 44
local ORB_EXPANDED_W = 104
local ISLAND_GAP = 8
local SHADOW_MARGIN_X = 12
local SHADOW_MARGIN_Y = 12
local CENTER_Y = math.floor(ISLAND_HEIGHT * 0.5) -- 22

local HUB_CARD_W = 216
local HUB_CARD_PAD = 12
local HUB_TAIL_H = 7
local HUB_HOLD_SECONDS = 0.36

-- Anti-AI-Slop Pearlescent Windows 11 Glass Oil Palettes (soft warm gold -> delicate lilac -> airy sky)
local WIN11_OIL_COLOR_DARK = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromHex("#F6DDA8")),
	ColorSequenceKeypoint.new(0.36, Color3.fromHex("#D0C1FA")),
	ColorSequenceKeypoint.new(0.70, Color3.fromHex("#9ADDF8")),
	ColorSequenceKeypoint.new(1.0, Color3.fromHex("#F6DDA8")),
})
local WIN11_OIL_COLOR_LIGHT = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromHex("#F3CF86")),
	ColorSequenceKeypoint.new(0.36, Color3.fromHex("#BEAAFA")),
	ColorSequenceKeypoint.new(0.70, Color3.fromHex("#7BCEF5")),
	ColorSequenceKeypoint.new(1.0, Color3.fromHex("#F3CF86")),
})
local MACOS_QUARTZ_RIM_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
	ColorSequenceKeypoint.new(0.50, Color3.fromHex("#DCDFE6")),
	ColorSequenceKeypoint.new(1.0, Color3.fromHex("#F5F6F9")),
})

local function normalizeNavPosition(pos)
	if type(pos) ~= "string" then
		return "Bottom"
	end
	local s = string.lower((pos:gsub("%s+", "")))
	if s == "top" or s == "up" or s == "tren" or s == "trên" or s == "north" then
		return "Top"
	elseif s == "left" or s == "trai" or s == "trái" or s == "west" then
		return "Left"
	elseif s == "right" or s == "phai" or s == "phải" or s == "east" then
		return "Right"
	end
	return "Bottom"
end

local function getEdgeAnchors(pos)
	if pos == "Top" then
		return Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 2), UDim2.new(0.5, 0, 0, -86)
	elseif pos == "Left" then
		return Vector2.new(0, 0.5), UDim2.new(0, 2, 0.5, 0), UDim2.new(0, -86, 0.5, 0)
	elseif pos == "Right" then
		return Vector2.new(1, 0.5), UDim2.new(1, -2, 0.5, 0), UDim2.new(1, 86, 0.5, 0)
	end
	return Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -2), UDim2.new(0.5, 0, 1, 86)
end

local function isTintableIcon(iconStr, iconThemed, customColor)
	if customColor ~= nil then
		return false
	end
	if iconThemed == false then
		return false
	end
	if type(iconStr) ~= "string" or iconStr == "" then
		return true
	end
	if
		string.find(iconStr, "^rbxassetid://")
		or string.find(iconStr, "^https?://")
		or string.find(iconStr, "^rbxthumb://")
	then
		return iconThemed == true
	end
	return true
end

local function isFiniteNumber(v)
	return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

local function stepCriticallyDamped(x, v, target, omega, dt)
	local expTerm = math.exp(-omega * dt)
	local delta = x - target
	local temp = (v + omega * delta) * dt
	local nextX = target + (delta + temp) * expTerm
	local nextV = (v - omega * temp) * expTerm
	return nextX, nextV
end

-- Underdamped organic liquid spring (zeta < 1 gives authentic surface-tension swell & settle)
local function stepLiquidSpring(x, v, target, omega, zeta, dt)
	local f = 1 + 2 * dt * zeta * omega
	local oo = omega * omega
	local hoo = dt * oo
	local hhoo = dt * hoo
	local detInv = 1 / (f + hhoo)
	local detX = f * x + dt * v + hhoo * target
	local detV = v + hoo * (target - x)
	return detX * detInv, detV * detInv
end

local function resolveHubTagColor(col)
	if typeof(col) == "Color3" then
		return col
	elseif type(col) == "string" and col ~= "" then
		local ok, parsed = pcall(Color3.fromHex, col)
		if ok and typeof(parsed) == "Color3" then
			return parsed
		end
	end
	return nil
end

local function makeTabMonogram(title)
	local clean = tostring(title or "T"):gsub("<[^>]+>", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if clean == "" then
		return "T"
	end
	local words = {}
	for w in string.gmatch(clean, "%S+") do
		table.insert(words, w)
	end
	if #words >= 2 then
		return string.upper(string.sub(words[1], 1, 1) .. string.sub(words[2], 1, 1))
	end
	return string.upper(string.sub(clean, 1, math.min(2, #clean)))
end

-- ============================================================================
-- Unclipped Convex Magnifying Liquid Glass Active Lens
-- ============================================================================
local function buildActiveLensUI(initialWin11)
	local initCorner = initialWin11 and UDim.new(0, 6) or UDim.new(1, 0)

	local LensDropShadow = New("ImageLabel", {
		Name = "LiquidLensShadow",
		Size = UDim2.fromOffset(88, LENS_HEIGHT + 12),
		Position = UDim2.new(0, 0, 0, CENTER_Y + 2),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		Image = SHADOW_SLICE_ASSET,
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = SHADOW_SLICE_CENTER,
		Visible = false,
		ZIndex = 11,
	})

	local LensScale = New("UIScale", { Scale = 1 })

	local LensRimGradient = New("UIGradient", {
		Rotation = 135,
		Color = MACOS_QUARTZ_RIM_COLOR,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.08),
			NumberSequenceKeypoint.new(0.35, 0.68),
			NumberSequenceKeypoint.new(0.70, 0.78),
			NumberSequenceKeypoint.new(1.0, 0.24),
		}),
	})

	local LensRimStroke = New("UIStroke", {
		Name = "LiquidLensStroke",
		Thickness = 1.15,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.34,
	}, {
		LensRimGradient,
	})

	-- Clean neutral optical quartz dome luminance (zero icy-blue cast or milky haze)
	local LensBaseGradient = New("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#F4F5F8")),
			ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FAFBFD")),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.72),
			NumberSequenceKeypoint.new(0.48, 0.92),
			NumberSequenceKeypoint.new(1.0, 0.78),
		}),
	})

	-- Curved spherical Liquid Glass dome specular overlay (clips cleanly to pill/rounded corner radius)
	local LensDomeCorner = New("UICorner", { CornerRadius = initCorner })
	local LensDomeSheenGrad = New("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.5, Color3.fromHex("#F5F6FA")),
			ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.80),
			NumberSequenceKeypoint.new(0.30, 0.96),
			NumberSequenceKeypoint.new(0.76, 1.0),
			NumberSequenceKeypoint.new(1.0, 0.90),
		}),
	})
	local LensDomeSheen = New("Frame", {
		Name = "LensDomeSheen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = not initialWin11,
		ZIndex = 11,
	}, {
		LensDomeCorner,
		LensDomeSheenGrad,
	})

	-- Windows 11 Animated Iridescent Glass Oil sheen on the active taskbar pill (soft gold/lilac/sky)
	local LensOilCorner = New("UICorner", { CornerRadius = initCorner })
	local LensOilSheenGrad = New("UIGradient", {
		Name = "Win11LensOilGrad",
		Rotation = 45,
		Color = WIN11_OIL_COLOR_DARK,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.78),
			NumberSequenceKeypoint.new(0.36, 0.86),
			NumberSequenceKeypoint.new(0.70, 0.79),
			NumberSequenceKeypoint.new(1.0, 0.87),
		}),
	})
	local LensOilSheen = New("Frame", {
		Name = "Win11OilSheen",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = initialWin11 == true,
		ZIndex = 11,
	}, {
		LensOilCorner,
		LensOilSheenGrad,
	})

	-- Signature Windows 11 Taskbar Active Accent Pill (16×3px centered bottom / 3×16px outer edge when vertical)
	local Win11TaskbarAccentBar = New("Frame", {
		Name = "Win11TaskbarAccentBar",
		Size = UDim2.fromOffset(16, 3),
		Position = UDim2.new(0.5, 0, 1, -2),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Color3.fromHex("#60CDFF"),
		BorderSizePixel = 0,
		Visible = initialWin11 == true,
		ZIndex = 13,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	-- Prismatic Snell rim dispersion halo visible during high-velocity Liquid Glass bulge/glide
	local PrismaticStroke = New("UIStroke", {
		Name = "PrismaticDispersionRim",
		Thickness = 1.45,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
	}, {
		New("UIGradient", {
			Rotation = 22,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#70D6FF")),
				ColorSequenceKeypoint.new(0.50, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#C8B6FF")),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.24),
				NumberSequenceKeypoint.new(0.50, 0.82),
				NumberSequenceKeypoint.new(1.0, 0.30),
			}),
		}),
	})

	-- Retired flat horizontal lines kept hidden for backward compatibility
	local LensTopMeniscus = New("Frame", {
		Name = "TopMeniscus",
		Size = UDim2.fromOffset(0, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 21,
	})
	local LensBottomCaustic = New("Frame", {
		Name = "BottomCaustic",
		Size = UDim2.fromOffset(0, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 21,
	})

	-- Inner pill-clipped refraction viewport: magnifies both blurred underlying GUI & Tab labels!
	local MagnifiedTabScale = New("UIScale", { Scale = 1.04 })
	local MagnifiedTabRow = New("Frame", {
		Name = "MagnifiedTabRow",
		Size = UDim2.fromOffset(240, ISLAND_HEIGHT),
		Position = UDim2.fromOffset(0, 0),
		AnchorPoint = Vector2.new(0, 0),
		BackgroundTransparency = 1,
		ZIndex = 18,
	}, {
		MagnifiedTabScale,
	})

	local OccluderCorner = New("UICorner", { CornerRadius = initCorner })
	local LensBackdropOccluder = New("Frame", {
		Name = "LensBackdropOccluder",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#161821"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 10,
	}, {
		OccluderCorner,
	})

	local BackdropCorner = New("UICorner", { CornerRadius = initCorner })
	local LensBackdropHost = New("Frame", {
		Name = "LensBackdropRefractor",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 10,
	}, {
		BackdropCorner,
	})

	local PrismaticCorner = New("UICorner", { CornerRadius = initCorner })
	local PrismaticRing = New("Frame", {
		Name = "PrismaticRing",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 11,
	}, {
		PrismaticCorner,
		PrismaticStroke,
	})

	local ClipCorner = New("UICorner", { CornerRadius = initCorner })
	local LensMagnifierClip = New("Frame", {
		Name = "LensMagnifierClip",
		Size = UDim2.new(1, -4, 1, -4),
		Position = UDim2.fromOffset(2, 2),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 10,
	}, {
		ClipCorner,
		LensBackdropOccluder,
		LensBackdropHost,
		MagnifiedTabRow,
	})
	MagnifiedTabRow.Visible = false

	-- Retained inactive for backward API field compatibility
	local LensSpriteA = New("ImageLabel", { Name = "LiquidGlassSpriteA", BackgroundTransparency = 1, ImageTransparency = 1, Visible = false })
	local LensSpriteB = New("ImageLabel", { Name = "LiquidGlassSpriteB", BackgroundTransparency = 1, ImageTransparency = 1, Visible = false })

	local RootCorner = New("UICorner", { CornerRadius = initCorner })
	local ActiveGlassLens = New("Frame", {
		Name = "ActiveLiquidGlassLens",
		Size = UDim2.fromOffset(78, LENS_HEIGHT),
		Position = UDim2.new(0, 0, 0, CENTER_Y),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Color3.fromHex("#F8FAFF"),
		BackgroundTransparency = 0.28,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		Visible = false,
		ZIndex = 9,
	}, {
		LensScale,
		RootCorner,
		LensBaseGradient,
		LensRimStroke,
		PrismaticRing,
		LensMagnifierClip,
		LensDomeSheen,
		LensOilSheen,
		Win11TaskbarAccentBar,
		LensTopMeniscus,
		LensBottomCaustic,
		LensSpriteA,
		LensSpriteB,
	})

	return {
		DropShadow = LensDropShadow,
		Scale = LensScale,
		RimGradient = LensRimGradient,
		RimStroke = LensRimStroke,
		PrismaticStroke = PrismaticStroke,
		BaseGradient = LensBaseGradient,
		DomeSheen = LensDomeSheen,
		DomeSheenGrad = LensDomeSheenGrad,
		OilSheen = LensOilSheen,
		OilSheenGrad = LensOilSheenGrad,
		Win11AccentBar = Win11TaskbarAccentBar,
		Corners = { RootCorner, ClipCorner, OccluderCorner, BackdropCorner, PrismaticCorner, LensDomeCorner, LensOilCorner },
		TopMeniscus = LensTopMeniscus,
		BottomCaustic = LensBottomCaustic,
		MagnifierClip = LensMagnifierClip,
		Occluder = LensBackdropOccluder,
		MagnifiedTabRow = MagnifiedTabRow,
		MagnifiedTabScale = MagnifiedTabScale,
		BackdropHost = LensBackdropHost,
		SpriteA = LensSpriteA,
		SpriteB = LensSpriteB,
		Root = ActiveGlassLens,
	}
end

-- ============================================================================
-- Side Tooltip & Hub Info Popover (Zero CanvasGroups!)
-- ============================================================================
local function buildSideTabTooltip(BarFrame)
	local SideTooltipLabel = New("TextLabel", {
		Name = "Title",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = "X",
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 11,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		TextColor3 = Color3.fromHex("#F5F5F7"),
		ZIndex = 142,
	})
	local SideTooltipStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.80,
	})
	local SideTabTooltip = New("Frame", {
		Name = "SideTabTooltip",
		Size = UDim2.new(0, 0, 0, 24),
		AutomaticSize = "X",
		BackgroundColor3 = Color3.fromHex("#181A22"),
		BackgroundTransparency = 0.14,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 140,
		Parent = BarFrame,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		SideTooltipStroke,
		New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }),
		SideTooltipLabel,
	})
	return {
		Frame = SideTabTooltip,
		Label = SideTooltipLabel,
		Stroke = SideTooltipStroke,
	}
end

local function buildHubInfoUI(BarFrame, Window, appIconName, createIconFrame)
	local HubInfoShadow = New("ImageLabel", {
		Name = "HubInfoShadow",
		Size = UDim2.fromOffset(HUB_CARD_W + 24, 128),
		Position = UDim2.fromOffset(0, 0),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		Image = SHADOW_SLICE_ASSET,
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = SHADOW_SLICE_CENTER,
		Visible = false,
		ZIndex = 128,
		Parent = BarFrame,
	})

	local HubInfoScale = New("UIScale", { Scale = 0.92 })
	local HubInfoStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.80,
	})
	local HubInfoTailStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.80,
	})
	local HubInfoMeniscus = New("Frame", {
		Name = "TopMeniscus",
		Size = UDim2.new(1, -24, 0, 1),
		Position = UDim2.new(0.5, 0, 0, 1),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.50,
		BorderSizePixel = 0,
		ZIndex = 4,
	})

	local HubInfoIconStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.86,
	})
	local HubInfoIconObj = createIconFrame(appIconName, "HubInfo_AppIcon", 19, "Icon")
	local HubInfoIconBadge = New("Frame", {
		Name = "AppBadge",
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.90,
		BorderSizePixel = 0,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 9) }),
		HubInfoIconStroke,
		HubInfoIconObj,
	})

	local HubInfoTitle = New("TextLabel", {
		Name = "HubTitle",
		Size = UDim2.new(1, -48, 0, 16),
		BackgroundTransparency = 1,
		Text = tostring(Window.Title or "WindUI"),
		TextSize = 13,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Bold),
		TextColor3 = Color3.fromHex("#F5F5F7"),
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
	})

	local HubInfoVersionLabel = New("TextLabel", {
		Name = "VersionText",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = "X",
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 9,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		TextColor3 = Color3.fromHex("#EBEBEB"),
	})
	local HubInfoVersionStroke = New("UIStroke", {
		Thickness = 1,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.86,
	})
	local HubInfoVersionPill = New("Frame", {
		Name = "VersionPill",
		Size = UDim2.new(0, 0, 0, 16),
		AutomaticSize = "X",
		Position = UDim2.new(1, 0, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.90,
		BorderSizePixel = 0,
		Visible = false,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		HubInfoVersionStroke,
		New("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
		HubInfoVersionLabel,
	})

	local HubInfoAuthor = New("TextLabel", {
		Name = "HubAuthor",
		Size = UDim2.new(1, 0, 0, 13),
		Position = UDim2.fromOffset(0, 17),
		BackgroundTransparency = 1,
		Text = tostring(Window.Author or "WindUI • Liquid Glass"),
		TextSize = 11,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextColor3 = Color3.fromHex("#AEAEB2"),
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
	})

	local HubInfoHeader = New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
	}, {
		HubInfoIconBadge,
		New("Frame", {
			Size = UDim2.new(1, -42, 1, 0),
			Position = UDim2.fromOffset(42, 0),
			BackgroundTransparency = 1,
		}, {
			HubInfoTitle,
			HubInfoVersionPill,
			HubInfoAuthor,
		}),
	})

	local HubInfoDiv1 = New("Frame", {
		Name = "Divider1",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.90,
		BorderSizePixel = 0,
		Visible = false,
		LayoutOrder = 2,
	})

	local HubInfoDesc = New("TextLabel", {
		Name = "HubDesc",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 11,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
		TextColor3 = Color3.fromHex("#D1D1D6"),
		TextXAlignment = "Left",
		TextWrapped = true,
		Visible = false,
		LayoutOrder = 3,
	})

	local HubInfoTagsRow = New("Frame", {
		Name = "TagsRow",
		Size = UDim2.new(1, 0, 0, 17),
		BackgroundTransparency = 1,
		Visible = false,
		LayoutOrder = 4,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 5),
		}),
	})

	local HubInfoDiv2 = New("Frame", {
		Name = "Divider2",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.90,
		BorderSizePixel = 0,
		LayoutOrder = 5,
	})

	local HubInfoStatusText = New("TextLabel", {
		Name = "StatusText",
		Size = UDim2.new(0.68, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "NewForm • MacOS",
		TextSize = 10,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextColor3 = Color3.fromHex("#98989D"),
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
	})
	local HubInfoBrandText = New("TextLabel", {
		Name = "BrandText",
		Size = UDim2.new(0.32, 0, 1, 0),
		Position = UDim2.fromScale(0.68, 0),
		BackgroundTransparency = 1,
		Text = "WindUI",
		TextSize = 10,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		TextColor3 = Color3.fromHex("#98989D"),
		TextXAlignment = "Right",
	})
	local HubInfoFooter = New("Frame", {
		Name = "Footer",
		Size = UDim2.new(1, 0, 0, 13),
		BackgroundTransparency = 1,
		LayoutOrder = 6,
	}, {
		HubInfoStatusText,
		HubInfoBrandText,
	})

	local HubInfoBodyLayout = New("UIListLayout", {
		FillDirection = "Vertical",
		SortOrder = "LayoutOrder",
		Padding = UDim.new(0, 6),
	})
	local HubInfoBody = New("Frame", {
		Name = "Body",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		New("UIPadding", {
			PaddingLeft = UDim.new(0, HUB_CARD_PAD),
			PaddingRight = UDim.new(0, HUB_CARD_PAD),
			PaddingTop = UDim.new(0, HUB_CARD_PAD),
			PaddingBottom = UDim.new(0, HUB_CARD_PAD),
		}),
		HubInfoBodyLayout,
		HubInfoHeader,
		HubInfoDiv1,
		HubInfoDesc,
		HubInfoTagsRow,
		HubInfoDiv2,
		HubInfoFooter,
	})

	-- Pure Frame (zero CanvasGroup!)
	local HubInfoCard = New("Frame", {
		Name = "HubInfoCard",
		Size = UDim2.fromOffset(HUB_CARD_W, 92),
		BackgroundColor3 = Color3.fromHex("#181A22"),
		BackgroundTransparency = 0.16,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 14) }),
		HubInfoStroke,
		HubInfoMeniscus,
		HubInfoBody,
	})

	local HubInfoTailDiamond = New("Frame", {
		Name = "TailDiamond",
		Size = UDim2.fromOffset(10, 10),
		Position = UDim2.fromOffset(6, -5),
		AnchorPoint = Vector2.new(0.5, 0),
		Rotation = 45,
		BackgroundColor3 = Color3.fromHex("#181A22"),
		BackgroundTransparency = 0.16,
		BorderSizePixel = 0,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 2) }),
		HubInfoTailStroke,
	})
	local HubInfoTailWrap = New("Frame", {
		Name = "HubInfoTail",
		Size = UDim2.fromOffset(12, HUB_TAIL_H + 1),
		Position = UDim2.fromOffset(24, 91),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 3,
	}, {
		HubInfoTailDiamond,
	})
	local HubInfoTailBridge = New("Frame", {
		Name = "TailBridge",
		Size = UDim2.fromOffset(12, 2),
		Position = UDim2.fromOffset(24, 91),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromHex("#181A22"),
		BackgroundTransparency = 0.16,
		BorderSizePixel = 0,
		ZIndex = 4,
	})

	local HubInfoPopover = New("Frame", {
		Name = "HubInfoPopover",
		Size = UDim2.fromOffset(HUB_CARD_W, 99),
		Position = UDim2.fromOffset(0, 0),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		Visible = false,
		ZIndex = 130,
		Parent = BarFrame,
	}, {
		HubInfoScale,
		HubInfoCard,
		HubInfoTailWrap,
		HubInfoTailBridge,
	})

	return {
		Shadow = HubInfoShadow,
		Scale = HubInfoScale,
		Stroke = HubInfoStroke,
		TailStroke = HubInfoTailStroke,
		Meniscus = HubInfoMeniscus,
		IconStroke = HubInfoIconStroke,
		IconObj = HubInfoIconObj,
		IconBadge = HubInfoIconBadge,
		Title = HubInfoTitle,
		VersionLabel = HubInfoVersionLabel,
		VersionStroke = HubInfoVersionStroke,
		VersionPill = HubInfoVersionPill,
		Author = HubInfoAuthor,
		Div1 = HubInfoDiv1,
		Desc = HubInfoDesc,
		TagsRow = HubInfoTagsRow,
		Div2 = HubInfoDiv2,
		StatusText = HubInfoStatusText,
		BrandText = HubInfoBrandText,
		BodyLayout = HubInfoBodyLayout,
		Card = HubInfoCard,
		TailDiamond = HubInfoTailDiamond,
		TailWrap = HubInfoTailWrap,
		TailBridge = HubInfoTailBridge,
		Popover = HubInfoPopover,
	}
end

-- ============================================================================
-- Main NavBar Constructor
-- ============================================================================
function NavBar.New(Window, WindUI, Config)
	Config = typeof(Config) == "table" and Config or {}

	local liquidOilEnabled = Config.LiquidOil ~= false
	local liquidLensEnabled = Config.LiquidGlassLens ~= false
	local hasExplicitTrans = Config.GlassTransparency ~= nil
	local baseGlassTransparency = hasExplicitTrans
		and math.clamp(tonumber(Config.GlassTransparency) or 0.18, 0, 0.88)
		or nil

	local isTouchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	local initialPosition = normalizeNavPosition(
		Config.Position or Config.Edge or (Window and Window.NavBarPosition) or "Bottom"
	)

	local initialWin11 = Window and Window.IsWindows11 == true

	local Nav = {
		Enabled = false,
		Style = initialWin11 and "Windows11" or "MacOS",
		WindowVisible = true,
		LibraryHidden = false,
		UserHidden = false,
		Position = initialPosition,
		TabPills = {},
		ActiveTabIndex = nil,
		PreviousNonSettingsTab = nil,
		Destroyed = false,
		LiquidOil = liquidOilEnabled,
		LiquidGlassLens = liquidLensEnabled,
		LeftExpanded = false,
		RightExpanded = false,
		UIElements = {},
	}

	local function isWin11Style()
		return Nav.Style == "Windows11"
	end

	local function isVertical()
		return Nav.Position == "Left" or Nav.Position == "Right"
	end

	local Connections = {}
	local function track(sig, fn)
		local conn = Creator.AddSignal(sig, fn)
		table.insert(Connections, conn)
		return conn
	end

	local function resolveMacIcon(sfName, lucideFallback)
		if Creator.Icon(sfName) then
			return sfName
		end
		return lucideFallback
	end

	local function isLightTheme()
		if Creator.IsThemeDark then
			return not Creator.IsThemeDark(Creator.Theme)
		end
		local name = string.lower(tostring(Creator.Theme or ""))
		return string.find(name, "light", 1, true) ~= nil
	end

	local function resolveGlassDockColors(light)
		if isWin11Style() then
			local winT = baseGlassTransparency ~= nil and baseGlassTransparency or (light and 0.10 or 0.14)
			local winCol = light and Color3.fromHex("#F3F3F3") or Color3.fromHex("#1F1F1F")
			return winCol, winT
		end
		-- True Apple Liquid Glass crystal translucency (lets Vogel Disk blur & scene refract right through!)
		local glassT = baseGlassTransparency ~= nil and baseGlassTransparency or (light and 0.22 or 0.26)
		local baseCol = light and Color3.fromHex("#F6F8FD") or Color3.fromHex("#161923")
		if Creator.GetThemeProperty and Creator.Theme then
			local wb = Creator.GetThemeProperty("WindowBackground", Creator.Theme)
			if typeof(wb) == "Color3" then
				baseCol = baseCol:Lerp(wb, light and 0.14 or 0.24)
			end
		end
		return baseCol, glassT
	end

	local function createIconFrame(iconName, nameTag, sizePx, themeKey, isThemeTag)
		local shouldTag = isThemeTag
		if shouldTag == nil then
			shouldTag = isTintableIcon(iconName, Window and Window.IconThemed, nil)
		end
		local obj = Creator.Image(
			iconName,
			nameTag,
			0,
			Window.Folder,
			"NavBar",
			true,
			shouldTag,
			themeKey or "Icon"
		)
		obj.Size = UDim2.fromOffset(sizePx, sizePx)
		obj.AnchorPoint = Vector2.new(0.5, 0.5)
		obj.Position = UDim2.new(0.5, 0, 0.5, 0)
		return obj
	end

	local actionBtnCorners = {}
	local function makeRoundActionBtn(name, iconName, iconSize, widthPx, heightPx, order)
		local iconObj = createIconFrame(iconName, "NavBar_" .. name, iconSize, "Icon")
		local scaleObj = New("UIScale", { Scale = 1 })
		local btnCorner = New("UICorner", { CornerRadius = isWin11Style() and UDim.new(0, 6) or UDim.new(1, 0) })
		local btnStroke = New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Color3.new(1, 1, 1),
			Transparency = 1,
		})

		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(widthPx, heightPx),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			LayoutOrder = order,
		}, {
			scaleObj,
			btnCorner,
			btnStroke,
			iconObj,
		})
		table.insert(actionBtnCorners, btnCorner)

		track(btn.MouseButton1Down, function()
			Tween(scaleObj, 0.08, { Scale = 0.88 }):Play()
		end)
		track(btn.InputEnded, function()
			Tween(scaleObj, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		end)

		return btn, iconObj, scaleObj, btnStroke
	end

	-- ========================================================================
	-- True Curved Liquid Glass / Fluent Acrylic Island Builder (ZERO flat meniscus overhangs!)
	-- ========================================================================
	local Islands = {}

	local function makeGlassIsland(name, widthPx, layoutOrder)
		local initIslandCorner = isWin11Style() and UDim.new(0, 10) or UDim.new(1, 0)

		local shadow = New("ImageLabel", {
			Name = name .. "Shadow",
			Size = UDim2.new(1, 24, 1, 24),
			Position = UDim2.new(0.5, 0, 0.5, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = SHADOW_SLICE_ASSET,
			ImageColor3 = Color3.new(0, 0, 0),
			ImageTransparency = 0.54,
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = SHADOW_SLICE_CENTER,
			ZIndex = 1,
		})

		local rimGrad = New("UIGradient", {
			Rotation = 135,
			Color = MACOS_QUARTZ_RIM_COLOR,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.10),
				NumberSequenceKeypoint.new(0.36, 0.70),
				NumberSequenceKeypoint.new(0.72, 0.82),
				NumberSequenceKeypoint.new(1.0, 0.28),
			}),
		})

		local rimStroke = New("UIStroke", {
			Name = "OpticalRimStroke",
			Thickness = 1.15,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Color3.new(1, 1, 1),
			Transparency = 0.36,
		}, {
			rimGrad,
		})

		-- Curved Inner Double-Refraction Glass Bevel (MacOS Liquid Glass depth; hidden in Windows 11)
		local innerRimCorner = New("UICorner", { CornerRadius = initIslandCorner })
		local innerRimStroke = New("UIStroke", {
			Name = "InnerRefractStroke",
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Color3.new(1, 1, 1),
			Transparency = 0.88,
		}, {
			New("UIGradient", {
				Rotation = -45,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.24),
					NumberSequenceKeypoint.new(0.50, 0.90),
					NumberSequenceKeypoint.new(1.0, 0.42),
				}),
			}),
		})
		local innerRim = New("Frame", {
			Name = "InnerRefractRim",
			Size = UDim2.new(1, -2, 1, -2),
			Position = UDim2.fromOffset(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = not isWin11Style(),
			ZIndex = 7,
		}, {
			innerRimCorner,
			innerRimStroke,
		})

		-- Curved Spherical Liquid Dome Sheen (clean neutral quartz refraction for MacOS)
		local surfaceFrostCorner = New("UICorner", { CornerRadius = initIslandCorner })
		local surfaceFrostGrad = New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.45, Color3.fromHex("#F5F6FA")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.86),
				NumberSequenceKeypoint.new(0.28, 0.97),
				NumberSequenceKeypoint.new(0.74, 1.0),
				NumberSequenceKeypoint.new(1.0, 0.93),
			}),
		})

		local surfaceFrost = New("Frame", {
			Name = "LiquidDomeSheen",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Visible = not isWin11Style(),
			ZIndex = 6,
		}, {
			surfaceFrostCorner,
			surfaceFrostGrad,
		})

		-- Windows 11 Animated Iridescent Glass Oil layer (soft warm gold -> lilac -> airy sky)
		local oilSheenCorner = New("UICorner", { CornerRadius = initIslandCorner })
		local oilSheenGrad = New("UIGradient", {
			Name = "Win11OilGrad",
			Rotation = 25,
			Color = WIN11_OIL_COLOR_DARK,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.81),
				NumberSequenceKeypoint.new(0.36, 0.87),
				NumberSequenceKeypoint.new(0.70, 0.82),
				NumberSequenceKeypoint.new(1.0, 0.88),
			}),
		})
		local oilSheen = New("Frame", {
			Name = "Win11OilSheen",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Visible = isWin11Style() and liquidOilEnabled,
			ZIndex = 5,
		}, {
			oilSheenCorner,
			oilSheenGrad,
		})

		local backdropCorner = New("UICorner", { CornerRadius = initIslandCorner })
		local backdropClip = New("Frame", {
			Name = "BackdropRefractClip",
			Size = UDim2.new(1, -2, 1, -2),
			Position = UDim2.fromOffset(1, 1),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 3,
		}, {
			backdropCorner,
		})

		local oilA = New("ImageLabel", { Name = "LiquidOilSpriteA", BackgroundTransparency = 1, ImageTransparency = 1, Visible = false })
		local oilB = New("ImageLabel", { Name = "LiquidOilSpriteB", BackgroundTransparency = 1, ImageTransparency = 1, Visible = false })

		-- Retired flat horizontal meniscus bars kept hidden (0% overhang artifacts!)
		local topMeniscus = New("Frame", {
			Name = "TopMeniscus",
			Size = UDim2.fromOffset(0, 1),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 7,
		})
		local bottomLip = New("Frame", {
			Name = "BottomBevelLip",
			Size = UDim2.fromOffset(0, 1),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 7,
		})

		local shellCorner = New("UICorner", { CornerRadius = initIslandCorner })
		local initCol, initT = resolveGlassDockColors(isLightTheme())
		local shell = New("Frame", {
			Name = name,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = initCol,
			BackgroundTransparency = initT,
			BorderSizePixel = 0,
			ClipsDescendants = false,
			Active = true,
			ZIndex = 2,
		}, {
			shellCorner,
			backdropClip,
			oilSheen,
			surfaceFrost,
			innerRim,
			rimStroke,
			oilA,
			oilB,
			topMeniscus,
			bottomLip,
		})

		local wrapper = New("Frame", {
			Name = name .. "Wrapper",
			Size = UDim2.fromOffset(widthPx, ISLAND_HEIGHT),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ClipsDescendants = false,
			LayoutOrder = layoutOrder,
		}, {
			shadow,
			shell,
		})

		local island = {
			Wrapper = wrapper,
			Shadow = shadow,
			Shell = shell,
			BackdropClip = backdropClip,
			RimStroke = rimStroke,
			RimGrad = rimGrad,
			InnerRim = innerRim,
			InnerRimStroke = innerRimStroke,
			SurfaceFrost = surfaceFrost,
			SurfaceFrostGrad = surfaceFrostGrad,
			OilSheen = oilSheen,
			OilSheenGrad = oilSheenGrad,
			Corners = { shellCorner, backdropCorner, surfaceFrostCorner, innerRimCorner, oilSheenCorner },
			TopMeniscus = topMeniscus,
			BottomLip = bottomLip,
			OilA = oilA,
			OilB = oilB,
			Refractor = nil,
		}
		table.insert(Islands, island)
		return island
	end

	-- ========================================================================
	-- 1. Left Morphing Hub Orb: ( ✨ ) 44x44 -> blooms outward to ( ✨  ⚙️  ⌘ )
	-- ========================================================================
	local appIconName = (Window.Icon and Window.Icon ~= "" and Window.Icon)
		or resolveMacIcon("sfsymbols:appFill", "sparkles")
	local settingsIconName = resolveMacIcon("sfsymbols:gearshapeFill", "settings")
	local keybindIconName = resolveMacIcon("sfsymbols:command", "keyboard")

	local AppBtn, AppIconObj, AppScaleObj, AppStroke = makeRoundActionBtn("AppIconBtn", appIconName, 17, 32, 32, 1)
	local SettingsBtn, SettingsIcon, _, SettingsStroke = makeRoundActionBtn("SettingsBtn", settingsIconName, 15, 30, 30, 2)
	local KeybindBtn, KeybindIcon, _, KeybindStroke = makeRoundActionBtn("KeybindBtn", keybindIconName, 14, 30, 30, 3)

	local KeybindWsBadgeText = New("TextLabel", {
		Name = "Count",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "2",
		TextSize = 8,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Bold),
		TextColor3 = Color3.fromHex("#0F0F12"),
		ZIndex = 10,
	})
	local KeybindWsBadge = New("Frame", {
		Name = "WorkspaceCountBadge",
		Size = UDim2.fromOffset(12, 12),
		Position = UDim2.new(1, -1, 0, 1),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Color3.fromHex("#F5F5F7"),
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 9,
		Parent = KeybindBtn,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 999) }),
		KeybindWsBadgeText,
	})

	-- Subtle dot on AppBtn when collapsed and >=2 workspaces exist
	local CollapsedWsDot = New("Frame", {
		Name = "CollapsedWsDot",
		Size = UDim2.fromOffset(6, 6),
		Position = UDim2.new(1, -3, 0, 3),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Color3.fromHex("#0A84FF"),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 9,
		Parent = AppBtn,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	local LeftIsland = makeGlassIsland("UtilityCapsule", ORB_COLLAPSED_W, 1, 1.10)
	local LeftPadding = New("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
	})
	local LeftLayout = New("UIListLayout", {
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		HorizontalAlignment = "Left",
		SortOrder = "LayoutOrder",
		Padding = UDim.new(0, 3),
	})
	local LeftClipCorner = New("UICorner", { CornerRadius = isWin11Style() and UDim.new(0, 10) or UDim.new(1, 0) })
	table.insert(LeftIsland.Corners, LeftClipCorner)
	local LeftClip = New("Frame", {
		Name = "LeftContent",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 8,
		Parent = LeftIsland.Shell,
	}, {
		LeftClipCorner,
		LeftPadding,
		LeftLayout,
		AppBtn,
		SettingsBtn,
		KeybindBtn,
	})
	local UtilityPill = LeftIsland.Shell

	-- ========================================================================
	-- 2. Center Hero Liquid Glass Tab Capsule + UNCLIPPED Bulging Active Lens
	-- ========================================================================
	local CenterIsland = makeGlassIsland("TabRail", 260, 2, 1.07)
	local TabRail = CenterIsland.Shell
	local OilSpriteA = CenterIsland.OilA
	local OilSpriteB = CenterIsland.OilB

	local TabRailConstraint = New("UISizeConstraint", {
		MinSize = Vector2.new(180, ISLAND_HEIGHT),
		MaxSize = Vector2.new(420, ISLAND_HEIGHT),
	})
	TabRailConstraint.Parent = CenterIsland.Wrapper

	local TabButtonsRow = New("Frame", {
		Name = "TabButtonsRow",
		Size = UDim2.new(1, 0, 0, ISLAND_HEIGHT),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 12,
	})

	local TabCanvas = New("Frame", {
		Name = "TabCanvas",
		Size = UDim2.new(0, 180, 0, ISLAND_HEIGHT),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 12,
	}, {
		TabButtonsRow,
	})

	local TabScroll = New("ScrollingFrame", {
		Name = "TabScroll",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ElasticBehavior = "Never",
		CanvasSize = UDim2.new(0, 0, 0, ISLAND_HEIGHT),
		AutomaticCanvasSize = "None",
		ScrollingDirection = "X",
		ClipsDescendants = true,
		ZIndex = 12,
	}, {
		TabCanvas,
	})

	local TabInsetPadding = New("UIPadding", {
		PaddingLeft = UDim.new(0, 5),
		PaddingRight = UDim.new(0, 5),
		PaddingTop = UDim.new(0, 0),
		PaddingBottom = UDim.new(0, 0),
	})
	New("Frame", {
		Name = "TabInset",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 12,
		Parent = TabRail,
	}, {
		TabInsetPadding,
		TabScroll,
	})

	-- LensOverlay sits cleanly at ZIndex = 9 (ABOVE Shell/Blur ZIndex 2..7, strictly BELOW crisp live TabInset ZIndex 12!)
	-- Allows unclipped Liquid Glass droplet bulge (+4px above/below) with ZERO text clipping, vanishing, or ghosting!
	local Lens = buildActiveLensUI(initialWin11)
	local LensRefractor = nil

	local LensOverlay = New("Frame", {
		Name = "LensOverlay",
		Size = UDim2.new(1, -10, 1, 0),
		Position = UDim2.fromOffset(5, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		ZIndex = 9,
		Parent = TabRail,
	}, {
		Lens.DropShadow,
		Lens.Root,
	})

	-- ========================================================================
	-- 3. Right Detached iOS 26 Search Orb: ( 🔍 ) 44x44 -> blooms to ( 🔍 👁️ ✕ )
	-- ========================================================================
	local searchIconName = resolveMacIcon("sfsymbols:magnifyingglass", "search")
	local eyeSlashIconName = resolveMacIcon("sfsymbols:eyeSlash", "eye-off")
	local eyeOpenIconName = resolveMacIcon("sfsymbols:eye", "eye")
	local xmarkIconName = resolveMacIcon("sfsymbols:xmark", "x")

	local SearchBtn, SearchIcon, _, SearchStroke = makeRoundActionBtn("SearchBtn", searchIconName, 15, 32, 32, 1)
	local HideLibBtn, HideLibIcon, _, HideLibStroke = makeRoundActionBtn("HideLibraryBtn", eyeSlashIconName, 15, 30, 30, 2)
	local CloseBtn, CloseIcon = makeRoundActionBtn("CloseNavBtn", xmarkIconName, 13, 30, 30, 3)

	local RightIsland = makeGlassIsland("RightActions", ORB_COLLAPSED_W, 3, 1.07)
	local RightActions = RightIsland.Shell
	local RightPadding = New("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
	})
	local RightLayout = New("UIListLayout", {
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		HorizontalAlignment = "Left",
		SortOrder = "LayoutOrder",
		Padding = UDim.new(0, 3),
	})
	local RightClipCorner = New("UICorner", { CornerRadius = isWin11Style() and UDim.new(0, 10) or UDim.new(1, 0) })
	table.insert(RightIsland.Corners, RightClipCorner)
	local RightClip = New("Frame", {
		Name = "RightContent",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 8,
		Parent = RightActions,
	}, {
		RightClipCorner,
		RightPadding,
		RightLayout,
		SearchBtn,
		HideLibBtn,
		CloseBtn,
	})

	-- ========================================================================
	-- 4. Rock-Steady Anchored Bar Container (Side orbs bloom outward; Center stays still!)
	-- ========================================================================
	local BarContent = New("Frame", {
		Name = "BarContent",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		ZIndex = 2,
	}, {
		LeftIsland.Wrapper,
		CenterIsland.Wrapper,
		RightIsland.Wrapper,
	})

	local BarScale = New("UIScale", { Scale = 1 })

	local initAnchor, _, initHiddenPos = getEdgeAnchors(Nav.Position)
	local BarFrame = New("Frame", {
		Name = "MacNavBar",
		Size = UDim2.fromOffset(396, ISLAND_HEIGHT + SHADOW_MARGIN_Y * 2),
		AnchorPoint = initAnchor,
		Position = initHiddenPos,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		Visible = false,
		Active = false,
		ZIndex = 110,
		Parent = Window.Parent,
	}, {
		BarScale,
		BarContent,
	})

	local SideTip = buildSideTabTooltip(BarFrame)
	local function hideSideTabTooltip()
		SideTip.Frame.Visible = false
	end

	local function showSideTabTooltip(entry)
		if not isVertical() or not entry or not entry.Button or not BarFrame.Visible then
			hideSideTabTooltip()
			return
		end
		local title = tostring((entry.Tab and entry.Tab.Title) or "")
		if title == "" then
			hideSideTabTooltip()
			return
		end
		local light = isLightTheme()
		local dockCol = resolveGlassDockColors(light)
		SideTip.Frame.BackgroundColor3 = dockCol
		SideTip.Stroke.Color = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		SideTip.Stroke.Transparency = light and 0.84 or 0.78
		SideTip.Label.TextColor3 = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F5F5F7")
		SideTip.Label.Text = title

		local scale = math.max(BarScale.Scale or 1, 0.1)
		local centerLocalY = SHADOW_MARGIN_Y + ORB_COLLAPSED_W + ISLAND_GAP + 17
		if BarFrame.AbsoluteSize.Y > 0 and entry.Button.AbsoluteSize.Y > 0 then
			centerLocalY = (entry.Button.AbsolutePosition.Y - BarFrame.AbsolutePosition.Y + entry.Button.AbsoluteSize.Y * 0.5)
				/ scale
		end
		if Nav.Position == "Left" then
			SideTip.Frame.AnchorPoint = Vector2.new(0, 0.5)
			SideTip.Frame.Position = UDim2.fromOffset(SHADOW_MARGIN_X + ISLAND_HEIGHT + 8, math.floor(centerLocalY + 0.5))
		else
			SideTip.Frame.AnchorPoint = Vector2.new(1, 0.5)
			SideTip.Frame.Position = UDim2.fromOffset(SHADOW_MARGIN_X - 8, math.floor(centerLocalY + 0.5))
		end
		SideTip.Frame.Visible = true
	end

	-- Curved Edge Pull Handle
	local PullHandle = nil
	local PullUpHandle = nil
	local PullUpHit = nil

	local function rebuildPullHandle(edge)
		local wasVisible = PullHandle and PullHandle.Visible == true
		if PullHandle and PullHandle.Destroy then
			pcall(function()
				PullHandle:Destroy()
			end)
		end
		local resolvedEdge = edge or Nav.Position or "Bottom"
		PullHandle = EdgeHandle.New({
			Name = "MacNavPullUpHandle",
			Edge = resolvedEdge,
			Protrusion = 22,
			IconSize = (resolvedEdge == "Left" or resolvedEdge == "Right") and 12 or 13,
			Draggable = true,
			AllowStartCorner = true,
			AllowEndCorner = true,
			IdleEnabled = Config.IdleEnabled,
			IdleDelay = Config.IdleDelay,
			IdleTransparency = Config.IdleTransparency,
			IdleScale = Config.IdleScale,
			Folder = Window.Folder,
			ZIndex = 110,
			Parent = Window.Parent,
			OnTrigger = function()
				Nav:Show(true)
			end,
		})
		PullUpHandle = PullHandle.Root
		PullUpHit = PullHandle.HitArea
		if Nav.BlurEngine then
			Nav.BlurEngine:AddIgnore(PullUpHandle)
		end
		if Nav.UIElements then
			Nav.UIElements.PullUpHandle = PullUpHandle
			Nav.UIElements.PullUpHit = PullUpHit
			Nav.UIElements.PullHandle = PullHandle
		end
		if wasVisible then
			PullHandle:Show(false)
		end
	end

	rebuildPullHandle(Config.PullHandleEdge or Nav.Position)

	Nav.HubInfoOpen = false
	local Hub = buildHubInfoUI(BarFrame, Window, appIconName, createIconFrame)

	Nav.UIElements = {
		Bar = BarFrame,
		BarShadow = CenterIsland.Shadow,
		LeftIsland = LeftIsland.Shell,
		CenterIsland = CenterIsland.Shell,
		RightIsland = RightIsland.Shell,
		AppBtn = AppBtn,
		UtilityPill = UtilityPill,
		TabRail = TabRail,
		TabScroll = TabScroll,
		TabCanvas = TabCanvas,
		LensOverlay = LensOverlay,
		ActiveGlassLens = Lens.Root,
		LensDropShadow = Lens.DropShadow,
		OilSheen = CenterIsland.OilSheen,
		OilSheenGrad = CenterIsland.OilSheenGrad,
		LensOilSheen = Lens.OilSheen,
		LensOilSheenGrad = Lens.OilSheenGrad,
		OilSpriteA = OilSpriteA,
		OilSpriteB = OilSpriteB,
		LensSpriteA = Lens.SpriteA,
		LensSpriteB = Lens.SpriteB,
		SettingsBtn = SettingsBtn,
		KeybindBtn = KeybindBtn,
		SearchBtn = SearchBtn,
		HideLibBtn = HideLibBtn,
		CloseBtn = CloseBtn,
		PullUpHandle = PullUpHandle,
		PullUpHit = PullUpHit,
		PullHandle = PullHandle,
		HubInfoPopover = Hub.Popover,
		HubInfoCard = Hub.Card,
		HubInfoTail = Hub.TailWrap,
		HubInfoShadow = Hub.Shadow,
		HubInfoTitle = Hub.Title,
		HubInfoAuthor = Hub.Author,
		HubInfoDesc = Hub.Desc,
		HubInfoVersion = Hub.VersionLabel,
		HubInfoTags = Hub.TagsRow,
	}

	-- ========================================================================
	-- Dedicated Dual-Layer LiquidBlurEngine (3D Workspace Near-DoF + 2D Vogel Disk UI Blur)
	-- ========================================================================
	local BlurEngine = LiquidBlurEngine.New({
		Window = Window,
		BarFrame = BarFrame,
		WorkspaceBlur = (Config.WorkspaceBlur == true) or (Config.WorldGlassRefraction == true),
		UIBlur = Config.UIBlur ~= false,
		IgnoreList = { BarFrame, PullUpHandle, Hub.Popover, Hub.Shadow },
		IsWindowHidden = function()
			return Nav.LibraryHidden == true or (Window and (Window.Closed or Window.LibraryHidden)) == true
		end,
		GetScale = function()
			return math.max(BarScale.Scale or 1, 0.1)
		end,
	})
	Nav.BlurEngine = BlurEngine

	LeftIsland.Refractor = BlurEngine:RegisterRegion(LeftIsland.BackdropClip, {
		IsOrb = true,
		BaseZIndex = 3,
		Mag = 1.05,
		RimShift = 3,
		Track3D = LeftIsland.Shell,
	})
	CenterIsland.Refractor = BlurEngine:RegisterRegion(CenterIsland.BackdropClip, {
		IsOrb = false,
		BaseZIndex = 3,
		Mag = 1.05,
		RimShift = 3,
		Track3D = CenterIsland.Shell,
	})
	RightIsland.Refractor = BlurEngine:RegisterRegion(RightIsland.BackdropClip, {
		IsOrb = true,
		BaseZIndex = 3,
		Mag = 1.05,
		RimShift = 3,
		Track3D = RightIsland.Shell,
	})
	LensRefractor = BlurEngine:RegisterRegion(Lens.BackdropHost, {
		IsLens = true,
		BaseZIndex = 10,
		Mag = 1.18,
		RimShift = 6,
	})

	-- ========================================================================
	-- Side Orb Morph State & Rock-Steady Island Positioning
	-- ========================================================================
	local currentCenterExtent = 220
	local leftMorphTarget = ORB_COLLAPSED_W
	local rightMorphTarget = ORB_COLLAPSED_W
	local leftCollapseToken = 0
	local rightCollapseToken = 0

	local function syncSecondaryBtnsVisibility(leftExpanded, rightExpanded)
		SettingsBtn.Visible = leftExpanded or true -- kept clickable inside LeftClip (clipped cleanly at 44px!)
		KeybindBtn.Visible = leftExpanded or true
		HideLibBtn.Visible = rightExpanded or true
		CloseBtn.Visible = rightExpanded or true
	end
	syncSecondaryBtnsVisibility(false, false)

	local function syncIslandMeniscus(isl)
		if not isl then
			return
		end
		-- Flat horizontal meniscus bars are permanently retired in favor of curved LiquidDomeSheen + 135° Fresnel rims
		if isl.TopMeniscus then
			isl.TopMeniscus.Visible = false
		end
		if isl.BottomLip then
			isl.BottomLip.Visible = false
		end
	end

	local function layoutThreeIslands(railExtent, animateOrbs)
		currentCenterExtent = railExtent
		local vert = isVertical()
		local baseVisibleExtent = ORB_COLLAPSED_W + ISLAND_GAP + railExtent + ISLAND_GAP + ORB_COLLAPSED_W

		if vert then
			BarFrame.Size = UDim2.fromOffset(ISLAND_HEIGHT + SHADOW_MARGIN_X * 2, baseVisibleExtent + SHADOW_MARGIN_Y * 2)
			CenterIsland.Wrapper.AnchorPoint = Vector2.new(0.5, 0.5)
			CenterIsland.Wrapper.Position = UDim2.fromScale(0.5, 0.5)
			CenterIsland.Wrapper.Size = UDim2.fromOffset(ISLAND_HEIGHT, railExtent)

			-- LeftIsland sits ABOVE CenterIsland and blooms UPWARD (AnchorPoint Y = 1)
			local topAnchorY = math.floor((BarFrame.Size.Y.Offset - railExtent) * 0.5 - ISLAND_GAP + 0.5)
			LeftIsland.Wrapper.AnchorPoint = Vector2.new(0.5, 1)
			LeftIsland.Wrapper.Position = UDim2.new(0.5, 0, 0, topAnchorY)

			-- RightIsland sits BELOW CenterIsland and blooms DOWNWARD (AnchorPoint Y = 0)
			local botAnchorY = math.floor((BarFrame.Size.Y.Offset + railExtent) * 0.5 + ISLAND_GAP + 0.5)
			RightIsland.Wrapper.AnchorPoint = Vector2.new(0.5, 0)
			RightIsland.Wrapper.Position = UDim2.new(0.5, 0, 0, botAnchorY)

			local lTarget = UDim2.fromOffset(ISLAND_HEIGHT, leftMorphTarget)
			local rTarget = UDim2.fromOffset(ISLAND_HEIGHT, rightMorphTarget)
			if animateOrbs then
				Tween(LeftIsland.Wrapper, 0.22, { Size = lTarget }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(RightIsland.Wrapper, 0.22, { Size = rTarget }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			else
				LeftIsland.Wrapper.Size = lTarget
				RightIsland.Wrapper.Size = rTarget
			end
			syncIslandMeniscus(LeftIsland, ISLAND_HEIGHT, true)
			syncIslandMeniscus(CenterIsland, ISLAND_HEIGHT, true)
			syncIslandMeniscus(RightIsland, ISLAND_HEIGHT, true)
		else
			BarFrame.Size = UDim2.fromOffset(baseVisibleExtent + SHADOW_MARGIN_X * 2, ISLAND_HEIGHT + SHADOW_MARGIN_Y * 2)
			CenterIsland.Wrapper.AnchorPoint = Vector2.new(0.5, 0.5)
			CenterIsland.Wrapper.Position = UDim2.fromScale(0.5, 0.5)
			CenterIsland.Wrapper.Size = UDim2.fromOffset(railExtent, ISLAND_HEIGHT)

			-- LeftIsland sits LEFT of CenterIsland and blooms LEFTWARD (AnchorPoint X = 1)
			local leftAnchorX = math.floor((BarFrame.Size.X.Offset - railExtent) * 0.5 - ISLAND_GAP + 0.5)
			LeftIsland.Wrapper.AnchorPoint = Vector2.new(1, 0.5)
			LeftIsland.Wrapper.Position = UDim2.new(0, leftAnchorX, 0.5, 0)

			-- RightIsland sits RIGHT of CenterIsland and blooms RIGHTWARD (AnchorPoint X = 0)
			local rightAnchorX = math.floor((BarFrame.Size.X.Offset + railExtent) * 0.5 + ISLAND_GAP + 0.5)
			RightIsland.Wrapper.AnchorPoint = Vector2.new(0, 0.5)
			RightIsland.Wrapper.Position = UDim2.new(0, rightAnchorX, 0.5, 0)

			local lTarget = UDim2.fromOffset(leftMorphTarget, ISLAND_HEIGHT)
			local rTarget = UDim2.fromOffset(rightMorphTarget, ISLAND_HEIGHT)
			if animateOrbs then
				Tween(LeftIsland.Wrapper, 0.22, { Size = lTarget }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(RightIsland.Wrapper, 0.22, { Size = rTarget }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			else
				LeftIsland.Wrapper.Size = lTarget
				RightIsland.Wrapper.Size = rTarget
			end
			syncIslandMeniscus(LeftIsland, leftMorphTarget, false)
			syncIslandMeniscus(CenterIsland, railExtent, false)
			syncIslandMeniscus(RightIsland, rightMorphTarget, false)
		end
	end

	local refreshUtilityVisuals
	local updateRefractionNow

	local function setLeftExpanded(expand, animate)
		local nextExp = expand == true
		if Nav.LeftExpanded == nextExp then
			return
		end
		Nav.LeftExpanded = nextExp
		leftMorphTarget = nextExp and ORB_EXPANDED_W or ORB_COLLAPSED_W
		layoutThreeIslands(currentCenterExtent, animate ~= false)
		if refreshUtilityVisuals then
			refreshUtilityVisuals()
		end
		if updateRefractionNow then
			task.defer(updateRefractionNow)
		end
	end

	local function setRightExpanded(expand, animate)
		local nextExp = expand == true
		if Nav.RightExpanded == nextExp then
			return
		end
		Nav.RightExpanded = nextExp
		rightMorphTarget = nextExp and ORB_EXPANDED_W or ORB_COLLAPSED_W
		layoutThreeIslands(currentCenterExtent, animate ~= false)
		if refreshUtilityVisuals then
			refreshUtilityVisuals()
		end
		if updateRefractionNow then
			task.defer(updateRefractionNow)
		end
	end

	-- ========================================================================
	-- Dual-Layer LiquidBlurEngine Hooks (2D Multi-Tap Vogel UI Blur + 3D Glass DoF)
	-- ========================================================================
	local function clearAllRefractorPools()
		for _, reg in ipairs(BlurEngine.Regions) do
			reg:Clear()
		end
	end

	updateRefractionNow = function(forceScan)
		if Nav.Destroyed or Nav.UserHidden or not Nav.Enabled or not Nav.WindowVisible or not BarFrame.Visible then
			clearAllRefractorPools()
			if BlurEngine.Enabled then
				BlurEngine:SetEnabled(false)
			end
			return
		end
		if not BlurEngine.Enabled then
			BlurEngine:SetEnabled(true)
		end
		BlurEngine:UpdateAll(isLightTheme(), forceScan == true, lensBulge)
	end

	if Window and Window.UIElements and Window.UIElements.Main then
		track(Window.UIElements.Main:GetPropertyChangedSignal("Position"), function()
			updateRefractionNow(true)
		end)
		track(Window.UIElements.Main:GetPropertyChangedSignal("Size"), function()
			updateRefractionNow(true)
		end)
	end

	local function syncWorldGlassPart(visible)
		BlurEngine:SetEnabled(visible == true and not Nav.Destroyed)
		if visible and BarFrame.Visible then
			BlurEngine:UpdateAll(isLightTheme(), true, lensBulge)
		end
	end

	-- ========================================================================
	-- Theme & Visual Contrast Sync
	-- ========================================================================
	local appIconTintable = isTintableIcon(appIconName, Window.IconThemed, nil)
	local updatePillVisual

	local function setBtnBaseIconColor(iconObj, light, strong, tintable)
		if iconObj and iconObj:FindFirstChild("ImageLabel") then
			if tintable == false then
				iconObj.ImageLabel.ImageColor3 = Color3.new(1, 1, 1)
				iconObj.ImageLabel.ImageTransparency = 0
				return
			end
			if light then
				iconObj.ImageLabel.ImageColor3 = strong and Color3.fromHex("#0F1014") or Color3.fromHex("#2C2D33")
				iconObj.ImageLabel.ImageTransparency = strong and 0.02 or 0.14
			else
				iconObj.ImageLabel.ImageColor3 = strong and Color3.fromHex("#FFFFFF") or Color3.fromHex("#ECEEF4")
				iconObj.ImageLabel.ImageTransparency = strong and 0.02 or 0.14
			end
		end
	end

	local function applyLiquidTheme()
		if Nav.Destroyed then
			return
		end
		local light = isLightTheme()
		local win11 = isWin11Style()
		local dockBg, dockT = resolveGlassDockColors(light)

		local win11OilActive = win11 and liquidOilEnabled
		local oilColorSeq = light and WIN11_OIL_COLOR_LIGHT or WIN11_OIL_COLOR_DARK

		for _, isl in ipairs(Islands) do
			isl.Shell.BackgroundColor3 = dockBg
			isl.Shell.BackgroundTransparency = dockT
			isl.TopMeniscus.Visible = false
			isl.BottomLip.Visible = false
			if win11 then
				isl.SurfaceFrost.Visible = false
				if isl.InnerRim then
					isl.InnerRim.Visible = false
				end
				isl.Shadow.ImageTransparency = light and 0.84 or 0.62
				if isl.OilSheen then
					isl.OilSheen.Visible = win11OilActive
					if win11OilActive and isl.OilSheenGrad then
						isl.OilSheenGrad.Color = oilColorSeq
						isl.OilSheenGrad.Transparency = light
							and NumberSequence.new({
								NumberSequenceKeypoint.new(0.0, 0.82),
								NumberSequenceKeypoint.new(0.36, 0.88),
								NumberSequenceKeypoint.new(0.70, 0.83),
								NumberSequenceKeypoint.new(1.0, 0.89),
							})
							or NumberSequence.new({
								NumberSequenceKeypoint.new(0.0, 0.81),
								NumberSequenceKeypoint.new(0.36, 0.87),
								NumberSequenceKeypoint.new(0.70, 0.82),
								NumberSequenceKeypoint.new(1.0, 0.88),
							})
					end
				end
				if win11OilActive then
					isl.RimStroke.Thickness = 1.15
					isl.RimStroke.Color = Color3.new(1, 1, 1)
					isl.RimStroke.Transparency = light and 0.34 or 0.42
					isl.RimGrad.Enabled = true
					isl.RimGrad.Color = oilColorSeq
					isl.RimGrad.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0.0, 0.08),
						NumberSequenceKeypoint.new(0.35, 0.56),
						NumberSequenceKeypoint.new(0.68, 0.22),
						NumberSequenceKeypoint.new(1.0, 0.48),
					})
				else
					isl.RimStroke.Thickness = 1
					isl.RimStroke.Color = light and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
					isl.RimStroke.Transparency = light and 0.88 or 0.88
					isl.RimGrad.Enabled = false
				end
			else
				if isl.OilSheen then
					isl.OilSheen.Visible = false
				end
				isl.SurfaceFrost.Visible = true
				if isl.InnerRim then
					isl.InnerRim.Visible = true
					isl.InnerRimStroke.Color = Color3.fromHex("#FFFFFF")
					isl.InnerRimStroke.Transparency = light and 0.62 or 0.88
				end
				isl.RimGrad.Enabled = true
				isl.RimGrad.Color = MACOS_QUARTZ_RIM_COLOR
				isl.RimGrad.Rotation = 135
				isl.RimGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.10),
					NumberSequenceKeypoint.new(0.36, 0.70),
					NumberSequenceKeypoint.new(0.72, 0.82),
					NumberSequenceKeypoint.new(1.0, 0.28),
				})
				isl.RimStroke.Thickness = 1.15
				if light then
					isl.Shadow.ImageTransparency = 0.78
					isl.RimStroke.Color = Color3.fromHex("#D2D8E4")
					isl.RimStroke.Transparency = 0.24
					isl.SurfaceFrostGrad.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0.0, 0.68),
						NumberSequenceKeypoint.new(0.30, 0.92),
						NumberSequenceKeypoint.new(0.75, 0.99),
						NumberSequenceKeypoint.new(1.0, 0.88),
					})
				else
					isl.Shadow.ImageTransparency = 0.54
					isl.RimStroke.Color = Color3.new(1, 1, 1)
					isl.RimStroke.Transparency = 0.36
					isl.SurfaceFrostGrad.Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0.0, 0.86),
						NumberSequenceKeypoint.new(0.28, 0.97),
						NumberSequenceKeypoint.new(0.74, 1.0),
						NumberSequenceKeypoint.new(1.0, 0.93),
					})
				end
			end
		end

		if Lens.DomeSheen then
			Lens.DomeSheen.Visible = not win11
		end
		if Lens.OilSheen then
			Lens.OilSheen.Visible = win11OilActive
			if win11OilActive and Lens.OilSheenGrad then
				Lens.OilSheenGrad.Color = oilColorSeq
				Lens.OilSheenGrad.Transparency = light
					and NumberSequence.new({
						NumberSequenceKeypoint.new(0.0, 0.82),
						NumberSequenceKeypoint.new(0.36, 0.89),
						NumberSequenceKeypoint.new(0.70, 0.84),
						NumberSequenceKeypoint.new(1.0, 0.90),
					})
					or NumberSequence.new({
						NumberSequenceKeypoint.new(0.0, 0.78),
						NumberSequenceKeypoint.new(0.36, 0.86),
						NumberSequenceKeypoint.new(0.70, 0.79),
						NumberSequenceKeypoint.new(1.0, 0.87),
					})
			end
		end
		if Lens.Win11AccentBar then
			Lens.Win11AccentBar.Visible = win11
			Lens.Win11AccentBar.BackgroundColor3 = light and Color3.fromHex("#0067C0") or Color3.fromHex("#60CDFF")
		end
		Lens.TopMeniscus.Visible = false
		Lens.BottomCaustic.Visible = false

		if win11 then
			Lens.BaseGradient.Enabled = false
			Lens.PrismaticStroke.Transparency = 1
			Lens.RimStroke.Enabled = true
			if win11OilActive then
				Lens.RimGradient.Enabled = true
				Lens.RimGradient.Color = oilColorSeq
				Lens.RimGradient.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.06),
					NumberSequenceKeypoint.new(0.36, 0.54),
					NumberSequenceKeypoint.new(0.70, 0.18),
					NumberSequenceKeypoint.new(1.0, 0.44),
				})
				Lens.RimStroke.Thickness = 1.1
				Lens.RimStroke.Color = Color3.new(1, 1, 1)
				Lens.RimStroke.Transparency = light and 0.32 or 0.44
			else
				Lens.RimGradient.Enabled = false
				Lens.RimStroke.Thickness = 1
				Lens.RimStroke.Color = light and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
				Lens.RimStroke.Transparency = 0.90
			end
			if light then
				Lens.Root.BackgroundColor3 = Color3.fromHex("#FFFFFF")
				Lens.Root.BackgroundTransparency = 0.14
				if Lens.Occluder then
					Lens.Occluder.BackgroundColor3 = Color3.fromHex("#FFFFFF")
				end
			else
				Lens.Root.BackgroundColor3 = Color3.fromHex("#FFFFFF")
				Lens.Root.BackgroundTransparency = 0.90
				if Lens.Occluder then
					Lens.Occluder.BackgroundColor3 = Color3.fromHex("#2C2C2C")
				end
			end
		elseif light then
			Lens.BaseGradient.Enabled = true
			Lens.RimGradient.Enabled = true
			Lens.RimGradient.Color = MACOS_QUARTZ_RIM_COLOR
			Lens.RimGradient.Rotation = 135
			Lens.RimStroke.Thickness = 1.15
			Lens.Root.BackgroundColor3 = Color3.fromHex("#FFFFFF")
			Lens.Root.BackgroundTransparency = 0.16
			Lens.BaseGradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.28),
				NumberSequenceKeypoint.new(0.50, 0.58),
				NumberSequenceKeypoint.new(1.0, 0.34),
			})
			Lens.RimStroke.Color = Color3.fromHex("#D2D8E4")
			if Lens.PrismaticStroke.Transparency >= 0.96 then
				Lens.RimStroke.Enabled = true
				Lens.RimStroke.Transparency = 0.24
			end
			if Lens.DomeSheenGrad then
				Lens.DomeSheenGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.56),
					NumberSequenceKeypoint.new(0.30, 0.90),
					NumberSequenceKeypoint.new(0.76, 1.0),
					NumberSequenceKeypoint.new(1.0, 0.84),
				})
			end
			if Lens.Occluder then
				Lens.Occluder.BackgroundColor3 = Color3.fromHex("#F6F7FB")
			end
		else
			Lens.BaseGradient.Enabled = true
			Lens.RimGradient.Enabled = true
			Lens.RimGradient.Color = MACOS_QUARTZ_RIM_COLOR
			Lens.RimGradient.Rotation = 135
			Lens.RimStroke.Thickness = 1.15
			Lens.Root.BackgroundColor3 = Color3.fromHex("#FFFFFF")
			Lens.Root.BackgroundTransparency = 0.34
			Lens.BaseGradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.78),
				NumberSequenceKeypoint.new(0.50, 0.94),
				NumberSequenceKeypoint.new(1.0, 0.84),
			})
			Lens.RimStroke.Color = Color3.new(1, 1, 1)
			if Lens.PrismaticStroke.Transparency >= 0.96 then
				Lens.RimStroke.Enabled = true
				Lens.RimStroke.Transparency = 0.34
			end
			if Lens.DomeSheenGrad then
				Lens.DomeSheenGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.78),
					NumberSequenceKeypoint.new(0.28, 0.95),
					NumberSequenceKeypoint.new(0.76, 1.0),
					NumberSequenceKeypoint.new(1.0, 0.90),
				})
			end
			if Lens.Occluder then
				Lens.Occluder.BackgroundColor3 = dockBg:Lerp(Color3.fromHex("#1B1C21"), 0.35)
			end
		end

		if Lens.Root.Visible then
			Lens.DropShadow.ImageTransparency = win11 and 1 or (light and 0.80 or 0.64)
		end

		setBtnBaseIconColor(AppIconObj, light, true, appIconTintable)
		setBtnBaseIconColor(Hub.IconObj, light, true, appIconTintable)
		setBtnBaseIconColor(CloseIcon, light, false, true)

		local cardBg = light and Color3.fromHex("#F5F6FA") or Color3.fromHex("#181A22")
		local cardBgT = 0.10
		local strokeCol = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		local strokeT = light and 0.84 or 0.80
		Hub.Card.BackgroundColor3 = cardBg
		Hub.Card.BackgroundTransparency = cardBgT
		Hub.TailDiamond.BackgroundColor3 = cardBg
		Hub.TailDiamond.BackgroundTransparency = cardBgT
		Hub.TailBridge.BackgroundColor3 = cardBg
		Hub.TailBridge.BackgroundTransparency = cardBgT
		Hub.Stroke.Color = strokeCol
		Hub.Stroke.Transparency = strokeT
		Hub.TailStroke.Color = strokeCol
		Hub.TailStroke.Transparency = strokeT
		Hub.Meniscus.BackgroundTransparency = light and 0.16 or 0.52
		Hub.IconBadge.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		Hub.IconBadge.BackgroundTransparency = light and 0.94 or 0.90
		Hub.Title.TextColor3 = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F5F5F7")
		Hub.Author.TextColor3 = light and Color3.fromHex("#6E6E73") or Color3.fromHex("#AEAEB2")
		Hub.Desc.TextColor3 = light and Color3.fromHex("#3A3A3C") or Color3.fromHex("#D1D1D6")
		Hub.VersionPill.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		Hub.VersionLabel.TextColor3 = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#EBEBEB")
		Hub.Div1.BackgroundColor3 = strokeCol
		Hub.Div2.BackgroundColor3 = strokeCol
		Hub.StatusText.TextColor3 = light and Color3.fromHex("#6E6E73") or Color3.fromHex("#98989D")
		Hub.BrandText.TextColor3 = light and Color3.fromHex("#6E6E73") or Color3.fromHex("#98989D")

		if refreshUtilityVisuals then
			refreshUtilityVisuals()
		end
		if updatePillVisual then
			for idx, entry in pairs(Nav.TabPills) do
				updatePillVisual(entry, idx == Nav.ActiveTabIndex)
			end
		end
		updateRefractionNow()
	end

	local function getBarScale()
		return math.max(BarScale.Scale or 1, 0.1)
	end

	-- ========================================================================
	-- Orientation & Tab Canvas Geometry (Horizontal vs Vertical)
	-- ========================================================================
	local function applyOrientationChrome()
		local vert = isVertical()
		if vert then
			LeftLayout.FillDirection = Enum.FillDirection.Vertical
			LeftLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			LeftLayout.VerticalAlignment = Enum.VerticalAlignment.Top
			RightLayout.FillDirection = Enum.FillDirection.Vertical
			RightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			RightLayout.VerticalAlignment = Enum.VerticalAlignment.Top

			LeftPadding.PaddingLeft = UDim.new(0, 0)
			LeftPadding.PaddingRight = UDim.new(0, 0)
			LeftPadding.PaddingTop = UDim.new(0, 6)
			LeftPadding.PaddingBottom = UDim.new(0, 6)

			RightPadding.PaddingLeft = UDim.new(0, 0)
			RightPadding.PaddingRight = UDim.new(0, 0)
			RightPadding.PaddingTop = UDim.new(0, 6)
			RightPadding.PaddingBottom = UDim.new(0, 6)

			TabInsetPadding.PaddingLeft = UDim.new(0, 0)
			TabInsetPadding.PaddingRight = UDim.new(0, 0)
			TabInsetPadding.PaddingTop = UDim.new(0, 5)
			TabInsetPadding.PaddingBottom = UDim.new(0, 5)

			LensOverlay.Position = UDim2.fromOffset(0, 5)
			LensOverlay.Size = UDim2.new(1, 0, 1, -10)
			TabScroll.ScrollingDirection = Enum.ScrollingDirection.Y
			for _, isl in ipairs(Islands) do
				isl.TopMeniscus.Visible = false
				isl.BottomLip.Visible = false
			end
		else
			LeftLayout.FillDirection = Enum.FillDirection.Horizontal
			LeftLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			LeftLayout.VerticalAlignment = Enum.VerticalAlignment.Center
			RightLayout.FillDirection = Enum.FillDirection.Horizontal
			RightLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
			RightLayout.VerticalAlignment = Enum.VerticalAlignment.Center

			LeftPadding.PaddingLeft = UDim.new(0, 6)
			LeftPadding.PaddingRight = UDim.new(0, 6)
			LeftPadding.PaddingTop = UDim.new(0, 0)
			LeftPadding.PaddingBottom = UDim.new(0, 0)

			RightPadding.PaddingLeft = UDim.new(0, 6)
			RightPadding.PaddingRight = UDim.new(0, 6)
			RightPadding.PaddingTop = UDim.new(0, 0)
			RightPadding.PaddingBottom = UDim.new(0, 0)

			TabInsetPadding.PaddingLeft = UDim.new(0, 5)
			TabInsetPadding.PaddingRight = UDim.new(0, 5)
			TabInsetPadding.PaddingTop = UDim.new(0, 0)
			TabInsetPadding.PaddingBottom = UDim.new(0, 0)

			LensOverlay.Position = UDim2.fromOffset(5, 0)
			LensOverlay.Size = UDim2.new(1, -10, 1, 0)
			TabScroll.ScrollingDirection = Enum.ScrollingDirection.X
			hideSideTabTooltip()
			syncIslandMeniscus(LeftIsland, leftMorphTarget, false)
			syncIslandMeniscus(CenterIsland, currentCenterExtent, false)
			syncIslandMeniscus(RightIsland, rightMorphTarget, false)
		end
	end

	local function syncTabCanvasWidth()
		local ordered = {}
		for idx, entry in pairs(Nav.TabPills) do
			if entry and entry.Button then
				table.insert(ordered, { idx = idx, entry = entry })
			end
		end
		table.sort(ordered, function(a, b)
			return a.idx < b.idx
		end)

		local vert = isVertical()
		local cursor = 0
		for _, item in ipairs(ordered) do
			local entry = item.entry
			if vert then
				local tileLen = LENS_HEIGHT
				entry._x = cursor
				entry._w = tileLen
				if entry.Label then
					entry.Label.Visible = false
				end
				if entry.Monogram then
					entry.Monogram.Visible = (entry.Icon == nil)
				end
				if entry.PillPadding then
					entry.PillPadding.PaddingLeft = UDim.new(0, 0)
					entry.PillPadding.PaddingRight = UDim.new(0, 0)
				end
				entry.Button.AnchorPoint = Vector2.new(0.5, 0.5)
				entry.Button.Size = UDim2.fromOffset(LENS_HEIGHT, tileLen)
				entry.Button.Position = UDim2.new(0, CENTER_Y, 0, cursor + math.floor(tileLen * 0.5))

				if entry.MagClone then
					entry.MagClone.Label.Visible = false
					entry.MagClone.Monogram.Visible = (entry.Icon == nil)
					entry.MagClone.Pad.PaddingLeft = UDim.new(0, 0)
					entry.MagClone.Pad.PaddingRight = UDim.new(0, 0)
					entry.MagClone.Frame.AnchorPoint = Vector2.new(0.5, 0)
					entry.MagClone.Frame.Size = UDim2.fromOffset(LENS_HEIGHT, tileLen)
					entry.MagClone.Frame.Position = UDim2.new(0, CENTER_Y, 0, cursor)
				end
				cursor = cursor + tileLen + 2
			else
				local titleStr = tostring(entry.Tab.Title or "Tab")
				local textW = 0
				if entry.Label then
					entry.Label.Visible = true
				end
				if entry.Monogram then
					entry.Monogram.Visible = false
				end
				if entry.PillPadding then
					entry.PillPadding.PaddingLeft = UDim.new(0, 14)
					entry.PillPadding.PaddingRight = UDim.new(0, 14)
				end
				if entry.Label and entry.Label.TextBounds and entry.Label.TextBounds.X > 0 then
					local sc = math.max((entry.Scale and entry.Scale.Scale) or 1, 0.5)
					textW = math.ceil((entry.Label.TextBounds.X / sc) * 1.05)
				else
					textW = math.ceil(#titleStr * 7.5)
				end
				local iconW = entry.Icon and 21 or 0
				local pillW = math.max(74, textW + iconW + 36)

				entry._x = cursor
				entry._w = pillW
				entry.Button.AnchorPoint = Vector2.new(0.5, 0.5)
				entry.Button.Size = UDim2.fromOffset(pillW, LENS_HEIGHT)
				entry.Button.Position = UDim2.new(0, cursor + math.floor(pillW * 0.5), 0, CENTER_Y)

				if entry.MagClone then
					entry.MagClone.Label.Visible = true
					entry.MagClone.Monogram.Visible = false
					entry.MagClone.Pad.PaddingLeft = UDim.new(0, 14)
					entry.MagClone.Pad.PaddingRight = UDim.new(0, 14)
					entry.MagClone.Frame.AnchorPoint = Vector2.new(0, 0.5)
					entry.MagClone.Frame.Size = UDim2.fromOffset(pillW, LENS_HEIGHT)
					entry.MagClone.Frame.Position = UDim2.new(0, cursor, 0, CENTER_Y)
				end
				cursor = cursor + pillW + 2
			end
		end

		local totalContentExtent = math.max(cursor - 2, 0)
		if vert then
			local canvasH = math.max(totalContentExtent, CenterIsland.Wrapper.Size.Y.Offset - 10)
			TabCanvas.Size = UDim2.new(0, ISLAND_HEIGHT, 0, math.ceil(canvasH))
			TabButtonsRow.Size = UDim2.new(0, ISLAND_HEIGHT, 0, math.ceil(canvasH))
			Lens.MagnifiedTabRow.Size = UDim2.new(0, ISLAND_HEIGHT, 0, math.ceil(canvasH))
			TabScroll.CanvasSize = UDim2.new(0, ISLAND_HEIGHT, 0, math.ceil(totalContentExtent))
		else
			local canvasW = math.max(totalContentExtent, CenterIsland.Wrapper.Size.X.Offset - 10)
			TabCanvas.Size = UDim2.new(0, math.ceil(canvasW), 0, ISLAND_HEIGHT)
			TabButtonsRow.Size = UDim2.new(0, math.ceil(canvasW), 0, ISLAND_HEIGHT)
			Lens.MagnifiedTabRow.Size = UDim2.new(0, math.ceil(canvasW), 0, ISLAND_HEIGHT)
			TabScroll.CanvasSize = UDim2.new(0, math.ceil(totalContentExtent), 0, ISLAND_HEIGHT)
		end
		return totalContentExtent
	end

	-- ========================================================================
	-- 60 FPS Unclipped Bulging Liquid Glass Lens Physics + Tab Magnification
	-- ========================================================================
	local lensX = 0
	local lensTargetX = 0
	local lensVX = 0
	local lensW = 78
	local lensTargetW = 78
	local lensVW = 0
	local lensBulge = 0
	local lensBulgeV = 0
	local lensBulgeTarget = 0
	local lensInitialized = false
	local lensVisibleTarget = false

	local isPointerDown = false
	local pointerInput = nil
	local pointerStartScreenX = 0
	local pointerStartTabIndex = nil
	local isScrubbing = false
	local scrubGrabOffsetX = 0
	local scrubPointerLocalX = 0
	local scrubHoverTabIndex = nil
	local suppressClickUntil = 0

	local function measurePillGeometry(entry)
		if not entry or not entry.Button then
			return nil, nil
		end
		if entry._x == nil or entry._w == nil then
			syncTabCanvasWidth()
		end
		return entry._x, entry._w
	end

	local function syncMagnifiedTabRow(drawAxisPos, drawAxisLen, drawCrossLen, bulgeAmt)
		local vert = isVertical()
		local magScale = 1.02 + math.clamp(bulgeAmt, 0, 1.25) * 0.15
		Lens.MagnifiedTabScale.Scale = magScale

		-- Align MagnifiedTabRow around the optical center of ActiveGlassLens (accounting for 2px LensMagnifierClip inset)
		local clipW = math.max(4, drawAxisLen - 4)
		local clipCross = math.max(4, drawCrossLen - 4)
		if vert then
			local scrollY = TabScroll.CanvasPosition.Y
			local lensCenterCanvasY = drawAxisPos + scrollY + drawAxisLen * 0.5
			local rowX = math.floor((clipCross * 0.5) - CENTER_Y * magScale + 0.5)
			local rowY = math.floor((clipW * 0.5) - lensCenterCanvasY * magScale + 0.5)
			Lens.MagnifiedTabRow.Position = UDim2.fromOffset(rowX, rowY)
		else
			local scrollX = TabScroll.CanvasPosition.X
			local lensCenterCanvasX = drawAxisPos + scrollX + drawAxisLen * 0.5
			local rowX = math.floor((clipW * 0.5) - lensCenterCanvasX * magScale + 0.5)
			local rowY = math.floor((clipCross * 0.5) - CENTER_Y * magScale + 0.5)
			Lens.MagnifiedTabRow.Position = UDim2.fromOffset(rowX, rowY)
		end
	end

	local function applyLensGeometry(canvasAxisPos, drawAxisLen, drawCrossLen, bulgeAmt)
		local vert = isVertical()
		local win11 = isWin11Style()
		local b = math.clamp(bulgeAmt or 0, 0, 1.3)

		Lens.TopMeniscus.Visible = false
		Lens.BottomCaustic.Visible = false

		if vert then
			local scrollY = TabScroll.CanvasPosition.Y
			local localY = canvasAxisPos - scrollY
			local iy = math.floor(localY + 0.5)
			local ih = math.max(32, math.floor(drawAxisLen + 0.5))
			local iw = math.max(LENS_HEIGHT, math.floor(drawCrossLen + 0.5))
			Lens.Root.AnchorPoint = Vector2.new(0.5, 0)
			Lens.Root.Position = UDim2.new(0, CENTER_Y, 0, iy)
			Lens.Root.Size = UDim2.fromOffset(iw, ih)

			local shPad = math.floor(6 + b * 10 + 0.5)
			Lens.DropShadow.AnchorPoint = Vector2.new(0.5, 0)
			Lens.DropShadow.Position = UDim2.new(0, CENTER_Y, 0, math.floor(localY - shPad * 0.5 + 0.5))
			Lens.DropShadow.Size = UDim2.fromOffset(iw + shPad, ih + shPad + 2)
			if Lens.Win11AccentBar then
				local barLen = math.floor(14 + math.min(b, 0.8) * 6 + 0.5)
				Lens.Win11AccentBar.Size = UDim2.fromOffset(3, barLen)
				if Nav.Position == "Left" then
					Lens.Win11AccentBar.AnchorPoint = Vector2.new(0, 0.5)
					Lens.Win11AccentBar.Position = UDim2.new(0, 2, 0.5, 0)
				else
					Lens.Win11AccentBar.AnchorPoint = Vector2.new(1, 0.5)
					Lens.Win11AccentBar.Position = UDim2.new(1, -2, 0.5, 0)
				end
			end
			syncMagnifiedTabRow(localY, ih, iw, win11 and 0 or b)
		else
			local scrollX = TabScroll.CanvasPosition.X
			local localX = canvasAxisPos - scrollX
			local ix = math.floor(localX + 0.5)
			local iw = math.max(34, math.floor(drawAxisLen + 0.5))
			local ih = math.max(LENS_HEIGHT, math.floor(drawCrossLen + 0.5))
			Lens.Root.AnchorPoint = Vector2.new(0, 0.5)
			Lens.Root.Position = UDim2.new(0, ix, 0, CENTER_Y)
			Lens.Root.Size = UDim2.fromOffset(iw, ih)

			local shPad = math.floor(8 + b * 12 + 0.5)
			Lens.DropShadow.AnchorPoint = Vector2.new(0, 0.5)
			Lens.DropShadow.Position = UDim2.new(0, math.floor(localX - shPad * 0.5 + 0.5), 0, CENTER_Y + math.floor(1 + b * 2))
			Lens.DropShadow.Size = UDim2.fromOffset(iw + shPad, ih + shPad)
			if Lens.Win11AccentBar then
				local barLen = math.floor(16 + math.min(b, 0.8) * 8 + 0.5)
				Lens.Win11AccentBar.Size = UDim2.fromOffset(barLen, 3)
				if Nav.Position == "Top" then
					Lens.Win11AccentBar.AnchorPoint = Vector2.new(0.5, 0)
					Lens.Win11AccentBar.Position = UDim2.new(0.5, 0, 0, 2)
				else
					Lens.Win11AccentBar.AnchorPoint = Vector2.new(0.5, 1)
					Lens.Win11AccentBar.Position = UDim2.new(0.5, 0, 1, -2)
				end
			end
			syncMagnifiedTabRow(localX, iw, ih, win11 and 0 or b)
		end
	end

	local lensHideToken = 0
	local lensInFlight = false
	local syncLensGlideOcclusion

	local function targetLensToTab(tabIndex, instant)
		if not liquidLensEnabled then
			Lens.Root.Visible = false
			Lens.DropShadow.Visible = false
			return
		end
		lensHideToken = lensHideToken + 1
		local myHideToken = lensHideToken
		local entry = tabIndex and Nav.TabPills[tabIndex] or nil
		if not entry then
			lensVisibleTarget = false
			if instant or not BarFrame.Visible or Window.WorkspaceSuspended then
				Lens.Root.Visible = false
				Lens.DropShadow.ImageTransparency = 1
				Lens.DropShadow.Visible = false
				Lens.Scale.Scale = 0.88
			else
				Tween(Lens.DropShadow, 0.14, { ImageTransparency = 1 }):Play()
				Tween(Lens.Scale, 0.14, { Scale = 0.84 }):Play()
				task.delay(0.15, function()
					if lensHideToken == myHideToken and not lensVisibleTarget and not Nav.Destroyed then
						Lens.Root.Visible = false
						Lens.DropShadow.Visible = false
					end
				end)
			end
			return
		end

		local tx, tw = measurePillGeometry(entry)
		if not tx or not tw or tw <= 0 then
			return
		end

		local prevX = isFiniteNumber(lensTargetX) and lensTargetX or tx
		lensTargetX = tx
		lensTargetW = tw
		lensVisibleTarget = true
		Lens.Root.Visible = true
		Lens.DropShadow.Visible = true
		local shadowTarget = isWin11Style() and 1 or (isLightTheme() and 0.80 or 0.62)

		local shouldSnap = instant
			or not lensInitialized
			or not BarFrame.Visible
			or Window.WorkspaceSuspended == true
			or not isFiniteNumber(lensX)
			or not isFiniteNumber(lensW)

		if shouldSnap then
			lensX = tx
			lensW = tw
			lensVX = 0
			lensVW = 0
			lensBulge = 0
			lensBulgeV = 0
			lensBulgeTarget = 0
			lensInitialized = true
			applyLensGeometry(lensX, lensW, LENS_HEIGHT, 0)
			Lens.DropShadow.ImageTransparency = shadowTarget
			Lens.PrismaticStroke.Transparency = 1
			Lens.RimStroke.Enabled = true
			Lens.RimStroke.Transparency = isWin11Style()
				and (liquidOilEnabled and (isLightTheme() and 0.32 or 0.44) or 0.90)
				or (isLightTheme() and 0.24 or 0.34)
			Lens.Scale.Scale = 1
			if syncLensGlideOcclusion then
				syncLensGlideOcclusion(false)
			end
		else
			if not isFiniteNumber(lensVX) then
				lensVX = 0
			end
			if not isFiniteNumber(lensVW) then
				lensVW = 0
			end
			-- Inject signature iOS 26 Liquid Glass bulge impulse when selecting/gliding tabs!
			local dist = math.abs(tx - prevX)
			local impulse = dist > 4 and 20.5 or 13.5
			lensBulgeV = math.max(lensBulgeV, impulse)
			lensBulgeTarget = 0
			if syncLensGlideOcclusion then
				syncLensGlideOcclusion(true)
			end
			Tween(Lens.DropShadow, 0.14, { ImageTransparency = shadowTarget }):Play()
			Tween(Lens.Scale, 0.16, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end

	track(TabScroll:GetPropertyChangedSignal("CanvasPosition"), function()
		if lensVisibleTarget and Lens.Root.Visible then
			local curH = LENS_HEIGHT + lensBulge * LENS_BULGE_EXTRA_H
			local curW = lensW + lensBulge * LENS_BULGE_EXTRA_W
			applyLensGeometry(lensX - (lensBulge * LENS_BULGE_EXTRA_W * 0.5), curW, curH, lensBulge)
		end
	end)

	local function updateResponsiveWidth()
		if Nav.Destroyed then
			return
		end
		applyOrientationChrome()
		local cam = workspace.CurrentCamera
		local vpX = (cam and cam.ViewportSize and cam.ViewportSize.X > 0 and cam.ViewportSize.X) or 844
		local vpY = (cam and cam.ViewportSize and cam.ViewportSize.Y > 0 and cam.ViewportSize.Y) or 390

		if isVertical() then
			local maxRailH = math.clamp(math.floor(vpY - 160), 148, 280)
			local minRailH = math.min(148, maxRailH)
			TabRailConstraint.MinSize = Vector2.new(ISLAND_HEIGHT, minRailH)
			TabRailConstraint.MaxSize = Vector2.new(ISLAND_HEIGHT, maxRailH)

			local realContentH = syncTabCanvasWidth()
			local desiredH = math.clamp(realContentH + 10, minRailH, maxRailH)
			local finalRailH = math.floor(desiredH + 0.5)
			layoutThreeIslands(finalRailH, false)
			syncTabCanvasWidth()
		else
			local maxRailW = math.clamp(math.floor(vpX - 180), 184, 420)
			local minRailW = math.min(188, maxRailW)
			TabRailConstraint.MinSize = Vector2.new(minRailW, ISLAND_HEIGHT)
			TabRailConstraint.MaxSize = Vector2.new(maxRailW, ISLAND_HEIGHT)

			local realContentW = syncTabCanvasWidth()
			local desiredW = math.clamp(realContentW + 10, minRailW, maxRailW)
			local finalRailW = math.floor(desiredW + 0.5)
			layoutThreeIslands(finalRailW, false)
			syncTabCanvasWidth()
		end

		if Nav.ActiveTabIndex and Nav.TabPills[Nav.ActiveTabIndex] then
			targetLensToTab(Nav.ActiveTabIndex, not lensInitialized)
		end
		updateRefractionNow()
	end

	-- ========================================================================
	-- Left & Right Orb Hover / Touch-Bloom Choreography
	-- ========================================================================
	local settingsActive = false
	local keybindActive = false
	local searchActive = false

	local function scheduleLeftAutoCollapse(delaySec)
		leftCollapseToken = leftCollapseToken + 1
		local myTok = leftCollapseToken
		task.delay(delaySec or 0.34, function()
			if leftCollapseToken == myTok and not Nav.Destroyed and not Nav.HubInfoOpen and not keybindActive and not settingsActive then
				setLeftExpanded(false, true)
			end
		end)
	end

	local function scheduleRightAutoCollapse(delaySec)
		rightCollapseToken = rightCollapseToken + 1
		local myTok = rightCollapseToken
		task.delay(delaySec or 0.34, function()
			if rightCollapseToken == myTok and not Nav.Destroyed and not searchActive then
				setRightExpanded(false, true)
			end
		end)
	end

	track(LeftIsland.Shell.MouseEnter, function()
		if not isTouchOnly then
			leftCollapseToken = leftCollapseToken + 1
			setLeftExpanded(true, true)
		end
	end)
	track(LeftIsland.Shell.MouseLeave, function()
		if not isTouchOnly then
			scheduleLeftAutoCollapse(0.32)
		end
	end)

	track(RightIsland.Shell.MouseEnter, function()
		if not isTouchOnly then
			rightCollapseToken = rightCollapseToken + 1
			setRightExpanded(true, true)
		end
	end)
	track(RightIsland.Shell.MouseLeave, function()
		if not isTouchOnly then
			scheduleRightAutoCollapse(0.32)
		end
	end)

	local function getHoverColor()
		return isLightTheme() and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
	end

	-- ========================================================================
	-- HubInfoPopover Logic
	-- ========================================================================
	local hubInfoToken = 0

	local function syncHubInfoHeight()
		local measured = Hub.BodyLayout.AbsoluteContentSize.Y
		local targetH
		if measured and measured > 0 then
			local barScale = getBarScale()
			local popScale = math.max(Hub.Scale.Scale or 1, 0.5)
			targetH = math.ceil((measured / (barScale * popScale)) + HUB_CARD_PAD * 2)
		else
			local est = HUB_CARD_PAD * 2 + 30 + 6 + 1 + 6 + 13
			if Hub.Desc.Visible and Hub.Desc.Text ~= "" then
				local lines = math.max(1, math.ceil(#Hub.Desc.Text / 30))
				est = est + 6 + 1 + 6 + (lines * 13)
			end
			if Hub.TagsRow.Visible then
				est = est + 6 + 17
			end
			targetH = est
		end
		targetH = math.max(76, targetH)
		Hub.Card.Size = UDim2.fromOffset(HUB_CARD_W, targetH)
		Hub.Popover.Size = UDim2.fromOffset(HUB_CARD_W, targetH + HUB_TAIL_H)
		Hub.Shadow.Size = UDim2.fromOffset(HUB_CARD_W + 24, targetH + 22)
		return targetH
	end

	local function computeHubInfoPosition(cardH)
		local barScale = getBarScale()
		local cam = workspace.CurrentCamera
		local vpX = (cam and cam.ViewportSize and cam.ViewportSize.X > 0 and cam.ViewportSize.X)
			or (Window.Parent and Window.Parent.AbsoluteSize and Window.Parent.AbsoluteSize.X > 0 and Window.Parent.AbsoluteSize.X)
			or 844

		local pos = Nav.Position
		if pos == "Left" then
			Hub.Popover.AnchorPoint = Vector2.new(0, 0)
			Hub.Shadow.AnchorPoint = Vector2.new(0, 0)
			Hub.TailWrap.Visible = false
			Hub.TailBridge.Visible = false
			return SHADOW_MARGIN_X + ISLAND_HEIGHT + 8, SHADOW_MARGIN_Y
		elseif pos == "Right" then
			Hub.Popover.AnchorPoint = Vector2.new(1, 0)
			Hub.Shadow.AnchorPoint = Vector2.new(1, 0)
			Hub.TailWrap.Visible = false
			Hub.TailBridge.Visible = false
			return SHADOW_MARGIN_X - 8, SHADOW_MARGIN_Y
		elseif pos == "Top" then
			Hub.Popover.AnchorPoint = Vector2.new(0, 0)
			Hub.Shadow.AnchorPoint = Vector2.new(0, 0)
			Hub.TailWrap.Visible = false
			Hub.TailBridge.Visible = false
			local appCenterLocalX = SHADOW_MARGIN_X + 22
			if BarFrame.AbsoluteSize.X > 0 and AppBtn.AbsoluteSize.X > 0 then
				appCenterLocalX = (AppBtn.AbsolutePosition.X - BarFrame.AbsolutePosition.X + AppBtn.AbsoluteSize.X * 0.5)
					/ barScale
			end
			local px = math.floor(appCenterLocalX - 26)
			if BarFrame.AbsoluteSize.X > 0 then
				local barLeftScreen = BarFrame.AbsolutePosition.X
				local minLocalX = math.ceil((8 - barLeftScreen) / barScale)
				local maxLocalX = math.floor((vpX - 8 - barLeftScreen) / barScale - HUB_CARD_W)
				px = math.clamp(px, minLocalX, math.max(minLocalX, maxLocalX))
			end
			return px, SHADOW_MARGIN_Y + ISLAND_HEIGHT + 8
		end

		Hub.Popover.AnchorPoint = Vector2.new(0, 1)
		Hub.Shadow.AnchorPoint = Vector2.new(0, 1)
		Hub.TailWrap.Visible = true
		Hub.TailBridge.Visible = true

		local appCenterLocalX = SHADOW_MARGIN_X + 22
		local islandTopLocalY = SHADOW_MARGIN_Y
		if BarFrame.AbsoluteSize.X > 0 and AppBtn.AbsoluteSize.X > 0 and LeftIsland.Wrapper.AbsoluteSize.Y > 0 then
			appCenterLocalX = (AppBtn.AbsolutePosition.X - BarFrame.AbsolutePosition.X + AppBtn.AbsoluteSize.X * 0.5)
				/ barScale
			islandTopLocalY = (LeftIsland.Wrapper.AbsolutePosition.Y - BarFrame.AbsolutePosition.Y) / barScale
		end

		local px = math.floor(appCenterLocalX - 26)
		if BarFrame.AbsoluteSize.X > 0 then
			local barLeftScreen = BarFrame.AbsolutePosition.X
			local minLocalX = math.ceil((8 - barLeftScreen) / barScale)
			local maxLocalX = math.floor((vpX - 8 - barLeftScreen) / barScale - HUB_CARD_W)
			px = math.clamp(px, minLocalX, math.max(minLocalX, maxLocalX))
		end

		local py = math.floor(islandTopLocalY - 3)
		local tailLocalX = math.clamp(math.floor(appCenterLocalX - px + 0.5), 18, HUB_CARD_W - 18)
		Hub.TailWrap.Position = UDim2.fromOffset(tailLocalX, cardH - 1)
		Hub.TailBridge.Position = UDim2.fromOffset(tailLocalX, cardH)
		return px, py
	end

	function Nav:RefreshHubInfo()
		if Nav.Destroyed then
			return
		end
		local light = isLightTheme()
		Hub.Title.Text = tostring(Window.Title or "UI Library")

		local versionText = Window.Version
		if (not versionText or versionText == "") and WindUI and WindUI.Version and WindUI.Version ~= "" then
			versionText = "v" .. tostring(WindUI.Version):gsub("^v", "")
		end
		local hasVersion = type(versionText) == "string" and versionText ~= ""
		Hub.VersionPill.Visible = hasVersion
		if hasVersion then
			Hub.VersionLabel.Text = versionText
			Hub.Title.Size = UDim2.new(1, -48, 0, 16)
		else
			Hub.Title.Size = UDim2.new(1, 0, 0, 16)
		end

		local welcomeCfg = typeof(Window.WelcomeConfig) == "table" and Window.WelcomeConfig or nil
		local authorText = Window.Author
		if not authorText or authorText == "" then
			authorText = (welcomeCfg and welcomeCfg.Subtitle) or "WindUI • Liquid Glass"
		end
		Hub.Author.Text = tostring(authorText)

		local descText = Window.Desc
		if (not descText or descText == "") and welcomeCfg and welcomeCfg.Description and welcomeCfg.Description ~= "" then
			descText = welcomeCfg.Description
		end
		local hasDesc = type(descText) == "string" and descText ~= ""
		Hub.Div1.Visible = hasDesc
		Hub.Desc.Visible = hasDesc
		Hub.Desc.Text = hasDesc and descText or ""

		for _, ch in ipairs(Hub.TagsRow:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		local tagsList = Window._Tags or {}
		local shownTags = 0
		for _, tEntry in ipairs(tagsList) do
			if tEntry and tEntry.Title and tostring(tEntry.Title) ~= "" then
				shownTags = shownTags + 1
				if shownTags > 3 then
					break
				end
				local customCol = resolveHubTagColor(tEntry.Color)
				local pillBg = customCol or (light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1))
				local pillBgT = customCol and 0.16 or (light and 0.92 or 0.88)
				local pillTxtCol = customCol and Creator.GetTextColorForHSB(customCol)
					or (light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F5F5F7"))
				New("Frame", {
					Name = "InfoTag_" .. tostring(shownTags),
					Size = UDim2.new(0, 0, 0, 17),
					AutomaticSize = "X",
					BackgroundColor3 = pillBg,
					BackgroundTransparency = pillBgT,
					BorderSizePixel = 0,
					LayoutOrder = shownTags,
					Parent = Hub.TagsRow,
				}, {
					New("UICorner", { CornerRadius = UDim.new(1, 0) }),
					New("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
					New("TextLabel", {
						Size = UDim2.new(0, 0, 1, 0),
						AutomaticSize = "X",
						BackgroundTransparency = 1,
						Text = tostring(tEntry.Title),
						TextSize = 9,
						TextColor3 = pillTxtCol,
						FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
					}),
				})
			end
		end
		Hub.TagsRow.Visible = shownTags > 0

		local tabCount = 0
		for _ in pairs(Nav.TabPills) do
			tabCount = tabCount + 1
		end
		local themeName = (type(Creator.Theme) == "table" and (Creator.Theme.Name or Creator.Theme.Title))
			or (WindUI and type(WindUI.CurrentTheme) == "string" and WindUI.CurrentTheme)
			or (type(Creator.Theme) == "string" and Creator.Theme)
			or (light and "MacOSLight" or "MacOS")
		local modeLabel = Window.LayoutMode or "NewForm"
		local styleLabel = isWin11Style() and "Windows11" or "MacOS"
		Hub.StatusText.Text = string.format("%s • %s • %s • %d tabs", modeLabel, styleLabel, tostring(themeName), tabCount)

		local cardH = syncHubInfoHeight()
		if Nav.HubInfoOpen then
			local px, py = computeHubInfoPosition(cardH)
			Hub.Popover.Position = UDim2.fromOffset(px, py)
			Hub.Shadow.Position = UDim2.fromOffset((Nav.Position == "Right") and (px + 12) or (px - 12), (Nav.Position == "Bottom") and (py + 6) or (py - 8))
		end
	end

	track(Hub.BodyLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		if not Nav.Destroyed and Nav.HubInfoOpen then
			local cardH = syncHubInfoHeight()
			local px, py = computeHubInfoPosition(cardH)
			Hub.Popover.Position = UDim2.fromOffset(px, py)
			Hub.Shadow.Position = UDim2.fromOffset((Nav.Position == "Right") and (px + 12) or (px - 12), (Nav.Position == "Bottom") and (py + 6) or (py - 8))
		end
	end)

	function Nav:ShowHubInfo(animate)
		if Nav.Destroyed then
			return
		end
		hubInfoToken = hubInfoToken + 1
		Nav.HubInfoOpen = true
		Nav:RefreshHubInfo()

		local cardH = syncHubInfoHeight()
		local px, py = computeHubInfoPosition(cardH)
		local light = isLightTheme()
		local shadowTargetT = light and 0.86 or 0.72
		local shadowX = (Nav.Position == "Right") and (px + 12) or (px - 12)
		local shadowY = (Nav.Position == "Bottom") and (py + 6) or (py - 8)
		local enterOffY = (Nav.Position == "Top") and -6 or 6

		Hub.Popover.Visible = true
		Hub.Shadow.Visible = true

		if animate == false then
			Hub.Popover.Position = UDim2.fromOffset(px, py)
			Hub.Scale.Scale = 1
			Hub.Shadow.Position = UDim2.fromOffset(shadowX, shadowY)
			Hub.Shadow.ImageTransparency = shadowTargetT
		else
			Hub.Popover.Position = UDim2.fromOffset(px, py + enterOffY)
			Hub.Scale.Scale = 0.90
			Hub.Shadow.Position = UDim2.fromOffset(shadowX, shadowY + enterOffY)
			Hub.Shadow.ImageTransparency = 1

			Tween(Hub.Popover, 0.22, { Position = UDim2.fromOffset(px, py) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(Hub.Scale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
			Tween(Hub.Shadow, 0.22, {
				Position = UDim2.fromOffset(shadowX, shadowY),
				ImageTransparency = shadowTargetT,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
		if refreshUtilityVisuals then
			refreshUtilityVisuals()
		end
	end

	function Nav:HideHubInfo(animate)
		if Nav.Destroyed then
			return
		end
		hubInfoToken = hubInfoToken + 1
		local myTok = hubInfoToken
		Nav.HubInfoOpen = false

		if animate == false or not Hub.Popover.Visible then
			Hub.Popover.Visible = false
			Hub.Scale.Scale = 0.92
			Hub.Shadow.Visible = false
			Hub.Shadow.ImageTransparency = 1
		else
			local curPos = Hub.Popover.Position
			Tween(Hub.Popover, 0.16, { Position = UDim2.fromOffset(curPos.X.Offset, curPos.Y.Offset + 6) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
			Tween(Hub.Scale, 0.16, { Scale = 0.92 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
			Tween(Hub.Shadow, 0.15, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
			task.delay(0.17, function()
				if hubInfoToken == myTok and not Nav.HubInfoOpen and not Nav.Destroyed then
					Hub.Popover.Visible = false
					Hub.Shadow.Visible = false
				end
			end)
		end
		if refreshUtilityVisuals then
			refreshUtilityVisuals()
		end
	end

	function Nav:ToggleHubInfo(animate)
		if Nav.HubInfoOpen then
			Nav:HideHubInfo(animate)
		else
			Nav:ShowHubInfo(animate)
		end
	end

	-- ========================================================================
	-- Action Button Handlers (AppBtn, SettingsBtn, KeybindBtn, SearchBtn, HideLibBtn, CloseBtn)
	-- ========================================================================
	local appHoldActive = false
	local appHoldToken = 0
	local appHoldInput = nil
	local appHoldStartPos = nil
	local suppressAppClickUntil = 0

	track(AppBtn.MouseEnter, function()
		if not Nav.HubInfoOpen then
			AppBtn.BackgroundColor3 = getHoverColor()
			Tween(AppBtn, 0.12, { BackgroundTransparency = 0.88 }):Play()
		end
	end)
	track(AppBtn.MouseLeave, function()
		if not Nav.HubInfoOpen then
			Tween(AppBtn, 0.12, { BackgroundTransparency = 1 }):Play()
		end
	end)

	track(AppBtn.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			appHoldActive = true
			appHoldInput = input
			appHoldStartPos = input.Position
			appHoldToken = appHoldToken + 1
			local myHoldTok = appHoldToken

			task.delay(HUB_HOLD_SECONDS, function()
				if appHoldToken == myHoldTok and appHoldActive and not Nav.Destroyed then
					appHoldActive = false
					suppressAppClickUntil = tick() + 0.30
					if AppScaleObj then
						Tween(AppScaleObj, 0.12, { Scale = 1.12 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
						task.delay(0.13, function()
							if AppScaleObj and not Nav.Destroyed then
								Tween(AppScaleObj, 0.18, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
							end
						end)
					end
					Nav:ShowHubInfo(true)
				end
			end)
		end
	end)

	track(UserInputService.InputChanged, function(input)
		if not appHoldActive or Nav.Destroyed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if appHoldInput and appHoldInput.UserInputType == Enum.UserInputType.Touch and input ~= appHoldInput then
			return
		end
		if appHoldStartPos and input.Position then
			local dx = input.Position.X - appHoldStartPos.X
			local dy = input.Position.Y - appHoldStartPos.Y
			if (dx * dx + dy * dy) > 256 then
				appHoldActive = false
				appHoldToken = appHoldToken + 1
			end
		end
	end)

	track(UserInputService.InputEnded, function(input)
		if not appHoldActive then
			return
		end
		local same = (input == appHoldInput)
			or (
				appHoldInput
				and appHoldInput.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseButton1
			)
		if same then
			appHoldActive = false
			appHoldInput = nil
			appHoldToken = appHoldToken + 1
		end
	end)

	track(UserInputService.InputBegan, function(input)
		if Nav.Destroyed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		local pos = input.Position
		if Nav.HubInfoOpen and pos and Hub.Card.AbsoluteSize.X > 0 then
			local cp, cs = Hub.Card.AbsolutePosition, Hub.Card.AbsoluteSize
			local inCard = pos.X >= cp.X - 4 and pos.X <= cp.X + cs.X + 4 and pos.Y >= cp.Y - 4 and pos.Y <= cp.Y + cs.Y + 4
			local ap, as = AppBtn.AbsolutePosition, AppBtn.AbsoluteSize
			local inAppBtn = as.X > 0 and pos.X >= ap.X - 4 and pos.X <= ap.X + as.X + 4 and pos.Y >= ap.Y - 4 and pos.Y <= ap.Y + as.Y + 4
			if not inCard and not inAppBtn then
				Nav:HideHubInfo(true)
			end
		end
		-- On touch, tapping outside expanded orbs collapses them smoothly
		if isTouchOnly and pos and (Nav.LeftExpanded or Nav.RightExpanded) then
			if Nav.LeftExpanded and LeftIsland.Shell.AbsoluteSize.X > 0 then
				local lp, ls = LeftIsland.Shell.AbsolutePosition, LeftIsland.Shell.AbsoluteSize
				if pos.X < lp.X - 6 or pos.X > lp.X + ls.X + 6 or pos.Y < lp.Y - 6 or pos.Y > lp.Y + ls.Y + 6 then
					setLeftExpanded(false, true)
				end
			end
			if Nav.RightExpanded and RightIsland.Shell.AbsoluteSize.X > 0 then
				local rp, rs = RightIsland.Shell.AbsolutePosition, RightIsland.Shell.AbsoluteSize
				if pos.X < rp.X - 6 or pos.X > rp.X + rs.X + 6 or pos.Y < rp.Y - 6 or pos.Y > rp.Y + rs.Y + 6 then
					setRightExpanded(false, true)
				end
			end
		end
	end)

	track(AppBtn.MouseButton1Click, function()
		if tick() < suppressAppClickUntil then
			return
		end
		if Nav.HubInfoOpen then
			Nav:HideHubInfo(true)
			return
		end
		if Nav.LibraryHidden and Window.SetLibraryHidden then
			Window:SetLibraryHidden(false)
		end
		if isTouchOnly and not Nav.LeftExpanded then
			setLeftExpanded(true, true)
			scheduleLeftAutoCollapse(3.4)
			return
		end
		if Window.SetToTheCenter then
			Window:SetToTheCenter()
		end
	end)

	-- Touch hold on SearchBtn blooms RightIsland (🔍 👁️ ✕); quick tap opens Search!
	local searchHoldActive = false
	local searchHoldToken = 0
	local suppressSearchClickUntil = 0

	track(SearchBtn.InputBegan, function(input)
		if isTouchOnly and input.UserInputType == Enum.UserInputType.Touch then
			searchHoldActive = true
			searchHoldToken = searchHoldToken + 1
			local myTok = searchHoldToken
			task.delay(0.24, function()
				if searchHoldActive and searchHoldToken == myTok and not Nav.Destroyed then
					searchHoldActive = false
					suppressSearchClickUntil = tick() + 0.28
					setRightExpanded(not Nav.RightExpanded, true)
					if Nav.RightExpanded then
						scheduleRightAutoCollapse(3.8)
					end
				end
			end)
		end
	end)
	track(SearchBtn.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			searchHoldActive = false
			searchHoldToken = searchHoldToken + 1
		end
	end)

	local function setActionBtnActive(btn, iconObj, strokeObj, active)
		local light = isLightTheme()
		if active then
			btn.BackgroundColor3 = Color3.new(1, 1, 1)
			Tween(btn, 0.14, { BackgroundTransparency = light and 0.08 or 0.80 }):Play()
			if strokeObj then
				strokeObj.Color = light and Color3.fromHex("#A6ACB8") or Color3.new(1, 1, 1)
				Tween(strokeObj, 0.14, { Transparency = light and 0.48 or 0.66 }):Play()
			end
			if iconObj and iconObj:FindFirstChild("ImageLabel") then
				Tween(iconObj.ImageLabel, 0.14, {
					ImageColor3 = light and Color3.fromHex("#0F0F10") or Color3.fromHex("#FFFFFF"),
					ImageTransparency = 0,
				}):Play()
			end
		else
			Tween(btn, 0.14, { BackgroundTransparency = 1 }):Play()
			if strokeObj then
				Tween(strokeObj, 0.14, { Transparency = 1 }):Play()
			end
			if iconObj and iconObj:FindFirstChild("ImageLabel") then
				Tween(iconObj.ImageLabel, 0.14, {
					ImageColor3 = light and Color3.fromHex("#2C2D33") or Color3.fromHex("#ECEEF4"),
					ImageTransparency = light and 0.10 or 0.14,
				}):Play()
			end
		end
	end

	local function swapHideLibIcon(isHidden)
		if HideLibIcon then
			HideLibIcon:Destroy()
		end
		local nextIcon = isHidden and eyeOpenIconName or eyeSlashIconName
		HideLibIcon = createIconFrame(nextIcon, "NavBar_HideLib", 15, "Icon")
		HideLibIcon.Parent = HideLibBtn
	end

	refreshUtilityVisuals = function()
		local isSwitcherOpen = Window.IsWorkspaceSwitcherOpen and Window:IsWorkspaceSwitcherOpen() == true
		local isKeybindOpen = Window.KeybindMenu and not Window.KeybindMenu.Destroyed and Window.KeybindMenu.Visible == true
		keybindActive = isSwitcherOpen or isKeybindOpen
		searchActive = Window.IsSearchOpen and Window:IsSearchOpen() == true or false

		local light = isLightTheme()
		local wsCount = (Window.GetWorkspaceCount and Window:GetWorkspaceCount()) or 1
		if KeybindWsBadge and KeybindWsBadgeText then
			KeybindWsBadge.Visible = wsCount >= 2
			if wsCount >= 2 then
				KeybindWsBadgeText.Text = wsCount > 99 and "99+" or tostring(wsCount)
				KeybindWsBadge.Size = UDim2.fromOffset(wsCount > 99 and 19 or (wsCount >= 10 and 16 or 12), 12)
				KeybindWsBadge.BackgroundColor3 = light and Color3.fromHex("#1C1C1E") or Color3.fromHex("#F2F2F7")
				KeybindWsBadgeText.TextColor3 = light and Color3.fromHex("#FFFFFF") or Color3.fromHex("#111114")
			end
		end
		CollapsedWsDot.Visible = (wsCount >= 2) and (not Nav.LeftExpanded)

		if Nav.HubInfoOpen then
			AppBtn.BackgroundColor3 = Color3.new(1, 1, 1)
			Tween(AppBtn, 0.14, { BackgroundTransparency = light and 0.08 or 0.80 }):Play()
			if AppStroke then
				AppStroke.Color = light and Color3.fromHex("#A6ACB8") or Color3.new(1, 1, 1)
				Tween(AppStroke, 0.14, { Transparency = light and 0.48 or 0.66 }):Play()
			end
		else
			Tween(AppBtn, 0.14, { BackgroundTransparency = 1 }):Play()
			if AppStroke then
				Tween(AppStroke, 0.14, { Transparency = 1 }):Play()
			end
		end

		setActionBtnActive(SettingsBtn, SettingsIcon, SettingsStroke, settingsActive)
		setActionBtnActive(KeybindBtn, KeybindIcon, KeybindStroke, keybindActive)
		setActionBtnActive(SearchBtn, SearchIcon, SearchStroke, searchActive)
		setActionBtnActive(HideLibBtn, HideLibIcon, HideLibStroke, Nav.LibraryHidden)
	end

	local function bindHoverHighlight(btn, isActiveFn)
		track(btn.MouseEnter, function()
			if not isActiveFn() then
				btn.BackgroundColor3 = getHoverColor()
				Tween(btn, 0.12, { BackgroundTransparency = 0.88 }):Play()
			end
		end)
		track(btn.MouseLeave, function()
			if not isActiveFn() then
				Tween(btn, 0.12, { BackgroundTransparency = 1 }):Play()
			end
		end)
	end
	bindHoverHighlight(SettingsBtn, function() return settingsActive end)
	bindHoverHighlight(KeybindBtn, function() return keybindActive end)
	bindHoverHighlight(SearchBtn, function() return searchActive end)
	bindHoverHighlight(HideLibBtn, function() return Nav.LibraryHidden end)
	bindHoverHighlight(CloseBtn, function() return false end)

	local function findSettingsTab()
		if not Window.TabModule or not Window.TabModule.Tabs then
			return nil
		end
		for _, t in pairs(Window.TabModule.Tabs) do
			if t._IsSettingsTab then
				return t
			end
		end
		for _, t in pairs(Window.TabModule.Tabs) do
			local lower = string.lower(tostring(t.Title or ""))
			if string.find(lower, "setting", 1, true) then
				return t
			end
		end
		return nil
	end

	track(SettingsBtn.MouseButton1Click, function()
		if Config.OnSettings then
			Creator.SafeCallback(Config.OnSettings)
			return
		end
		if Nav.LibraryHidden and Window.SetLibraryHidden then
			Window:SetLibraryHidden(false)
		end
		local sTab = findSettingsTab()
		if not sTab and Window.CreateSettingsTab then
			sTab = Window:CreateSettingsTab({ Title = "Settings", Icon = settingsIconName })
		end
		if sTab then
			if Nav.ActiveTabIndex == sTab.Index then
				local targetBack = Nav.PreviousNonSettingsTab or (Nav.TabOrder and Nav.TabOrder[1])
				if targetBack then
					Window:SelectTab(targetBack)
				end
			else
				sTab:Select()
			end
		end
	end)

	track(KeybindBtn.MouseButton1Click, function()
		if Config.OnKeybind then
			Creator.SafeCallback(Config.OnKeybind)
			return
		end
		if Nav.HubInfoOpen then
			Nav:HideHubInfo(false)
		end
		if Window.CloseSearch then
			Window:CloseSearch(true)
		end
		if Window.ToggleWorkspaceSwitcher then
			Window:ToggleWorkspaceSwitcher()
			refreshUtilityVisuals()
		elseif Window.ToggleKeybindMenu then
			Window:ToggleKeybindMenu()
			refreshUtilityVisuals()
		end
	end)

	track(KeybindBtn.MouseButton2Click, function()
		if Window.ToggleKeybindMenu then
			Window:ToggleKeybindMenu()
			refreshUtilityVisuals()
		end
	end)

	track(SearchBtn.MouseButton1Click, function()
		if tick() < suppressSearchClickUntil then
			return
		end
		if Config.OnSearch then
			Creator.SafeCallback(Config.OnSearch)
			return
		end
		if Nav.HubInfoOpen then
			Nav:HideHubInfo(false)
		end
		if Window.CloseWorkspaceSwitcher then
			Window:CloseWorkspaceSwitcher(false)
		end
		if Window.ToggleSearch then
			Window:ToggleSearch()
			refreshUtilityVisuals()
		elseif Window.OpenSearch then
			Window:OpenSearch()
			refreshUtilityVisuals()
		end
	end)

	track(HideLibBtn.MouseButton1Click, function()
		if Window.ToggleLibraryHidden then
			Window:ToggleLibraryHidden()
		elseif Window.Toggle then
			Window:Toggle()
		end
	end)

	-- ========================================================================
	-- Tab Pill & Magnified Lens Tab Clone Visual Sync (Strict Mutual Exclusion!)
	-- ========================================================================
	local function setEntryBaseVisible(pillEntry, visible, light, tintIcon)
		local restT = visible and (light and 0.18 or 0.24) or 1
		local restCol = light and Color3.fromHex("#363840") or Color3.fromHex("#D6D9E2")
		local restIconCol = light and Color3.fromHex("#363840") or Color3.fromHex("#D0D4DE")
		if pillEntry.Label then
			if visible then
				pillEntry.Label.FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium)
				pillEntry.Label.TextColor3 = restCol
			end
			pillEntry.Label.TextTransparency = restT
		end
		if pillEntry.Monogram then
			if visible then
				pillEntry.Monogram.FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium)
				pillEntry.Monogram.TextColor3 = restCol
			end
			pillEntry.Monogram.TextTransparency = restT
		end
		if pillEntry.Icon and pillEntry.Icon:FindFirstChild("ImageLabel") then
			if visible and tintIcon then
				pillEntry.Icon.ImageLabel.ImageColor3 = restIconCol
			end
			pillEntry.Icon.ImageLabel.ImageTransparency = visible and (tintIcon and restT or 0.18) or 1
		end
	end

	local function setEntryMagVisible(pillEntry, visible, light, tintIcon)
		if not pillEntry.MagClone then
			return
		end
		local sharpCol = light and Color3.fromHex("#0B0C0E") or Color3.fromHex("#FFFFFF")
		pillEntry.MagClone.Frame.Visible = visible == true
		pillEntry.MagClone.Label.TextColor3 = sharpCol
		pillEntry.MagClone.Label.TextTransparency = visible and 0 or 1
		pillEntry.MagClone.Monogram.TextColor3 = sharpCol
		pillEntry.MagClone.Monogram.TextTransparency = visible and 0 or 1
		if pillEntry.MagClone.Icon and pillEntry.MagClone.Icon:FindFirstChild("ImageLabel") then
			if tintIcon then
				pillEntry.MagClone.Icon.ImageLabel.ImageColor3 = sharpCol
			end
			pillEntry.MagClone.Icon.ImageLabel.ImageTransparency = visible and 0 or 1
		end
	end

	local function setEntryHighlightState(pillEntry, emphasized, light, tintIcon, scaleFactor)
		local sharpCol = light and Color3.fromHex("#0B0C0E") or Color3.fromHex("#FFFFFF")
		local restCol = light and Color3.fromHex("#363840") or Color3.fromHex("#D6D9E2")
		local restIconCol = light and Color3.fromHex("#363840") or Color3.fromHex("#D0D4DE")
		local restT = light and 0.18 or 0.24

		if pillEntry.Label then
			pillEntry.Label.FontFace = Font.new(Creator.Font, emphasized and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium)
			pillEntry.Label.TextColor3 = emphasized and sharpCol or restCol
			pillEntry.Label.TextTransparency = emphasized and 0 or restT
		end
		if pillEntry.Monogram then
			pillEntry.Monogram.FontFace = Font.new(Creator.Font, emphasized and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium)
			pillEntry.Monogram.TextColor3 = emphasized and sharpCol or restCol
			pillEntry.Monogram.TextTransparency = emphasized and 0 or restT
		end
		if pillEntry.Icon and pillEntry.Icon:FindFirstChild("ImageLabel") then
			if tintIcon then
				pillEntry.Icon.ImageLabel.ImageColor3 = emphasized and sharpCol or restIconCol
			end
			pillEntry.Icon.ImageLabel.ImageTransparency = emphasized and 0 or (tintIcon and restT or 0.18)
		end
		if pillEntry.Scale then
			pillEntry.Scale.Scale = scaleFactor or 1
		end
	end

	local function syncLensTextExclusivity()
		if not liquidLensEnabled then
			return
		end
		local light = isLightTheme()
		local win11 = isWin11Style()
		local activeIdx = nil
		if lensVisibleTarget and Lens.Root.Visible then
			if isScrubbing and scrubHoverTabIndex then
				activeIdx = scrubHoverTabIndex
			elseif not lensInFlight then
				activeIdx = Nav.ActiveTabIndex
			elseif isFiniteNumber(lensX) and isFiniteNumber(lensW) and lensW > 0 then
				local bestIdx = Nav.ActiveTabIndex
				local bestOverlap = 6
				local l0 = lensX
				local l1 = lensX + lensW
				for idx, entry in pairs(Nav.TabPills) do
					if entry and entry.Button and entry.Button.Visible then
						local tx, tw = measurePillGeometry(entry)
						if tx and tw and tw > 0 then
							local ov = math.min(l1, tx + tw) - math.max(l0, tx)
							if ov > bestOverlap then
								bestOverlap = ov
								bestIdx = idx
							end
						end
					end
				end
				activeIdx = bestIdx
			else
				activeIdx = Nav.ActiveTabIndex
			end
		else
			activeIdx = Nav.ActiveTabIndex
		end

		-- Every base tab stays 100% visible & unclipped at all times (ZERO vanishing or half-clipped labels!)
		-- Active/lens-captured tab gets crisp high-contrast SemiBold + subtle Liquid Glass optical scale in MacOS.
		local activeScale = win11 and 1 or (1.03 + math.clamp(lensBulge or 0, 0, 1) * 0.05)
		for idx, entry in pairs(Nav.TabPills) do
			if entry and entry.Button then
				local tintIcon = isTintableIcon(entry.Tab.Icon, entry.Tab.IconThemed, entry.Tab.IconColor)
				if entry.MagClone and entry.MagClone.Frame then
					entry.MagClone.Frame.Visible = false
				end
				local isEmph = (idx == activeIdx)
				entry._capturedByLens = isEmph
				setEntryHighlightState(entry, isEmph, light, tintIcon, isEmph and activeScale or 1)
			end
		end
	end

	updatePillVisual = function(pillEntry, isActive)
		if not pillEntry or not pillEntry.Button then
			return
		end
		local light = isLightTheme()
		local tintIcon = isTintableIcon(pillEntry.Tab.Icon, pillEntry.Tab.IconThemed, pillEntry.Tab.IconColor)
		pillEntry.Active = isActive

		if liquidLensEnabled then
			pillEntry.Button.BackgroundTransparency = 1
			syncLensTextExclusivity()
			return
		end

		if isActive then
			pillEntry.Button.BackgroundColor3 = Color3.new(1, 1, 1)
			Tween(pillEntry.Button, 0.12, { BackgroundTransparency = light and 0.24 or 0.78 }):Play()
			if pillEntry.Label then
				pillEntry.Label.FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold)
				Tween(pillEntry.Label, 0.12, {
					TextColor3 = light and Color3.fromHex("#0F0F10") or Color3.fromHex("#FFFFFF"),
					TextTransparency = 0,
				}):Play()
			end
			if pillEntry.Monogram then
				pillEntry.Monogram.FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold)
				Tween(pillEntry.Monogram, 0.12, {
					TextColor3 = light and Color3.fromHex("#0F0F10") or Color3.fromHex("#FFFFFF"),
					TextTransparency = 0,
				}):Play()
			end
			if pillEntry.Icon and pillEntry.Icon:FindFirstChild("ImageLabel") then
				if tintIcon then
					Tween(pillEntry.Icon.ImageLabel, 0.12, {
						ImageColor3 = light and Color3.fromHex("#0F0F10") or Color3.fromHex("#FFFFFF"),
						ImageTransparency = 0,
					}):Play()
				else
					Tween(pillEntry.Icon.ImageLabel, 0.12, { ImageTransparency = 0 }):Play()
				end
			end
		else
			Tween(pillEntry.Button, 0.12, { BackgroundTransparency = 1 }):Play()
			setEntryBaseVisible(pillEntry, true, light, tintIcon)
		end
	end

	syncLensGlideOcclusion = function(inFlight)
		local nextFlight = inFlight == true
		lensInFlight = nextFlight
		local light = isLightTheme()
		if Lens.Occluder then
			Lens.Occluder.BackgroundTransparency = nextFlight and (light and 0.86 or 0.92) or (light and 0.72 or 0.82)
		end
		if liquidLensEnabled then
			syncLensTextExclusivity()
		elseif updatePillVisual then
			for idx, entry in pairs(Nav.TabPills) do
				updatePillVisual(entry, idx == Nav.ActiveTabIndex)
			end
		end
	end

	applyLiquidTheme()
	if Creator.OnThemeChange then
		local themeConn = Creator:OnThemeChange(applyLiquidTheme)
		if type(themeConn) == "table" and type(themeConn.Disconnect) == "function" then
			table.insert(Connections, themeConn)
		elseif type(themeConn) == "function" then
			table.insert(Connections, { Disconnect = themeConn })
		end
	end

	-- ========================================================================
	-- Continuous Drag-to-Scrub & Bulge Tracking
	-- ========================================================================
	local function screenAxisToCanvasAxis(screenCoord)
		local scale = getBarScale()
		local canvasOrigin = isVertical() and TabCanvas.AbsolutePosition.Y or TabCanvas.AbsolutePosition.X
		return (screenCoord - canvasOrigin) / scale
	end

	local function findTabAtCanvasAxis(localAxis)
		local bestIdx = nil
		local bestDist = math.huge
		for idx, entry in pairs(Nav.TabPills) do
			if entry and entry.Button and entry.Button.Visible and not entry.Tab.Locked then
				local left, w = measurePillGeometry(entry)
				if left and w then
					local right = left + w
					if localAxis >= left and localAxis <= right then
						return idx, entry
					end
					local cx = left + w * 0.5
					local d = math.abs(localAxis - cx)
					if d < bestDist then
						bestDist = d
						bestIdx = idx
					end
				end
			end
		end
		return bestIdx, bestIdx and Nav.TabPills[bestIdx] or nil
	end

	local function isTabStripOverflowing()
		local scale = getBarScale()
		if isVertical() then
			local viewH = TabScroll.AbsoluteSize.Y > 0 and (TabScroll.AbsoluteSize.Y / scale)
				or math.max(CenterIsland.Wrapper.Size.Y.Offset - 10, 138)
			return TabScroll.CanvasSize.Y.Offset > viewH + 4
		end
		local viewW = TabScroll.AbsoluteSize.X > 0 and (TabScroll.AbsoluteSize.X / scale)
			or math.max(CenterIsland.Wrapper.Size.X.Offset - 10, 174)
		return TabScroll.CanvasSize.X.Offset > viewW + 4
	end

	local function cancelScrubState(retargetActive)
		isPointerDown = false
		pointerInput = nil
		pointerStartTabIndex = nil
		isScrubbing = false
		scrubHoverTabIndex = nil
		lensBulgeTarget = 0
		TabScroll.ScrollingEnabled = true
		hideSideTabTooltip()
		if retargetActive and Nav.ActiveTabIndex and not Nav.Destroyed then
			targetLensToTab(Nav.ActiveTabIndex, false)
		end
	end

	function Nav:CancelScrub()
		cancelScrubState(false)
	end

	track(UserInputService.InputChanged, function(input)
		if not isPointerDown or Nav.Destroyed then
			return
		end
		if Window.WorkspaceSuspended or not BarFrame.Visible then
			cancelScrubState(false)
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if pointerInput and pointerInput.UserInputType == Enum.UserInputType.Touch and input ~= pointerInput then
			return
		end

		local vert = isVertical()
		local screenAxis = vert and input.Position.Y or input.Position.X
		local dragDelta = math.abs(screenAxis - pointerStartScreenX)

		if not isScrubbing then
			local isTouchInput = (input.UserInputType == Enum.UserInputType.Touch)
				or (pointerInput and pointerInput.UserInputType == Enum.UserInputType.Touch)
			local startedOnActive = (pointerStartTabIndex ~= nil and pointerStartTabIndex == Nav.ActiveTabIndex)
			local threshold = isTouchInput and (startedOnActive and 12 or 18) or (startedOnActive and 7 or 12)
			if dragDelta < threshold then
				return
			end
			if isTabStripOverflowing() and not startedOnActive then
				cancelScrubState(false)
				return
			end
			isScrubbing = true
			lensBulgeTarget = 1.0 -- Sustained full crystal droplet bulge while scrubbing!
			TabScroll.ScrollingEnabled = false
			local startLocalAxis = screenAxisToCanvasAxis(screenAxis)
			scrubPointerLocalX = startLocalAxis
			local curEntry = Nav.ActiveTabIndex and Nav.TabPills[Nav.ActiveTabIndex]
			local curW = (curEntry and curEntry._w) or lensW
			local baseX = isFiniteNumber(lensX) and lensX or ((curEntry and curEntry._x) or 0)
			scrubGrabOffsetX = math.clamp(startLocalAxis - baseX, curW * 0.25, curW * 0.75)
			local hitIdx = findTabAtCanvasAxis(startLocalAxis)
			scrubHoverTabIndex = hitIdx or pointerStartTabIndex or Nav.ActiveTabIndex
			if vert and scrubHoverTabIndex and Nav.TabPills[scrubHoverTabIndex] then
				showSideTabTooltip(Nav.TabPills[scrubHoverTabIndex])
			end
		end

		local localAxis = screenAxisToCanvasAxis(screenAxis)
		scrubPointerLocalX = localAxis

		if isTabStripOverflowing() then
			local scale = getBarScale()
			local edgeMargin = 28 * scale
			if vert then
				local scrollTop = TabScroll.AbsolutePosition.Y
				local scrollBottom = scrollTop + TabScroll.AbsoluteSize.Y
				local maxScroll = math.max(0, TabScroll.CanvasSize.Y.Offset - (TabScroll.AbsoluteSize.Y / scale))
				if screenAxis > scrollBottom - edgeMargin then
					TabScroll.CanvasPosition = Vector2.new(0, math.min(maxScroll, TabScroll.CanvasPosition.Y + 7))
				elseif screenAxis < scrollTop + edgeMargin then
					TabScroll.CanvasPosition = Vector2.new(0, math.max(0, TabScroll.CanvasPosition.Y - 7))
				end
			else
				local scrollLeft = TabScroll.AbsolutePosition.X
				local scrollRight = scrollLeft + TabScroll.AbsoluteSize.X
				local maxScroll = math.max(0, TabScroll.CanvasSize.X.Offset - (TabScroll.AbsoluteSize.X / scale))
				if screenAxis > scrollRight - edgeMargin then
					TabScroll.CanvasPosition = Vector2.new(math.min(maxScroll, TabScroll.CanvasPosition.X + 7), 0)
				elseif screenAxis < scrollLeft + edgeMargin then
					TabScroll.CanvasPosition = Vector2.new(math.max(0, TabScroll.CanvasPosition.X - 7), 0)
				end
			end
		end

		local idx, entry = findTabAtCanvasAxis(localAxis)
		if idx and entry and idx ~= scrubHoverTabIndex then
			scrubHoverTabIndex = idx
			lensTargetW = entry._w or lensTargetW
			lensBulgeV = math.max(lensBulgeV, 6.0)
			for k, e in pairs(Nav.TabPills) do
				updatePillVisual(e, k == idx)
			end
			if vert then
				showSideTabTooltip(entry)
			end
		end
	end)

	local function finishPointerRelease(input, isCancel)
		if not isPointerDown or Nav.Destroyed then
			return
		end
		local isSameRelease = (input == pointerInput)
			or (
				pointerInput
				and pointerInput.UserInputType == Enum.UserInputType.MouseButton1
				and input
				and input.UserInputType == Enum.UserInputType.MouseButton1
			)
			or (isCancel == true)
		if not isSameRelease then
			return
		end

		local wasScrubbing = isScrubbing
		local targetIdx = scrubHoverTabIndex

		isPointerDown = false
		pointerInput = nil
		pointerStartTabIndex = nil
		lensBulgeTarget = 0
		TabScroll.ScrollingEnabled = true
		if wasScrubbing then
			hideSideTabTooltip()
		end

		if wasScrubbing and not isCancel and not Window.WorkspaceSuspended then
			suppressClickUntil = os.clock() + 0.18
			local targetEntry = targetIdx and Nav.TabPills[targetIdx] or nil
			if targetEntry and not targetEntry.Tab.Locked then
				local tx, tw = measurePillGeometry(targetEntry)
				Nav.ActiveTabIndex = targetIdx
				if tx and tw then
					lensTargetX = tx
					lensTargetW = tw
				end
				lensVX = (isFiniteNumber(lensVX) and lensVX or 0) * 0.22
				isScrubbing = false
				scrubHoverTabIndex = nil

				if Nav.LibraryHidden and Window.SetLibraryHidden then
					Window:SetLibraryHidden(false)
				end
				if Window.TabModule and Window.TabModule.SelectedTab ~= targetIdx then
					targetEntry.Tab:Select()
				else
					Nav:SetActiveTab(targetIdx)
				end
			else
				isScrubbing = false
				scrubHoverTabIndex = nil
				if Nav.ActiveTabIndex then
					targetLensToTab(Nav.ActiveTabIndex, false)
				end
			end
		else
			isScrubbing = false
			scrubHoverTabIndex = nil
			if wasScrubbing and Nav.ActiveTabIndex then
				targetLensToTab(Nav.ActiveTabIndex, false)
			end
		end
	end

	track(UserInputService.InputEnded, function(input)
		finishPointerRelease(input, input and input.UserInputState == Enum.UserInputState.Cancel)
	end)
	if UserInputService.TouchEnded then
		track(UserInputService.TouchEnded, function(touch)
			if isPointerDown and pointerInput and pointerInput.UserInputType == Enum.UserInputType.Touch then
				if touch == pointerInput or touch.UserInputState == Enum.UserInputState.Cancel then
					finishPointerRelease(touch, touch.UserInputState == Enum.UserInputState.Cancel)
				end
			end
		end)
	end

	-- ========================================================================
	-- Tab Creation (Base Tab Pill + Synchronized Magnified Lens Clone)
	-- ========================================================================
	function Nav:AddTab(Tab)
		if Nav.Destroyed or not Tab or not Tab.Index then
			return
		end
		if Nav.TabPills[Tab.Index] or Tab._IsSettingsTab or Tab._HideInNavBar then
			return
		end

		local function makeTabIconInstance(tagSuffix)
			if not (Tab.Icon and Tab.Icon ~= "") then
				return nil
			end
			local ic = Creator.Image(
				Tab.Icon,
				"NavTab_" .. tostring(Tab.Index) .. tagSuffix,
				0,
				Window.Folder,
				"NavBarTab",
				Tab.IconColor and false or true,
				Tab.IconThemed,
				"TabIcon"
			)
			ic.Size = UDim2.fromOffset(14, 14)
			ic.LayoutOrder = 1
			if Tab.IconColor and ic:FindFirstChild("ImageLabel") then
				ic.ImageLabel.ImageColor3 = Tab.IconColor
			end
			return ic
		end

		local iconObj = makeTabIconInstance("")
		local monogramText = makeTabMonogram(Tab.Title)

		local monogramObj = New("TextLabel", {
			Name = "Monogram",
			Size = UDim2.fromOffset(22, 16),
			BackgroundTransparency = 1,
			Text = monogramText,
			TextSize = 11,
			TextTransparency = 0.24,
			TextColor3 = Color3.fromHex("#E6E6E6"),
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			TextXAlignment = "Center",
			TextYAlignment = "Center",
			Visible = false,
			LayoutOrder = 1,
		})

		local labelObj = New("TextLabel", {
			Name = "Label",
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = "X",
			BackgroundTransparency = 1,
			Text = Tab.Title or "Tab",
			TextSize = 12,
			TextTransparency = 0.32,
			TextColor3 = Color3.fromHex("#E6E6E6"),
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			TextXAlignment = "Center",
			LayoutOrder = 2,
		})

		local pillPadding = New("UIPadding", {
			PaddingLeft = UDim.new(0, 13),
			PaddingRight = UDim.new(0, 13),
		})

		local pillCorner = New("UICorner", { CornerRadius = isWin11Style() and UDim.new(0, 6) or UDim.new(1, 0) })
		local pillScale = New("UIScale", { Scale = 1 })
		local pillBtn = New("TextButton", {
			Name = "NavTab_" .. tostring(Tab.Index),
			Size = UDim2.fromOffset(76, LENS_HEIGHT),
			Position = UDim2.new(0, 0, 0, CENTER_Y),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			LayoutOrder = Tab.Index,
			ZIndex = 12,
			Parent = TabButtonsRow,
		}, {
			pillScale,
			pillCorner,
			pillPadding,
			New("UIListLayout", {
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				HorizontalAlignment = "Center",
				SortOrder = "LayoutOrder",
				Padding = UDim.new(0, 6),
			}),
			iconObj,
			monogramObj,
			labelObj,
		})

		-- Synchronized Magnified Clone inside ActiveGlassLens (renders 1.04x->1.19x zoomed refraction!)
		local magIcon = makeTabIconInstance("_Mag")
		local magMono = New("TextLabel", {
			Name = "Monogram",
			Size = UDim2.fromOffset(22, 16),
			BackgroundTransparency = 1,
			Text = monogramText,
			TextSize = 11,
			TextColor3 = Color3.new(1, 1, 1),
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			TextXAlignment = "Center",
			TextYAlignment = "Center",
			Visible = false,
			LayoutOrder = 1,
		})
		local magLabel = New("TextLabel", {
			Name = "Label",
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = "X",
			BackgroundTransparency = 1,
			Text = Tab.Title or "Tab",
			TextSize = 12,
			TextColor3 = Color3.new(1, 1, 1),
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			TextXAlignment = "Center",
			LayoutOrder = 2,
		})
		local magPad = New("UIPadding", {
			PaddingLeft = UDim.new(0, 13),
			PaddingRight = UDim.new(0, 13),
		})
		local magFrame = New("Frame", {
			Name = "MagTab_" .. tostring(Tab.Index),
			Size = UDim2.fromOffset(76, LENS_HEIGHT),
			Position = UDim2.new(0, 0, 0, CENTER_Y),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			LayoutOrder = Tab.Index,
			Parent = Lens.MagnifiedTabRow,
		}, {
			magPad,
			New("UIListLayout", {
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				HorizontalAlignment = "Center",
				SortOrder = "LayoutOrder",
				Padding = UDim.new(0, 6),
			}),
			magIcon,
			magMono,
			magLabel,
		})

		local entry = {
			Tab = Tab,
			Button = pillBtn,
			ButtonCorner = pillCorner,
			Scale = pillScale,
			Label = labelObj,
			Monogram = monogramObj,
			PillPadding = pillPadding,
			Icon = iconObj,
			MagClone = {
				Frame = magFrame,
				Label = magLabel,
				Monogram = magMono,
				Icon = magIcon,
				Pad = magPad,
			},
			Active = false,
		}
		Nav.TabPills[Tab.Index] = entry

		track(labelObj:GetPropertyChangedSignal("TextBounds"), updateResponsiveWidth)
		track(pillBtn.MouseEnter, function()
			if not isScrubbing then
				showSideTabTooltip(entry)
			end
			if not entry.Active and not entry._capturedByLens and not Tab.Locked and not isScrubbing then
				pillBtn.BackgroundColor3 = getHoverColor()
				Tween(pillBtn, 0.12, { BackgroundTransparency = 0.92 }):Play()
				if entry.Label then
					Tween(entry.Label, 0.12, { TextTransparency = 0.08 }):Play()
				end
				if entry.Monogram then
					Tween(entry.Monogram, 0.12, { TextTransparency = 0.08 }):Play()
				end
			end
		end)
		track(pillBtn.MouseLeave, function()
			if not isScrubbing then
				hideSideTabTooltip()
			end
			if not entry.Active and not entry._capturedByLens and not isScrubbing then
				Tween(pillBtn, 0.12, { BackgroundTransparency = 1 }):Play()
				local restT = isLightTheme() and 0.18 or 0.24
				if entry.Label then
					Tween(entry.Label, 0.12, { TextTransparency = restT }):Play()
				end
				if entry.Monogram then
					Tween(entry.Monogram, 0.12, { TextTransparency = restT }):Play()
				end
			end
		end)
		track(pillBtn.InputBegan, function(input)
			if Tab.Locked then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				isPointerDown = true
				pointerInput = input
				pointerStartScreenX = isVertical() and input.Position.Y or input.Position.X
				pointerStartTabIndex = Tab.Index
				isScrubbing = false
				scrubHoverTabIndex = Tab.Index
				-- Immediate tactile liquid swell on finger/mouse press!
				lensBulgeV = math.max(lensBulgeV, 9.5)
			end
		end)
		track(pillBtn.MouseButton1Click, function()
			if os.clock() < suppressClickUntil then
				return
			end
			if not Tab.Locked then
				if Nav.LibraryHidden and Window.SetLibraryHidden then
					Window:SetLibraryHidden(false)
				end
				Tab:Select()
			end
		end)

		local isSel = Window.TabModule and Window.TabModule.SelectedTab == Tab.Index
		updatePillVisual(entry, isSel)
		updateResponsiveWidth()
		if isSel then
			task.defer(function()
				if not Nav.Destroyed then
					targetLensToTab(Tab.Index, not lensInitialized)
				end
			end)
		end
	end

	function Nav:SetActiveTab(tabIndex)
		if Nav.Destroyed then
			return
		end
		if isScrubbing or isPointerDown then
			isScrubbing = false
			isPointerDown = false
			pointerInput = nil
			pointerStartTabIndex = nil
			scrubHoverTabIndex = nil
			lensBulgeTarget = 0
			TabScroll.ScrollingEnabled = true
			hideSideTabTooltip()
		end

		Nav.ActiveTabIndex = tabIndex
		local sTab = findSettingsTab()
		settingsActive = (sTab ~= nil and sTab.Index == tabIndex)
		if not settingsActive and tabIndex ~= nil and Nav.TabPills[tabIndex] then
			Nav.PreviousNonSettingsTab = tabIndex
		end

		for idx, entry in pairs(Nav.TabPills) do
			updatePillVisual(entry, idx == tabIndex)
		end

		syncTabCanvasWidth()
		targetLensToTab(tabIndex, not lensInitialized)

		local activeEntry = Nav.TabPills[tabIndex]
		if activeEntry and activeEntry._x ~= nil and activeEntry._w ~= nil then
			if isVertical() then
				local viewH = TabScroll.AbsoluteSize.Y > 0 and (TabScroll.AbsoluteSize.Y / getBarScale())
					or math.max(CenterIsland.Wrapper.Size.Y.Offset - 10, 138)
				local curY = TabScroll.CanvasPosition.Y
				local pillTop = activeEntry._x
				local pillBottom = activeEntry._x + activeEntry._w
				local nextY = curY
				if pillTop < curY + 4 then
					nextY = math.max(0, pillTop - 6)
				elseif pillBottom > curY + viewH - 4 then
					nextY = math.max(0, pillBottom - viewH + 6)
				end
				if math.abs(nextY - curY) > 2 then
					Tween(TabScroll, 0.24, { CanvasPosition = Vector2.new(0, nextY) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end
			else
				local viewW = TabScroll.AbsoluteSize.X > 0 and (TabScroll.AbsoluteSize.X / getBarScale())
					or math.max(CenterIsland.Wrapper.Size.X.Offset - 10, 174)
				local curX = TabScroll.CanvasPosition.X
				local pillLeft = activeEntry._x
				local pillRight = activeEntry._x + activeEntry._w
				local nextX = curX
				if pillLeft < curX + 4 then
					nextX = math.max(0, pillLeft - 6)
				elseif pillRight > curX + viewW - 4 then
					nextX = math.max(0, pillRight - viewW + 6)
				end
				if math.abs(nextX - curX) > 2 then
					Tween(TabScroll, 0.24, { CanvasPosition = Vector2.new(nextX, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end
			end
		end

		refreshUtilityVisuals()
		task.defer(updateRefractionNow)
	end

	function Nav:SyncActiveLens(instant)
		if Nav.Destroyed then
			return
		end
		cancelScrubState(false)
		updateResponsiveWidth()
		local targetIdx = Nav.ActiveTabIndex or (Window.TabModule and Window.TabModule.SelectedTab)
		if targetIdx then
			Nav.ActiveTabIndex = targetIdx
			targetLensToTab(targetIdx, instant ~= false)
		end
	end

	function Nav:SyncAllTabs()
		if Nav.Destroyed or not Window.TabModule or not Window.TabModule.Tabs then
			return
		end
		local ordered = {}
		for idx, tab in pairs(Window.TabModule.Tabs) do
			table.insert(ordered, { idx = idx, tab = tab })
		end
		table.sort(ordered, function(a, b)
			return a.idx < b.idx
		end)
		for _, item in ipairs(ordered) do
			Nav:AddTab(item.tab)
		end
		if Window.TabModule.SelectedTab then
			Nav:SetActiveTab(Window.TabModule.SelectedTab)
		end
		refreshUtilityVisuals()
		updateResponsiveWidth()
	end

	function Nav:SetLibraryHidden(hidden)
		local nextHidden = hidden and true or false
		if Nav.LibraryHidden ~= nextHidden then
			Nav.LibraryHidden = nextHidden
			swapHideLibIcon(nextHidden)
		end
		refreshUtilityVisuals()
		updateRefractionNow()
	end

	function Nav:SetAppIcon(newIcon)
		if AppIconObj then
			AppIconObj:Destroy()
		end
		if Hub.IconObj then
			Hub.IconObj:Destroy()
		end
		local resolved = (newIcon and newIcon ~= "" and newIcon) or resolveMacIcon("sfsymbols:appFill", "sparkles")
		appIconTintable = isTintableIcon(resolved, Window.IconThemed, nil)
		AppIconObj = createIconFrame(resolved, "NavBar_AppIcon", 17, "Icon", appIconTintable)
		AppIconObj.Parent = AppBtn
		Hub.IconObj = createIconFrame(resolved, "HubInfo_AppIcon", 19, "Icon", appIconTintable)
		Hub.IconObj.Parent = Hub.IconBadge
		local light = isLightTheme()
		setBtnBaseIconColor(AppIconObj, light, true, appIconTintable)
		setBtnBaseIconColor(Hub.IconObj, light, true, appIconTintable)
	end

	-- ========================================================================
	-- Zero-Idle-CPU 60 FPS Analytical Spring Loop (Bulge + Glide + Live UI Blur)
	-- ========================================================================
	local lastDrawX, lastDrawW, lastDrawH, lastDrawVert = nil, nil, nil, nil
	local lastDrawSettled = true
	local blurFrameCounter = 0
	local lastSceneSig = nil
	local lastLiveBlurRefresh = 0

	local function checkBackdropDirty()
		local winMain = Window and Window.UIElements and Window.UIElements.Main
		local wx, wy, ww, wh = 0, 0, 0, 0
		if winMain and winMain.Visible ~= false and not Window.Closed and not Nav.LibraryHidden then
			wx = math.floor(winMain.AbsolutePosition.X)
			wy = math.floor(winMain.AbsolutePosition.Y)
			ww = math.floor(winMain.AbsoluteSize.X)
			wh = math.floor(winMain.AbsoluteSize.Y)
		end
		local bx = math.floor(BarFrame.AbsolutePosition.X)
		local by = math.floor(BarFrame.AbsolutePosition.Y)
		local sibCount = 0
		local sibPosHash = 0
		if Window and Window.Parent then
			local children = Window.Parent:GetChildren()
			sibCount = #children
			for i = 1, math.min(sibCount, 16) do
				local ch = children[i]
				if ch ~= BarFrame and ch:IsA("GuiObject") and ch.Visible then
					sibPosHash = sibPosHash
						+ math.floor(ch.AbsolutePosition.X) * (i * 13 + 7)
						+ math.floor(ch.AbsolutePosition.Y) * (i * 29 + 11)
						+ math.floor(ch.AbsoluteSize.X) * 3
				end
			end
		end
		local scrollY = 0
		local selIdx = Window and Window.TabModule and Window.TabModule.SelectedTab
		local activeTab = selIdx and Window.TabModule.Tabs and Window.TabModule.Tabs[selIdx]
		if activeTab and activeTab.ContainerFrame and activeTab.ContainerFrame:IsA("ScrollingFrame") then
			scrollY = math.floor(activeTab.ContainerFrame.CanvasPosition.Y)
		end
		local sig = wx + wy * 4099 + ww * 131 + wh * 257 + bx * 17 + by * 31 + sibCount * 997 + scrollY * 65537 + sibPosHash * 53
		local now = os.clock()
		local sc = BlurEngine.CachedScene
		local anyOverlapping = sc and sc.Roots and #sc.Roots > 0
		if sig ~= lastSceneSig or (anyOverlapping and (now - lastLiveBlurRefresh) >= 0.18) then
			lastSceneSig = sig
			lastLiveBlurRefresh = now
			updateRefractionNow(true)
		end
	end

	local function applyExclusiveLensRim(prismT, bulgeAmt)
		if isWin11Style() then
			Lens.PrismaticStroke.Transparency = 1
			Lens.RimStroke.Enabled = true
			Lens.RimStroke.Transparency = liquidOilEnabled and (isLightTheme() and 0.32 or 0.44) or 0.90
			return
		end
		Lens.PrismaticStroke.Transparency = prismT
		if prismT < 0.96 then
			Lens.RimStroke.Enabled = false
			Lens.RimStroke.Transparency = 1
		else
			Lens.RimStroke.Enabled = true
			Lens.RimStroke.Transparency = isLightTheme() and 0.24 or math.clamp(0.34 - (bulgeAmt or 0) * 0.10, 0.20, 0.40)
		end
	end

	local oilPhaseDeg = 25

	track(RunService.RenderStepped, function(rawDt)
		if Nav.Destroyed or not BarFrame.Visible or Window.WorkspaceSuspended then
			return
		end
		if BlurEngine.WorkspaceBlurEnabled then
			BlurEngine:Step3D()
		end
		if isPointerDown and pointerInput then
			local st = pointerInput.UserInputState
			if st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel then
				finishPointerRelease(pointerInput, st == Enum.UserInputState.Cancel)
			end
		end

		-- Continuous smooth pearlescent Glass Oil wave for Windows 11 NewForm NavBar (runs even when lens is settled!)
		local oilDt = math.clamp(rawDt or (1 / 60), 0.001, 0.08)
		if isWin11Style() and liquidOilEnabled then
			oilPhaseDeg = (oilPhaseDeg + oilDt * 26) % 360
			local rad = math.rad(oilPhaseDeg)
			local driftX = math.sin(rad) * 0.16
			local driftY = math.cos(rad * 0.7) * 0.08
			for idx, isl in ipairs(Islands) do
				local ang = (oilPhaseDeg + (idx - 1) * 42) % 360
				if isl.OilSheenGrad then
					isl.OilSheenGrad.Rotation = ang
					isl.OilSheenGrad.Offset = Vector2.new(driftX, driftY)
				end
				if isl.RimGrad and isl.RimGrad.Enabled then
					isl.RimGrad.Rotation = (ang + 35) % 360
				end
			end
			if Lens.OilSheenGrad then
				Lens.OilSheenGrad.Rotation = (oilPhaseDeg + 20) % 360
				Lens.OilSheenGrad.Offset = Vector2.new(-driftX * 0.8, driftY)
			end
			if Lens.RimGradient and Lens.RimGradient.Enabled then
				Lens.RimGradient.Rotation = (oilPhaseDeg + 55) % 360
			end
		end

		blurFrameCounter = blurFrameCounter + 1
		if blurFrameCounter >= 2 then
			blurFrameCounter = 0
			checkBackdropDirty()
		end

		if not (liquidLensEnabled and lensVisibleTarget and Lens.Root.Visible) then
			return
		end

		local lensSettled = (not isScrubbing)
			and (math.abs(lensTargetX - lensX) < 0.30)
			and (math.abs(lensVX) < 1)
			and (math.abs(lensTargetW - lensW) < 0.30)
			and (math.abs(lensVW) < 1)
			and (math.abs(lensBulgeTarget - lensBulge) < 0.008)
			and (math.abs(lensBulgeV) < 0.05)
		if lensSettled then
			if not lastDrawSettled then
				lastDrawSettled = true
				lensX = lensTargetX
				lensW = lensTargetW
				lensVX = 0
				lensVW = 0
				lensBulge = 0
				lensBulgeV = 0
				lastDrawX, lastDrawW, lastDrawH, lastDrawVert = nil, nil, nil, nil
				applyLensGeometry(lensTargetX, lensTargetW, LENS_HEIGHT, 0)
				applyExclusiveLensRim(1, 0)
				if syncLensGlideOcclusion then
					syncLensGlideOcclusion(false)
				end
				local light = isLightTheme()
				BlurEngine:UpdateRegion(LensRefractor, light, BlurEngine:ScanScene(light, false), 0)
			end
			return
		end
		if lastDrawSettled then
			lastDrawSettled = false
			if syncLensGlideOcclusion then
				syncLensGlideOcclusion(true)
			end
		end

		local dt = math.clamp(rawDt or (1 / 60), 0.001, 0.08)
		local vert = isVertical()
		local minLensLen = vert and LENS_HEIGHT or 36

		if isScrubbing then
			local hoverEntry = scrubHoverTabIndex and Nav.TabPills[scrubHoverTabIndex] or nil
			local targetW = (hoverEntry and hoverEntry._w) or lensTargetW
			if not isFiniteNumber(lensW) then
				lensW = targetW
			end
			lensW = lensW + (targetW - lensW) * math.min(1, dt * 20)

			local canvasAxis = vert and TabCanvas.Size.Y.Offset or TabCanvas.Size.X.Offset
			local maxAxis = math.max(0, canvasAxis - lensW)
			local freeX = math.clamp(scrubPointerLocalX - scrubGrabOffsetX, 0, maxAxis)
			local magX = (hoverEntry and hoverEntry._x) and (freeX * 0.78 + hoverEntry._x * 0.22) or freeX

			local prevX = isFiniteNumber(lensX) and lensX or magX
			lensX = prevX + (magX - prevX) * math.min(1, dt * 28)
			lensVX = (lensX - prevX) / dt
			lensVW = 0
		else
			local activeEntry = Nav.ActiveTabIndex and Nav.TabPills[Nav.ActiveTabIndex] or nil
			if activeEntry then
				local tx, tw = measurePillGeometry(activeEntry)
				if tx and tw then
					lensTargetX = tx
					lensTargetW = tw
				end
			end

			lensX, lensVX = stepCriticallyDamped(lensX, lensVX, lensTargetX, 18.5, dt)
			lensW, lensVW = stepCriticallyDamped(lensW, lensVW, lensTargetW, 18.0, dt)
			lensW = math.max(minLensLen, lensW)

			if math.abs(lensTargetX - lensX) < 0.30 and math.abs(lensVX) < 1.5 then
				lensX = lensTargetX
				lensVX = 0
			end
			if math.abs(lensTargetW - lensW) < 0.30 and math.abs(lensVW) < 1.5 then
				lensW = lensTargetW
				lensVW = 0
			end
		end

		-- Organic liquid glass bulge spring (swells up to 52px unclipped during tab glide/scrub, settles to 34px)
		local speed = math.abs(lensVX)
		local velNorm = math.clamp(speed / 520, 0, 1)
		local dynamicBulgeGoal = math.max(lensBulgeTarget, velNorm * 0.85)
		lensBulge, lensBulgeV = stepLiquidSpring(lensBulge, lensBulgeV, dynamicBulgeGoal, 24.0, 0.82, dt)
		lensBulge = math.clamp(lensBulge, 0, 1.25)
		if dynamicBulgeGoal == 0 and lensBulge < 0.008 and math.abs(lensBulgeV) < 0.05 then
			lensBulge = 0
			lensBulgeV = 0
		end

		local win11 = isWin11Style()
		local extraW = win11 and 0 or (lensBulge * LENS_BULGE_EXTRA_W + velNorm * (vert and 4 or 6))
		local extraH = win11 and 0 or (lensBulge * LENS_BULGE_EXTRA_H)
		local drawW = math.max(minLensLen, lensW + extraW)
		local drawX = lensX - (extraW * 0.5)
		local drawH = LENS_HEIGHT + extraH

		local ix = math.floor(drawX * 2 + 0.5)
		local iw = math.floor(drawW * 2 + 0.5)
		local ih = math.floor(drawH * 2 + 0.5)
		if ix ~= lastDrawX or iw ~= lastDrawW or ih ~= lastDrawH or vert ~= lastDrawVert then
			lastDrawX, lastDrawW, lastDrawH, lastDrawVert = ix, iw, ih, vert
			applyLensGeometry(drawX, drawW, drawH, lensBulge)
			syncLensTextExclusivity()
			local light = isLightTheme()
			BlurEngine:UpdateRegion(LensRefractor, light, BlurEngine:ScanScene(light, false), lensBulge)
		end

		-- Specular Fresnel rim & prismatic dispersion response (strictly mutually exclusive: max 1 active stroke!)
		if not win11 then
			local tiltDeg = 124 + math.clamp(lensVX / 42, -16, 16)
			Lens.RimGradient.Rotation = tiltDeg
		end
		local prismT = math.clamp(1.0 - (lensBulge * 0.58 + velNorm * 0.25), 0.28, 1.0)
		applyExclusiveLensRim(prismT, lensBulge)
	end)

	-- ========================================================================
	-- Display Choreography (Show / Hide / 4-Edge Position)
	-- ========================================================================
	local animToken = 0
	local function syncWindowElevation(barShowing, animate)
		if not Window or not Window.UIElements or not Window.UIElements.Main then
			return
		end
		if Window.LayoutMode ~= "NewForm" or Window.Closed or Nav.LibraryHidden or Window.IsFullscreen then
			return
		end
		local curPos = Window.UIElements.Main.Position
		if curPos.Y.Offset ~= 0 then
			return
		end
		if math.abs(curPos.Y.Scale - 0.50) > 0.035 then
			return
		end
		local targetScaleY = 0.50
		if barShowing then
			if Nav.Position == "Bottom" then
				targetScaleY = 0.475
			elseif Nav.Position == "Top" then
				targetScaleY = 0.525
			end
		end
		if math.abs(curPos.Y.Scale - targetScaleY) > 0.002 then
			local target = UDim2.new(curPos.X.Scale, curPos.X.Offset, targetScaleY, 0)
			if animate then
				Tween(Window.UIElements.Main, 0.28, { Position = target }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			else
				Window.UIElements.Main.Position = target
			end
		end
		if Window.UpdateScreenAdapt then
			Window:UpdateScreenAdapt(not animate)
		end
	end

	local function setIslandsVisibility(visibleFlag, duration, style, dir)
		local targetShadowT = visibleFlag and (isLightTheme() and 0.78 or 0.54) or 1
		for _, isl in ipairs(Islands) do
			if duration and duration > 0 then
				Tween(isl.Shadow, duration, { ImageTransparency = targetShadowT }, style, dir):Play()
			else
				isl.Shadow.ImageTransparency = targetShadowT
			end
		end
	end

	local function applyDisplayState(animate)
		if Nav.Destroyed then
			return
		end
		animToken = animToken + 1
		local myToken = animToken

		local shouldRenderAnything = Nav.Enabled and Nav.WindowVisible
		local showBar = shouldRenderAnything and not Nav.UserHidden
		local showHandle = shouldRenderAnything and Nav.UserHidden
		local anchor, shownPos, hiddenPos = getEdgeAnchors(Nav.Position)
		BarFrame.AnchorPoint = anchor

		if not showBar then
			hideSideTabTooltip()
			clearAllRefractorPools()
			syncWorldGlassPart(false)
		end
		syncWindowElevation(showBar, animate)

		if not animate then
			BarFrame.Visible = showBar
			BarFrame.Position = showBar and shownPos or hiddenPos
			setIslandsVisibility(showBar, 0)
			BarScale.Scale = 1
			if showHandle then
				PullHandle:Show(false)
			else
				PullHandle:Hide(false)
			end
			if showBar then
				updateResponsiveWidth()
				refreshUtilityVisuals()
				syncWorldGlassPart(true)
			end
			return
		end

		if showBar then
			local delayBar = 0
			if PullHandle.Visible then
				delayBar = 0.06
				PullHandle:Hide(true)
			end
			local function revealBar()
				if animToken ~= myToken or Nav.Destroyed then
					return
				end
				updateResponsiveWidth()
				refreshUtilityVisuals()
				BarFrame.Visible = true
				BarFrame.AnchorPoint = anchor
				BarFrame.Position = hiddenPos
				BarScale.Scale = 1
				setIslandsVisibility(false, 0)

				Tween(BarFrame, 0.26, { Position = shownPos }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				setIslandsVisibility(true, 0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

				task.defer(function()
					if not Nav.Destroyed and Nav.ActiveTabIndex then
						syncTabCanvasWidth()
						targetLensToTab(Nav.ActiveTabIndex, true)
						syncLensTextExclusivity()
						updateRefractionNow()
						syncWorldGlassPart(true)
					end
				end)
			end
			if delayBar > 0 then
				task.delay(delayBar, revealBar)
			else
				revealBar()
			end
		elseif showHandle then
			local delayHandle = 0
			if BarFrame.Visible then
				delayHandle = 0.08
				BarScale.Scale = 1
				Tween(BarFrame, 0.20, { Position = hiddenPos }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
				setIslandsVisibility(false, 0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
				task.delay(0.21, function()
					if animToken == myToken then
						BarFrame.Visible = false
					end
				end)
			end
			local function revealHandle()
				if animToken ~= myToken or Nav.Destroyed then
					return
				end
				PullHandle:Show(true)
			end
			if delayHandle > 0 then
				task.delay(delayHandle, revealHandle)
			else
				revealHandle()
			end
		else
			if BarFrame.Visible then
				BarScale.Scale = 1
				Tween(BarFrame, 0.18, { Position = hiddenPos }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
				setIslandsVisibility(false, 0.15, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
				task.delay(0.19, function()
					if animToken == myToken then
						BarFrame.Visible = false
					end
				end)
			end
			if PullHandle.Visible then
				PullHandle:Hide(true)
			end
		end
	end

	function Nav:GetPosition()
		return Nav.Position
	end

	function Nav:SetPosition(pos, animate)
		if Nav.Destroyed then
			return Nav.Position
		end
		local nextPos = normalizeNavPosition(pos)
		local changed = (Nav.Position ~= nextPos)
		Nav.Position = nextPos
		if Window then
			Window.NavBarPosition = nextPos
		end
		if not changed then
			return nextPos
		end

		cancelScrubState(false)
		hideSideTabTooltip()
		setLeftExpanded(false, false)
		setRightExpanded(false, false)
		if Nav.HubInfoOpen then
			Nav:HideHubInfo(false)
		end

		lastDrawX, lastDrawW, lastDrawH, lastDrawVert = nil, nil, nil, nil
		TabScroll.CanvasPosition = Vector2.zero

		local anchor, shownPos, hiddenPos = getEdgeAnchors(nextPos)
		BarFrame.AnchorPoint = anchor
		rebuildPullHandle(nextPos)
		updateResponsiveWidth()

		if Nav.ActiveTabIndex and Nav.TabPills[Nav.ActiveTabIndex] then
			targetLensToTab(Nav.ActiveTabIndex, true)
		end

		local shouldRenderAnything = Nav.Enabled and Nav.WindowVisible
		local showBar = shouldRenderAnything and not Nav.UserHidden
		local showHandle = shouldRenderAnything and Nav.UserHidden

		syncWindowElevation(showBar, animate ~= false)

		if showBar then
			animToken = animToken + 1
			BarFrame.Visible = true
			BarScale.Scale = 1
			if PullHandle and PullHandle.Visible then
				PullHandle:Hide(false)
			end
			if animate ~= false then
				BarFrame.Position = hiddenPos
				setIslandsVisibility(false, 0)
				Tween(BarFrame, 0.24, { Position = shownPos }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				setIslandsVisibility(true, 0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			else
				BarFrame.Position = shownPos
				setIslandsVisibility(true, 0)
			end
			refreshUtilityVisuals()
			updateRefractionNow()
			syncWorldGlassPart(true)
		elseif showHandle then
			BarFrame.Position = hiddenPos
			BarFrame.Visible = false
			syncWorldGlassPart(false)
			if PullHandle then
				PullHandle:Show(animate ~= false)
			end
		else
			BarFrame.Position = hiddenPos
			BarFrame.Visible = false
			syncWorldGlassPart(false)
			if PullHandle and PullHandle.Visible then
				PullHandle:Hide(false)
			end
		end

		return nextPos
	end

	function Nav:Show(animate)
		Nav.UserHidden = false
		applyDisplayState(animate ~= false)
	end

	function Nav:Hide(animate)
		Nav.UserHidden = true
		hideSideTabTooltip()
		setLeftExpanded(false, false)
		setRightExpanded(false, false)
		if Nav.HubInfoOpen then
			Nav:HideHubInfo(animate ~= false)
		end
		applyDisplayState(animate ~= false)
	end

	function Nav:Toggle()
		if Nav.UserHidden then
			Nav:Show(true)
		else
			Nav:Hide(true)
		end
	end

	function Nav:SetEnabled(enabled, animate)
		Nav.Enabled = enabled and true or false
		if Nav.Enabled then
			Nav:SyncAllTabs()
			Nav:RefreshHubInfo()
		else
			hideSideTabTooltip()
			setLeftExpanded(false, false)
			setRightExpanded(false, false)
			if Nav.HubInfoOpen then
				Nav:HideHubInfo(false)
			end
		end
		applyDisplayState(animate ~= false)
	end

	function Nav:SetWindowVisible(visible, animate)
		Nav.WindowVisible = visible and true or false
		if not Nav.WindowVisible then
			hideSideTabTooltip()
			if Nav.HubInfoOpen then
				Nav:HideHubInfo(false)
			end
		end
		applyDisplayState(animate ~= false)
	end

	function Nav:RefreshUtilityState()
		refreshUtilityVisuals()
	end

	function Nav:SetLiquidOil(enabled)
		liquidOilEnabled = enabled and true or false
		Nav.LiquidOil = liquidOilEnabled
		applyLiquidTheme()
	end

	function Nav:SetOrbsExpanded(leftExp, rightExp, animate)
		if leftExp ~= nil then
			setLeftExpanded(leftExp, animate)
		end
		if rightExp ~= nil then
			setRightExpanded(rightExp, animate)
		end
	end

	function Nav:SetStyle(style, _animate)
		if Nav.Destroyed then
			return
		end
		local win11 = (style == "Windows11")
		Nav.Style = win11 and "Windows11" or "MacOS"

		local islandCorner = win11 and UDim.new(0, 10) or UDim.new(1, 0)
		local itemCorner = win11 and UDim.new(0, 6) or UDim.new(1, 0)

		for _, isl in ipairs(Islands) do
			if isl.Corners then
				for _, c in ipairs(isl.Corners) do
					c.CornerRadius = islandCorner
				end
			end
		end
		for _, c in ipairs(actionBtnCorners) do
			c.CornerRadius = itemCorner
		end
		if Lens.Corners then
			for _, c in ipairs(Lens.Corners) do
				c.CornerRadius = itemCorner
			end
		end
		for _, entry in pairs(Nav.TabPills) do
			if entry and entry.ButtonCorner then
				entry.ButtonCorner.CornerRadius = itemCorner
			end
		end
		local hubCorner = Hub.Card and Hub.Card:FindFirstChildOfClass("UICorner")
		if hubCorner then
			hubCorner.CornerRadius = UDim.new(0, win11 and 8 or 14)
		end
		local sideTipCorner = SideTip.Frame and SideTip.Frame:FindFirstChildOfClass("UICorner")
		if sideTipCorner then
			sideTipCorner.CornerRadius = itemCorner
		end

		applyLiquidTheme()
		Nav:RefreshHubInfo()
		syncTabCanvasWidth()
		if Nav.ActiveTabIndex and Nav.TabPills[Nav.ActiveTabIndex] then
			targetLensToTab(Nav.ActiveTabIndex, true)
		end
		syncLensTextExclusivity()
	end

	track(CloseBtn.MouseButton1Click, function()
		Nav:Hide(true)
	end)

	applyOrientationChrome()

	function Nav:Destroy()
		if Nav.Destroyed then
			return
		end
		Nav.Destroyed = true
		BlurEngine:Destroy()
		for _, c in ipairs(Connections) do
			pcall(function()
				c:Disconnect()
			end)
		end
		Connections = {}
		if BarFrame then
			BarFrame:Destroy()
		end
		if PullHandle then
			PullHandle:Destroy()
		end
		if Hub.Popover then
			Hub.Popover:Destroy()
		end
		if Hub.Shadow then
			Hub.Shadow:Destroy()
		end
	end

	return Nav
end

return NavBar
