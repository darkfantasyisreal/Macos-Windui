local Toggle = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))
local RunService = cloneref(game:GetService("RunService"))

local BASE_ASSET_URL = "https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/main/assets/"

-- 32-frame 4x-supersampled ray-traced curved refraction mask (512x704, 4x8 grid, 126x84 inner @ 1.500:1)
local REFRACT_SHEET = {
	Url = BASE_ASSET_URL .. "toggle_refract_sheet.png",
	CacheFile = "toggle_refract_sheet_v1.png",
	LocalFallback = "assets/toggle_refract_sheet.png",
	Cols = 4,
	Rows = 8,
	Total = 32,
	CellW = 128,
	CellH = 88,
	InnerW = 126,
	InnerH = 84,
}

-- Spotless 4x-retina crystal Fresnel glass capsule overlay (252x168 @ 1.500:1, 0% cloudy center)
local LENS_OVERLAY = {
	Url = BASE_ASSET_URL .. "toggle_glass_lens.png",
	CacheFile = "toggle_glass_lens_v1.png",
	LocalFallback = "assets/toggle_glass_lens.png",
}

-- Preserved for backward API compatibility (ToggleObj.GlassSpritesheet / ToggleObj:GetGlassFrame)
local GLASS_SPRITESHEET = {
	Id = REFRACT_SHEET.Url,
	MirroredId = REFRACT_SHEET.Url,
	Size = Vector2.new(REFRACT_SHEET.InnerW, REFRACT_SHEET.InnerH),
	Total = REFRACT_SHEET.Total,
	Cols = REFRACT_SHEET.Cols,
}

local GlobalToggleStyle = "LiquidGlass" -- "LiquidGlass" (macOS Tahoe 26) | "Classic" (macOS Sequoia)
local LiveToggles = {}

local OpticalAssets = {
	RefractId = nil,
	LensId = nil,
	Fetching = false,
}

local function normalizeStyle(style)
	if type(style) ~= "string" then
		return "LiquidGlass"
	end
	local l = string.lower((string.gsub(style, "[%s_%-]+", "")))
	if l == "classic" or l == "sequoia" or l == "standard" or l == "compact" then
		return "Classic"
	end
	return "LiquidGlass"
end

local function isLightTheme()
	if Creator.IsThemeDark then
		return not Creator.IsThemeDark(Creator.Theme)
	end
	local name = string.lower(tostring(Creator.Theme or ""))
	return string.find(name, "light", 1, true) ~= nil
end

