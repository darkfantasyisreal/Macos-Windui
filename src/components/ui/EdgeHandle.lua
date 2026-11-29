local EdgeHandle = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))
local AssetService = nil
pcall(function()
	AssetService = cloneref(game:GetService("AssetService"))
end)

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local BASE_ASSET_URL = "https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/main/assets/"

local NOTCH_W, NOTCH_H = 120, 28 -- Canonical Bottom straight edge curved notch (protrudes UP)
local CORNER_SIZE = 50           -- Canonical Bottom-Left quarter-corner curved ear (protrudes NE ↗)
local CORNER_ZONE_PX = 54        -- Distance from screen corner that triggers Straight <-> Corner morph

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
	return string.find(string.lower(tostring(Creator.Theme or "")), "light", 1, true) ~= nil
end

local function clamp(v, lo, hi)
	return v < lo and lo or (v > hi and hi or v)
end

local function smoothstep(e0, e1, x)
	local t = clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function smin(a, b, k)
	local h = clamp(0.5 + 0.5 * (b - a) / k, 0, 1)
	return b * (1 - h) + a * h - k * h * (1 - h)
end

-- =========================================================================
-- SHARED CURVE TEXTURE ENGINE (ZERO CanvasGroups!)
--   Priority 1: Runtime EditableImage (AssetService:CreateEditableImage + WritePixelsBuffer)
--   Priority 2: 4x Retina pre-rendered PNGs via getcustomasset (5 KB total, identical curve!)
--   Priority 3: Clean native pill fallback (offline / Studio / simulator)
-- =========================================================================
local CurveAssets = {
	Ready = false,
	Mode = "None", -- "Editable" | "Asset" | "Fallback"
	Loading = false,
	NotchFill = nil,
	NotchRim = nil,
	CornerFill = nil,
	CornerRim = nil,
	Listeners = {},
}

local function notchHeightAt(x, logW, peakH)
	local u = (x - logW * 0.5) / (logW * 0.5)
	local au = math.abs(u)
	if au >= 1 then
		return 0
	end
	return peakH * math.exp(-((au / 0.44) ^ 2.35)) * ((1 - au * au) ^ 1.5)
end

local function notchSignedDist(x, y, logW, logH, peakH)
	local h = notchHeightAt(x, logW, peakH)
	local dh = (notchHeightAt(x + 0.15, logW, peakH) - notchHeightAt(x - 0.15, logW, peakH)) / 0.30
	return (logH - h - y) / math.sqrt(1 + dh * dh)
end

local function cornerSignedDist(x, y, logS)
	local dx = x
	local dy = logS - y
	local r = math.sqrt(dx * dx + dy * dy)
	local dHub = r - 27.5
	local wx = clamp(dx / (logS - 1.5), 0, 1)
	local wy = clamp(dy / (logS - 1.5), 0, 1)
	local wBot = 10.5 * ((1 - wx) ^ 2.5) * math.exp(-((wx / 0.60) ^ 1.8))
	local wLeft = 10.5 * ((1 - wy) ^ 2.5) * math.exp(-((wy / 0.60) ^ 1.8))
	local d = smin(dHub, dy - wBot, 12.0)
	d = smin(d, dx - wLeft, 12.0)
	return math.max(d, math.max(dx - (logS - 0.6), dy - (logS - 0.6)))
end

