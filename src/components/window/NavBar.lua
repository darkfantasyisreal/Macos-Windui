local NavBar = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local RunService = cloneref(game:GetService("RunService"))
local UserInputService = cloneref(game:GetService("UserInputService"))

local Creator = require("../../modules/Creator")
local EdgeHandle = require("../ui/EdgeHandle")
local New = Creator.New
local Tween = Creator.Tween

-- Exact 1024x1024 (4x16 = 64 frames, 256x64 cell with 1px bilinear-safe gutter -> 254x62 inner rect)
local DEFAULT_OIL_SHEET_URL =
	"https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/main/assets/nav_liquid_oil_sheet.png"
local DEFAULT_TAB_GLASS_SHEET_URL =
	"https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/main/assets/nav_tab_liquid_sheet.png"

local SHADOW_SLICE_ASSET = "rbxassetid://8992230677"
local SHADOW_SLICE_CENTER = Rect.new(99, 99, 99, 99)

local SHEET_COLS = 4
local SHEET_TOTAL = 64
local CELL_W = 256
local CELL_H = 64
local INNER_RECT_SIZE = Vector2.new(CELL_W - 2, CELL_H - 2)

local ISLAND_HEIGHT = 44
local LENS_HEIGHT = 34 -- 5px unclipped vertical margin top & bottom inside full 44px TabScroll!
local LEFT_ISLAND_W = 106
local RIGHT_ISLAND_W = 106
local ISLAND_GAP = 8
local SHADOW_MARGIN_X = 12
local SHADOW_MARGIN_Y = 12

local function getSharedNavAssetCache()
	local env = nil
	if typeof(getgenv) == "function" then
		local ok, g = pcall(getgenv)
		if ok and typeof(g) == "table" then
			env = g
		end
	end
	env = env or (typeof(shared) == "table" and shared) or (typeof(_G) == "table" and _G)
	if env then
		if typeof(env.__WindUI_NavAssetCache_v1) ~= "table" then
			env.__WindUI_NavAssetCache_v1 = { Assets = {}, Pending = {} }
		end
		return env.__WindUI_NavAssetCache_v1.Assets, env.__WindUI_NavAssetCache_v1.Pending
	end
	return {}, {}
end

local CachedAssetIds, PendingCallbacks = getSharedNavAssetCache()

local function getFrameRectOffset(frameIndex)
	local idx = math.floor(frameIndex) % SHEET_TOTAL
	if idx < 0 then
		idx = idx + SHEET_TOTAL
	end
	local col = idx % SHEET_COLS
	local row = math.floor(idx / SHEET_COLS)
	return Vector2.new(col * CELL_W + 1, row * CELL_H + 1)
end

local function loadRemoteSpritesheet(cacheKey, customAssetId, url, onReady)
	if type(customAssetId) == "string" and customAssetId ~= "" then
		onReady(customAssetId)
		return
	end
	if CachedAssetIds[cacheKey] then
		onReady(CachedAssetIds[cacheKey])
		return
	end
	if PendingCallbacks[cacheKey] then
		table.insert(PendingCallbacks[cacheKey], onReady)
		return
	end
	PendingCallbacks[cacheKey] = { onReady }

	local function resolveAll(assetId)
		local list = PendingCallbacks[cacheKey]
		PendingCallbacks[cacheKey] = nil
		if assetId and assetId ~= "" then
			CachedAssetIds[cacheKey] = assetId
			if list then
				for _, cb in ipairs(list) do
					pcall(cb, assetId)
				end
			end
		end
	end

	task.spawn(function()
		local ok, resolved = pcall(function()
			if typeof(getcustomasset) ~= "function" then
				return nil
			end
			local baseDir = "WindUI"
			local assetsDir = "WindUI/NavBarAssets"
			local filePath = assetsDir .. "/" .. cacheKey .. ".png"

			if isfolder and makefolder then
				if not isfolder(baseDir) then
					makefolder(baseDir)
				end
				if not isfolder(assetsDir) then
					makefolder(assetsDir)
				end
			end

			local needDownload = not (isfile and isfile(filePath))
			if not needDownload and readfile then
				local readOk, existing = pcall(readfile, filePath)
				if not readOk or type(existing) ~= "string" or #existing < 64 or string.sub(existing, 1, 4) ~= "\137PNG" then
					needDownload = true
				end
			end

			if needDownload and not RunService:IsStudio() and writefile and type(url) == "string" and url ~= "" then
				local body = nil
				if Creator.Request then
					local reqOk, req = pcall(Creator.Request, {
						Url = url,
						Method = "GET",
						Headers = {
							["User-Agent"] = "Roblox/WinInet",
						},
					})
					if reqOk and type(req) == "table" and type(req.Body) == "string" and #req.Body > 64 then
						body = req.Body
					end
				end
				if (not body or string.sub(body, 1, 4) ~= "\137PNG") and game.HttpGet then
					local getOk, res = pcall(function()
						return game:HttpGet(url)
					end)
					if getOk and type(res) == "string" and #res > 64 then
						body = res
					end
				end
				if body and string.sub(body, 1, 4) == "\137PNG" then
					writefile(filePath, body)
				else
					return nil
				end
			end

			if isfile and isfile(filePath) then
				return getcustomasset(filePath)
			end
			return nil
		end)
		resolveAll(ok and resolved or nil)
	end)
end

local CENTER_Y = math.floor(ISLAND_HEIGHT * 0.5)
local HUB_CARD_W = 216
local HUB_CARD_PAD = 10
local HUB_TAIL_H = 6
local HUB_HOLD_SECONDS = 0.26

local function normalizeNavPosition(pos)
	if type(pos) ~= "string" then
		return "Bottom"
	end
	local l = string.lower((string.gsub(pos, "%s+", "")))
	if l == "top" or l == "up" or l == "tren" then
		return "Top"
	elseif l == "left" or l == "trai" then
		return "Left"
	elseif l == "right" or l == "phai" then
		return "Right"
	end
	return "Bottom"
end

local function getEdgeAnchors(pos)
	if pos == "Top" then
		return Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 6), UDim2.new(0.5, 0, 0, -74), UDim2.new(0.5, 0, 0, -56)
	elseif pos == "Left" then
		return Vector2.new(0, 0.5), UDim2.new(0, 8, 0.5, 0), UDim2.new(0, -74, 0.5, 0), UDim2.new(0, -56, 0.5, 0)
	elseif pos == "Right" then
		return Vector2.new(1, 0.5), UDim2.new(1, -8, 0.5, 0), UDim2.new(1, 74, 0.5, 0), UDim2.new(1, 56, 0.5, 0)
	end
	return Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -10), UDim2.new(0.5, 0, 1, 74), UDim2.new(0.5, 0, 1, 56)
end

local function isTintableIcon(iconStr, iconThemed, customColor)
	if customColor then
		return false
	end
	if iconThemed then
		return true
	end
	if type(iconStr) ~= "string" or iconStr == "" then
		return true
	end
	local lower = string.lower(iconStr)
	if
		string.find(lower, "http", 1, true)
		or string.find(lower, "rbxassetid://", 1, true)
		or string.find(lower, "rbxasset://", 1, true)
	then
		return false
	end
	return true
end

local function randRange(lo, hi)
	return lo + math.random() * (hi - lo)
end

local function createOrganicMotion()
	return {
		phase = math.random() * SHEET_TOTAL,
		speed = randRange(-11, 11),
		targetSpeed = randRange(-12, 12),
		panX = randRange(-0.10, 0.10),
		panY = randRange(-0.11, 0.11),
		targetPanX = randRange(-0.11, 0.11),
		targetPanY = randRange(-0.12, 0.12),
		sheenOff = randRange(-0.45, 0.45),
		targetSheenOff = randRange(-0.45, 0.45),
		sheenRot = randRange(110, 152),
		targetSheenRot = randRange(110, 152),
		retargetTimer = randRange(0.4, 2.2),
		seedA = math.random() * 6.283185,
		seedB = math.random() * 6.283185,
	}
end

local function isFiniteNumber(v)
	return type(v) == "number" and v == v and math.abs(v) < 1e6
end

-- Exact analytical critically-damped spring: 100% unconditionally stable at ANY framerate (1 FPS..240 FPS!)
local function stepCriticallyDamped(x, v, target, omega, dt)
	if not isFiniteNumber(target) then
		return isFiniteNumber(x) and x or 0, 0
	end
	if not isFiniteNumber(x) then
		return target, 0
	end
	if not isFiniteNumber(v) then
		v = 0
	end
	local delta = x - target
	local expTerm = math.exp(-omega * dt)
	local temp = (v + omega * delta) * dt
	local nextV = (v - omega * temp) * expTerm
	local nextX = target + (delta + temp) * expTerm
	return nextX, nextV
end

local function resolveHubTagColor(col)
	if typeof(col) == "Color3" then
		return col
	elseif type(col) == "string" and string.sub(col, 1, 1) == "#" then
		local ok, parsed = pcall(Color3.fromHex, col)
		if ok then
			return parsed
		end
	end
	return nil
end

