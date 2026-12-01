local WindUI = {
	Window = nil,
	Theme = nil,
	Creator = require("./modules/Creator"),
	LocalizationModule = require("./modules/Localization"),
	NotificationModule = require("./components/Notification"),
	Themes = nil,
	Transparent = false,

	TransparencyValue = 0.15,

	UIScale = 1,

	ConfigManager = nil,
	Flags = {},
	FloatingButtons = {},
	Version = "0.0.0",

	Services = require("./utils/services/Init"),

	OnThemeChangeFunction = nil,

	cloneref = nil,
	UIScaleObj = nil,

	CreateWindow = nil,

	CurrentInput = nil,
}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

WindUI.cloneref = cloneref

local HttpService = cloneref(game:GetService("HttpService"))
local Players = cloneref(game:GetService("Players"))
local CoreGui = cloneref(game:GetService("CoreGui"))
local RunService = cloneref(game:GetService("RunService"))
local UserInputService = cloneref(game:GetService("UserInputService"))

function WindUI.GenerateGUID()
	return HttpService:GenerateGUID(false)
end

local CurInput = WindUI.GenerateGUID()

UserInputService.InputBegan:Connect(function(Input, GameProcessed)
	--[[if GameProcessed then
		return
	end]]

	task.defer(function()
		if
			Input.UserInputType == Enum.UserInputType.MouseButton1
			or Input.UserInputType == Enum.UserInputType.Touch
		then
			if WindUI.CurrentInput and WindUI.CurrentInput ~= CurInput then
				return
			end

			WindUI.CurrentInput = CurInput
			--print(CurInput)
			--WindUI.InputStartedOnUI = false
		end
	end)
end)
UserInputService.InputEnded:Connect(function(Input, GameProcessed)
	if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
		if WindUI.CurrentInput and WindUI.CurrentInput ~= CurInput then
			return
		end

		WindUI.CurrentInput = nil
	end
end)

local LocalPlayer = Players.LocalPlayer or nil

local Package = HttpService:JSONDecode(require("../build/package"))
if Package then
	WindUI.Version = Package.version
end

local KeySystem = require("./components/KeySystem")
local Intro = require("./components/window/Intro")

local Creator = WindUI.Creator

local New = Creator.New

--local Tween = Creator.Tween
--local ServicesModule = WindUI.Services

local Acrylic = require("./utils/Acrylic/Init")

local ProtectGui = protectgui or (syn and syn.protect_gui) or function() end

local GUIParent = gethui and gethui() or (CoreGui or LocalPlayer:WaitForChild("PlayerGui"))

local UIScaleObj = New("UIScale", {
	Scale = WindUI.UIScale,
})

WindUI.UIScaleObj = UIScaleObj

WindUI.ScreenGui = New("ScreenGui", {
	Name = "WindUI",
	Parent = GUIParent,
	IgnoreGuiInset = true,
	ScreenInsets = "None",
	DisplayOrder = -99999,
}, {

	New("Folder", {
		Name = "Window",
	}),
	-- New("Folder", {
	--     Name = "Notifications"
	-- }),
	-- New("Folder", {
	--     Name = "Dropdowns"
	-- }),
	New("Folder", {
		Name = "KeySystem",
	}),
	New("Folder", {
		Name = "Popups",
	}),
	New("Folder", {
		Name = "ToolTips",
	}),
})

WindUI.NotificationGui = New("ScreenGui", {
	Name = "WindUI/Notifications",
	Parent = GUIParent,
	IgnoreGuiInset = true,
	DisplayOrder = 9999,
})
WindUI.DropdownGui = New("ScreenGui", {
	Name = "WindUI/Dropdowns",
	Parent = GUIParent,
	IgnoreGuiInset = true,
})
WindUI.TooltipGui = New("ScreenGui", {
	Name = "WindUI/Tooltips",
	Parent = GUIParent,
	IgnoreGuiInset = true,
})
ProtectGui(WindUI.ScreenGui)
ProtectGui(WindUI.NotificationGui)
ProtectGui(WindUI.DropdownGui)
ProtectGui(WindUI.TooltipGui)

Creator.Init(WindUI)

