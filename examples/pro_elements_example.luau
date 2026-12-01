--[[
	macOS WindUI — Pro Elements Showcase
	- macOS Pro Dropdown: Corner 99 + 2-line stroke, Container-Transform Morph,
	  frosted glass + backdrop blur, fuzzy search, keyboard navigation, Header/Divider/Color/Badge
	- Studio Colorpicker: Hue-synced rotating 45° SV Triangle + 360° Hue Ring,
	  editable RGB 0-255 sliders, live Harmonies, Eyedropper, 9-slot Saved Shelf
	- Upgraded • • • Dynamic Glass Bar (NewForm): 2-line floating glass pill,
	  Traffic-Light hover bloom, 4-action frosted bar (Close / Hide / Fullscreen / Keybinds)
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
	Title = "macOS WindUI Pro",
	Author = "Pro Elements Showcase",
	Icon = "sfsymbols:sparkles",
	Folder = "WindUI_ProShowcase",
	Theme = "MacOS",
	Size = UDim2.fromOffset(600, 420),
	Transparent = true,
	AutoScale = true,
	LayoutMode = "NewForm",
	ToggleKey = Enum.KeyCode.RightShift,
	Intro = false,
	Welcome = false,
	KeybindMenu = {
		Visible = false,
	},
})

Window:Tag({
	Title = "Pro",
	Color = Color3.fromHex("#0A84FF"),
})

-- Shared live state
local activeTheme = "MacOS"
local activeQuality = "Ultra Retina"
local activeHex = "#0A84FF"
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
	OverviewStats:SetItem(1, { Title = "Modules", Value = tostring(activeModuleCount) .. " active", Color = "#0A84FF" })
	OverviewStats:SetItem(2, { Title = "Quality", Value = activeQuality, Color = "#30D158" })
	OverviewStats:SetItem(3, { Title = "Tint HEX", Value = activeHex, Color = activeHex })
	OverviewStats:SetItem(4, { Title = "Theme", Value = activeTheme, Color = "#BF5AF2" })
end

-- =========================================================================
-- TAB 1: OVERVIEW (Pro Dropdowns + Studio Colorpicker 45° + Live Stats)
-- =========================================================================
local OverviewTab = Window:Tab({
	Title = "Pro UI",
	Icon = "sfsymbols:sparkles",
})

OverviewStats = OverviewTab:StatCard({
	Title = "Live Session",
	Columns = 4,
	Items = {
		{ Title = "Modules", Value = "2 active", Color = "#0A84FF" },
		{ Title = "Quality", Value = "Ultra Retina", Color = "#30D158" },
		{ Title = "Tint HEX", Value = "#0A84FF", Color = "#0A84FF" },
		{ Title = "Theme", Value = "MacOS", Color = "#BF5AF2" },
	},
})

local DropdownSection = OverviewTab:Section({
	Title = "macOS Pro Dropdown",
	Desc = "Corner 99, stroke 2 line, Container-Transform Morph, kính mờ & fuzzy search",
	Opened = true,
})

