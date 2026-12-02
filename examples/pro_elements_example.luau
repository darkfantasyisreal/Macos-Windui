local WindUI = isfile and isfile("main.luau") and loadstring(readfile("main.luau"))()
	or loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/main/main.luau"))()

WindUI:SetNotificationStyle("MacOS")

local Window = WindUI:CreateWindow({
	Title = "WindUI",
	Author = "Tahoe",
	Icon = "sfsymbols:sparkles",
	Folder = "WindUI_Tahoe",
	Theme = "MacOS",
	Size = UDim2.fromOffset(600, 410),
	Transparent = true,
	Welcome = false,
	LayoutMode = "Tahoe",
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
			Flag = "TahoeSwitch",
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
			Default = Color3.fromHex("#FFFFFF"),
			Transparency = 0,
			Flag = "TahoeBarColor",
		},
		{
			Type = "Slider",
			Min = 0,
			Max = 100,
			Default = 64,
			Step = 1,
			Flag = "TahoeBarSlider",
		},
	},
})

local ControlsSection = GeneralTab:Section({
	Title = "Controls",
	Opened = true,
})

ControlsSection:Input({
	Title = "License Key",
	Placeholder = "Input",
	InputIcon = "key-round",
	Radius = 99,
	Width = 148,
	Flag = "TahoeInput",
})

ControlsSection:Dropdown({
	Title = "Render Quality",
	Values = {
		{ Title = "Retina", Badge = "4X", Color = "#0A84FF" },
		{ Title = "Balanced", Badge = "60", Color = "#30D158" },
		{ Title = "Battery Saver", Badge = "LOW", Color = "#FF9F0A" },
	},
	Value = "Retina",
	Flag = "TahoeQuality",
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
	Flag = "TahoeModules",
})

ControlsSection:Colorpicker({
	Title = "Primary Tint",
	Default = Color3.fromHex("#0A84FF"),
	Transparency = 0.15,
	Flag = "TahoeTint",
})

ControlsSection:Slider({
	Title = "Opacity",
	Value = { Min = 0, Max = 100, Default = 80 },
	Step = 1,
	Suffix = "%",
	Flag = "TahoeOpacity",
})

ControlsSection:Toggle({
	Title = "Compact Transitions",
	Value = true,
	Flag = "TahoeTransitions",
})

local KeySection = KeyTab:Section({
	Title = "Key System Type",
	Opened = true,
})

KeySection:Button({
	Title = "Classic Key System",
	Desc = "macOS dialog sheet with key input",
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
	Desc = "Full-screen macOS login card",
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
	Title = "Window",
	Opened = true,
})

WindowSection:Segmented({
	Title = "Theme",
	Values = { "Dark", "Light" },
	Value = WindUI:GetCurrentTheme() == "MacOSLight" and "Light" or "Dark",
	Callback = function(v)
		WindUI:SetTheme(v == "Light" and "MacOSLight" or "MacOS")
	end,
})

WindowSection:Dropdown({
	Title = "Layout Mode",
	Values = { "Tahoe", "NewForm", "Classic" },
	Value = Window:GetLayoutMode() or "Tahoe",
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