local function makeTabMonogram(title)
	local clean = string.gsub(tostring(title or "T"), "^%s*(.-)%s*$", "%1")
	if clean == "" then
		return "T"
	end
	local words = {}
	for w in string.gmatch(clean, "%S+") do
		table.insert(words, w)
		if #words >= 2 then
			break
		end
	end
	if #words >= 2 then
		return string.upper(string.sub(words[1], 1, 1) .. string.sub(words[2], 1, 1))
	end
	return string.upper(string.sub(clean, 1, math.min(2, #clean)))
end

local function buildActiveLensUI()
	local LensDropShadow = New("ImageLabel", {
		Name = "LiquidLensShadow",
		Size = UDim2.fromOffset(88, LENS_HEIGHT + 6),
		Position = UDim2.new(0, 0, 0, math.floor(ISLAND_HEIGHT * 0.5) + 1),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		Image = SHADOW_SLICE_ASSET,
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = SHADOW_SLICE_CENTER,
		Visible = false,
		ZIndex = 1,
	})

	-- Pure Monochrome Clear Apple iOS 26 Liquid Glass Active Pill (crisp native Frame — ZERO nested CanvasGroups!)
	local LensScale = New("UIScale", { Scale = 1 })

	local LensRimGradient = New("UIGradient", {
		Rotation = 124,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.50, Color3.fromHex("#B8B8B8")),
			ColorSequenceKeypoint.new(1.0, Color3.fromHex("#F2F2F2")),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.30),
			NumberSequenceKeypoint.new(0.50, 0.84),
			NumberSequenceKeypoint.new(1.0, 0.56),
		}),
	})

	local LensRimStroke = New("UIStroke", {
		Name = "LiquidLensStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.14,
	}, {
		LensRimGradient,
	})

	-- High-transparency pure white crystal glass gradient (0.74 - 0.86 transparency in Dark Mode!)
	local LensBaseGradient = New("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.55, Color3.fromHex("#EAEAEA")),
			ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.74),
			NumberSequenceKeypoint.new(0.52, 0.86),
			NumberSequenceKeypoint.new(1.0, 0.80),
		}),
	})

	local LensProceduralSweepGradient = New("UIGradient", {
		Rotation = -18,
		Offset = Vector2.new(-0.5, 0),
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.5, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 1),
			NumberSequenceKeypoint.new(0.35, 0.92),
			NumberSequenceKeypoint.new(0.50, 0.70),
			NumberSequenceKeypoint.new(0.65, 0.92),
			NumberSequenceKeypoint.new(1.0, 1),
		}),
	})

	local LensProceduralSweep = New("Frame", {
		Name = "LensProceduralSweep",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		LensProceduralSweepGradient,
	})

	local LensSpriteA = New("ImageLabel", {
		Name = "LiquidGlassSpriteA",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "",
		ImageRectSize = INNER_RECT_SIZE,
		ImageRectOffset = getFrameRectOffset(32),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		Visible = false,
		ZIndex = 3,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	local LensSpriteB = New("ImageLabel", {
		Name = "LiquidGlassSpriteB",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "",
		ImageRectSize = INNER_RECT_SIZE,
		ImageRectOffset = getFrameRectOffset(33),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		Visible = false,
		ZIndex = 4,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	local LensTopMeniscus = New("Frame", {
		Name = "TopMeniscus",
		Size = UDim2.new(1, -14, 0, 1),
		Position = UDim2.new(0.5, 0, 0, 1),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.34,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 1),
				NumberSequenceKeypoint.new(0.20, 0.24),
				NumberSequenceKeypoint.new(0.50, 0.0),
				NumberSequenceKeypoint.new(0.80, 0.24),
				NumberSequenceKeypoint.new(1.0, 1),
			}),
		}),
	})

	local ActiveGlassLens = New("Frame", {
		Name = "ActiveLiquidGlassLens",
		Size = UDim2.fromOffset(78, LENS_HEIGHT),
		Position = UDim2.new(0, 0, 0, math.floor(ISLAND_HEIGHT * 0.5)),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 2,
	}, {
		LensScale,
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		LensBaseGradient,
		LensRimStroke,
		LensProceduralSweep,
		LensSpriteA,
		LensSpriteB,
		LensTopMeniscus,
	})
	return {
		DropShadow = LensDropShadow,
		Scale = LensScale,
		RimGradient = LensRimGradient,
		RimStroke = LensRimStroke,
		BaseGradient = LensBaseGradient,
		ProceduralSweepGradient = LensProceduralSweepGradient,
		ProceduralSweep = LensProceduralSweep,
		SpriteA = LensSpriteA,
		SpriteB = LensSpriteB,
		TopMeniscus = LensTopMeniscus,
		Root = ActiveGlassLens,
	}
end

local function buildSideTabTooltip(BarFrame)
	local SideTooltipLabel = New("TextLabel", {
		Name = "Label",
		AutomaticSize = "X",
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 11,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextColor3 = Color3.fromHex("#F5F5F7"),
	})
	local SideTooltipStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.84,
	})
	local SideTabTooltip = New("Frame", {
		Name = "SideTabTooltip",
		AutomaticSize = "X",
		Size = UDim2.fromOffset(0, 24),
		BackgroundColor3 = Color3.fromHex("#1E1F24"),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 180,
		Parent = BarFrame,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 7) }),
		SideTooltipStroke,
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 9),
			PaddingRight = UDim.new(0, 9),
		}),
		SideTooltipLabel,
	})
	return {
		Label = SideTooltipLabel,
		Stroke = SideTooltipStroke,
		Frame = SideTabTooltip,
	}
end

