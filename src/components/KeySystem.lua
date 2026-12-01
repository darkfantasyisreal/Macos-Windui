local KeySystem = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Lighting = cloneref(game:GetService("Lighting"))
local Players = cloneref(game:GetService("Players"))
local RunService = cloneref(game:GetService("RunService"))
local UserInputService = cloneref(game:GetService("UserInputService"))

local Creator = require("../modules/Creator")
local CursiveDraw = require("../modules/CursiveDraw")
local KeySystemClassic = require("./KeySystemClassic")
local New = Creator.New
local Tween = Creator.Tween

local function normalizeKeySystemType(raw)
	if type(raw) ~= "string" then
		return "New"
	end
	local s = string.lower((string.gsub(raw, "[%s_%-]+", "")))
	if s == "old" or s == "classic" or s == "legacy" or s == "card" or s == "dialog" or s == "windui" then
		return "Classic"
	end
	return "New"
end

KeySystem.NormalizeType = normalizeKeySystemType

local DEFAULT_KEY_BG_URL =
	"https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/main/assets/welcome_bg.png"

local CachedAssets = {}
local PendingDownloads = {}

local function isValidImageHeader(bytes)
	if type(bytes) ~= "string" or #bytes < 32 then
		return false
	end
	local b1, b2, b3, b4 = string.byte(bytes, 1, 4)
	if b1 == 137 and b2 == 80 and b3 == 78 and b4 == 71 then
		return true
	end
	if b1 == 255 and b2 == 216 and b3 == 255 then
		return true
	end
	if b1 == 82 and b2 == 73 and b3 == 70 and b4 == 70 then
		return true
	end
	return false
end

local function getImageExt(url)
	if type(url) ~= "string" then
		return ".png"
	end
	local clean = string.match(url, "^([^?#]+)") or url
	local ext = string.match(clean, "%.(%w+)$")
	if ext then
		ext = string.lower(ext)
		if ext == "png" or ext == "jpg" or ext == "jpeg" or ext == "webp" then
			return "." .. ext
		end
	end
	return ".png"
end

local function loadRemoteAsset(cacheKey, directSource, fallbackUrl, onReady)
	local src = (type(directSource) == "string" and directSource ~= "") and directSource or fallbackUrl
	if type(src) ~= "string" or src == "" then
		return
	end

	if
		string.find(src, "^rbxassetid://")
		or string.find(src, "^rbxasset://")
		or string.find(src, "^rbxthumb://")
	then
		onReady(src)
		return
	end

	local key = cacheKey .. "_" .. Creator.SanitizeFilename(src)
	if CachedAssets[key] then
		onReady(CachedAssets[key])
		return
	end
	if PendingDownloads[key] then
		table.insert(PendingDownloads[key], onReady)
		return
	end
	PendingDownloads[key] = { onReady }

	local function resolveAll(assetId)
		local cbs = PendingDownloads[key]
		PendingDownloads[key] = nil
		if assetId and assetId ~= "" then
			CachedAssets[key] = assetId
			if cbs then
				for _, cb in ipairs(cbs) do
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
			local assetsDir = "WindUI/WelcomeAssets"
			local filePath = assetsDir .. "/" .. cacheKey .. getImageExt(src)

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
				if not readOk or not isValidImageHeader(existing) then
					needDownload = true
				end
			end

			if needDownload and not RunService:IsStudio() and writefile and string.find(src, "^https?://") then
				local body = nil
				if Creator.Request then
					local reqOk, req = pcall(Creator.Request, {
						Url = src,
						Method = "GET",
						Headers = {
							["User-Agent"] = "Roblox/WinInet",
						},
					})
					if reqOk and type(req) == "table" and isValidImageHeader(req.Body) then
						body = req.Body
					end
				end
				if not body and game.HttpGet then
					local getOk, res = pcall(function()
						return game:HttpGet(src)
					end)
					if getOk and isValidImageHeader(res) then
						body = res
					end
				end
				if body then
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