function WindUI:SetParent(parent)
	if WindUI.ScreenGui then
		WindUI.ScreenGui.Parent = parent
	end
	if WindUI.NotificationGui then
		WindUI.NotificationGui.Parent = parent
	end
	if WindUI.DropdownGui then
		WindUI.DropdownGui.Parent = parent
	end
	if WindUI.TooltipGui then
		WindUI.TooltipGui.Parent = parent
	end
end
WindUI.TransparencyValue = math.clamp(WindUI.TransparencyValue, 0, 1)

local Holder = WindUI.NotificationModule.Init(WindUI.NotificationGui)

function WindUI:Notify(Config)
	Config = Config or {}
	Config.Holder = Holder.Frame
	Config.Window = WindUI.Window
	if not Config.Position and Holder.GetPosition then
		Config.Position = Holder.GetPosition()
	end
	return WindUI.NotificationModule.New(Config)
end

function WindUI:SetNotificationLower(Val)
	Holder.SetLower(Val)
end

function WindUI:SetNotificationPosition(PositionName)
	return Holder.SetPosition and Holder.SetPosition(PositionName)
end

function WindUI:GetNotificationPosition()
	return Holder.GetPosition and Holder.GetPosition() or "TopRight"
end

function WindUI:SetNotificationStyle(StyleName)
	return Holder.SetStyle and Holder.SetStyle(StyleName)
end

function WindUI:GetNotificationStyle()
	return Holder.GetStyle and Holder.GetStyle() or "MacOS"
end

function WindUI:ClearNotifications()
	if WindUI.NotificationModule and WindUI.NotificationModule.ClearAll then
		WindUI.NotificationModule.ClearAll()
	end
end

function WindUI:CreateFloatingButton(Config)
	return require("./components/ui/FloatingButton").New(WindUI, Config)
end

function WindUI:SetFont(FontId)
	Creator.UpdateFont(FontId)
end

function WindUI:OnThemeChange(func)
	WindUI.OnThemeChangeFunction = func
end

function WindUI:AddTheme(LTheme)
	WindUI.Themes[LTheme.Name] = LTheme
	return LTheme
end

function WindUI:SetTheme(Value)
	if WindUI.Themes[Value] then
		WindUI.Theme = WindUI.Themes[Value]
		Creator.SetTheme(WindUI.Themes[Value])

		if WindUI.OnThemeChangeFunction then
			Creator.SafeCallback(WindUI.OnThemeChangeFunction, Value)
		end

		pcall(function()
			require("./components/window/WorkspaceManager"):Refresh()
		end)

		return WindUI.Themes[Value]
	end
	return nil
end

function WindUI:OpenWorkspaceSwitcher(animate)
	return require("./components/window/WorkspaceManager"):Open(animate)
end

function WindUI:CloseWorkspaceSwitcher(animate)
	return require("./components/window/WorkspaceManager"):Close(animate)
end

function WindUI:ToggleWorkspaceSwitcher(animate)
	return require("./components/window/WorkspaceManager"):Toggle(animate)
end

function WindUI:SwitchWorkspace(idOrTitle, animate)
	return require("./components/window/WorkspaceManager"):SwitchTo(idOrTitle, animate)
end

function WindUI:GetWorkspaces()
	return require("./components/window/WorkspaceManager"):GetWorkspaces()
end

function WindUI:SearchWorkspaces(query, opts)
	return require("./components/window/WorkspaceManager"):Search(query, opts)
end

function WindUI:SetToggleStyle(style)
	return require("./components/ui/Toggle").SetGlobalStyle(style)
end

function WindUI:GetToggleStyle()
	return require("./components/ui/Toggle").GetGlobalStyle()
end

function WindUI:GetCursor()
	return require("./components/ui/Cursor").Get()
end

function WindUI:SetCustomCursor(enabledOrConfig)
	local mgr = require("./components/ui/Cursor").Get()
	if typeof(enabledOrConfig) == "table" then
		mgr:Configure(enabledOrConfig)
		return mgr:IsEnabled()
	end
	return mgr:SetEnabled(enabledOrConfig)
end

function WindUI:GetCustomCursor()
	return require("./components/ui/Cursor").Get():IsEnabled()
end

