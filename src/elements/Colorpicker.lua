local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))
local Players = cloneref(game:GetService("Players"))
local HttpService = cloneref(game:GetService("HttpService"))

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer and LocalPlayer:GetMouse()

local CreateButton = require("../components/ui/Button").New
local FrostedGlass = require("../components/ui/FrostedGlass")

local Element = {
	UICorner = 99,
}

-- =========================================================================
-- EXACT HUE-SYNCHRONIZED 45-DEGREE TRIANGLE + 360-DEGREE HUE RING GEOMETRY
--   Matches assets/colorwheel_ring.png, colortriangle_hue.png & shade.png
--   When Hue changes, the inscribed 45° triangle rotates smoothly by (H * 360°)
--   so its Pure-Hue corner ALWAYS points directly at the active Hue knob!
-- =========================================================================
local R_IN = 0.376
local R_OUT = 0.482
local R_MID = (R_IN + R_OUT) * 0.5
local R_TRI = 0.348

local ANG_C = math.rad(-45)  -- Base Pure Hue vertex at 45° upper-right (H = 0)
local ANG_W = math.rad(-165) -- Base Pure White vertex
local ANG_B = math.rad(75)   -- Base Pure Black vertex

local VC_X = 0.5 + R_TRI * math.cos(ANG_C)
local VC_Y = 0.5 + R_TRI * math.sin(ANG_C)
local VW_X = 0.5 + R_TRI * math.cos(ANG_W)
local VW_Y = 0.5 + R_TRI * math.sin(ANG_W)
local VB_X = 0.5 + R_TRI * math.cos(ANG_B)
local VB_Y = 0.5 + R_TRI * math.sin(ANG_B)

local TRI_DET = (VW_Y - VB_Y) * (VC_X - VB_X) + (VB_X - VW_X) * (VC_Y - VB_Y)

local function rotateAroundCenter(x, y, rad)
	local dx = x - 0.5
	local dy = y - 0.5
	local c = math.cos(rad)
	local s = math.sin(rad)
	return 0.5 + dx * c - dy * s, 0.5 + dx * s + dy * c
end

local function closestOnSegment(px, py, ax, ay, bx, by)
	local bax, bay = bx - ax, by - ay
	local denom = bax * bax + bay * bay
	local t = denom > 1e-9 and math.clamp(((px - ax) * bax + (py - ay) * bay) / denom, 0, 1) or 0
	local qx = ax + bax * t
	local qy = ay + bay * t
	local dx, dy = px - qx, py - qy
	return qx, qy, dx * dx + dy * dy
end

local function triangleBarycentric(px, py)
	local wC = ((VW_Y - VB_Y) * (px - VB_X) + (VB_X - VW_X) * (py - VB_Y)) / TRI_DET
	local wW = ((VB_Y - VC_Y) * (px - VB_X) + (VC_X - VB_X) * (py - VB_Y)) / TRI_DET
	local wB = 1 - wC - wW
	return wC, wW, wB
end

-- Inverse: normalized pointer (px, py) at current Hue -> exact clamped (S, V)
local function pointToTriangleSV(px, py, hue)
	local rot = (hue or 0) * (math.pi * 2)
	local ux, uy = rotateAroundCenter(px, py, -rot)
	local wC, wW, wB = triangleBarycentric(ux, uy)
	if wC < 0 or wW < 0 or wB < 0 then
		local q1x, q1y, d1 = closestOnSegment(ux, uy, VC_X, VC_Y, VW_X, VW_Y)
		local q2x, q2y, d2 = closestOnSegment(ux, uy, VW_X, VW_Y, VB_X, VB_Y)
		local q3x, q3y, d3 = closestOnSegment(ux, uy, VB_X, VB_Y, VC_X, VC_Y)
		local qx, qy = q1x, q1y
		local best = d1
		if d2 < best then
			qx, qy, best = q2x, q2y, d2
		end
		if d3 < best then
			qx, qy = q3x, q3y
		end
		wC, wW, wB = triangleBarycentric(qx, qy)
	end

	wC = math.max(0, wC)
	wW = math.max(0, wW)
	wB = math.max(0, wB)
	local sum = wC + wW + wB
	if sum > 1e-6 then
		wC /= sum
		wW /= sum
		wB /= sum
	end

	local V = math.clamp(wC + wW, 0, 1)
	local S = V > 1e-5 and math.clamp(wC / V, 0, 1) or 0
	return S, V
end

-- Forward: (S, V, Hue) -> exact rotated normalized (x, y) inside the live triangle
local function svToTriangleXY(S, V, hue)
	local wC = V * S
	local wW = V * (1 - S)
	local wB = 1 - V
	local ux = wC * VC_X + wW * VW_X + wB * VB_X
	local uy = wC * VC_Y + wW * VW_Y + wB * VB_Y
	local rot = (hue or 0) * (math.pi * 2)
	return rotateAroundCenter(ux, uy, rot)
end

local function hueToRingXY(H)
	local ang = ANG_C + (H % 1) * (math.pi * 2)
	return 0.5 + R_MID * math.cos(ang), 0.5 + R_MID * math.sin(ang)
end

local function xyToRingHue(nx, ny)
	local ang = math.atan2(ny - 0.5, nx - 0.5)
	return ((ang - ANG_C) / (math.pi * 2)) % 1
end

Element._PointToTriangleSV = pointToTriangleSV
Element._SVToTriangleXY = svToTriangleXY
Element._HueToRingXY = hueToRingXY
Element._XYToRingHue = xyToRingHue

local DEFAULT_SAVED_COLORS = {
	"#0A84FF",
	"#30D158",
	"#FF453A",
	"#BF5AF2",
	"#FF9F0A",
}

local MAC_SYSTEM_PALETTE = {
	"#FF3B30", "#FF9500", "#FFCC00", "#34C759", "#00C7BE", "#32ADE6", "#007AFF",
	"#5856D6", "#AF52DE", "#FF2D55", "#A2845E", "#FFFFFF", "#8E8E93", "#1C1C1E",
}

local MAX_SAVED_SLOTS = 9
local MAX_SAVED_COLORS = MAX_SAVED_SLOTS - 1

local ActiveSlider = nil

local function ToRGB(color)
	return {
		R = math.floor(color.R * 255 + 0.5),
		G = math.floor(color.G * 255 + 0.5),
		B = math.floor(color.B * 255 + 0.5),
	}
end

local function isLightTheme()
	if Creator.IsThemeDark then
		return not Creator.IsThemeDark(Creator.Theme)
	end
	local name = string.lower(tostring(Creator.Theme or ""))
	return string.find(name, "light", 1, true) ~= nil
end

local function getPaletteIconContrastColor(color, transparency)
	local col = typeof(color) == "Color3" and color or Color3.new(1, 1, 1)
	local t = math.clamp(tonumber(transparency) or 0, 0, 1)
	local bg = isLightTheme() and Color3.fromHex("#FFFFFF") or Color3.fromHex("#26272B")
	local r = col.R * (1 - t) + bg.R * t
	local g = col.G * (1 - t) + bg.G * t
	local b = col.B * (1 - t) + bg.B * t
	local lum = 0.299 * r + 0.587 * g + 0.114 * b
	return lum > 0.56 and Color3.fromHex("#111216") or Color3.fromHex("#FFFFFF")
end

local function preloadWheelTriAssets()
	FrostedGlass.GetAsset("colorwheel_ring")
	FrostedGlass.GetAsset("colortriangle_hue")
	FrostedGlass.GetAsset("colortriangle_shade")
end

local function colorsNearlyEqual(a, b)
	return math.abs(a.R - b.R) < 0.004 and math.abs(a.G - b.G) < 0.004 and math.abs(a.B - b.B) < 0.004
end

local function getSavedColorsPath(Window)
	local folder = (Window and Window.Folder and Window.Folder ~= "" and Window.Folder) or "WindUI"
	return folder .. "/saved_colors.json", folder
end

local function loadSavedColors(WindUI, Window)
	if WindUI and typeof(WindUI._SavedColors) == "table" then
		return WindUI._SavedColors
	end

	local list = nil
	if typeof(isfile) == "function" and typeof(readfile) == "function" then
		local path = getSavedColorsPath(Window)
		local ok, decoded = pcall(function()
			if isfile(path) then
				return HttpService:JSONDecode(readfile(path))
			end
			return nil
		end)
		if ok and typeof(decoded) == "table" then
			local cleaned = {}
			for _, hex in ipairs(decoded) do
				if typeof(hex) == "string" then
					local valid = pcall(Color3.fromHex, hex)
					if valid then
						local normalized = "#" .. Color3.fromHex(hex):ToHex():upper()
						table.insert(cleaned, normalized)
						if #cleaned >= MAX_SAVED_COLORS then
							break
						end
					end
				end
			end
			list = cleaned
		end
	end

	if not list then
		list = {}
		for _, hex in ipairs(DEFAULT_SAVED_COLORS) do
			table.insert(list, hex)
		end
	end

	if WindUI then
		WindUI._SavedColors = list
	end
	return list
end

local function persistSavedColors(WindUI, Window, list)
	if WindUI then
		WindUI._SavedColors = list
	end
	if typeof(writefile) == "function" then
		local path, folder = getSavedColorsPath(Window)
		pcall(function()
			if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder(folder) then
				makefolder(folder)
			end
			writefile(path, HttpService:JSONEncode(list))
		end)
	end
end

local function createMacThumb(initialX, sizePx)
	local sz = sizePx or 14
	return New("Frame", {
		Name = "Thumb",
		Size = UDim2.fromOffset(sz, sz),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(initialX or 0, 0, 0.5, 0),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BorderSizePixel = 0,
		ZIndex = 6,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIStroke", {
			Thickness = 1.1,
			Color = Color3.fromHex("#000000"),
			Transparency = 0.62,
		}),
	})
end

