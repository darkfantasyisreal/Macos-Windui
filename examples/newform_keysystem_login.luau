-- Demo Key: MACOS-2026 (or SEQUOIA)

local WindUI
do
	local loadedLocal = false
	if readfile and isfile then
		for _, fname in ipairs({ "main.luau", "main.lua" }) do
			if isfile(fname) then
				local ok, fn = pcall(function()
					return loadstring(readfile(fname))
				end)
				if ok and type(fn) == "function" then
					WindUI = fn()
					loadedLocal = true
					break
				end
			end
		end
	end
	if not loadedLocal then
		WindUI = loadstring(
			game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/main.luau")
		)()
	end
end

WindUI:SetNotificationStyle("MacOS")
WindUI:SetNotificationPosition("TopRight")

local STUDIO_WALLPAPER =
	"https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/assets/welcome_bg.png"

local Window = WindUI:CreateWindow({
	Title = "Login Hub",
	SubTitle = "KeySystem Demo",
	Author = "NewForm Demo",
	Icon = "sparkles",
	Folder = "SequoiaKeyDemo",
	Style = "MacOS",
	Theme = "MacOS",
	LayoutMode = "NewForm",
	Size = UDim2.fromOffset(600, 395),
	ToggleKey = Enum.KeyCode.RightShift,
	BackgroundImage = STUDIO_WALLPAPER,
	BackgroundImageTransparency = 0.74,

	KeySystem = {
		Title = "Login Hub",
		IntroSubtitle = "Verifying access key",
		Note = "Demo Key: <b>MACOS-2026</b>",
		Background = STUDIO_WALLPAPER,
		URL = "https://github.com/darkfantasyisreal/Macos-Windui",
		Key = { "MACOS-2026", "SEQUOIA" },
		Placeholder = "Enter Key (MACOS-2026)...",
		GetKeyTitle = "Get Key",
		SubmitTitle = "Sign In",
		IntroDuration = 1.95,
		PlayIntroAfterLogin = true,
		SaveKey = false,
	},

	Intro = {
		Title = "Login Hub",
		Subtitle = "Loading workspace",
		Icon = "sparkles",
	},

	Welcome = {
		Enabled = true,
		ShowInNavBar = false,
		Background = STUDIO_WALLPAPER,
		Greeting = "hello",
		GreetingCaption = "Signed in • Tap to replay",
		Badge = "AUTHENTICATED",
		Title = "Login Hub",
		Subtitle = "KeySystem + NewForm demo",
		Description = "Signed in. The Welcome tab stays hidden from the bottom NavBar by default.",
		Highlights = {
			{ Icon = "sfsymbols:lockOpenFill", Text = "Verified via macOS Sequoia Login Screen" },
			{ Icon = "sfsymbols:sparkles", Text = "60 FPS Clear Liquid Glass Bottom NavBar" },
			{ Icon = "sfsymbols:sliderHorizontal3", Text = "Welcome Tab Hidden Cleanly in NewForm" },
		},
		ButtonText = "Enter Hub",
		HideTopbar = true,
	},

	NavBar = {
		LiquidOil = true,
		LiquidGlassLens = true,
		GlassTransparency = 0.72,
	},
})

if not Window then
	return
end

local MainTab = Window:Tab({
	Title = "Dashboard",
	Icon = "sfsymbols:sparkles",
})

local MainSec = MainTab:Section({
	Title = "Authenticated Session",
	Desc = "Test replaying the macOS Login KeySystem, Boot Intro, or Welcome screen anytime",
	Opened = true,
})

local ReplayGrp = MainSec:Group()
ReplayGrp:Button({
	Title = "Replay KeySystem + Intro",
	Variant = "Primary",
	Callback = function()
		WindUI:OpenKeySystem({
			Title = "Sequoia Login Hub",
			Note = "Demo Key: <b>MACOS-2026</b>",
			Background = STUDIO_WALLPAPER,
			URL = "https://github.com/darkfantasyisreal/Macos-Windui",
			Key = { "MACOS-2026", "SEQUOIA" },
			Default = "MACOS-2026",
			GetKeyTitle = "Get Key",
			SubmitTitle = "Sign In",
			PlayIntroAfterLogin = true,
			ReplayWelcomeOnLogin = true,
			SaveKey = false,
		})
	end,
})
ReplayGrp:Button({
	Title = "Show Welcome Stage",
	Variant = "Secondary",
	Callback = function()
		Window:ShowWelcome()
	end,
})

local ControlsTab = Window:Tab({
	Title = "Controls",
	Icon = "sfsymbols:sliderHorizontal3",
})

local CtrlSec = ControlsTab:Section({
	Title = "Quick Features",
	Opened = true,
})

CtrlSec:Toggle({
	Title = "Auto Boost Performance",
	Value = true,
	Callback = function(v)
		WindUI:Notify({
			Title = "Performance",
			Content = v and "Enabled" or "Disabled",
			Icon = "sfsymbols:boltFill",
			Duration = 2,
		})
	end,
})

CtrlSec:Slider({
	Title = "WalkSpeed Multiplier",
	Step = 1,
	Value = { Min = 16, Max = 120, Default = 32 },
	Callback = function() end,
})

Window:CreateSettingsTab({
	Title = "Settings",
	Icon = "sfsymbols:gearshapeFill",
})