local function tryBuildEditableImages()
	if not (AssetService and AssetService.CreateEditableImage and Content and Content.fromObject and buffer and buffer.create) then
		return false
	end
	local ok, nFillC, nRimC, cFillC, cRimC = pcall(function()
		local nw, nh = 160, 38
		local nFillImg = AssetService:CreateEditableImage({ Size = Vector2.new(nw, nh) })
		local nRimImg = AssetService:CreateEditableImage({ Size = Vector2.new(nw, nh) })
		local nfBuf = buffer.create(nw * nh * 4)
		local nrBuf = buffer.create(nw * nh * 4)

		for py = 0, nh - 1 do
			local ly = ((py + 0.5) / nh) * NOTCH_H
			local bezelFade = smoothstep(NOTCH_H - 0.5, NOTCH_H - 4.0, ly)
			local crownW = 0.52 + 0.48 * smoothstep(NOTCH_H - 6.0, NOTCH_H - 22.0, ly)
			for px = 0, nw - 1 do
				local lx = ((px + 0.5) / nw) * NOTCH_W
				local d = notchSignedDist(lx, ly, NOTCH_W, NOTCH_H, 22.0)
				local fa = math.floor(clamp(1 - smoothstep(-0.45, 0.45, d), 0, 1) * 255 + 0.5)
				local rim = smoothstep(-1.55, -0.55, d) * (1 - smoothstep(-0.15, 0.40, d)) * bezelFade * crownW
				local ra = math.floor(clamp(rim, 0, 1) * 255 + 0.5)
				local idx = (py * nw + px) * 4
				buffer.writeu8(nfBuf, idx, 255)
				buffer.writeu8(nfBuf, idx + 1, 255)
				buffer.writeu8(nfBuf, idx + 2, 255)
				buffer.writeu8(nfBuf, idx + 3, fa)
				buffer.writeu8(nrBuf, idx, 255)
				buffer.writeu8(nrBuf, idx + 1, 255)
				buffer.writeu8(nrBuf, idx + 2, 255)
				buffer.writeu8(nrBuf, idx + 3, ra)
			end
		end
		nFillImg:WritePixelsBuffer(Vector2.zero, Vector2.new(nw, nh), nfBuf)
		nRimImg:WritePixelsBuffer(Vector2.zero, Vector2.new(nw, nh), nrBuf)

		local cw = 80
		local cFillImg = AssetService:CreateEditableImage({ Size = Vector2.new(cw, cw) })
		local cRimImg = AssetService:CreateEditableImage({ Size = Vector2.new(cw, cw) })
		local cfBuf = buffer.create(cw * cw * 4)
		local crBuf = buffer.create(cw * cw * 4)

		for py = 0, cw - 1 do
			local ly = ((py + 0.5) / cw) * CORNER_SIZE
			local edgeFadeB = smoothstep(CORNER_SIZE - 0.5, CORNER_SIZE - 3.6, ly)
			for px = 0, cw - 1 do
				local lx = ((px + 0.5) / cw) * CORNER_SIZE
				local d = cornerSignedDist(lx, ly, CORNER_SIZE)
				local gx = (cornerSignedDist(lx + 0.25, ly, CORNER_SIZE) - cornerSignedDist(lx - 0.25, ly, CORNER_SIZE)) * 2
				local gy = (cornerSignedDist(lx, ly + 0.25, CORNER_SIZE) - cornerSignedDist(lx, ly - 0.25, CORNER_SIZE)) * 2
				local sd = d / math.max(0.45, math.sqrt(gx * gx + gy * gy))
				local fa = math.floor(clamp(1 - smoothstep(-0.45, 0.45, sd), 0, 1) * 255 + 0.5)
				local edgeFadeL = smoothstep(0.5, 3.6, lx)
				local archPeak = 0.55 + 0.45 * smoothstep(0, 20, math.min(lx, CORNER_SIZE - ly))
				local rim = smoothstep(-1.55, -0.55, sd) * (1 - smoothstep(-0.15, 0.40, sd)) * edgeFadeL * edgeFadeB * archPeak
				local ra = math.floor(clamp(rim, 0, 1) * 255 + 0.5)
				local idx = (py * cw + px) * 4
				buffer.writeu8(cfBuf, idx, 255)
				buffer.writeu8(cfBuf, idx + 1, 255)
				buffer.writeu8(cfBuf, idx + 2, 255)
				buffer.writeu8(cfBuf, idx + 3, fa)
				buffer.writeu8(crBuf, idx, 255)
				buffer.writeu8(crBuf, idx + 1, 255)
				buffer.writeu8(crBuf, idx + 2, 255)
				buffer.writeu8(crBuf, idx + 3, ra)
			end
		end
		cFillImg:WritePixelsBuffer(Vector2.zero, Vector2.new(cw, cw), cfBuf)
		cRimImg:WritePixelsBuffer(Vector2.zero, Vector2.new(cw, cw), crBuf)

		return Content.fromObject(nFillImg), Content.fromObject(nRimImg), Content.fromObject(cFillImg), Content.fromObject(cRimImg)
	end)

	if ok and nFillC and nRimC and cFillC and cRimC then
		CurveAssets.Mode = "Editable"
		CurveAssets.NotchFill = nFillC
		CurveAssets.NotchRim = nRimC
		CurveAssets.CornerFill = cFillC
		CurveAssets.CornerRim = cRimC
		CurveAssets.Ready = true
		return true
	end
	return false
end

local function fetchPngAsset(name)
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
		local cachePath = folder .. "/" .. name .. "_v1.png"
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

local function notifyCurveListeners()
	for i = #CurveAssets.Listeners, 1, -1 do
		local cb = CurveAssets.Listeners[i]
		if cb then
			pcall(cb)
		end
	end
end

local function ensureCurveAssets(onReady)
	if CurveAssets.Ready then
		if onReady then
			onReady()
		end
		return
	end
	if onReady then
		table.insert(CurveAssets.Listeners, onReady)
	end
	if CurveAssets.Loading then
		return
	end
	CurveAssets.Loading = true

	-- Try EditableImage synchronously/immediately (ultra-fast <3ms)
	if tryBuildEditableImages() then
		CurveAssets.Loading = false
		notifyCurveListeners()
		return
	end

	-- Fallback asynchronously to 4x Retina PNGs (5 KB total, cached permanently via getcustomasset)
	task.spawn(function()
		local nf = fetchPngAsset("edge_notch_fill")
		local nr = fetchPngAsset("edge_notch_rim")
		local cf = fetchPngAsset("edge_corner_fill")
		local cr = fetchPngAsset("edge_corner_rim")
		if nf and nr and cf and cr then
			CurveAssets.Mode = "Asset"
			CurveAssets.NotchFill = nf
			CurveAssets.NotchRim = nr
			CurveAssets.CornerFill = cf
			CurveAssets.CornerRim = cr
		else
			CurveAssets.Mode = "Fallback"
		end
		CurveAssets.Ready = true
		CurveAssets.Loading = false
		notifyCurveListeners()
	end)
end

local function applyTexture(imgLabel, tex)
	if not imgLabel or not tex then
		return
	end
	if CurveAssets.Mode == "Editable" then
		pcall(function()
			imgLabel.ImageContent = tex
		end)
	elseif CurveAssets.Mode == "Asset" then
		imgLabel.Image = tex
	end
end

