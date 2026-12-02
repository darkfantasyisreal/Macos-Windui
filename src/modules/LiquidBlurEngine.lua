local LiquidBlurEngine = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local RunService = cloneref(game:GetService("RunService"))
local Lighting = nil
local GuiService = nil
local Players = nil

pcall(function()
	Lighting = cloneref(game:GetService("Lighting"))
end)
pcall(function()
	GuiService = cloneref(game:GetService("GuiService"))
end)
pcall(function()
	Players = cloneref(game:GetService("Players"))
end)

local Creator = require("./Creator")
local FrostedGlass = require("../components/ui/FrostedGlass")
local New = Creator.New

local SHADOW_SLICE_ASSET = "rbxassetid://8992230677"

-- ============================================================================
-- Ref-Counted Shared 3D Workspace Near-DoF Glass Blur Manager
--   Uses FocusDistance = 500, InFocusRadius = 498.6, FarIntensity = 0,
--   NearIntensity = 1.0 so 100% of the 3D game world (d >= 1.4 studs) stays
--   razor-sharp, while ONLY 3D Material.Glass capsules placed at z = 0.55 studs
--   in front of CurrentCamera trigger hardware GPU Gaussian 3D Workspace blur!
-- ============================================================================
local Shared3DBlur = {
	ActiveRigCount = 0,
	DoF = nil,
	ExternalDoFDetected = false,
}

local function detectExternalDoF()
	local found = false
	pcall(function()
		if Lighting then
			for _, ch in ipairs(Lighting:GetChildren()) do
				if ch:IsA("DepthOfFieldEffect") and ch.Name ~= "WindUI_LiquidGlassDoF" and ch.Enabled then
					found = true
					return
				end
			end
		end
		local cam = workspace and workspace.CurrentCamera
		if cam then
			for _, ch in ipairs(cam:GetChildren()) do
				if ch:IsA("DepthOfFieldEffect") and ch.Name ~= "WindUI_LiquidGlassDoF" and ch.Enabled then
					found = true
					return
				end
			end
		end
	end)
	return found
end

local function acquireSharedDoF()
	if RunService:IsStudio() then
		return
	end
	Shared3DBlur.ActiveRigCount = Shared3DBlur.ActiveRigCount + 1
	if Shared3DBlur.ActiveRigCount > 1 and Shared3DBlur.DoF and Shared3DBlur.DoF.Parent then
		return
	end
	pcall(function()
		if not Lighting then
			return
		end
		Shared3DBlur.ExternalDoFDetected = detectExternalDoF()
		if Shared3DBlur.ExternalDoFDetected then
			return
		end
		local dof = Lighting:FindFirstChild("WindUI_LiquidGlassDoF")
		if not (dof and dof:IsA("DepthOfFieldEffect")) then
			dof = Instance.new("DepthOfFieldEffect")
			dof.Name = "WindUI_LiquidGlassDoF"
			dof.Parent = Lighting
		end
		dof.FocusDistance = 500
		dof.InFocusRadius = 498.6
		dof.FarIntensity = 0
		dof.NearIntensity = 1
		dof.Enabled = true
		Shared3DBlur.DoF = dof
	end)
end

local function releaseSharedDoF()
	Shared3DBlur.ActiveRigCount = math.max(0, Shared3DBlur.ActiveRigCount - 1)
	if Shared3DBlur.ActiveRigCount == 0 then
		pcall(function()
			if Shared3DBlur.DoF and Shared3DBlur.DoF.Parent then
				Shared3DBlur.DoF.Enabled = false
			end
		end)
	end
end

-- ============================================================================
-- Golden-Angle Vogel Disk Convolution Kernels (Zero 9-Slice Star Artifacts!)
--   Radii chosen to satisfy Nyquist overlap (dr = 2.4px <= 3.5px stroked glyph
--   stem), fusing multi-tap UI clones into a continuous optical blur with
--   ZERO ghosting and ZERO 4-pointed star splat artifacts!
-- ============================================================================
-- 7-tap Vogel disk for Frosted Dock Islands (1 center + 3 inner r=2.4 + 3 outer r=4.8)
local DOCK_TAPS = {
	{ dx = 0.0, dy = 0.0, w = 0.22 },
	{ dx = 2.4, dy = 0.3, w = 0.15 },
	{ dx = -1.4, dy = 2.0, w = 0.15 },
	{ dx = -1.1, dy = -2.2, w = 0.15 },
	{ dx = 4.7, dy = -1.3, w = 0.13 },
	{ dx = -3.7, dy = -3.2, w = 0.13 },
	{ dx = -0.9, dy = 4.8, w = 0.13 },
}

-- 5-tap tighter Vogel disk for Convex ActiveGlassLens (clearer convex focus + 1.18x zoom)
local LENS_TAPS = {
	{ dx = 0.0, dy = 0.0, w = 0.28 },
	{ dx = 2.5, dy = 0.6, w = 0.19 },
	{ dx = -2.5, dy = -0.6, w = 0.19 },
	{ dx = -0.6, dy = 2.5, w = 0.19 },
	{ dx = 0.6, dy = -2.5, w = 0.19 },
}

-- 5-tap compact Vogel disk for Side Orbs (44x44 .. 104x44)
local ORB_TAPS = {
	{ dx = 0.0, dy = 0.0, w = 0.26 },
	{ dx = 2.6, dy = 1.2, w = 0.20 },
	{ dx = -2.6, dy = 1.2, w = 0.20 },
	{ dx = 1.2, dy = -2.8, w = 0.20 },
	{ dx = -1.2, dy = 2.8, w = 0.20 },
}

-- Built-in Roblox system ScreenGuis (TouchGui thumbstick, Chat, TopBar, etc.)
-- that use invisible full-screen layout frames and must NEVER trigger opaque UI blockers
local SYSTEM_SCREENGUIS = {
	TouchGui = true,
	Freecam = true,
	Chat = true,
	BubbleChat = true,
	RbxCameraUI = true,
	RobloxGui = true,
	CoreScripts = true,
	TopBarApp = true,
	InspectMenu = true,
	PurchasePromptApp = true,
	EmotesMenu = true,
	BackpackGui = true,
}

local function resolveAncestorScreenGui(inst)
	local cur = inst
	local guard = 0
	while cur and guard < 12 do
		if cur:IsA("ScreenGui") then
			return cur
		end
		cur = cur.Parent
		guard = guard + 1
	end
	return nil
end

