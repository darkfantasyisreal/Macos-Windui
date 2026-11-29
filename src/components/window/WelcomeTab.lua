local WelcomeTab = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local RunService = cloneref(game:GetService("RunService"))

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

-- 1024x1024 (4x10 = 40 frames, 256x102 cell with 1px bilinear-safe gutter -> 254x100 inner rect)
local DEFAULT_HELLO_SHEET_URL =
	"https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/main/assets/welcome_hello_sheet.png"
local DEFAULT_WELCOME_BG_URL =
	"https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/main/assets/welcome_bg.png"

local HELLO_COLS = 4
local HELLO_TOTAL = 40
local HELLO_CELL_W = 256
local HELLO_CELL_H = 102
local HELLO_INNER_SIZE = Vector2.new(HELLO_CELL_W - 2, HELLO_CELL_H - 2)

local CachedAssets = {}
local PendingDownloads = {}

local function getHelloFrameOffset(frameIdx)
	local idx = math.clamp(math.floor(frameIdx), 0, HELLO_TOTAL - 1)
	local col = idx % HELLO_COLS
	local row = math.floor(idx / HELLO_COLS)
	return Vector2.new(col * HELLO_CELL_W + 1, row * HELLO_CELL_H + 1)
end

local function isValidImageHeader(bytes)
	if type(bytes) ~= "string" or #bytes < 32 then
		return false
	end
	local b1, b2, b3, b4 = string.byte(bytes, 1, 4)
	-- PNG (\137PNG), JPEG (\255\216\255), WEBP (RIFF)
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

	-- Direct Roblox asset ID or rbxthumb / rbxasset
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