-- =========================================================================
-- MODE 1: HUE-SYNCHRONIZED 360° RING + ROTATING 45° SV TRIANGLE
--   Triangle pure-Hue vertex ALWAYS points directly at the Hue ring knob!
-- =========================================================================
local function buildWheelMode(parent, Colorpicker, Connections, beginDrag, getPointerPos, wheelSz)
	local WheelGroup = New("Frame", {
		Name = "WheelGroup",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = true,
		ZIndex = 5,
		Parent = parent,
	})

	local WHEEL_SZ = wheelSz or 158
	local WheelStage = New("Frame", {
		Name = "WheelStage",
		Size = UDim2.fromOffset(WHEEL_SZ, WHEEL_SZ),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Active = true,
		Visible = false,
		ZIndex = 5,
		Parent = WheelGroup,
	})

	local RingImg = New("ImageLabel", {
		Name = "HueRing",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = "",
		ZIndex = 6,
		Parent = WheelStage,
	})

	local initRotDeg = (Colorpicker.Hue % 1) * 360

	local TriHueImg = New("ImageLabel", {
		Name = "Triangle45Hue",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = initRotDeg,
		BackgroundTransparency = 1,
		Image = "",
		ImageColor3 = Color3.fromHSV(Colorpicker.Hue, 1, 1),
		ZIndex = 7,
		Parent = WheelStage,
	})

	local TriShadeImg = New("ImageLabel", {
		Name = "Triangle45Shade",
		Size = UDim2.fromScale(1, 1),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = initRotDeg,
		BackgroundTransparency = 1,
		Image = "",
		ImageColor3 = Color3.new(1, 1, 1),
		ZIndex = 8,
		Parent = WheelStage,
	})

	local hInitX, hInitY = hueToRingXY(Colorpicker.Hue)
	local RingCursor = New("Frame", {
		Name = "HueRingCursor",
		Size = UDim2.fromOffset(14, 14),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(hInitX, hInitY),
		BackgroundColor3 = Color3.fromHSV(Colorpicker.Hue, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 10,
		Parent = WheelStage,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIStroke", { Thickness = 2.2, Color = Color3.new(1, 1, 1), Transparency = 0 }),
		New("Frame", {
			Size = UDim2.new(1, 4, 1, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(0, 0, 0), Transparency = 0.55 }),
		}),
	})

	local tInitX, tInitY = svToTriangleXY(Colorpicker.Sat, Colorpicker.Vib, Colorpicker.Hue)
	local TriCursor = New("Frame", {
		Name = "TriangleSVCursor",
		Size = UDim2.fromOffset(13, 13),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(tInitX, tInitY),
		BackgroundColor3 = Colorpicker.Default,
		BorderSizePixel = 0,
		ZIndex = 11,
		Parent = WheelStage,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1), Transparency = 0 }),
		New("Frame", {
			Size = UDim2.new(1, 4, 1, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", { Thickness = 1, Color = Color3.new(0, 0, 0), Transparency = 0.58 }),
		}),
	})

	-- Offline fallback spectrum
	local FallbackStage = New("Frame", {
		Name = "FallbackSpectrumStage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = true,
		ZIndex = 5,
		Parent = WheelGroup,
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			Padding = UDim.new(0, 8),
			SortOrder = "LayoutOrder",
		}),
	})

	local SatCursor = New("Frame", {
		Size = UDim2.fromOffset(12, 12),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(Colorpicker.Sat, 0, 1 - Colorpicker.Vib, 0),
		BackgroundColor3 = Colorpicker.Default,
		BorderSizePixel = 0,
		ZIndex = 7,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1) }),
	})

	local FallbackSatMap = New("ImageLabel", {
		Name = "Spectrum",
		Size = UDim2.new(1, 0, 0, 134),
		Image = "rbxassetid://4155801252",
		BackgroundColor3 = Color3.fromHSV(Colorpicker.Hue, 1, 1),
		BorderSizePixel = 0,
		Active = true,
		LayoutOrder = 1,
		Parent = FallbackStage,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 8) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.84,
			ThemeTag = { Color = "Outline" },
		}),
		SatCursor,
	})

	local seq = {}
	for i = 0, 10 do
		local t = i / 10
		table.insert(seq, ColorSequenceKeypoint.new(t, Color3.fromHSV(t, 1, 1)))
	end
	local FallbackHueThumb = createMacThumb(Colorpicker.Hue, 14)
	local FallbackHueRow = New("Frame", {
		Name = "FallbackHueRow",
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Active = true,
		LayoutOrder = 2,
		Parent = FallbackStage,
	}, {
		New("Frame", {
			Size = UDim2.new(1, 0, 0, 8),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIGradient", { Color = ColorSequence.new(seq), Rotation = 0 }),
		}),
		New("Frame", {
			Name = "ThumbRail",
			Size = UDim2.new(1, -14, 1, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			FallbackHueThumb,
		}),
	})

	Colorpicker.UIElements.SatVibMap = FallbackSatMap
	Colorpicker.UIElements.WheelStage = WheelStage
	Colorpicker.UIElements.Triangle45Hue = TriHueImg
	Colorpicker.UIElements.Triangle45Shade = TriShadeImg

	local loadedFlags = { ring = false, hue = false, shade = false }
	local function checkWheelReady()
		if loadedFlags.ring and loadedFlags.hue and loadedFlags.shade then
			if WheelStage and WheelStage.Parent then
				WheelStage.Visible = true
				FallbackStage.Visible = false
			end
		end
	end

	FrostedGlass.GetAsset("colorwheel_ring", function(id)
		if RingImg and RingImg.Parent then
			RingImg.Image = id
			loadedFlags.ring = true
			checkWheelReady()
		end
	end)
	FrostedGlass.GetAsset("colortriangle_hue", function(id)
		if TriHueImg and TriHueImg.Parent then
			TriHueImg.Image = id
			loadedFlags.hue = true
			checkWheelReady()
		end
	end)
	FrostedGlass.GetAsset("colortriangle_shade", function(id)
		if TriShadeImg and TriShadeImg.Parent then
			TriShadeImg.Image = id
			loadedFlags.shade = true
			checkWheelReady()
		end
	end)

	local function updateHueRing(input)
		local px, py = getPointerPos(input)
		local spanX = math.max(WheelStage.AbsoluteSize.X, 1)
		local spanY = math.max(WheelStage.AbsoluteSize.Y, 1)
		local nx = (px - WheelStage.AbsolutePosition.X) / spanX
		local ny = (py - WheelStage.AbsolutePosition.Y) / spanY
		Colorpicker.Hue = xyToRingHue(nx, ny)
		Colorpicker:Update()
	end

	local function updateTriSV(input)
		local px, py = getPointerPos(input)
		local spanX = math.max(WheelStage.AbsoluteSize.X, 1)
		local spanY = math.max(WheelStage.AbsoluteSize.Y, 1)
		local nx = (px - WheelStage.AbsolutePosition.X) / spanX
		local ny = (py - WheelStage.AbsolutePosition.Y) / spanY
		local s, v = pointToTriangleSV(nx, ny, Colorpicker.Hue)
		Colorpicker.Sat = s
		Colorpicker.Vib = v
		Colorpicker:Update()
	end

	local function updateFallbackSatVib(input)
		local px, py = getPointerPos(input)
		local spanX = math.max(FallbackSatMap.AbsoluteSize.X, 1)
		local spanY = math.max(FallbackSatMap.AbsoluteSize.Y, 1)
		Colorpicker.Sat = math.clamp((px - FallbackSatMap.AbsolutePosition.X) / spanX, 0, 1)
		Colorpicker.Vib = 1 - math.clamp((py - FallbackSatMap.AbsolutePosition.Y) / spanY, 0, 1)
		Colorpicker:Update()
	end

	local function updateFallbackHue(input)
		local px = getPointerPos(input)
		local rail = FallbackHueRow.ThumbRail
		local spanX = math.max(rail.AbsoluteSize.X, 1)
		Colorpicker.Hue = math.clamp((px - rail.AbsolutePosition.X) / spanX, 0, 1)
		Colorpicker:Update()
	end

	table.insert(Connections, WheelStage.InputBegan:Connect(function(input)
		local px, py = getPointerPos(input)
		local spanX = math.max(WheelStage.AbsoluteSize.X, 1)
		local spanY = math.max(WheelStage.AbsoluteSize.Y, 1)
		local nx = (px - WheelStage.AbsolutePosition.X) / spanX
		local ny = (py - WheelStage.AbsolutePosition.Y) / spanY
		local dist = math.sqrt((nx - 0.5) ^ 2 + (ny - 0.5) ^ 2)
		if dist >= R_IN - 0.015 then
			beginDrag("HueRing", input, updateHueRing)
		else
			beginDrag("TriSV", input, updateTriSV)
		end
	end))

	table.insert(Connections, FallbackSatMap.InputBegan:Connect(function(input)
		beginDrag("FallbackSatVib", input, updateFallbackSatVib)
	end))
	table.insert(Connections, FallbackHueRow.InputBegan:Connect(function(input)
		beginDrag("FallbackHue", input, updateFallbackHue)
	end))

	return {
		Group = WheelGroup,
		UpdateHueRing = updateHueRing,
		UpdateTriSV = updateTriSV,
		UpdateFallbackSatVib = updateFallbackSatVib,
		UpdateFallbackHue = updateFallbackHue,
		SyncVisuals = function(Hue, Sat, Vib, currentColor, pureHue)
			-- Synchronize triangle rotation in lockstep with Hue ring knob!
			local rotDeg = (Hue % 1) * 360
			TriHueImg.Rotation = rotDeg
			TriShadeImg.Rotation = rotDeg
			TriHueImg.ImageColor3 = pureHue

			local rx, ry = hueToRingXY(Hue)
			RingCursor.Position = UDim2.fromScale(rx, ry)
			RingCursor.BackgroundColor3 = pureHue

			local tx, ty = svToTriangleXY(Sat, Vib, Hue)
			TriCursor.Position = UDim2.fromScale(tx, ty)
			TriCursor.BackgroundColor3 = currentColor

			FallbackSatMap.BackgroundColor3 = pureHue
			SatCursor.Position = UDim2.new(Sat, 0, 1 - Vib, 0)
			SatCursor.BackgroundColor3 = currentColor
			FallbackHueThumb.Position = UDim2.new(Hue, 0, 0.5, 0)
		end,
	}
end

-- =========================================================================
-- MODE 2: CLEAN APP-GRADE RGB SLIDERS + EDITABLE 0..255 INPUTS
-- =========================================================================
local function buildRgbMode(parent, Colorpicker, Connections, beginDrag, getPointerPos, compact)
	local RgbGroup = New("Frame", {
		Name = "RgbGroup",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 5,
		Parent = parent,
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, compact and 8 or 13),
			SortOrder = "LayoutOrder",
		}),
	})

	local RgbControls = {}
	local function createRgbChannelRow(key, order)
		local thumb = createMacThumb(0, 14)
		local grad = New("UIGradient", {
			Rotation = 0,
			Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.new(1, 1, 1)),
		})

		local boxStroke = New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.85,
			ThemeTag = { Color = "Outline" },
		})

		local numBox = New("TextBox", {
			Name = "Input_" .. key,
			Size = UDim2.new(1, -6, 1, 0),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = "0",
			TextSize = 11,
			TextXAlignment = "Center",
			ClearTextOnFocus = false,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			ThemeTag = { TextColor3 = "Text" },
		})

		local numFrame = New("Frame", {
			Name = "NumFrame_" .. key,
			Size = UDim2.fromOffset(36, 22),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			BorderSizePixel = 0,
			ThemeTag = {
				BackgroundColor3 = "LabelBackground",
				BackgroundTransparency = "LabelBackgroundTransparency",
			},
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			boxStroke,
			numBox,
		})

		local rail = New("Frame", {
			Name = "ThumbRail",
			Size = UDim2.new(1, -14, 1, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			thumb,
		})

		local sliderArea = New("Frame", {
			Name = "Slider_" .. key,
			Size = UDim2.new(1, -60, 0, 22),
			Position = UDim2.fromOffset(18, 0),
			BackgroundTransparency = 1,
			Active = true,
		}, {
			New("Frame", {
				Name = "Track",
				Size = UDim2.new(1, 0, 0, 8),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
			}, {
				New("UICorner", { CornerRadius = UDim.new(1, 0) }),
				grad,
				New("UIStroke", {
					Thickness = 1,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Transparency = 0.82,
					ThemeTag = { Color = "Outline" },
				}),
			}),
			rail,
		})

		New("Frame", {
			Name = "Row_" .. key,
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			LayoutOrder = order,
			Parent = RgbGroup,
		}, {
			New("TextLabel", {
				Size = UDim2.fromOffset(14, 22),
				BackgroundTransparency = 1,
				Text = key,
				TextSize = 11,
				TextTransparency = 0.42,
				TextXAlignment = "Left",
				FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
				ThemeTag = { TextColor3 = "Text" },
			}),
			sliderArea,
			numFrame,
		})

		table.insert(Connections, numBox.Focused:Connect(function()
			local primary = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")
			Tween(boxStroke, 0.12, { Color = primary, Transparency = 0.25 }):Play()
		end))
		table.insert(Connections, numBox.FocusLost:Connect(function()
			local outline = Creator.GetThemeProperty("Outline", Creator.Theme) or Color3.new(1, 1, 1)
			Tween(boxStroke, 0.14, { Color = outline, Transparency = 0.85 }):Play()
			local parsed = math.clamp(math.floor((tonumber(numBox.Text) or 0) + 0.5), 0, 255)
			local rgb = ToRGB(Color3.fromHSV(Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib))
			rgb[key] = parsed
			Colorpicker:SetHSVFromRGB(Color3.fromRGB(rgb.R, rgb.G, rgb.B))
			Colorpicker:Update()
		end))

		RgbControls[key] = {
			Slider = sliderArea,
			Rail = rail,
			Thumb = thumb,
			Gradient = grad,
			Box = numBox,
		}
	end

	createRgbChannelRow("R", 1)
	createRgbChannelRow("G", 2)
	createRgbChannelRow("B", 3)

	local RgbSummaryText = New("TextLabel", {
		Name = "RgbSummary",
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = "H 0°  ·  S 0%  ·  V 100%",
		TextSize = 10,
		TextTransparency = 0.48,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		LayoutOrder = 4,
		ThemeTag = { TextColor3 = "Text" },
		Parent = RgbGroup,
	})

	local function updateRgbChannel(channelKey, input)
		local ctrl = RgbControls[channelKey]
		if not ctrl then
			return
		end
		local px = getPointerPos(input)
		local spanX = math.max(ctrl.Rail.AbsoluteSize.X, 1)
		local ratio = math.clamp((px - ctrl.Rail.AbsolutePosition.X) / spanX, 0, 1)
		local rgb = ToRGB(Color3.fromHSV(Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib))
		rgb[channelKey] = math.floor(ratio * 255 + 0.5)
		Colorpicker:SetHSVFromRGB(Color3.fromRGB(rgb.R, rgb.G, rgb.B))
		Colorpicker:Update()
	end

	for _, key in ipairs({ "R", "G", "B" }) do
		table.insert(Connections, RgbControls[key].Slider.InputBegan:Connect(function(input)
			beginDrag("RGB_" .. key, input, function(inp)
				updateRgbChannel(key, inp)
			end)
		end))
	end

	return {
		Group = RgbGroup,
		Controls = RgbControls,
		UpdateChannel = updateRgbChannel,
		SyncVisuals = function(Hue, Sat, Vib, currentColor)
			local rgb = ToRGB(currentColor)
			RgbControls.R.Thumb.Position = UDim2.new(rgb.R / 255, 0, 0.5, 0)
			RgbControls.R.Box.Text = tostring(rgb.R)
			RgbControls.R.Gradient.Color = ColorSequence.new(
				Color3.fromRGB(0, rgb.G, rgb.B),
				Color3.fromRGB(255, rgb.G, rgb.B)
			)

			RgbControls.G.Thumb.Position = UDim2.new(rgb.G / 255, 0, 0.5, 0)
			RgbControls.G.Box.Text = tostring(rgb.G)
			RgbControls.G.Gradient.Color = ColorSequence.new(
				Color3.fromRGB(rgb.R, 0, rgb.B),
				Color3.fromRGB(rgb.R, 255, rgb.B)
			)

			RgbControls.B.Thumb.Position = UDim2.new(rgb.B / 255, 0, 0.5, 0)
			RgbControls.B.Box.Text = tostring(rgb.B)
			RgbControls.B.Gradient.Color = ColorSequence.new(
				Color3.fromRGB(rgb.R, rgb.G, 0),
				Color3.fromRGB(rgb.R, rgb.G, 255)
			)

			RgbSummaryText.Text = string.format(
				"H %d°  ·  S %d%%  ·  V %d%%",
				math.floor(Hue * 360 + 0.5),
				math.floor(Sat * 100 + 0.5),
				math.floor(Vib * 100 + 0.5)
			)
		end,
	}
end

-- =========================================================================
-- MODE 3: CLEAN LIVE HARMONIES + MACOS SYSTEM SWATCHES
-- =========================================================================
local function buildPaletteMode(parent, Colorpicker, Connections)
	local PaletteGroup = New("Frame", {
		Name = "PaletteGroup",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 5,
		Parent = parent,
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 8),
			SortOrder = "LayoutOrder",
		}),
	})

	New("TextLabel", {
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundTransparency = 1,
		Text = "Harmonies",
		TextSize = 10,
		TextXAlignment = "Left",
		TextTransparency = 0.46,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		LayoutOrder = 1,
		ThemeTag = { TextColor3 = "Text" },
		Parent = PaletteGroup,
	})

	local HarmonyRow = New("Frame", {
		Name = "HarmonyRow",
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = PaletteGroup,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			HorizontalAlignment = "Center",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 6),
			SortOrder = "LayoutOrder",
		}),
	})

	local harmonyDefs = {
		{ Name = "Comp", Calc = function(h, s, v) return Color3.fromHSV((h + 0.5) % 1, s, v) end },
		{ Name = "Ana-", Calc = function(h, s, v) return Color3.fromHSV((h - 1 / 12) % 1, s, v) end },
		{ Name = "Ana+", Calc = function(h, s, v) return Color3.fromHSV((h + 1 / 12) % 1, s, v) end },
		{ Name = "Tint", Calc = function(h, s, v) return Color3.fromHSV(h, math.clamp(s * 0.55, 0, 1), math.clamp(v + (1 - v) * 0.45, 0, 1)) end },
		{ Name = "Shade", Calc = function(h, s, v) return Color3.fromHSV(h, math.clamp(s * 1.08, 0, 1), math.clamp(v * 0.62, 0, 1)) end },
	}

	local harmonyButtons = {}
	for i, def in ipairs(harmonyDefs) do
		local sc = New("UIScale", { Scale = 1 })
		local swatch = New("Frame", {
			Name = "Swatch",
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = 0.80,
				ThemeTag = { Color = "Outline" },
			}),
		})

		local btn = New("TextButton", {
			Name = "Harmony_" .. def.Name,
			Size = UDim2.fromOffset(41, 38),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = i,
			Parent = HarmonyRow,
		}, {
			sc,
			swatch,
			New("TextLabel", {
				Size = UDim2.new(1, 0, 0, 12),
				Position = UDim2.fromOffset(0, 25),
				BackgroundTransparency = 1,
				Text = def.Name,
				TextSize = 9,
				TextTransparency = 0.45,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				ThemeTag = { TextColor3 = "Text" },
			}),
		})

		local entry = { Def = def, Swatch = swatch, Current = Color3.new(1, 1, 1) }
		table.insert(harmonyButtons, entry)

		table.insert(Connections, btn.MouseEnter:Connect(function()
			Tween(sc, 0.1, { Scale = 1.06 }):Play()
		end))
		table.insert(Connections, btn.MouseLeave:Connect(function()
			Tween(sc, 0.1, { Scale = 1 }):Play()
		end))
		table.insert(Connections, btn.MouseButton1Click:Connect(function()
			Colorpicker:SetHSVFromRGB(entry.Current)
			Colorpicker:Update()
		end))
	end

	New("TextLabel", {
		Size = UDim2.new(1, 0, 0, 12),
		BackgroundTransparency = 1,
		Text = "System",
		TextSize = 10,
		TextXAlignment = "Left",
		TextTransparency = 0.46,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		LayoutOrder = 3,
		ThemeTag = { TextColor3 = "Text" },
		Parent = PaletteGroup,
	})

	local GridFrame = New("Frame", {
		Name = "SystemGrid",
		Size = UDim2.new(1, 0, 0, 62),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Parent = PaletteGroup,
	}, {
		New("UIGridLayout", {
			CellSize = UDim2.fromOffset(28, 28),
			CellPadding = UDim2.fromOffset(6, 6),
			HorizontalAlignment = "Center",
			SortOrder = "LayoutOrder",
		}),
	})

	for idx, hex in ipairs(MAC_SYSTEM_PALETTE) do
		local col = Color3.fromHex(hex)
		local sc = New("UIScale", { Scale = 1 })
		local sw = New("TextButton", {
			Name = "SysSwatch_" .. tostring(idx),
			BackgroundColor3 = col,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = idx,
			Parent = GridFrame,
		}, {
			sc,
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = 0.80,
				ThemeTag = { Color = "Outline" },
			}),
		})
		table.insert(Connections, sw.MouseEnter:Connect(function()
			Tween(sc, 0.1, { Scale = 1.1 }):Play()
		end))
		table.insert(Connections, sw.MouseLeave:Connect(function()
			Tween(sc, 0.1, { Scale = 1 }):Play()
		end))
		table.insert(Connections, sw.MouseButton1Click:Connect(function()
			Colorpicker:SetHSVFromRGB(col)
			Colorpicker:Update()
		end))
	end

	return {
		Group = PaletteGroup,
		SyncVisuals = function(Hue, Sat, Vib)
			for _, entry in ipairs(harmonyButtons) do
				local c = entry.Def.Calc(Hue, Sat, Vib)
				entry.Current = c
				entry.Swatch.BackgroundColor3 = c
			end
		end,
	}