local function boostGlassVibrancy(col, boost)
	if typeof(col) ~= "Color3" then
		return Color3.fromHex("#222530")
	end
	local r, g, b = col.R, col.G, col.B
	local maxC = math.max(r, g, b)
	local minC = math.min(r, g, b)
	local chroma = maxC - minC
	local luma = 0.299 * r + 0.587 * g + 0.114 * b
	-- Bypass vibrancy boost on near-white, pastel, or neutral grays (prevents cool blue cast on Light glass!)
	if luma >= 0.82 or chroma <= 0.10 then
		return col
	end
	local effBoost = 1 + (boost - 1)
		* math.clamp((chroma - 0.10) / 0.25, 0, 1)
		* math.clamp((0.88 - luma) / 0.25, 0, 1)
	return Color3.new(
		math.clamp(luma + (r - luma) * effBoost, 0, 1),
		math.clamp(luma + (g - luma) * effBoost, 0, 1),
		math.clamp(luma + (b - luma) * effBoost, 0, 1)
	)
end

local function isDecorativeOverlayImage(node)
	local nm = string.lower(tostring(node.Name or ""))
	if
		string.find(nm, "shadow", 1, true)
		or string.find(nm, "frost", 1, true)
		or string.find(nm, "sheen", 1, true)
		or string.find(nm, "condensation", 1, true)
		or string.find(nm, "glaze", 1, true)
		or string.find(nm, "optic", 1, true)
		or string.find(nm, "meniscus", 1, true)
		or string.find(nm, "oil", 1, true)
	then
		return true
	end
	local img = tostring(node.Image or "")
	if img == "" or img == SHADOW_SLICE_ASSET then
		return true
	end
	-- Skip hollow Squircle-Outline border frames (prevents white-box hallucinations!)
	if node.ScaleType == Enum.ScaleType.Slice and (node.ImageTransparency or 0) >= 0.72 then
		local ic = node.ImageColor3
		if ic and ic.R > 0.85 and ic.G > 0.85 and ic.B > 0.85 then
			return true
		end
	end
	return false
end

