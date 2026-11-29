local Intro = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Lighting = cloneref(game:GetService("Lighting"))
local RunService = cloneref(game:GetService("RunService"))
local TextService = cloneref(game:GetService("TextService"))

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

function Intro.Play(Config, Parent, Synchronous)
	Config = Config or {}
	local IntroCfg = typeof(Config.Intro) == "table" and Config.Intro or {}
	local WindUI = Config.WindUI

	local titleText = tostring(
		IntroCfg.Title
			or Config.IntroTitle
			or Config.Title
			or "WindUI"
	)
	local rawSubtitle = IntroCfg.Subtitle
		or IntroCfg.SubTitle
		or Config.IntroSubtitle
		or Config.SubTitle
		or Config.Author
		or ""
	local subtitleText = tostring(rawSubtitle)
	local hasSubtitle = subtitleText ~= ""

	local iconName = IntroCfg.Icon or Config.IntroIcon or Config.Icon or "solar:folder-2-bold-duotone"
	local folderName = Config.Folder or "Temp"

	-- If replaying while a window is already open, temporarily hide window chrome for a clean stage
	local mainWinFrame = WindUI
		and WindUI.Window
		and WindUI.Window.UIElements
		and WindUI.Window.UIElements.Main
	local wasWinVisible = mainWinFrame and mainWinFrame.Visible or false

	local blurEffect
	pcall(function()
		blurEffect = New("BlurEffect", {
			Name = "WindUIIntroBlur",
			Size = 0,
			Parent = Lighting,
		})
	end)

	local Backdrop = New("Frame", {
		Name = "WindUIIntroBackdrop",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundColor3 = Color3.fromHex("#08080A"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 99990,
		Parent = Parent,
	})

	local function getResponsiveScale()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local s = math.min(vp.X / 540, vp.Y / 320, 1)
		return math.clamp(s, 0.68, 1)
	end

	local baseScale = getResponsiveScale()
	local StageScale = New("UIScale", {
		Scale = baseScale,
	})

	-- Unified CanvasGroup stage for atomic fade and zero corner clipping artifacts
	local StageCanvas = New("CanvasGroup", {
		Name = "IntroStage",
		Size = UDim2.fromOffset(480, 180),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		GroupTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 99995,
		Parent = Backdrop,
	}, {
		StageScale,
	})

	local lockupY = -12
	local iconStartSize = 48
	local iconEndSize = 34

	-- Pure floating Hero Icon (100% transparent background, no box, no border, no rings)
	local IconScale = New("UIScale", { Scale = 0.78 })
	local HeroIconNode = Creator.Image(
		iconName,
		"Intro:" .. tostring(iconName),
		0,
		folderName,
		"Intro",
		true,
		true,
		"Text"
	)
	HeroIconNode.Size = UDim2.new(1, 0, 1, 0)
	HeroIconNode.Position = UDim2.new(0.5, 0, 0.5, 0)
	HeroIconNode.AnchorPoint = Vector2.new(0.5, 0.5)
	if HeroIconNode:FindFirstChild("ImageLabel") then
		HeroIconNode.ImageLabel.ImageTransparency = 1
	end

	local HeroIconHolder = New("Frame", {
		Name = "HeroIcon",
		Size = UDim2.fromOffset(iconStartSize, iconStartSize),
		Position = UDim2.new(0.5, 0, 0.5, lockupY + 12),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 10,
		Parent = StageCanvas,
	}, {
		IconScale,
		HeroIconNode,
	})

	-- Hairline vertical divider between icon and wordmark
	local VerticalDivider = New("Frame", {
		Name = "Divider",
		Size = UDim2.fromOffset(1, 0),
		Position = UDim2.new(0.5, 0, 0.5, lockupY),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 6,
		Parent = StageCanvas,
	})

	-- Masked kinetic typography container
	local textHeight = hasSubtitle and 42 or 26
	local TextMask = New("Frame", {
		Name = "TextMask",
		Size = UDim2.fromOffset(320, textHeight),
		Position = UDim2.new(0.5, 0, 0.5, lockupY),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 7,
		Parent = StageCanvas,
	})

	local TitleSheenGradient = New("UIGradient", {
		Offset = Vector2.new(-1.2, 0),
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("#D4D4D8")),
			ColorSequenceKeypoint.new(0.45, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(0.55, Color3.fromHex("#FFFFFF")),
			ColorSequenceKeypoint.new(1, Color3.fromHex("#D4D4D8")),
		}),
	})

	local TitleLabel = New("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.new(0, -10, 0, hasSubtitle and 16 or 14),
		BackgroundTransparency = 1,
		Text = titleText,
		TextXAlignment = "Left",
		TextTruncate = "AtEnd",
		TextSize = 20,
		TextTransparency = 1,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		TextColor3 = Color3.fromHex("#F5F5F7"),
		ZIndex = 8,
		Parent = TextMask,
	}, {
		TitleSheenGradient,
	})

	local SubtitleLabel
	if hasSubtitle then
		SubtitleLabel = New("TextLabel", {
			Name = "Subtitle",
			Size = UDim2.new(1, 0, 0, 16),
			Position = UDim2.new(0, -8, 0, 38),
			BackgroundTransparency = 1,
			Text = subtitleText,
			TextXAlignment = "Left",
			TextTruncate = "AtEnd",
			TextSize = 12,
			TextTransparency = 1,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
			TextColor3 = Color3.fromHex("#A1A1AA"),
			ZIndex = 8,
			Parent = TextMask,
		})
	end

	-- Detached macOS Boot Progress Pill (CanvasGroup clips inner fill cleanly to rounded caps — zero overflow!)
	local BootFill = New("Frame", {
		Name = "Fill",
		Size = UDim2.new(0, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0.14,
		BorderSizePixel = 0,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})

	local BootTrack = New("CanvasGroup", {
		Name = "BootProgress",
		Size = UDim2.fromOffset(108, 3),
		Position = UDim2.new(0.5, 0, 0.5, 32),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromHex("#FFFFFF"),
		BackgroundTransparency = 0.86,
		GroupTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 7,
		Parent = StageCanvas,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		BootFill,
	})

	local function getExactTextWidth(label, text, size, fallbackFont)
		local measured = label and label.TextBounds and label.TextBounds.X or 0
		if measured > 0 then
			return math.ceil(measured / math.max(baseScale, 0.1))
		end
		local ok, sz = pcall(function()
			return TextService:GetTextSize(text, size, fallbackFont, Vector2.new(1000, 100))
		end)
		if ok and sz then
			return math.ceil(sz.X)
		end
		return math.ceil(#text * size * 0.54)
	end

	local function runSequence()
		if wasWinVisible and mainWinFrame then
			mainWinFrame.Visible = false
		end

		-- Beat 1: Stage & Clean Center Icon Materialize (0.00s – 0.50s)
		Tween(Backdrop, 0.34, { BackgroundTransparency = 0.14 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		if blurEffect then
			Tween(blurEffect, 0.42, { Size = 20 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end

		if HeroIconNode:FindFirstChild("ImageLabel") then
			Tween(HeroIconNode.ImageLabel, 0.36, { ImageTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
		Tween(IconScale, 0.48, { Scale = 1 }, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out):Play()
		Tween(HeroIconHolder, 0.48, {
			Position = UDim2.new(0.5, 0, 0.5, lockupY),
		}, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out):Play()

		-- Allow at least one render frame so TextBounds reflects the active FontFace
		pcall(function()
			RunService.RenderStepped:Wait()
		end)

		local titleW = getExactTextWidth(TitleLabel, titleText, 20, Enum.Font.GothamBold)
		local subW = hasSubtitle and getExactTextWidth(SubtitleLabel, subtitleText, 12, Enum.Font.Gotham) or 0
		local textW = math.clamp(math.max(titleW, subW) + 8, 72, 330)

		local gapBeforeDivider = 13
		local gapAfterDivider = 14
		local totalW = iconEndSize + gapBeforeDivider + 1 + gapAfterDivider + textW
		local leftEdgeX = -math.floor(totalW / 2)

		local iconTargetX = leftEdgeX + math.floor(iconEndSize / 2)
		local dividerX = leftEdgeX + iconEndSize + gapBeforeDivider
		local textMaskX = dividerX + 1 + gapAfterDivider

		VerticalDivider.Position = UDim2.new(0.5, dividerX, 0.5, lockupY)
		TextMask.Size = UDim2.fromOffset(textW, textHeight)
		TextMask.Position = UDim2.new(0.5, textMaskX, 0.5, lockupY)

		task.wait(0.46)

		-- Beat 2: Precision Split-Slide & Staggered Masked Wordmark Reveal (0.48s – 1.38s)
		Tween(IconScale, 0.48, {
			Scale = iconEndSize / iconStartSize,
		}, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out):Play()
		Tween(HeroIconHolder, 0.48, {
			Position = UDim2.new(0.5, iconTargetX, 0.5, lockupY),
		}, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out):Play()

		task.delay(0.06, function()
			if VerticalDivider and VerticalDivider.Parent then
				Tween(VerticalDivider, 0.34, {
					Size = UDim2.fromOffset(1, hasSubtitle and 28 or 20),
					BackgroundTransparency = 0.82,
				}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
		end)

		task.delay(0.08, function()
			if TitleLabel and TitleLabel.Parent then
				Tween(TitleLabel, 0.42, {
					Position = UDim2.new(0, 0, 0, hasSubtitle and 0 or 1),
					TextTransparency = 0,
				}, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out):Play()
			end
		end)

		task.delay(0.18, function()
			if TitleSheenGradient and TitleSheenGradient.Parent then
				Tween(TitleSheenGradient, 0.62, {
					Offset = Vector2.new(1.2, 0),
				}, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut):Play()
			end
		end)

		if SubtitleLabel then
			task.delay(0.15, function()
				if SubtitleLabel and SubtitleLabel.Parent then
					Tween(SubtitleLabel, 0.42, {
						Position = UDim2.new(0, 0, 0, 24),
						TextTransparency = 0.32,
					}, Enum.EasingStyle.Exponential, Enum.EasingDirection.Out):Play()
				end
			end)
		end

		task.delay(0.12, function()
			if BootTrack and BootTrack.Parent then
				Tween(BootTrack, 0.24, {
					GroupTransparency = 0,
				}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(BootFill, 0.72, {
					Size = UDim2.new(1, 0, 1, 0),
				}, Enum.EasingStyle.Quart, Enum.EasingDirection.InOut):Play()
			end
		end)

		-- Clean readable hold before dissolving into the UI library
		task.wait(1.02)

		-- Beat 3: Subtle Recede & Silky Dissolve into UI Library (1.50s – 1.82s)
		Tween(StageScale, 0.32, {
			Scale = baseScale * 0.96,
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(StageCanvas, 0.28, {
			GroupTransparency = 1,
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(Backdrop, 0.32, {
			BackgroundTransparency = 1,
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		if blurEffect then
			Tween(blurEffect, 0.34, { Size = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end

		task.wait(0.32)

		if wasWinVisible and mainWinFrame and mainWinFrame.Parent then
			mainWinFrame.Visible = true
		end
		if blurEffect and blurEffect.Parent then
			blurEffect:Destroy()
		end
		if Backdrop and Backdrop.Parent then
			Backdrop:Destroy()
		end
	end

	if Synchronous then
		runSequence()
	else
		task.spawn(runSequence)
	end
end

return Intro