function WindUI:SetCursorPreset(preset)
	return require("./components/ui/Cursor").Get():SetPreset(preset)
end

function WindUI:GetCursorPreset()
	return require("./components/ui/Cursor").Get():GetPreset()
end

function WindUI:SetCursorImage(imageOrUrl, hotspotX, hotspotY)
	return require("./components/ui/Cursor").Get():SetImage(imageOrUrl, hotspotX, hotspotY)
end

function WindUI:GetCursorImage()
	return require("./components/ui/Cursor").Get():GetImage()
end

function WindUI:SetCursorSize(px)
	return require("./components/ui/Cursor").Get():SetSize(px)
end

function WindUI:GetCursorSize()
	return require("./components/ui/Cursor").Get():GetSize()
end

function WindUI:SetCursorColor(col)
	return require("./components/ui/Cursor").Get():SetColor(col)
end

function WindUI:GetCursorColor()
	return require("./components/ui/Cursor").Get():GetColor()
end

function WindUI:SetCursorOnlyOverUI(onlyOver)
	return require("./components/ui/Cursor").Get():SetOnlyOverUI(onlyOver)
end

function WindUI:GetCursorOnlyOverUI()
	return require("./components/ui/Cursor").Get():GetOnlyOverUI()
end

function WindUI:GetThemes()
	return WindUI.Themes
end
function WindUI:GetCurrentTheme()
	return WindUI.Theme and WindUI.Theme.Name or "MacOS"
end
function WindUI:GetTransparency()
	return WindUI.Transparent or false
end
function WindUI:GetWindowSize()
	if WindUI.Window and WindUI.Window.UIElements and WindUI.Window.UIElements.Main then
		return WindUI.Window.UIElements.Main.Size
	end
	return UDim2.new(0, 0, 0, 0)
end
function WindUI:Localization(LocalizationConfig)
	return WindUI.LocalizationModule:New(LocalizationConfig, Creator)
end

function WindUI:SetLanguage(Value)
	if Creator.Localization then
		return Creator.SetLanguage(Value)
	end
	return false
end

function WindUI:ToggleAcrylic(Value)
	if WindUI.Window and WindUI.Window.AcrylicPaint and WindUI.Window.AcrylicPaint.Model then
		WindUI.Window.Acrylic = Value
		WindUI.Window.AcrylicPaint.Model.Transparency = Value and 0.98 or 1
		if Value then
			if Acrylic.Enable then
				Acrylic.Enable()
			end
		else
			if Acrylic.Disable then
				Acrylic.Disable()
			end
		end
	end
end

function WindUI:Gradient(stops, props)
	local colorSequence = {}
	local transparencySequence = {}

	for posStr, stop in next, stops do
		local position = tonumber(posStr)
		if position then
			position = math.clamp(position / 100, 0, 1)

			local color = stop.Color
			if typeof(color) == "string" and string.sub(color, 1, 1) == "#" then
				color = Color3.fromHex(color)
			end

			local transparency = stop.Transparency or 0

			table.insert(colorSequence, ColorSequenceKeypoint.new(position, color))
			table.insert(transparencySequence, NumberSequenceKeypoint.new(position, transparency))
		end
	end

	table.sort(colorSequence, function(a, b)
		return a.Time < b.Time
	end)
	table.sort(transparencySequence, function(a, b)
		return a.Time < b.Time
	end)

	if #colorSequence < 2 then
		table.insert(colorSequence, ColorSequenceKeypoint.new(1, colorSequence[1].Value))
		table.insert(transparencySequence, NumberSequenceKeypoint.new(1, transparencySequence[1].Value))
	end

	local gradientData = {
		Color = ColorSequence.new(colorSequence),
		Transparency = NumberSequence.new(transparencySequence),
	}

	if props then
		for k, v in pairs(props) do
			gradientData[k] = v
		end
	end

	return gradientData
end

function WindUI:Popup(PopupConfig)
	PopupConfig = PopupConfig or {}
	PopupConfig.WindUI = WindUI
	return require("./components/popup/Init").new(PopupConfig, WindUI.ScreenGui.Popups)
end

