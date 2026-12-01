--[[
	macOS WindUI — Tahoe Pro Elements & Adaptive Layout Showcase
	- LayoutMode = "Tahoe" (Top floating capsule tab strip + full-pill rows) alongside "NewForm" & "Classic"
	- KeySystem Type = "Old" / "Classic" vs "New" / "Modern"
	- Screen Size UI Adapt ("Auto", "Compact", "Standard", "Large", "Off")
	- Standard Native macOS Dropdown (Corner 99 pill + single chevronDown + clean popover, ZERO frost glass)
	- Frost-Free Colorpicker with Palette-Icon Capsule Well + rotating 45° SV Triangle + RGB 0–255 + Harmonies
	- Tahoe Horizontal Pill Slider + Raised Capsule Input + Inline ControlBar (Switch | Color | Slider)
]]

local loadWindUI
do
	if readfile and isfile then
		for _, fname in ipairs({ "main.luau", "main.lua" }) do
			if isfile(fname) then
				local ok, fn = pcall(function()
					return loadstring(readfile(fname), "@" .. fname)
				end)
				if ok and type(fn) == "function" then
					loadWindUI = fn
					break
				end
			end
		end
	end
	if not loadWindUI then
		local src = game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/main/main.luau")
		loadWindUI = assert(loadstring(src, "@WindUI_Main"))
	end
end

local WindUI = loadWindUI()

local Window = WindUI:CreateWindow({
	Title = "macOS Tahoe UI",
	Author = "Adaptive Edition",
	Icon = "sfsymbols:sparkles",
	Folder = "WindUI_TahoeShowcase",
	Theme = "MacOS",
	Size = UDim2.fromOffset(640, 440),
	Transparent = true,
	ScreenAdapt = "Auto",
	LayoutMode = "Tahoe",
	ToggleKey = Enum.KeyCode.RightShift,
	Intro = false,
	Welcome = false,
	KeybindMenu = {
		Visible = false,
	},
})

Window:Tag({
	Title = "Tahoe",
	Color = Color3.fromHex("#0A84FF"),
})

local activeTheme = "MacOS"
local activeQuality = "Ultra Retina"
local activeHex = "#FFFFFF"
local activeModuleCount = 2

local OverviewStats
local ActivityLog

local function logEvent(level, msg)
	if not ActivityLog then
		return
	end
	if level == "Success" and ActivityLog.Success then
		ActivityLog:Success(msg)
	elseif level == "Warn" and ActivityLog.Warn then
		ActivityLog:Warn(msg)
	elseif ActivityLog.Info then
		ActivityLog:Info(msg)
	end
end

local function refreshStats()
	if not OverviewStats then
		return
	end
	local adaptState = Window.GetScreenAdapt and Window:GetScreenAdapt()
	local devText = adaptState and (tostring(adaptState.DeviceClass) .. " " .. string.format("%.2fx", adaptState.AppliedScale or 1)) or "Auto"
	OverviewStats:SetItem(1, { Title = "Modules", Value = tostring(activeModuleCount) .. " active", Color = "#0A84FF" })
	OverviewStats:SetItem(2, { Title = "Quality", Value = activeQuality, Color = "#30D158" })
	OverviewStats:SetItem(3, { Title = "Screen", Value = devText, Color = activeHex })
	OverviewStats:SetItem(4, { Title = "Layout", Value = tostring(Window.LayoutMode), Color = "#BF5AF2" })
end

-- =========================================================================
-- TAB 1: OVERVIEW (ControlBar + Capsule Inputs + Standard macOS Dropdowns + Colorpicker)
-- =========================================================================
local OverviewTab = Window:Tab({
	Title = "Tahoe UI",
	Icon = "sfsymbols:sparkles",
})

OverviewStats = OverviewTab:StatCard({
	Title = "Live Workspace Telemetry",
	Columns = 4,
	Items = {
		{ Title = "Modules", Value = "2 active", Color = "#0A84FF" },
		{ Title = "Quality", Value = "Ultra Retina", Color = "#30D158" },
		{ Title = "Screen", Value = "Auto", Color = "#FFFFFF" },
		{ Title = "Layout", Value = "Tahoe", Color = "#BF5AF2" },
	},
})

-- Reference Image 1: Horizontal Inline Capsule Toolbar (`Switch ○ | Color 🎨 | Pill Slider`)
local ToolbarSection = OverviewTab:Section({
	Title = "Quick Control Bar",
	Desc = "Switch có vòng OFF ○, Color Palette Pill tự đổi tương phản, Slider Tahoe Pill",
	Opened = true,
})