local function buildHubInfoUI(BarFrame, Window, appIconName, createIconFrame)
	local HubInfoShadow = New("ImageLabel", {
		Name = "HubInfoShadow",
		Size = UDim2.fromOffset(HUB_CARD_W + 24, 120),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromOffset(-8, SHADOW_MARGIN_Y + 4),
		BackgroundTransparency = 1,
		Image = SHADOW_SLICE_ASSET,
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = SHADOW_SLICE_CENTER,
		Visible = false,
		ZIndex = 199,
		Parent = BarFrame,
	})

	local HubInfoScale = New("UIScale", { Scale = 0.92 })

	local HubInfoStroke = New("UIStroke", {
		Name = "HubInfoStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.78,
	})

	local HubInfoTailStroke = New("UIStroke", {
		Name = "HubInfoTailStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.78,
	})

	local HubInfoMeniscus = New("Frame", {
		Name = "TopMeniscus",
		Size = UDim2.new(1, -20, 0, 1),
		Position = UDim2.new(0.5, 0, 0, 1),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.56,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 1),
				NumberSequenceKeypoint.new(0.22, 0.28),
				NumberSequenceKeypoint.new(0.50, 0.0),
				NumberSequenceKeypoint.new(0.78, 0.28),
				NumberSequenceKeypoint.new(1.0, 1),
			}),
		}),
	})

	local HubInfoIconStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.86,
	})

	local HubInfoIconObj = createIconFrame(appIconName, "HubInfo_AppIcon", 15, "Icon")
	local HubInfoIconBadge = New("Frame", {
		Name = "IconBadge",
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.90,
		BorderSizePixel = 0,
		LayoutOrder = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 7) }),
		HubInfoIconStroke,
		HubInfoIconObj,
	})

	local HubInfoTitle = New("TextLabel", {
		Name = "HubTitle",
		Size = UDim2.new(1, -50, 0, 16),
		BackgroundTransparency = 1,
		Text = tostring(Window.Title or "UI Library"),
		TextSize = 13,
		TextColor3 = Color3.fromHex("#F5F5F7"),
		TextTransparency = 0.02,
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		LayoutOrder = 1,
	})

	local HubInfoVersionLabel = New("TextLabel", {
		Name = "VersionText",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = "X",
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 9,
		TextColor3 = Color3.fromHex("#EBEBEB"),
		TextTransparency = 0.16,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
	})

	local HubInfoVersionStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.86,
	})

	local HubInfoVersionPill = New("Frame", {
		Name = "VersionPill",
		Size = UDim2.new(0, 0, 0, 15),
		AutomaticSize = "X",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.90,
		BorderSizePixel = 0,
		Visible = false,
		LayoutOrder = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		HubInfoVersionStroke,
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 5),
			PaddingRight = UDim.new(0, 5),
		}),
		HubInfoVersionLabel,
	})

	local HubInfoAuthor = New("TextLabel", {
		Name = "HubAuthor",
		Size = UDim2.new(1, 0, 0, 13),
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 10,
		TextColor3 = Color3.fromHex("#AEAEB2"),
		TextTransparency = 0.16,
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
		LayoutOrder = 2,
	})

	local HubInfoHeader = New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 30),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 8),
		}),
		HubInfoIconBadge,
		New("Frame", {
			Name = "HeaderText",
			Size = UDim2.new(1, -36, 0, 30),
			BackgroundTransparency = 1,
			LayoutOrder = 2,
		}, {
			New("UIListLayout", {
				FillDirection = "Vertical",
				VerticalAlignment = "Center",
				HorizontalAlignment = "Left",
				SortOrder = "LayoutOrder",
				Padding = UDim.new(0, 1),
			}),
			New("Frame", {
				Name = "TitleRow",
				Size = UDim2.new(1, 0, 0, 16),
				BackgroundTransparency = 1,
				LayoutOrder = 1,
			}, {
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					HorizontalAlignment = "Left",
					SortOrder = "LayoutOrder",
					Padding = UDim.new(0, 5),
				}),
				HubInfoTitle,
				HubInfoVersionPill,
			}),
			HubInfoAuthor,
		}),
	})

	local HubInfoDiv1 = New("Frame", {
		Name = "Divider1",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.91,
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
		TextColor3 = Color3.fromHex("#D1D1D6"),
		TextTransparency = 0.14,
		TextXAlignment = "Left",
		TextWrapped = true,
		Visible = false,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
		LayoutOrder = 3,
	})

	local HubInfoTagsRow = New("Frame", {
		Name = "HubTagsRow",
		Size = UDim2.new(1, 0, 0, 17),
		BackgroundTransparency = 1,
		Visible = false,
		LayoutOrder = 4,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 4),
		}),
	})

	local HubInfoDiv2 = New("Frame", {
		Name = "Divider2",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.91,
		BorderSizePixel = 0,
		LayoutOrder = 5,
	})

	local HubInfoStatusText = New("TextLabel", {
		Name = "StatusText",
		Size = UDim2.new(1, -52, 1, 0),
		Position = UDim2.fromOffset(10, 0),
		BackgroundTransparency = 1,
		Text = "NewForm • MacOS",
		TextSize = 10,
		TextColor3 = Color3.fromHex("#98989D"),
		TextTransparency = 0.12,
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
	})

	local HubInfoBrandText = New("TextLabel", {
		Name = "BrandText",
		Size = UDim2.new(0, 38, 1, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BackgroundTransparency = 1,
		Text = "WindUI",
		TextSize = 10,
		TextColor3 = Color3.fromHex("#98989D"),
		TextTransparency = 0.30,
		TextXAlignment = "Right",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
	})

	local HubInfoFooter = New("Frame", {
		Name = "Footer",
		Size = UDim2.new(1, 0, 0, 13),
		BackgroundTransparency = 1,
		LayoutOrder = 6,
	}, {
		New("Frame", {
			Name = "StatusDot",
			Size = UDim2.fromOffset(5, 5),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 0, 0.5, 0),
			BackgroundColor3 = Color3.fromHex("#30D158"),
			BorderSizePixel = 0,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		}),
		HubInfoStatusText,
		HubInfoBrandText,
	})

	local HubInfoBodyLayout = New("UIListLayout", {
		FillDirection = "Vertical",
		HorizontalAlignment = "Left",
		SortOrder = "LayoutOrder",
		Padding = UDim.new(0, 6),
	})

	local HubInfoBody = New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		ZIndex = 3,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, HUB_CARD_PAD),
			PaddingBottom = UDim.new(0, HUB_CARD_PAD),
			PaddingLeft = UDim.new(0, HUB_CARD_PAD),
			PaddingRight = UDim.new(0, HUB_CARD_PAD),
		}),
		HubInfoBodyLayout,
		HubInfoHeader,
		HubInfoDiv1,
		HubInfoDesc,
		HubInfoTagsRow,
		HubInfoDiv2,
		HubInfoFooter,
	})

	local HubInfoCard = New("CanvasGroup", {
		Name = "HubInfoCard",
		Size = UDim2.fromOffset(HUB_CARD_W, 92),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Color3.fromHex("#16171C"),
		BackgroundTransparency = 0.05,
		GroupTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 11) }),
		HubInfoStroke,
		HubInfoMeniscus,
		HubInfoBody,
	})

	local HubInfoTailDiamond = New("Frame", {
		Name = "TailDiamond",
		Size = UDim2.fromOffset(9, 9),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(7, 0),
		Rotation = 45,
		BackgroundColor3 = Color3.fromHex("#16171C"),
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
		HubInfoTailStroke,
	})

	local HubInfoTailWrap = New("Frame", {
		Name = "BubbleTip",
		Size = UDim2.fromOffset(14, HUB_TAIL_H + 1),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromOffset(25, 91),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 4,
	}, {
		HubInfoTailDiamond,
	})

	local HubInfoTailBridge = New("Frame", {
		Name = "BubbleTipBridge",
		Size = UDim2.fromOffset(10, 2),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(25, 92),
		BackgroundColor3 = Color3.fromHex("#16171C"),
		BackgroundTransparency = 0.05,
		BorderSizePixel = 0,
		ZIndex = 5,
	})

	local HubInfoPopover = New("CanvasGroup", {
		Name = "HubInfoPopover",
		Size = UDim2.fromOffset(HUB_CARD_W, 92 + HUB_TAIL_H),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromOffset(6, SHADOW_MARGIN_Y - 3),
		BackgroundTransparency = 1,
		GroupTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		Visible = false,
		Active = true,
		ZIndex = 200,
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
		Header = HubInfoHeader,
		Div1 = HubInfoDiv1,
		Desc = HubInfoDesc,
		TagsRow = HubInfoTagsRow,
		Div2 = HubInfoDiv2,
		StatusText = HubInfoStatusText,
		BrandText = HubInfoBrandText,
		Footer = HubInfoFooter,
		BodyLayout = HubInfoBodyLayout,
		Body = HubInfoBody,
		Card = HubInfoCard,
		TailDiamond = HubInfoTailDiamond,
		TailWrap = HubInfoTailWrap,
		TailBridge = HubInfoTailBridge,
		Popover = HubInfoPopover,
	}
end

function NavBar.New(Window, WindUI, Config)
	Config = typeof(Config) == "table" and Config or {}

	local liquidOilEnabled = Config.LiquidOil ~= false
	local liquidLensEnabled = Config.LiquidGlassLens ~= false
	local oilIntensity = math.clamp(tonumber(Config.OilIntensity) or 1, 0, 1.4)
	-- Solid opaque macOS frosted-glass dock by default (0 = no see-through transparency; still configurable 0..0.85)
	local baseGlassTransparency = math.clamp(tonumber(Config.GlassTransparency) or 0, 0, 0.85)


	local initialPosition = normalizeNavPosition(
		Config.Position or Config.Edge or (Window and Window.NavBarPosition) or "Bottom"
	)

	local Nav = {
		Enabled = false,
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
		UIElements = {},
	}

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

	local function resolveMacDockBaseColor(light)
		local neutral = light and Color3.fromHex("#EAECF0") or Color3.fromHex("#1F2026")
		local themeBg = nil
		if Creator.GetThemeProperty and Creator.Theme then
			local wb = Creator.GetThemeProperty("WindowBackground", Creator.Theme)
			if typeof(wb) == "Color3" then
				themeBg = wb
			else
				local b = Creator.GetThemeProperty("Background", Creator.Theme)
				if typeof(b) == "Color3" then
					themeBg = b
				end
			end
		end
		if typeof(themeBg) == "Color3" then
			local blended = neutral:Lerp(themeBg, light and 0.18 or 0.30)
			if light then
				return Color3.new(
					math.clamp(blended.R, 0.86, 0.96),
					math.clamp(blended.G, 0.87, 0.96),
					math.clamp(blended.B, 0.89, 0.97)
				)
			else
				return Color3.new(
					math.clamp(blended.R, 0.09, 0.18),
					math.clamp(blended.G, 0.09, 0.18),
					math.clamp(blended.B, 0.11, 0.21)
				)
			end
		end
		return neutral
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

	local function makeRoundActionBtn(name, iconName, iconSize, widthPx, heightPx, order)
		local iconObj = createIconFrame(iconName, "NavBar_" .. name, iconSize, "Icon")
		local scaleObj = New("UIScale", { Scale = 1 })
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
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			btnStroke,
			iconObj,
		})

		track(btn.MouseButton1Down, function()
			Tween(scaleObj, 0.08, { Scale = 0.88 }):Play()
		end)
		track(btn.InputEnded, function()
			Tween(scaleObj, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		end)

		return btn, iconObj, scaleObj, btnStroke
	end


	-- Builder for an opaque macOS frosted-glass dock island (solid macOS surface + subtle glass refraction, zero see-through bleed)
	local Islands = {}
	local function makeGlassIsland(name, widthPx, layoutOrder, oilAlphaScale)
		local shadow = New("ImageLabel", {
			Name = name .. "Shadow",
			Size = UDim2.new(1, 22, 1, 22),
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

		-- Subtle diagonal specular macOS glass rim highlight
		local rimGrad = New("UIGradient", {
			Rotation = 132,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.48, Color3.fromHex("#8E929E")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#C8CCD6")),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.48),
				NumberSequenceKeypoint.new(0.48, 0.86),
				NumberSequenceKeypoint.new(1.0, 0.72),
			}),
		})

		local rimStroke = New("UIStroke", {
			Name = "OpticalRimStroke",
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = Color3.new(1, 1, 1),
			Transparency = 0.22,
		}, {
			rimGrad,
		})

		-- Vertical macOS frosted-glass satin depth sheen (sits directly over opaque macOS base!)
		local surfaceFrostGrad = New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.50, Color3.fromHex("#D4DAEA")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.915),
				NumberSequenceKeypoint.new(0.35, 0.96),
				NumberSequenceKeypoint.new(0.72, 0.99),
				NumberSequenceKeypoint.new(1.0, 0.965),
			}),
		})

		local surfaceFrost = New("Frame", {
			Name = "MacSurfaceFrost",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			ZIndex = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			surfaceFrostGrad,
		})

		-- Whisper-light wandering monochrome specular wash (subtle glass life on solid macOS base)
		local randomSheenGrad = New("UIGradient", {
			Rotation = 128,
			Offset = Vector2.new(0, 0),
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.5, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
			}),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 1.0),
				NumberSequenceKeypoint.new(0.32, 0.94),
				NumberSequenceKeypoint.new(0.50, 0.82),
				NumberSequenceKeypoint.new(0.68, 0.94),
				NumberSequenceKeypoint.new(1.0, 1.0),
			}),
		})

		local randomSheen = New("Frame", {
			Name = "RandomMonochromeSheen",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 2,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			randomSheenGrad,
		})

		-- Retained inactive for backward API compatibility (zero GPU draw calls!)
		local oilA = New("ImageLabel", {
			Name = "LiquidOilSpriteA",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = "",
			ImageRectSize = INNER_RECT_SIZE,
			ImageRectOffset = getFrameRectOffset(0),
			ImageTransparency = 1,
			ScaleType = Enum.ScaleType.Stretch,
			Visible = false,
			ZIndex = 3,
		})

		local oilB = New("ImageLabel", {
			Name = "LiquidOilSpriteB",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = "",
			ImageRectSize = INNER_RECT_SIZE,
			ImageRectOffset = getFrameRectOffset(1),
			ImageTransparency = 1,
			ScaleType = Enum.ScaleType.Stretch,
			Visible = false,
			ZIndex = 4,
		})

		-- Razor-clean 1px pure-white overhead glass meniscus catchlight
		local topMeniscus = New("Frame", {
			Name = "TopMeniscus",
			Size = UDim2.new(1, -24, 0, 1),
			Position = UDim2.new(0.5, 0, 0, 1),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.52,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 1),
					NumberSequenceKeypoint.new(0.18, 0.24),
					NumberSequenceKeypoint.new(0.50, 0.0),
					NumberSequenceKeypoint.new(0.82, 0.24),
					NumberSequenceKeypoint.new(1.0, 1),
				}),
			}),
		})

		-- Subtle 1px bottom bevel lip for authentic macOS capsule thickness
		local bottomLip = New("Frame", {
			Name = "BottomBevelLip",
			Size = UDim2.new(1, -24, 0, 1),
			Position = UDim2.new(0.5, 0, 1, -1),
			AnchorPoint = Vector2.new(0.5, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BackgroundTransparency = 0.78,
			BorderSizePixel = 0,
			ZIndex = 5,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 1),
					NumberSequenceKeypoint.new(0.20, 0.30),
					NumberSequenceKeypoint.new(0.50, 0.0),
					NumberSequenceKeypoint.new(0.80, 0.30),
					NumberSequenceKeypoint.new(1.0, 1),
				}),
			}),
		})

		-- ZERO CanvasGroup! Pure native Frame with UICorner(1,0) -> eliminates 3 GPU FBOs & fixes NavBar close lag!
		local shell = New("Frame", {
			Name = name,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("#18191E"),
			BackgroundTransparency = baseGlassTransparency,
			BorderSizePixel = 0,
			Active = true,
			ZIndex = 2,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			rimStroke,
			surfaceFrost,
			randomSheen,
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
			LayoutOrder = layoutOrder,
		}, {
			shadow,
			shell,
		})

		local island = {
			Wrapper = wrapper,
			Shadow = shadow,
			Shell = shell,
			RimStroke = rimStroke,
			RimGrad = rimGrad,
			SurfaceFrost = surfaceFrost,
			SurfaceFrostGrad = surfaceFrostGrad,
			RandomSheen = randomSheen,
			RandomSheenGrad = randomSheenGrad,
			OilA = oilA,
			OilB = oilB,
			TopMeniscus = topMeniscus,
			BottomLip = bottomLip,
			AlphaScale = oilAlphaScale,
			Motion = createOrganicMotion(),
		}
		table.insert(Islands, island)
		return island
	end

	-- 1. Left Detached Clear Glass Island: [ AppIcon  Settings  Keybind ]
	local appIconName = (Window.Icon and Window.Icon ~= "" and Window.Icon)
		or resolveMacIcon("sfsymbols:appFill", "folder")
	local settingsIconName = resolveMacIcon("sfsymbols:gearshapeFill", "settings")
	local keybindIconName = resolveMacIcon("sfsymbols:command", "keyboard")

	local AppBtn, AppIconObj, AppScaleObj, AppStroke = makeRoundActionBtn("AppIconBtn", appIconName, 17, 30, 30, 1)
	local SettingsBtn, SettingsIcon, _, SettingsStroke =
		makeRoundActionBtn("SettingsBtn", settingsIconName, 15, 30, 30, 2)
	local KeybindBtn, KeybindIcon, _, KeybindStroke =
		makeRoundActionBtn("KeybindBtn", keybindIconName, 14, 30, 30, 3)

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

	local LeftIsland = makeGlassIsland("UtilityCapsule", LEFT_ISLAND_W, 1, 0.72)
	local LeftPadding = New("UIPadding", {
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 4),
		PaddingTop = UDim.new(0, 0),
		PaddingBottom = UDim.new(0, 0),
	})
	local LeftLayout = New("UIListLayout", {
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		HorizontalAlignment = "Center",
		SortOrder = "LayoutOrder",
		Padding = UDim.new(0, 4),
	})
	New("Frame", {
		Name = "LeftContent",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = LeftIsland.Shell,
	}, {
		LeftPadding,
		LeftLayout,
		AppBtn,
		SettingsBtn,
		KeybindBtn,
	})
	local UtilityPill = LeftIsland.Shell

	-- 2. Center Hero Detached Clear Glass Island: Tab Dock + Unclipped 34px Crystal Liquid Glass Lens
	local CenterIsland = makeGlassIsland("TabRail", 260, 2, 1.0)
	local TabRail = CenterIsland.Shell
	local OilSpriteA = CenterIsland.OilA
	local OilSpriteB = CenterIsland.OilB

	local TabRailConstraint = New("UISizeConstraint", {
		MinSize = Vector2.new(170, ISLAND_HEIGHT),
		MaxSize = Vector2.new(400, ISLAND_HEIGHT),
	})
	TabRailConstraint.Parent = CenterIsland.Wrapper

	local TabButtonsRow = New("Frame", {
		Name = "TabButtonsRow",
		Size = UDim2.new(1, 0, 0, ISLAND_HEIGHT),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 5,
	})

	local Lens = buildActiveLensUI()

	local TabCanvas = New("Frame", {
		Name = "TabCanvas",
		Size = UDim2.new(0, 180, 0, ISLAND_HEIGHT),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
	}, {
		Lens.DropShadow,
		Lens.Root,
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
	}, {
		TabCanvas,
	})

	-- Primary-axis padding ONLY so TabScroll keeps full 44px cross-axis clearance for unclipped 34px ActiveGlassLens!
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
		ZIndex = 6,
		Parent = TabRail,
	}, {
		TabInsetPadding,
		TabScroll,
	})

	-- 3. Right Detached macOS Frosted-Glass Island: [ Search  HideLibrary  CloseNav ]
	local searchIconName = resolveMacIcon("sfsymbols:magnifyingglass", "search")
	local eyeSlashIconName = resolveMacIcon("sfsymbols:eyeSlash", "eye-off")
	local eyeOpenIconName = resolveMacIcon("sfsymbols:eye", "eye")
	local xmarkIconName = resolveMacIcon("sfsymbols:xmark", "x")

	local SearchBtn, SearchIcon, _, SearchStroke =
		makeRoundActionBtn("SearchBtn", searchIconName, 14, 30, 30, 1)
	local HideLibBtn, HideLibIcon, _, HideLibStroke =
		makeRoundActionBtn("HideLibraryBtn", eyeSlashIconName, 15, 30, 30, 2)
	local CloseBtn, CloseIcon = makeRoundActionBtn("CloseNavBtn", xmarkIconName, 13, 30, 30, 3)

	local RightIsland = makeGlassIsland("RightActions", RIGHT_ISLAND_W, 3, 0.72)
	local RightActions = RightIsland.Shell
	local RightPadding = New("UIPadding", {
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 4),
		PaddingTop = UDim.new(0, 0),
		PaddingBottom = UDim.new(0, 0),
	})
	local RightLayout = New("UIListLayout", {
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		HorizontalAlignment = "Center",
		SortOrder = "LayoutOrder",
		Padding = UDim.new(0, 4),
	})
	New("Frame", {
		Name = "RightContent",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Parent = RightActions,
	}, {
		RightPadding,
		RightLayout,
		SearchBtn,
		HideLibBtn,
		CloseBtn,
	})

	-- 4. Borderless Floating Dock Container (12px margin all around for unclipped soft shadows)
	local BarLayout = New("UIListLayout", {
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		HorizontalAlignment = "Center",
		SortOrder = "LayoutOrder",
		Padding = UDim.new(0, ISLAND_GAP),
	})
	local BarContent = New("Frame", {
		Name = "BarContent",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 2,
	}, {
		BarLayout,
		LeftIsland.Wrapper,
		CenterIsland.Wrapper,
		RightIsland.Wrapper,
	})

	local BarScale = New("UIScale", { Scale = 1 })

	local initAnchor, _, initHiddenPos = getEdgeAnchors(Nav.Position)
	local BarFrame = New("Frame", {
		Name = "MacNavBar",
		Size = UDim2.fromOffset(478, ISLAND_HEIGHT + SHADOW_MARGIN_Y * 2),
		AnchorPoint = initAnchor,
		Position = initHiddenPos,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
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
		SideTip.Frame.BackgroundColor3 = resolveMacDockBaseColor(light)
		SideTip.Stroke.Color = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		SideTip.Stroke.Transparency = light and 0.86 or 0.82
		SideTip.Label.TextColor3 = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F5F5F7")
		SideTip.Label.Text = title

		local scale = math.max(BarScale.Scale or 1, 0.1)
		local centerLocalY = SHADOW_MARGIN_Y + LEFT_ISLAND_W + ISLAND_GAP + 17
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

	-- Edge-Mounted Curved Pull Handle (tracks Nav.Position across Bottom / Top / Left / Right!)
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

	-- 5. Hold Hub Icon -> Compact Speech-Bubble Info Popover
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
		ActiveGlassLens = Lens.Root,
		LensDropShadow = Lens.DropShadow,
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

	-- Pure Native Apple Tahoe 26 Satin Crystal Glass (zero noisy oil spritesheets, zero CanvasGroup FBO lag)
	local oilSheetLoaded = false
	local lensSheetLoaded = false

	-- Pure Monochrome Clean Glass Theme System
	local appIconTintable = isTintableIcon(appIconName, Window.IconThemed, nil)

	local function setBtnBaseIconColor(iconObj, light, strong, tintable)
		if iconObj and iconObj:FindFirstChild("ImageLabel") then
			if tintable == false then
				iconObj.ImageLabel.ImageColor3 = Color3.new(1, 1, 1)
				iconObj.ImageLabel.ImageTransparency = 0
				return
			end
			if light then
				iconObj.ImageLabel.ImageColor3 = strong and Color3.fromHex("#111111") or Color3.fromHex("#2C2C2E")
				iconObj.ImageLabel.ImageTransparency = strong and 0.04 or 0.14
			else
				iconObj.ImageLabel.ImageColor3 = strong and Color3.fromHex("#FFFFFF") or Color3.fromHex("#EBEBEB")
				iconObj.ImageLabel.ImageTransparency = strong and 0.04 or 0.16
			end
		end
	end

	local refreshUtilityVisuals
	local updatePillVisual

	local function applyLiquidTheme()
		if Nav.Destroyed then
			return
		end
		local light = isLightTheme()
		local dockBg = resolveMacDockBaseColor(light)
		for _, isl in ipairs(Islands) do
			isl.Shell.BackgroundColor3 = dockBg
			isl.Shell.BackgroundTransparency = baseGlassTransparency
			if light then
				isl.Shadow.ImageTransparency = 0.78
				isl.SurfaceFrostGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
					ColorSequenceKeypoint.new(0.55, Color3.fromHex("#EDF0F6")),
					ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
				})
				isl.SurfaceFrostGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.42),
					NumberSequenceKeypoint.new(0.45, 0.88),
					NumberSequenceKeypoint.new(0.85, 0.94),
					NumberSequenceKeypoint.new(1.0, 0.76),
				})
				isl.TopMeniscus.BackgroundColor3 = Color3.new(1, 1, 1)
				isl.TopMeniscus.BackgroundTransparency = 0.18
				isl.BottomLip.BackgroundColor3 = Color3.new(0, 0, 0)
				isl.BottomLip.BackgroundTransparency = 0.90
				isl.RimStroke.Color = Color3.new(1, 1, 1)
				isl.RimStroke.Transparency = 0.20
				isl.RimGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
					ColorSequenceKeypoint.new(0.50, Color3.fromHex("#A8AFBC")),
					ColorSequenceKeypoint.new(1.0, Color3.fromHex("#D2D7E2")),
				})
				isl.RimGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.14),
					NumberSequenceKeypoint.new(0.50, 0.64),
					NumberSequenceKeypoint.new(1.0, 0.42),
				})
			else
				isl.Shadow.ImageTransparency = 0.56
				isl.SurfaceFrostGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
					ColorSequenceKeypoint.new(0.45, Color3.fromHex("#E6ECF8")),
					ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
				})
				-- Spotless minimal satin top catchlight; crystal-calm center
				isl.SurfaceFrostGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.92),
					NumberSequenceKeypoint.new(0.28, 0.985),
					NumberSequenceKeypoint.new(0.78, 1.0),
					NumberSequenceKeypoint.new(1.0, 0.975),
				})
				isl.TopMeniscus.BackgroundColor3 = Color3.new(1, 1, 1)
				isl.TopMeniscus.BackgroundTransparency = 0.50
				isl.BottomLip.BackgroundColor3 = Color3.new(0, 0, 0)
				isl.BottomLip.BackgroundTransparency = 0.78
				isl.RimStroke.Color = Color3.new(1, 1, 1)
				isl.RimStroke.Transparency = 0.16
				isl.RimGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
					ColorSequenceKeypoint.new(0.50, Color3.fromHex("#9DA3B2")),
					ColorSequenceKeypoint.new(1.0, Color3.fromHex("#DDE2EE")),
				})
				isl.RimGrad.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 0.36),
					NumberSequenceKeypoint.new(0.50, 0.84),
					NumberSequenceKeypoint.new(1.0, 0.62),
				})
			end
		end

		if light then
			-- Spotless elevated macOS porcelain pill over light dock
			Lens.Root.BackgroundTransparency = 0.02
			Lens.BaseGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.55, Color3.fromHex("#F8F9FC")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#FFFFFF")),
			})
			Lens.BaseGradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.02),
				NumberSequenceKeypoint.new(0.55, 0.06),
				NumberSequenceKeypoint.new(1.0, 0.04),
			})
			Lens.RimGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.50, Color3.fromHex("#B4BAC6")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#DADEE8")),
			})
			Lens.RimGradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.22),
				NumberSequenceKeypoint.new(0.50, 0.66),
				NumberSequenceKeypoint.new(1.0, 0.46),
			})
			Lens.TopMeniscus.BackgroundTransparency = 0.14
		else
			-- Spotless crystal Apple Tahoe 26 glass pill over deep satin dock
			Lens.Root.BackgroundTransparency = 0.04
			Lens.BaseGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.52, Color3.fromHex("#E8ECF6")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#F6F8FC")),
			})
			Lens.BaseGradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.82),
				NumberSequenceKeypoint.new(0.50, 0.89),
				NumberSequenceKeypoint.new(1.0, 0.85),
			})
			Lens.RimGradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.50, Color3.fromHex("#B2B8C6")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#EDF0F8")),
			})
			Lens.RimGradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.28),
				NumberSequenceKeypoint.new(0.50, 0.82),
				NumberSequenceKeypoint.new(1.0, 0.52),
			})
			Lens.TopMeniscus.BackgroundTransparency = 0.34
		end
		if Lens.Root.Visible then
			Lens.DropShadow.ImageTransparency = light and 0.82 or 0.72
		end

		setBtnBaseIconColor(AppIconObj, light, true, appIconTintable)
		setBtnBaseIconColor(Hub.IconObj, light, true, appIconTintable)
		setBtnBaseIconColor(CloseIcon, light, false, true)

		local cardBg = dockBg
		local cardBgT = baseGlassTransparency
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
		Hub.Meniscus.BackgroundTransparency = light and 0.16 or 0.56
		Hub.IconBadge.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		Hub.IconBadge.BackgroundTransparency = light and 0.94 or 0.90
		Hub.IconStroke.Color = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		Hub.IconStroke.Transparency = light and 0.90 or 0.86
		Hub.Title.TextColor3 = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F5F5F7")
		Hub.Author.TextColor3 = light and Color3.fromHex("#6E6E73") or Color3.fromHex("#AEAEB2")
		Hub.Desc.TextColor3 = light and Color3.fromHex("#3A3A3C") or Color3.fromHex("#D1D1D6")
		Hub.VersionPill.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		Hub.VersionPill.BackgroundTransparency = light and 0.93 or 0.90
		Hub.VersionStroke.Color = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		Hub.VersionLabel.TextColor3 = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#EBEBEB")
		Hub.Div1.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		Hub.Div2.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		Hub.StatusText.TextColor3 = light and Color3.fromHex("#6E6E73") or Color3.fromHex("#98989D")
		Hub.BrandText.TextColor3 = light and Color3.fromHex("#6E6E73") or Color3.fromHex("#98989D")
		if Nav.HubInfoOpen then
			Hub.Shadow.ImageTransparency = light and 0.78 or 0.62
		end

		if refreshUtilityVisuals then
			refreshUtilityVisuals()
		end
		if updatePillVisual then
			for idx, entry in pairs(Nav.TabPills) do
				updatePillVisual(entry, idx == Nav.ActiveTabIndex)
			end
		end
	end

	-- Local Bar Scale helper
	local function getBarScale()
		return math.max(BarScale.Scale or 1, 0.1)
	end

	-- Deterministic outer BarFrame & Island orientation sync (Bottom/Top horizontal vs Left/Right vertical)
	local function syncOuterBarWidth(railExtent)
		local visibleExtent = LEFT_ISLAND_W + ISLAND_GAP + railExtent + ISLAND_GAP + RIGHT_ISLAND_W
		if isVertical() then
			BarFrame.Size = UDim2.fromOffset(ISLAND_HEIGHT + SHADOW_MARGIN_X * 2, visibleExtent + SHADOW_MARGIN_Y * 2)
		else
			BarFrame.Size = UDim2.fromOffset(visibleExtent + SHADOW_MARGIN_X * 2, ISLAND_HEIGHT + SHADOW_MARGIN_Y * 2)
		end
	end


	local function applyOrientationChrome()
		local vert = isVertical()
		if vert then
			LeftIsland.Wrapper.Size = UDim2.fromOffset(ISLAND_HEIGHT, LEFT_ISLAND_W)
			RightIsland.Wrapper.Size = UDim2.fromOffset(ISLAND_HEIGHT, RIGHT_ISLAND_W)
			LeftLayout.FillDirection = Enum.FillDirection.Vertical
			RightLayout.FillDirection = Enum.FillDirection.Vertical
			BarLayout.FillDirection = Enum.FillDirection.Vertical
			LeftPadding.PaddingLeft = UDim.new(0, 0)
			LeftPadding.PaddingRight = UDim.new(0, 0)
			LeftPadding.PaddingTop = UDim.new(0, 4)
			LeftPadding.PaddingBottom = UDim.new(0, 4)
			RightPadding.PaddingLeft = UDim.new(0, 0)
			RightPadding.PaddingRight = UDim.new(0, 0)
			RightPadding.PaddingTop = UDim.new(0, 4)
			RightPadding.PaddingBottom = UDim.new(0, 4)
			TabInsetPadding.PaddingLeft = UDim.new(0, 0)
			TabInsetPadding.PaddingRight = UDim.new(0, 0)
			TabInsetPadding.PaddingTop = UDim.new(0, 5)
			TabInsetPadding.PaddingBottom = UDim.new(0, 5)
			TabScroll.ScrollingDirection = Enum.ScrollingDirection.Y
			for _, isl in ipairs(Islands) do
				isl.TopMeniscus.Size = UDim2.new(1, -18, 0, 1)
				isl.BottomLip.Size = UDim2.new(1, -18, 0, 1)
			end
		else
			LeftIsland.Wrapper.Size = UDim2.fromOffset(LEFT_ISLAND_W, ISLAND_HEIGHT)
			RightIsland.Wrapper.Size = UDim2.fromOffset(RIGHT_ISLAND_W, ISLAND_HEIGHT)
			LeftLayout.FillDirection = Enum.FillDirection.Horizontal
			RightLayout.FillDirection = Enum.FillDirection.Horizontal
			BarLayout.FillDirection = Enum.FillDirection.Horizontal
			LeftPadding.PaddingLeft = UDim.new(0, 4)
			LeftPadding.PaddingRight = UDim.new(0, 4)
			LeftPadding.PaddingTop = UDim.new(0, 0)
			LeftPadding.PaddingBottom = UDim.new(0, 0)
			RightPadding.PaddingLeft = UDim.new(0, 4)
			RightPadding.PaddingRight = UDim.new(0, 4)
			RightPadding.PaddingTop = UDim.new(0, 0)
			RightPadding.PaddingBottom = UDim.new(0, 0)
			TabInsetPadding.PaddingLeft = UDim.new(0, 5)
			TabInsetPadding.PaddingRight = UDim.new(0, 5)
			TabInsetPadding.PaddingTop = UDim.new(0, 0)
			TabInsetPadding.PaddingBottom = UDim.new(0, 0)
			TabScroll.ScrollingDirection = Enum.ScrollingDirection.X
			hideSideTabTooltip()
			for _, isl in ipairs(Islands) do
				isl.TopMeniscus.Size = UDim2.new(1, -26, 0, 1)
				isl.BottomLip.Size = UDim2.new(1, -26, 0, 1)
			end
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
				entry.Button.AnchorPoint = Vector2.new(0.5, 0)
				entry.Button.Size = UDim2.fromOffset(LENS_HEIGHT, tileLen)
				entry.Button.Position = UDim2.new(0, CENTER_Y, 0, cursor)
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
					entry.PillPadding.PaddingLeft = UDim.new(0, 12)
					entry.PillPadding.PaddingRight = UDim.new(0, 12)
				end
				if entry.Label and entry.Label.TextBounds and entry.Label.TextBounds.X > 0 then
					textW = math.ceil(entry.Label.TextBounds.X)
				else
					textW = math.ceil(#titleStr * 6.8)
				end
				local iconW = entry.Icon and 20 or 0
				local pillW = math.max(64, textW + iconW + 26)

				entry._x = cursor
				entry._w = pillW
				entry.Button.AnchorPoint = Vector2.new(0, 0.5)
				entry.Button.Size = UDim2.fromOffset(pillW, LENS_HEIGHT)
				entry.Button.Position = UDim2.new(0, cursor, 0, CENTER_Y)
				cursor = cursor + pillW + 2
			end
		end

		local totalContentExtent = math.max(cursor - 2, 0)
		if vert then
			local canvasH = math.max(totalContentExtent, CenterIsland.Wrapper.Size.Y.Offset - 10)
			TabCanvas.Size = UDim2.new(0, ISLAND_HEIGHT, 0, math.ceil(canvasH))
			TabButtonsRow.Size = UDim2.new(0, ISLAND_HEIGHT, 0, math.ceil(canvasH))
			TabScroll.CanvasSize = UDim2.new(0, ISLAND_HEIGHT, 0, math.ceil(totalContentExtent))
		else
			local canvasW = math.max(totalContentExtent, CenterIsland.Wrapper.Size.X.Offset - 10)
			TabCanvas.Size = UDim2.new(0, math.ceil(canvasW), 0, ISLAND_HEIGHT)
			TabButtonsRow.Size = UDim2.new(0, math.ceil(canvasW), 0, ISLAND_HEIGHT)
			TabScroll.CanvasSize = UDim2.new(0, math.ceil(totalContentExtent), 0, ISLAND_HEIGHT)
		end
		return totalContentExtent
	end

	-- 60 FPS Critically-Damped Zero-Snap-Back Glide Physics + Organic Liquid Glass State
	local lensX = 0
	local lensTargetX = 0
	local lensVX = 0
	local lensW = 78
	local lensTargetW = 78
	local lensVW = 0
	local lensInitialized = false
	local lensVisibleTarget = false

	local oilExcitation = 0
	local isBarHovered = false
	local lensSurgeProgress = 1
	local lensSurgeDir = 1
	local lensAmbientPhase = math.random() * 32
	local breathClock = math.random() * 100

	-- Conflict-Free Continuous iOS 26 Drag-to-Scrub State (ZERO jerk-back / ZERO snap-back!)
	local isPointerDown = false
	local pointerInput = nil
	local pointerStartScreenX = 0
	local pointerStartTabIndex = nil
	local isScrubbing = false
	local scrubGrabOffsetX = 0
	local scrubPointerLocalX = 0
	local scrubHoverTabIndex = nil
	local suppressClickUntil = 0


	local function exciteLiquid(amount)
		oilExcitation = math.clamp(math.max(oilExcitation, amount or 0.70), 0, 1)
	end

	local function measurePillGeometry(entry)
		if not entry or not entry.Button then
			return nil, nil
		end
		if entry._x == nil or entry._w == nil then
			syncTabCanvasWidth()
		end
		return entry._x, entry._w
	end

	local function applyLensGeometry(drawAxisPos, drawAxisLen, drawCrossLen)
		if isVertical() then
			local iy = math.floor(drawAxisPos + 0.5)
			local ih = math.max(32, math.floor(drawAxisLen + 0.5))
			local iw = math.max(30, math.floor(drawCrossLen + 0.5))
			Lens.Root.AnchorPoint = Vector2.new(0.5, 0)
			Lens.Root.Position = UDim2.new(0, CENTER_Y, 0, iy)
			Lens.Root.Size = UDim2.fromOffset(iw, ih)
			Lens.DropShadow.AnchorPoint = Vector2.new(0.5, 0)
			Lens.DropShadow.Position = UDim2.new(0, CENTER_Y, 0, math.floor(drawAxisPos - 3 + 0.5))
			Lens.DropShadow.Size = UDim2.fromOffset(math.floor(drawCrossLen + 6 + 0.5), math.floor(drawAxisLen + 8 + 0.5))
		else
			local ix = math.floor(drawAxisPos + 0.5)
			local iw = math.max(34, math.floor(drawAxisLen + 0.5))
			local ih = math.max(30, math.floor(drawCrossLen + 0.5))
			Lens.Root.AnchorPoint = Vector2.new(0, 0.5)
			Lens.Root.Position = UDim2.new(0, ix, 0, CENTER_Y)
			Lens.Root.Size = UDim2.fromOffset(iw, ih)
			Lens.DropShadow.AnchorPoint = Vector2.new(0, 0.5)
			Lens.DropShadow.Position = UDim2.new(0, math.floor(drawAxisPos - 4 + 0.5), 0, CENTER_Y + 1)
			Lens.DropShadow.Size = UDim2.fromOffset(math.floor(drawAxisLen + 8 + 0.5), math.floor(drawCrossLen + 6 + 0.5))
		end
	end

	local lensHideToken = 0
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
		local shadowTarget = isLightTheme() and 0.80 or 0.68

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
			lensInitialized = true
			applyLensGeometry(lensX, lensW, LENS_HEIGHT)
			Lens.DropShadow.ImageTransparency = shadowTarget
			Lens.Scale.Scale = 1
		else
			if not isFiniteNumber(lensVX) then
				lensVX = 0
			end
			if not isFiniteNumber(lensVW) then
				lensVW = 0
			end
			if math.abs(tx - prevX) > 2 then
				lensSurgeDir = tx >= prevX and 1 or -1
				lensSurgeProgress = 0
				exciteLiquid(0.90)
			else
				exciteLiquid(0.40)
			end
			Tween(Lens.DropShadow, 0.14, { ImageTransparency = shadowTarget }):Play()
			Tween(Lens.Scale, 0.16, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end

	-- Responsive Center Tab Dock extent (width in Bottom/Top, height in Left/Right)
	local function updateResponsiveWidth()
		if Nav.Destroyed then
			return
		end
		applyOrientationChrome()
		local cam = workspace.CurrentCamera
		local vpX = (cam and cam.ViewportSize and cam.ViewportSize.X > 0 and cam.ViewportSize.X) or 844
		local vpY = (cam and cam.ViewportSize and cam.ViewportSize.Y > 0 and cam.ViewportSize.Y) or 390

		if isVertical() then
			local maxRailH = math.clamp(math.floor(vpY - 264), 84, 260)
			local minRailH = math.min(84, maxRailH)
			TabRailConstraint.MinSize = Vector2.new(ISLAND_HEIGHT, minRailH)
			TabRailConstraint.MaxSize = Vector2.new(ISLAND_HEIGHT, maxRailH)

			local realContentH = syncTabCanvasWidth()
			local desiredH = math.clamp(realContentH + 10, minRailH, maxRailH)
			local finalRailH = math.floor(desiredH + 0.5)
			CenterIsland.Wrapper.Size = UDim2.fromOffset(ISLAND_HEIGHT, finalRailH)
			syncOuterBarWidth(finalRailH)
			syncTabCanvasWidth()
		else
			local maxRailW = math.clamp(math.floor(vpX - 264), 150, 410)
			local minRailW = math.min(172, maxRailW)
			TabRailConstraint.MinSize = Vector2.new(minRailW, ISLAND_HEIGHT)
			TabRailConstraint.MaxSize = Vector2.new(maxRailW, ISLAND_HEIGHT)

			local realContentW = syncTabCanvasWidth()
			local desiredW = math.clamp(realContentW + 10, minRailW, maxRailW)
			local finalRailW = math.floor(desiredW + 0.5)
			CenterIsland.Wrapper.Size = UDim2.fromOffset(finalRailW, ISLAND_HEIGHT)
			syncOuterBarWidth(finalRailW)
			syncTabCanvasWidth()
		end

		if Nav.ActiveTabIndex and Nav.TabPills[Nav.ActiveTabIndex] then
			targetLensToTab(Nav.ActiveTabIndex, not lensInitialized)
		end
	end

	for _, isl in ipairs(Islands) do
		track(isl.Shell.MouseEnter, function()
			isBarHovered = true
			exciteLiquid(0.50)
		end)
		track(isl.Shell.MouseLeave, function()
			isBarHovered = false
		end)
	end

	local function getHoverColor()
		return isLightTheme() and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
	end

	-- Press-and-Hold Hub Icon -> Floating macOS Info Popover Logic
	local hubInfoToken = 0

	local function syncHubInfoHeight()
		local measured = Hub.BodyLayout.AbsoluteContentSize.Y
		local targetH
		if measured and measured > 0 then
			local barScale = getBarScale()
			local popScale = math.max(Hub.Scale.Scale or 1, 0.5)
			targetH = math.ceil((measured / (barScale * popScale)) + HUB_CARD_PAD * 2)
		else
			-- Deterministic fallback height estimation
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
			local appCenterLocalX = SHADOW_MARGIN_X + 4 + 15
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

		local appCenterLocalX = SHADOW_MARGIN_X + 4 + 15
		local islandTopLocalY = SHADOW_MARGIN_Y

		if
			BarFrame.AbsoluteSize.X > 0
			and AppBtn.AbsoluteSize.X > 0
			and LeftIsland.Wrapper.AbsoluteSize.Y > 0
		then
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

		-- Bottom edge of HubInfoPopover includes the 6px downward pointer tip,
		-- so (islandTopLocalY - 3) leaves a crisp ~3px air gap straight above AppBtn.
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
			authorText = (welcomeCfg and welcomeCfg.Subtitle) or "WindUI • macOS Sequoia"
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

		-- Rebuild tag pills from Window._Tags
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
					New("UIPadding", {
						PaddingLeft = UDim.new(0, 6),
						PaddingRight = UDim.new(0, 6),
					}),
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
		local modeLabel = Window.LayoutMode == "NewForm" and "NewForm" or "Classic"
		Hub.StatusText.Text = string.format("%s • %s • %d tabs", modeLabel, tostring(themeName), tabCount)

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
			Hub.Popover.GroupTransparency = 0
			Hub.Scale.Scale = 1
			Hub.Shadow.Position = UDim2.fromOffset(shadowX, shadowY)
			Hub.Shadow.ImageTransparency = shadowTargetT
		else
			Hub.Popover.Position = UDim2.fromOffset(px, py + enterOffY)
			Hub.Popover.GroupTransparency = 1
			Hub.Scale.Scale = 0.90
			Hub.Shadow.Position = UDim2.fromOffset(shadowX, shadowY + enterOffY)
			Hub.Shadow.ImageTransparency = 1

			Tween(Hub.Popover, 0.22, {
				Position = UDim2.fromOffset(px, py),
				GroupTransparency = 0,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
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
			Hub.Popover.GroupTransparency = 1
			Hub.Scale.Scale = 0.92
			Hub.Shadow.Visible = false
			Hub.Shadow.ImageTransparency = 1
		else
			local curPos = Hub.Popover.Position
			Tween(Hub.Popover, 0.16, {
				Position = UDim2.fromOffset(curPos.X.Offset, curPos.Y.Offset + 6),
				GroupTransparency = 1,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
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
		exciteLiquid(0.35)
	end)
	track(AppBtn.MouseLeave, function()
		if not Nav.HubInfoOpen then
			Tween(AppBtn, 0.12, { BackgroundTransparency = 1 }):Play()
		end
	end)

	track(AppBtn.InputBegan, function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			appHoldActive = true
			appHoldInput = input
			appHoldStartPos = input.Position
			appHoldToken = appHoldToken + 1
			local myHoldTok = appHoldToken

			task.delay(HUB_HOLD_SECONDS, function()
				if appHoldToken == myHoldTok and appHoldActive and not Nav.Destroyed then
					appHoldActive = false
					suppressAppClickUntil = tick() + 0.30
					exciteLiquid(0.95)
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
		if
			input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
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

	-- Dismiss HubInfoCard cleanly on tap/click anywhere outside HubInfoCard & AppBtn
	track(UserInputService.InputBegan, function(input)
		if not Nav.HubInfoOpen or Nav.Destroyed then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		local pos = input.Position
		if pos and Hub.Card.AbsoluteSize.X > 0 and Hub.Card.AbsoluteSize.Y > 0 then
			local cp = Hub.Card.AbsolutePosition
			local cs = Hub.Card.AbsoluteSize
			local inCard = pos.X >= cp.X - 4 and pos.X <= cp.X + cs.X + 4 and pos.Y >= cp.Y - 4 and pos.Y <= cp.Y + cs.Y + 4
			local ap = AppBtn.AbsolutePosition
			local as = AppBtn.AbsoluteSize
			local inAppBtn = as.X > 0
				and pos.X >= ap.X - 4
				and pos.X <= ap.X + as.X + 4
				and pos.Y >= ap.Y - 4
				and pos.Y <= ap.Y + as.Y + 4
			if not inCard and not inAppBtn then
				Nav:HideHubInfo(true)
			end
		end
	end)

	track(AppBtn.MouseButton1Click, function()
		if tick() < suppressAppClickUntil then
			return
		end
		exciteLiquid(0.80)
		if Nav.HubInfoOpen then
			Nav:HideHubInfo(true)
			return
		end
		if Nav.LibraryHidden and Window.SetLibraryHidden then
			Window:SetLibraryHidden(false)
		elseif Window.SetToTheCenter then
			Window:SetToTheCenter()
		end
	end)

	-- Synchronized button states (pure monochrome B&W glass highlight)
	local settingsActive = false
	local keybindActive = false
	local searchActive = false

	local function setActionBtnActive(btn, iconObj, strokeObj, active)
		local light = isLightTheme()
		if active then
			btn.BackgroundColor3 = Color3.new(1, 1, 1)
			Tween(btn, 0.14, { BackgroundTransparency = light and 0.06 or 0.82 }):Play()
			if strokeObj then
				strokeObj.Color = light and Color3.fromHex("#A6ACB8") or Color3.new(1, 1, 1)
				Tween(strokeObj, 0.14, { Transparency = light and 0.48 or 0.68 }):Play()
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
					ImageColor3 = light and Color3.fromHex("#3A3A3F") or Color3.fromHex("#E4E6EC"),
					ImageTransparency = light and 0.12 or 0.16,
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
		local isKeybindOpen = Window.KeybindMenu
			and not Window.KeybindMenu.Destroyed
			and Window.KeybindMenu.Visible == true
		keybindActive = isSwitcherOpen or isKeybindOpen
		searchActive = Window.IsSearchOpen and Window:IsSearchOpen() == true or false

		local light = isLightTheme()
		if KeybindWsBadge and KeybindWsBadgeText then
			local wsCount = (Window.GetWorkspaceCount and Window:GetWorkspaceCount()) or 1
			KeybindWsBadge.Visible = wsCount >= 2
			if wsCount >= 2 then
				KeybindWsBadgeText.Text = wsCount > 99 and "99+" or tostring(wsCount)
				KeybindWsBadge.Size = UDim2.fromOffset(wsCount > 99 and 19 or (wsCount >= 10 and 16 or 12), 12)
				KeybindWsBadge.BackgroundColor3 = light and Color3.fromHex("#1C1C1E") or Color3.fromHex("#F2F2F7")
				KeybindWsBadgeText.TextColor3 = light and Color3.fromHex("#FFFFFF") or Color3.fromHex("#111114")
			end
		end

		if Nav.HubInfoOpen then
			AppBtn.BackgroundColor3 = Color3.new(1, 1, 1)
			Tween(AppBtn, 0.14, { BackgroundTransparency = light and 0.06 or 0.82 }):Play()
			if AppStroke then
				AppStroke.Color = light and Color3.fromHex("#A6ACB8") or Color3.new(1, 1, 1)
				Tween(AppStroke, 0.14, { Transparency = light and 0.48 or 0.68 }):Play()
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

	track(SettingsBtn.MouseEnter, function()
		if not settingsActive then
			SettingsBtn.BackgroundColor3 = getHoverColor()
			Tween(SettingsBtn, 0.12, { BackgroundTransparency = 0.88 }):Play()
		end
	end)
	track(SettingsBtn.MouseLeave, function()
		if not settingsActive then
			Tween(SettingsBtn, 0.12, { BackgroundTransparency = 1 }):Play()
		end
	end)

	track(KeybindBtn.MouseEnter, function()
		if not keybindActive then
			KeybindBtn.BackgroundColor3 = getHoverColor()
			Tween(KeybindBtn, 0.12, { BackgroundTransparency = 0.88 }):Play()
		end
	end)
	track(KeybindBtn.MouseLeave, function()
		if not keybindActive then
			Tween(KeybindBtn, 0.12, { BackgroundTransparency = 1 }):Play()
		end
	end)

	track(SearchBtn.MouseEnter, function()
		if not searchActive then
			SearchBtn.BackgroundColor3 = getHoverColor()
			Tween(SearchBtn, 0.12, { BackgroundTransparency = 0.88 }):Play()
		end
	end)
	track(SearchBtn.MouseLeave, function()
		if not searchActive then
			Tween(SearchBtn, 0.12, { BackgroundTransparency = 1 }):Play()
		end
	end)

	track(HideLibBtn.MouseEnter, function()
		if not Nav.LibraryHidden then
			HideLibBtn.BackgroundColor3 = getHoverColor()
			Tween(HideLibBtn, 0.12, { BackgroundTransparency = 0.88 }):Play()
		end
	end)
	track(HideLibBtn.MouseLeave, function()
		if not Nav.LibraryHidden then
			Tween(HideLibBtn, 0.12, { BackgroundTransparency = 1 }):Play()
		end
	end)

	track(CloseBtn.MouseEnter, function()
		CloseBtn.BackgroundColor3 = getHoverColor()
		Tween(CloseBtn, 0.12, { BackgroundTransparency = 0.88 }):Play()
	end)
	track(CloseBtn.MouseLeave, function()
		Tween(CloseBtn, 0.12, { BackgroundTransparency = 1 }):Play()
	end)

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
		exciteLiquid(0.75)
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
		exciteLiquid(0.70)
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
		exciteLiquid(0.70)
		if Window.ToggleKeybindMenu then
			Window:ToggleKeybindMenu()
			refreshUtilityVisuals()
		end
	end)

	track(SearchBtn.MouseButton1Click, function()
		exciteLiquid(0.70)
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
		exciteLiquid(0.70)
		if Window.ToggleLibraryHidden then
			Window:ToggleLibraryHidden()
		elseif Window.Toggle then
			Window:Toggle()
		end
	end)

	-- Pure Monochrome Typography & Icon Contrast (crisp white in Dark, crisp ink in Light)
	updatePillVisual = function(pillEntry, isActive)
		if not pillEntry or not pillEntry.Button then
			return
		end
		local light = isLightTheme()
		local tintIcon = isTintableIcon(pillEntry.Tab.Icon, pillEntry.Tab.IconThemed, pillEntry.Tab.IconColor)
		pillEntry.Active = isActive
		if isActive then
			if liquidLensEnabled then
				Tween(pillEntry.Button, 0.12, { BackgroundTransparency = 1 }):Play()
			else
				pillEntry.Button.BackgroundColor3 = Color3.new(1, 1, 1)
				Tween(pillEntry.Button, 0.12, { BackgroundTransparency = light and 0.28 or 0.78 }):Play()
			end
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
			if pillEntry.Label then
				pillEntry.Label.FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium)
				Tween(pillEntry.Label, 0.12, {
					TextColor3 = light and Color3.fromHex("#3A3A40") or Color3.fromHex("#D4D6DC"),
					TextTransparency = light and 0.20 or 0.24,
				}):Play()
			end
			if pillEntry.Monogram then
				pillEntry.Monogram.FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium)
				Tween(pillEntry.Monogram, 0.12, {
					TextColor3 = light and Color3.fromHex("#3A3A40") or Color3.fromHex("#D4D6DC"),
					TextTransparency = light and 0.20 or 0.24,
				}):Play()
			end
			if pillEntry.Icon and pillEntry.Icon:FindFirstChild("ImageLabel") then
				if tintIcon then
					Tween(pillEntry.Icon.ImageLabel, 0.12, {
						ImageColor3 = light and Color3.fromHex("#3A3A40") or Color3.fromHex("#CDD0D8"),
						ImageTransparency = light and 0.20 or 0.24,
					}):Play()
				else
					Tween(pillEntry.Icon.ImageLabel, 0.12, { ImageTransparency = 0.16 }):Play()
				end
			end
		end
	end

	-- Apply initial theme & subscribe to live theme switches (colon syntax!)
	applyLiquidTheme()
	if Creator.OnThemeChange then
		local disconnectTheme = Creator:OnThemeChange(applyLiquidTheme)
		if disconnectTheme then
			table.insert(Connections, { Disconnect = disconnectTheme })
		end
	end

	-- Convert primary screen coordinate (X in Bottom/Top, Y in Left/Right) to TabCanvas local axis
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
				or math.max(CenterIsland.Wrapper.Size.Y.Offset - 10, 84)
			return TabScroll.CanvasSize.Y.Offset > viewH + 4
		end
		local viewW = TabScroll.AbsoluteSize.X > 0 and (TabScroll.AbsoluteSize.X / scale)
			or math.max(CenterIsland.Wrapper.Size.X.Offset - 10, 150)
		return TabScroll.CanvasSize.X.Offset > viewW + 4
	end

	local function cancelScrubState(retargetActive)
		isPointerDown = false
		pointerInput = nil
		pointerStartTabIndex = nil
		isScrubbing = false
		scrubHoverTabIndex = nil
		TabScroll.ScrollingEnabled = true
		hideSideTabTooltip()
		if retargetActive and Nav.ActiveTabIndex and not Nav.Destroyed then
			targetLensToTab(Nav.ActiveTabIndex, false)
		end
	end

	function Nav:CancelScrub()
		cancelScrubState(false)
	end

	-- Smooth Continuous Drag-to-Scrub Tracker (locks TabScroll while scrubbing, NEVER jerks back or hijacks taps!)
	track(UserInputService.InputChanged, function(input)
		if not isPointerDown or Nav.Destroyed then
			return
		end
		if Window.WorkspaceSuspended or not BarFrame.Visible then
			cancelScrubState(false)
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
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
			-- Generous touch deadzone (12px on active tab, 18px on inactive tab) so normal finger taps NEVER get hijacked!
			local startedOnActive = (pointerStartTabIndex ~= nil and pointerStartTabIndex == Nav.ActiveTabIndex)
			local threshold = isTouchInput and (startedOnActive and 12 or 18) or (startedOnActive and 7 or 12)
			if dragDelta < threshold then
				return
			end
			-- If strip overflows and user started dragging on an INACTIVE tab, let TabScroll scroll naturally!
			if isTabStripOverflowing() and not startedOnActive then
				cancelScrubState(false)
				return
			end
			-- Enter continuous Liquid Glass Scrub mode and lock ScrollingFrame so they NEVER fight!
			isScrubbing = true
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

		-- Continuous finger tracking in TabCanvas local space
		local localAxis = screenAxisToCanvasAxis(screenAxis)
		scrubPointerLocalX = localAxis

		-- Auto-scroll gently if user drags near edges of overflowing dock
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
			local prevEntry = scrubHoverTabIndex and Nav.TabPills[scrubHoverTabIndex]
			if prevEntry and prevEntry._x and entry._x then
				lensSurgeDir = entry._x >= prevEntry._x and 1 or -1
				lensSurgeProgress = 0
			end
			scrubHoverTabIndex = idx
			lensTargetW = entry._w or lensTargetW
			for k, e in pairs(Nav.TabPills) do
				updatePillVisual(e, k == idx)
			end
			if vert then
				showSideTabTooltip(entry)
			end
		end
		exciteLiquid(0.85)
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
		TabScroll.ScrollingEnabled = true
		if wasScrubbing then
			hideSideTabTooltip()
		end

		if wasScrubbing and not isCancel and not Window.WorkspaceSuspended then
			-- Suppress any delayed MouseButton1Click on the original start tab so it NEVER snaps back!
			suppressClickUntil = os.clock() + 0.18

			local targetEntry = targetIdx and Nav.TabPills[targetIdx] or nil
			if targetEntry and not targetEntry.Tab.Locked then
				-- CRITICAL: Commit target BEFORE clearing isScrubbing so RenderStepped NEVER reads stale tab!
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


	function Nav:AddTab(Tab)
		if Nav.Destroyed or not Tab or not Tab.Index then
			return
		end
		if Nav.TabPills[Tab.Index] or Tab._IsSettingsTab or Tab._HideInNavBar then
			return
		end

		local iconObj = nil
		if Tab.Icon and Tab.Icon ~= "" then
			iconObj = Creator.Image(
				Tab.Icon,
				"NavTab_" .. tostring(Tab.Index),
				0,
				Window.Folder,
				"NavBarTab",
				Tab.IconColor and false or true,
				Tab.IconThemed,
				"TabIcon"
			)
			iconObj.Size = UDim2.fromOffset(14, 14)
			iconObj.LayoutOrder = 1
			if Tab.IconColor and iconObj:FindFirstChild("ImageLabel") then
				iconObj.ImageLabel.ImageColor3 = Tab.IconColor
			end
		end

		local monogramObj = New("TextLabel", {
			Name = "Monogram",
			Size = UDim2.fromOffset(22, 16),
			BackgroundTransparency = 1,
			Text = makeTabMonogram(Tab.Title),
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
			TextTransparency = 0.36,
			TextColor3 = Color3.fromHex("#E6E6E6"),
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			TextXAlignment = "Center",
			LayoutOrder = 2,
		})

		local pillPadding = New("UIPadding", {
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		})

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
			Parent = TabButtonsRow,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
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

		local entry = {
			Tab = Tab,
			Button = pillBtn,
			Label = labelObj,
			Monogram = monogramObj,
			PillPadding = pillPadding,
			Icon = iconObj,
			Active = false,
		}
		Nav.TabPills[Tab.Index] = entry

		track(labelObj:GetPropertyChangedSignal("TextBounds"), updateResponsiveWidth)
		track(pillBtn.MouseEnter, function()
			if not isScrubbing then
				showSideTabTooltip(entry)
			end
			if not entry.Active and not Tab.Locked and not isScrubbing then
				pillBtn.BackgroundColor3 = getHoverColor()
				Tween(pillBtn, 0.12, { BackgroundTransparency = 0.92 }):Play()
				if entry.Label then
					Tween(entry.Label, 0.12, { TextTransparency = 0.12 }):Play()
				end
				if entry.Monogram then
					Tween(entry.Monogram, 0.12, { TextTransparency = 0.12 }):Play()
				end
			end
		end)
		track(pillBtn.MouseLeave, function()
			if not isScrubbing then
				hideSideTabTooltip()
			end
			if not entry.Active and not isScrubbing then
				Tween(pillBtn, 0.12, { BackgroundTransparency = 1 }):Play()
				local restT = isLightTheme() and 0.20 or 0.24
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
			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				isPointerDown = true
				pointerInput = input
				pointerStartScreenX = isVertical() and input.Position.Y or input.Position.X
				pointerStartTabIndex = Tab.Index
				isScrubbing = false
				scrubHoverTabIndex = Tab.Index
			end
		end)
		track(pillBtn.MouseButton1Click, function()
			-- Ignore click if it just completed a drag-to-scrub gesture (prevents snap-back!)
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
		-- Always clear any stale drag/scrub latch when a tab is explicitly selected so the glass lens ALWAYS glides!
		if isScrubbing or isPointerDown then
			isScrubbing = false
			isPointerDown = false
			pointerInput = nil
			pointerStartTabIndex = nil
			scrubHoverTabIndex = nil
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
					or math.max(CenterIsland.Wrapper.Size.Y.Offset - 10, 84)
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
					Tween(
						TabScroll,
						0.24,
						{ CanvasPosition = Vector2.new(0, nextY) },
						Enum.EasingStyle.Quint,
						Enum.EasingDirection.Out
					):Play()
				end
			else
				local viewW = TabScroll.AbsoluteSize.X > 0 and (TabScroll.AbsoluteSize.X / getBarScale())
					or math.max(CenterIsland.Wrapper.Size.X.Offset - 10, 150)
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
					Tween(
						TabScroll,
						0.24,
						{ CanvasPosition = Vector2.new(nextX, 0) },
						Enum.EasingStyle.Quint,
						Enum.EasingDirection.Out
					):Play()
				end
			end
		end

		refreshUtilityVisuals()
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
	end

	function Nav:SetAppIcon(newIcon)
		if AppIconObj then
			AppIconObj:Destroy()
		end
		if Hub.IconObj then
			Hub.IconObj:Destroy()
		end
		local resolved = (newIcon and newIcon ~= "" and newIcon) or resolveMacIcon("sfsymbols:appFill", "folder")
		appIconTintable = isTintableIcon(resolved, Window.IconThemed, nil)
		AppIconObj = createIconFrame(resolved, "NavBar_AppIcon", 17, "Icon", appIconTintable)
		AppIconObj.Parent = AppBtn
		Hub.IconObj = createIconFrame(resolved, "HubInfo_AppIcon", 19, "Icon", appIconTintable)
		Hub.IconObj.Parent = Hub.IconBadge
		local light = isLightTheme()
		setBtnBaseIconColor(AppIconObj, light, true, appIconTintable)
		setBtnBaseIconColor(Hub.IconObj, light, true, appIconTintable)
	end

	-- Zero-Idle-CPU 60 FPS Analytical Spring Physics for ActiveGlassLens (0.0% CPU at rest!)
	local lastDrawX, lastDrawW, lastDrawH, lastDrawVert = nil, nil, nil, nil
	track(RunService.RenderStepped, function(rawDt)
		if Nav.Destroyed or not BarFrame.Visible or Window.WorkspaceSuspended then
			return
		end
		if isPointerDown and pointerInput then
			local st = pointerInput.UserInputState
			if st == Enum.UserInputState.End or st == Enum.UserInputState.Cancel then
				finishPointerRelease(pointerInput, st == Enum.UserInputState.Cancel)
			end
		end

		if not (liquidLensEnabled and lensVisibleTarget and Lens.Root.Visible) then
			return
		end

		local lensSettled = (not isScrubbing)
			and (math.abs(lensTargetX - lensX) < 0.35)
			and (math.abs(lensVX) < 1)
			and (math.abs(lensTargetW - lensW) < 0.35)
			and (math.abs(lensVW) < 1)
			and (math.abs(Lens.Scale.Scale - 1) < 0.004)
		if lensSettled then
			return
		end

		local dt = math.clamp(rawDt or (1 / 60), 0.001, 0.1)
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

			lensX, lensVX = stepCriticallyDamped(lensX, lensVX, lensTargetX, 18.0, dt)
			lensW, lensVW = stepCriticallyDamped(lensW, lensVW, lensTargetW, 17.5, dt)
			lensW = math.max(minLensLen, lensW)

			if math.abs(lensTargetX - lensX) < 0.35 and math.abs(lensVX) < 2 then
				lensX = lensTargetX
				lensVX = 0
			end
			if math.abs(lensTargetW - lensW) < 0.35 and math.abs(lensVW) < 2 then
				lensW = lensTargetW
				lensVW = 0
			end
		end

		local speed = math.abs(lensVX)
		local velNorm = math.clamp(speed / 650, 0, 1)
		local extraStretchW = velNorm * (vert and 4 or 6)
		local drawW = math.max(minLensLen, lensW + extraStretchW)
		local drawX = lensX - (extraStretchW * 0.5)
		local drawH = math.clamp(LENS_HEIGHT - velNorm * 1.8 + (isScrubbing and 1.0 or 0), LENS_HEIGHT - 2.2, LENS_HEIGHT + 1.2)

		local ix = math.floor(drawX + 0.5)
		local iw = math.floor(drawW + 0.5)
		local ih = math.floor(drawH + 0.5)
		if ix ~= lastDrawX or iw ~= lastDrawW or ih ~= lastDrawH or vert ~= lastDrawVert then
			lastDrawX, lastDrawW, lastDrawH, lastDrawVert = ix, iw, ih, vert
			applyLensGeometry(drawX, drawW, drawH)
		end

		local targetLift = isScrubbing and 1.04 or (1 + velNorm * 0.025)
		local nextScale = Lens.Scale.Scale + (targetLift - Lens.Scale.Scale) * math.min(1, dt * 18)
		if not isScrubbing and velNorm < 0.01 and math.abs(nextScale - 1) < 0.004 then
			nextScale = 1
		end
		Lens.Scale.Scale = nextScale

		local tiltDeg = 124 + math.clamp(lensVX / 50, -12, 12)
		Lens.RimGradient.Rotation = tiltDeg
		Lens.RimStroke.Transparency = math.clamp(0.18 - velNorm * 0.08 - (isScrubbing and 0.05 or 0), 0.06, 0.36)
	end)

	-- Synchronized 2-Phase Choreography: Bar <-> Edge Pull-Handle + Window Y relaxation across all 4 edges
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
		-- Only adjust when window is still in its automatic centered band (never fight manual user drag!)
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
	end

	-- Zero-CanvasGroup shadow sync (pure native Frame islands -> zero GPU FBO lag!)
	local function setIslandsVisibility(visibleFlag, duration, style, dir)
		local targetShadowT = visibleFlag and (isLightTheme() and 0.78 or 0.56) or 1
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
						targetLensToTab(Nav.ActiveTabIndex, not lensInitialized)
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
		elseif showHandle then
			BarFrame.Position = hiddenPos
			BarFrame.Visible = false
			if PullHandle then
				PullHandle:Show(animate ~= false)
			end
		else
			BarFrame.Position = hiddenPos
			BarFrame.Visible = false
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
	end

	track(CloseBtn.MouseButton1Click, function()
		Nav:Hide(true)
	end)

	-- Ensure initial orientation chrome matches Nav.Position immediately upon creation
	applyOrientationChrome()

	function Nav:Destroy()
		if Nav.Destroyed then
			return
		end
		Nav.Destroyed = true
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