-- Canonical Bottom=0, Left=90, Top=180, Right=270
-- Canonical Corner Bottom-Left=0, Top-Left=90, Top-Right=180, Bottom-Right=270
local function getEdgeMetadata(edge)
	if edge == "Left" then
		return {
			IsHoriz = false,
			NotchRot = 90,
			BaseIcon = resolveMacIcon("sfsymbols:chevronRight", "chevron-right"),
			StartCorner = "TopLeft",
			StartRot = 90,
			StartAnchor = Vector2.new(0, 0),
			StartIconRot = 45,  -- Right -> Down-Right (↘)
			StartIconPos = UDim2.fromOffset(14, 14),
			EndCorner = "BottomLeft",
			EndRot = 0,
			EndAnchor = Vector2.new(0, 1),
			EndIconRot = -45,   -- Right -> Up-Right (↗)
			EndIconPos = UDim2.new(0, 14, 1, -14),
			StraightAnchor = Vector2.new(0, 0.5),
			StraightIconPos = UDim2.new(0, 11, 0.5, 0),
			StraightIconHover = UDim2.new(0, 13, 0.5, 0),
		}
	elseif edge == "Right" then
		return {
			IsHoriz = false,
			NotchRot = 270,
			BaseIcon = resolveMacIcon("sfsymbols:chevronLeft", "chevron-left"),
			StartCorner = "TopRight",
			StartRot = 180,
			StartAnchor = Vector2.new(1, 0),
			StartIconRot = -45, -- Left -> Down-Left (↙)
			StartIconPos = UDim2.new(1, -14, 0, 14),
			EndCorner = "BottomRight",
			EndRot = 270,
			EndAnchor = Vector2.new(1, 1),
			EndIconRot = 45,    -- Left -> Up-Left (↖)
			EndIconPos = UDim2.new(1, -14, 1, -14),
			StraightAnchor = Vector2.new(1, 0.5),
			StraightIconPos = UDim2.new(1, -11, 0.5, 0),
			StraightIconHover = UDim2.new(1, -13, 0.5, 0),
		}
	elseif edge == "Top" then
		return {
			IsHoriz = true,
			NotchRot = 180,
			BaseIcon = resolveMacIcon("sfsymbols:chevronDown", "chevron-down"),
			StartCorner = "TopLeft",
			StartRot = 90,
			StartAnchor = Vector2.new(0, 0),
			StartIconRot = -45, -- Down -> Down-Right (↘)
			StartIconPos = UDim2.fromOffset(14, 14),
			EndCorner = "TopRight",
			EndRot = 180,
			EndAnchor = Vector2.new(1, 0),
			EndIconRot = 45,    -- Down -> Down-Left (↙)
			EndIconPos = UDim2.new(1, -14, 0, 14),
			StraightAnchor = Vector2.new(0.5, 0),
			StraightIconPos = UDim2.new(0.5, 0, 0, 11),
			StraightIconHover = UDim2.new(0.5, 0, 0, 13),
		}
	else
		return {
			IsHoriz = true,
			NotchRot = 0,
			BaseIcon = resolveMacIcon("sfsymbols:chevronUp", "chevron-up"),
			StartCorner = "BottomLeft",
			StartRot = 0,
			StartAnchor = Vector2.new(0, 1),
			StartIconRot = 45,  -- Up -> Up-Right (↗)
			StartIconPos = UDim2.new(0, 14, 1, -14),
			EndCorner = "BottomRight",
			EndRot = 270,
			EndAnchor = Vector2.new(1, 1),
			EndIconRot = -45,   -- Up -> Up-Left (↖)
			EndIconPos = UDim2.new(1, -14, 1, -14),
			StraightAnchor = Vector2.new(0.5, 1),
			StraightIconPos = UDim2.new(0.5, 0, 1, -11),
			StraightIconHover = UDim2.new(0.5, 0, 1, -13),
		}
	end
end