ToolbarSection:ControlBar({
	Dividers = true,
	Items = {
		{
			Type = "Toggle",
			Title = "Switch",
			Value = false,
			Flag = "BarQuickSwitch",
			Callback = function(v)
				logEvent("Info", "Quick Switch -> " .. tostring(v))
			end,
		},
		{
			Type = "Colorpicker",
			Title = "Color",
			Default = Color3.fromHex("#FFFFFF"),
			Flag = "BarQuickColor",
			Callback = function(col)
				activeHex = "#" .. col:ToHex():upper()
				refreshStats()
				logEvent("Success", "Quick Color -> " .. activeHex)
			end,
		},
		{
			Type = "Slider",
			Min = 0,
			Max = 100,
			Default = 52,
			Flag = "BarQuickIntensity",
			Callback = function(v)
				logEvent("Info", "Quick Intensity -> " .. tostring(v))
			end,
		},
	},
})

-- Reference Image 2: Capsule Pill Input + Standard Native macOS Dropdown (No Frost Glass)
local InputsSection = OverviewTab:Section({
	Title = "Capsule Inputs & macOS Dropdowns",
	Desc = "Input bo tròn Corner 99 kèm icon, Dropdown macOS chuẩn mượt (không kính mờ)",
	Opened = true,
})

InputsSection:Input({
	Title = "License Key",
	Desc = "Kiểu Input capsule bo 99 với icon chìa khóa",
	InputIcon = "sfsymbols:keyFill",
	Placeholder = "Input",
	Flag = "TahoeKeyInput",
	Callback = function(txt)
		if txt and txt ~= "" then
			logEvent("Info", "License Input -> " .. txt)
		end
	end,
})

local ModulesDropdown = InputsSection:Dropdown({
	Title = "Render Modules",
	Desc = "Dropdown macOS tiêu chuẩn (fuzzy search, ↑/↓/Enter/Esc, All · Invert · Clear)",
	Multi = true,
	AllowNone = true,
	Values = {
		{ Type = "Header", Title = "Graphics Pipeline" },
		{ Title = "MetalFX Upscaler", Desc = "Crisp spatial & temporal scale", Color = Color3.fromHex("#0A84FF"), Badge = "PRO" },
		{ Title = "Native Typography", Desc = "SF Pro clean rendering", Color = Color3.fromHex("#30D158"), Badge = "REC" },
		{ Title = "Adaptive Safe Area", Desc = "Viewport notch & scale guard", Color = Color3.fromHex("#BF5AF2"), Badge = "NEW" },
		{ Type = "Divider" },
		{ Type = "Header", Title = "Interface" },
		{ Title = "Tahoe Pill Controls", Desc = "Capsule rows & pill thumbs", Color = Color3.fromHex("#32ADE6") },
		{ Title = "Compact Bar Mode", Desc = "Mobile-first pill layout", Color = Color3.fromHex("#FF9F0A") },
		{ Title = "Keyboard Navigation", Desc = "Arrow keys + Enter + Esc" },
	},
	Value = { "MetalFX Upscaler", "Native Typography" },
	Flag = "ProModules",
	Callback = function(selected)
		local list = selected or {}
		activeModuleCount = #list
		refreshStats()
	end,
})

InputsSection:Dropdown({
	Title = "Display Quality",
	Desc = "Single-select chuẩn macOS với chevron xoay mượt",
	Multi = false,
	Values = {
		{ Title = "Ultra Retina", Desc = "Full clarity", Color = Color3.fromHex("#0A84FF"), Badge = "4X" },
		{ Title = "Balanced", Desc = "Smooth 60fps", Color = Color3.fromHex("#30D158"), Badge = "60FPS" },
		{ Title = "Battery Saver", Desc = "Lightweight", Color = Color3.fromHex("#FF9F0A"), Badge = "ECO" },
	},
	Value = "Ultra Retina",
	Flag = "DisplayQuality",
	Callback = function(val)
		activeQuality = typeof(val) == "table" and val.Title or tostring(val)
		refreshStats()
		logEvent("Success", "Quality -> " .. activeQuality)
	end,
})

local ColorSection = OverviewTab:Section({
	Title = "Frost-Free Studio Colorpicker",
	Desc = "Nút Palette Pill bo tròn + bảng màu chuẩn macOS tam giác 45°, RGB 0–255 & Tone",
	Opened = true,
})

ColorSection:Colorpicker({
	Title = "Primary Surface Tint",
	Desc = "Icon cọ vẽ tự chuyển đen/trắng theo độ sáng màu đã chọn",
	Default = Color3.fromHex("#FFFFFF"),
	Transparency = 0,
	Flag = "PrimarySurfaceTint",
	Callback = function(color)
		activeHex = "#" .. color:ToHex():upper()
		refreshStats()
		logEvent("Success", "Surface Tint -> " .. activeHex)
	end,
})

ColorSection:Colorpicker({
	Title = "Accent Highlight",
	Desc = "Tab Wheel 45° / RGB 0–255 / Tone + Eyedropper (không kính mờ)",
	Default = Color3.fromHex("#0A84FF"),
	Transparency = 0.15,
	Flag = "AccentHighlight",
	Callback = function(color, alpha)
		local hex = "#" .. color:ToHex():upper()
		local op = math.floor((1 - (alpha or 0)) * 100 + 0.5)
		logEvent("Info", string.format("Accent -> %s (%d%%)", hex, op))
	end,
})

