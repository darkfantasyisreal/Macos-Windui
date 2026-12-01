local FrostedGlass = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Lighting = nil
pcall(function()
	Lighting = cloneref(game:GetService("Lighting"))
end)

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local BASE_ASSET_URL = "https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/main/assets/"

local ASSET_VERSION = "v2"

-- Shared session cache across reloads (version-keyed so updated PNGs invalidate stale cache)
local function getGlobalCache()
	local ok, env = pcall(function()
		return getgenv and getgenv()
	end)
	if ok and type(env) == "table" then
		env.__WindUI_ProAssets_v2 = env.__WindUI_ProAssets_v2 or {}
		return env.__WindUI_ProAssets_v2
	end
	FrostedGlass._LocalCache = FrostedGlass._LocalCache or {}
	return FrostedGlass._LocalCache
end

local AssetCache = getGlobalCache()
local PendingCallbacks = {}

function FrostedGlass.IsLightTheme()
	if Creator.IsThemeDark then
		return not Creator.IsThemeDark(Creator.Theme)
	end
	return string.find(string.lower(tostring(Creator.Theme or "")), "light", 1, true) ~= nil
end

local function fetchAssetSync(name)
	if not (getcustomasset and isfile) then
		return nil
	end
	local ok, res = pcall(function()
		local localPath = "assets/" .. name .. ".png"
		if isfile(localPath) then
			return getcustomasset(localPath)
		end

		local folder = "WindUI/assets"
		if makefolder then
			pcall(makefolder, "WindUI")
			pcall(makefolder, folder)
		end

		local cachePath = folder .. "/" .. name .. "_" .. ASSET_VERSION .. ".png"
		if not isfile(cachePath) and writefile then
			local url = BASE_ASSET_URL .. name .. ".png"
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
				writefile(cachePath, body)
			end
		end

		if isfile(cachePath) then
			return getcustomasset(cachePath)
		end
		return nil
	end)
	return (ok and type(res) == "string" and res ~= "") and res or nil
end

function FrostedGlass.GetAsset(name, onReady)
	local cached = AssetCache[name]
	if type(cached) == "string" and cached ~= "" then
		if onReady then
			onReady(cached)
		end
		return cached
	end

	-- Fast synchronous hit if file already exists locally
	if getcustomasset and isfile then
		local fastHit = nil
		pcall(function()
			local lp = "assets/" .. name .. ".png"
			local cp = "WindUI/assets/" .. name .. "_" .. ASSET_VERSION .. ".png"
			if isfile(lp) then
				fastHit = getcustomasset(lp)
			elseif isfile(cp) then
				fastHit = getcustomasset(cp)
			end
		end)
		if type(fastHit) == "string" and fastHit ~= "" then
			AssetCache[name] = fastHit
			if onReady then
				onReady(fastHit)
			end
			return fastHit
		end
	end

	if onReady then
		PendingCallbacks[name] = PendingCallbacks[name] or {}
		table.insert(PendingCallbacks[name], onReady)
	end

	if AssetCache[name] == "__loading__" then
		return nil
	end
	AssetCache[name] = "__loading__"

	task.spawn(function()
		local assetId = fetchAssetSync(name)
		if type(assetId) == "string" and assetId ~= "" then
			AssetCache[name] = assetId
		else
			AssetCache[name] = nil
		end

		local list = PendingCallbacks[name]
		PendingCallbacks[name] = nil
		if list and assetId then
			for _, cb in ipairs(list) do
				pcall(cb, assetId)
			end
		end
	end)

	return nil
end

function FrostedGlass.PreloadColorAssets()
	FrostedGlass.GetAsset("colorwheel_ring")
	FrostedGlass.GetAsset("colortriangle_hue")
	FrostedGlass.GetAsset("colortriangle_shade")
	FrostedGlass.GetAsset("glass_condensation_frost")
	FrostedGlass.GetAsset("glass_condensation_sheen")
end

function FrostedGlass.PreloadGlassAssets()
	FrostedGlass.GetAsset("glass_condensation_frost")
	FrostedGlass.GetAsset("glass_condensation_sheen")
	FrostedGlass.GetAsset("navbar_glass_lens")
	FrostedGlass.GetAsset("glass_gaussian_soft")
	FrostedGlass.GetAsset("glass_gaussian_lens")
end