local function resolveEffectiveColor(node, baseCol)
	if baseCol and baseCol.R > 0.95 and baseCol.G > 0.95 and baseCol.B > 0.95 then
		local grad = node:FindFirstChildOfClass("UIGradient")
		if grad and grad.Color and grad.Color.Keypoints and #grad.Color.Keypoints >= 2 then
			local k1 = grad.Color.Keypoints[1].Value
			local k2 = grad.Color.Keypoints[#grad.Color.Keypoints].Value
			if typeof(k1) == "Color3" and typeof(k2) == "Color3" then
				return k1:Lerp(k2, 0.5)
			end
		end
	end
	return baseCol
end

local function resolveCornerRadiusPx(node, w, h)
	local uc = node:FindFirstChildOfClass("UICorner")
	if not uc then
		return 0
	end
	local cr = uc.CornerRadius
	local minDim = math.min(w, h)
	local px = (cr.Scale or 0) * minDim + (cr.Offset or 0)
	return math.clamp(math.floor(px + 0.5), 0, math.floor(minDim * 0.5))
end

local function make3DGlassPart(shapeEnum, parentFolder)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Locked = true
	p.Shape = shapeEnum
	p.Material = Enum.Material.Glass
	p.Color = Color3.fromRGB(205, 214, 232)
	p.Transparency = 0.98 -- Invisible tint, pure hardware Near-DoF + Glass refraction!
	p.Reflectance = 0.02
	p.Size = Vector3.new(0.05, 0.05, 0.05)
	p.Parent = parentFolder
	return p
end

-- ============================================================================
-- Engine Instance Constructor
-- ============================================================================
function LiquidBlurEngine.New(Config)
	Config = type(Config) == "table" and Config or {}
	local Window = Config.Window
	local BarFrame = Config.BarFrame
	local IgnoreMap = {}

	local Engine = {
		Enabled = false,
		WorkspaceBlurEnabled = Config.WorkspaceBlur == true,
		UIBlurEnabled = Config.UIBlur ~= false,
		Regions = {},
		RigFolder3D = nil,
		DoFAcquired = false,
		Destroyed = false,
		CachedScene = nil,
		LastScanClock = 0,
	}

	function Engine:AddIgnore(inst)
		if inst then
			IgnoreMap[inst] = true
		end
	end

	for _, ig in ipairs(Config.IgnoreList or {}) do
		Engine:AddIgnore(ig)
	end
	Engine:AddIgnore(BarFrame)

	-- ========================================================================
	-- Register a 2D/3D Glass Region (Island or Bulging Active Lens)
	-- ========================================================================
	function Engine:RegisterRegion(clipGroup, opts)
		opts = type(opts) == "table" and opts or {}
		local isLens = opts.IsLens == true
		local isOrb = opts.IsOrb == true
		local baseZ = opts.BaseZIndex or 3
		local tapsDef = isLens and LENS_TAPS or (isOrb and ORB_TAPS or DOCK_TAPS)
		local maxRects = isLens and 10 or (isOrb and 7 or 14)
		local maxImgs = isLens and 4 or (isOrb and 3 or 6)
		local maxTexts = isLens and 6 or (isOrb and 4 or 8)

		-- 1. Opaque Root-UI Blockers (100% prevents raw sharp UI text/lines from bleeding through!)
		local blockers = {}
		for i = 1, 3 do
			local bCorner = New("UICorner", { CornerRadius = UDim.new(0, 16) })
			local blk = New("Frame", {
				Name = i == 1 and "RefractWindowSlice" or ("MaskBlocker_" .. tostring(i)),
				Size = UDim2.fromOffset(0, 0),
				Position = UDim2.fromOffset(0, 0),
				BackgroundColor3 = Color3.fromHex("#18191F"),
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				Visible = false,
				ZIndex = baseZ,
				Parent = clipGroup,
			}, {
				bCorner,
			})
			table.insert(blockers, { Frame = blk, Corner = bCorner })
		end

		-- 2. Frosted Glaze + Ultra-Fine Micro-Silica Frost Grain + Meniscus Caustic
		local frostGrain = New("ImageLabel", {
			Name = "MicroFrostGrain",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = "",
			ImageColor3 = Color3.new(1, 1, 1),
			ImageTransparency = 0.90,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(96, 96),
			Visible = false,
			ZIndex = baseZ + 2,
			Parent = clipGroup,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
		FrostedGlass.GetAsset("glass_condensation_frost", function(assetId)
			if assetId and assetId ~= "" and frostGrain and frostGrain.Parent then
				frostGrain.Image = assetId
				frostGrain.Visible = true
			end
		end)

		local frostedVeil = New("Frame", {
			Name = "FrostedTintVeil",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromHex("#171922"),
			BackgroundTransparency = isLens and 0.72 or 0.56,
			BorderSizePixel = 0,
			ZIndex = baseZ + 2,
			Parent = clipGroup,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})

		local rimEcho = New("Frame", {
			Name = "RefractMeniscusEcho",
			Size = UDim2.fromOffset(0, 1.5),
			Position = UDim2.fromOffset(0, 0),
			BackgroundColor3 = Color3.fromHex("#DCE8FF"),
			BackgroundTransparency = 0.52,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = baseZ + 2,
			Parent = clipGroup,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 1),
					NumberSequenceKeypoint.new(0.15, 0.22),
					NumberSequenceKeypoint.new(0.50, 0),
					NumberSequenceKeypoint.new(0.85, 0.22),
					NumberSequenceKeypoint.new(1.0, 1),
				}),
			}),
		})

		local region = {
			Clip = clipGroup,
			WinProxy = blockers[1].Frame,
			Blockers = blockers,
			FrostedVeil = frostedVeil,
			FrostGrain = frostGrain,
			RimEcho = rimEcho,
			TapsDef = tapsDef,
			TapLayers = nil, -- Lazily allocated on first UI overlap for 0ms cold startup!
			MaxRects = maxRects,
			MaxImgs = maxImgs,
			MaxTexts = maxTexts,
			BaseZ = baseZ,
			IsLens = isLens,
			IsOrb = isOrb,
			Mag = opts.Mag or (isLens and 1.18 or 1.05),
			RimShift = opts.RimShift or (isLens and 6 or 3),
			Track3D = opts.Track3D,
			Parts3D = nil,
		}

		function region:EnsureTapPools()
			if region.TapLayers then
				return
			end
			region.TapLayers = {}
			for tIdx, tapInfo in ipairs(region.TapsDef) do
				local tapHolder = New("Frame", {
					Name = "VogelTap_" .. tostring(tIdx),
					Size = UDim2.fromScale(1, 1),
					Position = UDim2.fromOffset(0, 0),
					BackgroundTransparency = 1,
					ZIndex = region.BaseZ + 1,
					Parent = region.Clip,
				})
				local rects = {}
				for r = 1, region.MaxRects do
					local rc = New("UICorner", { CornerRadius = UDim.new(0, 8) })
					local rs = New("UIStroke", {
						Thickness = 1,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Color = Color3.new(1, 1, 1),
						Transparency = 1,
					})
					local rf = New("Frame", {
						Name = (tIdx == 1) and ("BlurSplat_" .. tostring(r)) or ("R_" .. tostring(r)),
						Size = UDim2.fromOffset(0, 0),
						Position = UDim2.fromOffset(0, 0),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Visible = false,
						ZIndex = region.BaseZ + 1,
						Parent = tapHolder,
					}, {
						rc,
						rs,
					})
					table.insert(rects, { Frame = rf, Corner = rc, Stroke = rs })
				end
				local imgs = {}
				for m = 1, region.MaxImgs do
					local ic = New("UICorner", { CornerRadius = UDim.new(0, 6) })
					local im = New("ImageLabel", {
						Name = "I_" .. tostring(m),
						Size = UDim2.fromOffset(0, 0),
						Position = UDim2.fromOffset(0, 0),
						BackgroundTransparency = 1,
						Image = "",
						ImageTransparency = 1,
						Visible = false,
						ZIndex = region.BaseZ + 1,
						Parent = tapHolder,
					}, {
						ic,
					})
					table.insert(imgs, { Img = im, Corner = ic })
				end
				local texts = {}
				for tx = 1, region.MaxTexts do
					local tl = New("TextLabel", {
						Name = (tIdx == 1) and ("BlurText_" .. tostring(tx)) or ("T_" .. tostring(tx)),
						Size = UDim2.fromOffset(0, 0),
						Position = UDim2.fromOffset(0, 0),
						BackgroundTransparency = 1,
						Text = "",
						TextSize = 13,
						FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
						TextColor3 = Color3.new(1, 1, 1),
						TextTransparency = 1,
						TextStrokeColor3 = Color3.new(1, 1, 1),
						TextStrokeTransparency = 1,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Visible = false,
						ZIndex = region.BaseZ + 1,
						Parent = tapHolder,
					})
					table.insert(texts, tl)
				end
				table.insert(region.TapLayers, {
					Holder = tapHolder,
					Info = tapInfo,
					Rects = rects,
					Imgs = imgs,
					Texts = texts,
				})
			end
		end

		function region:Clear()
			if region.Clip then
				region.Clip.Visible = false
			end
			for _, b in ipairs(region.Blockers) do
				b.Frame.Visible = false
			end
			if region.TapLayers then
				for _, layer in ipairs(region.TapLayers) do
					for _, r in ipairs(layer.Rects) do
						r.Frame.Visible = false
					end
					for _, im in ipairs(layer.Imgs) do
						im.Img.Visible = false
					end
					for _, tl in ipairs(layer.Texts) do
						tl.Visible = false
					end
				end
			end
			region.RimEcho.Visible = false
		end

		table.insert(Engine.Regions, region)
		return region
	end

	-- ========================================================================
	-- 3D Workspace Capsule / Sphere Glass Rig Updater
	-- ========================================================================
	local function destroy3DRig()
		if Engine.RigFolder3D then
			pcall(function()
				Engine.RigFolder3D:Destroy()
			end)
			Engine.RigFolder3D = nil
		end
		for _, reg in ipairs(Engine.Regions) do
			reg.Parts3D = nil
		end
		if Engine.DoFAcquired then
			Engine.DoFAcquired = false
			releaseSharedDoF()
		end
	end

	function Engine:Step3D()
		if Engine.Destroyed or not Engine.Enabled or not Engine.WorkspaceBlurEnabled or RunService:IsStudio() then
			if Engine.RigFolder3D or Engine.DoFAcquired then
				destroy3DRig()
			end
			return
		end

		pcall(function()
			local cam = workspace and workspace.CurrentCamera
			if not cam then
				return
			end
			local vp = cam.ViewportSize
			if not vp or vp.X <= 4 or vp.Y <= 4 then
				return
			end

			if not Engine.DoFAcquired then
				Engine.DoFAcquired = true
				acquireSharedDoF()
			end

			if not Engine.RigFolder3D or Engine.RigFolder3D.Parent ~= cam then
				if Engine.RigFolder3D then
					pcall(function()
						Engine.RigFolder3D:Destroy()
					end)
				end
				local folder = Instance.new("Folder")
				folder.Name = "WindUI_LiquidGlass3DRig"
				folder.Parent = cam
				Engine.RigFolder3D = folder
				for _, reg in ipairs(Engine.Regions) do
					reg.Parts3D = nil
				end
			end

			local insetX, insetY = 0, 0
			if GuiService and GuiService.GetGuiInset then
				local okIn, v1 = pcall(function()
					return GuiService:GetGuiInset()
				end)
				if okIn and typeof(v1) == "Vector2" then
					insetX, insetY = v1.X, v1.Y
				end
			end

			local hostScreenGui = resolveAncestorScreenGui(BarFrame or (Window and Window.Parent))
			local ignoreInset = hostScreenGui ~= nil and hostScreenGui.IgnoreGuiInset == true
			local offX = ignoreInset and 0 or insetX
			local offY = ignoreInset and 0 or insetY

			local zDist = 0.55 -- Inside Near-DoF (< 1.4 studs) -> blurs 3D Workspace behind capsules!
			local halfFov = math.rad((cam.FieldOfView or 70) * 0.5)
			local viewWorldH = 2 * zDist * math.tan(halfFov)
			local pxToStud = viewWorldH / vp.Y
			local camRight = (cam.CFrame and cam.CFrame.RightVector) or Vector3.new(1, 0, 0)
			local camUp = (cam.CFrame and cam.CFrame.UpVector) or Vector3.new(0, 1, 0)
			local camLook = (cam.CFrame and cam.CFrame.LookVector) or Vector3.new(0, 0, -1)
			local negLook = Vector3.new(-camLook.X, -camLook.Y, -camLook.Z)
			local negRight = Vector3.new(-camRight.X, -camRight.Y, -camRight.Z)
			local function makeOrientCF(pos, vx, vy, vz)
				if CFrame.fromMatrix then
					return CFrame.fromMatrix(pos, vx, vy, vz)
				elseif CFrame.lookAt then
					return CFrame.lookAt(pos, pos + camLook, camUp)
				end
				return CFrame.new(pos.X, pos.Y, pos.Z)
			end

			for _, reg in ipairs(Engine.Regions) do
				local targetFrame = reg.Track3D
				if targetFrame and targetFrame.Visible and targetFrame.AbsoluteSize.X > 4 and targetFrame.AbsoluteSize.Y > 4 then
					if not reg.Parts3D then
						reg.Parts3D = {
							Mid = make3DGlassPart(Enum.PartType.Cylinder, Engine.RigFolder3D),
							CapA = make3DGlassPart(Enum.PartType.Ball, Engine.RigFolder3D),
							CapB = make3DGlassPart(Enum.PartType.Ball, Engine.RigFolder3D),
						}
					end
					local sx = targetFrame.AbsolutePosition.X + offX
					local sy = targetFrame.AbsolutePosition.Y + offY
					local sw = targetFrame.AbsoluteSize.X
					local sh = targetFrame.AbsoluteSize.Y
					local ray = cam:ViewportPointToRay(sx + sw * 0.5, sy + sh * 0.5, zDist)
					local centerPos = ray.Origin

					local wStud = sw * pxToStud
					local hStud = sh * pxToStud

					if math.abs(sw - sh) <= 3 then
						-- Circular 44x44 Orb -> single clean 3D Glass Sphere!
						local d = math.max(0.02, math.min(wStud, hStud) * 0.96)
						reg.Parts3D.CapA.Size = Vector3.new(d, d, d * 0.35)
						reg.Parts3D.CapA.CFrame = makeOrientCF(centerPos, camRight, camUp, negLook)
						reg.Parts3D.Mid.Size = Vector3.new(0.001, 0.001, 0.001)
						reg.Parts3D.Mid.CFrame = CFrame.new(0, -9999, 0)
						reg.Parts3D.CapB.Size = Vector3.new(0.001, 0.001, 0.001)
						reg.Parts3D.CapB.CFrame = CFrame.new(0, -9999, 0)
					elseif sw >= sh then
						-- Horizontal Capsule: Cylinder along camRight + 2 Sphere end-caps!
						local d = math.max(0.02, hStud * 0.96)
						local bodyLen = math.max(0.005, wStud - d)
						local halfBody = bodyLen * 0.5
						-- Roblox PartType.Cylinder has its axis along local X!
						reg.Parts3D.Mid.Size = Vector3.new(bodyLen, d, d * 0.35)
						reg.Parts3D.Mid.CFrame = makeOrientCF(centerPos, camRight, camUp, negLook)
						reg.Parts3D.CapA.Size = Vector3.new(d, d, d * 0.35)
						reg.Parts3D.CapA.CFrame = makeOrientCF(centerPos - camRight * halfBody, camRight, camUp, negLook)
						reg.Parts3D.CapB.Size = Vector3.new(d, d, d * 0.35)
						reg.Parts3D.CapB.CFrame = makeOrientCF(centerPos + camRight * halfBody, camRight, camUp, negLook)
					else
						-- Vertical Capsule: Cylinder along camUp + 2 Sphere end-caps!
						local d = math.max(0.02, wStud * 0.96)
						local bodyLen = math.max(0.005, hStud - d)
						local halfBody = bodyLen * 0.5
						reg.Parts3D.Mid.Size = Vector3.new(bodyLen, d, d * 0.35)
						reg.Parts3D.Mid.CFrame = makeOrientCF(centerPos, camUp, negRight, negLook)
						reg.Parts3D.CapA.Size = Vector3.new(d, d, d * 0.35)
						reg.Parts3D.CapA.CFrame = makeOrientCF(centerPos + camUp * halfBody, camRight, camUp, negLook)
						reg.Parts3D.CapB.Size = Vector3.new(d, d, d * 0.35)
						reg.Parts3D.CapB.CFrame = makeOrientCF(centerPos - camUp * halfBody, camRight, camUp, negLook)
					end
				elseif reg.Parts3D then
					reg.Parts3D.Mid.CFrame = CFrame.new(0, -9999, 0)
					reg.Parts3D.CapA.CFrame = CFrame.new(0, -9999, 0)
					reg.Parts3D.CapB.CFrame = CFrame.new(0, -9999, 0)
				end
			end
		end)
	end

	-- ========================================================================
	-- 2D Visible UI Scene Scanner (Collects Real Rects, Images, & TextLabels)
	-- ========================================================================
	local function extractPanelRootColor(panelObj, winMain, light)
		if panelObj == winMain then
			if (Config.IsWindowHidden and Config.IsWindowHidden()) or (Window and (Window.Closed or Window.LibraryHidden)) then
				return nil
			end
			for _, ch in ipairs(panelObj:GetChildren()) do
				if ch.Name == "Background" and (ch:IsA("ImageLabel") or ch:IsA("Frame")) then
					if ch:IsA("ImageLabel") then
						return ch.ImageColor3
					end
					return ch.BackgroundColor3
				end
			end
			if Creator.GetThemeProperty and Creator.Theme then
				local wb = Creator.GetThemeProperty("WindowBackground", Creator.Theme)
				if typeof(wb) == "Color3" then
					return wb
				end
			end
			return light and Color3.fromHex("#F2F4F8") or Color3.fromHex("#18191F")
		end

		if (panelObj.BackgroundTransparency or 1) < 0.85 then
			return resolveEffectiveColor(panelObj, panelObj.BackgroundColor3)
		end
		if
			(panelObj:IsA("ImageLabel") or panelObj:IsA("ImageButton"))
			and (panelObj.ImageTransparency or 1) < 0.85
			and not isDecorativeOverlayImage(panelObj)
		then
			return resolveEffectiveColor(panelObj, panelObj.ImageColor3)
		end

		-- Only accept a child background if that child covers >= 80% of panelObj (never a small sub-button like JumpButton!)
		local pw, ph = panelObj.AbsoluteSize.X, panelObj.AbsoluteSize.Y
		for _, ch in ipairs(panelObj:GetChildren()) do
			if
				ch:IsA("GuiObject")
				and ch.Visible
				and ch.AbsoluteSize.X >= pw * 0.80
				and ch.AbsoluteSize.Y >= ph * 0.80
			then
				if (ch.BackgroundTransparency or 1) < 0.85 then
					return resolveEffectiveColor(ch, ch.BackgroundColor3)
				elseif
					(ch:IsA("ImageLabel") or ch:IsA("ImageButton"))
					and (ch.ImageTransparency or 1) < 0.85
					and not isDecorativeOverlayImage(ch)
				then
					return resolveEffectiveColor(ch, ch.ImageColor3)
				end
			end
		end
		return nil
	end

	function Engine:ScanScene(light, forceRefresh)
		local now = os.clock()
		if not forceRefresh and Engine.CachedScene and (now - Engine.LastScanClock) < 0.028 then
			return Engine.CachedScene
		end
		Engine.LastScanClock = now

		local scene = { Roots = {}, Rects = {}, Imgs = {}, Texts = {} }
		Engine.CachedScene = scene

		if not BarFrame or not BarFrame.Visible or BarFrame.AbsoluteSize.X <= 2 or BarFrame.AbsoluteSize.Y <= 2 then
			return scene
		end

		local bx0 = BarFrame.AbsolutePosition.X - 16
		local by0 = BarFrame.AbsolutePosition.Y - 16
		local bx1 = BarFrame.AbsolutePosition.X + BarFrame.AbsoluteSize.X + 16
		local by1 = BarFrame.AbsolutePosition.Y + BarFrame.AbsoluteSize.Y + 16
		local barZ = BarFrame.ZIndex or 110

		local function isIgnoredNode(n)
			if not n or IgnoreMap[n] then
				return true
			end
			local nm = n.Name
			return nm == "MacNavBar"
				or nm == "MacNavPullUpHandle"
				or nm == "HubInfoPopover"
				or nm == "HubInfoShadow"
		end

		local function walkNode(node, cx0, cy0, cx1, cy1, depth, isRootContainer)
			if depth > 15 then
				return
			end
			if not node:IsA("GuiObject") or not node.Visible or isIgnoredNode(node) then
				return
			end
			local sw, sh = node.AbsoluteSize.X, node.AbsoluteSize.Y
			if sw <= 1 or sh <= 1 then
				return
			end
			local sx0, sy0 = node.AbsolutePosition.X, node.AbsolutePosition.Y
			local sx1, sy1 = sx0 + sw, sy0 + sh

			local vx0 = math.max(cx0, sx0)
			local vy0 = math.max(cy0, sy0)
			local vx1 = math.min(cx1, sx1)
			local vy1 = math.min(cy1, sy1)
			local intersects = (vx1 > vx0) and (vy1 > vy0)

			if not intersects and node.ClipsDescendants then
				return
			end

			if intersects and not isRootContainer then
				-- 1. Filled Frame / Button / Divider / Control Pill
				local bgT = node.BackgroundTransparency or 1
				local stroke = node:FindFirstChildOfClass("UIStroke")
				local hasStroke = stroke ~= nil
					and stroke.Enabled ~= false
					and (stroke.Transparency or 1) < 0.90
					and (stroke.Thickness or 0) > 0
					and stroke.ApplyStrokeMode == Enum.ApplyStrokeMode.Border

				if (bgT < 0.94 or hasStroke) and #scene.Rects < 16 then
					-- Skip huge full-window container wrappers (already handled cleanly by RootUnderlay!)
					local isHugeWrapper = (sw > 260 and sh > 140 and depth <= 3)
					if not isHugeWrapper then
						table.insert(scene.Rects, {
							x = vx0,
							y = vy0,
							w = vx1 - vx0,
							h = vy1 - vy0,
							col = resolveEffectiveColor(node, node.BackgroundColor3),
							alpha = math.clamp(1 - bgT, 0, 1),
							corner = resolveCornerRadiusPx(node, vx1 - vx0, vy1 - vy0),
							strokeCol = hasStroke and stroke.Color or nil,
							strokeAlpha = hasStroke and math.clamp((1 - (stroke.Transparency or 1)) * 0.65, 0, 0.65) or 0,
						})
					end
				end

				-- 2. Filled Squircles / Icons / Swatches (strictly skipping Squircle-Outline & shadows!)
				if (node:IsA("ImageLabel") or node:IsA("ImageButton")) and #scene.Imgs < 8 then
					local imgT = node.ImageTransparency or 1
					if imgT < 0.90 and not isDecorativeOverlayImage(node) then
						local isHugeBg = (sw > 260 and sh > 140 and depth <= 3)
						if not isHugeBg then
							table.insert(scene.Imgs, {
								x = vx0,
								y = vy0,
								w = vx1 - vx0,
								h = vy1 - vy0,
								image = node.Image,
								imgCol = resolveEffectiveColor(node, node.ImageColor3),
								alpha = math.clamp(1 - imgT, 0, 1),
								rectOff = node.ImageRectOffset,
								rectSize = node.ImageRectSize,
								scaleType = node.ScaleType,
								sliceCenter = node.SliceCenter,
								sliceScale = node.SliceScale,
								corner = resolveCornerRadiusPx(node, vx1 - vx0, vy1 - vy0),
							})
						end
					end
				end

				-- 3. Actual TextLabel / TextBox / TextButton (cloned with real Font, Text & Alignment!)
				if (node:IsA("TextLabel") or node:IsA("TextBox") or node:IsA("TextButton")) and #scene.Texts < 10 then
					local rawTxt = tostring(node.Text or "")
					local txtT = node.TextTransparency or 1
					if rawTxt ~= "" and txtT < 0.92 then
						table.insert(scene.Texts, {
							x = sx0,
							y = sy0,
							w = sw,
							h = sh,
							text = rawTxt,
							font = node.FontFace,
							textSize = tonumber(node.TextSize) or 13,
							col = node.TextColor3,
							alpha = math.clamp(1 - txtT, 0, 1),
							xAlign = node.TextXAlignment,
							yAlign = node.TextYAlignment,
							rich = node.RichText == true,
						})
					end
				end
			end

			local nextCx0 = node.ClipsDescendants and vx0 or cx0
			local nextCy0 = node.ClipsDescendants and vy0 or cy0
			local nextCx1 = node.ClipsDescendants and vx1 or cx1
			local nextCy1 = node.ClipsDescendants and vy1 or cy1
			if node.ClipsDescendants and (nextCx1 <= nextCx0 or nextCy1 <= nextCy0) then
				return
			end

			for _, ch in ipairs(node:GetChildren()) do
				walkNode(ch, nextCx0, nextCy0, nextCx1, nextCy1, depth + 1, false)
			end
		end

		local winMain = Window and Window.UIElements and Window.UIElements.Main

		local function considerRoot(topObj, checkZIndex)
			if not topObj or isIgnoredNode(topObj) then
				return
			end
			if topObj:IsA("Folder") then
				for _, fChild in ipairs(topObj:GetChildren()) do
					considerRoot(fChild, checkZIndex)
				end
				return
			end
			if not topObj:IsA("GuiObject") or not topObj.Visible then
				return
			end
			if checkZIndex and (topObj.ZIndex or 1) >= barZ then
				return
			end
			local rx, ry = topObj.AbsolutePosition.X, topObj.AbsolutePosition.Y
			local rw, rh = topObj.AbsoluteSize.X, topObj.AbsoluteSize.Y
			if rw <= 4 or rh <= 4 then
				return
			end
			local intersectsBar = (rx + rw) > bx0 and rx < bx1 and (ry + rh) > by0 and ry < by1
			if not intersectsBar and topObj.ClipsDescendants then
				return
			end

			local rootFillCol = intersectsBar and extractPanelRootColor(topObj, winMain, light) or nil
			if rootFillCol then
				if #scene.Roots < 3 and rw >= 36 and rh >= 20 then
					table.insert(scene.Roots, {
						x = rx,
						y = ry,
						w = rw,
						h = rh,
						col = rootFillCol,
					})
				end
				walkNode(topObj, bx0, by0, bx1, by1, 1, true)
			else
				-- Transparent layout container: recurse to discover real visible sub-panels inside!
				for _, sub in ipairs(topObj:GetChildren()) do
					considerRoot(sub, false)
				end
			end
		end

		local hostParent = Window and Window.Parent
		local hostScreenGui = resolveAncestorScreenGui(BarFrame or hostParent)
		if hostScreenGui then
			local myOrder = hostScreenGui.DisplayOrder or 0
			pcall(function()
				local guiRoot = hostScreenGui.Parent
				if guiRoot then
					for _, sg in ipairs(guiRoot:GetChildren()) do
						if
							sg ~= hostScreenGui
							and sg:IsA("ScreenGui")
							and sg.Enabled
							and not SYSTEM_SCREENGUIS[sg.Name]
							and not string.find(sg.Name, "^WindUI/")
							and (sg.DisplayOrder or 0) < myOrder
						then
							for _, top in ipairs(sg:GetChildren()) do
								considerRoot(top, false)
							end
						end
					end
				end
				if Players and Players.LocalPlayer then
					local pgui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
					if pgui then
						-- Note: CoreGui/gethui() ALWAYS renders above PlayerGui regardless of DisplayOrder!
						local windInHigherLayer = (guiRoot ~= nil and guiRoot ~= pgui)
						for _, sg in ipairs(pgui:GetChildren()) do
							if
								sg ~= hostScreenGui
								and sg:IsA("ScreenGui")
								and sg.Enabled
								and not SYSTEM_SCREENGUIS[sg.Name]
								and (windInHigherLayer or (sg.DisplayOrder or 0) < myOrder)
							then
								for _, top in ipairs(sg:GetChildren()) do
									considerRoot(top, false)
								end
							end
						end
					end
				end
			end)

			for _, sib in ipairs(hostScreenGui:GetChildren()) do
				considerRoot(sib, true)
			end
		elseif hostParent then
			for _, sib in ipairs(hostParent:GetChildren()) do
				considerRoot(sib, true)
			end
		end

		-- Headless Luau SIM layout fallback when UIListLayout inside ScrollingFrame has not arranged Y offsets yet
		local winMain = Window and Window.UIElements and Window.UIElements.Main
		if
			winMain
			and not (Config.IsWindowHidden and Config.IsWindowHidden())
			and not Window.Closed
			and not Window.LibraryHidden
			and winMain.Visible ~= false
			and #scene.Roots > 0
			and #scene.Rects <= 1
			and #scene.Texts == 0
		then
			local selIdx = Window.TabModule and Window.TabModule.SelectedTab
			local activeTab = selIdx and Window.TabModule.Tabs and Window.TabModule.Tabs[selIdx]
			if activeTab and type(activeTab.Elements) == "table" and #activeTab.Elements > 0 then
				local wx, wy = winMain.AbsolutePosition.X, winMain.AbsolutePosition.Y
				local ww, wh = winMain.AbsoluteSize.X, winMain.AbsoluteSize.Y
				local count = #activeTab.Elements
				for idx, elem in ipairs(activeTab.Elements) do
					local fromBot = count - idx
					local rh = 42
					local ry = (wy + wh - 14) - (fromBot + 1) * (rh + 6) + 6
					local rx = wx + 14
					local rw = math.max(120, ww - 28)
					if (ry + rh) > by0 and ry < by1 then
						table.insert(scene.Rects, {
							x = rx,
							y = ry,
							w = rw,
							h = rh,
							col = light and Color3.fromHex("#FFFFFF") or Color3.fromHex("#22242D"),
							alpha = 0.94,
							corner = 14,
							strokeCol = nil,
							strokeAlpha = 0,
						})
						table.insert(scene.Rects, {
							x = rx + 14,
							y = ry + rh - 1,
							w = math.max(24, rw - 28),
							h = 1,
							col = light and Color3.fromHex("#D8DCE6") or Color3.fromHex("#343846"),
							alpha = 0.55,
							corner = 0,
							strokeCol = nil,
							strokeAlpha = 0,
						})
						table.insert(scene.Texts, {
							x = rx + 14,
							y = ry,
							w = rw - 92,
							h = rh,
							text = tostring(elem.Title or "Option"),
							font = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
							textSize = 13,
							col = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#ECEEF4"),
							alpha = 1,
							xAlign = Enum.TextXAlignment.Left,
							yAlign = Enum.TextYAlignment.Center,
							rich = false,
						})
						local et = tostring(elem.__type or "")
						local pCol = Color3.fromHex("#0A84FF")
						local pW, pH = 44, 22
						if et == "Toggle" then
							pCol = (elem.Value == true) and Color3.fromHex("#30D158") or Color3.fromHex("#464954")
						elseif et == "Colorpicker" then
							pCol = (typeof(elem.Value) == "Color3" and elem.Value)
								or (typeof(elem.Default) == "Color3" and elem.Default)
								or Color3.fromHex("#AF52DE")
						elseif et == "Slider" then
							pW, pH = 76, 6
						elseif et == "Dropdown" or et == "Input" then
							pCol = light and Color3.fromHex("#E4E7F0") or Color3.fromHex("#323542")
							pW, pH = 74, 24
						end
						table.insert(scene.Rects, {
							x = rx + rw - 14 - pW,
							y = ry + (rh - pH) * 0.5,
							w = pW,
							h = pH,
							col = pCol,
							alpha = 0.96,
							corner = math.floor(pH * 0.5),
							strokeCol = nil,
							strokeAlpha = 0,
						})
					end
				end
			end
		end

		return scene
	end

	-- ========================================================================
	-- Render Multi-Tap Vogel Disk Blur Into Each Registered Region
	-- ========================================================================
	function Engine:UpdateRegion(reg, light, scene, extraLensBulge)
		local clip = reg.Clip
		if
			not clip
			or not Engine.Enabled
			or not Engine.UIBlurEnabled
			or (Window and Window.Closed)
			or not BarFrame
			or not BarFrame.Visible
			or clip.AbsoluteSize.X <= 2
			or clip.AbsoluteSize.Y <= 2
		then
			reg:Clear()
			return
		end

		local cx, cy = clip.AbsolutePosition.X, clip.AbsolutePosition.Y
		local cw, ch = clip.AbsoluteSize.X, clip.AbsoluteSize.Y
		local scale = math.max((Config.GetScale and Config.GetScale()) or 1, 0.1)
		local capW, capH = cw / scale, ch / scale
		local halfW, halfH = capW * 0.5, capH * 0.5

		-- 1. Place opaque RootUnderlay blockers over exact overlapping root UI panels (0% raw sharp text bleed!)
		local usedBlockers = 0
		local pRefrX, pRefrY, pLocW, pLocH = nil, nil, nil, nil
		local mag = reg.Mag + (reg.IsLens and (extraLensBulge or 0) * 0.06 or 0)

		local pillR = math.floor(math.min(capW, capH) * 0.5 + 0.5)
		for _, rt in ipairs(scene.Roots) do
			if usedBlockers >= #reg.Blockers then
				break
			end
			if (rt.x + rt.w) > cx and rt.x < (cx + cw) and (rt.y + rt.h) > cy and rt.y < (cy + ch) then
				local ix0 = math.max(0, math.floor((rt.x - cx) / scale))
				local iy0 = math.max(0, math.floor((rt.y - cy) / scale))
				local ix1 = math.min(math.ceil(capW), math.ceil((rt.x + rt.w - cx) / scale))
				local iy1 = math.min(math.ceil(capH), math.ceil((rt.y + rt.h - cy) / scale))
				if ix1 > ix0 and iy1 > iy0 then
					usedBlockers = usedBlockers + 1
					local blk = reg.Blockers[usedBlockers]
					blk.Frame.Position = UDim2.fromOffset(ix0, iy0)
					blk.Frame.Size = UDim2.fromOffset(ix1 - ix0, iy1 - iy0)
					blk.Corner.CornerRadius = UDim.new(0, math.min(pillR, math.floor(math.min(ix1 - ix0, iy1 - iy0) * 0.5 + 0.5)))
					blk.Frame.BackgroundColor3 = rt.col
					blk.Frame.BackgroundTransparency = 0
					blk.Frame.Visible = true
					if usedBlockers == 1 then
						pRefrX = halfW + (((rt.x - cx) / scale) - halfW) * mag
						pRefrY = halfH + (((rt.y - cy) / scale) - halfH) * mag + 2
						pLocW = (rt.w / scale) * mag
						pLocH = (rt.h / scale) * mag
					end
				end
			end
		end

		if usedBlockers == 0 then
			reg:Clear()
			return
		end
		for i = usedBlockers + 1, #reg.Blockers do
			reg.Blockers[i].Frame.Visible = false
		end

		reg:EnsureTapPools()
		clip.Visible = true

		-- Sync neutral smoked Apple frosted glaze (no blue cast in Light mode!)
		reg.FrostedVeil.BackgroundColor3 = light and Color3.fromHex("#FFFFFF") or Color3.fromHex("#161821")
		reg.FrostedVeil.BackgroundTransparency = reg.IsLens and (light and 0.72 or 0.70) or (light and 0.64 or 0.56)
		if reg.FrostGrain then
			reg.FrostGrain.ImageColor3 = light and Color3.new(1, 1, 1) or Color3.fromHex("#DCE6FA")
			reg.FrostGrain.ImageTransparency = reg.IsLens and 0.94 or (light and 0.87 or 0.90)
		end

		-- Collect local overlapping atoms once, then fan out across the Vogel Disk taps!
		local reach = 12
		local localRects, localImgs, localTexts = {}, {}, {}

		for _, r in ipairs(scene.Rects) do
			if #localRects >= reg.MaxRects then
				break
			end
			if (r.x + r.w) > (cx - reach) and r.x < (cx + cw + reach) and (r.y + r.h) > (cy - reach) and r.y < (cy + ch + reach) then
				local rx = halfW + (((r.x - cx) / scale) - halfW) * mag
				local ry = halfH + (((r.y - cy) / scale) - halfH) * mag + (reg.RimShift * 0.4)
				table.insert(localRects, {
					x = rx,
					y = ry,
					w = math.max(1, (r.w / scale) * mag),
					h = math.max(1, (r.h / scale) * mag),
					col = boostGlassVibrancy(r.col, 1.32),
					alpha = r.alpha,
					corner = math.floor(r.corner * mag + 0.5),
					strokeCol = r.strokeCol,
					strokeAlpha = r.strokeAlpha,
				})
			end
		end

		for _, im in ipairs(scene.Imgs) do
			if #localImgs >= reg.MaxImgs then
				break
			end
			if (im.x + im.w) > (cx - reach) and im.x < (cx + cw + reach) and (im.y + im.h) > (cy - reach) and im.y < (cy + ch + reach) then
				local rx = halfW + (((im.x - cx) / scale) - halfW) * mag
				local ry = halfH + (((im.y - cy) / scale) - halfH) * mag + (reg.RimShift * 0.4)
				table.insert(localImgs, {
					x = rx,
					y = ry,
					w = math.max(2, (im.w / scale) * mag),
					h = math.max(2, (im.h / scale) * mag),
					image = im.image,
					imgCol = boostGlassVibrancy(im.imgCol, 1.25),
					alpha = im.alpha,
					rectOff = im.rectOff,
					rectSize = im.rectSize,
					scaleType = im.scaleType,
					sliceCenter = im.sliceCenter,
					sliceScale = im.sliceScale,
					corner = math.floor(im.corner * mag + 0.5),
				})
			end
		end

		for _, t in ipairs(scene.Texts) do
			if #localTexts >= reg.MaxTexts then
				break
			end
			if (t.x + t.w) > (cx - reach) and t.x < (cx + cw + reach) and (t.y + t.h) > (cy - reach) and t.y < (cy + ch + reach) then
				local rx = halfW + (((t.x - cx) / scale) - halfW) * mag
				local ry = halfH + (((t.y - cy) / scale) - halfH) * mag + (reg.RimShift * 0.4)
				table.insert(localTexts, {
					x = rx,
					y = ry,
					w = math.max(8, (t.w / scale) * mag),
					h = math.max(8, (t.h / scale) * mag),
					text = t.text,
					font = t.font,
					textSize = math.clamp(math.floor(t.textSize * mag + 0.5), 8, 28),
					col = t.col,
					alpha = t.alpha,
					xAlign = t.xAlign,
					yAlign = t.yAlign,
					rich = t.rich,
				})
			end
		end

		-- Stamp all K Vogel Disk taps!
		for _, layer in ipairs(reg.TapLayers) do
			local dx = layer.Info.dx
			local dy = layer.Info.dy
			local w = layer.Info.w

			for idx, lr in ipairs(localRects) do
				local slot = layer.Rects[idx]
				slot.Frame.Position = UDim2.fromOffset(math.floor(lr.x + dx + 0.5), math.floor(lr.y + dy + 0.5))
				slot.Frame.Size = UDim2.fromOffset(math.floor(lr.w + 0.5), math.floor(lr.h + 0.5))
				slot.Frame.BackgroundColor3 = lr.col
				slot.Frame.BackgroundTransparency = math.clamp(1 - lr.alpha * w * 1.15, 0.04, 1)
				slot.Corner.CornerRadius = UDim.new(0, lr.corner)
				if lr.strokeCol and lr.strokeAlpha > 0 then
					slot.Stroke.Color = lr.strokeCol
					slot.Stroke.Transparency = math.clamp(1 - lr.strokeAlpha * w, 0.2, 1)
				else
					slot.Stroke.Transparency = 1
				end
				slot.Frame.Visible = true
			end
			for idx = #localRects + 1, #layer.Rects do
				layer.Rects[idx].Frame.Visible = false
			end

			for idx, li in ipairs(localImgs) do
				local slot = layer.Imgs[idx]
				slot.Img.Position = UDim2.fromOffset(math.floor(li.x + dx + 0.5), math.floor(li.y + dy + 0.5))
				slot.Img.Size = UDim2.fromOffset(math.floor(li.w + 0.5), math.floor(li.h + 0.5))
				slot.Img.Image = li.image
				slot.Img.ImageColor3 = li.imgCol
				slot.Img.ImageTransparency = math.clamp(1 - li.alpha * w * 1.1, 0.05, 1)
				slot.Img.ImageRectOffset = li.rectOff or Vector2.zero
				slot.Img.ImageRectSize = li.rectSize or Vector2.zero
				slot.Img.ScaleType = li.scaleType or Enum.ScaleType.Stretch
				if li.scaleType == Enum.ScaleType.Slice and li.sliceCenter then
					slot.Img.SliceCenter = li.sliceCenter
					slot.Img.SliceScale = li.sliceScale or 1
				end
				slot.Corner.CornerRadius = UDim.new(0, li.corner)
				slot.Img.Visible = true
			end
			for idx = #localImgs + 1, #layer.Imgs do
				layer.Imgs[idx].Img.Visible = false
			end

			for idx, lt in ipairs(localTexts) do
				local tl = layer.Texts[idx]
				tl.Position = UDim2.fromOffset(math.floor(lt.x + dx + 0.5), math.floor(lt.y + dy + 0.5))
				tl.Size = UDim2.fromOffset(math.floor(lt.w + 0.5), math.floor(lt.h + 0.5))
				tl.Text = lt.text
				if lt.font then
					tl.FontFace = lt.font
				end
				tl.TextSize = lt.textSize
				tl.TextColor3 = lt.col
				local tapTxtOp = lt.alpha * w * (reg.IsLens and 0.38 or (light and 0.44 or 0.56))
				tl.TextTransparency = math.clamp(1 - tapTxtOp, 0.28, 1)
				tl.TextStrokeTransparency = 1
				tl.TextXAlignment = lt.xAlign or Enum.TextXAlignment.Left
				tl.TextYAlignment = lt.yAlign or Enum.TextYAlignment.Center
				tl.RichText = lt.rich
				tl.Visible = true
			end
			for idx = #localTexts + 1, #layer.Texts do
				layer.Texts[idx].Visible = false
			end
		end

		-- Subtle Snell Meniscus Edge Caustic
		if math.max(capW, capH) >= 64 and pRefrY and pLocH then
			local refrBottomY = pRefrY + pLocH - reg.RimShift
			local refrTopY = pRefrY + reg.RimShift
			local edgeY = nil
			if refrBottomY >= 2 and refrBottomY <= (capH - 2) then
				edgeY = refrBottomY
			elseif refrTopY >= 2 and refrTopY <= (capH - 2) then
				edgeY = refrTopY
			else
				edgeY = math.clamp(3 + math.floor(reg.RimShift * 0.5), 2, math.max(2, capH - 3))
			end
			local ex0 = math.max(8, math.floor((pRefrX or 0) + 6))
			local ex1 = math.min(capW - 8, math.ceil((pRefrX or 0) + (pLocW or capW) - 6))
			if (ex1 - ex0) >= 16 then
				reg.RimEcho.BackgroundColor3 = light and Color3.new(1, 1, 1) or Color3.fromHex("#D6E6FF")
				reg.RimEcho.BackgroundTransparency = light and 0.36 or 0.62
				reg.RimEcho.Position = UDim2.fromOffset(ex0, math.floor(edgeY + 0.5))
				reg.RimEcho.Size = UDim2.fromOffset(ex1 - ex0, 1.5)
				reg.RimEcho.Visible = true
			else
				reg.RimEcho.Visible = false
			end
		else
			reg.RimEcho.Visible = false
		end
	end

	function Engine:UpdateAll(light, forceScan, extraLensBulge)
		if Engine.Destroyed or not Engine.Enabled or not BarFrame or not BarFrame.Visible then
			for _, reg in ipairs(Engine.Regions) do
				reg:Clear()
			end
			return
		end
		local scene = Engine:ScanScene(light, forceScan == true)
		for _, reg in ipairs(Engine.Regions) do
			Engine:UpdateRegion(reg, light, scene, extraLensBulge)
		end
	end

	function Engine:SetEnabled(enabled)
		local nextEn = enabled == true
		Engine.Enabled = nextEn
		if not nextEn then
			for _, reg in ipairs(Engine.Regions) do
				reg:Clear()
			end
			destroy3DRig()
		elseif Engine.WorkspaceBlurEnabled then
			Engine:Step3D()
		end
	end

	function Engine:Destroy()
		if Engine.Destroyed then
			return
		end
		Engine.Destroyed = true
		Engine.Enabled = false
		Engine.CachedScene = nil
		for _, reg in ipairs(Engine.Regions) do
			reg:Clear()
		end
		destroy3DRig()
	end

	return Engine
end

return LiquidBlurEngine