-- =========================================================================
-- TAB 2: CONTROLS & KEYSYSTEM DEMO (Old vs New KeySystem + Sliders + Toggles)
-- =========================================================================
local ControlsTab = Window:Tab({
	Title = "Controls",
	Icon = "sfsymbols:sliderHorizontal3",
})

local KeyDemoSection = ControlsTab:Section({
	Title = "KeySystem Type Preview (Old vs New)",
	Desc = "Thử trực tiếp cả 2 kiểu KeySystem (demo key: MACOS-2026)",
	Opened = true,
})

KeyDemoSection:Button({
	Title = "Open Classic / Old KeySystem",
	Desc = "Khung hộp thoại cổ điển gọn gàng (KeySystem = { Type = 'Old' })",
	Icon = "sfsymbols:key",
	Callback = function()
		WindUI:OpenKeySystem({
			Type = "Old",
			Title = "Classic Key Gate",
			Note = "Enter demo key: <b>MACOS-2026</b>",
			URL = "https://github.com/darkfantasyisreal/Macos-Windui",
			Key = { "MACOS-2026" },
			SubmitTitle = "Verify Key",
			PlayIntroAfterLogin = false,
		}, function(ok)
			logEvent(ok and "Success" or "Warn", "Classic KeySystem -> " .. tostring(ok))
		end)
	end,
})

KeyDemoSection:Button({
	Title = "Open Modern / New KeySystem",
	Desc = "Màn hình macOS Welcome Login chữ viết tay (KeySystem = { Type = 'New' })",
	Icon = "sfsymbols:sparkles",
	Callback = function()
		WindUI:OpenKeySystem({
			Type = "New",
			Title = "macOS Tahoe Auth",
			Note = "Enter demo key: <b>MACOS-2026</b>",
			URL = "https://github.com/darkfantasyisreal/Macos-Windui",
			Key = { "MACOS-2026" },
			SubmitTitle = "Sign In",
			PlayIntroAfterLogin = false,
		}, function(ok)
			logEvent(ok and "Success" or "Warn", "New KeySystem -> " .. tostring(ok))
		end)
	end,
})

local TuningSection = ControlsTab:Section({
	Title = "Tahoe Sliders & Inputs",
	Opened = true,
})

local FovProgress = TuningSection:ProgressBar({
	Title = "Viewport FOV Ratio",
	Value = { Min = 60, Max = 120, Default = 88 },
})

TuningSection:Slider({
	Title = "Field of View",
	Step = 1,
	Value = { Min = 60, Max = 120, Default = 88 },
	Flag = "ViewportFOV",
	Callback = function(v)
		FovProgress:Set(v)
	end,
})

local SmoothToggle = TuningSection:Toggle({
	Title = "Adaptive Motion",
	Desc = "Gạt Liquid Glass kèm vòng tròn ○ ở trạng thái OFF",
	Value = false,
	Flag = "AdaptiveMotion",
	Callback = function(v)
		logEvent("Info", "Adaptive Motion -> " .. tostring(v))
	end,
})
SmoothToggle:BindKey({ Value = "F", Mode = "Toggle" })

-- =========================================================================
-- TAB 3: LAYOUT & SCREEN ADAPT
-- =========================================================================
local SystemTab = Window:Tab({
	Title = "Adapt & Layout",
	Icon = "sfsymbols:display",
})

local AdaptSection = SystemTab:Section({
	Title = "Screen Size UI Adapt & Layout Switcher",
	Desc = "Chuyển qua lại 3 layout (Tahoe / NewForm / Classic) & các mức co giãn màn hình",
	Opened = true,
})

AdaptSection:Segmented({
	Title = "Theme",
	Values = { "MacOS", "MacOSLight", "Midnight", "Indigo" },
	Value = "MacOS",
	Callback = function(theme)
		activeTheme = theme
		WindUI:SetTheme(theme)
		logEvent("Info", "Theme -> " .. theme)
	end,
})

AdaptSection:Segmented({
	Title = "Layout Mode",
	Values = { "Tahoe", "NewForm", "Classic" },
	Value = "Tahoe",
	Callback = function(mode)
		Window:SetLayoutMode(mode, true)
		refreshStats()
		logEvent("Info", "LayoutMode -> " .. mode)
	end,
})

AdaptSection:Segmented({
	Title = "Screen Size Adapt",
	Values = { "Auto", "Compact", "Standard", "Large", "Off" },
	Value = "Auto",
	Callback = function(mode)
		Window:SetScreenAdapt(mode, true)
		refreshStats()
		logEvent("Info", "ScreenAdapt -> " .. mode)
	end,
})

if Window.OnScreenAdaptChanged then
	Window:OnScreenAdaptChanged(function()
		refreshStats()
	end)
end

ActivityLog = SystemTab:Console({
	Title = "Event Console",
	Height = 128,
	ShowControls = true,
})
ActivityLog:Success("macOS Tahoe UI Showcase loaded")

Window:CreateSettingsTab({ Title = "Settings" })
OverviewTab:Select()
refreshStats()