-- =========================================================================
-- DOUBLE-LINE OPTICAL BEVEL STROKE ("Stroke 2 Line" with crisp 1px gap)
--   Line 1: Outer crisp Fresnel rim on target frame
--   Line 2: 2px-inset inner optical hairline ring (1px visible gap between
--           outer and inner strokes). Parented to opts.InnerParent if provided
--           so it NEVER interferes with any UIListLayout!
-- =========================================================================
function FrostedGlass.ApplyDoubleStroke(frame, cornerRadius, opts)
	opts = opts or {}
	local isPill = (cornerRadius or 0) >= 90
	local radius = cornerRadius or 12
	local inset = opts.Inset or 2
	local outerRadius = isPill and UDim.new(0, 99) or UDim.new(0, radius)
	local innerRadius = isPill and UDim.new(0, 99) or UDim.new(0, math.max(2, radius - inset))
	local innerZ = opts.InnerZIndex or ((frame.ZIndex or 1) + 4)
	local innerParent = opts.InnerParent or frame

	local outerGrad = New("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.45, 0.24),
			NumberSequenceKeypoint.new(1, 0.48),
		}),
	})

	local outerStroke = New("UIStroke", {
		Name = "ProOuterStroke",
		Thickness = opts.OuterThickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = opts.StartHidden and 1 or 0.66,
		Parent = frame,
	}, {
		outerGrad,
	})

	local innerGrad = New("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.40, 0.36),
			NumberSequenceKeypoint.new(1, 0.20),
		}),
	})

	local innerStroke = New("UIStroke", {
		Name = "ProInnerStroke",
		Thickness = opts.InnerThickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = opts.StartHidden and 1 or 0.80,
	}, {
		innerGrad,
	})

	local innerCorner = New("UICorner", { CornerRadius = innerRadius })
	local innerRing = New("Frame", {
		Name = "ProInnerBevelRing",
		Size = UDim2.new(1, -(inset * 2), 1, -(inset * 2)),
		Position = UDim2.fromOffset(inset, inset),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = innerZ,
		Parent = innerParent,
	}, {
		innerCorner,
		innerStroke,
	})

	local ctrl = {
		OuterStroke = outerStroke,
		InnerRing = innerRing,
		InnerStroke = innerStroke,
		InnerCorner = innerCorner,
		Inset = inset,
		OuterRadius = outerRadius,
		_hoverBoost = 0,
		_hidden = opts.StartHidden == true,
	}

	function ctrl:SetCornerRadius(radiusPx)
		local r = radiusPx >= 90 and 99 or math.max(2, math.floor(radiusPx + 0.5) - inset)
		innerCorner.CornerRadius = UDim.new(0, r)
	end

	function ctrl:SetAlpha(alpha)
		local a = math.clamp(alpha or 0, 0, 1)
		ctrl._hidden = a <= 0.001
		local outT, inT = ctrl:GetTargetTransparencies(FrostedGlass.IsLightTheme())
		outerStroke.Transparency = 1 - (1 - outT) * a
		innerStroke.Transparency = 1 - (1 - inT) * a
	end

	function ctrl:GetTargetTransparencies(isLight)
		local boost = ctrl._hoverBoost
		if opts.Variant == "Pill" then
			if isLight then
				return math.clamp(0.70 - boost * 0.22, 0.34, 0.96), math.clamp(0.40 - boost * 0.16, 0.16, 0.96)
			else
				return math.clamp(0.62 - boost * 0.24, 0.24, 0.96), math.clamp(0.80 - boost * 0.18, 0.44, 0.96)
			end
		elseif opts.Variant == "Handle" then
			if isLight then
				return math.clamp(0.68 - boost * 0.20, 0.32, 0.96), math.clamp(0.42 - boost * 0.16, 0.18, 0.96)
			else
				return math.clamp(0.60 - boost * 0.24, 0.24, 0.96), math.clamp(0.78 - boost * 0.18, 0.42, 0.96)
			end
		else
			-- Popover / Dialog panel
			if isLight then
				return math.clamp(0.72 - boost * 0.14, 0.38, 0.96), math.clamp(0.36 - boost * 0.10, 0.18, 0.96)
			else
				return math.clamp(0.62 - boost * 0.16, 0.28, 0.96), math.clamp(0.80 - boost * 0.14, 0.46, 0.96)
			end
		end
	end

	function ctrl:ApplyTheme(animate)
		local isLight = FrostedGlass.IsLightTheme()
		if opts.Variant == "Pill" or opts.Variant == "Handle" then
			outerStroke.Color = isLight and Color3.fromHex("#1D1D1F") or Color3.fromHex("#DCE6F5")
			innerStroke.Color = isLight and Color3.fromHex("#FFFFFF") or Color3.fromHex("#A8C0E0")
		else
			outerStroke.Color = isLight and Color3.fromHex("#2C2C32") or Color3.fromHex("#D8E4F8")
			innerStroke.Color = isLight and Color3.fromHex("#FFFFFF") or Color3.fromHex("#ACC2E2")
		end

		if ctrl._hidden then
			return
		end
		local outT, inT = ctrl:GetTargetTransparencies(isLight)
		if animate then
			Tween(outerStroke, 0.14, { Transparency = outT }):Play()
			Tween(innerStroke, 0.14, { Transparency = inT }):Play()
		else
			outerStroke.Transparency = outT
			innerStroke.Transparency = inT
		end
	end

	function ctrl:SetHover(boost, duration)
		ctrl._hoverBoost = boost or 0
		if ctrl._hidden then
			return
		end
		local outT, inT = ctrl:GetTargetTransparencies(FrostedGlass.IsLightTheme())
		local dur = duration or 0.12
		Tween(outerStroke, dur, { Transparency = outT }):Play()
		Tween(innerStroke, dur, { Transparency = inT }):Play()
	end

	function ctrl:SetVisibleState(visible, duration)
		ctrl._hidden = not visible
		local dur = duration or 0.14
		if visible then
			local outT, inT = ctrl:GetTargetTransparencies(FrostedGlass.IsLightTheme())
			if dur > 0 then
				Tween(outerStroke, dur, { Transparency = outT }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				Tween(innerStroke, dur, { Transparency = inT }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
			else
				outerStroke.Transparency = outT
				innerStroke.Transparency = inT
			end
		else
			if dur > 0 then
				Tween(outerStroke, dur, { Transparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				Tween(innerStroke, dur, { Transparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
			else
				outerStroke.Transparency = 1
				innerStroke.Transparency = 1
			end
		end
	end

	ctrl:ApplyTheme(false)
	return ctrl
end

-- =========================================================================
-- CLEAN MICRO-FROST MIRROR SURFACE ("Kính ngưng tụ" — Zero Smoke Clouds!)
--   Zero CanvasGroups! Pure native Frame + ultra-fine uniform silica grain
--   + silky diagonal mirror refraction + 1px TopMeniscus + 2-line Fresnel rim.
-- =========================================================================
function FrostedGlass.ApplyCondensationSurface(frame, cornerRadius, opts)
	opts = opts or {}
	local radius = cornerRadius or 14
	local layerZ = opts.LayerZIndex or 1
	local startHidden = opts.StartHidden == true
	local isPill = radius >= 90

	local baseGrad = New("UIGradient", {
		Name = "CondensationBaseGrad",
		Rotation = 115,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(246, 250, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 242, 250)),
		}),
		Parent = frame,
	})

	local cornerUD = UDim.new(0, isPill and 99 or radius)
	local glassClipCorner = New("UICorner", { CornerRadius = cornerUD })
	local glazeCorner = New("UICorner", { CornerRadius = cornerUD })
	local frostCorner = New("UICorner", { CornerRadius = cornerUD })
	local sheenCorner = New("UICorner", { CornerRadius = cornerUD })

	local glassClip = New("Frame", {
		Name = "CondensationGlassLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = layerZ,
		Parent = frame,
	}, {
		glassClipCorner,
	})

	-- Clean diagonal satin reflection fallback (visible before/without PNG load)
	local fallbackGlaze = New("Frame", {
		Name = "MirrorGlazeFallback",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(242, 247, 255),
		BackgroundTransparency = startHidden and 1 or 0.94,
		BorderSizePixel = 0,
		ZIndex = layerZ,
		Parent = glassClip,
	}, {
		glazeCorner,
		New("UIGradient", {
			Rotation = 128,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.25),
				NumberSequenceKeypoint.new(0.35, 0.78),
				NumberSequenceKeypoint.new(0.65, 0.96),
				NumberSequenceKeypoint.new(1, 0.60),
			}),
		}),
	})

	-- Ultra-fine uniform micro-frost silica grain (ZERO cloudy blotches)
	local frostGrain = New("ImageLabel", {
		Name = "CondensationFrostGrain",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "",
		ImageColor3 = Color3.fromRGB(240, 246, 255),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(96, 96),
		ZIndex = layerZ,
		Parent = glassClip,
	}, {
		frostCorner,
	})

	-- Silky diagonal mirror sheen overlay
	local mirrorSheen = New("ImageLabel", {
		Name = "CondensationMirrorSheen",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "",
		ImageColor3 = Color3.fromRGB(246, 250, 255),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = layerZ + 1,
		Parent = glassClip,
	}, {
		sheenCorner,
	})

	-- Razor 1px overhead meniscus catchlight
	local topMeniscus = New("Frame", {
		Name = "TopMeniscus",
		Size = UDim2.new(1, -(isPill and 32 or math.min(24, radius * 2)), 0, 1),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 1),
		BackgroundColor3 = Color3.fromRGB(255, 255, 255),
		BackgroundTransparency = startHidden and 1 or 0.74,
		BorderSizePixel = 0,
		ZIndex = layerZ + 2,
		Parent = glassClip,
	}, {
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.18, 0.15),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.82, 0.15),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})

	local doubleStroke = FrostedGlass.ApplyDoubleStroke(frame, radius, {
		Variant = opts.Variant or "Panel",
		InnerZIndex = opts.InnerZIndex or (layerZ + 8),
		Inset = opts.Inset or 2,
		StartHidden = startHidden,
	})

	local surface = {
		GlassClip = glassClip,
		FrostGrain = frostGrain,
		MirrorSheen = mirrorSheen,
		FallbackGlaze = fallbackGlaze,
		TopMeniscus = topMeniscus,
		DoubleStroke = doubleStroke,
		BaseGrad = baseGrad,
		_visible = not startHidden,
		_frostLoaded = false,
		_sheenLoaded = false,
	}

	local function getVisualTargets(isLight)
		if opts.Variant == "Handle" then
			return {
				bgColor = isLight and Color3.fromRGB(248, 250, 254) or Color3.fromRGB(22, 24, 30),
				bgT = isLight and 0.10 or 0.12,
				frostT = isLight and 0.86 or 0.90,
				sheenT = isLight and 0.72 or 0.82,
				glazeT = isLight and 0.88 or 0.94,
				meniscusT = isLight and 0.25 or 0.70,
			}
		end
		return {
			bgColor = isLight and Color3.fromRGB(246, 249, 254) or Color3.fromRGB(21, 23, 29),
			bgT = opts.BaseTransparency or (isLight and 0.08 or 0.10),
			frostT = opts.FrostTransparency or (isLight and 0.84 or 0.89),
			sheenT = opts.SheenTransparency or (isLight and 0.70 or 0.82),
			glazeT = isLight and 0.90 or 0.94,
			meniscusT = isLight and 0.22 or 0.72,
		}
	end

	function surface:ApplyTheme(animate)
		if not frame or not frame.Parent then
			return
		end
		local isLight = FrostedGlass.IsLightTheme()
		local t = getVisualTargets(isLight)
		frame.BackgroundColor3 = t.bgColor
		frostGrain.ImageColor3 = isLight and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(230, 238, 252)
		mirrorSheen.ImageColor3 = isLight and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(238, 245, 255)
		fallbackGlaze.BackgroundColor3 = isLight and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(235, 243, 255)
		doubleStroke:ApplyTheme(animate)

		if not surface._visible then
			return
		end
		if animate then
			Tween(frame, 0.14, { BackgroundTransparency = t.bgT }):Play()
			Tween(fallbackGlaze, 0.14, { BackgroundTransparency = t.glazeT }):Play()
			Tween(topMeniscus, 0.14, { BackgroundTransparency = t.meniscusT }):Play()
			if surface._frostLoaded then
				Tween(frostGrain, 0.16, { ImageTransparency = t.frostT }):Play()
			end
			if surface._sheenLoaded then
				Tween(mirrorSheen, 0.16, { ImageTransparency = t.sheenT }):Play()
			end
		else
			frame.BackgroundTransparency = t.bgT
			fallbackGlaze.BackgroundTransparency = t.glazeT
			topMeniscus.BackgroundTransparency = t.meniscusT
			if surface._frostLoaded then
				frostGrain.ImageTransparency = t.frostT
			end
			if surface._sheenLoaded then
				mirrorSheen.ImageTransparency = t.sheenT
			end
		end
	end

	function surface:SetCornerRadius(radiusPx)
		local r = radiusPx >= 90 and 99 or math.max(2, math.floor(radiusPx + 0.5))
		local ud = UDim.new(0, r)
		glassClipCorner.CornerRadius = ud
		glazeCorner.CornerRadius = ud
		frostCorner.CornerRadius = ud
		sheenCorner.CornerRadius = ud
		doubleStroke:SetCornerRadius(r)
	end

	function surface:SetAlpha(alpha)
		local a = math.clamp(alpha or 0, 0, 1)
		surface._visible = a > 0.001
		local t = getVisualTargets(FrostedGlass.IsLightTheme())
		frame.BackgroundColor3 = t.bgColor
		frame.BackgroundTransparency = 1 - (1 - t.bgT) * a
		fallbackGlaze.BackgroundTransparency = 1 - (1 - t.glazeT) * a
		topMeniscus.BackgroundTransparency = 1 - (1 - t.meniscusT) * a
		if surface._frostLoaded then
			frostGrain.ImageTransparency = 1 - (1 - t.frostT) * a
		else
			frostGrain.ImageTransparency = 1
		end
		if surface._sheenLoaded then
			mirrorSheen.ImageTransparency = 1 - (1 - t.sheenT) * a
		else
			mirrorSheen.ImageTransparency = 1
		end
		doubleStroke:SetAlpha(a)
	end

	function surface:SetVisibleState(visible, duration)
		surface._visible = visible
		local dur = duration or 0.15
		local isLight = FrostedGlass.IsLightTheme()
		local t = getVisualTargets(isLight)
		doubleStroke:SetVisibleState(visible, dur)

		if visible then
			frame.BackgroundColor3 = t.bgColor
			if dur > 0 then
				Tween(frame, dur, { BackgroundTransparency = t.bgT }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				Tween(fallbackGlaze, dur, { BackgroundTransparency = t.glazeT }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				Tween(topMeniscus, dur, { BackgroundTransparency = t.meniscusT }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				if surface._frostLoaded then
					Tween(frostGrain, dur, { ImageTransparency = t.frostT }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				end
				if surface._sheenLoaded then
					Tween(mirrorSheen, dur, { ImageTransparency = t.sheenT }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				end
			else
				frame.BackgroundTransparency = t.bgT
				fallbackGlaze.BackgroundTransparency = t.glazeT
				topMeniscus.BackgroundTransparency = t.meniscusT
				if surface._frostLoaded then
					frostGrain.ImageTransparency = t.frostT
				end
				if surface._sheenLoaded then
					mirrorSheen.ImageTransparency = t.sheenT
				end
			end
		else
			if dur > 0 then
				Tween(frame, dur, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				Tween(fallbackGlaze, dur, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				Tween(topMeniscus, dur, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				Tween(frostGrain, dur, { ImageTransparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				Tween(mirrorSheen, dur, { ImageTransparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
			else
				frame.BackgroundTransparency = 1
				fallbackGlaze.BackgroundTransparency = 1
				topMeniscus.BackgroundTransparency = 1
				frostGrain.ImageTransparency = 1
				mirrorSheen.ImageTransparency = 1
			end
		end
	end

	FrostedGlass.GetAsset("glass_condensation_frost", function(assetId)
		if not frostGrain or not frostGrain.Parent then
			return
		end
		frostGrain.Image = assetId
		surface._frostLoaded = true
		if surface._visible then
			local t = getVisualTargets(FrostedGlass.IsLightTheme())
			Tween(frostGrain, 0.18, { ImageTransparency = t.frostT }):Play()
		end
	end)

	FrostedGlass.GetAsset("glass_condensation_sheen", function(assetId)
		if not mirrorSheen or not mirrorSheen.Parent then
			return
		end
		mirrorSheen.Image = assetId
		surface._sheenLoaded = true
		if surface._visible then
			local t = getVisualTargets(FrostedGlass.IsLightTheme())
			Tween(mirrorSheen, 0.18, { ImageTransparency = t.sheenT }):Play()
		end
	end)

	surface:ApplyTheme(false)
	return surface
end

-- =========================================================================
-- REF-COUNTED BACKDROP BLUR + CLEAN UNIFORM FROSTED VEIL (Zero Smoke!)
--   Blurs the 3D scene via Lighting.BlurEffect + lays a smooth, even satin
--   frosted glass veil with ultra-fine micro-frost grain over the UI behind.
-- =========================================================================
local activeBlurCount = 0
local blurEffect = nil
local blurCloseToken = 0

local function ensureBlurEffect()
	if not Lighting then
		return nil
	end
	if blurEffect and blurEffect.Parent then
		return blurEffect
	end
	local ok, existing = pcall(function()
		return Lighting:FindFirstChild("WindUI_CondensationBlur")
	end)
	if ok and existing and existing:IsA("BlurEffect") then
		blurEffect = existing
		return blurEffect
	end
	local okNew, inst = pcall(function()
		local b = Instance.new("BlurEffect")
		b.Name = "WindUI_CondensationBlur"
		b.Size = 0
		b.Enabled = false
		b.Parent = Lighting
		return b
	end)
	if okNew and inst then
		blurEffect = inst
		return blurEffect
	end
	return nil
end

function FrostedGlass.AcquireBackdropBlur(Window, opts)
	opts = opts or {}
	local targetBlurSize = opts.BlurSize or 10
	local released = false

	activeBlurCount = activeBlurCount + 1
	blurCloseToken = blurCloseToken + 1
	local b = ensureBlurEffect()
	if b then
		pcall(function()
			b.Enabled = true
			Tween(b, 0.18, { Size = targetBlurSize }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
		end)
	end

	local veil = nil
	local veilFrost = nil
	local host = opts.Host
		or (Window and Window.UIElements and Window.UIElements.Main and Window.UIElements.Main.Main)

	if host and host.Parent and opts.ShowWindowVeil ~= false then
		local isLight = FrostedGlass.IsLightTheme()
		local veilColor = isLight and Color3.fromRGB(236, 240, 248) or Color3.fromRGB(11, 13, 18)
		local targetVeilT = opts.VeilTransparency or (isLight and 0.42 or 0.44)
		local targetFrostT = isLight and 0.84 or 0.88

		local veilCorner = UDim.new(0, (Window and Window.UICorner) or 14)

		veilFrost = New("ImageLabel", {
			Name = "BackdropFrostMist",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = "",
			ImageColor3 = isLight and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(224, 234, 248),
			ImageTransparency = 1,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(96, 96),
			ZIndex = 1,
		}, {
			New("UICorner", { CornerRadius = veilCorner }),
		})

		veil = New("Frame", {
			Name = "WindUI_BackdropFrostVeil",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0, 0),
			BackgroundColor3 = veilColor,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Active = opts.BlockClicks == true,
			ClipsDescendants = true,
			ZIndex = opts.ZIndex or 920,
			Parent = host,
		}, {
			New("UICorner", {
				CornerRadius = veilCorner,
			}),
			veilFrost,
		})

		Tween(veil, 0.16, { BackgroundTransparency = targetVeilT }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()

		FrostedGlass.GetAsset("glass_condensation_frost", function(assetId)
			if not released and veilFrost and veilFrost.Parent then
				veilFrost.Image = assetId
				Tween(veilFrost, 0.18, { ImageTransparency = targetFrostT }):Play()
			end
		end)
	end

	local function release(immediate)
		if released then
			return
		end
		released = true

		activeBlurCount = math.max(0, activeBlurCount - 1)
		if activeBlurCount == 0 and blurEffect and blurEffect.Parent then
			blurCloseToken = blurCloseToken + 1
			local myTok = blurCloseToken
			if immediate then
				pcall(function()
					blurEffect.Size = 0
					blurEffect.Enabled = false
				end)
			else
				pcall(function()
					Tween(blurEffect, 0.16, { Size = 0 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
				end)
				task.delay(0.18, function()
					if myTok == blurCloseToken and activeBlurCount == 0 and blurEffect and blurEffect.Parent then
						pcall(function()
							blurEffect.Enabled = false
						end)
					end
				end)
			end
		end

		if veil then
			local v = veil
			local vf = veilFrost
			veil = nil
			veilFrost = nil
			if immediate then
				pcall(function()
					v:Destroy()
				end)
			else
				pcall(function()
					v.Active = false
					Tween(v, 0.14, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
					if vf then
						Tween(vf, 0.12, { ImageTransparency = 1 }):Play()
					end
				end)
				task.delay(0.16, function()
					if v and v.Parent then
						pcall(function()
							v:Destroy()
						end)
					end
				end)
			end
		end
	end

	return {
		Release = release,
		Veil = veil,
	}
end

function FrostedGlass.GetActiveBlurCount()
	return activeBlurCount
end

return FrostedGlass