function EdgeHandle.New(Config)
	Config = typeof(Config) == "table" and Config or {}

	local edge = Config.Edge or "Bottom" -- "Bottom" | "Top" | "Left" | "Right"
	local meta = getEdgeMetadata(edge)
	local isHoriz = meta.IsHoriz
	local draggable = Config.Draggable ~= false
	local allowStartCorner = Config.AllowStartCorner ~= false
	local allowEndCorner = Config.AllowEndCorner ~= false
	local minSlideOffset = Config.MinSlideOffset or 0
	local maxSlideInset = Config.MaxSlideInset or 0
	local yOffset = Config.YOffset or 0

	local spanW = Config.Span or NOTCH_W
	local thickH = (Config.Protrusion and (Config.Protrusion + 6)) or NOTCH_H
	local iconSize = Config.IconSize or (isHoriz and 13 or 12)
	local fillTrans = Config.FillTransparency or 0.08
	local fillHoverTrans = math.max(0, fillTrans - 0.05)
	local rimTrans = Config.BorderTransparency or 0.62
	local swipeThreshold = Config.SwipeThreshold or 20

	-- Auto-idle dimming & shrinking settings (ZERO CanvasGroup — pure lightweight transparency + scale!)
	local idleEnabled = Config.IdleEnabled ~= false
	local idleDelay = Config.IdleDelay or 3.0
	local idleTransparency = Config.IdleTransparency or 0.88
	local idleScale = Config.IdleScale or 0.72
	local idleFadeDuration = Config.IdleFadeDuration or 0.55
	local idleShrinkDelay = Config.IdleShrinkDelay or 0.45
	local idleShrinkDuration = Config.IdleShrinkDuration or 0.40

	local straightSize = isHoriz and UDim2.fromOffset(spanW, thickH) or UDim2.fromOffset(thickH, spanW)
	local cornerSizeUDim = UDim2.fromOffset(CORNER_SIZE, CORNER_SIZE)

	local edgeFrac = clamp(Config.InitialFrac or 0.5, 0, 1)
	local cornerState = "Straight" -- "Straight" | "Start" | "End"

	local function getParentSpanPx()
		local p = Config.Parent
		local absVal = 0
		if p and p.AbsoluteSize then
			absVal = isHoriz and p.AbsoluteSize.X or p.AbsoluteSize.Y
		end
		if absVal and absVal > 20 then
			return absVal
		end
		local cam = workspace and workspace.CurrentCamera
		if cam and cam.ViewportSize then
			local vp = isHoriz and cam.ViewportSize.X or cam.ViewportSize.Y
			if vp and vp > 20 then
				return vp
			end
		end
		return isHoriz and 844 or 420
	end

	local function getStatePosition(isHidden)
		local hideDist = (cornerState == "Straight" and thickH or CORNER_SIZE) + 6
		if cornerState == "Start" then
			if edge == "Bottom" then
				return UDim2.new(0, 0, 1, isHidden and hideDist or 0)
			elseif edge == "Top" then
				return UDim2.new(0, 0, 0, isHidden and -hideDist or 0)
			elseif edge == "Left" then
				return UDim2.new(0, isHidden and -hideDist or 0, 0, minSlideOffset)
			else
				return UDim2.new(1, isHidden and hideDist or 0, 0, minSlideOffset)
			end
		elseif cornerState == "End" then
			if edge == "Bottom" then
				return UDim2.new(1, 0, 1, isHidden and hideDist or 0)
			elseif edge == "Top" then
				return UDim2.new(1, 0, 0, isHidden and -hideDist or 0)
			elseif edge == "Left" then
				return UDim2.new(0, isHidden and -hideDist or 0, 1, -maxSlideInset)
			else
				return UDim2.new(1, isHidden and hideDist or 0, 1, -maxSlideInset)
			end
		else
			if edge == "Bottom" then
				return UDim2.new(edgeFrac, 0, 1, isHidden and hideDist or 0)
			elseif edge == "Top" then
				return UDim2.new(edgeFrac, 0, 0, isHidden and -hideDist or 0)
			elseif edge == "Left" then
				return UDim2.new(0, isHidden and -hideDist or 0, edgeFrac, edgeFrac == 0.5 and yOffset or 0)
			else
				return UDim2.new(1, isHidden and hideDist or 0, edgeFrac, edgeFrac == 0.5 and yOffset or 0)
			end
		end
	end

	local function getStateAnchor()
		if cornerState == "Start" then
			return meta.StartAnchor
		elseif cornerState == "End" then
			return meta.EndAnchor
		end
		return meta.StraightAnchor
	end

	local function getStateSize()
		return (cornerState == "Straight") and straightSize or cornerSizeUDim
	end

	local function getStateIconProps(isHover)
		if cornerState == "Start" then
			return meta.StartIconPos, meta.StartIconRot
		elseif cornerState == "End" then
			return meta.EndIconPos, meta.EndIconRot
		end
		return (isHover and meta.StraightIconHover or meta.StraightIconPos), 0
	end

	-- Chevron icon (rotates smoothly 0° <-> ±45° when morphing into a corner!)
	local iconObj = Creator.Image(
		Config.Icon or meta.BaseIcon,
		Config.Name or "EdgeHandle",
		0,
		Config.Folder,
		"EdgeHandle",
		true,
		false,
		"Text"
	)
	iconObj.Size = UDim2.fromOffset(iconSize, iconSize)
	iconObj.AnchorPoint = Vector2.new(0.5, 0.5)
	iconObj.Position = meta.StraightIconPos
	iconObj.ZIndex = 5
	local iconImg = iconObj:FindFirstChild("ImageLabel")
	if iconImg then
		iconImg.ImageTransparency = 0.10
	end

	local HandleScale = New("UIScale", { Scale = 1 })

	-- Straight-edge curved S-notch layers (canonical Bottom texture rotated 0/90/180/270!)
	local StraightFillImg = New("ImageLabel", {
		Name = "StraightFill",
		Size = UDim2.fromOffset(spanW, thickH),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = meta.NotchRot,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ThemeTag = { ImageColor3 = "DialogBackground" },
		ZIndex = 1,
	})

	local StraightRimImg = New("ImageLabel", {
		Name = "StraightRim",
		Size = UDim2.fromOffset(spanW, thickH),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = meta.NotchRot,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ImageColor3 = Color3.new(1, 1, 1),
		ZIndex = 2,
	})

	-- Quarter-corner organic curved ear layers (canonical Bottom-Left rotated 0/90/180/270!)
	local CornerFillImg = New("ImageLabel", {
		Name = "CornerFill",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = meta.StartRot,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ThemeTag = { ImageColor3 = "DialogBackground" },
		Visible = false,
		ZIndex = 1,
	})

	local CornerRimImg = New("ImageLabel", {
		Name = "CornerRim",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = meta.StartRot,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ImageColor3 = Color3.new(1, 1, 1),
		Visible = false,
		ZIndex = 2,
	})

	-- Lightweight native pill fallback (ONLY shown if both EditableImage & getcustomasset are unavailable)
	local FallbackStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.72,
	})
	local FallbackPill = New("Frame", {
		Name = "FallbackPill",
		Size = isHoriz and UDim2.new(0, 62, 0, 20) or UDim2.new(0, 20, 0, 62),
		AnchorPoint = meta.StraightAnchor,
		Position = UDim2.fromScale(meta.StraightAnchor.X, meta.StraightAnchor.Y),
		BackgroundTransparency = fillTrans,
		BorderSizePixel = 0,
		ThemeTag = { BackgroundColor3 = "DialogBackground" },
		Visible = false,
		ZIndex = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		FallbackStroke,
	})

	local HitArea = New("TextButton", {
		Name = "HitArea",
		Size = UDim2.new(1, 20, 1, 24),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		ZIndex = 6,
	})

	-- ZERO CanvasGroup! Pure lightweight native Frame -> instant 60 FPS on mobile GPU!
	local Root = New("Frame", {
		Name = Config.Name or "MacEdgeHandle",
		Size = straightSize,
		AnchorPoint = meta.StraightAnchor,
		Position = getStatePosition(true),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		Visible = false,
		Active = true,
		ZIndex = Config.ZIndex or 110,
		Parent = Config.Parent,
	}, {
		HandleScale,
		StraightFillImg,
		StraightRimImg,
		CornerFillImg,
		CornerRimImg,
		FallbackPill,
		iconObj,
		HitArea,
	})

	local Handle = {
		Edge = edge,
		Root = Root,
		HitArea = HitArea,
		Icon = iconObj,
		ScaleObj = HandleScale,
		RestPosition = getStatePosition(false),
		HiddenPosition = getStatePosition(true),
		Visible = false,
		IsIdle = false,
		IdleEnabled = idleEnabled,
		Destroyed = false,
		CornerState = cornerState,
		EdgeFrac = edgeFrac,
		RenderMode = "Pending",
	}

	local Connections = {}
	local function track(sig, fn)
		local c = Creator.AddSignal(sig, fn)
		table.insert(Connections, c)
		return c
	end

	local function fireTrigger()
		if Config.OnTrigger then
			Creator.SafeCallback(Config.OnTrigger)
		end
	end

	local animToken = 0
	local idleToken = 0
	local hovering = false
	local dragging = false
	local currentAlpha = 0 -- 0 = hidden, 1 = full visible, (1 - idleTransparency) = idle

	local function refreshRimColor()
		local light = isLightTheme()
		local rimCol = light and Color3.fromHex("#6E7686") or Color3.fromHex("#FFFFFF")
		StraightRimImg.ImageColor3 = rimCol
		CornerRimImg.ImageColor3 = rimCol
		FallbackStroke.Color = rimCol
	end
	refreshRimColor()

	local themeConn = nil
	if Creator.OnThemeChange then
		themeConn = Creator:OnThemeChange(refreshRimColor)
	end

	local function applyVisualState(alpha, dur, style, dir)
		currentAlpha = clamp(alpha, 0, 1)
		local hasImg = (CurveAssets.Mode == "Editable" or CurveAssets.Mode == "Asset")
		local isCorner = (cornerState ~= "Straight")

		local activeFillT = hovering and fillHoverTrans or fillTrans
		local targetFillT = 1 - (1 - activeFillT) * currentAlpha
		local targetRimT = 1 - (1 - rimTrans) * currentAlpha
		local targetIconT = 1 - 0.88 * currentAlpha

		local sFillT = (hasImg and not isCorner) and targetFillT or 1
		local sRimT = (hasImg and not isCorner) and targetRimT or 1
		local cFillT = (hasImg and isCorner) and targetFillT or 1
		local cRimT = (hasImg and isCorner) and targetRimT or 1

		StraightFillImg.Visible = hasImg
		StraightRimImg.Visible = hasImg
		CornerFillImg.Visible = hasImg
		CornerRimImg.Visible = hasImg
		FallbackPill.Visible = (not hasImg) and (currentAlpha > 0.01)

		if isCorner then
			local cRot = (cornerState == "Start") and meta.StartRot or meta.EndRot
			CornerFillImg.Rotation = cRot
			CornerRimImg.Rotation = cRot
		end

		if dur and dur > 0 then
			local es = style or Enum.EasingStyle.Quint
			local ed = dir or Enum.EasingDirection.Out
			if hasImg then
				Tween(StraightFillImg, dur, { ImageTransparency = sFillT }, es, ed):Play()
				Tween(StraightRimImg, dur, { ImageTransparency = sRimT }, es, ed):Play()
				Tween(CornerFillImg, dur, { ImageTransparency = cFillT }, es, ed):Play()
				Tween(CornerRimImg, dur, { ImageTransparency = cRimT }, es, ed):Play()
			else
				Tween(FallbackPill, dur, { BackgroundTransparency = targetFillT }, es, ed):Play()
				Tween(FallbackStroke, dur, { Transparency = targetRimT }, es, ed):Play()
			end
			if iconImg then
				Tween(iconImg, dur, { ImageTransparency = targetIconT }, es, ed):Play()
			end
		else
			StraightFillImg.ImageTransparency = sFillT
			StraightRimImg.ImageTransparency = sRimT
			CornerFillImg.ImageTransparency = cFillT
			CornerRimImg.ImageTransparency = cRimT
			FallbackPill.BackgroundTransparency = targetFillT
			FallbackStroke.Transparency = targetRimT
			if iconImg then
				iconImg.ImageTransparency = targetIconT
			end
		end
	end

	local function syncCornerMorph(nextCorner, animate)
		local changed = (cornerState ~= nextCorner)
		cornerState = nextCorner
		Handle.CornerState = cornerState

		local targetAnchor = getStateAnchor()
		local targetSize = getStateSize()
		local targetIconPos, targetIconRot = getStateIconProps(hovering)
		Handle.RestPosition = getStatePosition(false)
		Handle.HiddenPosition = getStatePosition(true)

		Root.AnchorPoint = targetAnchor
		if FallbackPill.Visible then
			FallbackPill.AnchorPoint = targetAnchor
			FallbackPill.Position = UDim2.fromScale(targetAnchor.X, targetAnchor.Y)
		end

		if animate and changed then
			Tween(Root, 0.20, { Size = targetSize }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(iconObj, 0.20, { Position = targetIconPos, Rotation = targetIconRot }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			applyVisualState(currentAlpha, 0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		else
			Root.Size = targetSize
			iconObj.Position = targetIconPos
			iconObj.Rotation = targetIconRot
			applyVisualState(currentAlpha, 0)
		end
	end

	local function onCurvesReady()
		if Handle.Destroyed then
			return
		end
		Handle.RenderMode = CurveAssets.Mode
		if CurveAssets.Mode == "Editable" or CurveAssets.Mode == "Asset" then
			applyTexture(StraightFillImg, CurveAssets.NotchFill)
			applyTexture(StraightRimImg, CurveAssets.NotchRim)
			applyTexture(CornerFillImg, CurveAssets.CornerFill)
			applyTexture(CornerRimImg, CurveAssets.CornerRim)
		end
		applyVisualState(Handle.Visible and (Handle.IsIdle and (1 - idleTransparency) or 1) or 0, 0)
	end
	ensureCurveAssets(onCurvesReady)

	local function cancelIdle()
		idleToken = idleToken + 1
	end

	local function scheduleIdle()
		idleToken = idleToken + 1
		local myIdle = idleToken
		if not Handle.IdleEnabled or not Handle.Visible or Handle.Destroyed or hovering or dragging then
			return
		end
		task.delay(idleDelay, function()
			if idleToken ~= myIdle or not Handle.Visible or Handle.Destroyed or hovering or dragging then
				return
			end
			Handle.IsIdle = true
			applyVisualState(1 - idleTransparency, idleFadeDuration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
			task.delay(idleShrinkDelay, function()
				if idleToken ~= myIdle or not Handle.Visible or Handle.Destroyed or hovering or dragging then
					return
				end
				Tween(HandleScale, idleShrinkDuration, { Scale = idleScale }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end)
		end)
	end

	function Handle:GetCornerState()
		return cornerState
	end

	local activePosTween = nil
	local function cancelPosTween()
		if activePosTween then
			pcall(function()
				activePosTween:Cancel()
			end)
			activePosTween = nil
		end
	end
	local function playPosTween(dur, targetPos, style, dir)
		cancelPosTween()
		activePosTween = Tween(Root, dur, { Position = targetPos }, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out)
		activePosTween:Play()
	end

	function Handle:SetEdgePosition(frac, animate)
		local pSpan = getParentSpanPx()
		local px = clamp(frac or 0.5, 0, 1) * pSpan
		local nextCorner = "Straight"
		if allowStartCorner and px <= (minSlideOffset + CORNER_ZONE_PX) then
			nextCorner = "Start"
			edgeFrac = 0
		elseif allowEndCorner and px >= (pSpan - maxSlideInset - CORNER_ZONE_PX) then
			nextCorner = "End"
			edgeFrac = 1
		else
			local halfSpan = spanW * 0.5
			local lo = math.min(pSpan * 0.5, minSlideOffset + halfSpan * 0.65)
			local hi = math.max(pSpan * 0.5, pSpan - maxSlideInset - halfSpan * 0.65)
			edgeFrac = clamp(px, lo, hi) / math.max(pSpan, 1)
		end
		Handle.EdgeFrac = edgeFrac
		syncCornerMorph(nextCorner, animate ~= false)
		local targetPos = getStatePosition(not Handle.Visible)
		if animate ~= false and Handle.Visible then
			playPosTween(0.16, targetPos, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		else
			cancelPosTween()
			Root.Position = targetPos
		end
	end

	function Handle:Wake(animate, skipReschedule)
		if Handle.Destroyed or not Handle.Visible then
			return
		end
		cancelIdle()
		Handle.IsIdle = false
		local targetPos = getStatePosition(false)
		Handle.RestPosition = targetPos
		if animate == false then
			if not dragging then
				cancelPosTween()
				Root.Position = targetPos
			end
			HandleScale.Scale = 1
			applyVisualState(1, 0)
		else
			if not dragging then
				playPosTween(0.18, targetPos, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			end
			Tween(HandleScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
			applyVisualState(1, 0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		end
		if not skipReschedule then
			scheduleIdle()
		end
	end

	function Handle:EnterIdle(animate)
		if Handle.Destroyed or not Handle.Visible then
			return
		end
		cancelIdle()
		local myIdle = idleToken
		Handle.IsIdle = true
		if animate == false then
			HandleScale.Scale = idleScale
			applyVisualState(1 - idleTransparency, 0)
			return
		end
		applyVisualState(1 - idleTransparency, idleFadeDuration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		task.delay(idleShrinkDelay, function()
			if idleToken == myIdle and Handle.Visible and not Handle.Destroyed then
				Tween(HandleScale, idleShrinkDuration, { Scale = idleScale }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
		end)
	end

	function Handle:SetIdleEnabled(enabled)
		Handle.IdleEnabled = enabled and true or false
		if Handle.IdleEnabled then
			if Handle.Visible then
				scheduleIdle()
			end
		else
			cancelIdle()
			if Handle.Visible and Handle.IsIdle then
				Handle:Wake(true, true)
			end
		end
	end

	function Handle:Show(animate)
		if Handle.Destroyed then
			return
		end
		Handle.Visible = true
		Handle.IsIdle = false
		animToken = animToken + 1
		cancelIdle()
		cancelPosTween()

		local shownPos = getStatePosition(false)
		local hiddenPos = getStatePosition(true)
		Handle.RestPosition = shownPos
		Handle.HiddenPosition = hiddenPos

		if animate == false then
			Root.Visible = true
			Root.AnchorPoint = getStateAnchor()
			Root.Size = getStateSize()
			Root.Position = shownPos
			HandleScale.Scale = 1
			applyVisualState(1, 0)
			scheduleIdle()
			return
		end

		Root.Visible = true
		Root.AnchorPoint = getStateAnchor()
		Root.Size = getStateSize()
		Root.Position = hiddenPos
		HandleScale.Scale = 1
		applyVisualState(0, 0)
		playPosTween(0.24, shownPos, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		applyVisualState(1, 0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		scheduleIdle()
	end

	function Handle:Hide(animate)
		if Handle.Destroyed then
			return
		end
		Handle.Visible = false
		Handle.IsIdle = false
		hovering = false
		dragging = false
		animToken = animToken + 1
		cancelIdle()
		cancelPosTween()
		local myToken = animToken
		local hiddenPos = getStatePosition(true)
		Handle.HiddenPosition = hiddenPos

		if animate == false then
			Root.Position = hiddenPos
			HandleScale.Scale = 1
			applyVisualState(0, 0)
			Root.Visible = false
			return
		end

		if not Root.Visible then
			return
		end

		playPosTween(0.16, hiddenPos, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		applyVisualState(0, 0.14, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
		task.delay(0.17, function()
			if animToken == myToken and not Handle.Visible and not Handle.Destroyed then
				HandleScale.Scale = 1
				Root.Visible = false
			end
		end)
	end

	-- Hover + Press-and-Hold / Instant Axis-Locked Edge Slide + Quarter-Corner Morph + Tap/Pull Expand
	local pressStart = Vector2.new(0, 0)
	local dragStartPx = 0
	local pressMode = "None" -- "None" | "Slide" | "Pull"
	local triggeredBySwipe = false
	local holdToken = 0
	local holdLockedSlide = false
	local inputStateConn = nil

	local function getCurrentCenterAlongPx(pSpan)
		if cornerState == "Start" then
			return minSlideOffset + CORNER_SIZE * 0.5
		elseif cornerState == "End" then
			return pSpan - maxSlideInset - CORNER_SIZE * 0.5
		end
		local base = edgeFrac * pSpan
		if not isHoriz and edgeFrac == 0.5 then
			base = base + yOffset
		end
		return base
	end

	local function enterSlideMode(withPop)
		if pressMode == "Slide" then
			return
		end
		pressMode = "Slide"
		cancelPosTween()
		if withPop then
			Tween(HandleScale, 0.14, { Scale = 1.08 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		end
	end

	local function handleDragMove(posVec)
		if not dragging or Handle.Destroyed then
			return
		end
		local dx = posVec.X - pressStart.X
		local dy = posVec.Y - pressStart.Y

		local inwardDelta, parallelDelta
		if edge == "Bottom" then
			inwardDelta = -dy
			parallelDelta = dx
		elseif edge == "Top" then
			inwardDelta = dy
			parallelDelta = dx
		elseif edge == "Left" then
			inwardDelta = dx
			parallelDelta = dy
		else
			inwardDelta = -dx
			parallelDelta = dy
		end

		local absPar = math.abs(parallelDelta)
		local absIn = math.abs(inwardDelta)

		-- Effortless mobile gesture classification:
		--  * Press & hold (>=0.16s) OR sideways drag (>=5px) -> Slide freely along edge!
		--  * Even if Pull nudged first, sliding sideways >=14px seamlessly transitions to Slide!
		--  * Decisive straight inward flick (>=16px, mostly perpendicular, not held) -> Pull to open!
		if pressMode == "None" then
			if draggable and absPar >= 5 and absPar >= absIn * 0.60 then
				enterSlideMode(true)
			elseif inwardDelta >= 16 and absIn > absPar * 1.5 and not holdLockedSlide then
				pressMode = "Pull"
			end
		elseif pressMode == "Pull" and draggable and absPar >= 14 and not triggeredBySwipe then
			enterSlideMode(true)
		end

		if pressMode == "Slide" then
			cancelPosTween()
			local pSpan = getParentSpanPx()
			-- Pure delta-based edge sliding (100% immune to GuiInset, ScreenGui.AbsolutePosition & UIScale!)
			local nextPx = dragStartPx + parallelDelta
			local nextCorner = "Straight"
			if allowStartCorner and nextPx <= (minSlideOffset + CORNER_ZONE_PX) then
				nextCorner = "Start"
				edgeFrac = 0
			elseif allowEndCorner and nextPx >= (pSpan - maxSlideInset - CORNER_ZONE_PX) then
				nextCorner = "End"
				edgeFrac = 1
			else
				local halfSpan = spanW * 0.5
				local lo = math.min(pSpan * 0.5, minSlideOffset + halfSpan * 0.55)
				local hi = math.max(pSpan * 0.5, pSpan - maxSlideInset - halfSpan * 0.55)
				edgeFrac = clamp(nextPx, lo, hi) / math.max(pSpan, 1)
			end
			Handle.EdgeFrac = edgeFrac
			if nextCorner ~= cornerState then
				syncCornerMorph(nextCorner, true)
			else
				Handle.RestPosition = getStatePosition(false)
			end
			Root.Position = getStatePosition(false)
		elseif pressMode == "Pull" then
			cancelPosTween()
			local pullPx = clamp(inwardDelta, 0, swipeThreshold + 8)
			local restP = getStatePosition(false)
			if edge == "Bottom" then
				Root.Position = UDim2.new(restP.X.Scale, restP.X.Offset, restP.Y.Scale, restP.Y.Offset - math.floor(pullPx * 0.36))
			elseif edge == "Top" then
				Root.Position = UDim2.new(restP.X.Scale, restP.X.Offset, restP.Y.Scale, restP.Y.Offset + math.floor(pullPx * 0.36))
			elseif edge == "Left" then
				Root.Position = UDim2.new(restP.X.Scale, restP.X.Offset + math.floor(pullPx * 0.36), restP.Y.Scale, restP.Y.Offset)
			else
				Root.Position = UDim2.new(restP.X.Scale, restP.X.Offset - math.floor(pullPx * 0.36), restP.Y.Scale, restP.Y.Offset)
			end

			if inwardDelta >= swipeThreshold and not triggeredBySwipe then
				triggeredBySwipe = true
				dragging = false
				holdToken = holdToken + 1
				fireTrigger()
			end
		end
	end

	local function finishDrag(endPosVec)
		if not dragging or Handle.Destroyed then
			return
		end
		dragging = false
		holdToken = holdToken + 1
		if inputStateConn then
			pcall(function()
				inputStateConn:Disconnect()
			end)
			inputStateConn = nil
		end

		Tween(HandleScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()

		if pressMode == "Slide" or holdLockedSlide then
			playPosTween(0.16, getStatePosition(false), Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			if not hovering then
				scheduleIdle()
			end
		elseif not triggeredBySwipe then
			local moveDist = endPosVec and (endPosVec - pressStart).Magnitude or 0
			if moveDist < 10 then
				fireTrigger()
			else
				playPosTween(0.18, getStatePosition(false), Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
				if not hovering then
					scheduleIdle()
				end
			end
		end
		pressMode = "None"
		holdLockedSlide = false
	end

	track(HitArea.MouseEnter, function()
		hovering = true
		Handle:Wake(true, true)
		local hoverPos = getStateIconProps(true)
		Tween(iconObj, 0.15, { Position = hoverPos }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end)

	track(HitArea.MouseLeave, function()
		hovering = false
		if not dragging then
			local restIconPos = getStateIconProps(false)
			Tween(iconObj, 0.15, { Position = restIconPos }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			applyVisualState(Handle.Visible and 1 or 0, 0.14)
			scheduleIdle()
		end
	end)

	track(HitArea.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			cancelPosTween()
			dragging = true
			pressMode = "None"
			triggeredBySwipe = false
			holdLockedSlide = false
			pressStart = Vector2.new(input.Position.X, input.Position.Y)
			dragStartPx = getCurrentCenterAlongPx(getParentSpanPx())

			-- Wake transparency & scale ONLY (never start a conflicting Position tween!)
			Handle:Wake(true, true)

			-- Press & hold (>= 0.16s) automatically locks into Slide drag mode with tactile feedback!
			holdToken = holdToken + 1
			local myHold = holdToken
			if draggable then
				task.delay(0.16, function()
					if holdToken == myHold and dragging and not Handle.Destroyed and pressMode == "None" then
						holdLockedSlide = true
						enterSlideMode(true)
					end
				end)
			end

			if inputStateConn then
				pcall(function()
					inputStateConn:Disconnect()
				end)
				inputStateConn = nil
			end
			pcall(function()
				inputStateConn = input.Changed:Connect(function()
					if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
						finishDrag(Vector2.new(input.Position.X, input.Position.Y))
					end
				end)
			end)
		end
	end)

	local function onInputChanged(input)
		if not dragging or Handle.Destroyed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		handleDragMove(Vector2.new(input.Position.X, input.Position.Y))
	end

	track(UserInputService.InputChanged, onInputChanged)
	track(HitArea.InputChanged, onInputChanged)

	track(UserInputService.InputEnded, function(input)
		if not dragging or Handle.Destroyed then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		finishDrag(Vector2.new(input.Position.X, input.Position.Y))
	end)

	function Handle:Destroy()
		if Handle.Destroyed then
			return
		end
		Handle.Destroyed = true
		holdToken = holdToken + 1
		cancelIdle()
		cancelPosTween()
		if inputStateConn then
			pcall(function()
				inputStateConn:Disconnect()
			end)
			inputStateConn = nil
		end
		if themeConn then
			pcall(themeConn)
			themeConn = nil
		end
		for i = #CurveAssets.Listeners, 1, -1 do
			if CurveAssets.Listeners[i] == onCurvesReady then
				table.remove(CurveAssets.Listeners, i)
				break
			end
		end
		for _, c in ipairs(Connections) do
			if c and c.Disconnect then
				pcall(function()
					c:Disconnect()
				end)
			end
		end
		table.clear(Connections)
		if Root and Root.Parent then
			Root:Destroy()
		end
	end

	return Handle
end

return EdgeHandle