function KeySystem.new(Config, Filename, func, keyValidator)
	Config = Config or {}
	local KeyConfig = typeof(Config.KeySystem) == "table" and Config.KeySystem or {}
	local ksType = normalizeKeySystemType(KeyConfig.Type or KeyConfig.Style or KeyConfig.Mode or Config.KeySystemType)
	if ksType == "Classic" then
		return KeySystemClassic.new(Config, Filename, func, keyValidator)
	end

	local WindUI = Config.WindUI
	local KeyParent = (WindUI and WindUI.ScreenGui and WindUI.ScreenGui.KeySystem)
		or (WindUI and WindUI.ScreenGui)

	local lp = Players.LocalPlayer
	local displayName = tostring(
		KeyConfig.PlayerName
			or (lp and lp.DisplayName ~= "" and lp.DisplayName)
			or (lp and lp.Name ~= "" and lp.Name)
			or "Player"
	)

	local hubTitle = tostring(KeyConfig.Title or Config.Title or "WindUI")
	local welcomeText = KeyConfig.GreetingText or ("Welcome " .. displayName)
	local promptText = tostring(
		KeyConfig.Note
			or KeyConfig.Description
			or KeyConfig.Desc
			or KeyConfig.Prompt
			or "Enter your key to continue"
	)
	local rawVersion = KeyConfig.Version or Config.Version or (WindUI and WindUI.Version) or "1.6"
	local versionStr = tostring(rawVersion)
	if not string.find(string.lower(versionStr), "^v") then
		versionStr = "v" .. versionStr
	end

	local bgSource = KeyConfig.Background
		or KeyConfig.BackgroundImage
		or KeyConfig.Image
		or (KeyConfig.Thumbnail and KeyConfig.Thumbnail.Image)
		or (typeof(Config.Background) == "string" and not string.find(Config.Background, "^video:") and Config.Background)
		or Config.BackgroundImage
	local bgTransparency = math.clamp(tonumber(KeyConfig.BackgroundTransparency) or 0, 0, 0.85)
	local skipIntro = KeyConfig.SkipIntro == true
	local drawDuration = skipIntro and 0 or math.clamp(tonumber(KeyConfig.IntroDuration) or 1.85, 0.8, 3.6)

	-- Compact, refined macOS Sequoia authentication card (zero bloat!)
	local CARD_W = 380
	local CARD_H = 216
	local CORNER_R = 16
	local PILL_W = 270
	local BTN_GAP = 10
	local BTN_W = math.floor((PILL_W - BTN_GAP) / 2) -- 130px each, flush with 270px key input!

	local Services = {}
	local EnteredKey = tostring(KeyConfig.Default or "")
	local isMasked = KeyConfig.Masked == true
	local Connections = {}
	local destroyed = false
	local resolved = false

	local function track(sig, fn)
		local c = Creator.AddSignal(sig, fn)
		table.insert(Connections, c)
		return c
	end

	local blurEffect
	pcall(function()
		blurEffect = New("BlurEffect", {
			Name = "WindUIKeySystemBlur",
			Size = 0,
			Parent = Lighting,
		})
	end)

	local Backdrop = New("Frame", {
		Name = "KeySystemBackdrop",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundColor3 = Color3.fromHex("#050608"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 9990,
		Parent = KeyParent,
	})

	local function getTargetScale()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local availX = math.max(240, vp.X - 36)
		local availY = math.max(180, vp.Y - 48)
		local scaleX = availX / CARD_W
		local scaleY = availY / CARD_H
		return math.clamp(math.min(scaleX, scaleY, 1), 0.65, 1)
	end

	local targetScale = getTargetScale()
	local WindowScale = New("UIScale", {
		Scale = targetScale * 0.94,
	})

	local CardHost = New("Frame", {
		Name = "MacKeyHost",
		Size = UDim2.fromOffset(CARD_W, CARD_H),
		Position = UDim2.new(0.5, 0, 0.5, 12),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 9994,
		Parent = Backdrop,
	}, {
		WindowScale,
	})

	local CardShadow = New("ImageLabel", {
		Name = "KeyWindowShadow",
		Size = UDim2.new(1, 88, 1, 88),
		Position = UDim2.new(0.5, 0, 0.5, 8),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = "rbxassetid://8992230677",
		ImageColor3 = Color3.fromHex("#000000"),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(99, 99, 99, 99),
		ZIndex = 1,
		Parent = CardHost,
	})

	local CardBorderStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.fromHex("#FFFFFF"),
		Transparency = 0.78,
	}, {
		New("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.4, 0.45),
				NumberSequenceKeypoint.new(1, 0.78),
			}),
		}),
	})

	-- Single-level CanvasGroup hardware-clips full-bleed wallpaper & Ken Burns zoom cleanly to 16px corners
	local KeyWindow = New("CanvasGroup", {
		Name = "MacKeyWindow",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromHex("#090A0D"),
		BackgroundTransparency = 0,
		GroupTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
		ZIndex = 2,
		Parent = CardHost,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, CORNER_R) }),
		CardBorderStroke,
	})

	-- Layer 1: Full-Bleed Wallpaper with gentle Ken Burns breath
	local BgScale = New("UIScale", { Scale = 1.03 })
	local BgImage = New("ImageLabel", {
		Name = "KeyBackgroundImage",
		Size = UDim2.fromScale(1.08, 1.08),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = "",
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 1,
		Parent = KeyWindow,
	}, {
		BgScale,
	})

	-- Subtle dark monochrome vignette keeping typography crystal clear over any wallpaper
	New("Frame", {
		Name = "EditorialScrim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromHex("#050608"),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = KeyWindow,
	}, {
		New("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.46),
				NumberSequenceKeypoint.new(0.5, 0.34),
				NumberSequenceKeypoint.new(1.0, 0.20),
			}),
		}),
	})

	-- 1px top specular glass hairline
	New("Frame", {
		Name = "TopMeniscus",
		Size = UDim2.new(1, -32, 0, 1),
		Position = UDim2.new(0.5, 0, 0, 1),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0.80,
		BorderSizePixel = 0,
		ZIndex = 8,
		Parent = KeyWindow,
	}, {
		New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, 0.2),
				NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.75, 0.2),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})

	if workspace.CurrentCamera then
		track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function()
			if not destroyed then
				targetScale = getTargetScale()
				WindowScale.Scale = targetScale
			end
		end)
	end

	local function disconnectAll()
		for _, c in ipairs(Connections) do
			pcall(function()
				c:Disconnect()
			end)
		end
		Connections = {}
	end

	local CursiveWelcome = nil
	local function cleanupAndClose(isSuccess)
		if destroyed then
			return
		end
		destroyed = true
		disconnectAll()
		local exitScale = targetScale * (isSuccess and 1.03 or 0.95)
		Tween(Backdrop, 0.24, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(KeyWindow, 0.22, { GroupTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(CardShadow, 0.20, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(WindowScale, 0.24, { Scale = exitScale }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		if blurEffect then
			Tween(blurEffect, 0.24, { Size = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
		task.delay(0.26, function()
			if CursiveWelcome and CursiveWelcome.Destroy then
				pcall(function()
					CursiveWelcome:Destroy()
				end)
			end
			if blurEffect and blurEffect.Parent then
				blurEffect:Destroy()
			end
			if Backdrop and Backdrop.Parent then
				Backdrop:Destroy()
			end
		end)
	end

	local function resolveResult(ok)
		if resolved then
			return
		end
		resolved = true
		if func then
			func(ok)
		end
	end

	-- Invisible draggable top zone + quiet minimal close button (no heavy chrome bar!)
	local DragZone = New("Frame", {
		Name = "DragZone",
		Size = UDim2.new(1, 0, 0, 34),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 10,
		Parent = KeyWindow,
	})
	Creator.Drag(CardHost, { DragZone })

	local CloseBtn = New("TextButton", {
		Name = "CloseBtn",
		Size = UDim2.fromOffset(20, 20),
		Position = UDim2.new(1, -10, 0, 10),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "×",
		TextSize = 15,
		TextColor3 = Color3.fromHex("#FFFFFF"),
		TextTransparency = 0.56,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		AutoButtonColor = false,
		ZIndex = 14,
		Parent = KeyWindow,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	track(CloseBtn.MouseEnter, function()
		Tween(CloseBtn, 0.12, { BackgroundTransparency = 0.88, TextTransparency = 0.08 }):Play()
	end)
	track(CloseBtn.MouseLeave, function()
		Tween(CloseBtn, 0.12, { BackgroundTransparency = 1, TextTransparency = 0.56 }):Play()
	end)
	track(CloseBtn.MouseButton1Click, function()
		cleanupAndClose(false)
		resolveResult(false)
	end)

	-- === HERO PERSISTENT "Welcome {user}" CURSIVE CALLIGRAPHY ===
	-- Phase 1: Hand-writes "Welcome {user}" stroke-by-stroke at 60 FPS (EditableImage / Anti-Aliased PNG)!
	-- Phase 2: STAYS visible and glides smoothly up to Center-Top!
	local WelcomeScale = New("UIScale", { Scale = skipIntro and 0.82 or 0.96 })

	local WelcomeHeroHolder = New("TextButton", {
		Name = "WelcomeHeroHolder",
		Size = UDim2.fromOffset(CARD_W - 36, 56),
		Position = skipIntro and UDim2.new(0.5, 0, 0, 27) or UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = not skipIntro,
		ZIndex = 9,
		Parent = KeyWindow,
	}, {
		WelcomeScale,
	})

	CursiveWelcome = CursiveDraw.CreateCanvas(welcomeText, {
		Name = "WelcomeCursiveCanvas",
		MaxWidth = CARD_W - 38,
		Height = 56,
		StepsPerBezier = 10,
		Color = Color3.fromHex("#FFFFFF"),
		Parent = WelcomeHeroHolder,
	})
	if skipIntro then
		CursiveWelcome:SetProgress(1)
	else
		CursiveWelcome:SetProgress(0)
	end

	-- === PHASE 2: CLEAN ICON-FREE MACOS LOGIN FORM (rises gently below Center-Top "Welcome {user}") ===
	local LoginForm = New("Frame", {
		Name = "MacLoginForm",
		Size = UDim2.new(1, -32, 0, 130),
		Position = UDim2.new(0.5, 0, 0, skipIntro and 48 or 62),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Visible = skipIntro,
		ZIndex = 7,
		Parent = KeyWindow,
	})

	-- Quiet centered instruction prompt ("Enter your key to continue")
	local PromptLabel = New("TextLabel", {
		Name = "KeyPromptLabel",
		Size = UDim2.new(1, 0, 0, 16),
		Position = UDim2.new(0.5, 0, 0, 0),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Text = promptText,
		RichText = true,
		TextSize = 11,
		TextColor3 = Color3.fromHex("#D4D4D8"),
		TextTransparency = skipIntro and 0.30 or 1,
		TextTruncate = "AtEnd",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
		TextXAlignment = "Center",
		Parent = LoginForm,
	})

	-- Minimalist macOS Frosted Key Input Capsule (ZERO icons inside!)
	local PillStroke = New("UIStroke", {
		Thickness = 1,
		Color = Color3.fromHex("#FFFFFF"),
		Transparency = skipIntro and 0.74 or 1,
	})

	local InputSlot = New("Frame", {
		Name = "KeyInputSlot",
		Size = UDim2.fromOffset(PILL_W, 34),
		Position = UDim2.new(0.5, 0, 0, 26),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = LoginForm,
	})

	local InputPill = New("Frame", {
		Name = "MacLoginInputPill",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = skipIntro and 0.88 or 1,
		BorderSizePixel = 0,
		Parent = InputSlot,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		PillStroke,
	})

	local MaskDisplayLabel
	local KeyTextBox = New("TextBox", {
		Name = "KeyInputBox",
		Size = UDim2.new(1, -28, 1, 0),
		Position = UDim2.new(0, 14, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = EnteredKey,
		PlaceholderText = KeyConfig.Placeholder or "Enter key...",
		PlaceholderColor3 = Color3.fromHex("#A8A8B3"),
		TextColor3 = Color3.fromHex("#FFFFFF"),
		TextTransparency = (isMasked or not skipIntro) and 1 or 0,
		TextSize = 13,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextXAlignment = "Center",
		ClearTextOnFocus = false,
		ClipsDescendants = true,
		ZIndex = 3,
		Parent = InputPill,
	})

	if isMasked then
		MaskDisplayLabel = New("TextLabel", {
			Name = "MaskedDots",
			Size = KeyTextBox.Size,
			Position = KeyTextBox.Position,
			BackgroundTransparency = 1,
			Text = string.rep("•", #EnteredKey),
			TextColor3 = Color3.fromHex("#FFFFFF"),
			TextTransparency = skipIntro and 0 or 1,
			TextSize = 15,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Bold),
			TextXAlignment = "Center",
			ClipsDescendants = true,
			Visible = (#EnteredKey > 0),
			ZIndex = 2,
			Parent = InputPill,
		})
	end

	track(KeyTextBox:GetPropertyChangedSignal("Text"), function()
		EnteredKey = tostring(KeyTextBox.Text or "")
		if MaskDisplayLabel then
			MaskDisplayLabel.Text = string.rep("•", #EnteredKey)
			MaskDisplayLabel.Visible = (#EnteredKey > 0)
		end
	end)

	local savedPosBeforeKeyboard = nil
	track(KeyTextBox.Focused, function()
		Tween(InputPill, 0.16, { BackgroundTransparency = 0.82 }):Play()
		Tween(PillStroke, 0.16, { Color = Color3.fromHex("#FFFFFF"), Transparency = 0.42 }):Play()
		if UserInputService.TouchEnabled and CardHost and CardHost.Position.Y.Offset == 0 then
			savedPosBeforeKeyboard = CardHost.Position
			Tween(
				CardHost,
				0.26,
				{ Position = UDim2.new(CardHost.Position.X.Scale, CardHost.Position.X.Offset, 0.35, 0) },
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			):Play()
		end
	end)
	track(KeyTextBox.FocusLost, function()
		Tween(InputPill, 0.16, { BackgroundTransparency = 0.88 }):Play()
		Tween(PillStroke, 0.16, { Color = Color3.fromHex("#FFFFFF"), Transparency = 0.74 }):Play()
		if savedPosBeforeKeyboard and CardHost and not destroyed then
			local restorePos = savedPosBeforeKeyboard
			savedPosBeforeKeyboard = nil
			Tween(CardHost, 0.26, { Position = restorePos }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end)

	-- Subtle inline feedback line (quiet until copy / wrong key / verified)
	local StatusLabel = New("TextLabel", {
		Name = "LoginStatusLabel",
		Size = UDim2.new(1, 0, 0, 14),
		Position = UDim2.new(0.5, 0, 0, 64),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 10,
		TextColor3 = Color3.fromHex("#D4D4D8"),
		TextTransparency = 1,
		TextTruncate = "AtEnd",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextXAlignment = "Center",
		Parent = LoginForm,
	})

	-- TWO Symmetrical Typographic macOS Login User Buttons (ZERO icons, aligned flush to 270px pill!)
	local ButtonsRow = New("Frame", {
		Name = "MacLoginButtons",
		Size = UDim2.fromOffset(PILL_W, 32),
		Position = UDim2.new(0.5, 0, 0, 84),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		Parent = LoginForm,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			HorizontalAlignment = "Center",
			VerticalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, BTN_GAP),
		}),
	})

	local function createMacLoginButton(opts)
		local isPrimary = opts.Primary == true
		local btnScale = New("UIScale", { Scale = 1 })
		local btnStroke = New("UIStroke", {
			Thickness = 1,
			Color = Color3.fromHex("#FFFFFF"),
			Transparency = skipIntro and (isPrimary and 0.45 or 0.76) or 1,
		})

		local lbl = New("TextLabel", {
			Name = "BtnTitle",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = opts.Title,
			TextSize = 12,
			TextColor3 = isPrimary and Color3.fromHex("#0A0B0E") or Color3.fromHex("#FFFFFF"),
			TextTransparency = skipIntro and (isPrimary and 0 or 0.10) or 1,
			FontFace = Font.new(Creator.Font, isPrimary and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium),
			TextXAlignment = "Center",
			TextYAlignment = "Center",
		})

		local btn = New("TextButton", {
			Name = opts.Name,
			Size = UDim2.fromOffset(BTN_W, 30),
			BackgroundColor3 = Color3.fromHex("#FFFFFF"),
			BackgroundTransparency = skipIntro and (isPrimary and 0.06 or 0.87) or 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			LayoutOrder = opts.Order or 1,
			Parent = ButtonsRow,
		}, {
			btnScale,
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			btnStroke,
			lbl,
		})

		track(btn.MouseEnter, function()
			Tween(btnScale, 0.14, { Scale = 1.025 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if not isPrimary then
				Tween(btn, 0.14, { BackgroundTransparency = 0.80 }):Play()
				Tween(btnStroke, 0.14, { Transparency = 0.56 }):Play()
			else
				Tween(btn, 0.14, { BackgroundTransparency = 0 }):Play()
			end
		end)
		track(btn.MouseLeave, function()
			Tween(btnScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if not isPrimary then
				Tween(btn, 0.14, { BackgroundTransparency = 0.87 }):Play()
				Tween(btnStroke, 0.14, { Transparency = 0.76 }):Play()
			else
				Tween(btn, 0.14, { BackgroundTransparency = 0.06 }):Play()
			end
		end)
		track(btn.MouseButton1Down, function()
			Tween(btnScale, 0.08, { Scale = 0.95 }):Play()
		end)
		track(btn.InputEnded, function()
			Tween(btnScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		end)
		if opts.Callback then
			track(btn.MouseButton1Click, opts.Callback)
		end

		return {
			Button = btn,
			Stroke = btnStroke,
			Label = lbl,
			Primary = isPrimary,
		}
	end

	-- === BOTTOM FOOTER: LEFT VERSION TAG(S) + RIGHT SUBTLE HUB TITLE WATERMARK ===
	local FooterBar = New("Frame", {
		Name = "KeyFooterBar",
		Size = UDim2.new(1, -28, 0, 18),
		Position = UDim2.new(0.5, 0, 1, -10),
		AnchorPoint = Vector2.new(0.5, 1),
		BackgroundTransparency = 1,
		ZIndex = 8,
		Parent = KeyWindow,
	})

	local TagsHolder = New("Frame", {
		Name = "VersionTags",
		Size = UDim2.new(0.55, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		Parent = FooterBar,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			HorizontalAlignment = "Left",
			VerticalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 5),
		}),
	})

	local tagItems = {}
	table.insert(tagItems, versionStr)
	if type(KeyConfig.Tags) == "table" then
		for _, t in ipairs(KeyConfig.Tags) do
			if tostring(t) ~= "" and #tagItems < 3 then
				table.insert(tagItems, tostring(t))
			end
		end
	end

	for idx, tagText in ipairs(tagItems) do
		New("Frame", {
			Name = "Tag_" .. tostring(idx),
			Size = UDim2.fromOffset(0, 16),
			AutomaticSize = "X",
			BackgroundColor3 = Color3.fromHex("#FFFFFF"),
			BackgroundTransparency = 0.91,
			BorderSizePixel = 0,
			LayoutOrder = idx,
			Parent = TagsHolder,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", {
				Thickness = 1,
				Color = Color3.fromHex("#FFFFFF"),
				Transparency = 0.84,
			}),
			New("UIPadding", {
				PaddingLeft = UDim.new(0, 7),
				PaddingRight = UDim.new(0, 7),
			}),
			New("TextLabel", {
				Size = UDim2.fromOffset(0, 16),
				AutomaticSize = "X",
				BackgroundTransparency = 1,
				Text = tagText,
				TextSize = 9,
				TextColor3 = Color3.fromHex("#FFFFFF"),
				TextTransparency = 0.34,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
				TextXAlignment = "Center",
				TextYAlignment = "Center",
			}),
		})
	end

	local WatermarkLabel = New("TextLabel", {
		Name = "HubWatermark",
		Size = UDim2.new(0.45, 0, 1, 0),
		Position = UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		Text = hubTitle,
		TextSize = 10,
		TextColor3 = Color3.fromHex("#FFFFFF"),
		TextTransparency = 0.56,
		TextTruncate = "AtEnd",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextXAlignment = "Right",
		TextYAlignment = "Center",
		Parent = FooterBar,
	})

	-- Optional compact text-only Services Drawer (when KeyConfig.API providers are supplied)
	local ServicesDrawer
	local toggleServicesDrawer
	if KeyConfig.API and type(KeyConfig.API) == "table" and #KeyConfig.API > 0 then
		local drawerOpen = false
		local drawerScale = New("UIScale", { Scale = 0.94 })
		local DrawerList = New("Frame", {
			Name = "List",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = "Y",
			BackgroundTransparency = 1,
		}, {
			New("UIPadding", {
				PaddingTop = UDim.new(0, 5),
				PaddingBottom = UDim.new(0, 5),
				PaddingLeft = UDim.new(0, 6),
				PaddingRight = UDim.new(0, 6),
			}),
			New("UIListLayout", {
				FillDirection = "Vertical",
				Padding = UDim.new(0, 2),
				SortOrder = "LayoutOrder",
			}),
		})

		ServicesDrawer = New("Frame", {
			Name = "ServicesDrawer",
			Size = UDim2.new(0, PILL_W, 0, 0),
			AutomaticSize = "Y",
			Position = UDim2.new(0.5, 0, 1, -34),
			AnchorPoint = Vector2.new(0.5, 1),
			BackgroundColor3 = Color3.fromHex("#111216"),
			BackgroundTransparency = 0.06,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 20,
			Parent = KeyWindow,
		}, {
			drawerScale,
			New("UICorner", { CornerRadius = UDim.new(0, 10) }),
			New("UIStroke", {
				Thickness = 1,
				Color = Color3.fromHex("#FFFFFF"),
				Transparency = 0.76,
			}),
			DrawerList,
		})

		for idx, i in next, KeyConfig.API do
			local serviceDef = WindUI and WindUI.Services and WindUI.Services[i.Type]
			if serviceDef then
				local args = {}
				for _, argName in next, serviceDef.Args do
					table.insert(args, i[argName])
				end
				local serviceInstance = serviceDef.New(table.unpack(args))
				serviceInstance.Type = i.Type
				table.insert(Services, serviceInstance)

				local providerTitle = tostring(i.Title or serviceDef.Name or i.Type or "Key Provider")
				local rowBtn = New("TextButton", {
					Size = UDim2.new(1, 0, 0, 26),
					BackgroundColor3 = Color3.fromHex("#FFFFFF"),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Text = providerTitle,
					TextSize = 11,
					TextColor3 = Color3.fromHex("#FFFFFF"),
					TextTransparency = 0.12,
					FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
					AutoButtonColor = false,
					LayoutOrder = idx,
					Parent = DrawerList,
				}, {
					New("UICorner", { CornerRadius = UDim.new(0, 6) }),
				})

				track(rowBtn.MouseEnter, function()
					Tween(rowBtn, 0.10, { BackgroundTransparency = 0.88 }):Play()
				end)
				track(rowBtn.MouseLeave, function()
					Tween(rowBtn, 0.10, { BackgroundTransparency = 1 }):Play()
				end)
				track(rowBtn.MouseButton1Click, function()
					if serviceInstance.Copy then
						pcall(serviceInstance.Copy)
					end
					StatusLabel.TextColor3 = Color3.fromHex("#E6E6EA")
					StatusLabel.Text = "Copied " .. providerTitle .. " link"
					Tween(StatusLabel, 0.14, { TextTransparency = 0.12 }):Play()
					ServicesDrawer.Visible = false
					drawerOpen = false
					if WindUI and WindUI.Notify then
						WindUI:Notify({
							Title = providerTitle,
							Content = "Copied key link to clipboard.",
							Duration = 2.5,
						})
					end
				end)
			end
		end

		toggleServicesDrawer = function()
			drawerOpen = not drawerOpen
			ServicesDrawer.Visible = drawerOpen
			if drawerOpen then
				drawerScale.Scale = 0.94
				Tween(drawerScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
			end
		end
	end

	-- Authentic macOS Login Shake on Wrong Key
	local function shakeInputPill()
		if destroyed or not InputPill or not InputPill.Parent then
			return
		end
		task.spawn(function()
			local offsets = { -9, 8, -6, 4, -2, 0 }
			for _, dx in ipairs(offsets) do
				if destroyed or not InputPill or not InputPill.Parent then
					return
				end
				Tween(
					InputPill,
					0.04,
					{ Position = UDim2.new(0, dx, 0, 0) },
					Enum.EasingStyle.Sine,
					Enum.EasingDirection.InOut
				):Play()
				task.wait(0.04)
			end
		end)
	end

	local RightLoginBtn
	local function handleSuccess(key)
		if resolved then
			return
		end
		if KeyConfig.SaveKey and writefile and Filename then
			pcall(writefile, (Config.Folder or "Temp") .. "/" .. tostring(Filename) .. ".key", tostring(key))
		end

		Tween(PillStroke, 0.20, { Color = Color3.fromHex("#30D158"), Transparency = 0.22 }):Play()
		if RightLoginBtn then
			RightLoginBtn.Label.Text = "Unlocked"
			Tween(RightLoginBtn.Button, 0.20, {
				BackgroundColor3 = Color3.fromHex("#30D158"),
				BackgroundTransparency = 0.05,
			}):Play()
			Tween(RightLoginBtn.Label, 0.18, { TextColor3 = Color3.fromHex("#FFFFFF") }):Play()
		end
		StatusLabel.TextColor3 = Color3.fromHex("#30D158")
		StatusLabel.Text = "Verified"
		Tween(StatusLabel, 0.16, { TextTransparency = 0.06 }):Play()

		task.delay(0.36, function()
			cleanupAndClose(true)
			task.delay(0.22, function()
				resolveResult(true)
			end)
		end)
	end

	local function handleFailure(message)
		local errText = tostring(message or "Incorrect key. Please try again.")
		StatusLabel.TextColor3 = Color3.fromHex("#FF6961")
		StatusLabel.Text = errText
		Tween(StatusLabel, 0.14, { TextTransparency = 0.08 }):Play()
		Tween(PillStroke, 0.12, { Color = Color3.fromHex("#FF453A"), Transparency = 0.20 }):Play()
		shakeInputPill()
		task.delay(0.65, function()
			if not destroyed and not resolved then
				Tween(PillStroke, 0.24, { Color = Color3.fromHex("#FFFFFF"), Transparency = 0.74 }):Play()
			end
		end)
	end

	local verifying = false
	local function submitKey()
		if verifying or resolved or destroyed then
			return
		end
		local key = tostring((KeyTextBox and KeyTextBox.Text ~= "" and KeyTextBox.Text) or EnteredKey or "")
		if key == "" then
			handleFailure("Please enter a key.")
			return
		end

		verifying = true
		StatusLabel.TextColor3 = Color3.fromHex("#D4D4D8")
		StatusLabel.Text = "Verifying..."
		Tween(StatusLabel, 0.12, { TextTransparency = 0.22 }):Play()

		local validator = keyValidator or KeyConfig.KeyValidator
		if validator then
			local ok, validOrErr = pcall(validator, key)
			verifying = false
			if ok and validOrErr then
				handleSuccess(key)
			else
				handleFailure(not ok and validOrErr or "Invalid key.")
			end
		elseif not KeyConfig.API then
			verifying = false
			local expected = KeyConfig.Key
			local isKey = false
			if type(expected) == "table" then
				for _, candidate in next, expected do
					if tostring(candidate) == key then
						isKey = true
						break
					end
				end
			elseif expected ~= nil then
				isKey = (tostring(expected) == key)
			end

			if isKey then
				handleSuccess(key)
			else
				handleFailure("Incorrect key. Please try again.")
			end
		else
			local isSuccess, result
			for _, service in next, Services do
				local ok, success, res = pcall(service.Verify, key)
				if ok and success then
					isSuccess, result = true, res
					break
				end
				result = ok and res or success
			end
			verifying = false

			if isSuccess then
				handleSuccess(key)
			else
				handleFailure(result or "Key verification failed.")
			end
		end
	end

	-- 2 Minimal macOS Login Buttons (ZERO icons!)
	local LeftLoginBtn
	if KeyConfig.URL then
		LeftLoginBtn = createMacLoginButton({
			Name = "GetKeyBtn",
			Title = KeyConfig.GetKeyTitle or "Get Key",
			Primary = false,
			Order = 1,
			Callback = function()
				pcall(function()
					if setclipboard then
						setclipboard(tostring(KeyConfig.URL))
					elseif toclipboard then
						toclipboard(tostring(KeyConfig.URL))
					end
				end)
				StatusLabel.TextColor3 = Color3.fromHex("#E6E6EA")
				StatusLabel.Text = "Key link copied to clipboard"
				Tween(StatusLabel, 0.16, { TextTransparency = 0.12 }):Play()
				if WindUI and WindUI.Notify then
					WindUI:Notify({
						Title = hubTitle,
						Content = "Copied key link to clipboard.",
						Duration = 2.5,
					})
				end
			end,
		})
	elseif toggleServicesDrawer then
		LeftLoginBtn = createMacLoginButton({
			Name = "GetKeyBtn",
			Title = KeyConfig.GetKeyTitle or "Get Key",
			Primary = false,
			Order = 1,
			Callback = function()
				toggleServicesDrawer()
			end,
		})
	else
		LeftLoginBtn = createMacLoginButton({
			Name = "CancelBtn",
			Title = KeyConfig.CancelTitle or "Cancel",
			Primary = false,
			Order = 1,
			Callback = function()
				cleanupAndClose(false)
				resolveResult(false)
			end,
		})
	end

	RightLoginBtn = createMacLoginButton({
		Name = "SignInBtn",
		Title = KeyConfig.SubmitTitle or "Sign In",
		Primary = true,
		Order = 2,
		Callback = submitKey,
	})

	track(KeyTextBox.FocusLost, function(enterPressed)
		if enterPressed then
			submitKey()
		end
	end)

	-- Load background wallpaper asynchronously
	local bgLoaded = false
	loadRemoteAsset("welcome_bg_v1", bgSource, DEFAULT_KEY_BG_URL, function(assetId)
		if destroyed then
			return
		end
		BgImage.Image = assetId
		bgLoaded = true
		Tween(BgImage, 0.42, { ImageTransparency = bgTransparency }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end)

	-- === PHASE 2 TRANSITION: CURSIVE "Welcome {user}" STAYS & GLIDES UP TO CENTER-TOP, LOGIN FORM RISES BELOW ===
	local loginRevealed = skipIntro
	local function revealLoginStage()
		if loginRevealed or destroyed then
			return
		end
		loginRevealed = true
		WelcomeHeroHolder.Active = false

		-- Lock cursive calligraphy fully drawn & glide smoothly from Center -> Center-Top!
		CursiveWelcome:SetProgress(1)
		Tween(
			WelcomeHeroHolder,
			0.48,
			{ Position = UDim2.new(0.5, 0, 0, 27) },
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.Out
		):Play()
		Tween(WelcomeScale, 0.48, { Scale = 0.82 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		-- Reveal compact macOS Login form cleanly underneath
		LoginForm.Visible = true
		LoginForm.Position = UDim2.new(0.5, 0, 0, 64)
		Tween(
			LoginForm,
			0.44,
			{ Position = UDim2.new(0.5, 0, 0, 50) },
			Enum.EasingStyle.Exponential,
			Enum.EasingDirection.Out
		):Play()

		task.delay(0.06, function()
			if destroyed then return end
			Tween(PromptLabel, 0.34, { TextTransparency = 0.30 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end)

		task.delay(0.12, function()
			if destroyed then return end
			Tween(InputPill, 0.34, { BackgroundTransparency = 0.88 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(PillStroke, 0.34, { Transparency = 0.74 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if not isMasked then
				Tween(KeyTextBox, 0.34, { TextTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			elseif MaskDisplayLabel then
				Tween(MaskDisplayLabel, 0.34, { TextTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
		end)

		task.delay(0.18, function()
			if destroyed then return end
			for _, b in ipairs({ LeftLoginBtn, RightLoginBtn }) do
				if b then
					Tween(b.Button, 0.34, { BackgroundTransparency = b.Primary and 0.06 or 0.87 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
					Tween(b.Stroke, 0.34, { Transparency = b.Primary and 0.45 or 0.76 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
					Tween(b.Label, 0.34, { TextTransparency = b.Primary and 0 or 0.10 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end
			end
		end)
	end

	-- Tap-to-skip gracefully during writing
	track(WelcomeHeroHolder.MouseButton1Click, function()
		if not loginRevealed then
			revealLoginStage()
		end
	end)

	-- 60 FPS RenderStepped Driver: Live Stroke-by-Stroke Apple iPadOS Cursive Writing + Ken Burns Wallpaper
	local elapsed = 0
	local kenBurnsClock = 0
	local drawStart = 0.14
	local drawSpan = math.clamp(drawDuration * 0.78, 0.75, 2.4)

	track(RunService.RenderStepped, function(rawDt)
		if destroyed then
			return
		end
		local dt = math.clamp(rawDt or (1 / 60), 0.001, 0.05)
		elapsed = elapsed + dt

		if bgLoaded then
			kenBurnsClock = kenBurnsClock + dt
			BgScale.Scale = 1.035 + math.sin(kenBurnsClock * 0.24) * 0.016
		end

		if not loginRevealed then
			if elapsed >= drawStart then
				local t = math.clamp((elapsed - drawStart) / drawSpan, 0, 1)
				-- Natural Apple Pencil writing rhythm (72% steady calligraphic glide + 28% smoothstep ease)
				local smooth = 0.72 * t + 0.28 * (t * t * (3 - 2 * t))
				CursiveWelcome:SetProgress(smooth)
			end
			if elapsed >= drawDuration then
				revealLoginStage()
			end
		end
	end)

	-- Crisp Entrance
	Tween(Backdrop, 0.28, { BackgroundTransparency = 0.40 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	Tween(KeyWindow, 0.32, { GroupTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	Tween(CardShadow, 0.34, { ImageTransparency = 0.50 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	Tween(CardHost, 0.36, { Position = UDim2.new(0.5, 0, 0.5, 0) }, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out):Play()
	Tween(WindowScale, 0.36, { Scale = targetScale }, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out):Play()
	if blurEffect then
		Tween(blurEffect, 0.38, { Size = 18 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end
	if not skipIntro then
		Tween(WelcomeScale, drawSpan, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end

	return {
		KeySystemType = "New",
		Backdrop = Backdrop,
		Card = KeyWindow,
		WelcomeHolder = WelcomeHeroHolder,
		WelcomeText = welcomeText,
		CursiveWelcome = CursiveWelcome,
		LoginForm = LoginForm,
		PromptLabel = PromptLabel,
		InputPill = InputPill,
		InputBox = KeyTextBox,
		LeftButton = LeftLoginBtn and LeftLoginBtn.Button,
		RightButton = RightLoginBtn and RightLoginBtn.Button,
		StatusLabel = StatusLabel,
		FooterBar = FooterBar,
		TagsHolder = TagsHolder,
		WatermarkLabel = WatermarkLabel,
		RevealLogin = revealLoginStage,
		Submit = submitKey,
		Close = function()
			cleanupAndClose(false)
			resolveResult(false)
		end,
	}
end

return KeySystem