function WindUI:OpenKeySystem(KeyConfig, Callback)
	KeyConfig = KeyConfig or {}
	local win = WindUI.Window
	local wrapperConfig = {
		Title = KeyConfig.WindowTitle or KeyConfig.Title or (win and win.Title) or "WindUI",
		SubTitle = KeyConfig.SubTitle or KeyConfig.Subtitle or (win and win.Author) or "macOS Sequoia",
		Icon = KeyConfig.Icon or (win and win.Icon) or "sfsymbols:sparkles",
		IconThemed = KeyConfig.IconThemed ~= nil and KeyConfig.IconThemed or true,
		Folder = KeyConfig.Folder or (win and win.Folder) or "Temp",
		Background = KeyConfig.Background or KeyConfig.BackgroundImage or (win and win.Background),
		Window = win,
		WindUI = WindUI,
		KeySystem = KeyConfig,
	}
	local hwid = gethwid or function()
		return (Players.LocalPlayer and Players.LocalPlayer.UserId) or "0"
	end
	local filename = tostring(KeyConfig.Filename or hwid())
	local ksCfg = typeof(KeyConfig) == "table" and KeyConfig or {}
	local ksType = KeySystem.NormalizeType and KeySystem.NormalizeType(ksCfg.Type or ksCfg.Style or ksCfg.Mode) or "New"
	return KeySystem.new(wrapperConfig, filename, function(ok)
		local shouldPlayAfter = (ksType == "New" and ksCfg.PlayIntroAfterLogin ~= false) or (ksCfg.PlayIntroAfterLogin == true)
		if ok == true and shouldPlayAfter then
			task.spawn(function()
				pcall(function()
					WindUI:PlayIntro(
						typeof(KeyConfig.Intro) == "table" and KeyConfig.Intro or {
							Title = wrapperConfig.Title,
							Subtitle = wrapperConfig.SubTitle,
							Icon = wrapperConfig.Icon,
							Folder = wrapperConfig.Folder,
						},
						true
					)
				end)
				if KeyConfig.ReplayWelcomeOnLogin == true and win and not win.Destroyed and win.ShowWelcome then
					pcall(function()
						win:ShowWelcome()
					end)
				end
				if Callback then
					Creator.SafeCallback(Callback, ok)
				end
			end)
		else
			if Callback then
				Creator.SafeCallback(Callback, ok)
			end
		end
	end)
end

function WindUI:PlayIntro(IntroConfig, Synchronous)
	IntroConfig = IntroConfig or {}
	local win = WindUI.Window
	local merged = {
		Title = IntroConfig.Title or (win and win.Title) or "WindUI",
		SubTitle = IntroConfig.SubTitle or IntroConfig.Subtitle or (win and win.Author) or "macOS Sequoia",
		Icon = IntroConfig.Icon or (win and win.Icon) or "solar:folder-2-bold-duotone",
		Folder = IntroConfig.Folder or (win and win.Folder) or "Temp",
		WindUI = WindUI,
		Intro = IntroConfig,
	}
	return Intro.Play(merged, WindUI.ScreenGui.KeySystem or WindUI.ScreenGui, Synchronous ~= false)
end

WindUI.Themes = require("./themes/Init")(WindUI, Creator)

Creator.Themes = WindUI.Themes

WindUI:SetTheme("MacOS")
WindUI:SetLanguage(Creator.Language)

