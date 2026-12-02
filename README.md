<p align="center">
  <img src="assets/banner_intro_glass_oil.png" alt="macOS WindUI" width="100%">
</p>

# macOS WindUI

> **Languages:** [English](#english) | [Tiếng Việt](#tiếng-việt)

A macOS-styled fork of [WindUI](https://github.com/Footagesus/WindUI) for Roblox Luau scripts. Includes offline icon packs (SF Symbols, Lucide, Solar, Craft, Geist, Gravity), **Tahoe** floating inset sidebar layout, **NewForm** floating NavBar, and **Classic** attached Sidebar layouts, Classic (`"Old"`) & Modern (`"New"`) KeySystems, responsive **Screen Size UI Adapt**, multi-hub workspace switcher, macOS notifications and Dynamic Island, a keybind HUD, and search overlay.

## Quick Start

### Run the demo (`example.luau`)
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/example.luau"))()
```

### Load the library (`main.luau`)
```lua
local WindUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/main.luau"))()
```

### Load from local workspace (`readfile`)
```lua
local WindUI = loadstring(readfile("main.luau"))()
```

---

<a id="english"></a>
## English Guide

### 1. Create a Window

`WindUI:CreateWindow(config)` defaults to the dark `"MacOS"` theme with `AutoScale = true`.

```lua
local WindUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/main.luau"))()

local Window = WindUI:CreateWindow({
    Title = "My Hub",
    Author = "v1.6.66",
    Icon = "folder",        -- Lucide name, "sfsymbols:<name>", "solar:<name>", or "rbxassetid://..."
    Folder = "MyHub",       -- Executor workspace folder for saved configs
    Theme = "MacOS",        -- "MacOS" (dark) or "MacOSLight" (light)
    Size = UDim2.fromOffset(600, 420),
    Transparent = true,
    ScreenAdapt = "Auto",   -- "Auto" | "Compact" | "Standard" | "Large" | "Off" (also Window:SetScreenAdapt / GetScreenAdapt)
    LayoutMode = "Tahoe",   -- "Tahoe" (floating sidebar) | "NewForm" (floating dock) | "Classic" (attached sidebar)
    SidebarMode = "Full",   -- "Full" or "IconOnly" (defaults to "IconOnly" on touch-only mobile)
    ToggleKey = Enum.KeyCode.RightShift,

    Intro = {
        Enabled = true,
        Title = "My Hub",
        Subtitle = "Loading workspace",
        Icon = "sparkles",
    },

    OpenButton = {
        Title = "My Hub",
        Enabled = true,
        OnlyMobile = false,
        SearchButton = true,
    },
})

Window:Tag({
    Title = "v1.6.66",
    Color = Color3.fromHex("#0A84FF"),
})
```

### 2. Sections & Tabs

```lua
local MainGroup = Window:Section({
    Title = "Main",
    Opened = true,
})

local MainTab = MainGroup:Tab({
    Title = "Combat & Farm",
    Icon = "zap",
})

MainTab:SetBadge("NEW")

local CombatSection = MainTab:Section({
    Title = "Auto Farm",
    Desc = "Target priority and speed",
    Opened = true,
})
```

### 3. Elements

Every input element accepts `Flag = "Name"` so its value is readable via `WindUI.Flags["Name"]` and saved by `ConfigManager`.

#### Toggle, Keybind & Floating Pin
```lua
local AutoFarm = CombatSection:Toggle({
    Title = "Auto Farm",
    Desc = "Attack nearest targets",
    Type = "Toggle", -- "Toggle" or "Checkbox"
    Value = false,
    Flag = "AutoFarmEnabled",
    Callback = function(state)
        print("Auto Farm:", state)
    end,
})

AutoFarm:BindKey({
    Value = "F",
    Mode = "Toggle", -- "Toggle" | "Hold" | "Always"
})

AutoFarm:PinButton({
    Title = "Auto Farm",
    Icon = "zap",
})
```

#### Segmented Control
```lua
CombatSection:Segmented({
    Title = "Attack Mode",
    Values = { "Fast", "Safe", "Stealth" },
    Value = "Fast",
    Flag = "AttackMode",
    Callback = function(selected)
        print("Mode:", selected)
    end,
})
```

#### Slider & RangeSlider
```lua
CombatSection:Slider({
    Title = "WalkSpeed",
    Step = 1,
    Value = { Min = 16, Max = 200, Default = 48 },
    Flag = "WalkSpeed",
    Callback = function(value)
        print("Speed:", value)
    end,
})

CombatSection:RangeSlider({
    Title = "Distance",
    Step = 1,
    Value = { Min = 0, Max = 150, Default = { 20, 80 } },
    Flag = "DistanceRange",
    Callback = function(range)
        print("Min:", range[1], "Max:", range[2])
    end,
})
```

#### Dropdown & Inline ControlBar (Standard Native macOS)
Clean raised `CornerRadius = 99` trigger pill with single rotating downward chevron and crisp native macOS `NSMenu` popover (fuzzy search, `↑`/`↓`/`Enter`/`Esc`, Multi `All`/`Invert`/`Clear`/`Reset`, rich items `Header`, `Divider`, `Color`, `Badge`, `Desc`, `Locked` — zero frost glass). Pair with `Tab:ControlBar({ Items = ... })` for inline capsule strips combining `Switch` (`○` OFF ring), `Color` palette pill, Tahoe `Slider`, `Input`, and `Dropdown`.

```lua
local Drop = CombatSection:Dropdown({
    Title = "Targets",
    Values = {
        { Type = "Header", Title = "Priority" },
        { Title = "Bosses", Desc = "Priority targets", Color = Color3.fromHex("#0A84FF"), Badge = "PRO" },
        { Title = "Mobs", Desc = "Regular enemies", Color = Color3.fromHex("#30D158") },
        { Type = "Divider" },
        { Title = "Chests", Desc = "Loot containers", Badge = "LOOT" },
    },
    Value = { "Bosses" },
    Multi = true,
    SearchBarEnabled = true, -- auto-enabled when >= 6 items unless explicitly false
    Flag = "TargetFilter",
    Callback = function(selected)
        print("Target:", selected)
    end,
})

CombatSection:ControlBar({
    Dividers = true,
    Items = {
        { Type = "Toggle", Title = "Switch", Value = false },
        { Type = "Colorpicker", Title = "Color", Default = Color3.new(1, 1, 1) },
        { Type = "Slider", Min = 0, Max = 100, Default = 50 },
    },
})
```

#### Input & Numeric Stepper
```lua
CombatSection:Input({
    Title = "Webhook URL",
    Placeholder = "https://discord.com/api/webhooks/...",
    Masked = false,
    ClearButton = true,
    Callback = function(text)
        print("Webhook:", text)
    end,
})

CombatSection:Input({
    Title = "Refresh Delay (s)",
    Numeric = true,
    Stepper = true,
    Min = 1,
    Max = 60,
    Step = 1,
    Value = 5,
    Callback = function(num)
        print("Delay:", num)
    end,
})
```

#### Button & Colorpicker (Palette Pill + 45° Triangle + RGB + Harmonies)
Clean capsule `NSColorWell` pill (`CornerRadius = 99`) with an auto-contrasting **Palette icon** opening a clean native macOS dialog (no frost glass) featuring a **360° Hue Ring + inscribed 45° SV triangle**, **live-gradient RGB sliders with editable `0–255` boxes**, **live Harmonies + macOS System Palette**, Eyedropper, and Saved Colors shelf.

```lua
CombatSection:Button({
    Title = "Reset Stats",
    Icon = "rotate-ccw",
    Confirm = true,
    ConfirmTitle = "Tap again to confirm",
    Callback = function()
        print("Reset")
    end,
})

CombatSection:Colorpicker({
    Title = "ESP Color",
    Default = Color3.fromHex("#0A84FF"),
    Transparency = 0.15,
    Flag = "ESPColor",
    Callback = function(color, transparency)
        print("Color:", color, transparency)
    end,
})
```

### 4. StatCard, ProgressBar & Console

```lua
local Stats = CombatSection:StatCard({
    Title = "Session",
    Columns = 2,
    Items = {
        { Title = "FPS", Value = "120", Color = "#30D158" },
        { Title = "Ping", Value = "24 ms", Color = "#0A84FF" },
    },
})
Stats:SetItem(1, { Title = "FPS", Value = "144", Color = "#30D158" })

local Progress = CombatSection:ProgressBar({
    Title = "Quest Progress",
    Value = { Min = 0, Max = 100, Default = 45 },
})
Progress:Set(75)

local Log = CombatSection:Console({
    Title = "Logs",
    Height = 140,
    ShowControls = true,
})
Log:Info("Scanner ready")
Log:Success("Found 3 targets")
Log:Warn("Low stamina")
```

### 5. Notifications

```lua
WindUI:SetNotificationStyle("MacOS") -- "MacOS" or "DynamicIsland"
WindUI:SetNotificationPosition("TopRight") -- TopRight, TopCenter, TopLeft, BottomRight, BottomCenter, BottomLeft

WindUI:Notify({
    Title = "Auto Farm Enabled",
    Subtitle = "Combat",
    Content = "Scanning within 75 studs.",
    Icon = "zap",
    Duration = 5,
})
```

### 6. Settings Tab, Liquid Glass NavBar & Search

In `LayoutMode = "NewForm"`, WindUI renders a minimalist **iOS 26 / macOS 26 Liquid Glass Navigate Bar**:
- **Morphing Orbs + Hero Tab Capsule**: Resting `44×44` Hub (`✨`) and Search (`🔍`) orbs bloom outward on hover/touch (`✨ ⚙️ ⌘` / `🔍 👁️ ✕`) with zero shift on the center tab capsule, pure `Frame` islands (zero `CanvasGroup`s), and asymmetric safe-area clearance across all 4 NavBar edges (`Bottom`, `Top`, `Left`, `Right`) and Roblox TopBar.
- **Unclipped Bulging Crystal Lens**: Selecting or drag-scrubbing tabs swells the active quartz lens (`34px` → `50–52px` tall, `ClipsDescendants = false` outside `TabScroll`) with `1.15x` live optical tab magnification, exclusive mid-glide text rendering (zero double-text ghosting), a single crisp rim stroke, frosted Light-mode contrast, and zero inner diamond/star overlay artifacts.
- **Dedicated `LiquidBlurEngine` (`src/modules/LiquidBlurEngine.lua`)**:
  - **2D Golden-Angle Vogel Disk UI Mirror (`UIBlur = true`, default)**: Automatically scans visible UI behind `NavBar`, blocks raw sharp text bleed-through, ignores mobile system overlays (`TouchGui`), preserves neutral Light/pastel tones (zero blue vibrancy cast or dark text-stroke bleed), and stamps flat UI `Frame`s, `ImageLabel`s, and `TextLabel`s across a 5–7 tap Vogel disk (`1.05x` dock / `1.18x` convex lens magnification).
  - **Opt-In 3D Workspace Glass + Near-DoF (`WorkspaceBlur = false` by default)**: Disabled by default so zero 3D `Material.Glass` parts or `Lighting.DepthOfFieldEffect` appear on screen; pass `NavBar = { WorkspaceBlur = true }` to opt in.
- **Tahoe Visual Polish & Surface Hierarchy**: Unlinked `Tahoe` elements render as clean isolated capsules without redundant 9-slice link frames or corner artifacts; subtle `UIGradient` sheen, `Creator.NewShadow` elevation shadows (`Dialog`, `Notification`, `TahoeSidebarCard`, `TahoeCard`, `ControlBar`), and individual outer-corner hover/header styling (`TL-TR` / `0` / `BL-BR`) apply cleanly across Dark and Light themes.

```lua
Window:CreateSettingsTab({ Title = "Settings" })

Window:SetLayoutMode("Tahoe")   -- "Tahoe" | "NewForm" | "Classic"
Window:SetScreenAdapt("Auto")   -- "Auto" | "Compact" | "Standard" | "Large" | "Off"
Window:SetNavBarPosition("Bottom") -- "Bottom" | "Top" | "Left" | "Right"

-- Quick search (Ctrl+K / Cmd+K)
-- Window:OpenSearch()
-- Window:SearchElements("walk speed")

MainTab:Select()
```

### 7. Welcome Tab & Background Image

```lua
local Window = WindUI:CreateWindow({
    Title = "My Hub",
    BackgroundImage = "https://example.com/wallpaper.png",
    BackgroundImageTransparency = 0.25,
    Welcome = {
        Enabled = true,
        TabTitle = "Welcome",
        Greeting = "hello",
        Title = "My Hub",
        Subtitle = "v1.6.66",
        Description = "Short description shown on the welcome screen.",
        ButtonText = "Get Started",
        HideTopbar = true,
        ShowInNavBar = false,
    },
})

-- Runtime API:
-- Window:SetBackgroundImage(url, transparency)
-- Window:SetBackgroundImageTransparency(0.3)
-- Window:ShowWelcome()
```

### 8. Key System (`Type = "New"` or `"Old"`)

Supports both the **New** macOS Welcome Login screen (`Type = "New"` / `"Modern"`, default) and the compact **Classic / Old** WindUI Key Dialog (`Type = "Old"` / `"Classic"`):

```lua
local Window = WindUI:CreateWindow({
    Title = "My Hub",
    LayoutMode = "Tahoe",
    ScreenAdapt = "Auto",
    KeySystem = {
        Type = "Old", -- "Old" / "Classic" or "New" / "Modern"
        Title = "My Hub",
        Note = "Demo key: <b>MACOS-2026</b>",
        URL = "https://github.com/darkfantasyisreal/Macos-Windui",
        Key = { "MACOS-2026" },
        GetKeyTitle = "Get Key",
        SubmitTitle = "Sign In",
        IntroDuration = 1.95,
        PlayIntroAfterLogin = true,
        SaveKey = false,
    },
})
```

### 9. Multi-Hub Workspaces

Run multiple `WindUI:CreateWindow(...)` scripts together. Only one hub renders at a time while background hubs stay paused with their flags and callbacks preserved.

- Tap the `⌘` toolbar/NavBar button to open the switcher (right-click `⌘` for Keybinds).
- Runtime API: `Window:ToggleWorkspaceSwitcher()`, `Window:SwitchWorkspace(idOrTitle)`, `Window:GetWorkspaces()`.

### Examples (`examples/`)

```lua
-- Pro Elements Showcase (Corner-99 Morph Dropdown, Rotating 45° Triangle Colorpicker, • • • Glass Bar)
loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/main/examples/pro_elements_example.luau"))()

-- Key System login + NewForm (demo key: MACOS-2026)
loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/examples/newform_keysystem_login.luau"))()

-- All elements + Welcome tab + live wallpaper controls
loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/examples/newform_full_elements.luau"))()

-- Combat hub (dark)
loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/examples/newform_combat_hub.luau"))()

-- RPG autofarm hub (light)
loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/examples/newform_autofarm_rpg.luau"))()

-- Utility & appearance toolbox
loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/examples/newform_studio_toolbox.luau"))()

-- 9 concurrent hubs with Workspace Switcher
loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/examples/newform_9_workspaces.luau"))()
```

---

<a id="tiếng-việt"></a>
## Tiếng Việt

### 1. Nạp thư viện & tạo cửa sổ

```lua
local WindUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/darkfantasyisreal/Macos-Windui/refs/heads/beta/main.luau"))()

local Window = WindUI:CreateWindow({
    Title = "Hub Của Bạn",
    Author = "v1.6.66",
    Icon = "folder",
    Folder = "MyHub",       -- Thư mục lưu config trong workspace executor
    Theme = "MacOS",        -- "MacOS" (tối) hoặc "MacOSLight" (sáng)
    Size = UDim2.fromOffset(600, 420),
    Transparent = true,
    ScreenAdapt = "Auto",   -- "Auto" | "Compact" | "Standard" | "Large" | "Off"
    LayoutMode = "Tahoe",   -- "Tahoe" (sidebar nổi) | "NewForm" (thanh điều hướng nổi) | "Classic" (sidebar gắn viền)
    SidebarMode = "Full",   -- "Full" hoặc "IconOnly" (tự dùng "IconOnly" trên mobile cảm ứng)
    ToggleKey = Enum.KeyCode.RightShift,
    OpenButton = {
        Title = "Mở Hub",
        Enabled = true,
        OnlyMobile = false,
        SearchButton = true,
    },
})
```

### 2. Nhóm Sidebar, Tab & Section

- `Window:Section(...)`: Tạo nhóm trên sidebar.
- `Group:Tab(...)` hoặc `Window:Tab(...)`: Tạo tab.
- `Tab:Section(...)`: Gom nhóm các điều khiển bên trong tab.

```lua
local MainGroup = Window:Section({ Title = "Chính", Opened = true })
local MainTab = MainGroup:Tab({ Title = "Auto Farm", Icon = "zap" })
local FarmSection = MainTab:Section({ Title = "Tự động đánh", Opened = true })
```

### 3. Các thành phần điều khiển

```lua
-- Toggle + phím tắt + nút nổi
local AutoFarm = FarmSection:Toggle({
    Title = "Bật Auto Farm",
    Value = false,
    Flag = "AutoFarm",
    Callback = function(state)
        print("Auto Farm:", state)
    end,
})
AutoFarm:BindKey({ Value = "F", Mode = "Toggle" })
AutoFarm:PinButton({ Title = "Auto Farm", Icon = "zap" })

-- Segmented, Slider, RangeSlider
FarmSection:Segmented({
    Title = "Thông báo",
    Values = { "MacOS", "DynamicIsland" },
    Value = "MacOS",
    Callback = function(style)
        WindUI:SetNotificationStyle(style)
    end,
})

FarmSection:Slider({
    Title = "WalkSpeed",
    Step = 1,
    Value = { Min = 16, Max = 200, Default = 50 },
    Callback = function(val) end,
})

FarmSection:Dropdown({
    Title = "Mục tiêu",
    Values = {
        { Type = "Header", Title = "Ưu tiên" },
        { Title = "Boss", Desc = "Mục tiêu ưu tiên", Color = Color3.fromHex("#0A84FF"), Badge = "PRO" },
        { Title = "Quái thường", Color = Color3.fromHex("#30D158") },
        { Type = "Divider" },
        { Title = "Rương", Badge = "LOOT" },
    },
    Value = { "Boss" },
    Multi = true,
    SearchBarEnabled = true,
    Callback = function(selected) end,
})

FarmSection:ControlBar({
    Dividers = true,
    Items = {
        { Type = "Toggle", Title = "Switch", Value = false },
        { Type = "Colorpicker", Title = "Color", Default = Color3.new(1, 1, 1) },
        { Type = "Slider", Min = 0, Max = 100, Default = 50 },
    },
})

FarmSection:Colorpicker({
    Title = "Màu ESP",
    Default = Color3.fromHex("#0A84FF"),
    Transparency = 0.15,
    Callback = function(color, transparency) end,
})

FarmSection:Input({
    Title = "Chu kỳ (giây)",
    Numeric = true,
    Stepper = true,
    Min = 1,
    Max = 60,
    Step = 1,
    Value = 5,
    Callback = function(val) end,
})

FarmSection:Button({
    Title = "Reset nhân vật",
    Icon = "rotate-ccw",
    Confirm = true,
    ConfirmTitle = "Bấm lại để xác nhận",
    Callback = function() end,
})
```

### 4. Tab Settings, NewForm & Workspace Switcher

```lua
Window:CreateSettingsTab({ Title = "Cài đặt" })
Window:SetLayoutMode("Tahoe")   -- "Tahoe" | "NewForm" | "Classic"
Window:SetScreenAdapt("Auto")   -- "Auto" | "Compact" | "Standard" | "Large" | "Off"
Window:SetNavBarPosition("Bottom") -- "Bottom" | "Top" | "Left" | "Right"
MainTab:Select()
```

- Mở tìm kiếm nhanh bằng `Ctrl+K` / `Cmd+K` hoặc `Window:OpenSearch()`.
- Chế độ `NewForm` trang bị **Liquid Glass Navigate Bar** tối giản chuẩn iOS 26 / macOS 26 (100% pure `Frame`, không `CanvasGroup`) với giọt kính lồi `50–52px` một viền sắc nét (đã loại bỏ hoàn toàn vệt hình thoi/ngôi sao, chồng chữ mid-glide và viền đen mờ chữ), tự động chừa khoảng an toàn cho cả Roblox TopBar và 4 cạnh NavBar, kèm **`LiquidBlurEngine`** blur UI 2D Vogel Disk mặc định (`WorkspaceBlur = false` mặc định để không xuất hiện chấm/thanh kính 3D thừa, có thể bật opt-in qua `NavBar = { WorkspaceBlur = true }`).
- Chế độ `Tahoe` giữ các phần tử độc lập gọn gàng không sinh frame link/góc 9-slice dư thừa, áp dụng đồng bộ **UIShadow/elevation**, **UIGradient** tinh tế, và bo góc đơn lẻ (`TL-TR` / `0` / `BL-BR`) cho hover từng hàng và header Code.
- Thanh `• • •` trên cùng trong chế độ `NewForm` là dạng Dynamic Glass Pill viền 2 line (hover hiện 3 chấm Traffic Light, kéo xuống/bấm mở khay kính ngưng tụ gồm Đóng / Ẩn / Toàn màn hình / Keybind HUD).
- Bấm nút `⌘` để chuyển giữa nhiều script WindUI chạy cùng lúc (`Window:ToggleWorkspaceSwitcher()`, `Window:SwitchWorkspace(idOrTitle)`).
- Đặt `Welcome = false` trong `CreateWindow` nếu muốn bỏ qua màn hình Welcome.