end

-- =========================================================================
-- MAIN PRO COLORPICKER DIALOG
--   1. MainContainer width explicitly locked to 256px (AutomaticSize = "Y" ONLY!)
--      -> ZERO right-edge width desync!
--   2. Rotating 45° Triangle synced in lockstep with Hue Ring knob!
--   3. Unified Corner-99 pill controls + live row swatch preview!
-- =========================================================================
function Element:Colorpicker(Config, Window, WindUI, OnApply, OnLivePreview)
	preloadWheelTriAssets()

	local initialColor = Config.Value or Config.Default or Color3.new(1, 1, 1)
	local initialTransparency = Config.Transparency

	local Colorpicker = {
		__type = "Colorpicker",
		Title = Config.Title or "Colors",
		Desc = Config.Desc,
		Default = initialColor,
		Callback = Config.Callback,
		Transparency = initialTransparency,
		UIElements = Config.UIElements or {},
	}

	local Connections = {}
	local IsTransparency = Colorpicker.Transparency ~= nil
	local CurInput = WindUI.GenerateGUID()
	local cleanedUp = false
	local currentMode = "Wheel" -- "Wheel" | "RGB" | "Palette"
	local isPicking = false
	local pickOverlay = nil
	local pickConnections = {}

	local savedColors = loadSavedColors(WindUI, Window)

	function Colorpicker:SetHSVFromRGB(Color)
		local H, S, V = Color3.toHSV(Color)
		Colorpicker.Hue = H
		Colorpicker.Sat = S
		Colorpicker.Vib = V
	end

	Colorpicker:SetHSVFromRGB(Colorpicker.Default)

	local ColorpickerModule = require("../components/window/Dialog")
	local ColorpickerFrame = ColorpickerModule.Create(nil, "Dialog", Window, WindUI, Window.UIElements.Main.Main)
	Colorpicker.ColorpickerFrame = ColorpickerFrame

	-- Explicitly lock MainContainer & Main width to 256px BEFORE adding glass layers!
	-- On compact mobile viewports (e.g. 844x390 Phone where WinMain is ~272px tall),
	-- tighten vertical rhythm so the entire Colorpicker + Cancel/Apply fits without clipping!
	local hostMain = Window and Window.UIElements and Window.UIElements.Main and Window.UIElements.Main.Main
	local camVP = workspace and workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize
	local liveUiScale = math.max((Creator.GetLiveScale and Creator.GetLiveScale()) or 1, 0.1)
	local hostLogicalH = (hostMain and hostMain.AbsoluteSize.Y > 40) and (hostMain.AbsoluteSize.Y / liveUiScale)
		or (camVP and camVP.Y > 0 and camVP.Y or 720)
	local compactDialog = hostLogicalH < 355 or (camVP ~= nil and camVP.Y > 0 and camVP.Y <= 440)

	local panelWidth = 256
	local innerPad = compactDialog and 8 or 12
	local rowGap = compactDialog and 5 or 8
	local pickerBodyH = compactDialog and 118 or 160
	local wheelSizePx = compactDialog and 116 or 158
	local contentWidth = panelWidth - (innerPad * 2)

	local mainContainer = ColorpickerFrame.UIElements.MainContainer
	mainContainer.AutomaticSize = Enum.AutomaticSize.Y
	mainContainer.Size = UDim2.new(0, panelWidth, 0, 0)

	ColorpickerFrame.UIElements.Main.AutomaticSize = Enum.AutomaticSize.Y
	ColorpickerFrame.UIElements.Main.Size = UDim2.new(1, 0, 0, 0)

	local existingPad = ColorpickerFrame.UIElements.Main:FindFirstChildOfClass("UIPadding")
	if existingPad then
		existingPad.PaddingTop = UDim.new(0, innerPad)
		existingPad.PaddingBottom = UDim.new(0, innerPad)
		existingPad.PaddingLeft = UDim.new(0, innerPad)
		existingPad.PaddingRight = UDim.new(0, innerPad)
	end

	local mainCorner = mainContainer:FindFirstChildOfClass("UICorner")
	if mainCorner then
		mainCorner.CornerRadius = UDim.new(0, 14)
	end
	local oldStroke = mainContainer:FindFirstChildOfClass("UIStroke")
	if oldStroke then
		oldStroke:Destroy()
	end

	local DialogStroke = New("UIStroke", {
		Name = "DialogStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.fromHex("#FFFFFF"),
		Transparency = 0.85,
		Parent = mainContainer,
	})

	local function syncDialogTheme()
		if cleanedUp or not mainContainer or not mainContainer.Parent then
			return
		end
		local l = isLightTheme()
		if l then
			mainContainer.BackgroundColor3 = Color3.fromHex("#FFFFFF")
		else
			mainContainer.BackgroundColor3 = Creator.GetThemeProperty("DialogBackground", Creator.Theme)
				or Creator.GetThemeProperty("Dialog", Creator.Theme)
				or Color3.fromHex("#1C1D22")
		end
		DialogStroke.Color = l and Color3.fromHex("#D0D4DF") or Color3.fromHex("#FFFFFF")
		DialogStroke.Transparency = l and 0.25 or 0.85
	end
	syncDialogTheme()
	if Creator.OnThemeChange then
		table.insert(Connections, Creator:OnThemeChange(syncDialogTheme))
	end

	local dialogShadow = nil
	if ColorpickerFrame.UIElements.FullScreen then
		local fs = ColorpickerFrame.UIElements.FullScreen
		-- Keep FullScreen ClipsDescendants = false so rotated Triangle renders cleanly
		fs.ClipsDescendants = false

		dialogShadow = New("ImageLabel", {
			Name = "DialogShadow",
			Size = UDim2.fromOffset(panelWidth + 34, 330),
			Position = UDim2.new(0.5, 0, 0.5, 7),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Image = "rbxassetid://8992230677",
			ImageColor3 = Color3.new(0, 0, 0),
			ImageTransparency = 1,
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Rect.new(99, 99, 99, 99),
			ZIndex = 9998,
			Parent = fs,
		})

		local function syncShadowBounds()
			if not dialogShadow or not dialogShadow.Parent or not mainContainer or not mainContainer.Parent then
				return
			end
			local s = mainContainer.AbsoluteSize
			if s.X > 0 and s.Y > 0 then
				local liveScale = (Creator.GetLiveScale and Creator.GetLiveScale()) or 1
				dialogShadow.Size = UDim2.fromOffset(
					math.floor(s.X / math.max(liveScale, 0.1) + 34),
					math.floor(s.Y / math.max(liveScale, 0.1) + 34)
				)
			end
		end
		table.insert(Connections, mainContainer:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncShadowBounds))
	end

	local origDialogOpen = ColorpickerFrame.Open
	function ColorpickerFrame:Open()
		origDialogOpen(self)
		task.defer(function()
			if not cleanedUp and mainContainer and mainContainer.Parent then
				Tween(DialogStroke, 0.16, { Transparency = isLightTheme() and 0.25 or 0.85 }):Play()
				if dialogShadow and dialogShadow.Parent then
					Tween(dialogShadow, 0.18, { ImageTransparency = isLightTheme() and 0.78 or 0.54 }):Play()
				end
			end
		end)
	end
	local origDialogClose = ColorpickerFrame.Close
	function ColorpickerFrame:Close()
		Tween(DialogStroke, 0.12, { Transparency = 1 }):Play()
		if dialogShadow and dialogShadow.Parent then
			Tween(dialogShadow, 0.12, { ImageTransparency = 1 }):Play()
		end
		return origDialogClose(self)
	end

	New("UIListLayout", {
		FillDirection = "Vertical",
		Padding = UDim.new(0, rowGap),
		SortOrder = "LayoutOrder",
		Parent = ColorpickerFrame.UIElements.Main,
	})

	local function stopEyedropper(restorePanel)
		isPicking = false
		for _, c in next, pickConnections do
			pcall(function() c:Disconnect() end)
		end
		pickConnections = {}
		if pickOverlay then
			pcall(function() pickOverlay:Destroy() end)
			pickOverlay = nil
		end
		if restorePanel and not cleanedUp then
			if ColorpickerFrame.UIElements.FullScreen then
				ColorpickerFrame.UIElements.FullScreen.BackgroundTransparency = 0.5
				ColorpickerFrame.UIElements.FullScreen.Active = true
			end
			if ColorpickerFrame.UIElements.MainContainer then
				ColorpickerFrame.UIElements.MainContainer.Visible = true
			end
			if dialogShadow then
				dialogShadow.Visible = true
			end
		end
	end

	local function cleanup()
		if cleanedUp then
			return
		end
		cleanedUp = true
		stopEyedropper(false)
		Config.IsShowed = false
		ActiveSlider = nil
		if WindUI.CurrentInput == CurInput then
			WindUI.CurrentInput = nil
		end
		for _, Conn in next, Connections do
			pcall(function() Conn:Disconnect() end)
		end
		Connections = {}
	end

	local function closeCancel()
		if OnLivePreview then
			OnLivePreview(initialColor, initialTransparency)
		end
		cleanup()
		ColorpickerFrame:Close()()
	end

	local function closeApply()
		local finalColor = Color3.fromHSV(Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib)
		local finalTrans = Colorpicker.Transparency
		cleanup()
		ColorpickerFrame:Close()()
		if OnApply then
			OnApply(finalColor, finalTrans)
		end
	end

	if ColorpickerFrame.UIElements.FullScreen then
		table.insert(Connections, ColorpickerFrame.UIElements.FullScreen.Destroying:Connect(cleanup))
	end

	local function getPointerPos(input)
		if input and input.Position then
			return input.Position.X, input.Position.Y
		end
		if Mouse then
			return Mouse.X, Mouse.Y
		end
		return 0, 0
	end

	local function beginDrag(sliderName, input, updater)
		if isPicking then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if WindUI.CurrentInput and WindUI.CurrentInput ~= CurInput then
			return
		end
		WindUI.CurrentInput = CurInput
		if ActiveSlider and ActiveSlider ~= sliderName then
			return
		end
		ActiveSlider = sliderName
		updater(input)
	end

	-- 1. Clean Header: Title + Sleek Pill Segmented Switch [ Wheel | RGB | Swatch ]
	local SEG_W = 40
	local SegThumb = New("Frame", {
		Name = "Thumb",
		Size = UDim2.fromOffset(SEG_W, 17),
		Position = UDim2.fromOffset(2, 2),
		BorderSizePixel = 0,
		ZIndex = 2,
		ThemeTag = {
			BackgroundColor3 = "SegmentedThumb",
			BackgroundTransparency = "SegmentedThumbTransparency",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.85,
			ThemeTag = { Color = "SegmentedThumbBorder" },
		}),
	})

	local function makeSegBtn(name, label, xOff, isDefault)
		return New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(SEG_W, 17),
			Position = UDim2.fromOffset(xOff, 2),
			BackgroundTransparency = 1,
			Text = label,
			TextSize = 10,
			TextTransparency = isDefault and 0 or 0.46,
			FontFace = Font.new(Creator.Font, isDefault and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium),
			AutoButtonColor = false,
			ZIndex = 3,
			ThemeTag = { TextColor3 = "Text" },
		})
	end

	local WheelTabBtn = makeSegBtn("WheelTab", "Wheel", 2, true)
	local RgbTabBtn = makeSegBtn("RgbTab", "RGB", 2 + SEG_W, false)
	local PaletteTabBtn = makeSegBtn("PaletteTab", "Tone", 2 + SEG_W * 2, false)

	local ModeSegmented = New("Frame", {
		Name = "ModeSwitch",
		Size = UDim2.fromOffset(SEG_W * 3 + 4, 21),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BorderSizePixel = 0,
		ThemeTag = {
			BackgroundColor3 = "SegmentedTrack",
			BackgroundTransparency = "SegmentedTrackTransparency",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.86,
			ThemeTag = { Color = "Outline" },
		}),
		SegThumb,
		WheelTabBtn,
		RgbTabBtn,
		PaletteTabBtn,
	})

	local HeaderRow = New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 22),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = ColorpickerFrame.UIElements.Main,
	}, {
		New("TextLabel", {
			Name = "Title",
			Size = UDim2.new(1, -(SEG_W * 3 + 12), 1, 0),
			BackgroundTransparency = 1,
			Text = Colorpicker.Title,
			TextSize = 12,
			TextXAlignment = "Left",
			TextTruncate = "AtEnd",
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			ThemeTag = { TextColor3 = "Text" },
		}),
		ModeSegmented,
	})
	Colorpicker.UIElements.Title = HeaderRow

	-- 2. Fixed-Height Picker Body (responsive: 118px on Phone, 160px on Desktop)
	local PickerBody = New("Frame", {
		Name = "PickerBody",
		Size = UDim2.new(1, 0, 0, pickerBodyH),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = ColorpickerFrame.UIElements.Main,
	})

	local wheelMode = buildWheelMode(PickerBody, Colorpicker, Connections, beginDrag, getPointerPos, wheelSizePx)
	local rgbMode = buildRgbMode(PickerBody, Colorpicker, Connections, beginDrag, getPointerPos, compactDialog)
	local paletteMode = buildPaletteMode(PickerBody, Colorpicker, Connections)

	local function setMode(mode)
		if currentMode == mode then
			return
		end
		currentMode = mode
		wheelMode.Group.Visible = (mode == "Wheel")
		rgbMode.Group.Visible = (mode == "RGB")
		paletteMode.Group.Visible = (mode == "Palette")

		local targetX = (mode == "Wheel" and 2) or (mode == "RGB" and (2 + SEG_W)) or (2 + SEG_W * 2)
		Tween(SegThumb, 0.16, {
			Position = UDim2.fromOffset(targetX, 2),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		local tabs = {
			{ Btn = WheelTabBtn, Key = "Wheel" },
			{ Btn = RgbTabBtn, Key = "RGB" },
			{ Btn = PaletteTabBtn, Key = "Palette" },
		}
		for _, item in ipairs(tabs) do
			local active = (mode == item.Key)
			item.Btn.TextTransparency = active and 0 or 0.46
			item.Btn.FontFace = Font.new(Creator.Font, active and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium)
		end
	end
	Colorpicker.SetMode = function(_, mode)
		setMode(mode)
	end

	table.insert(Connections, WheelTabBtn.MouseButton1Click:Connect(function() setMode("Wheel") end))
	table.insert(Connections, RgbTabBtn.MouseButton1Click:Connect(function() setMode("RGB") end))
	table.insert(Connections, PaletteTabBtn.MouseButton1Click:Connect(function() setMode("Palette") end))

	-- 3. Optional Opacity Slider
	local TransparencySlider, TransparencyDrag, TransparencyColor
	if IsTransparency then
		TransparencyDrag = createMacThumb(1 - (Colorpicker.Transparency or 0), 14)
		TransparencyColor = New("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Colorpicker.Default,
			BorderSizePixel = 0,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIGradient", {
				Rotation = 0,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		})

		TransparencySlider = New("Frame", {
			Name = "AlphaSliderRow",
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Active = true,
			LayoutOrder = 3,
			Parent = ColorpickerFrame.UIElements.Main,
		}, {
			New("Frame", {
				Name = "Track",
				Size = UDim2.new(1, 0, 0, 8),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
			}, {
				New("UICorner", { CornerRadius = UDim.new(1, 0) }),
				New("ImageLabel", {
					Image = "rbxassetid://14204231522",
					ImageTransparency = 0.45,
					ScaleType = Enum.ScaleType.Tile,
					TileSize = UDim2.fromOffset(8, 8),
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
				}, {
					New("UICorner", { CornerRadius = UDim.new(1, 0) }),
				}),
				TransparencyColor,
				New("UIStroke", {
					Thickness = 1,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Transparency = 0.82,
					ThemeTag = { Color = "Outline" },
				}),
			}),
			New("Frame", {
				Name = "ThumbRail",
				Size = UDim2.new(1, -14, 1, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
			}, {
				TransparencyDrag,
			}),
		})
	end

	-- 4. Unified Capsule Controls Row: Rounded Pill Well (with clean original-color dot) + Eyedropper + HEX (+ A%)
	local stripGap = 6
	local wellW = 34
	local pipetteW = 24
	local alphaW = IsTransparency and 46 or 0
	local hexW = contentWidth - wellW - pipetteW - alphaW - (stripGap * (IsTransparency and 3 or 2))

	local ActiveWellFill = New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colorpicker.Default,
		BackgroundTransparency = Colorpicker.Transparency or 0,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
	})

	-- Clean circular original-color revert dot inside the rounded pill (ZERO square clipping artifacts!)
	local OriginalDot = New("Frame", {
		Name = "OriginalDot",
		Size = UDim2.fromOffset(10, 10),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		BackgroundColor3 = initialColor,
		BackgroundTransparency = initialTransparency or 0,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 4,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIStroke", {
			Thickness = 1.2,
			Color = Color3.new(1, 1, 1),
			Transparency = 0.2,
		}),
	})

	local ActiveWellBtn = New("TextButton", {
		Name = "ActiveWell",
		Size = UDim2.fromOffset(wellW, 24),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.74,
			ThemeTag = { Color = "Outline" },
		}),
		New("ImageLabel", {
			Image = "rbxassetid://14204231522",
			ImageTransparency = 0.45,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(8, 8),
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		}),
		ActiveWellFill,
		OriginalDot,
	})

	local PipetteIcon = Creator.Image(
		Creator.Icon("sfsymbols:eyedropper") and "sfsymbols:eyedropper" or "pipette",
		"pipette",
		0,
		(Window and Window.Folder) or "WindUI",
		"Colorpicker",
		true
	)
	PipetteIcon.Size = UDim2.fromOffset(12, 12)
	PipetteIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	PipetteIcon.Position = UDim2.fromScale(0.5, 0.5)

	local PipetteBtn = New("TextButton", {
		Name = "Eyedropper",
		Size = UDim2.fromOffset(pipetteW, 24),
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = 2,
		BackgroundTransparency = 0.91,
		ThemeTag = { BackgroundColor3 = "Outline" },
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.84,
			ThemeTag = { Color = "Outline" },
		}),
		PipetteIcon,
	})

	table.insert(Connections, PipetteBtn.MouseEnter:Connect(function()
		Tween(PipetteBtn, 0.1, { BackgroundTransparency = 0.83 }):Play()
	end))
	table.insert(Connections, PipetteBtn.MouseLeave:Connect(function()
		Tween(PipetteBtn, 0.1, { BackgroundTransparency = 0.91 }):Play()
	end))

	local function makeInlineInput(initialValue, width, order)
		local stroke = New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.84,
			ThemeTag = { Color = "Outline" },
		})

		local tb = New("TextBox", {
			Size = UDim2.new(1, -10, 1, 0),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = tostring(initialValue),
			TextSize = 11,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			TextXAlignment = "Center",
			ClearTextOnFocus = false,
			ClipsDescendants = true,
			ThemeTag = {
				TextColor3 = "Text",
				PlaceholderColor3 = "Placeholder",
			},
		})

		local boxFrame = New("Frame", {
			Size = UDim2.fromOffset(width, 24),
			BorderSizePixel = 0,
			LayoutOrder = order,
			ThemeTag = {
				BackgroundColor3 = "LabelBackground",
				BackgroundTransparency = "LabelBackgroundTransparency",
			},
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			stroke,
			tb,
		})

		table.insert(Connections, tb.Focused:Connect(function()
			local primary = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")
			Tween(stroke, 0.12, { Color = primary, Transparency = 0.25 }):Play()
		end))
		table.insert(Connections, tb.FocusLost:Connect(function()
			local outline = Creator.GetThemeProperty("Outline", Creator.Theme) or Color3.fromHex("#FFFFFF")
			Tween(stroke, 0.14, { Color = outline, Transparency = 0.84 }):Play()
		end))

		return tb, boxFrame
	end

	local HexBox, HexFrame = makeInlineInput("#" .. Colorpicker.Default:ToHex():upper(), hexW, 3)
	local AlphaBox, AlphaFrame
	if IsTransparency then
		AlphaBox, AlphaFrame = makeInlineInput(
			tostring(math.floor((1 - (Colorpicker.Transparency or 0)) * 100 + 0.5)) .. "%",
			alphaW,
			4
		)
	end

	local ControlsStrip = New("Frame", {
		Name = "ControlsStrip",
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Parent = ColorpickerFrame.UIElements.Main,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, stripGap),
			SortOrder = "LayoutOrder",
		}),
		ActiveWellBtn,
		PipetteBtn,
		HexFrame,
		AlphaFrame,
	})
	Colorpicker.UIElements.Inputs = ControlsStrip

	-- 5. Hairline Divider + Refined 9-Slot Saved Colors Shelf (18px circles)
	New("Frame", {
		Name = "SavedDivider",
		Size = UDim2.new(1, 0, 0, 1),
		BorderSizePixel = 0,
		BackgroundTransparency = 0.88,
		LayoutOrder = 5,
		ThemeTag = { BackgroundColor3 = "WindowDivider" },
		Parent = ColorpickerFrame.UIElements.Main,
	})

	local SavedShelf = New("Frame", {
		Name = "SavedShelf",
		Size = UDim2.new(1, 0, 0, 19),
		BackgroundTransparency = 1,
		LayoutOrder = 6,
		Parent = ColorpickerFrame.UIElements.Main,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			HorizontalAlignment = "Center",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 7),
			SortOrder = "LayoutOrder",
		}),
	})

	local shelfConnections = {}
	local function rebuildSavedShelf()
		for _, c in next, shelfConnections do
			pcall(function() c:Disconnect() end)
		end
		shelfConnections = {}

		for _, child in ipairs(SavedShelf:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end

		local filledCount = math.min(#savedColors, MAX_SAVED_COLORS)

		for i = 1, filledCount do
			local hex = savedColors[i]
			local ok, col = pcall(Color3.fromHex, hex)
			if ok and typeof(col) == "Color3" then
				local slotScale = New("UIScale", { Scale = 1 })
				local slotBtn = New("TextButton", {
					Name = "Saved_" .. tostring(i),
					Size = UDim2.fromOffset(18, 18),
					BackgroundColor3 = col,
					BorderSizePixel = 0,
					Text = "",
					AutoButtonColor = false,
					LayoutOrder = i,
					Parent = SavedShelf,
				}, {
					slotScale,
					New("UICorner", { CornerRadius = UDim.new(1, 0) }),
					New("UIStroke", {
						Thickness = 1,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Transparency = 0.80,
						ThemeTag = { Color = "Outline" },
					}),
				})

				local holding = false
				local didLongPress = false

				table.insert(shelfConnections, slotBtn.MouseEnter:Connect(function()
					Tween(slotScale, 0.1, { Scale = 1.12 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end))
				table.insert(shelfConnections, slotBtn.MouseLeave:Connect(function()
					holding = false
					Tween(slotScale, 0.1, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end))
				table.insert(shelfConnections, slotBtn.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
						holding = true
						didLongPress = false
						task.delay(0.45, function()
							if holding and not cleanedUp then
								holding = false
								didLongPress = true
								table.remove(savedColors, i)
								persistSavedColors(WindUI, Window, savedColors)
								rebuildSavedShelf()
							end
						end)
					end
				end))
				table.insert(shelfConnections, slotBtn.InputEnded:Connect(function()
					holding = false
				end))
				table.insert(shelfConnections, slotBtn.MouseButton1Click:Connect(function()
					if didLongPress then
						didLongPress = false
						return
					end
					Colorpicker:SetHSVFromRGB(col)
					Colorpicker:Update()
				end))
				table.insert(shelfConnections, slotBtn.MouseButton2Click:Connect(function()
					table.remove(savedColors, i)
					persistSavedColors(WindUI, Window, savedColors)
					rebuildSavedShelf()
				end))
			end
		end

		local PlusIcon = Creator.Image(
			Creator.Icon("sfsymbols:plus") and "sfsymbols:plus" or "plus",
			"plus",
			0,
			(Window and Window.Folder) or "WindUI",
			"Colorpicker",
			true
		)
		PlusIcon.Size = UDim2.fromOffset(10, 10)
		PlusIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		PlusIcon.Position = UDim2.fromScale(0.5, 0.5)

		local AddBtn = New("TextButton", {
			Name = "SaveColorBtn",
			Size = UDim2.fromOffset(18, 18),
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 0.92,
			LayoutOrder = filledCount + 1,
			ThemeTag = { BackgroundColor3 = "Outline" },
			Parent = SavedShelf,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = 0.84,
				ThemeTag = { Color = "Outline" },
			}),
			PlusIcon,
		})

		table.insert(shelfConnections, AddBtn.MouseEnter:Connect(function()
			Tween(AddBtn, 0.1, { BackgroundTransparency = 0.84 }):Play()
		end))
		table.insert(shelfConnections, AddBtn.MouseLeave:Connect(function()
			Tween(AddBtn, 0.1, { BackgroundTransparency = 0.92 }):Play()
		end))
		table.insert(shelfConnections, AddBtn.MouseButton1Click:Connect(function()
			local currentColor = Color3.fromHSV(Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib)
			local newHex = "#" .. currentColor:ToHex():upper()
			for idx = #savedColors, 1, -1 do
				if savedColors[idx] == newHex then
					table.remove(savedColors, idx)
				end
			end
			table.insert(savedColors, 1, newHex)
			while #savedColors > MAX_SAVED_COLORS do
				table.remove(savedColors)
			end
			persistSavedColors(WindUI, Window, savedColors)
			rebuildSavedShelf()
		end))

		for i = filledCount + 2, MAX_SAVED_SLOTS do
			New("Frame", {
				Name = "EmptySlot_" .. tostring(i),
				Size = UDim2.fromOffset(18, 18),
				BorderSizePixel = 0,
				BackgroundTransparency = 0.96,
				LayoutOrder = i,
				ThemeTag = { BackgroundColor3 = "Outline" },
				Parent = SavedShelf,
			}, {
				New("UICorner", { CornerRadius = UDim.new(1, 0) }),
				New("UIStroke", {
					Thickness = 1,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Transparency = 0.90,
					ThemeTag = { Color = "Outline" },
				}),
			})
		end
	end

	table.insert(Connections, SavedShelf.Destroying:Connect(function()
		for _, c in next, shelfConnections do
			pcall(function() c:Disconnect() end)
		end
		shelfConnections = {}
	end))
	rebuildSavedShelf()

	-- 6. Unified Capsule Action Footer (Cancel + Apply — matching Corner 99 language!)
	local ButtonsContent = New("Frame", {
		Name = "Actions",
		Size = UDim2.new(1, 0, 0, 25),
		BackgroundTransparency = 1,
		LayoutOrder = 7,
		Parent = ColorpickerFrame.UIElements.Main,
	}, {
		New("UIListLayout", {
			Padding = UDim.new(0, 6),
			FillDirection = "Horizontal",
			HorizontalAlignment = "Center",
		}),
	})

	local CancelBtn = CreateButton("Cancel", nil, closeCancel, "Secondary", ButtonsContent, nil, false, 99)
	CancelBtn.Size = UDim2.new(0.5, -3, 1, 0)
	CancelBtn.AutomaticSize = "None"

	local ApplyBtn = CreateButton("Apply", nil, closeApply, "Primary", ButtonsContent, nil, false, 99)
	ApplyBtn.Size = UDim2.new(0.5, -3, 1, 0)
	ApplyBtn.AutomaticSize = "None"

	function Colorpicker:Round(Number, Factor)
		if Factor == 0 then
			return math.floor(Number + 0.5)
		end
		Number = tostring(Number)
		return Number:find("%.") and tonumber(Number:sub(1, Number:find("%.") + Factor)) or Number
	end

	function Colorpicker:Update(color, transparency)
		if color then
			Colorpicker:SetHSVFromRGB(color)
		end
		if transparency ~= nil then
			Colorpicker.Transparency = transparency
		end

		local Hue, Sat, Vib = Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib
		local currentColor = Color3.fromHSV(Hue, Sat, Vib)
		local pureHue = Color3.fromHSV(Hue, 1, 1)

		wheelMode.SyncVisuals(Hue, Sat, Vib, currentColor, pureHue)
		rgbMode.SyncVisuals(Hue, Sat, Vib, currentColor)
		paletteMode.SyncVisuals(Hue, Sat, Vib)

		ActiveWellFill.BackgroundColor3 = currentColor
		HexBox.Text = "#" .. currentColor:ToHex():upper()

		local changed = not colorsNearlyEqual(currentColor, initialColor)
			or (IsTransparency and math.abs((Colorpicker.Transparency or 0) - (initialTransparency or 0)) > 0.01)
		OriginalDot.Visible = changed

		if IsTransparency then
			local t = math.clamp(Colorpicker.Transparency or 0, 0, 1)
			ActiveWellFill.BackgroundTransparency = t
			if TransparencyColor then
				TransparencyColor.BackgroundColor3 = currentColor
			end
			if TransparencyDrag then
				TransparencyDrag.Position = UDim2.new(1 - t, 0, 0.5, 0)
			end
			if AlphaBox then
				AlphaBox.Text = tostring(math.floor((1 - t) * 100 + 0.5)) .. "%"
			end
		end

		-- Live-sync the row color swatch while dragging (reverts on Cancel!)
		if OnLivePreview then
			OnLivePreview(currentColor, Colorpicker.Transparency)
		end
	end

	table.insert(Connections, ActiveWellBtn.MouseButton1Click:Connect(function()
		Colorpicker:SetHSVFromRGB(initialColor)
		Colorpicker.Transparency = initialTransparency
		Colorpicker:Update()
	end))

	-- Eyedropper
	local function sampleColorAt(px, py)
		local guiHits = {}
		local fullScreenRef = ColorpickerFrame.UIElements.FullScreen

		local function isIgnored(obj)
			if pickOverlay and (obj == pickOverlay or obj:IsDescendantOf(pickOverlay)) then
				return true
			end
			if fullScreenRef and (obj == fullScreenRef or obj:IsDescendantOf(fullScreenRef)) then
				return true
			end
			return false
		end

		local function tryCollectGui(obj)
			if not obj:IsA("GuiObject") or not obj.Visible or isIgnored(obj) then
				return
			end
			local ap, as = obj.AbsolutePosition, obj.AbsoluteSize
			if as.X <= 0 or as.Y <= 0 or px < ap.X or px > ap.X + as.X or py < ap.Y or py > ap.Y + as.Y then
				return
			end
			local cur = obj.Parent
			while cur and cur:IsA("GuiBase2d") do
				if cur:IsA("GuiObject") and not cur.Visible then
					return
				end
				cur = cur.Parent
			end
			local col = nil
			if obj.BackgroundTransparency < 0.92 then
				col = obj.BackgroundColor3
			elseif (obj:IsA("ImageLabel") or obj:IsA("ImageButton")) and obj.Image ~= "" and obj.ImageTransparency < 0.92 then
				col = obj.ImageColor3
			end
			if col then
				table.insert(guiHits, { color = col, z = obj.ZIndex, area = as.X * as.Y })
			end
		end

		if WindUI and WindUI.ScreenGui then
			for _, obj in ipairs(WindUI.ScreenGui:GetDescendants()) do
				tryCollectGui(obj)
			end
		end

		local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			local ok, hits = pcall(function() return pg:GetGuiObjectsAtPosition(px, py) end)
			if ok and hits then
				for _, obj in ipairs(hits) do
					tryCollectGui(obj)
				end
			end
		end

		if #guiHits > 0 then
			table.sort(guiHits, function(a, b)
				if a.z ~= b.z then return a.z > b.z end
				return a.area < b.area
			end)
			return guiHits[1].color
		end

		local cam = workspace.CurrentCamera
		if cam then
			local ok, result = pcall(function()
				local ray = cam:ScreenPointToRay(px, py)
				return workspace:Raycast(ray.Origin, ray.Direction * 1500)
			end)
			if ok and result and result.Instance and result.Instance:IsA("BasePart") then
				return result.Instance.Color
			end
		end
		return nil
	end

	local function startEyedropper()
		if isPicking or cleanedUp then
			return
		end
		isPicking = true
		ActiveSlider = nil

		if ColorpickerFrame.UIElements.MainContainer then
			ColorpickerFrame.UIElements.MainContainer.Visible = false
		end
		if dialogShadow then
			dialogShadow.Visible = false
		end
		if ColorpickerFrame.UIElements.FullScreen then
			ColorpickerFrame.UIElements.FullScreen.BackgroundTransparency = 1
			ColorpickerFrame.UIElements.FullScreen.Active = false
		end

		local overlayParent = (WindUI and (WindUI.TooltipGui or WindUI.ScreenGui))
			or (ColorpickerFrame.UIElements.FullScreen and ColorpickerFrame.UIElements.FullScreen.Parent)

		local liveDot = New("Frame", {
			Size = UDim2.fromOffset(12, 12),
			BackgroundColor3 = Color3.fromHSV(Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib),
			BorderSizePixel = 0,
			LayoutOrder = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", { Thickness = 1, Transparency = 0.65, ThemeTag = { Color = "Outline" } }),
		})

		local cancelPickBtn = New("TextButton", {
			Size = UDim2.fromOffset(46, 20),
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			Text = "Cancel",
			TextSize = 11,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			AutoButtonColor = false,
			LayoutOrder = 3,
			ThemeTag = { BackgroundColor3 = "Outline", TextColor3 = "Primary" },
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})

		pickOverlay = New("Frame", {
			Name = "MacEyedropperPill",
			Size = UDim2.fromOffset(0, 30),
			AutomaticSize = "X",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 14),
			BackgroundTransparency = 0.04,
			BorderSizePixel = 0,
			ZIndex = 100000,
			ThemeTag = { BackgroundColor3 = "Dialog" },
			Parent = overlayParent,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = 0.72,
				ThemeTag = { Color = "Primary" },
			}),
			New("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 6) }),
			New("UIListLayout", {
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				Padding = UDim.new(0, 8),
				SortOrder = "LayoutOrder",
			}),
			liveDot,
			New("TextLabel", {
				Size = UDim2.fromOffset(0, 20),
				AutomaticSize = "X",
				BackgroundTransparency = 1,
				Text = "Tap UI or 3D object to pick color",
				TextSize = 11,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				LayoutOrder = 2,
				ThemeTag = { TextColor3 = "Text" },
			}),
			cancelPickBtn,
		})

		table.insert(pickConnections, cancelPickBtn.MouseButton1Click:Connect(function()
			stopEyedropper(true)
		end))

		task.defer(function()
			if not isPicking or cleanedUp then return end
			table.insert(pickConnections, UserInputService.InputChanged:Connect(function(input)
				if not isPicking then return end
				if input.UserInputType == Enum.UserInputType.MouseMovement then
					local px, py = getPointerPos(input)
					local sampled = sampleColorAt(px, py)
					if sampled then
						liveDot.BackgroundColor3 = sampled
					end
				end
			end))
			table.insert(pickConnections, UserInputService.InputBegan:Connect(function(input)
				if not isPicking then return end
				if input.KeyCode == Enum.KeyCode.Escape then
					stopEyedropper(true)
					return
				end
				if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
					return
				end
				local px, py = getPointerPos(input)
				if pickOverlay then
					local p, s = pickOverlay.AbsolutePosition, pickOverlay.AbsoluteSize
					if px >= p.X and px <= p.X + s.X and py >= p.Y and py <= p.Y + s.Y then
						return
					end
				end
				local sampled = sampleColorAt(px, py)
				stopEyedropper(true)
				if sampled then
					Colorpicker:SetHSVFromRGB(sampled)
					Colorpicker:Update()
				end
			end))
		end)
	end

	table.insert(Connections, PipetteBtn.MouseButton1Click:Connect(startEyedropper))

	Colorpicker:Update(Colorpicker.Default, Colorpicker.Transparency)

	table.insert(Connections, HexBox.FocusLost:Connect(function()
		local hex = (HexBox.Text or ""):gsub("#", ""):gsub("%s+", "")
		local ok, result = pcall(Color3.fromHex, hex)
		if ok and typeof(result) == "Color3" then
			Colorpicker:SetHSVFromRGB(result)
		end
		Colorpicker:Update()
	end))

	if AlphaBox then
		table.insert(Connections, AlphaBox.FocusLost:Connect(function()
			local cleaned = tostring(AlphaBox.Text or ""):gsub("%%", "")
			local pct = math.clamp(tonumber(cleaned) or 0, 0, 100)
			Colorpicker.Transparency = 1 - (pct / 100)
			Colorpicker:Update()
		end))
	end

	local function updateTransparency(input)
		if not TransparencySlider then return end
		local px = getPointerPos(input)
		local rail = TransparencySlider.ThumbRail
		local spanX = math.max(rail.AbsoluteSize.X, 1)
		local opacity = math.clamp((px - rail.AbsolutePosition.X) / spanX, 0, 1)
		Colorpicker.Transparency = 1 - opacity
		Colorpicker:Update()
	end

	if TransparencySlider then
		table.insert(Connections, TransparencySlider.InputBegan:Connect(function(input)
			beginDrag("Transparency", input, updateTransparency)
		end))
	end

	table.insert(Connections, UserInputService.InputChanged:Connect(function(input)
		if isPicking then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if ActiveSlider == "HueRing" then
			wheelMode.UpdateHueRing(input)
		elseif ActiveSlider == "TriSV" then
			wheelMode.UpdateTriSV(input)
		elseif ActiveSlider == "FallbackSatVib" then
			wheelMode.UpdateFallbackSatVib(input)
		elseif ActiveSlider == "FallbackHue" then
			wheelMode.UpdateFallbackHue(input)
		elseif ActiveSlider == "Transparency" then
			updateTransparency(input)
		elseif ActiveSlider == "RGB_R" then
			rgbMode.UpdateChannel("R", input)
		elseif ActiveSlider == "RGB_G" then
			rgbMode.UpdateChannel("G", input)
		elseif ActiveSlider == "RGB_B" then
			rgbMode.UpdateChannel("B", input)
		end
	end))

	table.insert(Connections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			ActiveSlider = nil
			if WindUI.CurrentInput == CurInput then
				WindUI.CurrentInput = nil
			end
		end
	end))

	table.insert(Connections, UserInputService.InputBegan:Connect(function(input)
		if isPicking or cleanedUp then return end
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
			closeCancel()
		end
	end))

	if ColorpickerFrame.UIElements.FullScreen then
		table.insert(Connections, ColorpickerFrame.UIElements.FullScreen.InputBegan:Connect(function(input)
			if isPicking then return end
			if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
				return
			end
			local mc = ColorpickerFrame.UIElements.MainContainer
			if not mc or not mc.Visible then return end
			local p, s = mc.AbsolutePosition, mc.AbsoluteSize
			if s.X <= 0 or s.Y <= 0 then return end
			local px, py = getPointerPos(input)
			local inside = px >= p.X and px <= p.X + s.X and py >= p.Y and py <= p.Y + s.Y
			if not inside then
				closeCancel()
			end
		end))
	end

	return Colorpicker
