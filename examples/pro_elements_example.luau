local WindUI = isfile and isfile("main.luau") and loadstring(readfile("main.luau"))()
	or loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/main/main.luau"))()

WindUI:SetNotificationStyle("MacOS")

local Window = WindUI:CreateWindow({
	Title = "WindUI",
	Author = "MacOS & Windows 11",
	Icon = "sfsymbols:sparkles",
	Folder = "WindUI_OS",
	Theme = "MacOS",
	Style = "MacOS", -- "MacOS" | "Windows11"
	Size = UDim2.fromOffset(600, 410),
	Transparent = true,
	Welcome = false,
	LayoutMode = "Classic", -- "Classic" (unified Tahoe + Classic) | "NewForm" (Floating Liquid Glass / Fluent Dock)
	ScreenAdapt = "Auto",
	ToggleKey = Enum.KeyCode.RightShift,
	OpenButton = {
		Title = "Open",
		Enabled = true,
	},
})

local GeneralTab = Window:Tab({
	Title = "General",
	Icon = "sfsymbols:gearshape",
})

local KeyTab = Window:Tab({
	Title = "Key System",
	Icon = "sfsymbols:lockFill",
})

local AppearanceTab = Window:Tab({
	Title = "Appearance",
	Icon = "sfsymbols:paintbrushFill",
})

local QuickSection = GeneralTab:Section({
	Title = "Quick Actions",
	Opened = true,
})

QuickSection:ControlBar({
	Height = 46,
	Dividers = true,
	Items = {
		{
			Type = "Toggle",
			Title = "Switch",
			Value = false,
			Flag = "QuickSwitch",
			Callback = function(v)
				WindUI:Notify({
					Title = "Switch",
					Content = v and "Enabled" or "Disabled",
					Duration = 2,
				})
			end,
		},
		{
			Type = "Colorpicker",
			Title = "Color",
			Default = Color3.fromHex("#0A84FF"),
			Transparency = 0,
			Flag = "QuickBarColor",
		},
		{
			Type = "Slider",
			Min = 0,
			Max = 100,
			Default = 64,
			Step = 1,
			Flag = "QuickBarSlider",
		},
	},
})

local ControlsSection = GeneralTab:Section({
	Title = "Linked Controls",
	Opened = true,
})

ControlsSection:Input({
	Title = "License Key",
	Placeholder = "Input",
	InputIcon = "key-round",
	Radius = 99,
	Width = 148,
	Flag = "DemoInput",
})

ControlsSection:Dropdown({
	Title = "Render Quality",
	Values = {
		{ Title = "Retina", Badge = "4X", Color = "#0A84FF" },
		{ Title = "Balanced", Badge = "60", Color = "#30D158" },
		{ Title = "Battery Saver", Badge = "LOW", Color = "#FF9F0A" },
	},
	Value = "Retina",
	Flag = "DemoQuality",
})

ControlsSection:Dropdown({
	Title = "Modules",
	Values = {
		{ Type = "Header", Title = "Graphics" },
		{ Title = "Bloom", Desc = "Soft highlight glow", Color = "#0A84FF" },
		{ Title = "Ambient Occlusion", Desc = "Subtle contact shadows", Color = "#5E5CE6" },
		{ Title = "Anti-Aliasing", Desc = "Edge smoothing", Color = "#30D158" },
		{ Type = "Divider" },
		{ Type = "Header", Title = "System" },
		{ Title = "Telemetry", Desc = "Minimal performance stats", Color = "#FF9F0A" },
		{ Title = "Sync", Desc = "Auto-save settings", Color = "#64D2FF" },
	},
	Multi = true,
	Value = { "Bloom" },
	SearchBarEnabled = true,
	Flag = "DemoModules",
})

ControlsSection:Colorpicker({
	Title = "Primary Tint",
	Default = Color3.fromHex("#0A84FF"),
	Transparency = 0.15,
	Flag = "DemoTint",
})

ControlsSection:Slider({
	Title = "Opacity",
	Value = { Min = 0, Max = 100, Default = 80 },
	Step = 1,
	Suffix = "%",
	Flag = "DemoOpacity",
})