function WindUI:CreateWindow(Config)
	Config = Config or {}
	local CreateWindow = require("./components/window/Init")

	if not RunService:IsStudio() and writefile and isfolder and makefolder then
		local folderName = Config.Folder
		if not folderName or folderName == "" then
			folderName = Creator.SanitizeFilename(tostring(Config.Title or "WindUI"))
		end
		task.spawn(function()
			pcall(function()
				local env = (typeof(getgenv) == "function" and getgenv()) or shared or _G
				local dirCache = env and env.__WindUI_CreatedDirs
				if env and typeof(dirCache) ~= "table" then
					dirCache = {}
					env.__WindUI_CreatedDirs = dirCache
				end
				if not (dirCache and dirCache["WindUI"]) then
					if not isfolder("WindUI") then
						makefolder("WindUI")
					end
					if dirCache then
						dirCache["WindUI"] = true
					end
				end
				if folderName ~= "" and not (dirCache and dirCache[folderName]) then
					if not isfolder(folderName) then
						makefolder(folderName)
					end
					if dirCache then
						dirCache[folderName] = true
					end
				end
			end)
		end)
	end

	Config.WindUI = WindUI
	Config.Window = WindUI.Window
	Config.Parent = WindUI.ScreenGui.Window

	if WindUI.Window then
		warn("You cannot create more than one window")
		return WindUI.Window
	end

	local KeySystemState = "ok"

	local isMacStyle = Config.MacOS ~= false and Config.Style ~= "Default"
	local defaultThemeName = Config.Theme or (isMacStyle and "MacOS" or "Dark")
	local Theme = WindUI.Themes[defaultThemeName] or WindUI.Themes.MacOS or WindUI.Themes.Dark

	WindUI.Theme = Theme
	Creator.SetTheme(Theme)

	local hwid = gethwid or function()
		return (Players.LocalPlayer and Players.LocalPlayer.UserId) or "0"
	end

	local Filename = tostring(hwid())

	local didAuthenticateKeySystem = false

	if Config.KeySystem then
		KeySystemState = "pending"

		local function loadKeysystem()
			KeySystem.new(Config, Filename, function(result)
				if result == true then
					didAuthenticateKeySystem = true
					KeySystemState = "ok"
				else
					KeySystemState = "cancelled"
				end
			end)
		end

		local keyFolder = Config.Folder or "Temp"
		local keyPath = keyFolder .. "/" .. Filename .. ".key"
		local hasKeyFile = isfile and readfile and isfile(keyPath)

		if Config.KeySystem.KeyValidator then
			if Config.KeySystem.SaveKey and hasKeyFile then
				local savedKey = readfile(keyPath)
				local isValid = Config.KeySystem.KeyValidator(savedKey)

				if isValid then
					KeySystemState = "ok"
				else
					loadKeysystem()
				end
			else
				loadKeysystem()
			end
		elseif not Config.KeySystem.API then
			if Config.KeySystem.SaveKey and hasKeyFile then
				local savedKey = readfile(keyPath)
				local isKey = (type(Config.KeySystem.Key) == "table") and table.find(Config.KeySystem.Key, savedKey)
					or tostring(Config.KeySystem.Key) == tostring(savedKey)

				if isKey then
					KeySystemState = "ok"
				else
					loadKeysystem()
				end
			else
				loadKeysystem()
			end
		else
			if hasKeyFile then
				local fileKey = readfile(keyPath)
				local isSuccess = false

				for _, i in next, Config.KeySystem.API do
					local serviceData = WindUI.Services[i.Type]
					if serviceData then
						local args = {}
						for _, argName in next, serviceData.Args do
							table.insert(args, i[argName])
						end

						local service = serviceData.New(table.unpack(args))
						local success = service.Verify(fileKey)
						if success then
							isSuccess = true
							break
						end
					end
				end

				if isSuccess then
					KeySystemState = "ok"
				else
					loadKeysystem()
				end
			else
				loadKeysystem()
			end
		end

		repeat
			task.wait()
		until KeySystemState ~= "pending"

		if KeySystemState ~= "ok" then
			return nil
		end
	end

	local ksCfg = typeof(Config.KeySystem) == "table" and Config.KeySystem or {}
	local ksType = KeySystem.NormalizeType and KeySystem.NormalizeType(ksCfg.Type or ksCfg.Style or ksCfg.Mode or Config.KeySystemType) or "New"
	local playAfterKey = didAuthenticateKeySystem and ((ksType == "New" and ksCfg.PlayIntroAfterLogin ~= false) or (ksCfg.PlayIntroAfterLogin == true))
	local shouldPlayIntro = (Config.Intro ~= false and Config.IntroEnabled ~= false) or playAfterKey
	if shouldPlayIntro then
		pcall(function()
			Intro.Play(Config, WindUI.ScreenGui.KeySystem or WindUI.ScreenGui, true)
		end)
	end

	local Window = CreateWindow(Config)

	WindUI.Transparent = Window.Transparent
	WindUI.Window = Window

	if Window.Acrylic then
		Acrylic.init()
	end

	return Window
end

return WindUI