end

function Element._CreatePaletteWell(opts)
	local wellW = opts.Width or 48
	local wellH = opts.Height or 26
	local initColor = opts.Color or Color3.new(1, 1, 1)
	local initTrans = opts.Transparency

	local SwatchFill = New("Frame", {
		Name = "SwatchFill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = initColor,
		BackgroundTransparency = initTrans or 0,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
	})

	local SwatchChecker = New("ImageLabel", {
		Name = "Checker",
		Image = "rbxassetid://14204231522",
		ImageTransparency = 0.45,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(8, 8),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = initTrans ~= nil,
		ZIndex = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
	})

	local paletteData = Creator.Icon("sfsymbols:paintpaletteFill")
		or Creator.Icon("sfsymbols:paintpalette")
		or Creator.Icon("palette")
	local PaletteIcon = New("ImageLabel", {
		Name = "PaletteIcon",
		Size = UDim2.fromOffset(15, 15),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = paletteData and paletteData[1] or "",
		ImageRectOffset = paletteData and paletteData[2] and paletteData[2].ImageRectPosition or Vector2.zero,
		ImageRectSize = paletteData and paletteData[2] and paletteData[2].ImageRectSize or Vector2.zero,
		ImageColor3 = getPaletteIconContrastColor(initColor, initTrans),
		ZIndex = 4,
	})

	local WellStroke = New("UIStroke", {
		Name = "WellStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = isLightTheme() and Color3.fromHex("#C8CCD6") or Color3.fromHex("#FFFFFF"),
		Transparency = isLightTheme() and 0.28 or 0.88,
	})

	local SwatchScale = New("UIScale", { Scale = 1 })

	local Button = New("TextButton", {
		Name = opts.Name or "MacColorWell",
		Size = UDim2.fromOffset(wellW, wellH),
		AnchorPoint = opts.AnchorPoint or Vector2.new(1, 0.5),
		Position = opts.Position or UDim2.new(1, 0, 0.5, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		LayoutOrder = opts.LayoutOrder or 1,
		ZIndex = opts.ZIndex or 2,
		Parent = opts.Parent,
	}, {
		SwatchScale,
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		WellStroke,
		SwatchChecker,
		SwatchFill,
		PaletteIcon,
	})

	local function syncVisual(col, trans)
		local c = col or SwatchFill.BackgroundColor3
		local t = trans
		if t ~= nil then
			SwatchFill.BackgroundTransparency = t
		end
		SwatchFill.BackgroundColor3 = c
		PaletteIcon.ImageColor3 = getPaletteIconContrastColor(c, t ~= nil and t or SwatchFill.BackgroundTransparency)
	end

	local function syncStrokeTheme()
		if not Button or not Button.Parent then
			return
		end
		local light = isLightTheme()
		WellStroke.Color = light and Color3.fromHex("#C8CCD6") or Color3.fromHex("#FFFFFF")
		WellStroke.Transparency = light and 0.28 or 0.88
		syncVisual(SwatchFill.BackgroundColor3, SwatchFill.BackgroundTransparency)
	end
	if Creator.OnThemeChange then
		Creator:OnThemeChange(syncStrokeTheme)
	end

	return {
		Button = Button,
		Fill = SwatchFill,
		Checker = SwatchChecker,
		PaletteIcon = PaletteIcon,
		Stroke = WellStroke,
		Scale = SwatchScale,
		SyncVisual = syncVisual,
	}
end

function Element:New(Config)
	preloadWheelTriAssets()

	local Colorpicker = {
		__type = "Colorpicker",
		Title = Config.Title or "Colorpicker",
		Desc = Config.Desc or nil,
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Default = Config.Value or Config.Default or Color3.new(1, 1, 1),
		Callback = Config.Callback or function() end,
		UIScale = Config.UIScale,
		Transparency = Config.Transparency,
		UIElements = {},

		IsShowed = false,
	}

	local CanCallback = true

	Colorpicker.ColorpickerFrame = require("../components/window/Element")({
		Title = Colorpicker.Title,
		Desc = Colorpicker.Desc,
		Parent = Config.Parent,
		TextOffset = 58,
		Hover = false,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = Colorpicker,
		ParentConfig = Config,
		Tags = Config.Tags,
	})

	local well = Element._CreatePaletteWell({
		Width = 48,
		Height = 24,
		Color = Colorpicker.Default,
		Transparency = Colorpicker.Transparency,
		Parent = Colorpicker.ColorpickerFrame.UIElements.Content or Colorpicker.ColorpickerFrame.UIElements.Main,
	})

	local SwatchFill = well.Fill
	local SwatchChecker = well.Checker
	local SwatchScale = well.Scale
	Colorpicker.UIElements.Colorpicker = well.Button
	Colorpicker.UIElements.PaletteIcon = well.PaletteIcon
	Colorpicker.UIElements.WellStroke = well.Stroke

	Creator.AddSignal(well.Button.MouseEnter, function()
		if CanCallback then
			Tween(well.Stroke, 0.12, { Transparency = isLightTheme() and 0.10 or 0.56 }):Play()
			Tween(SwatchScale, 0.12, { Scale = 1.04 }):Play()
		end
	end)
	Creator.AddSignal(well.Button.MouseLeave, function()
		Tween(well.Stroke, 0.12, { Transparency = isLightTheme() and 0.25 or 0.78 }):Play()
		Tween(SwatchScale, 0.12, { Scale = 1 }):Play()
	end)

	function Colorpicker:Lock()
		Colorpicker.Locked = true
		CanCallback = false
		return Colorpicker.ColorpickerFrame:Lock(Colorpicker.LockedTitle)
	end
	function Colorpicker:Unlock()
		Colorpicker.Locked = false
		CanCallback = true
		return Colorpicker.ColorpickerFrame:Unlock()
	end

	if Colorpicker.Locked then
		Colorpicker:Lock()
	end

	function Colorpicker:Update(Color, Transparency, fireCallback)
		local nextTrans = Transparency ~= nil and Transparency or Colorpicker.Transparency
		well.SyncVisual(Color, nextTrans or 0)
		SwatchChecker.Visible = (Transparency ~= nil and Transparency > 0) or (Colorpicker.Transparency ~= nil)
		Colorpicker.Default = Color
		if Transparency ~= nil then
			Colorpicker.Transparency = Transparency
		end
		if fireCallback then
			Creator.SafeCallback(Colorpicker.Callback, Color, Transparency)
		end
		if Config.Window and Config.Window.MarkConfigDirty then
			Config.Window:MarkConfigDirty(Colorpicker)
		end
	end

	function Colorpicker:Set(c, t, fireCallback)
		return Colorpicker:Update(c, t, fireCallback)
	end

	Creator.AddSignal(well.Button.MouseButton1Click, function()
		if CanCallback and not Colorpicker.IsShowed then
			Colorpicker.IsShowed = true

			Element:Colorpicker(
				Colorpicker,
				Config.Window,
				Config.WindUI,
				function(color, transparency)
					Colorpicker:Update(color, transparency, true)
				end,
				function(liveColor, liveTrans)
					well.SyncVisual(liveColor, liveTrans or 0)
				end
			).ColorpickerFrame:Open()
		end
	end)

	return Colorpicker.__type, Colorpicker
end

return Element