ControlsSection:Toggle({
	Title = "Compact Transitions",
	Value = true,
	Flag = "DemoTransitions",
})

local KeySection = KeyTab:Section({
	Title = "Key System Type",
	Opened = true,
})

KeySection:Button({
	Title = "Classic Key System",
	Desc = "Dialog sheet with key input",
	Icon = "sfsymbols:lock",
	Callback = function()
		WindUI:OpenKeySystem({
			Type = "Old",
			Title = "WindUI",
			Description = "Enter key to unlock",
			Key = { "TAHOE-2026", "DEMO-KEY" },
			Note = "Try DEMO-KEY",
			URL = "https://github.com/darkfantasyisreal/Macos-Windui",
		})
	end,
})

KeySection:Button({
	Title = "Modern Key System",
	Desc = "Full-screen login card",
	Icon = "sfsymbols:lockShieldFill",
	Callback = function()
		WindUI:OpenKeySystem({
			Type = "New",
			Title = "WindUI",
			Description = "Enter your key to continue",
			Key = { "TAHOE-2026", "DEMO-KEY" },
			URL = "https://github.com/darkfantasyisreal/Macos-Windui",
		})
	end,
})

local WindowSection = AppearanceTab:Section({
	Title = "OS Style & Window",
	Opened = true,
})

local themeDropdown

WindowSection:Segmented({
	Title = "Window Style",
	Desc = "Switch live between MacOS Liquid Glass and Windows 11 Mica",
	Values = { "MacOS", "Windows11" },
	Value = Window:GetStyle() or "MacOS",
	Callback = function(style)
		Window:SetStyle(style, true)
		local curTheme = WindUI:GetCurrentTheme()
		local isLight = curTheme == "MacOSLight" or curTheme == "Windows11Light" or curTheme == "Light"
		local pairedTheme = style == "Windows11"
			and (isLight and "Windows11Light" or "Windows11")
			or (isLight and "MacOSLight" or "MacOS")
		WindUI:SetTheme(pairedTheme)
		if themeDropdown and themeDropdown.Select then
			pcall(function()
				themeDropdown:Select(pairedTheme, true)
			end)
		end
	end,
})

themeDropdown = WindowSection:Dropdown({
	Title = "Theme",
	Values = { "MacOS", "MacOSLight", "Windows11", "Windows11Light" },
	Value = WindUI:GetCurrentTheme() or "MacOS",
	Callback = function(themeName)
		WindUI:SetTheme(themeName)
	end,
})

WindowSection:Segmented({
	Title = "Layout Mode",
	Desc = "Classic (unified sidebar) or NewForm (Liquid Glass / Fluent NavBar)",
	Values = { "Classic", "NewForm" },
	Value = Window:GetLayoutMode() or "Classic",
	Callback = function(mode)
		Window:SetLayoutMode(mode, true)
	end,
})

WindowSection:Dropdown({
	Title = "NavBar Edge",
	Values = { "Bottom", "Top", "Left", "Right" },
	Value = (Window.GetNavBarPosition and Window:GetNavBarPosition()) or "Bottom",
	Callback = function(edge)
		if Window.SetNavBarPosition then
			Window:SetNavBarPosition(edge, true)
		end
	end,
})

local initAdapt = Window:GetScreenAdapt()
WindowSection:Dropdown({
	Title = "Screen Adapt",
	Values = { "Auto", "Compact", "Standard", "Large", "Off" },
	Value = (type(initAdapt) == "table" and initAdapt.Mode) or (type(initAdapt) == "string" and initAdapt) or "Auto",
	Callback = function(mode)
		Window:SetScreenAdapt(mode, true)
	end,
})

WindowSection:Segmented({
	Title = "Sidebar Mode",
	Values = { "Full", "IconOnly" },
	Value = Window:GetSidebarMode() or "Full",
	Callback = function(mode)
		Window:SetSidebarMode(mode)
	end,
})

Window:CreateSettingsTab({
	Title = "Settings",
	Icon = "sfsymbols:sliderHorizontal3",
})

GeneralTab:Select()