local function fetchCustomAsset(url, cacheFile, localFallback)
	if not (getcustomasset and isfile) then
		return nil
	end
	local ok, res = pcall(function()
		if localFallback and isfile(localFallback) then
			return getcustomasset(localFallback)
		end
		local folder = "WindUI/assets"
		if makefolder then
			pcall(makefolder, "WindUI")
			pcall(makefolder, folder)
		end
		local filePath = folder .. "/" .. cacheFile
		if not isfile(filePath) and writefile then
			local body = nil
			if Creator.Request then
				local rOk, req = pcall(Creator.Request, {
					Url = url,
					Method = "GET",
					Headers = { ["User-Agent"] = "Roblox/WinInet" },
				})
				if rOk and type(req) == "table" and type(req.Body) == "string" and #req.Body > 64 then
					body = req.Body
				end
			end
			if (not body or #body <= 64) and game.HttpGet then
				local gOk, gRes = pcall(function()
					return game:HttpGet(url)
				end)
				if gOk and type(gRes) == "string" and #gRes > 64 then
					body = gRes
				end
			end
			if body and #body > 64 then
				writefile(filePath, body)
			end
		end
		if isfile(filePath) then
			return getcustomasset(filePath)
		end
		return nil
	end)
	if ok and type(res) == "string" and res ~= "" then
		return res
	end
	return nil
end

local function ensureOpticalAssets()
	if (OpticalAssets.RefractId and OpticalAssets.LensId) or OpticalAssets.Fetching then
		return
	end
	if not (getcustomasset and isfile) then
		return
	end
	OpticalAssets.Fetching = true
	task.spawn(function()
		local rId = OpticalAssets.RefractId or fetchCustomAsset(REFRACT_SHEET.Url, REFRACT_SHEET.CacheFile, REFRACT_SHEET.LocalFallback)
		local lId = OpticalAssets.LensId or fetchCustomAsset(LENS_OVERLAY.Url, LENS_OVERLAY.CacheFile, LENS_OVERLAY.LocalFallback)
		OpticalAssets.RefractId = rId
		OpticalAssets.LensId = lId
		OpticalAssets.Fetching = false
		if rId or lId then
			for i = #LiveToggles, 1, -1 do
				local entry = LiveToggles[i]
				if not entry or not entry.Root or not entry.Root.Parent then
					table.remove(LiveToggles, i)
				elseif entry.BindOpticalAssets then
					pcall(entry.BindOpticalAssets, rId, lId)
				end
			end
		end
	end)
end

local function getRefractRect(percent)
	local p = math.clamp(percent or 0, 0, 1)
	local frame = math.clamp(math.floor(p * (REFRACT_SHEET.Total - 1) + 0.5), 0, REFRACT_SHEET.Total - 1)
	local col = frame % REFRACT_SHEET.Cols
	local row = math.floor(frame / REFRACT_SHEET.Cols)
	return Vector2.new(col * REFRACT_SHEET.CellW + 1, row * REFRACT_SHEET.CellH + 1),
		Vector2.new(REFRACT_SHEET.InnerW, REFRACT_SHEET.InnerH)
end

function Toggle.GetGlobalStyle()
	return GlobalToggleStyle
end

function Toggle.SetGlobalStyle(style)
	local resolved = normalizeStyle(style)
	GlobalToggleStyle = resolved
	for i = #LiveToggles, 1, -1 do
		local entry = LiveToggles[i]
		if not entry or not entry.Root or not entry.Root.Parent then
			table.remove(LiveToggles, i)
		elseif entry.ApplyStyle then
			pcall(entry.ApplyStyle, resolved)
		end
	end
	return resolved
end

function Toggle.New(Value, Icon, IconSize, Parent, Callback, NewElement, Config)
	local ToggleObj = {
		GlassSpritesheet = GLASS_SPRITESHEET,
		Style = (Config and Config.Style and normalizeStyle(Config.Style)) or GlobalToggleStyle,
	}

	function ToggleObj:GetGlassFrame(T)
		local off, sz = getRefractRect(T)
		return OpticalAssets.RefractId or REFRACT_SHEET.Url, sz, off
	end

	local currentValue = Value and true or false
	local currentStyle = ToggleObj.Style

	-- Exact Apple macOS Tahoe 26 (48x24 with 28x20 porcelain capsule; pressed 30x20 @ 1.44x = 43.2x28.8 exact 1.500:1)
	-- vs Classic Sequoia (40x22 with 18x18 circle)
	local trackW, trackH, thumbW, thumbH, thumbInset, offX, onX
	local function computeMetrics(style)
		if style == "Classic" then
			trackW, trackH = 40, 22
			thumbW, thumbH = 18, 18
			thumbInset = 2
		else
			trackW, trackH = 48, 24
			thumbW, thumbH = 28, 20
			thumbInset = 2
		end
		offX = thumbInset
		onX = trackW - thumbW - thumbInset
	end
	computeMetrics(currentStyle)

	local IconToggleFrame = nil
	local IconData = Icon and Icon ~= "" and Creator.Icon(Icon) or nil
	if IconData then
		IconToggleFrame = New("ImageLabel", {
			Size = UDim2.fromOffset(12, 12),
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Image = IconData[1],
			ImageRectOffset = IconData[2].ImageRectPosition,
			ImageRectSize = IconData[2].ImageRectSize,
			ImageTransparency = currentValue and 0 or 1,
			ImageColor3 = Color3.fromHex("#111114"),
			ZIndex = 10,
		})
	end

	local ToggleContainer = New("Frame", {
		Name = "LiquidGlassToggle",
		Size = UDim2.fromOffset(trackW, trackH),
		BackgroundTransparency = 1,
		ClipsDescendants = false,
		Parent = Parent,
	})

	-- Clean pill-curved Track Rim (directly on ToggleFrame which has UICorner(1, 0)!)
	local TrackRimGradient = New("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(0, 0, 0)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(165, 170, 182)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.68),
			NumberSequenceKeypoint.new(0.5, 0.95),
			NumberSequenceKeypoint.new(1, 0.72),
		}),
	})

	local TrackRimStroke = New("UIStroke", {
		Name = "TrackRim",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.48,
	}, {
		TrackRimGradient,
	})

	-- Saturated Apple ON Track Layer
	local OnLayer = New("Frame", {
		Name = "Layer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = currentValue and 0 or 1,
		BorderSizePixel = 0,
		ThemeTag = {
			BackgroundColor3 = "Toggle",
		},
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(246, 255, 249)),
				ColorSequenceKeypoint.new(0.45, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(232, 240, 236)),
			}),
		}),
	})

	-- Clean pill-shaped grounded shadow
	local ThumbShadow = New("Frame", {
		Name = "ThumbShadow",
		Size = UDim2.new(1, 2, 1, 2),
		Position = UDim2.new(0.5, 0, 0.5, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	local ThumbScale = New("UIScale", { Scale = 1 })

	-- Fallback / subtle hover Fresnel rim (directly on GlassCapsule which has UICorner(1, 0)!)
	-- Stays completely invisible (1) during Liquid Glass mode once 4x-retina GlassLensImg is loaded!
	local OuterFresnelGrad = New("UIGradient", {
		Rotation = 124,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.48, Color3.fromHex("#B4BCCB")),
			ColorSequenceKeypoint.new(1.0, Color3.fromHex("#F5F7FC")),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.0),
			NumberSequenceKeypoint.new(0.48, 0.55),
			NumberSequenceKeypoint.new(1.0, 0.16),
		}),
	})

	local OuterFresnelRim = New("UIStroke", {
		Name = "OuterFresnelRim",
		Thickness = 1.15,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
	}, {
		OuterFresnelGrad,
	})

	-- Layer 1: Card backdrop mask inside inflated crystal lens (hides un-refracted track cleanly!)
	local LensBackdrop = New("Frame", {
		Name = "LensBackdrop",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ThemeTag = {
			BackgroundColor3 = "ElementBackground",
		},
		ZIndex = 4,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	-- Layer 2: Ray-traced 32-frame smoothly-curved OFF track refraction (tinted to exact OFF track gray)
	local initOff, initSz = getRefractRect(currentValue and 1 or 0)
	local RefractOffImg = New("ImageLabel", {
		Name = "RefractOffImg",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = OpticalAssets.RefractId or "",
		ImageRectOffset = initOff,
		ImageRectSize = initSz,
		ScaleType = Enum.ScaleType.Stretch,
		ImageColor3 = isLightTheme() and Color3.fromHex("#D0D2DA") or Color3.fromHex("#39393F"),
		ImageTransparency = 1,
		ZIndex = 5,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	-- Layer 3: Ray-traced 32-frame smoothly-curved ON track refraction (live theme Toggle color!)
	local RefractOnImg = New("ImageLabel", {
		Name = "RefractOnImg",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = OpticalAssets.RefractId or "",
		ImageRectOffset = initOff,
		ImageRectSize = initSz,
		ScaleType = Enum.ScaleType.Stretch,
		ThemeTag = {
			ImageColor3 = "Toggle",
		},
		ImageTransparency = 1,
		ZIndex = 6,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	-- Layer 4: Sculpted satin snow-white porcelain pill at rest -> dissolves 100% cleanly (1.0) in crystal lens mode!
	local PorcelainFill = New("Frame", {
		Name = "PorcelainFill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 7,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHex("#FFFFFF")),
				ColorSequenceKeypoint.new(0.76, Color3.fromHex("#F7F8FA")),
				ColorSequenceKeypoint.new(1, Color3.fromHex("#ECEEF4")),
			}),
		}),
	})

	-- Layer 5: Spotless 4x-retina crystal Fresnel glass lens overlay (0% cloudy center, jewel-thin specular rim!)
	local GlassLensImg = New("ImageLabel", {
		Name = "GlassLensImg",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = OpticalAssets.LensId or "",
		ScaleType = Enum.ScaleType.Stretch,
		ImageTransparency = 1,
		ZIndex = 8,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	-- GlassCapsule HAS UICorner(1,0) so EVERY child & stroke is 100% pill-curved!
	local GlassCapsule = New("Frame", {
		Name = "Bar",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		ThumbScale,
		OuterFresnelRim,
		LensBackdrop,
		RefractOffImg,
		RefractOnImg,
		PorcelainFill,
		GlassLensImg,
		IconToggleFrame,
	})

	local ThumbCarrier = New("Frame", {
		Name = "Frame",
		Size = UDim2.fromOffset(thumbW, thumbH),
		Position = UDim2.new(0, currentValue and onX or offX, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, {
		ThumbShadow,
		GlassCapsule,
	})

	local Hitbox = New("TextButton", {
		Name = "Hitbox",
		Size = UDim2.new(1, 6, 1, 12),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 12,
	})

	-- Subtle hollow circle indicator `○` on right side of OFF track (matches macOS/iOS 26 Tahoe reference)
	-- MUST include UICorner(1, 0) on parent alongside UIStroke!
	local OffRingStroke = New("UIStroke", {
		Name = "OffRingStroke",
		Thickness = 1.3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = isLightTheme() and Color3.fromHex("#555866") or Color3.new(1, 1, 1),
		Transparency = currentValue and 1 or (isLightTheme() and 0.56 or 0.46),
	})
	local OffIndicatorRing = New("Frame", {
		Name = "OffIndicatorRing",
		Size = UDim2.fromOffset(8, 8),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		OffRingStroke,
	})

	local ToggleFrame = New("Frame", {
		Name = "ToggleFrame",
		Size = UDim2.fromOffset(trackW, trackH),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BackgroundColor3 = isLightTheme() and Color3.fromHex("#D0D2DA") or Color3.fromHex("#39393F"),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		Parent = ToggleContainer,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		OffIndicatorRing,
		OnLayer,
		TrackRimStroke,
		ThumbCarrier,
		Hitbox,
	})

	local hasRefractTex = (OpticalAssets.RefractId ~= nil and OpticalAssets.RefractId ~= "")
	local hasLensTex = (OpticalAssets.LensId ~= nil and OpticalAssets.LensId ~= "")

	local function bindOpticalAssets(rId, lId)
		if rId and rId ~= "" then
			RefractOffImg.Image = rId
			RefractOnImg.Image = rId
			hasRefractTex = true
		end
		if lId and lId ~= "" then
			GlassLensImg.Image = lId
			hasLensTex = true
		end
	end

	local function applyRefractFrame(percent)
		local off, sz = getRefractRect(percent)
		RefractOffImg.ImageRectOffset = off
		RefractOffImg.ImageRectSize = sz
		RefractOnImg.ImageRectOffset = off
		RefractOnImg.ImageRectSize = sz
	end

	local function refreshTrackSurface()
		local light = isLightTheme()
		local offColor = light and Color3.fromHex("#D0D2DA") or Color3.fromHex("#39393F")
		ToggleFrame.BackgroundColor3 = offColor
		RefractOffImg.ImageColor3 = offColor
		TrackRimStroke.Transparency = light and 0.58 or 0.48
		ThumbShadow.BackgroundTransparency = light and 0.86 or 0.80
		OffRingStroke.Color = light and Color3.fromHex("#555866") or Color3.new(1, 1, 1)
		OffRingStroke.Transparency = currentValue and 1 or (light and 0.56 or 0.46)
	end
	refreshTrackSurface()

	local themeConn = nil
	if Creator.OnThemeChange then
		themeConn = Creator:OnThemeChange(refreshTrackSurface)
	end

	local morphToken = 0
	local isHovered = false
	local suppressTapPulse = false
	local tapAnimConn = nil

	local function stopTapAnim()
		if tapAnimConn then
			tapAnimConn:Disconnect()
			tapAnimConn = nil
		end
	end

	local function setLiquidGlassState(active, scaleTarget, dur, targetPercent)
		local d = dur or 0.16
		local light = isLightTheme()
		local p = (targetPercent ~= nil) and math.clamp(targetPercent, 0, 1) or (currentValue and 1 or 0)
		if currentStyle ~= "LiquidGlass" then
			Tween(PorcelainFill, d, { BackgroundTransparency = 0 }):Play()
			Tween(LensBackdrop, d, { BackgroundTransparency = 1 }):Play()
			Tween(RefractOffImg, d, { ImageTransparency = 1 }):Play()
			Tween(RefractOnImg, d, { ImageTransparency = 1 }):Play()
			Tween(GlassLensImg, d, { ImageTransparency = 1 }):Play()
			Tween(OuterFresnelRim, d, { Transparency = 1 }):Play()
			Tween(ThumbShadow, d, { BackgroundTransparency = light and 0.86 or 0.80 }):Play()
			Tween(ThumbScale, d, { Scale = active and 0.96 or 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			return
		end

		if active then
			-- Spotless Apple Tahoe 26 inflated crystal lens (1.44x -> 43.2x28.8 exact!)
			local sc = scaleTarget or 1.44
			Tween(ThumbScale, d, { Scale = sc }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if hasRefractTex then
				Tween(PorcelainFill, d * 0.72, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(LensBackdrop, d * 0.78, { BackgroundTransparency = 0.04 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(RefractOffImg, d * 0.85, { ImageTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(RefractOnImg, d * 0.85, { ImageTransparency = 1 - p }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			else
				-- Offline / Studio fallback: spotless clear crystal lens (zero fake skinny rectangles!)
				Tween(PorcelainFill, d * 0.78, { BackgroundTransparency = 0.94 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(LensBackdrop, d * 0.78, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			if hasLensTex then
				Tween(GlassLensImg, d * 0.8, { ImageTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(OuterFresnelRim, d * 0.6, { Transparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			else
				Tween(OuterFresnelRim, d, { Transparency = 0.12 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			Tween(ThumbShadow, d, {
				Size = UDim2.new(sc, 2, sc, 2),
				Position = UDim2.new(0.5, 0, 0.5, 2),
				BackgroundTransparency = light and 0.88 or 0.76,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if IconToggleFrame then
				Tween(IconToggleFrame, d, { ImageColor3 = Color3.new(1, 1, 1) }):Play()
			end
		else
			-- Re-solidify cleanly into razor-sharp satin snow-white Apple porcelain capsule
			Tween(ThumbScale, d + 0.04, { Scale = isHovered and 1.03 or 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
			Tween(PorcelainFill, d, { BackgroundTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(LensBackdrop, d * 0.85, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(RefractOffImg, d * 0.85, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(RefractOnImg, d * 0.85, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(GlassLensImg, d * 0.85, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(OuterFresnelRim, d, { Transparency = isHovered and 0.70 or 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(ThumbShadow, d, {
				Size = UDim2.new(1, 2, 1, 2),
				Position = UDim2.new(0.5, 0, 0.5, 1),
				BackgroundTransparency = light and 0.86 or 0.80,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if IconToggleFrame then
				Tween(IconToggleFrame, d, { ImageColor3 = Color3.fromHex("#111114") }):Play()
			end
		end
	end

	local function applyStyle(nextStyle)
		stopTapAnim()
		currentStyle = normalizeStyle(nextStyle)
		ToggleObj.Style = currentStyle
		computeMetrics(currentStyle)
		ToggleContainer.Size = UDim2.fromOffset(trackW, trackH)
		ToggleFrame.Size = UDim2.fromOffset(trackW, trackH)
		ThumbCarrier.Size = UDim2.fromOffset(thumbW, thumbH)
		ThumbCarrier.Position = UDim2.new(0, currentValue and onX or offX, 0.5, 0)
		setLiquidGlassState(false, 1, 0.14)
	end

	local liveEntry = {
		Root = ToggleContainer,
		ApplyStyle = applyStyle,
		BindOpticalAssets = bindOpticalAssets,
	}
	table.insert(LiveToggles, liveEntry)
	ensureOpticalAssets()

	local dragConnection = nil
	local endConnection = nil
	local isLocalDragging = false

	local function cleanupDrag()
		if dragConnection then
			dragConnection:Disconnect()
			dragConnection = nil
		end
		if endConnection then
			endConnection:Disconnect()
			endConnection = nil
		end
		if isLocalDragging then
			isLocalDragging = false
			if Config and Config.Window then
				Config.Window.IsToggleDragging = false
			end
			if Config and Config.WindUI then
				Config.WindUI.CurrentInput = nil
			end
		end
	end

	ToggleContainer.Destroying:Once(function()
		stopTapAnim()
		cleanupDrag()
		if themeConn then
			pcall(themeConn)
			themeConn = nil
		end
		for i = #LiveToggles, 1, -1 do
			if LiveToggles[i] == liveEntry then
				table.remove(LiveToggles, i)
				break
			end
		end
	end)

	-- Tactile macOS hover micro-lift
	Hitbox.MouseEnter:Connect(function()
		isHovered = true
		if not isLocalDragging and currentStyle == "LiquidGlass" then
			Tween(OuterFresnelRim, 0.14, { Transparency = 0.70 }):Play()
			Tween(ThumbScale, 0.16, { Scale = 1.03 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end)
	Hitbox.MouseLeave:Connect(function()
		isHovered = false
		if not isLocalDragging then
			Tween(OuterFresnelRim, 0.16, { Transparency = 1 }):Play()
			Tween(ThumbScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end)

	function ToggleObj:SetStyle(nextStyle)
		applyStyle(nextStyle)
	end

	function ToggleObj:Set(Toggled, isCallback, isInstant)
		stopTapAnim()
		local prevVal = currentValue
		currentValue = Toggled and true or false
		local targetX = currentValue and onX or offX
		local targetPct = currentValue and 1 or 0
		local prevPct = prevVal and 1 or 0

		if isInstant then
			morphToken = morphToken + 1
			ThumbCarrier.Size = UDim2.fromOffset(thumbW, thumbH)
			ThumbCarrier.Position = UDim2.new(0, targetX, 0.5, 0)
			OnLayer.BackgroundTransparency = currentValue and 0 or 1
			OffRingStroke.Transparency = currentValue and 1 or (isLightTheme() and 0.56 or 0.46)
			applyRefractFrame(targetPct)
			if IconToggleFrame then
				IconToggleFrame.ImageTransparency = currentValue and 0 or 1
				IconToggleFrame.ImageColor3 = Color3.fromHex("#111114")
			end
			PorcelainFill.BackgroundTransparency = 0
			LensBackdrop.BackgroundTransparency = 1
			RefractOffImg.ImageTransparency = 1
			RefractOnImg.ImageTransparency = 1
			GlassLensImg.ImageTransparency = 1
			OuterFresnelRim.Transparency = 1
			ThumbScale.Scale = 1
		else
			morphToken = morphToken + 1
			local myTok = morphToken
			local didChange = (prevVal ~= currentValue)

			Tween(OnLayer, 0.22, { BackgroundTransparency = currentValue and 0 or 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(OffRingStroke, 0.16, { Transparency = currentValue and 1 or (isLightTheme() and 0.56 or 0.46) }):Play()
			if IconToggleFrame then
				Tween(IconToggleFrame, 0.16, { ImageTransparency = currentValue and 0 or 1 }):Play()
			end

			if suppressTapPulse then
				-- Single clean spring settle directly from interactive drag release (zero double-pulse!)
				Tween(ThumbCarrier, 0.22, {
					Size = UDim2.fromOffset(thumbW, thumbH),
					Position = UDim2.new(0, targetX, 0.5, 0),
				}, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
				setLiquidGlassState(false, 1, 0.20, targetPct)
			elseif didChange and currentStyle == "LiquidGlass" then
				-- Silky 60 FPS Tahoe 26 tap-glide: inflates crystal lens & sweeps all 32 ray-traced curved frames mid-flight!
				local stretchW = thumbW + 2 -- 30x20 exact 1.500:1 aspect ratio
				local stretchX = currentValue and math.max(offX, targetX - 2) or offX
				applyRefractFrame(prevPct)
				setLiquidGlassState(true, 1.38, 0.11, prevPct)

				Tween(ThumbCarrier, 0.18, {
					Size = UDim2.fromOffset(stretchW, thumbH),
					Position = UDim2.new(0, stretchX, 0.5, 0),
				}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

				local elapsed = 0
				local flightDur = 0.19
				tapAnimConn = RunService.RenderStepped:Connect(function(dt)
					if morphToken ~= myTok or not ToggleContainer.Parent then
						stopTapAnim()
						return
					end
					elapsed = elapsed + math.min(dt or (1 / 60), 0.05)
					local a = math.clamp(elapsed / flightDur, 0, 1)
					local ease = 1 - (1 - a) * (1 - a) * (1 - a) -- Quint/Cubic Out
					local p = prevPct + (targetPct - prevPct) * ease
					applyRefractFrame(p)
					if hasRefractTex then
						RefractOnImg.ImageTransparency = 1 - p
					end
					if a >= 1 then
						stopTapAnim()
					end
				end)

				task.delay(0.18, function()
					if morphToken ~= myTok or not ToggleContainer.Parent then
						return
					end
					stopTapAnim()
					applyRefractFrame(targetPct)
					Tween(ThumbCarrier, 0.22, {
						Size = UDim2.fromOffset(thumbW, thumbH),
						Position = UDim2.new(0, targetX, 0.5, 0),
					}, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
					if not isLocalDragging then
						setLiquidGlassState(false, 1, 0.19, targetPct)
					end
				end)
			else
				if didChange then
					local stretchW = thumbW + 2
					local stretchX = currentValue and math.max(offX, targetX - 2) or offX
					Tween(ThumbCarrier, 0.12, {
						Size = UDim2.fromOffset(stretchW, thumbH),
						Position = UDim2.new(0, stretchX, 0.5, 0),
					}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
					task.delay(0.11, function()
						if morphToken ~= myTok or not ToggleContainer.Parent then
							return
						end
						Tween(ThumbCarrier, 0.18, {
							Size = UDim2.fromOffset(thumbW, thumbH),
							Position = UDim2.new(0, targetX, 0.5, 0),
						}, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
					end)
				else
					Tween(ThumbCarrier, 0.22, {
						Size = UDim2.fromOffset(thumbW, thumbH),
						Position = UDim2.new(0, targetX, 0.5, 0),
					}, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
					if not isLocalDragging then
						setLiquidGlassState(false, 1, 0.19, targetPct)
					end
				end
			end
		end

		isCallback = isCallback ~= false
		task.spawn(function()
			if Callback and isCallback then
				Creator.SafeCallback(Callback, currentValue)
			end
		end)
	end

	function ToggleObj:Animate(input, ExternalToggle)
		if not Config or not Config.Window or Config.Window.IsToggleDragging then
			return
		end
		stopTapAnim()
		Config.Window.IsToggleDragging = true
		isLocalDragging = true
		morphToken = morphToken + 1

		local startMouseX = input.Position.X
		local startFrameX = ThumbCarrier.Position.X.Offset
		local activeInput = input
		local isTouchDrag = input.UserInputType == Enum.UserInputType.Touch
		local hasDragged = false

		-- Enter interactive Apple Tahoe 26 Liquid Glass lens mode (30x20 @ 1.44x = 43.2x28.8 exact 1.500:1!)
		local initPct = currentValue and 1 or 0
		applyRefractFrame(initPct)
		setLiquidGlassState(true, 1.44, 0.16, initPct)
		if currentStyle == "LiquidGlass" then
			local pressW = thumbW + 2 -- 30x20 exact
			local pressX = currentValue and math.max(offX, onX - 2) or offX
			Tween(ThumbCarrier, 0.15, {
				Size = UDim2.fromOffset(pressW, thumbH),
				Position = UDim2.new(0, pressX, 0.5, 0),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end

		if dragConnection then
			dragConnection:Disconnect()
		end

		dragConnection = UserInputService.InputChanged:Connect(function(inputChanged)
			if not Config.Window.IsToggleDragging then
				return
			end
			if isTouchDrag then
				if inputChanged ~= activeInput then
					return
				end
			elseif inputChanged.UserInputType ~= Enum.UserInputType.MouseMovement then
				return
			end

			local deltaX = math.abs(inputChanged.Position.X - startMouseX)
			if not hasDragged and deltaX > 5 then
				hasDragged = true
			end

			local curW = (currentStyle == "LiquidGlass") and (thumbW + 2) or thumbW
			local maxDragX = math.max(offX, trackW - curW - thumbInset)
			local mouseDelta = inputChanged.Position.X - startMouseX
			local newX = math.clamp(startFrameX + mouseDelta, offX, maxDragX)
			local travelSpan = math.max(maxDragX - offX, 1)
			local Percent = math.clamp((newX - offX) / travelSpan, 0, 1)

			OnLayer.BackgroundTransparency = 1 - Percent
			if currentStyle == "LiquidGlass" then
				applyRefractFrame(Percent)
				if hasRefractTex then
					RefractOnImg.ImageTransparency = 1 - Percent
				end
			end
			if IconToggleFrame then
				IconToggleFrame.ImageTransparency = 1 - Percent
			end

			Tween(ThumbCarrier, 0.08, {
				Position = UDim2.new(0, newX, 0.5, 0),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end)

		if endConnection then
			endConnection:Disconnect()
		end

		endConnection = UserInputService.InputEnded:Connect(function(inputEnded)
			if not Config.Window.IsToggleDragging then
				return
			end
			if isTouchDrag then
				if inputEnded ~= activeInput then
					return
				end
			elseif inputEnded.UserInputType ~= Enum.UserInputType.MouseButton1 then
				return
			end

			cleanupDrag()

			if not hasDragged then
				ExternalToggle:Set(not ExternalToggle.Value, true, false)
			else
				local currentX = ThumbCarrier.Position.X.Offset
				local barCenter = currentX + ThumbCarrier.Size.X.Offset * 0.5
				local newValue = barCenter > trackW * 0.5
				suppressTapPulse = true
				ExternalToggle:Set(newValue, true, false)
				suppressTapPulse = false
			end
		end)
	end

	return ToggleContainer, ToggleObj
end

return Toggle