local ModulesDropdown = DropdownSection:Dropdown({
	Title = "Render & Glass Modules",
	Desc = "Hỗ trợ fuzzy search, ↑/↓/Enter/Esc, All · Invert · Clear",
	Multi = true,
	AllowNone = true,
	BackdropBlur = true,
	Values = {
		{ Type = "Header", Title = "Optical Pipeline" },
		{ Title = "Micro-Frost Glass", Desc = "Satin silica grain & specular sheen", Color = Color3.fromHex("#0A84FF"), Badge = "PRO" },
		{ Title = "Double-Line Fresnel", Desc = "Outer rim + 1px gap inner hairline", Color = Color3.fromHex("#30D158"), Badge = "REC" },
		{ Title = "Depth Blur Veil", Desc = "Smooth backdrop focus separation", Color = Color3.fromHex("#BF5AF2"), Badge = "NEW" },
		{ Type = "Divider" },
		{ Type = "Header", Title = "Motion & Ergonomics" },
		{ Title = "Container Morph", Desc = "Pill transforms smoothly into menu", Color = Color3.fromHex("#32ADE6") },
		{ Title = "Spring Physics", Desc = "Quint/Back tactile macOS curve", Color = Color3.fromHex("#FF9F0A") },
		{ Title = "Keyboard Focus", Desc = "Arrow keys + Enter + Escape" },
		{ Title = "Legacy CanvasGroup", Desc = "Disabled to prevent FBO lag", Locked = true },
	},
	Value = { "Micro-Frost Glass", "Double-Line Fresnel" },
	Flag = "ProModules",
	Callback = function(selected)
		local list = selected or {}
		activeModuleCount = #list
		refreshStats()
		local names = {}
		for _, item in ipairs(list) do
			table.insert(names, typeof(item) == "table" and item.Title or tostring(item))
		end
		logEvent("Info", "Modules (" .. tostring(#names) .. "): " .. (#names > 0 and table.concat(names, ", ") or "None"))
	end,
})

DropdownSection:Dropdown({
	Title = "Display Quality",
	Desc = "Single-select morph với chấm màu & badge",
	Multi = false,
	SearchBarEnabled = true,
	BackdropBlur = true,
	Values = {
		{ Title = "Ultra Retina", Desc = "Full 4x optical detail", Color = Color3.fromHex("#0A84FF"), Badge = "4X" },
		{ Title = "Balanced", Desc = "Smooth 60fps daily driver", Color = Color3.fromHex("#30D158"), Badge = "60FPS" },
		{ Title = "Battery Saver", Desc = "Optimized for mobile devices", Color = Color3.fromHex("#FF9F0A"), Badge = "ECO" },
	},
	Value = "Ultra Retina",
	Flag = "DisplayQuality",
	Callback = function(val)
		local title = typeof(val) == "table" and val.Title or tostring(val)
		activeQuality = title
		refreshStats()
		logEvent("Success", "Display Quality -> " .. title)
		WindUI:Notify({
			Title = "Display Quality",
			Content = "Switched preset to " .. title,
			Icon = "sfsymbols:sparkles",
			Duration = 2.4,
		})
	end,
})

DropdownSection:Dropdown({
	Title = "Quick Actions Menu",
	Desc = "Chế độ Menu chạy lệnh trực tiếp từng mục",
	Menu = true,
	BackdropBlur = true,
	Values = {
		{
			Title = "Select All Modules",
			Desc = "Bật toàn bộ module mở khóa",
			Icon = "sfsymbols:checkmarkCircle",
			Callback = function()
				ModulesDropdown:SelectAll()
				logEvent("Success", "Selected all unlocked modules")
			end,
		},
		{
			Title = "Invert Module Selection",
			Desc = "Đảo ngược các module đang chọn",
			Icon = "sfsymbols:arrowLeftArrowRight",
			Callback = function()
				ModulesDropdown:InvertSelection()
				logEvent("Info", "Inverted module selection")
			end,
		},
		{
			Title = "Reset Default Modules",
			Desc = "Khôi phục danh sách mặc định ban đầu",
			Icon = "sfsymbols:arrowCounterclockwise",
			Callback = function()
				ModulesDropdown:Reset()
				logEvent("Warn", "Reset modules to defaults")
			end,
		},
		{ Type = "Divider" },
		{
			Title = "Toggle • • • Control Bar",
			Desc = "Mở/đóng khay kính trên cùng",
			Icon = "sfsymbols:ellipsis",
			Callback = function()
				if Window.NewFormHandle then
					Window.NewFormHandle:Toggle(true)
				end
			end,
		},
	},
})

local ColorSection = OverviewTab:Section({
	Title = "Studio Colorpicker",
	Desc = "Tam giác 45° xoay đồng bộ vòng Hue 360°, thanh RGB 0–255, Harmonies & Eyedropper",
	Opened = true,
})

ColorSection:Colorpicker({
	Title = "Primary Glass Tint",
	Desc = "Có thanh Alpha + preview trực tiếp trên ô màu khi kéo",
	Default = Color3.fromHex("#0A84FF"),
	Transparency = 0.15,
	Flag = "PrimaryGlassTint",
	Callback = function(color, alpha)
		activeHex = "#" .. color:ToHex():upper()
		refreshStats()
		local op = math.floor((1 - (alpha or 0)) * 100 + 0.5)
		logEvent("Success", string.format("Primary Tint -> %s (Opacity %d%%)", activeHex, op))
	end,
})

ColorSection:Colorpicker({
	Title = "Accent Highlight",
	Desc = "Chuyển tab Wheel / RGB / Tone hoặc hút màu bằng Eyedropper",
	Default = Color3.fromHex("#BF5AF2"),
	Flag = "AccentHighlight",
	Callback = function(color)
		local hex = "#" .. color:ToHex():upper()
		logEvent("Info", "Accent Highlight -> " .. hex)
		WindUI:Notify({
			Title = "Accent Updated",
			Content = "Applied " .. hex,
			Icon = "sfsymbols:paintbrush",
			Duration = 2.2,
		})
	end,
})

-- =========================================================================
-- TAB 2: CONTROLS (Toggles + Keybind HUD + Sliders + Inputs + Steppers)
-- =========================================================================
local ControlsTab = Window:Tab({
	Title = "Controls",
	Icon = "sfsymbols:sliderHorizontal3",
})

local InputSection = ControlsTab:Section({
	Title = "Toggles & Keybinds",
	Desc = "Mở Keybind HUD từ nút ⌘ trên thanh • • • để theo dõi phím tắt",
	Opened = true,
})

local GlassBoostToggle = InputSection:Toggle({
	Title = "Adaptive Glass Boost",
	Desc = "Gắn phím F (Toggle) và ghim nút nổi nhanh",
	Value = true,
	Flag = "AdaptiveGlassBoost",
	Callback = function(state)
		logEvent("Info", "Adaptive Glass Boost -> " .. tostring(state))
	end,
})
GlassBoostToggle:BindKey({ Value = "F", Mode = "Toggle" })
GlassBoostToggle:PinButton({ Title = "Glass", Icon = "sfsymbols:sparkles" })

local FocusHoldToggle = InputSection:Toggle({
	Title = "Focus Dimmer (Hold)",
	Desc = "Kiểu Checkbox kèm phím giữ Q",
	Type = "Checkbox",
	Value = false,
	Flag = "FocusDimmer",
	Callback = function(state)
		logEvent("Info", "Focus Dimmer -> " .. tostring(state))
	end,
})
FocusHoldToggle:BindKey({ Value = "Q", Mode = "Hold" })

local TuningSection = ControlsTab:Section({
	Title = "Sliders, Progress & Steppers",
	Opened = true,
})

local FovProgress = TuningSection:ProgressBar({
	Title = "Viewport FOV Ratio",
	Value = { Min = 60, Max = 120, Default = 84 },
})

TuningSection:Slider({
	Title = "Field of View",
	Step = 1,
	Value = { Min = 60, Max = 120, Default = 84 },
	Flag = "ViewportFOV",
	Callback = function(v)
		FovProgress:Set(v)
	end,
})

TuningSection:RangeSlider({
	Title = "Render Distance",
	Step = 5,
	Value = { Min = 20, Max = 200, Default = { 45, 140 } },
	Flag = "RenderRange",
	Callback = function(range)
		logEvent("Info", string.format("Render Range -> %d .. %d", range[1], range[2]))
	end,
})

TuningSection:Input({
	Title = "Refresh Rate (Hz)",
	Numeric = true,
	Stepper = true,
	Min = 30,
	Max = 240,
	Step = 10,
	Value = 60,
	Flag = "RefreshHz",
	Callback = function(hz)
		logEvent("Info", "Refresh Rate -> " .. tostring(hz) .. " Hz")
	end,
})

TuningSection:Input({
	Title = "Workspace Label",
	Placeholder = "MacBook Pro Studio",
	ClearButton = true,
	Flag = "WorkspaceLabel",
	Callback = function(txt)
		if txt and txt ~= "" then
			logEvent("Info", "Label -> " .. txt)
		end
	end,
})

TuningSection:Button({
	Title = "Reset All Demo Defaults",
	Icon = "sfsymbols:arrowCounterclockwise",
	Confirm = true,
	ConfirmTitle = "Tap again to reset",
	Callback = function()
		ModulesDropdown:Reset()
		FovProgress:Set(84)
		WindUI:SetTheme("MacOS")
		activeTheme = "MacOS"
		refreshStats()
		logEvent("Warn", "All demo controls reset to defaults")
	end,
})

-- =========================================================================
-- TAB 3: SYSTEM (Themes + NavBar 4-Dir + • • • Handle + Live Console)
-- =========================================================================
local SystemTab = Window:Tab({
	Title = "System",
	Icon = "sfsymbols:gearshape",
})

local AppearanceSection = SystemTab:Section({
	Title = "Appearance & Layout",
	Desc = "Đổi Dark/Light để kiểm tra viền 2 line và kính mờ ở cả 2 chế độ",
	Opened = true,
})

AppearanceSection:Segmented({
	Title = "Theme",
	Values = { "MacOS", "MacOSLight", "Midnight", "Indigo" },
	Value = "MacOS",
	Callback = function(theme)
		activeTheme = theme
		WindUI:SetTheme(theme)
		refreshStats()
		logEvent("Info", "Theme -> " .. theme)
	end,
})

AppearanceSection:Segmented({
	Title = "Layout Mode",
	Values = { "NewForm", "Classic" },
	Value = "NewForm",
	Callback = function(mode)
		Window:SetLayoutMode(mode)
		logEvent("Info", "LayoutMode -> " .. mode)
	end,
})

AppearanceSection:Segmented({
	Title = "NavBar Anchor",
	Values = { "Bottom", "Top", "Left", "Right" },
	Value = "Bottom",
	Callback = function(pos)
		Window:SetNavBarPosition(pos)
		logEvent("Info", "NavBar Position -> " .. pos)
	end,
})

AppearanceSection:Segmented({
	Title = "Notification Style",
	Values = { "MacOS", "DynamicIsland" },
	Value = "MacOS",
	Callback = function(style)
		WindUI:SetNotificationStyle(style)
		WindUI:Notify({
			Title = "Notification Style",
			Subtitle = style,
			Content = "Switched alert presentation to " .. style,
			Icon = "sfsymbols:bell",
			Duration = 2.6,
		})
	end,
})

local QuickToolsSection = SystemTab:Section({
	Title = "Window Shortcuts",
	Opened = true,
})

QuickToolsSection:Button({
	Title = "Toggle • • • Glass Bar",
	Desc = "Hoặc hover / kéo thanh • • • ở đỉnh giữa cửa sổ",
	Icon = "sfsymbols:ellipsis",
	Callback = function()
		if Window.NewFormHandle then
			Window.NewFormHandle:Toggle(true)
		end
	end,
})

QuickToolsSection:Button({
	Title = "Toggle Keybind HUD",
	Icon = "sfsymbols:command",
	Callback = function()
		Window:ToggleKeybindMenu()
	end,
})

QuickToolsSection:Button({
	Title = "Open Spotlight Search (⌘K)",
	Icon = "sfsymbols:magnifyingglass",
	Callback = function()
		Window:OpenSearch()
	end,
})

ActivityLog = SystemTab:Console({
	Title = "Event Console",
	Height = 135,
	ShowControls = true,
})
ActivityLog:Success("macOS WindUI Pro Showcase ready")
ActivityLog:Info("Tap any Dropdown pill to see Container-Transform Morph")
ActivityLog:Info("Open Colorpicker to test rotating 45° Triangle & RGB sliders")

-- Built-in Advanced Settings Tab
Window:CreateSettingsTab({ Title = "Settings" })

OverviewTab:Select()