function WelcomeTab.Create(Window, WindUI, Config)
	Config = typeof(Config) == "table" and Config or {}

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

	local tabTitle = Config.TabTitle or "Welcome"
	local tabIcon = Config.Icon or resolveMacIcon("sfsymbols:sparkles", "sparkles")
	local greetingText = Config.Greeting or "hello"
	local useHelloCalligraphy = string.lower(tostring(greetingText)) == "hello"
	local hubBadge = Config.Badge or ("MACOS EDITION • v" .. tostring(WindUI and WindUI.Version or "1.6"))
	local hubTitle = Config.Title or Window.Title or "WindUI"
	local hubSubtitle = Config.Subtitle or Window.Author or "Designed with macOS Sequoia clarity"
	local hubDescription = Config.Description
		or Config.IntroText
		or Config.Content
		or "Welcome to your workspace. Everything is crafted for speed, clarity, and effortless control across desktop and mobile."
	local ctaText = Config.ButtonText or Config.ActionText or "Get Started"
	local hideTopbar = Config.HideTopbar ~= false
	local replayOnSelect = Config.ReplayOnSelect ~= false
	local bgTransparency = math.clamp(tonumber(Config.BackgroundTransparency) or 0, 0, 0.9)

	local highlights = Config.Highlights
	if typeof(highlights) ~= "table" then
		highlights = {
			{ Icon = resolveMacIcon("sfsymbols:sparkles", "sparkles"), Text = "60 FPS Clear Liquid Glass" },
			{ Icon = resolveMacIcon("sfsymbols:sliderHorizontal3", "sliders-horizontal"), Text = "Native macOS Controls" },
			{ Icon = resolveMacIcon("sfsymbols:command", "command"), Text = "Keybinds & Instant Search" },
		}
	end

	-- Hide Welcome tab pill in NewForm bottom NavBar by default (opt-in via ShowInNavBar = true)
	local showInNavBar = (Config.ShowInNavBar == true) or (Config.HideInNavBar == false)
	local hideInNavBar = not showInNavBar

	-- Create real Tab in TabModule (hidden in bottom NavBar by default so NewForm stays clean!)
	local Tab = Window:Tab({
		Title = tabTitle,
		Icon = tabIcon,
		ShowTabTitle = false,
		_IsWelcomeTab = true,
		_HideInNavBar = hideInNavBar,
	})
	Tab._IsWelcomeTab = true
	Tab._HideInNavBar = hideInNavBar
	Tab._HideTopbarOnSelect = hideTopbar

	-- Replace default empty scrolling content inside Tab's container with full-bleed Welcome Stage!
	local container = Window.TabModule and Window.TabModule.Containers and Window.TabModule.Containers[Tab.Index]
	if container then
		for _, child in ipairs(container:GetChildren()) do
			child.Visible = false
		end
	end

	local Connections = {}
	local function track(sig, fn)
		local conn = Creator.AddSignal(sig, fn)
		table.insert(Connections, conn)
		return conn
	end

	-- Full-bleed Welcome Stage filling the entire MainBar (CanvasGroup hardware-clips BgImage & scrims cleanly to macOS rounded corners!)
	local Stage = New("CanvasGroup", {
		Name = "WelcomeStage",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromHex("#090A0D"),
		BackgroundTransparency = 0,
		GroupTransparency = 0,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = container,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, Window.UICorner or 14) }),
	})

	-- 1. Full-Bleed Background Image Layer (overscanned 1.06x for silky ambient Ken Burns breath!)
	local BgScale = New("UIScale", { Scale = 1.02 })
	local BgImage = New("ImageLabel", {
		Name = "WelcomeBackgroundImage",
		Size = UDim2.fromScale(1.06, 1.06),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = "",
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Crop,
		ZIndex = 1,
		Parent = Stage,
	}, {
		BgScale,
	})

	-- Editorial Left-to-Right Scrim (keeps left Hub introduction text crisp over ANY custom wallpaper!)
	local ScrimGrad = New("UIGradient", {
		Rotation = 0,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.0, Color3.fromHex("#050608")),
			ColorSequenceKeypoint.new(0.55, Color3.fromHex("#07080B")),
			ColorSequenceKeypoint.new(1.0, Color3.fromHex("#08090D")),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0.0, 0.24),
			NumberSequenceKeypoint.new(0.52, 0.48),
			NumberSequenceKeypoint.new(1.0, 0.72),
		}),
	})

	local EditorialScrim = New("Frame", {
		Name = "EditorialScrim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = Stage,
	}, {
		ScrimGrad,
	})

	-- Subtle Bottom Vignette
	local BottomVignette = New("Frame", {
		Name = "BottomVignette",
		Size = UDim2.new(1, 0, 0.42, 0),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = Color3.fromHex("#050608"),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = Stage,
	}, {
		New("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 1),
				NumberSequenceKeypoint.new(1.0, 0.45),
			}),
		}),
	})

	-- 2. Main Editorial 2-Column Content Grid (38px top safe area so 3 traffic lights NEVER overlap!)
	local ContentRoot = New("Frame", {
		Name = "WelcomeContent",
		Size = UDim2.new(1, -48, 1, -54),
		Position = UDim2.new(0, 24, 0, 38),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = Stage,
	})

	-- === LEFT COLUMN: Hub Introduction, Masked Animated Title, Description, Highlights & CTA ===
	local LeftColumn = New("Frame", {
		Name = "LeftIntroColumn",
		Size = UDim2.new(0.58, -8, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = ContentRoot,
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			HorizontalAlignment = "Left",
			VerticalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 6),
		}),
	})

	-- Monochrome Frosted Eyebrow Badge
	local BadgeLabel = New("TextLabel", {
		Name = "BadgeText",
		Size = UDim2.fromOffset(0, 18),
		AutomaticSize = "X",
		BackgroundTransparency = 1,
		Text = string.upper(tostring(hubBadge)),
		TextSize = 9,
		TextColor3 = Color3.fromHex("#E6E6E6"),
		TextTransparency = 1,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		TextXAlignment = "Center",
	})

	local BadgeStroke = New("UIStroke", {
		Thickness = 1,
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
	})

	local BadgePill = New("Frame", {
		Name = "EyebrowBadge",
		Size = UDim2.fromOffset(0, 20),
		AutomaticSize = "X",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = LeftColumn,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		BadgeStroke,
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 9),
			PaddingRight = UDim.new(0, 9),
		}),
		BadgeLabel,
	})

	-- Animated Hub Title with smooth clipped ink-sweep reveal
	local TitleClipMask = New("Frame", {
		Name = "HubTitleMask",
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		LayoutOrder = 2,
		Parent = LeftColumn,
	})

	local HubTitleLabel = New("TextLabel", {
		Name = "HubTitle",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = hubTitle,
		TextSize = 22,
		TextColor3 = Color3.fromHex("#FFFFFF"),
		TextTransparency = 1,
		TextTruncate = "AtEnd",
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Bold),
		TextXAlignment = "Left",
		TextYAlignment = "Center",
		Parent = TitleClipMask,
	})

	local HubSubtitleLabel = New("TextLabel", {
		Name = "HubSubtitle",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		Text = hubSubtitle,
		TextSize = 12,
		TextColor3 = Color3.fromHex("#D4D4D8"),
		TextTransparency = 1,
		TextWrapped = true,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextXAlignment = "Left",
		Visible = (hubSubtitle ~= nil and hubSubtitle ~= ""),
		LayoutOrder = 3,
		Parent = LeftColumn,
	})

	local HubDescLabel = New("TextLabel", {
		Name = "HubDescription",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		Text = hubDescription,
		TextSize = 11,
		LineHeight = 1.35,
		TextColor3 = Color3.fromHex("#C8C8CE"),
		TextTransparency = 1,
		TextWrapped = true,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
		TextXAlignment = "Left",
		LayoutOrder = 4,
		Parent = LeftColumn,
	})

	-- Concise monochrome highlight list (max 3 clean rows, zero neon clutter)
	local HighlightsHolder = New("Frame", {
		Name = "HighlightsHolder",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		LayoutOrder = 5,
		Visible = (#highlights > 0),
		Parent = LeftColumn,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, 3),
			PaddingBottom = UDim.new(0, 3),
		}),
		New("UIListLayout", {
			FillDirection = "Vertical",
			HorizontalAlignment = "Left",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 4),
		}),
	})

	local highlightItems = {}
	for idx, item in ipairs(highlights) do
		if idx <= 3 then
			local rowText = typeof(item) == "table" and (item.Text or item.Title or "") or tostring(item)
			local rowIconName = typeof(item) == "table" and item.Icon or resolveMacIcon("sfsymbols:checkmark", "check")
			local rowIcon = Creator.Image(
				rowIconName,
				"WelcomeHL_" .. tostring(idx),
				0,
				Window.Folder,
				"Welcome",
				true,
				false,
				"Icon"
			)
			rowIcon.Size = UDim2.fromOffset(12, 12)
			rowIcon.LayoutOrder = 1
			if rowIcon:FindFirstChild("ImageLabel") then
				rowIcon.ImageLabel.ImageColor3 = Color3.fromHex("#E6E6E6")
				rowIcon.ImageLabel.ImageTransparency = 1
			end

			local rowLabel = New("TextLabel", {
				Size = UDim2.new(1, -20, 0, 15),
				BackgroundTransparency = 1,
				Text = rowText,
				TextSize = 11,
				TextColor3 = Color3.fromHex("#DCDCE2"),
				TextTransparency = 1,
				TextTruncate = "AtEnd",
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				TextXAlignment = "Left",
				LayoutOrder = 2,
			})

			local rowFrame = New("Frame", {
				Name = "Highlight_" .. tostring(idx),
				Size = UDim2.new(1, 0, 0, 16),
				BackgroundTransparency = 1,
				LayoutOrder = idx,
				Parent = HighlightsHolder,
			}, {
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					SortOrder = "LayoutOrder",
					Padding = UDim.new(0, 7),
				}),
				rowIcon,
				rowLabel,
			})

			table.insert(highlightItems, { Frame = rowFrame, Icon = rowIcon, Label = rowLabel })
		end
	end

	-- Primary CTA Row ("Get Started ->" crisp monochrome glass pill + subtle Replay icon button)
	local ActionRow = New("Frame", {
		Name = "WelcomeActions",
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		LayoutOrder = 6,
		Parent = LeftColumn,
	}, {
		New("UIPadding", { PaddingTop = UDim.new(0, 4) }),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Left",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 8),
		}),
	})

	local CtaScale = New("UIScale", { Scale = 1 })
	local CtaArrow = Creator.Image(
		resolveMacIcon("sfsymbols:arrowRight", "arrow-right"),
		"WelcomeCtaArrow",
		0,
		Window.Folder,
		"Welcome",
		true,
		false,
		"Icon"
	)
	CtaArrow.Size = UDim2.fromOffset(12, 12)
	CtaArrow.LayoutOrder = 2
	if CtaArrow:FindFirstChild("ImageLabel") then
		CtaArrow.ImageLabel.ImageColor3 = Color3.fromHex("#0A0B0E")
		CtaArrow.ImageLabel.ImageTransparency = 1
	end

	local CtaLabel = New("TextLabel", {
		Name = "Label",
		Size = UDim2.fromOffset(0, 28),
		AutomaticSize = "X",
		BackgroundTransparency = 1,
		Text = ctaText,
		TextSize = 12,
		TextColor3 = Color3.fromHex("#0A0B0E"),
		TextTransparency = 1,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		LayoutOrder = 1,
	})

	local GetStartedBtn = New("TextButton", {
		Name = "GetStartedBtn",
		Size = UDim2.fromOffset(0, 30),
		AutomaticSize = "X",
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		LayoutOrder = 1,
		Parent = ActionRow,
	}, {
		CtaScale,
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 14),
			PaddingRight = UDim.new(0, 12),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 6),
		}),
		CtaLabel,
		CtaArrow,
	})

	local ReplayScale = New("UIScale", { Scale = 1 })
	local ReplayStroke = New("UIStroke", {
		Thickness = 1,
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
	})
	local ReplayIcon = Creator.Image(
		resolveMacIcon("sfsymbols:arrowClockwise", "rotate-cw"),
		"WelcomeReplay",
		0,
		Window.Folder,
		"Welcome",
		true,
		false,
		"Icon"
	)
	ReplayIcon.Size = UDim2.fromOffset(13, 13)
	ReplayIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	ReplayIcon.Position = UDim2.fromScale(0.5, 0.5)
	if ReplayIcon:FindFirstChild("ImageLabel") then
		ReplayIcon.ImageLabel.ImageColor3 = Color3.fromHex("#FFFFFF")
		ReplayIcon.ImageLabel.ImageTransparency = 1
	end

	local ReplayBtn = New("TextButton", {
		Name = "ReplayHelloBtn",
		Size = UDim2.fromOffset(30, 30),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		LayoutOrder = 2,
		Parent = ActionRow,
	}, {
		ReplayScale,
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		ReplayStroke,
		ReplayIcon,
	})

	-- === RIGHT COLUMN: Iconic iPadOS 60 FPS "hello" Cursive Calligraphy Drawing Stage ===
	local RightHero = New("Frame", {
		Name = "RightHelloStage",
		Size = UDim2.new(0.42, -4, 1, 0),
		Position = UDim2.new(0.58, 4, 0, 0),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = ContentRoot,
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			HorizontalAlignment = "Center",
			VerticalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 6),
		}),
	})

	-- Aspect-locked 254:100 stage so cursive "hello" NEVER stretches at any window width!
	local HelloScale = New("UIScale", { Scale = 1 })
	local HelloStage = New("TextButton", {
		Name = "HelloCalligraphyStage",
		Size = UDim2.new(1, 0, 0, 96),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		LayoutOrder = 1,
		Parent = RightHero,
	}, {
		HelloScale,
		New("UIAspectRatioConstraint", {
			AspectRatio = 254 / 100,
			AspectType = Enum.AspectType.FitWithinMaxSize,
			DominantAxis = Enum.DominantAxis.Width,
		}),
	})

	-- Dual Porter-Duff Cross-Faded 60 FPS "hello" Calligraphy Layers
	local HelloSpriteA = New("ImageLabel", {
		Name = "HelloStrokeA",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "",
		ImageColor3 = Color3.fromHex("#FFFFFF"),
		ImageRectSize = HELLO_INNER_SIZE,
		ImageRectOffset = getHelloFrameOffset(0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = 2,
		Parent = HelloStage,
	})

	local HelloSpriteB = New("ImageLabel", {
		Name = "HelloStrokeB",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "",
		ImageColor3 = Color3.fromHex("#FFFFFF"),
		ImageRectSize = HELLO_INNER_SIZE,
		ImageRectOffset = getHelloFrameOffset(0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Stretch,
		ZIndex = 3,
		Parent = HelloStage,
	})

	-- Custom Greeting / Instant Offline Fallback: smooth left-to-right calligraphic clip reveal
	local FallbackClip = New("Frame", {
		Name = "HelloFallbackClip",
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = not useHelloCalligraphy,
		ZIndex = 4,
		Parent = HelloStage,
	})

	local FallbackGreetingLabel = New("TextLabel", {
		Name = "FallbackGreeting",
		Size = UDim2.fromOffset(240, 90),
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		Text = tostring(greetingText),
		TextSize = 44,
		TextColor3 = Color3.fromHex("#FFFFFF"),
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Light, Enum.FontStyle.Italic),
		TextXAlignment = "Center",
		TextYAlignment = "Center",
		Parent = FallbackClip,
	})

	local HelloCaption = New("TextLabel", {
		Name = "HelloCaption",
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Text = Config.GreetingCaption or "Tap to replay",
		TextSize = 10,
		TextColor3 = Color3.fromHex("#C8C8CE"),
		TextTransparency = 1,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextXAlignment = "Center",
		LayoutOrder = 2,
		Parent = RightHero,
	})

	-- Animation State Machine (60 FPS RenderStepped — auto-pauses at 0% CPU when Welcome is hidden!)
	local helloSheetLoaded = false
	local bgLoaded = false
	local animPlaying = false
	local animElapsed = 0
	local animDuration = math.clamp(tonumber(Config.DrawDuration) or 1.75, 0.8, 3.5)
	local animToken = 0
	local kenBurnsClock = 0
	local hasPlayedOnce = false

	local function applyWelcomeTheme()
		if Window.Destroyed then
			return
		end
		local light = isLightTheme()
		if light then
			Stage.BackgroundColor3 = Color3.fromHex("#EAECEF")
			ScrimGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#F5F6F8")),
				ColorSequenceKeypoint.new(0.55, Color3.fromHex("#EDF0F4")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#E6E9EF")),
			})
			ScrimGrad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.14),
				NumberSequenceKeypoint.new(0.55, 0.36),
				NumberSequenceKeypoint.new(1.0, 0.62),
			})
			BottomVignette.BackgroundColor3 = Color3.fromHex("#E6E9EF")
			BadgePill.BackgroundColor3 = Color3.fromHex("#000000")
			BadgeStroke.Color = Color3.fromHex("#000000")
			BadgeLabel.TextColor3 = Color3.fromHex("#1C1C1E")
			HubTitleLabel.TextColor3 = Color3.fromHex("#0D0D0F")
			HubSubtitleLabel.TextColor3 = Color3.fromHex("#3A3A3C")
			HubDescLabel.TextColor3 = Color3.fromHex("#3C3C43")
			for _, h in ipairs(highlightItems) do
				h.Label.TextColor3 = Color3.fromHex("#2C2C2E")
				if h.Icon:FindFirstChild("ImageLabel") then
					h.Icon.ImageLabel.ImageColor3 = Color3.fromHex("#1C1C1E")
				end
			end
			GetStartedBtn.BackgroundColor3 = Color3.fromHex("#111214")
			CtaLabel.TextColor3 = Color3.fromHex("#FFFFFF")
			if CtaArrow:FindFirstChild("ImageLabel") then
				CtaArrow.ImageLabel.ImageColor3 = Color3.fromHex("#FFFFFF")
			end
			ReplayBtn.BackgroundColor3 = Color3.fromHex("#000000")
			ReplayStroke.Color = Color3.fromHex("#000000")
			if ReplayIcon:FindFirstChild("ImageLabel") then
				ReplayIcon.ImageLabel.ImageColor3 = Color3.fromHex("#111214")
			end
			HelloSpriteA.ImageColor3 = Color3.fromHex("#111214")
			HelloSpriteB.ImageColor3 = Color3.fromHex("#111214")
			FallbackGreetingLabel.TextColor3 = Color3.fromHex("#111214")
			HelloCaption.TextColor3 = Color3.fromHex("#525258")
		else
			Stage.BackgroundColor3 = Color3.fromHex("#090A0D")
			ScrimGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0.0, Color3.fromHex("#050608")),
				ColorSequenceKeypoint.new(0.55, Color3.fromHex("#07080B")),
				ColorSequenceKeypoint.new(1.0, Color3.fromHex("#08090D")),
			})
			ScrimGrad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0.0, 0.24),
				NumberSequenceKeypoint.new(0.52, 0.48),
				NumberSequenceKeypoint.new(1.0, 0.72),
			})
			BottomVignette.BackgroundColor3 = Color3.fromHex("#050608")
			BadgePill.BackgroundColor3 = Color3.fromHex("#FFFFFF")
			BadgeStroke.Color = Color3.fromHex("#FFFFFF")
			BadgeLabel.TextColor3 = Color3.fromHex("#EAEAEA")
			HubTitleLabel.TextColor3 = Color3.fromHex("#FFFFFF")
			HubSubtitleLabel.TextColor3 = Color3.fromHex("#D4D4D8")
			HubDescLabel.TextColor3 = Color3.fromHex("#C8C8CE")
			for _, h in ipairs(highlightItems) do
				h.Label.TextColor3 = Color3.fromHex("#DCDCE2")
				if h.Icon:FindFirstChild("ImageLabel") then
					h.Icon.ImageLabel.ImageColor3 = Color3.fromHex("#EAEAEA")
				end
			end
			GetStartedBtn.BackgroundColor3 = Color3.fromHex("#FFFFFF")
			CtaLabel.TextColor3 = Color3.fromHex("#0A0B0E")
			if CtaArrow:FindFirstChild("ImageLabel") then
				CtaArrow.ImageLabel.ImageColor3 = Color3.fromHex("#0A0B0E")
			end
			ReplayBtn.BackgroundColor3 = Color3.fromHex("#FFFFFF")
			ReplayStroke.Color = Color3.fromHex("#FFFFFF")
			if ReplayIcon:FindFirstChild("ImageLabel") then
				ReplayIcon.ImageLabel.ImageColor3 = Color3.fromHex("#FFFFFF")
			end
			HelloSpriteA.ImageColor3 = Color3.fromHex("#FFFFFF")
			HelloSpriteB.ImageColor3 = Color3.fromHex("#FFFFFF")
			FallbackGreetingLabel.TextColor3 = Color3.fromHex("#FFFFFF")
			HelloCaption.TextColor3 = Color3.fromHex("#C8C8CE")
		end
	end

	applyWelcomeTheme()
	if Creator.OnThemeChange then
		local disconnectTheme = Creator:OnThemeChange(applyWelcomeTheme)
		if disconnectTheme then
			table.insert(Connections, { Disconnect = disconnectTheme })
		end
	end

	-- Load 40-frame Apple "hello" calligraphy spritesheet & Welcome Background Image asynchronously
	if useHelloCalligraphy then
		loadRemoteAsset("welcome_hello_sheet_v1", Config.HelloSheetAsset, Config.HelloSheetUrl or DEFAULT_HELLO_SHEET_URL, function(assetId)
			if Window.Destroyed then
				return
			end
			HelloSpriteA.Image = assetId
			HelloSpriteB.Image = assetId
			helloSheetLoaded = true
			FallbackClip.Visible = false
			-- If animation already completed while downloading, snap cleanly to final crisp frame 39
			if hasPlayedOnce and not animPlaying then
				HelloSpriteA.ImageRectOffset = getHelloFrameOffset(HELLO_TOTAL - 1)
				HelloSpriteA.ImageTransparency = 0
				HelloSpriteB.ImageTransparency = 1
			end
		end)
	end

	local function loadWelcomeBackground(sourceUrl, targetTransparency)
		bgTransparency = math.clamp(tonumber(targetTransparency) or bgTransparency or 0, 0, 0.9)
		local resolvedSrc = sourceUrl
		if (resolvedSrc == nil or resolvedSrc == "") and typeof(Window.Background) == "string" and not string.find(Window.Background, "^video:") then
			resolvedSrc = Window.Background
		end
		loadRemoteAsset("welcome_bg_v1", resolvedSrc, DEFAULT_WELCOME_BG_URL, function(assetId)
			if Window.Destroyed then
				return
			end
			BgImage.Image = assetId
			bgLoaded = true
			Tween(BgImage, 0.45, { ImageTransparency = bgTransparency }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end)
	end

	loadWelcomeBackground(Config.Background or Config.BackgroundImage, Config.BackgroundTransparency)

	-- Choreographed iPadOS Welcome Reveal (Stroke-Drawing "hello" + Staggered Left Hub Intro!)
	function Tab:PlayAnimation()
		if Window.Destroyed then
			return
		end
		animToken = animToken + 1
		local myToken = animToken
		hasPlayedOnce = true
		animElapsed = 0
		animPlaying = true

		-- Reset Left Intro elements to crisp pre-reveal state
		BadgePill.BackgroundTransparency = 1
		BadgeStroke.Transparency = 1
		BadgeLabel.TextTransparency = 1

		HubTitleLabel.Position = UDim2.new(0, 0, 0, 22)
		HubTitleLabel.TextTransparency = 1

		HubSubtitleLabel.TextTransparency = 1
		HubDescLabel.TextTransparency = 1

		for _, h in ipairs(highlightItems) do
			h.Label.TextTransparency = 1
			if h.Icon:FindFirstChild("ImageLabel") then
				h.Icon.ImageLabel.ImageTransparency = 1
			end
		end

		GetStartedBtn.BackgroundTransparency = 1
		CtaLabel.TextTransparency = 1
		if CtaArrow:FindFirstChild("ImageLabel") then
			CtaArrow.ImageLabel.ImageTransparency = 1
		end
		ReplayBtn.BackgroundTransparency = 1
		ReplayStroke.Transparency = 1
		if ReplayIcon:FindFirstChild("ImageLabel") then
			ReplayIcon.ImageLabel.ImageTransparency = 1
		end
		HelloCaption.TextTransparency = 1

		-- Reset "hello" calligraphy to Frame 0 (blank pen start)
		HelloScale.Scale = 0.96
		HelloSpriteA.ImageRectOffset = getHelloFrameOffset(0)
		HelloSpriteB.ImageRectOffset = getHelloFrameOffset(0)
		HelloSpriteA.ImageTransparency = 1
		HelloSpriteB.ImageTransparency = 1
		Tween(HelloScale, animDuration * 0.9, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		-- If custom greeting OR spritesheet hasn't downloaded yet, run smooth calligraphic clip-wipe fallback!
		if not useHelloCalligraphy or not helloSheetLoaded then
			FallbackClip.Visible = true
			FallbackClip.Size = UDim2.new(0, 0, 1, 0)
			FallbackGreetingLabel.Size = UDim2.new(0, math.max(HelloStage.AbsoluteSize.X > 0 and HelloStage.AbsoluteSize.X or 200, 160), 1, 0)
			Tween(FallbackClip, animDuration * 0.85, { Size = UDim2.new(1, 0, 1, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut):Play()
		end

		-- Beat 1 (0.12s): Eyebrow badge appears cleanly
		task.delay(0.12, function()
			if animToken ~= myToken or Window.Destroyed then
				return
			end
			local light = isLightTheme()
			Tween(BadgePill, 0.34, { BackgroundTransparency = light and 0.91 or 0.86 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(BadgeStroke, 0.34, { Transparency = light and 0.86 or 0.82 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(BadgeLabel, 0.34, { TextTransparency = 0.12 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end)

		-- Beat 2 (0.28s): Hub Title glides cleanly upward out of its clip mask!
		task.delay(0.28, function()
			if animToken ~= myToken or Window.Destroyed then
				return
			end
			Tween(HubTitleLabel, 0.56, {
				Position = UDim2.new(0, 0, 0, 0),
				TextTransparency = 0,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end)

		-- Beat 3 (0.48s): Subtitle & Hub Description glide in softly
		task.delay(0.48, function()
			if animToken ~= myToken or Window.Destroyed then
				return
			end
			Tween(HubSubtitleLabel, 0.44, { TextTransparency = 0.22 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(HubDescLabel, 0.50, { TextTransparency = 0.16 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end)

		-- Beat 4 (0.68s+): Staggered concise highlights
		for idx, h in ipairs(highlightItems) do
			task.delay(0.66 + (idx - 1) * 0.08, function()
				if animToken ~= myToken or Window.Destroyed then
					return
				end
				Tween(h.Label, 0.36, { TextTransparency = 0.14 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				if h.Icon:FindFirstChild("ImageLabel") then
					Tween(h.Icon.ImageLabel, 0.36, { ImageTransparency = 0.10 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end
			end)
		end

		-- Beat 5 (0.90s): Primary Get Started button & Replay glass button
		task.delay(0.90, function()
			if animToken ~= myToken or Window.Destroyed then
				return
			end
			local light = isLightTheme()
			Tween(GetStartedBtn, 0.38, { BackgroundTransparency = 0.06 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(CtaLabel, 0.38, { TextTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if CtaArrow:FindFirstChild("ImageLabel") then
				Tween(CtaArrow.ImageLabel, 0.38, { ImageTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			Tween(ReplayBtn, 0.38, { BackgroundTransparency = light and 0.90 or 0.86 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(ReplayStroke, 0.38, { Transparency = light and 0.84 or 0.78 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if ReplayIcon:FindFirstChild("ImageLabel") then
				Tween(ReplayIcon.ImageLabel, 0.38, { ImageTransparency = 0.14 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
		end)

		-- Beat 6 (animDuration * 0.82): Subtle caption fades in as "hello" flourish finishes
		task.delay(animDuration * 0.82, function()
			if animToken ~= myToken or Window.Destroyed then
				return
			end
			Tween(HelloCaption, 0.42, { TextTransparency = 0.48 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end)
	end

	function Tab:SetBackground(newSource, transparency)
		loadWelcomeBackground(newSource, transparency)
		return Tab
	end

	-- 60 FPS RenderStepped Driver for "hello" Calligraphy Stroke-Drawing + Gentle Ambient Wallpaper Breath
	track(RunService.RenderStepped, function(rawDt)
		if Window.Destroyed or Window.WorkspaceSuspended or not container or not container.Visible then
			return
		end
		local dt = math.clamp(rawDt or (1 / 60), 0.001, 0.05)

		-- Ultra-serene Ken Burns background breathing (1.015 .. 1.045)
		if bgLoaded then
			kenBurnsClock = kenBurnsClock + dt
			BgScale.Scale = 1.03 + math.sin(kenBurnsClock * 0.22) * 0.015
		end

		if animPlaying and useHelloCalligraphy and helloSheetLoaded then
			animElapsed = animElapsed + dt
			local p = math.clamp(animElapsed / animDuration, 0, 1)
			local pos = p * (HELLO_TOTAL - 1)
			local f0 = math.clamp(math.floor(pos), 0, HELLO_TOTAL - 1)
			local f1 = math.clamp(f0 + 1, 0, HELLO_TOTAL - 1)
			local frac = pos - f0

			-- Exact Porter-Duff zero-pulse 60 FPS cross-fade between progressive calligraphy frames
			local targetAlpha = 1.0
			local aB = targetAlpha * frac
			local aA = (targetAlpha - aB) / math.max(1 - aB, 0.001)

			HelloSpriteA.ImageRectOffset = getHelloFrameOffset(f0)
			HelloSpriteB.ImageRectOffset = getHelloFrameOffset(f1)
			HelloSpriteA.ImageTransparency = 1 - math.clamp(aA, 0, 1)
			HelloSpriteB.ImageTransparency = 1 - math.clamp(aB, 0, 1)

			if p >= 1 then
				animPlaying = false
				HelloSpriteA.ImageRectOffset = getHelloFrameOffset(HELLO_TOTAL - 1)
				HelloSpriteA.ImageTransparency = 0
				HelloSpriteB.ImageTransparency = 1
			end
		elseif animPlaying and (not useHelloCalligraphy or not helloSheetLoaded) then
			animElapsed = animElapsed + dt
			if animElapsed >= animDuration then
				animPlaying = false
			end
		end
	end)

	-- Button interactions ("Get Started" -> jumps to first content tab; Replay / tap "hello" -> replays animation!)
	local function findFirstContentTab()
		if not Window.TabModule or not Window.TabModule.Tabs then
			return nil
		end
		local ordered = {}
		for idx, t in pairs(Window.TabModule.Tabs) do
			if t and not t._IsWelcomeTab and not t._IsSettingsTab and not t.Locked and not t.Hidden then
				table.insert(ordered, { idx = idx, tab = t })
			end
		end
		table.sort(ordered, function(a, b)
			return a.idx < b.idx
		end)
		return ordered[1] and ordered[1].tab or nil
	end

	track(GetStartedBtn.MouseEnter, function()
		Tween(CtaScale, 0.14, { Scale = 1.03 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end)
	track(GetStartedBtn.MouseLeave, function()
		Tween(CtaScale, 0.14, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	end)
	track(GetStartedBtn.MouseButton1Down, function()
		Tween(CtaScale, 0.08, { Scale = 0.94 }):Play()
	end)
	track(GetStartedBtn.InputEnded, function()
		Tween(CtaScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
	end)
	track(GetStartedBtn.MouseButton1Click, function()
		if Config.OnContinue then
			Creator.SafeCallback(Config.OnContinue, Tab)
		end
		local firstTab = findFirstContentTab()
		if firstTab and firstTab.Select then
			firstTab:Select()
		end
	end)

	track(ReplayBtn.MouseButton1Down, function()
		Tween(ReplayScale, 0.08, { Scale = 0.88 }):Play()
	end)
	track(ReplayBtn.InputEnded, function()
		Tween(ReplayScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
	end)
	track(ReplayBtn.MouseButton1Click, function()
		Tab:PlayAnimation()
	end)
	track(HelloStage.MouseButton1Click, function()
		Tab:PlayAnimation()
	end)

	Tab._ReplayOnSelect = replayOnSelect
	Tab.WelcomeUI = {
		Stage = Stage,
		BackgroundImage = BgImage,
		LeftColumn = LeftColumn,
		HubTitleLabel = HubTitleLabel,
		HubDescLabel = HubDescLabel,
		GetStartedBtn = GetStartedBtn,
		ReplayBtn = ReplayBtn,
		HelloStage = HelloStage,
		HelloSpriteA = HelloSpriteA,
		HelloSpriteB = HelloSpriteB,
		FallbackClip = FallbackClip,
	}

	if Window.UIElements and Window.UIElements.Main then
		track(Window.UIElements.Main.Destroying, function()
			for _, c in ipairs(Connections) do
				pcall(function()
					c:Disconnect()
				end)
			end
			Connections = {}
		end)
	end

	return Tab
end

return WelcomeTab
