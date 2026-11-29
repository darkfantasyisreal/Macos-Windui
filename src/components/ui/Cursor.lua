local CursorModule = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local RunService = cloneref(game:GetService("RunService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local CoreGui = cloneref(game:GetService("CoreGui"))
local Players = cloneref(game:GetService("Players"))
local TweenService = cloneref(game:GetService("TweenService"))

local Creator = require("../../modules/Creator")
local ProtectGui = protectgui or (syn and syn.protect_gui) or function() end

local BASE_ASSET_URL = "https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/main/assets/"

local PRESETS = {
	MacOS = {
		Name = "MacOS",
		Label = "macOS Arrow",
		Url = BASE_ASSET_URL .. "cursor_macos_arrow.png",
		CacheKey = "cursor_macos_arrow.png",
		Hotspot = Vector2.new(0.1875, 0.125),
		Tintable = false,
		SupportsContext = true,
	},
	MacOSWhite = {
		Name = "MacOSWhite",
		Label = "macOS Light",
		Url = BASE_ASSET_URL .. "cursor_macos_white.png",
		CacheKey = "cursor_macos_white.png",
		Hotspot = Vector2.new(0.1875, 0.125),
		Tintable = false,
		SupportsContext = true,
	},
	Crosshair = {
		Name = "Crosshair",
		Label = "Precision",
		Url = BASE_ASSET_URL .. "cursor_macos_cross.png",
		CacheKey = "cursor_macos_cross.png",
		Hotspot = Vector2.new(0.5, 0.5),
		Tintable = true,
		SupportsContext = false,
	},
	Ring = {
		Name = "Ring",
		Label = "Glass Ring",
		Url = nil,
		CacheKey = nil,
		Hotspot = Vector2.new(0.5, 0.5),
		Tintable = true,
		SupportsContext = false,
	},
	Custom = {
		Name = "Custom",
		Label = "Custom",
		Url = nil,
		CacheKey = nil,
		Hotspot = Vector2.new(0.1875, 0.125),
		Tintable = true,
		SupportsContext = false,
	},
}

local CONTEXT_ASSETS = {
	Hand = {
		Url = BASE_ASSET_URL .. "cursor_macos_hand.png",
		CacheKey = "cursor_macos_hand.png",
		Hotspot = Vector2.new(0.375, 0.109),
	},
	Text = {
		Url = BASE_ASSET_URL .. "cursor_macos_ibeam.png",
		CacheKey = "cursor_macos_ibeam.png",
		Hotspot = Vector2.new(0.5, 0.5),
	},
}

local PRESET_ORDER = { "MacOS", "MacOSWhite", "Crosshair", "Ring", "Custom" }

local function getSharedEnv()
	if typeof(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and typeof(env) == "table" then
			return env
		end
	end
	return (typeof(shared) == "table" and shared) or (typeof(_G) == "table" and _G) or {}
end

local function normalizePreset(preset)
	if type(preset) ~= "string" then
		return "MacOS"
	end
	local l = string.lower((string.gsub(preset, "[%s_%-]+", "")))
	if l == "macoswhite" or l == "white" or l == "light" or l == "macoslight" then
		return "MacOSWhite"
	elseif l == "crosshair" or l == "cross" or l == "precision" then
		return "Crosshair"
	elseif l == "ring" or l == "glassring" or l == "dot" or l == "circle" or l == "ipad" then
		return "Ring"
	elseif l == "custom" then
		return "Custom"
	end
	return "MacOS"
end

local function hashStr(s)
	local h = 5381
	for i = 1, #s do
		h = ((h * 33) + string.byte(s, i)) % 4294967296
	end
	return string.format("%08x", h)
end

local function createManager()
	local Manager = {
		Version = 1,
		Enabled = false,
		Preset = "MacOS",
		Size = 24,
		Color = Color3.fromRGB(255, 255, 255),
		CustomImage = "",
		CustomHotspot = Vector2.new(0.1875, 0.125),
		OnlyOverUI = false,
		HideSystemCursor = true,
		HoverKind = "Default", -- "Default" | "Hand" | "Text"
		AssetCache = {},
		PendingAssets = {},
		Listeners = {},
		Windows = {},
		_Gui = nil,
		_Root = nil,
		_Scale = nil,
		_Image = nil,
		_Ring = nil,
		_RingStroke = nil,
		_RingDot = nil,
		_Fallback = nil,
		_Conns = {},
		_HasPointer = false,
		_IsPressed = false,
		_ActiveAsset = "",
	}

	local function notifyChange()
		for i = #Manager.Listeners, 1, -1 do
			local cb = Manager.Listeners[i]
			if type(cb) == "function" then
				pcall(cb, Manager)
			else
				table.remove(Manager.Listeners, i)
			end
		end
	end

	local function resolveAssetAsync(source, cacheName, onReady)
		if type(source) ~= "string" or source == "" then
			return
		end
		if
			string.find(source, "rbxassetid://", 1, true)
			or string.find(source, "rbxasset://", 1, true)
			or string.find(source, "rbxthumb://", 1, true)
		then
			onReady(source)
			return
		end
		if Manager.AssetCache[source] then
			onReady(Manager.AssetCache[source])
			return
		end
		if Manager.PendingAssets[source] then
			table.insert(Manager.PendingAssets[source], onReady)
			return
		end
		Manager.PendingAssets[source] = { onReady }

		task.spawn(function()
			local resolved = nil
			if getcustomasset and writefile and isfile and makefolder then
				local ok, res = pcall(function()
					local folder = "WindUI/cursors"
					pcall(makefolder, "WindUI")
					pcall(makefolder, folder)
					local fname = cacheName or ("custom_" .. hashStr(source) .. ".png")
					local filePath = folder .. "/" .. fname
					if not isfile(filePath) then
						local body = nil
						if Creator.Request then
							local reqOk, req = pcall(Creator.Request, {
								Url = source,
								Method = "GET",
								Headers = { ["User-Agent"] = "Roblox/WinInet" },
							})
							if reqOk and type(req) == "table" and type(req.Body) == "string" and #req.Body > 32 then
								body = req.Body
							end
						end
						if (not body or #body <= 32) and game.HttpGet then
							local gOk, gRes = pcall(function()
								return game:HttpGet(source)
							end)
							if gOk and type(gRes) == "string" and #gRes > 32 then
								body = gRes
							end
						end
						if body and #body > 32 then
							writefile(filePath, body)
						end
					end
					if isfile(filePath) then
						return getcustomasset(filePath)
					end
					return nil
				end)
				if ok and type(res) == "string" and res ~= "" then
					resolved = res
				end
			end

			local waiters = Manager.PendingAssets[source]
			Manager.PendingAssets[source] = nil
			if resolved then
				Manager.AssetCache[source] = resolved
				if waiters then
					for _, fn in ipairs(waiters) do
						pcall(fn, resolved)
					end
				end
			end
		end)
	end

	local function ensureGui()
		if Manager._Gui and Manager._Gui.Parent then
			return Manager._Gui
		end
		local guiParent = (gethui and gethui()) or CoreGui or (Players.LocalPlayer and Players.LocalPlayer:FindFirstChildOfClass("PlayerGui"))
		if not guiParent then
			return nil
		end

		local gui = Instance.new("ScreenGui")
		gui.Name = "WindUI/Cursor"
		gui.IgnoreGuiInset = true
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 2147483647
		gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		gui.Enabled = false
		ProtectGui(gui)
		gui.Parent = guiParent

		local root = Instance.new("Frame")
		root.Name = "CursorRoot"
		root.Size = UDim2.fromOffset(Manager.Size, Manager.Size)
		root.Position = UDim2.fromOffset(-100, -100)
		root.BackgroundTransparency = 1
		root.BorderSizePixel = 0
		root.Active = false
		root.ZIndex = 100
		root.Parent = gui

		local scale = Instance.new("UIScale")
		scale.Scale = 1
		scale.Parent = root

		local img = Instance.new("ImageLabel")
		img.Name = "CursorImage"
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.BorderSizePixel = 0
		img.ScaleType = Enum.ScaleType.Fit
		img.Image = ""
		img.Visible = false
		img.ZIndex = 2
		img.Parent = root

		-- Pure native macOS frosted glass ring cursor (zero external asset needed!)
		local ring = Instance.new("Frame")
		ring.Name = "GlassRing"
		ring.Size = UDim2.fromScale(0.78, 0.78)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ring.BackgroundTransparency = 0.86
		ring.BorderSizePixel = 0
		ring.Visible = false
		ring.ZIndex = 2
		ring.Parent = root
		local ringCorner = Instance.new("UICorner")
		ringCorner.CornerRadius = UDim.new(1, 0)
		ringCorner.Parent = ring
		local ringStroke = Instance.new("UIStroke")
		ringStroke.Thickness = 1.6
		ringStroke.Color = Color3.fromRGB(255, 255, 255)
		ringStroke.Transparency = 0.14
		ringStroke.Parent = ring
		local ringDot = Instance.new("Frame")
		ringDot.Name = "CenterDot"
		ringDot.Size = UDim2.fromOffset(3, 3)
		ringDot.AnchorPoint = Vector2.new(0.5, 0.5)
		ringDot.Position = UDim2.fromScale(0.5, 0.5)
		ringDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		ringDot.BorderSizePixel = 0
		ringDot.ZIndex = 3
		ringDot.Parent = ring
		local dotCorner = Instance.new("UICorner")
		dotCorner.CornerRadius = UDim.new(1, 0)
		dotCorner.Parent = ringDot

		-- Lightweight fallback pointer while retina PNG caches (never invisible!)
		local fallback = Instance.new("Frame")
		fallback.Name = "NativePointerFallback"
		fallback.Size = UDim2.fromOffset(10, 10)
		fallback.AnchorPoint = Vector2.new(0.5, 0.5)
		fallback.Position = UDim2.fromScale(0.1875, 0.125)
		fallback.Rotation = 45
		fallback.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
		fallback.BorderSizePixel = 0
		fallback.Visible = false
		fallback.ZIndex = 1
		fallback.Parent = root
		local fbCorner = Instance.new("UICorner")
		fbCorner.CornerRadius = UDim.new(0, 2)
		fbCorner.Parent = fallback
		local fbStroke = Instance.new("UIStroke")
		fbStroke.Thickness = 1.5
		fbStroke.Color = Color3.fromRGB(255, 255, 255)
		fbStroke.Parent = fallback

		Manager._Gui = gui
		Manager._Root = root
		Manager._Scale = scale
		Manager._Image = img
		Manager._Ring = ring
		Manager._RingStroke = ringStroke
		Manager._RingDot = ringDot
		Manager._Fallback = fallback
		return gui
	end

	local function isPointOverWindUI(px, py)
		for i = #Manager.Windows, 1, -1 do
			local win = Manager.Windows[i]
			if not win or win.Destroyed then
				table.remove(Manager.Windows, i)
			elseif not win.WorkspaceSuspended then
				local main = win.UIElements and win.UIElements.Main
				if main and main.Visible then
					local ap, as = main.AbsolutePosition, main.AbsoluteSize
					if px >= ap.X - 6 and px <= ap.X + as.X + 6 and py >= ap.Y - 6 and py <= ap.Y + as.Y + 6 then
						return true
					end
				end
				local bar = win.NavBar and win.NavBar.UIElements and win.NavBar.UIElements.Bar
				if bar and bar.Visible then
					local ap, as = bar.AbsolutePosition, bar.AbsoluteSize
					if px >= ap.X and px <= ap.X + as.X and py >= ap.Y and py <= ap.Y + as.Y then
						return true
					end
				end
				if win.IsSearchOpen and win:IsSearchOpen() then
					return true
				end
				if win.IsWorkspaceSwitcherOpen and win:IsWorkspaceSwitcherOpen() then
					return true
				end
			end
		end
		return false
	end

	local function applyVisuals()
		if not Manager._Root then
			return
		end
		local presetDef = PRESETS[Manager.Preset] or PRESETS.MacOS
		local sizePx = math.clamp(tonumber(Manager.Size) or 24, 14, 48)
		Manager._Root.Size = UDim2.fromOffset(sizePx, sizePx)

		local effectiveKind = Manager.HoverKind
		if presetDef.SupportsContext then
			local focused = nil
			pcall(function()
				focused = UserInputService:GetFocusedTextBox()
			end)
			if focused then
				effectiveKind = "Text"
			end
		else
			effectiveKind = "Default"
		end

		if Manager.Preset == "Ring" then
			Manager._Root.AnchorPoint = Vector2.new(0.5, 0.5)
			Manager._Image.Visible = false
			Manager._Fallback.Visible = false
			Manager._Ring.Visible = true
			Manager._RingStroke.Color = Manager.Color
			Manager._RingDot.BackgroundColor3 = Manager.Color
			Manager._Ring.BackgroundColor3 = Manager.Color
			return
		end

		Manager._Ring.Visible = false

		local targetUrl = presetDef.Url
		local targetCache = presetDef.CacheKey
		local targetHotspot = presetDef.Hotspot
		local tintColor = presetDef.Tintable and Manager.Color or Color3.new(1, 1, 1)

		if Manager.Preset == "Custom" then
			targetUrl = Manager.CustomImage
			targetCache = nil
			targetHotspot = Manager.CustomHotspot or Vector2.new(0.1875, 0.125)
			if not targetUrl or targetUrl == "" then
				-- Graceful fallback to default macOS arrow when Custom URL is empty
				targetUrl = PRESETS.MacOS.Url
				targetCache = PRESETS.MacOS.CacheKey
				targetHotspot = PRESETS.MacOS.Hotspot
				tintColor = Color3.new(1, 1, 1)
			end
		elseif presetDef.SupportsContext and CONTEXT_ASSETS[effectiveKind] then
			local ctx = CONTEXT_ASSETS[effectiveKind]
			targetUrl = ctx.Url
			targetCache = ctx.CacheKey
			targetHotspot = ctx.Hotspot
			tintColor = Color3.new(1, 1, 1)
		end

		Manager._Root.AnchorPoint = targetHotspot
		Manager._Image.ImageColor3 = tintColor

		if Manager._ActiveAsset == targetUrl and Manager._Image.Image ~= "" then
			Manager._Image.Visible = true
			Manager._Fallback.Visible = false
			return
		end

		local cached = (targetUrl and Manager.AssetCache[targetUrl])
			or (
				type(targetUrl) == "string"
				and (
					string.find(targetUrl, "rbxassetid://", 1, true)
					or string.find(targetUrl, "rbxasset://", 1, true)
					or string.find(targetUrl, "rbxthumb://", 1, true)
				)
				and targetUrl
			)

		if cached then
			Manager._ActiveAsset = targetUrl
			Manager._Image.Image = cached
			Manager._Image.Visible = true
			Manager._Fallback.Visible = false
		else
			Manager._Image.Visible = false
			Manager._Fallback.Visible = true
			Manager._Fallback.Position = UDim2.fromScale(targetHotspot.X, targetHotspot.Y)
			if targetUrl and targetUrl ~= "" then
				resolveAssetAsync(targetUrl, targetCache, function(assetId)
					if Manager._Root and Manager._Image then
						Manager._ActiveAsset = targetUrl
						Manager._Image.Image = assetId
						Manager._Image.Visible = true
						Manager._Fallback.Visible = false
					end
				end)
			end
		end
	end

	local function disconnectRuntime()
		for _, c in ipairs(Manager._Conns) do
			pcall(function()
				c:Disconnect()
			end)
		end
		Manager._Conns = {}
		pcall(function()
			UserInputService.MouseIconEnabled = true
		end)
		if Manager._Gui then
			Manager._Gui.Enabled = false
		end
	end

	local function connectRuntime()
		disconnectRuntime()
		if not Manager.Enabled then
			return
		end
		local gui = ensureGui()
		if not gui then
			return
		end

		-- Preload macOS Arrow, Hand, and I-Beam quietly in background so hover morphs are instant
		for _, ctx in pairs(CONTEXT_ASSETS) do
			resolveAssetAsync(ctx.Url, ctx.CacheKey, function() end)
		end
		if PRESETS[Manager.Preset] and PRESETS[Manager.Preset].Url then
			resolveAssetAsync(PRESETS[Manager.Preset].Url, PRESETS[Manager.Preset].CacheKey, function()
				applyVisuals()
			end)
		end

		applyVisuals()

		local isTouchOnly = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		Manager._HasPointer = not isTouchOnly

		table.insert(
			Manager._Conns,
			UserInputService.InputBegan:Connect(function(input)
				if not Manager.Enabled then
					return
				end
				if input.UserInputType == Enum.UserInputType.Touch then
					Manager._HasPointer = false
					return
				end
				if input.UserInputType == Enum.UserInputType.MouseButton1 then
					Manager._HasPointer = true
					Manager._IsPressed = true
					if Manager._Scale then
						pcall(function()
							TweenService:Create(
								Manager._Scale,
								TweenInfo.new(0.08, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
								{ Scale = 0.88 }
							):Play()
						end)
					end
				end
			end)
		)

		table.insert(
			Manager._Conns,
			UserInputService.InputEnded:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1 and Manager._IsPressed then
					Manager._IsPressed = false
					if Manager._Scale then
						pcall(function()
							TweenService:Create(
								Manager._Scale,
								TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
								{ Scale = 1 }
							):Play()
						end)
					end
				end
			end)
		)

		table.insert(
			Manager._Conns,
			UserInputService.InputChanged:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseMovement then
					Manager._HasPointer = true
				end
			end)
		)

		local lastKindCheck = 0
		table.insert(
			Manager._Conns,
			RunService.RenderStepped:Connect(function()
				if not Manager.Enabled or not Manager._Gui or not Manager._Root then
					return
				end

				-- Always yield to FPS LockCenter / touch-only screens
				local locked = false
				pcall(function()
					locked = UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
				end)
				if locked or not Manager._HasPointer then
					if Manager._Gui.Enabled then
						Manager._Gui.Enabled = false
					end
					if Manager.HideSystemCursor then
						pcall(function()
							UserInputService.MouseIconEnabled = true
						end)
					end
					return
				end

				local loc = UserInputService:GetMouseLocation()
				local showCustom = true
				if Manager.OnlyOverUI then
					showCustom = isPointOverWindUI(loc.X, loc.Y)
				end

				if showCustom then
					Manager._Root.Position = UDim2.fromOffset(math.floor(loc.X + 0.5), math.floor(loc.Y + 0.5))
					if not Manager._Gui.Enabled then
						Manager._Gui.Enabled = true
					end
					if Manager.HideSystemCursor then
						pcall(function()
							UserInputService.MouseIconEnabled = false
						end)
					end

					local now = os.clock()
					if now - lastKindCheck >= 0.08 then
						lastKindCheck = now
						applyVisuals()
					end
				else
					if Manager._Gui.Enabled then
						Manager._Gui.Enabled = false
					end
					pcall(function()
						UserInputService.MouseIconEnabled = true
					end)
				end
			end)
		)
	end

	function Manager:RegisterWindow(win)
		if not win then
			return
		end
		for _, w in ipairs(Manager.Windows) do
			if w == win then
				return
			end
		end
		table.insert(Manager.Windows, win)
	end

	function Manager:UnregisterWindow(win)
		for i = #Manager.Windows, 1, -1 do
			if Manager.Windows[i] == win or (Manager.Windows[i] and Manager.Windows[i].Destroyed) then
				table.remove(Manager.Windows, i)
			end
		end
		if #Manager.Windows == 0 and Manager.Enabled then
			Manager:SetEnabled(false)
		end
	end

	function Manager:SetEnabled(enabled)
		local nextVal = enabled and true or false
		if Manager.Enabled == nextVal and (not nextVal or #Manager._Conns > 0) then
			return nextVal
		end
		Manager.Enabled = nextVal
		if nextVal then
			connectRuntime()
		else
			disconnectRuntime()
		end
		notifyChange()
		return nextVal
	end

	function Manager:IsEnabled()
		return Manager.Enabled == true
	end

	function Manager:SetPreset(preset)
		local resolved = normalizePreset(preset)
		Manager.Preset = resolved
		Manager._ActiveAsset = ""
		applyVisuals()
		notifyChange()
		return resolved
	end

	function Manager:GetPreset()
		return Manager.Preset
	end

	function Manager:GetPresets()
		return PRESET_ORDER, PRESETS
	end

	function Manager:SetSize(px)
		Manager.Size = math.clamp(math.floor((tonumber(px) or 24) + 0.5), 14, 48)
		applyVisuals()
		notifyChange()
		return Manager.Size
	end

	function Manager:GetSize()
		return Manager.Size
	end

	function Manager:SetColor(col)
		if typeof(col) == "Color3" then
			Manager.Color = col
		elseif type(col) == "string" and string.sub(col, 1, 1) == "#" then
			local ok, parsed = pcall(Color3.fromHex, col)
			if ok then
				Manager.Color = parsed
			end
		end
		applyVisuals()
		notifyChange()
		return Manager.Color
	end

	function Manager:GetColor()
		return Manager.Color
	end

	function Manager:SetImage(imageOrUrl, hotspotX, hotspotY)
		local str = tostring(imageOrUrl or "")
		str = string.gsub(str, "^%s*(.-)%s*$", "%1")
		Manager.CustomImage = str
		if type(hotspotX) == "number" and type(hotspotY) == "number" then
			Manager.CustomHotspot = Vector2.new(math.clamp(hotspotX, 0, 1), math.clamp(hotspotY, 0, 1))
		end
		if str ~= "" then
			Manager.Preset = "Custom"
		end
		Manager._ActiveAsset = ""
		applyVisuals()
		notifyChange()
		return str
	end

	function Manager:GetImage()
		return Manager.CustomImage
	end

	function Manager:SetOnlyOverUI(onlyOver)
		Manager.OnlyOverUI = onlyOver and true or false
		notifyChange()
		return Manager.OnlyOverUI
	end

	function Manager:GetOnlyOverUI()
		return Manager.OnlyOverUI == true
	end

	function Manager:SetHoverState(kind)
		if kind ~= "Hand" and kind ~= "Text" then
			kind = "Default"
		end
		if Manager.HoverKind ~= kind then
			Manager.HoverKind = kind
			if Manager.Enabled then
				applyVisuals()
			end
		end
	end

	function Manager:Configure(cfg)
		if typeof(cfg) == "boolean" then
			Manager:SetEnabled(cfg)
			return Manager
		end
		if typeof(cfg) ~= "table" then
			return Manager
		end
		if cfg.Preset then
			Manager:SetPreset(cfg.Preset)
		end
		if cfg.Image or cfg.Asset or cfg.Url then
			Manager:SetImage(cfg.Image or cfg.Asset or cfg.Url, cfg.HotspotX, cfg.HotspotY)
		end
		if cfg.Size then
			Manager:SetSize(cfg.Size)
		end
		if cfg.Color then
			Manager:SetColor(cfg.Color)
		end
		if cfg.OnlyOverUI ~= nil then
			Manager:SetOnlyOverUI(cfg.OnlyOverUI)
		end
		if cfg.HideSystemCursor ~= nil then
			Manager.HideSystemCursor = cfg.HideSystemCursor and true or false
		end
		if cfg.Enabled ~= nil then
			Manager:SetEnabled(cfg.Enabled)
		end
		return Manager
	end

	function Manager:OnChange(cb)
		if type(cb) ~= "function" then
			return function() end
		end
		table.insert(Manager.Listeners, cb)
		return function()
			for i = #Manager.Listeners, 1, -1 do
				if Manager.Listeners[i] == cb then
					table.remove(Manager.Listeners, i)
					break
				end
			end
		end
	end

	function Manager:ResolvePreviewImage(presetName, onReady)
		if type(onReady) ~= "function" then
			return
		end
		local resolvedName = normalizePreset(presetName)
		local p = PRESETS[resolvedName]
		local url = (resolvedName == "Custom") and Manager.CustomImage or (p and p.Url)
		local cacheKey = (resolvedName == "Custom") and nil or (p and p.CacheKey)
		if not url or url == "" then
			return
		end
		if
			string.find(url, "rbxassetid://", 1, true)
			or string.find(url, "rbxasset://", 1, true)
			or string.find(url, "rbxthumb://", 1, true)
		then
			onReady(url)
		elseif Manager.AssetCache[url] then
			onReady(Manager.AssetCache[url])
		else
			resolveAssetAsync(url, cacheKey, onReady)
		end
	end

	return Manager
end

function CursorModule.Get()
	local env = getSharedEnv()
	if typeof(env.__WindUI_CustomCursor_v1) == "table" and env.__WindUI_CustomCursor_v1.Version == 1 then
		return env.__WindUI_CustomCursor_v1
	end
	local mgr = createManager()
	env.__WindUI_CustomCursor_v1 = mgr
	return mgr
end

return CursorModule
