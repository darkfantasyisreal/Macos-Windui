-- /* src/components/Window/Init.lua */

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))
local RunService = cloneref(game:GetService("RunService"))
local Players = cloneref(game:GetService("Players"))
local GuiService = cloneref(game:GetService("GuiService"))

local CurrentCamera = workspace.CurrentCamera

local Acrylic = require("../../utils/Acrylic/Init")

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

--local UIComponents = require("../Components/UI.lua")
local CreateLabel = require("../ui/Label").New
local CreateButton = require("../ui/Button").New
local CreateScrollSlider = require("../ui/ScrollSlider").New
local Tag = require("../ui/Tag")
local EdgeHandle = require("../ui/EdgeHandle")
local CursorModule = require("../ui/Cursor")
local ToggleUI = require("../ui/Toggle")

local ConfigManager = require("../../config/Init")
local WorkspaceManager = require("./WorkspaceManager")

local Notified = false

return function(Config)
	local isTouchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local isMacDefault = Config.MacOS ~= false and Config.Style ~= "Default"

	local function normalizeNavBarPosition(pos)
		if type(pos) ~= "string" then
			return "Bottom"
		end
		local l = string.lower((string.gsub(pos, "%s+", "")))
		if l == "top" or l == "up" or l == "tren" then
			return "Top"
		elseif l == "left" or l == "trai" then
			return "Left"
		elseif l == "right" or l == "phai" then
			return "Right"
		end
		return "Bottom"
	end

	local initialIsNewForm = (Config.LayoutMode == "NewForm" or Config.NewForm == true or Config.MacOSNewForm == true)
	local initialNavBarPosition = normalizeNavBarPosition(
		Config.NavBarPosition or (typeof(Config.NavBar) == "table" and (Config.NavBar.Position or Config.NavBar.Edge)) or "Bottom"
	)
	local initialScaleY = 0.5
	if initialIsNewForm then
		if initialNavBarPosition == "Bottom" then
			initialScaleY = 0.475
		elseif initialNavBarPosition == "Top" then
			initialScaleY = 0.525
		end
	end

	local Window = {
		Title = Config.Title or "UI Library",
		Author = Config.Author,
		Desc = Config.Desc or Config.Description or Config.SubTitle,
		Version = Config.Version,
		Icon = Config.Icon,
		IconSize = Config.IconSize or 20,
		IconThemed = Config.IconThemed,
		IconRadius = Config.IconRadius or 5,
		Folder = Config.Folder,
		Resizable = Config.Resizable ~= false,
		Background = Config.Background or Config.BackgroundImage,
		BackgroundImageTransparency = Config.BackgroundImageTransparency or 0,
		ShadowTransparency = Config.ShadowTransparency or 0.56,
		User = Config.User or {},
		Footer = Config.Footer or {},
		Style = Config.Style or (isMacDefault and "MacOS" or "Default"),
		MacOS = isMacDefault,
		Topbar = Config.Topbar,

		Size = Config.Size,

		MinSize = Config.MinSize or Vector2.new(560, 360),
		MaxSize = Config.MaxSize or Vector2.new(960, 680),

		TopBarButtonIconSize = Config.TopBarButtonIconSize,

		ToggleKey = Config.ToggleKey,
		ElementsRadius = Config.ElementsRadius,
		Radius = Config.Radius or (isMacDefault and 14 or 16),
		Transparent = Config.Transparent ~= nil and Config.Transparent or (isMacDefault and true or false),
		HideSearchBar = Config.HideSearchBar ~= false,
		ScrollBarEnabled = Config.ScrollBarEnabled or false,
		SideBarWidth = Config.SideBarWidth or (isMacDefault and 212 or 200),
		SidebarIconWidth = Config.SidebarIconWidth or (isMacDefault and 76 or 58),
		SidebarMode = (
			Config.SidebarMode == "IconOnly"
			or Config.SidebarIconOnly == true
			or (Config.SidebarMode == nil and isTouchOnly)
		) and "IconOnly" or "Full",
		LayoutMode = initialIsNewForm and "NewForm" or "Classic",
		NewFormScaleFactor = Config.NewFormScaleFactor or 0.85,
		NavBarConfig = Config.NavBar,
		NavBarPosition = initialNavBarPosition,
		NavBar = nil,
		NewFormHandle = nil,
		WelcomeConfig = Config.Welcome,
		WelcomeTab = nil,
		_WelcomeTopbarHidden = false,
		_BaseUIScale = 1,
		SidebarCollapsed = false,
		Sections = {},
		SidebarDividers = {},
		_Tags = {},
		_LayoutListeners = {},
		Acrylic = Config.Acrylic or false,
		NewElements = Config.NewElements ~= nil and Config.NewElements or (isMacDefault and true or false),
		IgnoreAlerts = Config.IgnoreAlerts or false,
		HidePanelBackground = Config.HidePanelBackground ~= nil and Config.HidePanelBackground or isMacDefault,
		AutoScale = Config.AutoScale ~= false,
		OpenButton = Config.OpenButton,
		KeybindMenuConfig = Config.KeybindMenu,
		DragFrameSize = 140,

		Position = UDim2.new(0.5, 0, initialScaleY, 0),
		UICorner = 14,
		UIPadding = 14,
		UIElements = {},
		CanDropdown = true,
		Closed = false,
		LibraryHidden = false,
		Parent = Config.Parent,
		Destroyed = false,
		IsFullscreen = false,
		CanResize = Config.Resizable ~= false,
		IsOpenButtonEnabled = true,
		OpenButtonOnlyMobile = Config.OpenButtonOnlyMobile ~= nil and Config.OpenButtonOnlyMobile or (not isMacDefault),

		CurrentConfig = nil,
		ConfigManager = nil,
		AcrylicPaint = nil,
		CurrentTab = nil,
		TabModule = nil,
		KeybindMenu = nil,

		OnOpenCallback = nil,
		OnCloseCallback = nil,
		OnDestroyCallback = nil,

		IsPC = false,

		Gap = 4,

		TopBarButtons = {},
		ToolbarButtons = {},
		AllElements = {},
		Keybinds = {},

		ElementConfig = {},

		PendingFlags = {},

		IsToggleDragging = false,
	}

	if typeof(Window.Topbar) ~= "table" or next(Window.Topbar) == nil then
		Window.Topbar = {
			Height = Window.MacOS and 46 or 52,
			ButtonsType = Window.MacOS and "Mac" or "Default",
		}
	else
		Window.Topbar.Height = Window.Topbar.Height or (Window.MacOS and 46 or 52)
		Window.Topbar.ButtonsType = Window.Topbar.ButtonsType or (Window.MacOS and "Mac" or "Default")
	end

	Window.IsMacOS = Window.MacOS or Window.Topbar.ButtonsType == "Mac"

	local function resolveMacIcon(sfName, lucideFallback)
		if Window.IsMacOS and Creator.Icon(sfName) then
			return sfName
		end
		return lucideFallback
	end

	Window.UICorner = Window.Radius

	Window.TopBarButtonIconSize = Window.TopBarButtonIconSize or (Window.Topbar.ButtonsType == "Mac" and 8 or 16)

	Window.ElementConfig = {
		UIPadding = (Window.NewElements and 11 or 13),
		UICorner = Window.ElementsRadius or (Window.NewElements and (Window.IsMacOS and 11 or 23) or 14),
	}

	local WindowSize = Window.Size or UDim2.new(0, 640, 0, 470)
	Window.Size = UDim2.new(
		WindowSize.X.Scale,
		math.clamp(WindowSize.X.Offset, Window.MinSize.X, Window.MaxSize.X),
		WindowSize.Y.Scale,
		math.clamp(WindowSize.Y.Offset, Window.MinSize.Y, Window.MaxSize.Y)
	)

	if not RunService:IsStudio() and Window.Folder and writefile and isfolder and makefolder then
		local winFolder = Window.Folder
		task.spawn(function()
			pcall(function()
				local env = (typeof(getgenv) == "function" and getgenv()) or shared or _G
				local dirCache = env and env.__WindUI_CreatedDirs
				if env and typeof(dirCache) ~= "table" then
					dirCache = {}
					env.__WindUI_CreatedDirs = dirCache
				end
				local dirs = {
					"WindUI/" .. winFolder,
					"WindUI/" .. winFolder .. "/assets",
					winFolder,
					winFolder .. "/assets",
				}
				for _, d in ipairs(dirs) do
					if not (dirCache and dirCache[d]) then
						if not isfolder(d) then
							makefolder(d)
						end
						if dirCache then
							dirCache[d] = true
						end
					end
				end
			end)
		end)
	end

	local UICorner = New("UICorner", {
		CornerRadius = UDim.new(0, Window.UICorner),
	})

	if Window.Folder then
		Window.ConfigManager = ConfigManager:Init(Window)
	end

	if Window.Acrylic then
		local AcrylicPaint, _BlurModule = Acrylic.AcrylicPaint({ UseAcrylic = Window.Acrylic })

		Window.AcrylicPaint = AcrylicPaint
	end

	local ResizeHandle = New("Frame", {
		Size = UDim2.new(0, 32, 0, 32),
		Position = UDim2.new(1, 0, 1, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 99,
		Active = true,
	}, {
		New("ImageLabel", {
			Size = UDim2.new(0, 48 * 2, 0, 48 * 2),
			BackgroundTransparency = 1,
			Image = "rbxassetid://120997033468887",
			Position = UDim2.new(0.5, -16, 0.5, -16),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ImageTransparency = 1, -- .8; .35
		}),
	})
	local FullScreenIconData = Creator.Icon("expand")
	local FullScreenIcon = Creator.NewRoundFrame(Window.UICorner, "Squircle", {
		Size = UDim2.new(1, 0, 1, 0),
		ImageTransparency = 1, -- .65
		ImageColor3 = Color3.new(0, 0, 0),
		ZIndex = 98,
		Active = false, -- true
	}, {
		New("ImageLabel", {
			Size = UDim2.new(0, 70, 0, 70),
			Image = FullScreenIconData and FullScreenIconData[1],
			ImageRectOffset = FullScreenIconData and FullScreenIconData[2] and FullScreenIconData[2].ImageRectPosition,
			ImageRectSize = FullScreenIconData and FullScreenIconData[2] and FullScreenIconData[2].ImageRectSize,
			BackgroundTransparency = 1,
			Position = UDim2.new(0.5, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ImageTransparency = 1,
		}),
	})

	local FullScreenBlur = Creator.NewRoundFrame(Window.UICorner, "Squircle", {
		Size = UDim2.new(1, 0, 1, 0),
		ImageTransparency = 1, -- .65
		ImageColor3 = Color3.new(0, 0, 0),
		ZIndex = 999,
		Active = false, -- true
	})

	local searchFieldOffset = not Window.HideSearchBar and (Window.IsMacOS and -40 or -45) or 0

	Window.UIElements.SideBar = New("ScrollingFrame", {
		Size = UDim2.new(
			1,
			Window.ScrollBarEnabled and -3 - (Window.UIPadding / 2) or 0,
			1,
			searchFieldOffset
		),
		Position = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		ScrollBarThickness = 0,
		ElasticBehavior = "Never",
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = "Y",
		ScrollingDirection = "Y",
		ClipsDescendants = true,
		VerticalScrollBarPosition = "Left",
	}, {
		New("Frame", {
			BackgroundTransparency = 1,
			AutomaticSize = "Y",
			Size = UDim2.new(1, 0, 0, 0),
			Name = "Frame",
		}, {
			New("UIPadding", {
				PaddingTop = UDim.new(0, Window.IsMacOS and 4 or 0),
				PaddingLeft = UDim.new(
					0,
					Window.SidebarMode == "IconOnly" and 0 or (Window.IsMacOS and 8 or (Window.UIPadding / 2))
				),
				PaddingRight = UDim.new(
					0,
					Window.SidebarMode == "IconOnly" and 0 or (Window.IsMacOS and 8 or (Window.UIPadding / 2))
				),
				PaddingBottom = UDim.new(0, Window.UIPadding / 2),
			}),
			New("UIListLayout", {
				SortOrder = "LayoutOrder",
				Padding = UDim.new(0, Window.IsMacOS and 3 or Window.Gap),
			}),
		}),
		New("UIPadding", {
			PaddingBottom = UDim.new(0, Window.UIPadding / 2),
		}),
	})

	local initialSidebarW = (Window.LayoutMode == "NewForm" or Window.SidebarCollapsed) and 0
		or (Window.SidebarMode == "IconOnly" and Window.SidebarIconWidth or Window.SideBarWidth)

	Window.UIElements.SideBarContainer = New("Frame", {
		Size = UDim2.new(
			0,
			initialSidebarW,
			1,
			Window.User.Enabled and -Window.Topbar.Height - 42 - (Window.UIPadding * 2) or -Window.Topbar.Height
		),
		Position = UDim2.new(0, 0, 0, Window.Topbar.Height),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = initialSidebarW > 0,
		ZIndex = 4,
	}, {
		New("Frame", {
			Name = "Content",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, not Window.HideSearchBar and -44 - Window.UIPadding or -Window.UIPadding / 2),
			Position = UDim2.new(0, 0, 1, -Window.UIPadding / 2),
			AnchorPoint = Vector2.new(0, 1),
		}),
		Window.UIElements.SideBar,
	})

	if Window.ScrollBarEnabled then
		CreateScrollSlider(
			Window.UIElements.SideBar,
			Window.UIElements.SideBarContainer.Content,
			Window,
			3,
			Config.WindUI
		)
	end

	Window.UIElements.MainBar = New("Frame", {
		Size = UDim2.new(1, -initialSidebarW, 1, Window.LayoutMode == "NewForm" and 0 or -Window.Topbar.Height),
		Position = UDim2.new(1, 0, 1, 0),
		AnchorPoint = Vector2.new(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 3,
	}, {
		Creator.NewRoundFrame(Window.UICorner - (Window.UIPadding / 2), "Squircle", {
			Size = UDim2.new(1, 0, 1, 0),
			ThemeTag = {
				ImageColor3 = "PanelBackground",
				ImageTransparency = "PanelBackgroundTransparency",
			},
			ZIndex = 3,
			Name = "Background",
			Visible = not Window.HidePanelBackground,
		}),
		New("UIPadding", {
			PaddingLeft = UDim.new(0, Window.IsMacOS and 6 or (Window.UIPadding / 2)),
			PaddingRight = UDim.new(0, Window.IsMacOS and 6 or (Window.UIPadding / 2)),
			PaddingBottom = UDim.new(0, Window.IsMacOS and 6 or (Window.UIPadding / 2)),
		}),
	})

	local Blur = New("ImageLabel", { -- Shadow
		Image = "rbxassetid://8992230677",
		ThemeTag = {
			ImageColor3 = "WindowShadow",
		},
		ImageTransparency = 1,
		Size = UDim2.new(1, 110, 1, 110),
		Position = UDim2.new(0, -55, 0, -50),
		ScaleType = "Slice",
		SliceCenter = Rect.new(99, 99, 99, 99),
		BackgroundTransparency = 1,
		ZIndex = -999999999999999,
		Name = "Blur",
	})

	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		Window.IsPC = false
	elseif UserInputService.KeyboardEnabled then
		Window.IsPC = true
	else
		Window.IsPC = nil
	end

	local UserIcon
	if Window.User then
		local function loadUserThumbAsync(targetImageLabel)
			task.spawn(function()
				local ok, imageId = pcall(function()
					local uid = (Window.User.Anonymous or not Players.LocalPlayer) and 1 or Players.LocalPlayer.UserId
					local img, _ = Players:GetUserThumbnailAsync(
						uid,
						Enum.ThumbnailType.HeadShot,
						Enum.ThumbnailSize.Size420x420
					)
					return img
				end)
				if ok and imageId and targetImageLabel and targetImageLabel.Parent then
					targetImageLabel.Image = imageId
				end
			end)
		end

		local localDisplayName = (Players.LocalPlayer and Players.LocalPlayer.DisplayName) or "User"
		local localUserName = (Players.LocalPlayer and Players.LocalPlayer.Name) or "user"

		local avatarImage = New("ImageLabel", {
			Image = "",
			Size = UDim2.new(0, 34, 0, 34),
			ThemeTag = {
				BackgroundColor3 = "Text",
			},
			BackgroundTransparency = 0.9,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(1, 0),
			}),
		})

		loadUserThumbAsync(avatarImage)

		UserIcon = New("TextButton", {
			Size = UDim2.new(
				0,
				math.max(80, Window.SideBarWidth - 16),
				0,
				48
			),
			Position = UDim2.new(0, 8, 1, -8),
			AnchorPoint = Vector2.new(0, 1),
			BackgroundTransparency = 1,
			Visible = Window.User.Enabled or false,
			ZIndex = 6,
		}, {
			Creator.NewRoundFrame(10, "SquircleOutline", {
				Size = UDim2.new(1, 0, 1, 0),
				ThemeTag = {
					ImageColor3 = "Text",
				},
				ImageTransparency = 1,
				Name = "Outline",
			}, {
				New("UIGradient", {
					Rotation = 78,
					Color = ColorSequence.new({
						ColorSequenceKeypoint.new(0.0, Color3.fromRGB(255, 255, 255)),
						ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
						ColorSequenceKeypoint.new(1.0, Color3.fromRGB(255, 255, 255)),
					}),
					Transparency = NumberSequence.new({
						NumberSequenceKeypoint.new(0.0, 0.1),
						NumberSequenceKeypoint.new(0.5, 1),
						NumberSequenceKeypoint.new(1.0, 0.1),
					}),
				}),
			}),
			Creator.NewRoundFrame(10, "Squircle", {
				Size = UDim2.new(1, 0, 1, 0),
				ThemeTag = {
					ImageColor3 = "Text",
				},
				ImageTransparency = 1,
				Name = "UserIcon",
			}, {
				avatarImage,
				New("Frame", {
					Size = UDim2.new(1, -46, 1, 0),
					BackgroundTransparency = 1,
				}, {
					New("TextLabel", {
						Text = Window.User.Anonymous and "Anonymous" or localDisplayName,
						TextSize = 14,
						ThemeTag = {
							TextColor3 = "Text",
						},
						FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
						AutomaticSize = "Y",
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 0, 0),
						TextTruncate = "AtEnd",
						TextXAlignment = "Left",
						Name = "DisplayName",
					}),
					New("TextLabel", {
						Text = Window.User.Anonymous and "anonymous" or ("@" .. localUserName),
						TextSize = 12,
						TextTransparency = 0.45,
						ThemeTag = {
							TextColor3 = "Text",
						},
						FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
						AutomaticSize = "Y",
						BackgroundTransparency = 1,
						Size = UDim2.new(1, 0, 0, 0),
						TextTruncate = "AtEnd",
						TextXAlignment = "Left",
						Name = "UserName",
					}),
					New("UIListLayout", {
						Padding = UDim.new(0, 1),
						VerticalAlignment = "Center",
						HorizontalAlignment = "Left",
					}),
				}),
				New("UIListLayout", {
					Padding = UDim.new(0, 10),
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
				}),
				New("UIPadding", {
					PaddingLeft = UDim.new(0, 8),
					PaddingRight = UDim.new(0, 8),
				}),
			}),
		})

		local function getCurrentSidebarWidth()
			if Window.SidebarCollapsed or Window.LayoutMode == "NewForm" then
				return 0
			end
			return Window.SidebarMode == "IconOnly" and Window.SidebarIconWidth or Window.SideBarWidth
		end

		local function syncUserSidebarState(animate)
			local isCollapsed = Window.SidebarCollapsed or Window.LayoutMode == "NewForm"
			UserIcon.Visible = Window.User.Enabled and (not isCollapsed)
			if Window._ApplySidebarLayout then
				Window._ApplySidebarLayout(animate ~= false)
				return
			end
			local targetW = getCurrentSidebarWidth()
			local targetH = Window.User.Enabled and (-Window.Topbar.Height - 58) or -Window.Topbar.Height
			Window.UIElements.SideBarContainer.Size = UDim2.new(0, targetW, 1, targetH)
			Window.UIElements.SideBarContainer.Visible = not isCollapsed
		end

		function Window.User:Enable()
			Window.User.Enabled = true
			syncUserSidebarState(true)
		end
		function Window.User:Disable()
			Window.User.Enabled = false
			syncUserSidebarState(true)
		end
		function Window.User:SetAnonymous(v)
			if v ~= false then
				v = true
			end
			Window.User.Anonymous = v
			loadUserThumbAsync(avatarImage)
			UserIcon.UserIcon.Frame.DisplayName.Text = v and "Anonymous" or localDisplayName
			UserIcon.UserIcon.Frame.UserName.Text = v and "anonymous" or ("@" .. localUserName)
		end

		syncUserSidebarState(false)

		if Window.User.Callback then
			Creator.AddSignal(UserIcon.MouseButton1Click, function()
				Creator.SafeCallback(Window.User.Callback)
			end)
			Creator.AddSignal(UserIcon.MouseEnter, function()
				Tween(UserIcon.UserIcon, 0.08, { ImageTransparency = 0.93 }):Play()
				Tween(UserIcon.Outline, 0.08, { ImageTransparency = 0.85 }):Play()
			end)
			Creator.AddSignal(UserIcon.MouseLeave, function()
				Tween(UserIcon.UserIcon, 0.08, { ImageTransparency = 1 }):Play()
				Tween(UserIcon.Outline, 0.08, { ImageTransparency = 1 }):Play()
			end)
		end
	end

	local Outline1
	local Outline2
	local MacSidebarBackdrop
	local MacSidebarFill
	local MacTopbarBackdrop
	local MacTopbarFill
	local MacWindowBorder
	local cornerOvershoot = math.max((Window.UICorner or 14) * 2, 28)

	if Window.IsMacOS then
		-- Horizontal hairline divider under the content toolbar (or full width when sidebar collapsed)
		Outline1 = New("Frame", {
			Name = "MacTopbarDivider",
			Size = UDim2.new(1, -initialSidebarW, 0, 1),
			Position = UDim2.new(0, initialSidebarW, 1, 0),
			AnchorPoint = Vector2.new(0, 1),
			BorderSizePixel = 0,
			ZIndex = 99,
			ThemeTag = {
				BackgroundColor3 = "WindowDivider",
				BackgroundTransparency = "WindowDividerTransparency",
			},
		})
		-- Full-height vertical split-view hairline divider separating Sidebar and Content Pane
		Outline2 = New("Frame", {
			Name = "MacSidebarDivider",
			Size = UDim2.new(0, 1, 1, 0),
			Position = UDim2.new(0, initialSidebarW, 0, 0),
			BorderSizePixel = 0,
			Visible = initialSidebarW > 0,
			ZIndex = 98,
			ThemeTag = {
				BackgroundColor3 = "WindowDivider",
				BackgroundTransparency = "WindowDividerTransparency",
			},
		})
		-- Full-height macOS Sequoia vibrant sidebar background with individual TL+BL Squircle corners (right corners clipped straight)
		MacSidebarFill = Creator.NewRoundFrame(Window.UICorner, "Squircle", {
			Name = "Fill",
			Size = UDim2.new(1, cornerOvershoot, 1, 0),
			Position = UDim2.new(0, 0, 0, 0),
			ThemeTag = {
				ImageColor3 = "SidebarBackground",
				ImageTransparency = "SidebarBackgroundTransparency",
			},
		}, {
			New("UIGradient", {
				Rotation = 90,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 240, 246)),
				}),
			}),
		})
		MacSidebarBackdrop = New("Frame", {
			Name = "MacSidebarBackdrop",
			Size = UDim2.new(0, initialSidebarW, 1, 0),
			Position = UDim2.new(0, 0, 0, 0),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			BorderSizePixel = 0,
			Visible = initialSidebarW > 0,
			ZIndex = 1,
		}, {
			MacSidebarFill,
		})
		-- Unified macOS toolbar sheen with individual TR corner (or TL+TR when sidebar is collapsed) and flat bottom corners
		local initLeftExtra = (initialSidebarW == 0) and 0 or cornerOvershoot
		MacTopbarFill = Creator.NewRoundFrame(Window.UICorner, "Squircle-TL-TR", {
			Name = "Fill",
			Size = UDim2.new(1, initLeftExtra, 1, 0),
			Position = UDim2.new(0, -initLeftExtra, 0, 0),
			ThemeTag = {
				ImageColor3 = "TopbarBackground",
				ImageTransparency = "TopbarBackgroundTransparency",
			},
		})
		MacTopbarBackdrop = New("Frame", {
			Name = "MacTopbarBackdrop",
			Size = UDim2.new(1, -initialSidebarW, 0, Window.Topbar.Height),
			Position = UDim2.new(0, initialSidebarW, 0, 0),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, {
			MacTopbarFill,
		})
		MacWindowBorder = Creator.NewRoundFrame(Window.UICorner, "Squircle-Outline", {
			Name = "MacWindowBorder",
			Size = UDim2.new(1, 0, 1, 0),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ImageTransparency = 1,
			Active = false,
			ZIndex = 120,
			ThemeTag = {
				ImageColor3 = "WindowBorder",
			},
		}, {
			New("UIGradient", {
				Rotation = 90,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(0.28, 0.42),
					NumberSequenceKeypoint.new(1, 0.68),
				}),
			}),
		})
	end

	local IsVideoBG = false
	local BGImage = nil

	local BGVideo = typeof(Window.Background) == "string" and string.match(Window.Background, "^video:(.+)") or nil

	local BGHttpImage = typeof(Window.Background) == "string"
			and not BGVideo
			and string.match(Window.Background, "^https?://.+")
		or nil

	local BGRobloxImage = typeof(Window.Background) == "string"
			and not BGVideo
			and string.match(Window.Background, "^rbxassetid://%d+")
		or nil

	local function GetImageExtension(url)
		if not url or typeof(url) ~= "string" then
			return ".png"
		end
		local cleanUrl = url:match("^([^?#]+)") or url
		local ext = cleanUrl:match("%.(%w+)$")
		if ext then
			ext = ext:lower()
			if ext == "jpg" or ext == "jpeg" or ext == "png" or ext == "webp" then
				return "." .. ext
			end
		end
		return ".png"
	end

	--print(GetImageExtension(BGImageUrl))

	local function isValidBgHeader(bytes)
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

	local function loadAsyncBgImageToLabel(imgLabel, srcUrl, targetTransp)
		if not imgLabel or typeof(srcUrl) ~= "string" or srcUrl == "" then
			if imgLabel then
				imgLabel.Image = ""
				imgLabel.ImageTransparency = 1
			end
			return
		end
		if
			string.match(srcUrl, "^rbxassetid://")
			or string.match(srcUrl, "^rbxasset://")
			or string.match(srcUrl, "^rbxthumb://")
		then
			imgLabel.Image = srcUrl
			Tween(imgLabel, 0.32, { ImageTransparency = targetTransp }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			return
		end
		if not string.match(srcUrl, "^https?://.+") then
			imgLabel.Image = srcUrl
			Tween(imgLabel, 0.32, { ImageTransparency = targetTransp }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			return
		end

		task.spawn(function()
			local ok, assetId = pcall(function()
				if typeof(getcustomasset) ~= "function" then
					return nil
				end
				local folderBase = "WindUI/" .. (Window.Folder or "Temp")
				local assetsFolder = folderBase .. "/assets"
				local imagePath = assetsFolder
					.. "/."
					.. Creator.SanitizeFilename(srcUrl)
					.. GetImageExtension(srcUrl)

				if isfolder and makefolder then
					if not isfolder("WindUI") then
						makefolder("WindUI")
					end
					if not isfolder(folderBase) then
						makefolder(folderBase)
					end
					if not isfolder(assetsFolder) then
						makefolder(assetsFolder)
					end
				end

				local needDownload = not (isfile and isfile(imagePath))
				if not needDownload and readfile then
					local readOk, existing = pcall(readfile, imagePath)
					if not readOk or not isValidBgHeader(existing) then
						needDownload = true
					end
				end

				if needDownload and not RunService:IsStudio() and writefile then
					local body = nil
					if Creator.Request then
						local reqOk, req = pcall(Creator.Request, {
							Url = srcUrl,
							Method = "GET",
							Headers = { ["User-Agent"] = "Roblox/WinInet" },
						})
						if reqOk and type(req) == "table" and isValidBgHeader(req.Body) then
							body = req.Body
						end
					end
					if not body and game.HttpGet then
						local getOk, res = pcall(function()
							return game:HttpGet(srcUrl)
						end)
						if getOk and isValidBgHeader(res) then
							body = res
						end
					end
					if body then
						writefile(imagePath, body)
					else
						return nil
					end
				end

				if isfile and isfile(imagePath) then
					return getcustomasset(imagePath)
				end
				return nil
			end)

			if ok and assetId and assetId ~= "" and not Window.Destroyed and imgLabel and imgLabel.Parent then
				imgLabel.Image = assetId
				if not Window.Closed and not Window.LibraryHidden then
					Tween(imgLabel, 0.38, { ImageTransparency = targetTransp }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end
			end
		end)
	end

	if typeof(Window.Background) == "string" and BGVideo then
		IsVideoBG = true

		if string.find(BGVideo, "http") then
			local videoPath = (Window.Folder or "Temp") .. "/assets/." .. Creator.SanitizeFilename(BGVideo) .. ".webm"
			if not isfile(videoPath) then
				local success, result = pcall(function()
					local response = game.HttpGet and game:HttpGet(BGVideo)
						or Creator.Request({
							Url = BGVideo,
							Method = "GET",
							Headers = { ["User-Agent"] = "Roblox/Exploit" },
						}).Body
					writefile(videoPath, response)
				end)
				if not success then
					warn("[ WindUI.Window.Background ] Failed to download video: " .. tostring(result))
				end
			end

			local success, customAsset = pcall(function()
				return getcustomasset(videoPath)
			end)
			if not success then
				warn("[ WindUI.Window.Background ] Failed to load custom asset: " .. tostring(customAsset))
			end
			warn("[ WindUI.Window.Background ] VideoFrame may not work with custom video")
			BGVideo = customAsset
		end

		BGImage = New("VideoFrame", {
			Name = "WindowBackgroundMedia",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			Video = BGVideo,
			Looped = true,
			Volume = 0,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, Window.UICorner),
			}),
		})
		BGImage:Play()
	else
		BGImage = New("ImageLabel", {
			Name = "WindowBackgroundImage",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			Image = BGRobloxImage or "",
			ImageTransparency = 1,
			ScaleType = "Crop",
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, Window.UICorner),
			}),
		})
		if BGHttpImage then
			loadAsyncBgImageToLabel(BGImage, BGHttpImage, Window.BackgroundImageTransparency)
		elseif typeof(Window.Background) == "string" and Window.Background ~= "" and not BGRobloxImage then
			loadAsyncBgImageToLabel(BGImage, Window.Background, Window.BackgroundImageTransparency)
		end
	end

	local BottomDragFrame = Creator.NewRoundFrame(99, "Squircle", {
		ImageTransparency = 0.8,
		ImageColor3 = Color3.new(1, 1, 1),
		Size = UDim2.new(0, 0, 0, 4), -- 200
		Position = UDim2.new(0.5, 0, 1, 4),
		AnchorPoint = Vector2.new(0.5, 0),
	}, {
		New("TextButton", {
			Size = UDim2.new(1, 12, 1, 12),
			BackgroundTransparency = 1,
			Position = UDim2.new(0.5, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Active = true,
			ZIndex = 99,
			Name = "Frame",
		}),
	})

	local function createAuthor(text)
		return New("TextLabel", {
			Text = text,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			BackgroundTransparency = 1,
			TextTransparency = 0.3,
			AutomaticSize = "XY",
			Parent = Window.UIElements.Main and Window.UIElements.Main.Main.Topbar.Left.Title,
			TextXAlignment = "Left",
			TextSize = 11,
			LayoutOrder = 2,
			ThemeTag = {
				TextColor3 = "WindowTopbarAuthor",
			},
			Name = "Author",
		})
	end

	local WindowAuthor
	local WindowIcon

	if Window.Author then
		WindowAuthor = createAuthor(Window.Author)
	end

	local WindowTitle = New("TextLabel", {
		Text = Window.Title,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		BackgroundTransparency = 1,
		AutomaticSize = "XY",
		Name = "Title",
		TextXAlignment = "Left",
		TextSize = Window.IsMacOS and 14 or 16,
		ThemeTag = {
			TextColor3 = "WindowTopbarTitle",
		},
	})

	if Outline1 then
		Outline1.Position = UDim2.new(0, initialSidebarW, 0, Window.Topbar.Height - 1)
		Outline1.AnchorPoint = Vector2.new(0, 0)
	end

	Window.UIElements.Main = New("Frame", {
		Size = UDim2.new(Window.Size.X.Scale, Window.Size.X.Offset, 0, 0),
		Position = Window.Position,
		BackgroundTransparency = 1,
		Parent = Config.Parent,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Active = true,
	}, {
		Config.WindUI.UIScaleObj,
		Window.AcrylicPaint and Window.AcrylicPaint.Frame or nil,
		Blur,
		Creator.NewRoundFrame(Window.UICorner, "Squircle", {
			ImageTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Name = "Background",
			ThemeTag = {
				ImageColor3 = "WindowBackground",
			},
		}, {
			BGImage,
			BottomDragFrame,
			ResizeHandle,
		}),
		UICorner,
		MacWindowBorder,
		FullScreenIcon,
		FullScreenBlur,
		New("Frame", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			Name = "Main",
			ClipsDescendants = Window.IsMacOS,
			Visible = false,
			ZIndex = 97,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, Window.UICorner),
			}),
			MacSidebarBackdrop,
			MacTopbarBackdrop,
			Window.UIElements.SideBarContainer,
			Window.UIElements.MainBar,

			UserIcon,

			Outline1,
			Outline2,
			New("Frame", { -- Topbar
				Size = UDim2.new(1, 0, 0, Window.Topbar.Height),
				BackgroundTransparency = 1,
				Name = "Topbar",
				ZIndex = 10,
			}, {
				New("Frame", { -- Topbar Left Side (Title + Icon)
					AutomaticSize = "X",
					Size = UDim2.new(0, 0, 1, 0),
					BackgroundTransparency = 1,
					Name = "Left",
				}, {
					New("UIListLayout", {
						Padding = UDim.new(0, Window.IsMacOS and 8 or (Window.UIPadding + 4)),
						SortOrder = "LayoutOrder",
						FillDirection = "Horizontal",
						VerticalAlignment = "Center",
					}),
					New("Frame", {
						AutomaticSize = "XY",
						BackgroundTransparency = 1,
						Name = "Title",
						Size = UDim2.new(0, 0, 1, 0),
						LayoutOrder = 2,
					}, {
						New("UIListLayout", {
							Padding = UDim.new(0, 0),
							SortOrder = "LayoutOrder",
							FillDirection = "Vertical",
							VerticalAlignment = "Center",
						}),
						WindowTitle,
						WindowAuthor,
					}),
					New("UIPadding", {
						PaddingLeft = UDim.new(0, 2),
					}),
				}),
				New("CanvasGroup", {
					Size = UDim2.new(0, 0, 1, 0),
					BackgroundTransparency = 1,
					Name = "Center",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 0, 0.5, 0),
					Visible = false,
				}, {
					New("ScrollingFrame", { -- Topbar Center Tags
						Name = "Holder",
						BackgroundTransparency = 1,
						ScrollBarThickness = 0,
						ScrollingDirection = "X",
						AutomaticCanvasSize = "X",
						CanvasSize = UDim2.new(0, 0, 0, 0),
						Size = UDim2.new(1, 0, 1, 0),
					}, {
						New("UIListLayout", {
							FillDirection = "Horizontal",
							VerticalAlignment = "Center",
							HorizontalAlignment = "Left",
							Padding = UDim.new(0, 6),
						}),
					}),
				}),
				New("Frame", { -- Topbar Right Side (or Mac Traffic Lights on Left)
					AutomaticSize = "XY",
					BackgroundTransparency = 1,
					Position = UDim2.new(Window.Topbar.ButtonsType == "Default" and 1 or 0, 0, 0.5, 0),
					AnchorPoint = Vector2.new(Window.Topbar.ButtonsType == "Default" and 1 or 0, 0.5),
					Name = "Right",
				}, {
					New("UIListLayout", {
						Padding = UDim.new(0, Window.Topbar.ButtonsType == "Default" and 9 or 2),
						FillDirection = "Horizontal",
						VerticalAlignment = "Center",
						SortOrder = "LayoutOrder",
					}),
				}),
				Window.Topbar.ButtonsType ~= "Default" and New("Frame", {
					Name = "Actions",
					AutomaticSize = "XY",
					BackgroundTransparency = 1,
					Position = UDim2.new(1, 0, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
				}, {
					New("UIListLayout", {
						Padding = UDim.new(0, 5),
						FillDirection = "Horizontal",
						VerticalAlignment = "Center",
						HorizontalAlignment = "Right",
						SortOrder = "LayoutOrder",
					}),
				}) or nil,
				New("UIPadding", {
					PaddingTop = UDim.new(0, 0),
					PaddingLeft = UDim.new(0, Window.Topbar.ButtonsType == "Default" and Window.UIPadding or 14),
					PaddingRight = UDim.new(0, 10),
					PaddingBottom = UDim.new(0, 0),
				}),
			}),
		}),
	})

	local SidebarToggleBtn = nil

	local function getEffectiveSidebarWidth()
		if Window.SidebarCollapsed or Window.LayoutMode == "NewForm" then
			return 0
		end
		if Window.SidebarMode == "IconOnly" then
			return Window.SidebarIconWidth
		end
		return Window.SideBarWidth
	end

	local hasCenterTags = false

	local function getEffectiveLeftAnchorX()
		local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Config.WindUI.UIScale or 1, 0.1)
		local topbar = Window.UIElements.Main.Main.Topbar
		local RightWidth = topbar.Right.UIListLayout.AbsoluteContentSize.X / scale
		if Window.Topbar.ButtonsType == "Default" then
			return 0
		end
		local toggleVisible = SidebarToggleBtn and SidebarToggleBtn.Visible
		local afterTraffic = RightWidth + (toggleVisible and 42 or 12)
		if Window.IsMacOS and not Window.SidebarCollapsed and Window.LayoutMode ~= "NewForm" then
			return math.max(afterTraffic, getEffectiveSidebarWidth())
		end
		return afterTraffic
	end

	local function updateTopbarCenterLayout(animateLeft)
		local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Config.WindUI.UIScale or 1, 0.1)
		local topbar = Window.UIElements.Main.Main.Topbar
		local RightWidth = topbar.Right.UIListLayout.AbsoluteContentSize.X / scale
		local ActionsFrame = topbar:FindFirstChild("Actions")
		local ActionsWidth = ActionsFrame and (ActionsFrame.AbsoluteSize.X / scale + 8) or 0
		local welcomeHidden = Window._WelcomeTopbarHidden == true
		local topbarHidden = welcomeHidden or Window.LayoutMode == "NewForm"

		local leftOffsetX = getEffectiveLeftAnchorX()
		if Window.Topbar.ButtonsType ~= "Default" then
			local targetLeftPos = UDim2.new(0, leftOffsetX, 0, 0)
			if animateLeft then
				Tween(topbar.Left, 0.28, { Position = targetLeftPos }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			else
				topbar.Left.Position = targetLeftPos
			end
		end

		local topbarW = topbar.AbsoluteSize.X / scale
		local padObj = topbar:FindFirstChildOfClass("UIPadding")
		local padX = padObj and (padObj.PaddingLeft.Offset + padObj.PaddingRight.Offset) or 24
		local rightReserve = (Window.Topbar.ButtonsType == "Default" and (RightWidth + Window.UIPadding) or ActionsWidth)

		topbar.Left.ClipsDescendants = true
		local titleWrap = topbar.Left:FindFirstChild("Title")
		local titleLabel = titleWrap and titleWrap:FindFirstChild("Title")
		if titleLabel and titleLabel:IsA("TextLabel") then
			titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
		end
		local leftConstraint = topbar.Left:FindFirstChildOfClass("UISizeConstraint")
		if not leftConstraint then
			leftConstraint = New("UISizeConstraint", {
				MinSize = Vector2.new(0, 0),
				MaxSize = Vector2.new(math.huge, math.huge),
				Parent = topbar.Left,
			})
		end
		if topbarW > 0 then
			local maxLeftW = math.max(72, math.floor(topbarW - padX - leftOffsetX - rightReserve - (hasCenterTags and 64 or 10)))
			leftConstraint.MaxSize = Vector2.new(maxLeftW, math.huge)
		else
			leftConstraint.MaxSize = Vector2.new(math.huge, math.huge)
		end

		local LeftWidth = math.min(topbar.Left.AbsoluteSize.X / scale, leftConstraint.MaxSize.X)
		local centerStartX = leftOffsetX + LeftWidth + 10

		topbar.Center.Position = UDim2.new(0, centerStartX, 0.5, 0)
		if topbarW > 0 then
			local availW = math.floor(topbarW - padX - centerStartX - rightReserve)
			topbar.Center.Size = UDim2.new(0, math.max(0, availW), 1, 0)
			topbar.Center.Visible = (not topbarHidden) and hasCenterTags and availW >= 28
		else
			topbar.Center.Size = UDim2.new(1, -(centerStartX + rightReserve), 1, 0)
			topbar.Center.Visible = (not topbarHidden) and hasCenterTags
		end
	end

	if Window.IsMacOS and Window.Topbar.SidebarToggle ~= false then
		local panelIcon = Creator.Image(
			"panel-left",
			"SidebarToggle",
			0,
			Window.Folder,
			"WindowToolbarIcon",
			true,
			false,
			"WindowTopbarButtonIcon"
		)
		panelIcon.Size = UDim2.new(0, 15, 0, 15)
		panelIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		panelIcon.Position = UDim2.new(0.5, 0, 0.5, 0)

		local toggleBtnSide = isTouchOnly and 30 or 26
		SidebarToggleBtn = New("TextButton", {
			Name = "SidebarToggle",
			Size = UDim2.new(0, toggleBtnSide, 0, toggleBtnSide),
			Position = UDim2.new(0, isTouchOnly and 82 or 68, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			ZIndex = 15,
			ThemeTag = {
				BackgroundColor3 = "Text",
			},
			Parent = Window.UIElements.Main.Main.Topbar,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, 7),
			}),
			panelIcon,
			New("UIScale", { Scale = 1 }),
		})

		Creator.AddSignal(SidebarToggleBtn.MouseEnter, function()
			Tween(SidebarToggleBtn, 0.14, { BackgroundTransparency = 0.9 }):Play()
		end)
		Creator.AddSignal(SidebarToggleBtn.MouseLeave, function()
			Tween(SidebarToggleBtn, 0.14, { BackgroundTransparency = 1 }):Play()
		end)
		Creator.AddSignal(SidebarToggleBtn.MouseButton1Down, function()
			Tween(SidebarToggleBtn.UIScale, 0.1, { Scale = 0.9 }):Play()
		end)
		Creator.AddSignal(SidebarToggleBtn.InputEnded, function()
			Tween(SidebarToggleBtn.UIScale, 0.14, { Scale = 1 }):Play()
		end)
		Creator.AddSignal(SidebarToggleBtn.MouseButton1Click, function()
			if Window.Topbar.SidebarToggleAction == "Collapse" then
				Window:ToggleSidebar()
			else
				Window:ToggleSidebarMode()
			end
		end)
		Creator.AddSignal(SidebarToggleBtn.MouseButton2Click, function()
			Window:ToggleSidebar()
		end)
	end

	-- Sleek Curved Left-Edge Pull-Out Handle when Sidebar is collapsed (EditableImage/Retina S-curve + draggable + bottom-left corner morph)
	local SidebarEdgeHandle = EdgeHandle.New({
		Name = "MacSidebarEdgeTab",
		Edge = "Left",
		Protrusion = 20,
		IconSize = 12,
		YOffset = math.floor(Window.Topbar.Height * 0.5),
		MinSlideOffset = Window.Topbar.Height,
		AllowStartCorner = false,
		AllowEndCorner = true,
		Draggable = true,
		Folder = Window.Folder,
		ZIndex = 20,
		Parent = Window.UIElements.Main.Main,
		OnTrigger = function()
			Window:SetSidebarCollapsed(false)
		end,
	})
	Window.SidebarEdgeHandle = SidebarEdgeHandle

	local defaultMainPad = Window.IsMacOS and 6 or (Window.UIPadding / 2)
	local activeLayoutTweens = {}
	local sidebarLayoutToken = 0

	-- Frameless top drag strip (active only in NewForm when Topbar is removed)
	local NewFormDragBar = New("Frame", {
		Name = "NewFormDragBar",
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		Visible = Window.LayoutMode == "NewForm",
		ZIndex = 12,
		Active = Window.LayoutMode == "NewForm",
		Parent = Window.UIElements.Main.Main,
	})

	-- NewForm Top-Center 3 Grey Dots (• • •) Pull-Down macOS Window Controls (Destroy / Hide / Fullscreen)
	local NewFormHandleRoot = New("Frame", {
		Name = "NewFormWindowHandle",
		Size = UDim2.new(1, 0, 0, 56),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		Visible = Window.LayoutMode == "NewForm",
		ZIndex = 120,
		Parent = Window.UIElements.Main.Main,
	})

	local function isLightThemeNow()
		if Creator.IsThemeDark then
			return not Creator.IsThemeDark(Creator.Theme)
		end
		return string.find(string.lower(tostring(Creator.Theme or "")), "light", 1, true) ~= nil
	end

	local nfDots = {}
	local function makeGreyDot(order)
		local dot = New("Frame", {
			Name = "Dot" .. tostring(order),
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = Color3.fromHex("#A8A8AE"),
			BackgroundTransparency = 0.24,
			BorderSizePixel = 0,
			LayoutOrder = order,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
		table.insert(nfDots, dot)
		return dot
	end

	local DotsPillStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 1,
	})

	local DotsPill = New("Frame", {
		Name = "DotsPill",
		Size = UDim2.fromOffset(38, 14),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		DotsPillStroke,
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 4),
		}),
		makeGreyDot(1),
		makeGreyDot(2),
		makeGreyDot(3),
	})

	local DotsHitArea = New("TextButton", {
		Name = "DotsHitArea",
		Size = UDim2.fromOffset(72, 22),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 2),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		ZIndex = 122,
		Parent = NewFormHandleRoot,
	}, {
		DotsPill,
	})

	local TRAY_W = 92
	local TRAY_H = 28

	local TrayShadow = New("ImageLabel", {
		Name = "NewFormControlTrayShadow",
		Size = UDim2.fromOffset(TRAY_W + 20, TRAY_H + 18),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -2),
		BackgroundTransparency = 1,
		Image = "rbxassetid://8992230677",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(99, 99, 99, 99),
		Visible = false,
		ZIndex = 123,
		Parent = NewFormHandleRoot,
	})

	local TrayStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color3.new(1, 1, 1),
		Transparency = 0.78,
	})

	local TrayScale = New("UIScale", { Scale = 0.92 })

	local function resolveHandleIcon(sfName, fallback)
		if Creator.Icon(sfName) then
			return sfName
		end
		return fallback
	end

	local function getIconLabel(iconObj)
		if not iconObj then
			return nil
		end
		if iconObj:IsA("ImageLabel") then
			return iconObj
		end
		return iconObj:FindFirstChildOfClass("ImageLabel")
	end

	local trayIconImgs = {}
	local function makeTrayIconBtn(name, iconName, iconPx, order, onClick)
		local btnScale = New("UIScale", { Scale = 1 })
		local iconObj = Creator.Image(
			iconName,
			"NewForm_" .. name,
			0,
			Window.Folder,
			"NewFormHandle",
			true,
			false,
			"Icon"
		)
		iconObj.Size = UDim2.fromOffset(iconPx, iconPx)
		iconObj.AnchorPoint = Vector2.new(0.5, 0.5)
		iconObj.Position = UDim2.new(0.5, 0, 0.5, 0)
		local iconImg = getIconLabel(iconObj)
		if iconImg then
			iconImg.ImageColor3 = Color3.fromHex("#EBEBF0")
			iconImg.ImageTransparency = 0.08
			table.insert(trayIconImgs, { Name = name, Img = iconImg })
		end

		local isDestroy = name == "DestroyBtn"
		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(26, 20),
			BackgroundColor3 = isDestroy and Color3.fromHex("#FF453A") or Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Active = true,
			LayoutOrder = order,
		}, {
			btnScale,
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			iconObj,
		})

		Creator.AddSignal(btn.MouseEnter, function()
			local light = isLightThemeNow()
			if not isDestroy then
				btn.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
			elseif iconImg then
				Tween(iconImg, 0.12, { ImageColor3 = Color3.fromHex("#FF453A"), ImageTransparency = 0 }):Play()
			end
			Tween(btn, 0.12, { BackgroundTransparency = isDestroy and 0.84 or 0.88 }):Play()
		end)
		Creator.AddSignal(btn.MouseLeave, function()
			local light = isLightThemeNow()
			if iconImg then
				Tween(iconImg, 0.12, {
					ImageColor3 = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#EBEBF0"),
					ImageTransparency = light and 0.10 or 0.08,
				}):Play()
			end
			Tween(btn, 0.12, { BackgroundTransparency = 1 }):Play()
			Tween(btnScale, 0.12, { Scale = 1 }):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Down, function()
			Tween(btnScale, 0.08, { Scale = 0.88 }):Play()
		end)
		Creator.AddSignal(btn.InputEnded, function()
			Tween(btnScale, 0.12, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Click, function()
			if onClick then
				onClick()
			end
		end)

		return btn, iconImg
	end

	local nfTrayExpanded = false
	local nfTrayToken = 0
	local collapseNewFormTray
	local expandNewFormTray

	local hideIconName = resolveHandleIcon("sfsymbols:eyeSlash", "eye-off")
	local destroyIconName = resolveHandleIcon("sfsymbols:xmark", "x")
	local fsExpandIconName = resolveHandleIcon("sfsymbols:arrowUpLeftAndArrowDownRight", "maximize-2")
	local fsCollapseIconName = resolveHandleIcon("sfsymbols:arrowDownRightAndArrowUpLeft", "minimize-2")

	local HideTrayBtn = makeTrayIconBtn("HideBtn", hideIconName, 13, 1, function()
		collapseNewFormTray(true)
		if Window.LayoutMode == "NewForm" and Window.NavBar and Window.NavBar.Enabled and Window.SetLibraryHidden then
			Window:SetLibraryHidden(true)
		elseif Window.Close then
			Window:Close()
		end
	end)

	local DestroyTrayBtn = makeTrayIconBtn("DestroyBtn", destroyIconName, 12, 2, function()
		collapseNewFormTray(true)
		if Window._RequestDestroy then
			Window:_RequestDestroy()
		else
			Window:Destroy()
		end
	end)

	local FullscreenTrayBtn, FullscreenTrayIconImg = makeTrayIconBtn("FullscreenBtn", fsExpandIconName, 12, 3, function()
		collapseNewFormTray(true)
		if Window.ToggleFullscreen then
			Window:ToggleFullscreen()
		end
	end)

	local function syncFullscreenTrayIcon()
		if not FullscreenTrayIconImg then
			return
		end
		local targetIcon = Creator.Icon(Window.IsFullscreen and fsCollapseIconName or fsExpandIconName)
		if targetIcon and targetIcon[1] then
			FullscreenTrayIconImg.Image = targetIcon[1]
			if targetIcon[2] then
				FullscreenTrayIconImg.ImageRectSize = targetIcon[2].ImageRectSize
				FullscreenTrayIconImg.ImageRectOffset = targetIcon[2].ImageRectPosition
			end
		end
	end

	local ControlTray = New("CanvasGroup", {
		Name = "NewFormControlTray",
		Size = UDim2.fromOffset(TRAY_W, TRAY_H),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -4),
		BackgroundColor3 = Color3.fromHex("#18191D"),
		BackgroundTransparency = 0.08,
		GroupTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
		ZIndex = 125,
		Parent = NewFormHandleRoot,
	}, {
		TrayScale,
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		TrayStroke,
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 4),
			PaddingRight = UDim.new(0, 4),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Center",
			SortOrder = "LayoutOrder",
			Padding = UDim.new(0, 3),
		}),
		HideTrayBtn,
		DestroyTrayBtn,
		FullscreenTrayBtn,
	})

	local function applyNewFormHandleTheme()
		if Window.Destroyed then
			return
		end
		local light = isLightThemeNow()
		local dotCol = light and Color3.fromHex("#7A7A80") or Color3.fromHex("#A8A8AE")
		for _, d in ipairs(nfDots) do
			d.BackgroundColor3 = dotCol
		end
		DotsPill.BackgroundColor3 = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		DotsPillStroke.Color = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		ControlTray.BackgroundColor3 = light and Color3.fromHex("#FFFFFF") or Color3.fromHex("#18191D")
		ControlTray.BackgroundTransparency = light and 0.06 or 0.08
		TrayStroke.Color = light and Color3.new(0, 0, 0) or Color3.new(1, 1, 1)
		TrayStroke.Transparency = light and 0.86 or 0.78
		local icoCol = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#EBEBF0")
		local icoT = light and 0.10 or 0.08
		for _, entry in ipairs(trayIconImgs) do
			if entry.Img and entry.Img.Parent then
				entry.Img.ImageColor3 = icoCol
				entry.Img.ImageTransparency = icoT
			end
		end
	end
	applyNewFormHandleTheme()
	if Creator.OnThemeChange then
		Creator:OnThemeChange(applyNewFormHandleTheme)
	end

	expandNewFormTray = function(animate)
		if Window.Destroyed or Window.LayoutMode ~= "NewForm" then
			return
		end
		nfTrayToken = nfTrayToken + 1
		nfTrayExpanded = true
		syncFullscreenTrayIcon()

		DotsHitArea.Visible = false
		DotsHitArea.Position = UDim2.new(0.5, 0, 0, 2)
		DotsPill.BackgroundTransparency = 1
		DotsPillStroke.Transparency = 1

		ControlTray.Visible = true
		TrayShadow.Visible = true
		local shadowTargetT = isLightThemeNow() and 0.84 or 0.72

		if animate == false then
			ControlTray.Position = UDim2.new(0.5, 0, 0, 5)
			ControlTray.GroupTransparency = 0
			TrayScale.Scale = 1
			TrayShadow.Position = UDim2.new(0.5, 0, 0, -2)
			TrayShadow.ImageTransparency = shadowTargetT
		else
			ControlTray.Position = UDim2.new(0.5, 0, 0, -4)
			ControlTray.GroupTransparency = 1
			TrayScale.Scale = 0.90
			TrayShadow.Position = UDim2.new(0.5, 0, 0, -10)
			TrayShadow.ImageTransparency = 1

			Tween(ControlTray, 0.22, {
				Position = UDim2.new(0.5, 0, 0, 5),
				GroupTransparency = 0,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(TrayScale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
			Tween(TrayShadow, 0.22, {
				Position = UDim2.new(0.5, 0, 0, -2),
				ImageTransparency = shadowTargetT,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end

	collapseNewFormTray = function(animate)
		if Window.Destroyed then
			return
		end
		nfTrayToken = nfTrayToken + 1
		local myTok = nfTrayToken
		nfTrayExpanded = false

		DotsHitArea.Visible = true
		DotsHitArea.Position = UDim2.new(0.5, 0, 0, 2)
		DotsPill.BackgroundTransparency = 1
		DotsPillStroke.Transparency = 1
		for _, d in ipairs(nfDots) do
			d.BackgroundTransparency = 0.24
		end

		if animate == false or not ControlTray.Visible then
			ControlTray.Visible = false
			ControlTray.GroupTransparency = 1
			TrayScale.Scale = 0.92
			TrayShadow.Visible = false
			TrayShadow.ImageTransparency = 1
		else
			Tween(ControlTray, 0.16, {
				Position = UDim2.new(0.5, 0, 0, -4),
				GroupTransparency = 1,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
			Tween(TrayScale, 0.16, { Scale = 0.92 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
			Tween(TrayShadow, 0.15, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()

			task.delay(0.17, function()
				if nfTrayToken == myTok and not nfTrayExpanded and not Window.Destroyed then
					ControlTray.Visible = false
					TrayShadow.Visible = false
				end
			end)
		end
	end

	-- Pull-down drag gesture + tap toggle on top-center 3 grey dots
	local nfPulling = false
	local nfPullInput = nil
	local nfPullStartY = 0
	local nfSuppressDotClickUntil = 0

	Creator.AddSignal(DotsHitArea.MouseEnter, function()
		if not nfTrayExpanded then
			Tween(DotsPill, 0.12, { BackgroundTransparency = 0.90 }):Play()
			Tween(DotsPillStroke, 0.12, { Transparency = 0.88 }):Play()
			for _, d in ipairs(nfDots) do
				Tween(d, 0.12, { BackgroundTransparency = 0.06 }):Play()
			end
		end
	end)
	Creator.AddSignal(DotsHitArea.MouseLeave, function()
		if not nfPulling and not nfTrayExpanded then
			Tween(DotsPill, 0.14, { BackgroundTransparency = 1 }):Play()
			Tween(DotsPillStroke, 0.14, { Transparency = 1 }):Play()
			for _, d in ipairs(nfDots) do
				Tween(d, 0.14, { BackgroundTransparency = 0.24 }):Play()
			end
		end
	end)

	Creator.AddSignal(DotsHitArea.InputBegan, function(input)
		if Window.LayoutMode ~= "NewForm" or nfTrayExpanded then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			nfPulling = true
			nfPullInput = input
			nfPullStartY = input.Position.Y
			Tween(DotsPill, 0.10, { BackgroundTransparency = 0.86 }):Play()
			for _, d in ipairs(nfDots) do
				Tween(d, 0.10, { BackgroundTransparency = 0.04 }):Play()
			end
		end
	end)

	-- Also allow dragging UP on expanded ControlTray to tuck it back into 3 dots
	local nfTrayDraggingUp = false
	local nfTrayDragInput = nil
	local nfTrayDragStartY = 0

	Creator.AddSignal(ControlTray.InputBegan, function(input)
		if not nfTrayExpanded then
			return
		end
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			nfTrayDraggingUp = true
			nfTrayDragInput = input
			nfTrayDragStartY = input.Position.Y
		end
	end)

	Creator.AddSignal(UserInputService.InputChanged, function(input)
		if
			input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		if nfPulling and not nfTrayExpanded then
			if nfPullInput and nfPullInput.UserInputType == Enum.UserInputType.Touch and input ~= nfPullInput then
				return
			end
			local dy = input.Position.Y - nfPullStartY
			local pullPx = math.clamp(dy, 0, 24)
			DotsHitArea.Position = UDim2.new(0.5, 0, 0, 2 + math.floor(pullPx * 0.45))
			if dy >= 10 then
				nfPulling = false
				nfPullInput = nil
				nfSuppressDotClickUntil = tick() + 0.22
				expandNewFormTray(true)
			end
		elseif nfTrayDraggingUp and nfTrayExpanded then
			if nfTrayDragInput and nfTrayDragInput.UserInputType == Enum.UserInputType.Touch and input ~= nfTrayDragInput then
				return
			end
			local dy = input.Position.Y - nfTrayDragStartY
			if dy <= -8 then
				nfTrayDraggingUp = false
				nfTrayDragInput = nil
				collapseNewFormTray(true)
			end
		end
	end)

	Creator.AddSignal(UserInputService.InputEnded, function(input)
		if nfPulling then
			local same = (input == nfPullInput)
				or (
					nfPullInput
					and nfPullInput.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseButton1
				)
			if same then
				nfPulling = false
				nfPullInput = nil
				if not nfTrayExpanded then
					Tween(DotsHitArea, 0.18, { Position = UDim2.new(0.5, 0, 0, 2) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
					Tween(DotsPill, 0.14, { BackgroundTransparency = 1 }):Play()
					Tween(DotsPillStroke, 0.14, { Transparency = 1 }):Play()
					for _, d in ipairs(nfDots) do
						Tween(d, 0.14, { BackgroundTransparency = 0.24 }):Play()
					end
				end
			end
		end
		if nfTrayDraggingUp then
			local same = (input == nfTrayDragInput)
				or (
					nfTrayDragInput
					and nfTrayDragInput.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseButton1
				)
			if same then
				nfTrayDraggingUp = false
				nfTrayDragInput = nil
			end
		end
	end)

	Creator.AddSignal(DotsHitArea.MouseButton1Click, function()
		if tick() < nfSuppressDotClickUntil then
			return
		end
		if nfTrayExpanded then
			collapseNewFormTray(true)
		else
			expandNewFormTray(true)
		end
	end)

	-- Auto-collapse expanded tray on tap/click anywhere outside ControlTray
	Creator.AddSignal(UserInputService.InputBegan, function(input)
		if not nfTrayExpanded or Window.Destroyed then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		local pos = input.Position
		if pos and ControlTray.AbsoluteSize.X > 0 and ControlTray.AbsoluteSize.Y > 0 then
			local tp = ControlTray.AbsolutePosition
			local ts = ControlTray.AbsoluteSize
			local insideTray = pos.X >= tp.X - 6
				and pos.X <= tp.X + ts.X + 6
				and pos.Y >= tp.Y - 6
				and pos.Y <= tp.Y + ts.Y + 6
			if not insideTray then
				collapseNewFormTray(true)
			end
		end
	end)

	local NewFormHandle = {
		Expand = function(_, anim)
			expandNewFormTray(anim)
		end,
		Collapse = function(_, anim)
			collapseNewFormTray(anim)
		end,
		Toggle = function(_, anim)
			if nfTrayExpanded then
				collapseNewFormTray(anim)
			else
				expandNewFormTray(anim)
			end
		end,
		IsExpanded = function()
			return nfTrayExpanded
		end,
		SyncFullscreenLabel = function()
			syncFullscreenTrayIcon()
		end,
		UIElements = {
			Root = NewFormHandleRoot,
			DragBar = NewFormDragBar,
			DotsHitArea = DotsHitArea,
			DotsPill = DotsPill,
			Dots = nfDots,
			Tray = ControlTray,
			TrayShadow = TrayShadow,
			DestroyBtn = DestroyTrayBtn,
			HideBtn = HideTrayBtn,
			FullscreenBtn = FullscreenTrayBtn,
		},
	}
	Window.NewFormHandle = NewFormHandle

	local function applyLayoutProps(inst, dur, props)
		if not inst then
			return
		end
		local prev = activeLayoutTweens[inst]
		if prev then
			activeLayoutTweens[inst] = nil
			pcall(function()
				prev:Cancel()
			end)
		end
		if dur and dur > 0 then
			local tw = Tween(inst, dur, props, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			activeLayoutTweens[inst] = tw
			tw:Play()
		else
			for k, v in pairs(props) do
				inst[k] = v
			end
		end
	end

	local function applyWelcomeChromeState(animate)
		local hidden = Window._WelcomeTopbarHidden == true
		local dur = animate and 0.24 or 0
		local topbar = Window.UIElements.Main.Main.Topbar
		local targetW = getEffectiveSidebarWidth()
		local isNewForm = Window.LayoutMode == "NewForm"
		local topbarRemoved = isNewForm
		local topbarSuppressed = hidden or topbarRemoved

		-- In NewForm: Topbar is completely removed and replaced by top-center 3 grey dots pull-down handle!
		-- In Classic: Welcome Tab hides Topbar chrome while keeping the 3 macOS traffic light buttons visible.
		topbar.Visible = not topbarRemoved
		topbar.Right.Visible = not topbarRemoved
		topbar.Left.Visible = not topbarSuppressed
		local actionsFrame = topbar:FindFirstChild("Actions")
		if actionsFrame then
			actionsFrame.Visible = not topbarSuppressed
		end
		if SidebarToggleBtn then
			SidebarToggleBtn.Visible = not topbarSuppressed
		end
		if MacTopbarBackdrop then
			MacTopbarBackdrop.Visible = not topbarSuppressed
		end
		if Outline1 then
			Outline1.Visible = not topbarSuppressed
		end

		NewFormDragBar.Visible = isNewForm
		NewFormDragBar.Active = isNewForm
		NewFormHandleRoot.Visible = isNewForm
		if not isNewForm and nfTrayExpanded then
			collapseNewFormTray(false)
		end

		local mainPad = Window.UIElements.MainBar:FindFirstChildOfClass("UIPadding")
		if mainPad then
			local p = hidden and 0 or defaultMainPad
			mainPad.PaddingLeft = UDim.new(0, p)
			mainPad.PaddingRight = UDim.new(0, p)
			mainPad.PaddingBottom = UDim.new(0, p)
		end

		local targetMainSize = UDim2.new(1, -targetW, 1, topbarSuppressed and 0 or -Window.Topbar.Height)
		applyLayoutProps(Window.UIElements.MainBar, dur, { Size = targetMainSize })

		updateTopbarCenterLayout(false)
	end

	function Window:_SetWelcomeChrome(hideTopbar, animate)
		Window._WelcomeTopbarHidden = hideTopbar and true or false
		applyWelcomeChromeState(animate ~= false)
	end

	local lastSidebarCollapsed = (Window.LayoutMode == "NewForm" or Window.SidebarCollapsed)
	local lastSidebarIconOnly = nil

	local function applySidebarLayout(animate)
		local dur = animate and 0.22 or 0
		local isNewForm = Window.LayoutMode == "NewForm"
		local effectivelyCollapsed = Window.SidebarCollapsed or isNewForm
		local wasCollapsed = lastSidebarCollapsed
		lastSidebarCollapsed = effectivelyCollapsed

		local targetW = getEffectiveSidebarWidth()
		local isIconOnly = (Window.SidebarMode == "IconOnly") and not effectivelyCollapsed
		local sideHOffset = Window.User.Enabled and (-Window.Topbar.Height - 58) or -Window.Topbar.Height
		local welcomeHidden = Window._WelcomeTopbarHidden == true
		local topbarSuppressed = welcomeHidden or isNewForm

		sidebarLayoutToken = sidebarLayoutToken + 1
		local mySidebarToken = sidebarLayoutToken

		if SidebarToggleBtn then
			SidebarToggleBtn.Visible = not topbarSuppressed
		end

		if SidebarEdgeHandle then
			if Window.SidebarCollapsed and not isNewForm then
				SidebarEdgeHandle:Show(animate)
			else
				SidebarEdgeHandle:Hide(animate)
			end
		end

		local function applyProps(inst, props)
			applyLayoutProps(inst, dur, props)
		end

		local sideContainer = Window.UIElements.SideBarContainer

		-- ZERO-LAG SIDEBAR SLIDE:
		-- Update MainBar.Size ONCE directly (eliminates 18 frames of cascading C++ TextWrapped/Element reflows!)
		-- and slide SideBarContainer purely via Position.X so sidebar tab rows never thrash during collapse/expand.
		Window.UIElements.MainBar.Size = UDim2.new(1, -targetW, 1, topbarSuppressed and 0 or -Window.Topbar.Height)

		if not effectivelyCollapsed then
			if sideContainer then
				sideContainer.Visible = true
				sideContainer.Size = UDim2.new(0, targetW, 1, sideHOffset)
				if dur > 0 and wasCollapsed then
					sideContainer.Position = UDim2.new(0, -targetW, 0, Window.Topbar.Height)
					applyProps(sideContainer, { Position = UDim2.new(0, 0, 0, Window.Topbar.Height) })
				else
					sideContainer.Position = UDim2.new(0, 0, 0, Window.Topbar.Height)
				end
			end
			if MacSidebarBackdrop then
				MacSidebarBackdrop.Visible = true
			end
			if Outline2 then
				Outline2.Visible = true
			end
			if Window._SearchLabel then
				Window._SearchLabel.Visible = true
			end
		elseif dur == 0 then
			if sideContainer then
				sideContainer.Size = UDim2.new(0, 0, 1, sideHOffset)
				sideContainer.Position = UDim2.new(0, 0, 0, Window.Topbar.Height)
				sideContainer.Visible = false
			end
			if MacSidebarBackdrop then
				MacSidebarBackdrop.Visible = false
			end
			if Outline2 then
				Outline2.Visible = false
			end
			if Window._SearchLabel then
				Window._SearchLabel.Visible = false
			end
		else
			local slideOutW = (sideContainer and sideContainer.Size.X.Offset > 0)
					and sideContainer.Size.X.Offset
				or (Window.SidebarMode == "IconOnly" and Window.SidebarIconWidth or Window.SideBarWidth)
			if sideContainer then
				applyProps(sideContainer, { Position = UDim2.new(0, -slideOutW, 0, Window.Topbar.Height) })
			end
			task.delay(dur + 0.02, function()
				if sidebarLayoutToken ~= mySidebarToken or Window.Destroyed then
					return
				end
				if Window.SidebarCollapsed or Window.LayoutMode == "NewForm" then
					if sideContainer then
						sideContainer.Visible = false
						sideContainer.Size = UDim2.new(0, 0, 1, sideHOffset)
						sideContainer.Position = UDim2.new(0, 0, 0, Window.Topbar.Height)
					end
					if MacSidebarBackdrop then
						MacSidebarBackdrop.Visible = false
					end
					if Outline2 then
						Outline2.Visible = false
					end
					if Window._SearchLabel then
						Window._SearchLabel.Visible = false
					end
				end
			end)
		end

		applyProps(MacSidebarBackdrop, {
			Size = UDim2.new(0, targetW, 1, 0),
		})
		applyProps(MacTopbarBackdrop, {
			Size = UDim2.new(1, -targetW, 0, Window.Topbar.Height),
			Position = UDim2.new(0, targetW, 0, 0),
		})
		if MacTopbarFill then
			local leftExtra = effectivelyCollapsed and 0 or cornerOvershoot
			applyProps(MacTopbarFill, {
				Size = UDim2.new(1, leftExtra, 1, 0),
				Position = UDim2.new(0, -leftExtra, 0, 0),
			})
		end
		applyProps(Outline1, {
			Size = UDim2.new(1, -targetW, 0, 1),
			Position = UDim2.new(0, targetW, 0, Window.Topbar.Height - 1),
		})
		applyProps(Outline2, {
			Position = UDim2.new(0, targetW, 0, 0),
			BackgroundTransparency = effectivelyCollapsed
					and 1
				or (Creator.GetThemeProperty("WindowDividerTransparency", Creator.Theme) or 0.9),
		})

		if UserIcon and Window.User.Enabled then
			UserIcon.Visible = not effectivelyCollapsed
		end

		-- Only rebuild IconOnly rail properties when SidebarMode actually changed (skip on simple collapse/expand!)
		if isIconOnly ~= lastSidebarIconOnly then
			lastSidebarIconOnly = isIconOnly

			local sideBar = Window.UIElements.SideBar
			local sidePad = sideBar and sideBar:FindFirstChildOfClass("UIPadding")
			local sideInner = sideBar and sideBar:FindFirstChild("Frame")
			local sideList = sideInner and sideInner:FindFirstChildOfClass("UIListLayout")
			local sideInnerPad = sideInner and sideInner:FindFirstChildOfClass("UIPadding")

			if sidePad then
				sidePad.PaddingLeft = UDim.new(0, 0)
				sidePad.PaddingRight = UDim.new(0, 0)
			end
			if sideList then
				sideList.HorizontalAlignment = isIconOnly and Enum.HorizontalAlignment.Center or Enum.HorizontalAlignment.Left
				sideList.Padding = UDim.new(0, isIconOnly and 4 or (Window.IsMacOS and 3 or Window.Gap))
			end
			if sideInnerPad then
				sideInnerPad.PaddingTop = UDim.new(0, isIconOnly and 6 or (Window.IsMacOS and 4 or 0))
				sideInnerPad.PaddingLeft = UDim.new(0, isIconOnly and 0 or (Window.IsMacOS and 8 or (Window.UIPadding / 2)))
				sideInnerPad.PaddingRight = UDim.new(0, isIconOnly and 0 or (Window.IsMacOS and 8 or (Window.UIPadding / 2)))
			end

			local searchBtn = Window._SearchLabel
			if searchBtn then
				local innerFrame = searchBtn:FindFirstChild("Frame")
				local bgFrame = innerFrame and innerFrame:FindFirstChild("Frame")
				local searchText = bgFrame and bgFrame:FindFirstChildOfClass("TextLabel")
				local searchList = bgFrame and bgFrame:FindFirstChildOfClass("UIListLayout")
				local searchPad = bgFrame and bgFrame:FindFirstChildOfClass("UIPadding")
				if isIconOnly then
					searchBtn.AnchorPoint = Vector2.new(0.5, 0)
					applyProps(searchBtn, {
						Size = UDim2.fromOffset(42, Window.IsMacOS and 32 or 36),
						Position = UDim2.new(0.5, 0, 0, Window.IsMacOS and 4 or 0),
					})
					if searchText then
						searchText.Visible = false
					end
					if searchList then
						searchList.HorizontalAlignment = Enum.HorizontalAlignment.Center
						searchList.Padding = UDim.new(0, 0)
					end
					if searchPad then
						searchPad.PaddingLeft = UDim.new(0, 0)
						searchPad.PaddingRight = UDim.new(0, 0)
					end
				else
					searchBtn.AnchorPoint = Vector2.new(0, 0)
					applyProps(searchBtn, {
						Size = UDim2.new(1, Window.IsMacOS and -16 or (-Window.UIPadding / 2), 0, Window.IsMacOS and 32 or 39),
						Position = UDim2.new(0, Window.IsMacOS and 8 or (Window.UIPadding / 2), 0, Window.IsMacOS and 4 or 0),
					})
					if searchText then
						searchText.Visible = true
					end
					if searchList then
						searchList.HorizontalAlignment = Enum.HorizontalAlignment.Left
						searchList.Padding = UDim.new(0, 8)
					end
					if searchPad then
						searchPad.PaddingLeft = UDim.new(0, 10)
						searchPad.PaddingRight = UDim.new(0, 10)
					end
				end
			end

			if UserIcon and Window.User.Enabled then
				local userInner = UserIcon:FindFirstChild("UserIcon")
				local userTextCol = userInner and userInner:FindFirstChildOfClass("Frame")
				local userList = userInner and userInner:FindFirstChildOfClass("UIListLayout")
				local userPad = userInner and userInner:FindFirstChildOfClass("UIPadding")
				if isIconOnly then
					local avatarBoxW = 44
					applyProps(UserIcon, {
						Size = UDim2.fromOffset(avatarBoxW, 44),
						Position = UDim2.new(0, math.floor((Window.SidebarIconWidth - avatarBoxW) * 0.5), 1, -10),
					})
					if userTextCol then
						userTextCol.Visible = false
					end
					if userList then
						userList.HorizontalAlignment = Enum.HorizontalAlignment.Center
						userList.Padding = UDim.new(0, 0)
					end
					if userPad then
						userPad.PaddingLeft = UDim.new(0, 0)
						userPad.PaddingRight = UDim.new(0, 0)
					end
				else
					applyProps(UserIcon, {
						Size = UDim2.new(0, math.max(80, Window.SideBarWidth - 16), 0, 48),
						Position = UDim2.new(0, 8, 1, -8),
					})
					if userTextCol then
						userTextCol.Visible = true
					end
					if userList then
						userList.HorizontalAlignment = Enum.HorizontalAlignment.Left
						userList.Padding = UDim.new(0, 10)
					end
					if userPad then
						userPad.PaddingLeft = UDim.new(0, 8)
						userPad.PaddingRight = UDim.new(0, 8)
					end
				end
			end

			if Window.TabModule and Window.TabModule.SetIconOnly then
				Window.TabModule:SetIconOnly(isIconOnly)
			end
			if Window.Sections then
				for _, sec in ipairs(Window.Sections) do
					if sec and sec.SetIconOnly then
						sec:SetIconOnly(isIconOnly)
					end
				end
			end
			if Window.SidebarDividers then
				for _, divInfo in ipairs(Window.SidebarDividers) do
					if divInfo.Container and divInfo.Line then
						if isIconOnly then
							divInfo.Container.Size = UDim2.new(1, 0, 0, 12)
							divInfo.Line.Size = UDim2.fromOffset(26, 1)
							divInfo.Line.AnchorPoint = Vector2.new(0.5, 0.5)
							divInfo.Line.Position = UDim2.new(0.5, 0, 0.5, 0)
						else
							divInfo.Container.Size = UDim2.new(1, -7, 0, 5)
							divInfo.Line.Size = UDim2.new(1, 0, 0, 1)
							divInfo.Line.AnchorPoint = Vector2.new(0.5, 0.5)
							divInfo.Line.Position = UDim2.new(0.5, 0, 0.5, 0)
						end
					end
				end
			end
		end

		updateTopbarCenterLayout(animate)
	end

	Window._ApplySidebarLayout = applySidebarLayout

	function Window:SetSidebarCollapsed(collapsed)
		Window.SidebarCollapsed = collapsed and true or false
		applySidebarLayout(true)
		return Window
	end

	function Window:ToggleSidebar()
		return Window:SetSidebarCollapsed(not Window.SidebarCollapsed)
	end

	function Window:SetSidebarMode(mode)
		local targetMode = "Full"
		if mode == true or mode == "IconOnly" or mode == "icononly" or mode == "Icon" then
			targetMode = "IconOnly"
		end
		Window.SidebarMode = targetMode
		if Window.SidebarCollapsed then
			Window.SidebarCollapsed = false
		end
		applySidebarLayout(true)
		return Window
	end

	function Window:ToggleSidebarMode()
		if Window.SidebarCollapsed then
			Window.SidebarCollapsed = false
			applySidebarLayout(true)
			return Window
		end
		return Window:SetSidebarMode(Window.SidebarMode == "IconOnly" and "Full" or "IconOnly")
	end

	function Window:GetSidebarMode()
		return Window.SidebarMode
	end

	local refreshFullscreenSize = nil

	local function getNewFormCenterScaleY(isNewForm)
		if not isNewForm then
			return 0.5
		end
		local pos = (Window.NavBar and Window.NavBar.Position) or Window.NavBarPosition or "Bottom"
		if pos == "Bottom" then
			return 0.475
		elseif pos == "Top" then
			return 0.525
		end
		return 0.5
	end

	function Window:SetLayoutMode(mode, animate)
		local target = "Classic"
		if mode == true or mode == "NewForm" or mode == "newform" or mode == "MacOSNewForm" then
			target = "NewForm"
		end
		local isNewForm = target == "NewForm"
		local doAnim = animate ~= false
		local targetScaleY = getNewFormCenterScaleY(isNewForm)
		Window.LayoutMode = target
		Window.Position = UDim2.new(0.5, 0, targetScaleY, 0)

		applySidebarLayout(doAnim)
		applyWelcomeChromeState(doAnim)

		-- Apply exact -15% UI scale in NewForm (or restore 100% base scale in Classic)
		if Window.SetUIScale then
			Window:SetUIScale(Window._BaseUIScale or 1)
		end

		-- Balance centered Window vertically in NewForm relative to Navigate Bar edge
		if Window.UIElements.Main and not Window.Closed and not Window.IsFullscreen then
			local curPos = Window.UIElements.Main.Position
			if curPos.Y.Offset == 0 and math.abs(curPos.Y.Scale - 0.5) <= 0.035 and math.abs(curPos.Y.Scale - targetScaleY) > 0.002 then
				local balanced = UDim2.new(curPos.X.Scale, curPos.X.Offset, targetScaleY, 0)
				if doAnim then
					Tween(Window.UIElements.Main, 0.28, { Position = balanced }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				else
					Window.UIElements.Main.Position = balanced
				end
			end
		end

		if not isNewForm and Window.LibraryHidden and Window.SetLibraryHidden then
			Window:SetLibraryHidden(false)
		end

		if Window.NavBar then
			Window.NavBar:SetWindowVisible(not Window.Closed, false)
			Window.NavBar:SetEnabled(isNewForm, doAnim)
			if Window.NavBar.RefreshHubInfo then
				Window.NavBar:RefreshHubInfo()
			end
		end

		-- Live-transform all registered macOS NewForm components (Sections, Elements, Controls, Toolbar)
		if Window._LayoutListeners then
			for i = #Window._LayoutListeners, 1, -1 do
				local cb = Window._LayoutListeners[i]
				if typeof(cb) == "function" then
					local ok = pcall(cb, target, isNewForm)
					if not ok then
						table.remove(Window._LayoutListeners, i)
					end
				else
					table.remove(Window._LayoutListeners, i)
				end
			end
		end

		WorkspaceManager:Refresh()
		return Window
	end

	function Window:OnLayoutModeChanged(callback)
		if typeof(callback) ~= "function" then
			return function() end
		end
		table.insert(Window._LayoutListeners, callback)
		return function()
			for i = #Window._LayoutListeners, 1, -1 do
				if Window._LayoutListeners[i] == callback then
					table.remove(Window._LayoutListeners, i)
					break
				end
			end
		end
	end

	function Window:ToggleNewForm()
		return Window:SetLayoutMode(Window.LayoutMode == "NewForm" and "Classic" or "NewForm", true)
	end

	function Window:GetLayoutMode()
		return Window.LayoutMode
	end

	function Window:ShowNavBar()
		if Window.NavBar then
			Window.NavBar:Show(true)
		end
		return Window
	end

	function Window:HideNavBar()
		if Window.NavBar then
			Window.NavBar:Hide(true)
		end
		return Window
	end

	function Window:ToggleNavBar()
		if Window.NavBar then
			Window.NavBar:Toggle()
		end
		return Window
	end

	function Window:GetNavBarPosition()
		if Window.NavBar and Window.NavBar.GetPosition then
			return Window.NavBar:GetPosition()
		end
		return Window.NavBarPosition or "Bottom"
	end

	function Window:SetNavBarPosition(pos, animate)
		local resolved = normalizeNavBarPosition(pos)
		Window.NavBarPosition = resolved
		if typeof(Window.NavBarConfig) == "table" then
			Window.NavBarConfig.Position = resolved
		end
		if Window.NavBar and Window.NavBar.SetPosition then
			resolved = Window.NavBar:SetPosition(resolved, animate)
		end
		Window.Position = UDim2.new(0.5, 0, getNewFormCenterScaleY(Window.LayoutMode == "NewForm"), 0)
		if Window.IsFullscreen and refreshFullscreenSize then
			refreshFullscreenSize(animate ~= false)
		end
		WorkspaceManager:Refresh()
		return Window
	end

	Creator.AddSignal(Window.UIElements.Main.Main.Topbar.Left:GetPropertyChangedSignal("AbsoluteSize"), function()
		updateTopbarCenterLayout(false)
	end)

	if Window.Topbar.ButtonsType ~= "Default" then
		Creator.AddSignal(Window.UIElements.Main.Main.Topbar.Right:GetPropertyChangedSignal("AbsoluteSize"), function()
			updateTopbarCenterLayout(false)
		end)
		local actionsFrame = Window.UIElements.Main.Main.Topbar:FindFirstChild("Actions")
		if actionsFrame then
			Creator.AddSignal(actionsFrame:GetPropertyChangedSignal("AbsoluteSize"), function()
				updateTopbarCenterLayout(false)
			end)
		end
	end

	local macTrafficButtons = {}
	local function setMacClusterHovered(hovered)
		for _, entry in ipairs(macTrafficButtons) do
			Tween(
				entry.IconFrame.ImageLabel,
				0.12,
				{ ImageTransparency = hovered and 0.08 or 1 },
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			):Play()
			Tween(entry.IconFrame, 0.12, {
				Size = hovered and UDim2.new(0, entry.IconSize, 0, entry.IconSize) or UDim2.new(0, 0, 0, 0),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end

	if Window.Topbar.ButtonsType ~= "Default" then
		Creator.AddSignal(Window.UIElements.Main.Main.Topbar.Right.MouseEnter, function()
			setMacClusterHovered(true)
		end)
		Creator.AddSignal(Window.UIElements.Main.Main.Topbar.Right.MouseLeave, function()
			setMacClusterHovered(false)
		end)
	end

	function Window:AddToolbarButton(ButtonConfig)
		ButtonConfig = ButtonConfig or {}
		local actionsParent = Window.UIElements.Main.Main.Topbar:FindFirstChild("Actions")
			or Window.UIElements.Main.Main.Topbar.Right
		local iconSize = ButtonConfig.IconSize or 15

		local iconFrame = Creator.Image(
			ButtonConfig.Icon or "sparkles",
			ButtonConfig.Name or "ToolbarBtn",
			0,
			Window.Folder,
			"WindowToolbarIcon",
			true,
			ButtonConfig.IconThemed,
			"WindowTopbarButtonIcon"
		)
		iconFrame.Size = UDim2.new(0, iconSize, 0, iconSize)
		iconFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		iconFrame.Position = UDim2.new(0.5, 0, 0.5, 0)

		local isNewFormInit = Window.LayoutMode == "NewForm"
		local btnStroke = New("UIStroke", {
			Thickness = 1,
			Transparency = isNewFormInit and 1 or 0.9,
			ThemeTag = {
				Color = "Outline",
			},
		})

		local toolbarBtnSide = isTouchOnly and 30 or 26
		local btn = New("TextButton", {
			Name = ButtonConfig.Name or "ToolbarButton",
			Size = UDim2.new(0, toolbarBtnSide, 0, toolbarBtnSide),
			BackgroundTransparency = isNewFormInit and 1 or 0.94,
			AutoButtonColor = false,
			Text = "",
			LayoutOrder = ButtonConfig.LayoutOrder or (#Window.ToolbarButtons + 1),
			ThemeTag = {
				BackgroundColor3 = "Text",
			},
			Parent = actionsParent,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, 7),
			}),
			btnStroke,
			iconFrame,
			New("UIScale", { Scale = 1 }),
		})

		Window:OnLayoutModeChanged(function(_, isNF)
			if not btn or not btn.Parent then
				return
			end
			btn.BackgroundTransparency = isNF and 1 or 0.94
			btnStroke.Transparency = isNF and 1 or 0.9
		end)

		Creator.AddSignal(btn.MouseEnter, function()
			Tween(btn, 0.14, { BackgroundTransparency = Window.LayoutMode == "NewForm" and 0.9 or 0.86 }):Play()
		end)
		Creator.AddSignal(btn.MouseLeave, function()
			Tween(btn, 0.14, { BackgroundTransparency = Window.LayoutMode == "NewForm" and 1 or 0.94 }):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Down, function()
			Tween(btn.UIScale, 0.1, { Scale = 0.9 }):Play()
		end)
		Creator.AddSignal(btn.InputEnded, function()
			Tween(btn.UIScale, 0.14, { Scale = 1 }):Play()
		end)
		Creator.AddSignal(btn.MouseButton1Click, function()
			if ButtonConfig.Callback then
				Creator.SafeCallback(ButtonConfig.Callback)
			end
		end)

		table.insert(Window.ToolbarButtons, { Name = ButtonConfig.Name, Object = btn })
		updateTopbarCenterLayout(false)
		return btn
	end

	function Window:CreateTopbarButton(Name, Icon, Callback, LayoutOrder, IconThemed, Color, IconSize)
		local order = LayoutOrder or 999
		local isDefault = Window.Topbar.ButtonsType == "Default"
		local resolvedIconSize = IconSize or Window.TopBarButtonIconSize
		local IconFrame = Creator.Image(
			Icon,
			Icon,
			0,
			Window.Folder,
			"WindowTopbarIcon",
			isDefault,
			IconThemed,
			"WindowTopbarButtonIcon"
		)
		local showGlyphOnTouch = (not isDefault) and isTouchOnly
		IconFrame.Size = (isDefault or showGlyphOnTouch) and UDim2.new(0, resolvedIconSize, 0, resolvedIconSize)
			or UDim2.new(0, 0, 0, 0)
		IconFrame.AnchorPoint = Vector2.new(0.5, 0.5)
		IconFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
		IconFrame.ImageLabel.ImageTransparency = isDefault and 0 or (showGlyphOnTouch and 0.18 or 1)

		if not isDefault then
			IconFrame.ImageLabel.ImageColor3 = Color3.fromRGB(36, 18, 16)
		end

		local macDotSize = isTouchOnly and 15 or 12
		local Button = Creator.NewRoundFrame(
			isDefault and Window.UICorner - (Window.UIPadding / 2) or 999,
			"Squircle",
			{
				Size = isDefault
						and UDim2.new(0, Window.Topbar.Height - 16, 0, Window.Topbar.Height - 16)
					or UDim2.new(0, macDotSize, 0, macDotSize),
				LayoutOrder = order,
				ZIndex = 9999,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				ImageColor3 = not isDefault and (Color or Color3.fromHex("#FF5F57")) or nil,
				ThemeTag = isDefault and {
					ImageColor3 = "Text",
				} or nil,
				ImageTransparency = isDefault and 1 or 0,
			},
			{
				not isDefault and New("UIStroke", {
					Color = Color3.fromRGB(0, 0, 0),
					Transparency = 0.76,
					Thickness = 1,
				}) or nil,
				IconFrame,
				New("UIScale", {
					Scale = 1,
				}),
			},
			true
		)

		local ButtonContainer = New("Frame", {
			Size = not isDefault and (isTouchOnly and UDim2.new(0, 24, 0, 26) or UDim2.new(0, 18, 0, 20))
				or UDim2.new(0, Window.Topbar.Height - 16, 0, Window.Topbar.Height - 16),
			BackgroundTransparency = 1,
			Parent = Window.UIElements.Main.Main.Topbar.Right,
			LayoutOrder = order,
		}, {
			Button,
		})

		Window.TopBarButtons[100 - order] = {
			Name = Name,
			Object = ButtonContainer,
		}

		if not isDefault then
			table.insert(macTrafficButtons, {
				Button = Button,
				IconFrame = IconFrame,
				IconSize = resolvedIconSize,
			})
		end

		Creator.AddSignal(Button.MouseButton1Click, function()
			if Callback then
				Creator.SafeCallback(Callback)
			end
		end)
		Creator.AddSignal(Button.MouseEnter, function()
			if isDefault then
				Tween(Button, 0.15, { ImageTransparency = 0.93 }):Play()
			else
				setMacClusterHovered(true)
			end
		end)

		Creator.AddSignal(Button.MouseButton1Down, function()
			Tween(Button.UIScale, 0.12, { Scale = 0.86 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end)

		Creator.AddSignal(Button.MouseLeave, function()
			if isDefault then
				Tween(Button, 0.1, { ImageTransparency = 1 }):Play()
			end
		end)

		Creator.AddSignal(Button.InputEnded, function()
			Tween(Button.UIScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.InOut):Play()
		end)

		return Button
	end

	function Window.Topbar:Button(ButtonConfig: {
		Name: string,
		Icon: string,
		Callback: any,
		LayoutOrder: number,
		IconThemed: boolean,
		Color: Color3,
		IconSize: number,
	})
		return Window:CreateTopbarButton(
			ButtonConfig.Name,
			ButtonConfig.Icon,
			ButtonConfig.Callback,
			ButtonConfig.LayoutOrder or 0,
			ButtonConfig.IconThemed,
			ButtonConfig.Color,
			ButtonConfig.IconSize
		)
	end

	-- local Dragged = false

	local WindowDragModule = Creator.Drag(
		Window.UIElements.Main,
		{ Window.UIElements.Main.Main.Topbar, NewFormDragBar, BottomDragFrame.Frame },
		function(dragging, frame) -- On drag
			if not Window.Closed then
				if dragging and frame == BottomDragFrame.Frame then
					Tween(BottomDragFrame, 0.1, { ImageTransparency = 0.35 }):Play()
				else
					Tween(BottomDragFrame, 0.2, { ImageTransparency = 0.8 }):Play()
				end
				Window.Position = Window.UIElements.Main.Position
				Window.Dragging = dragging
			end
		end
	)

	if not IsVideoBG and Window.Background and typeof(Window.Background) == "table" then
		local BackgroundGradient = New("UIGradient")
		for key, value in next, Window.Background do
			BackgroundGradient[key] = value
		end

		Window.UIElements.BackgroundGradient = Creator.NewRoundFrame(Window.UICorner, "Squircle", {
			Size = UDim2.new(1, 0, 1, 0),
			Parent = Window.UIElements.Main.Background,
			ImageTransparency = Window.Transparent and Config.WindUI.TransparencyValue or 0,
		}, {
			BackgroundGradient,
		})
	end

	-- local blur = require("../Blur")

	-- blur.new(Window.UIElements.Main.Background, {
	--     Corner = Window.UICorner
	-- })

	--Creator.Blur(Window.UIElements.Main.Background)
	-- local OpenButtonDragModule

	-- if not Window.IsPC then
	--     OpenButtonDragModule = Creator.Drag(OpenButtonContainer)
	-- end

	Window.OpenButtonMain = require("./Openbutton").New(Window)

	task.spawn(function()
		if Window.Icon then
			local WindowIconContainer = New("Frame", {
				Size = UDim2.new(0, 22, 0, 22),
				BackgroundTransparency = 1,
				Parent = Window.UIElements.Main.Main.Topbar.Left,
			})

			WindowIcon = Creator.Image(
				Window.Icon,
				Window.Title,
				Window.IconRadius,
				Window.Folder,
				"Window",
				true,
				Window.IconThemed,
				"WindowTopbarIcon"
			)
			WindowIcon.Parent = WindowIconContainer
			WindowIcon.Size = UDim2.new(0, Window.IconSize, 0, Window.IconSize)
			WindowIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
			WindowIcon.AnchorPoint = Vector2.new(0.5, 0.5)

			Window.OpenButtonMain:SetIcon(Window.Icon)

			-- if Creator.Icon(tostring(Window.Icon)) and Creator.Icon(tostring(Window.Icon))[1] then
			--     -- ImageLabel.Image = Creator.Icon(Window.Icon)[1]
			--     -- ImageLabel.ImageRectOffset = Creator.Icon(Window.Icon)[2].ImageRectPosition
			--     -- ImageLabel.ImageRectSize = Creator.Icon(Window.Icon)[2].ImageRectSize
			--     -- OpenButtonIcon.Image = Creator.Icon(Window.Icon)[1]
			--     -- OpenButtonIcon.ImageRectOffset = Creator.Icon(Window.Icon)[2].ImageRectPosition
			--     -- OpenButtonIcon.ImageRectSize = Creator.Icon(Window.Icon)[2].ImageRectSize

			-- end
			-- end
		else
			Window.OpenButtonMain:SetIcon(Window.Icon)
			--OpenButtonIcon.Visible = false
		end
	end)

	function Window:SetToggleKey(keycode)
		if keycode == nil or keycode == "None" then
			Window.ToggleKey = nil
		elseif type(keycode) == "string" then
			local ok, enumVal = pcall(function()
				return Enum.KeyCode[keycode]
			end)
			Window.ToggleKey = (ok and enumVal) or keycode
		else
			Window.ToggleKey = keycode
		end
		if Window.UpdateKeybindMenu then
			Window:UpdateKeybindMenu()
		end
	end

	function Window:SetTitle(text)
		Window.Title = text
		WindowTitle.Text = text
		if Window.NavBar and Window.NavBar.RefreshHubInfo then
			Window.NavBar:RefreshHubInfo()
		end
		WorkspaceManager:Refresh()
	end

	function Window:SetAuthor(text)
		Window.Author = text
		if not WindowAuthor then
			WindowAuthor = createAuthor(Window.Author)
		end

		WindowAuthor.Text = text
		if Window.NavBar and Window.NavBar.RefreshHubInfo then
			Window.NavBar:RefreshHubInfo()
		end
	end

	function Window:SetDesc(text)
		Window.Desc = text
		if Window.NavBar and Window.NavBar.RefreshHubInfo then
			Window.NavBar:RefreshHubInfo()
		end
	end

	function Window:SetSize(size)
		if typeof(size) == "UDim2" then
			Window.Size = size

			Tween(Window.UIElements.Main, 0.08, { Size = size }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end

	function Window:SetBackgroundImage(id)
		if BGImage and BGImage:IsA("ImageLabel") then
			BGImage.Image = id
		else
			BGImage = New("ImageLabel", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 1, 0),
				Image = id,
				ImageTransparency = Window.BackgroundImageTransparency or 0,
				ScaleType = "Crop",
				Parent = Window.UIElements.Main.Background,
			}, {
				New("UICorner", {
					CornerRadius = UDim.new(0, Window.UICorner),
				}),
			})
		end
	end
	function Window:SetBackgroundImageTransparency(v)
		if BGImage and BGImage:IsA("ImageLabel") then
			BGImage.ImageTransparency = math.floor(v * 10 + 0.5) / 10
		end
		Window.BackgroundImageTransparency = math.floor(v * 10 + 0.5) / 10
	end

	function Window:SetBackgroundTransparency(v)
		local rounded = math.floor(tonumber(v) * 10 + 0.5) / 10
		Config.WindUI.TransparencyValue = rounded
		Window:ToggleTransparency(rounded > 0)
	end

	local CurrentPos
	local CurrentSize

	local FullscreenButton = Window:CreateTopbarButton(
		"Fullscreen",
		Window.Topbar.ButtonsType == "Mac" and "rbxassetid://127426072704909" or "maximize",
		function()
			Window:ToggleFullscreen()
		end,
		(Window.Topbar.ButtonsType == "Default" and 998 or 999),
		true,
		Color3.fromHex("#28C840"),
		Window.Topbar.ButtonsType == "Mac" and 7 or nil
	)

	local function SetSize(isAnimation)
		local scale = math.max(Config.WindUI.UIScale or 1, 0.1)
		local screenSize = Config.WindUI.ScreenGui.AbsoluteSize
		local isNewForm = Window.LayoutMode == "NewForm"
		local barActive = isNewForm and Window.NavBar and Window.NavBar.Enabled and not Window.NavBar.UserHidden
		local navPos = (Window.NavBar and Window.NavBar.Position) or Window.NavBarPosition or "Bottom"

		local topMargin = isNewForm and 14 or 64
		local bottomMargin = isNewForm and 18 or 12
		local leftMargin = 12
		local rightMargin = 12

		if barActive then
			if navPos == "Top" then
				topMargin = 78
			elseif navPos == "Left" then
				leftMargin = 76
			elseif navPos == "Right" then
				rightMargin = 76
			else
				bottomMargin = 78
			end
		elseif isNewForm then
			if navPos == "Top" then
				topMargin = 34
			elseif navPos == "Left" then
				leftMargin = 32
			elseif navPos == "Right" then
				rightMargin = 32
			else
				bottomMargin = 34
			end
		end

		local targetW = math.max(260, screenSize.X - leftMargin - rightMargin)
		local targetH = math.max(220, screenSize.Y - topMargin - bottomMargin)
		local centerOffsetX = (leftMargin - rightMargin) / 2
		local centerOffsetY = (topMargin - bottomMargin) / 2
		Tween(Window.UIElements.Main, 0.36, {
			Size = not Window.IsFullscreen and CurrentSize or UDim2.new(
				0,
				targetW / scale,
				0,
				targetH / scale
			),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		Tween(
			Window.UIElements.Main,
			0.36,
			{
				Position = not Window.IsFullscreen and CurrentPos
					or UDim2.new(0.5, centerOffsetX / scale, 0.5, centerOffsetY / scale),
			},
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.Out
		):Play()
	end
	refreshFullscreenSize = SetSize

	function Window:ToggleFullscreen()
		local isFullscreen = Window.IsFullscreen
		WindowDragModule:Set(isFullscreen)

		if not isFullscreen then
			CurrentPos = Window.UIElements.Main.Position
			CurrentSize = Window.UIElements.Main.Size

			Window.CanResize = false
		else
			if Window.Resizable then
				Window.CanResize = true
			end
		end

		Window.IsFullscreen = not isFullscreen

		if Window.NewFormHandle and Window.NewFormHandle.SyncFullscreenLabel then
			Window.NewFormHandle:SyncFullscreenLabel()
		end

		SetSize(true)
	end

	Creator.AddSignal(Config.WindUI.ScreenGui:GetPropertyChangedSignal("AbsoluteSize"), function()
		if Window.IsFullscreen then
			SetSize()
		end
	end)

	Window:CreateTopbarButton("Minimize", "minus", function()
		if Window.Close then
			Window:Close()
		end
	end, (Window.Topbar.ButtonsType == "Default" and 997 or 998), nil, Color3.fromHex("#FEBC2E"))

	function Window:OnOpen(func)
		Window.OnOpenCallback = func
	end
	function Window:OnClose(func)
		Window.OnCloseCallback = func
	end
	function Window:OnDestroy(func)
		Window.OnDestroyCallback = func
	end

	if Window.Acrylic and Window.AcrylicPaint and Window.AcrylicPaint.AddParent then
		Window.AcrylicPaint.AddParent(Window.UIElements.Main)
	end

	function Window:SetIconSize(Size)
		local NewSize
		if typeof(Size) == "number" then
			NewSize = UDim2.new(0, Size, 0, Size)
			Window.IconSize = Size
		elseif typeof(Size) == "UDim2" then
			NewSize = Size
			Window.IconSize = Size.X.Offset
		end

		if WindowIcon then
			WindowIcon.Size = NewSize
		end
	end

	local toggleAnimToken = 0
	local hasOpenedOnce = false
	local restoredPosition = nil

	function Window:Open()
		if Window.Destroyed then
			return
		end
		toggleAnimToken = toggleAnimToken + 1
		local myToken = toggleAnimToken

		task.spawn(function()
			if Window.OnOpenCallback then
				task.spawn(function()
					Creator.SafeCallback(Window.OnOpenCallback)
				end)
			end

			task.wait(0.02)
			if toggleAnimToken ~= myToken or Window.Destroyed then
				return
			end

			Window.Closed = false
			Window.LibraryHidden = false
			if Window.NavBar and Window.NavBar.SetLibraryHidden then
				Window.NavBar:SetLibraryHidden(false)
			end

			if Window.OpenButtonMain and Window.IsOpenButtonEnabled then
				Window.OpenButtonMain:Visible(false)
			end

			local targetPos = restoredPosition or Window.Position
			local targetSize = Window.Size

			if hasOpenedOnce and Window.IsMacOS and Window.OpenButtonMain and Window.OpenButtonMain.GetAnchorPosition then
				local dockPos = Window.OpenButtonMain:GetAnchorPosition()
				Window.UIElements.Main.Position = dockPos
				Window.UIElements.Main.Size = UDim2.new(
					targetSize.X.Scale * 0.28,
					math.max(120, math.floor(targetSize.X.Offset * 0.28)),
					targetSize.Y.Scale * 0.22,
					math.max(64, math.floor(targetSize.Y.Offset * 0.22))
				)
			else
				Window.UIElements.Main.Position = targetPos
				Window.UIElements.Main.Size = UDim2.new(
					targetSize.X.Scale,
					targetSize.X.Offset,
					0,
					math.max(120, targetSize.Y.Offset * 0.84)
				)
			end

			hasOpenedOnce = true

			Window.UIElements.Main.Visible = true
			Window.UIElements.Main:WaitForChild("Main").Visible = true

			Tween(Window.UIElements.Main, 0.32, {
				Size = targetSize,
				Position = targetPos,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

			if Window.UIElements.BackgroundGradient then
				Tween(Window.UIElements.BackgroundGradient, 0.22, {
					ImageTransparency = 0,
				}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end

			Window.UIElements.Main.Background.ImageTransparency = 1
			Tween(Window.UIElements.Main.Background, 0.26, {
				ImageTransparency = Window.Transparent and Config.WindUI.TransparencyValue or 0,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

			if MacWindowBorder then
				local targetBorderTrans = Creator.GetThemeProperty("WindowBorderTransparency", Creator.Theme) or 0.83
				Tween(MacWindowBorder, 0.26, {
					ImageTransparency = targetBorderTrans,
				}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end

			if BGImage then
				if BGImage:IsA("VideoFrame") then
					BGImage.Visible = true
				elseif BGImage.Image ~= "" then
					Tween(BGImage, 0.22, {
						ImageTransparency = Window.BackgroundImageTransparency,
					}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end
			end

			Tween(
				Blur,
				0.26,
				{ ImageTransparency = Window.ShadowTransparency },
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			):Play()

			Tween(
				BottomDragFrame,
				0.32,
				{ Size = UDim2.new(0, Window.DragFrameSize, 0, 4), ImageTransparency = 0.8 },
				Enum.EasingStyle.Quint,
				Enum.EasingDirection.Out
			):Play()
			WindowDragModule:Set(not Window.IsFullscreen)

			if Window.Resizable and not Window.IsFullscreen then
				Tween(
					ResizeHandle.ImageLabel,
					0.32,
					{ ImageTransparency = 0.8 },
					Enum.EasingStyle.Quint,
					Enum.EasingDirection.Out
				):Play()
				Window.CanResize = true
			end

			Window.CanDropdown = true
			updateTopbarCenterLayout(false)
			if not Window.WorkspaceSuspended then
				Config.WindUI:ToggleAcrylic(true)
			end
			if Window.NavBar then
				Window.NavBar:SetWindowVisible(true, true)
			end
			if
				Window.WelcomeTab
				and Window.TabModule
				and Window.TabModule.SelectedTab == Window.WelcomeTab.Index
				and Window.WelcomeTab.PlayAnimation
			then
				Window.WelcomeTab:PlayAnimation()
			end
		end)
	end

	function Window:Close()
		if Window.Destroyed then
			return
		end

		toggleAnimToken = toggleAnimToken + 1
		local myToken = toggleAnimToken
		local Close = {}

		if Window.OnCloseCallback then
			task.spawn(function()
				Creator.SafeCallback(Window.OnCloseCallback)
			end)
		end

		Config.WindUI:ToggleAcrylic(false)

		if Window.CloseSearch then
			pcall(function()
				Window:CloseSearch(true)
			end)
		end

		Window.LibraryHidden = false
		if Window.NavBar then
			if Window.NavBar.SetLibraryHidden then
				Window.NavBar:SetLibraryHidden(false)
			end
			Window.NavBar:SetWindowVisible(false, true)
		end

		-- Remember current position before gliding down to macOS Mini Dock
		if Window.UIElements.Main and Window.UIElements.Main.Visible then
			restoredPosition = Window.UIElements.Main.Position
		end

		if Window.UIElements.Main and Window.UIElements.Main:WaitForChild("Main") then
			Window.UIElements.Main.Main.Visible = false
		end

		Window.CanDropdown = false
		Window.Closed = true

		local shouldShowOpenBtn = Window.OpenButtonMain
			and not Window.Destroyed
			and Window.IsOpenButtonEnabled
			and (not Window.OpenButtonOnlyMobile or not Window.IsPC)

		if Window.IsMacOS and shouldShowOpenBtn and Window.OpenButtonMain.GetAnchorPosition then
			local dockPos = Window.OpenButtonMain:GetAnchorPosition()
			Tween(Window.UIElements.Main, 0.22, {
				Size = UDim2.new(
					Window.Size.X.Scale * 0.22,
					math.max(96, math.floor(Window.Size.X.Offset * 0.22)),
					Window.Size.Y.Scale * 0.14,
					math.max(40, math.floor(Window.Size.Y.Offset * 0.14))
				),
				Position = dockPos,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
		else
			Tween(Window.UIElements.Main, 0.24, {
				Size = UDim2.new(Window.Size.X.Scale, Window.Size.X.Offset, 0, 0),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end

		if Window.UIElements.BackgroundGradient then
			Tween(Window.UIElements.BackgroundGradient, 0.16, {
				ImageTransparency = 1,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end

		Tween(Window.UIElements.Main.Background, 0.2, {
			ImageTransparency = 1,
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		if MacWindowBorder then
			Tween(MacWindowBorder, 0.16, {
				ImageTransparency = 1,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end

		if BGImage then
			if BGImage:IsA("VideoFrame") then
				BGImage.Visible = false
			else
				Tween(BGImage, 0.2, {
					ImageTransparency = 1,
				}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
		end
		Tween(Blur, 0.18, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		Tween(
			BottomDragFrame,
			0.18,
			{ Size = UDim2.new(0, 0, 0, 4), ImageTransparency = 1 },
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.Out
		):Play()
		Tween(
			ResizeHandle.ImageLabel,
			0.18,
			{ ImageTransparency = 1 },
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.Out
		):Play()
		WindowDragModule:Set(false)
		Window.CanResize = false

		task.spawn(function()
			task.wait(0.21)

			if toggleAnimToken ~= myToken or not Window.Closed then
				return
			end

			Window.UIElements.Main.Visible = false

			if shouldShowOpenBtn and not Window.Destroyed then
				Window.OpenButtonMain:Visible(true)
			end
		end)

		function Close:Destroy()
			task.spawn(function()
				if Window.OnDestroyCallback then
					task.spawn(function()
						Creator.SafeCallback(Window.OnDestroyCallback)
					end)
				end

				if Window.CloseSearch then
					pcall(function()
						Window:CloseSearch(true)
					end)
				end

				pcall(function()
					CursorModule.Get():UnregisterWindow(Window)
				end)

				if Window.NavBar and Window.NavBar.Destroy then
					pcall(function()
						Window.NavBar:Destroy()
					end)
				end

				if Window.SidebarEdgeHandle and Window.SidebarEdgeHandle.Destroy then
					pcall(function()
						Window.SidebarEdgeHandle:Destroy()
					end)
				end

				if Window.AcrylicPaint and Window.AcrylicPaint.Model then
					Window.AcrylicPaint.Model:Destroy()
				end
				if Window.Acrylic and Acrylic.Cleanup then
					pcall(Acrylic.Cleanup)
				end

				if Config.WindUI and Config.WindUI.FloatingButtons then
					for i = #Config.WindUI.FloatingButtons, 1, -1 do
						local fb = Config.WindUI.FloatingButtons[i]
						if fb and fb.Destroy then
							pcall(function()
								fb:Destroy()
							end)
						end
					end
					Config.WindUI.FloatingButtons = {}
				end

				if Window.KeybindMenu and Window.KeybindMenu.Destroy then
					pcall(function()
						Window.KeybindMenu:Destroy()
					end)
					Window.KeybindMenu = nil
				end
				if Window.Keybinds then
					table.clear(Window.Keybinds)
				end

				Window.Destroyed = true

				if Window._WorkspaceUnsub then
					pcall(Window._WorkspaceUnsub)
					Window._WorkspaceUnsub = nil
				end
				if Window._WorkspaceId then
					local wsId = Window._WorkspaceId
					Window._WorkspaceId = nil
					pcall(function()
						WorkspaceManager:Unregister(wsId)
					end)
				end

				task.wait(0.32)

				if Config.WindUI.ScreenGui then
					Config.WindUI.ScreenGui:Destroy()
				end
				if Config.WindUI.NotificationGui then
					Config.WindUI.NotificationGui:Destroy()
				end
				if Config.WindUI.DropdownGui then
					Config.WindUI.DropdownGui:Destroy()
				end
				if Config.WindUI.TooltipGui then
					Config.WindUI.TooltipGui:Destroy()
				end
				if Config.WindUI.Flags then
					table.clear(Config.WindUI.Flags)
				end
				if Config.WindUI.Window == Window then
					Config.WindUI.Window = nil
				end

				Creator.DisconnectAll()

				return
			end)
		end

		return Close
	end
	function Window:Destroy()
		return Window:Close():Destroy()
	end

	-- Hide / Reveal ONLY the main Library window while keeping the bottom Navigate Bar active
	function Window:SetLibraryHidden(hidden)
		if Window.Destroyed then
			return Window
		end
		local nextHidden = hidden and true or false
		if nextHidden then
			if Window.Closed or Window.LibraryHidden then
				return Window
			end
			toggleAnimToken = toggleAnimToken + 1
			local myToken = toggleAnimToken
			Window.LibraryHidden = true

			if Window.UIElements.Main and Window.UIElements.Main.Visible then
				restoredPosition = Window.UIElements.Main.Position
			end

			Config.WindUI:ToggleAcrylic(false)
			Window.CanDropdown = false
			WindowDragModule:Set(false)
			Window.CanResize = false

			if Window.NavBar and Window.NavBar.SetLibraryHidden then
				Window.NavBar:SetLibraryHidden(true)
			end

			if Window.UIElements.Main and Window.UIElements.Main:FindFirstChild("Main") then
				Window.UIElements.Main.Main.Visible = false
			end

			local curPos = restoredPosition or Window.Position
			Tween(Window.UIElements.Main, 0.20, {
				Size = UDim2.new(
					Window.Size.X.Scale * 0.90,
					math.floor(Window.Size.X.Offset * 0.90),
					Window.Size.Y.Scale * 0.90,
					math.floor(Window.Size.Y.Offset * 0.90)
				),
				Position = UDim2.new(curPos.X.Scale, curPos.X.Offset, curPos.Y.Scale, curPos.Y.Offset + 18),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()

			if Window.UIElements.BackgroundGradient then
				Tween(Window.UIElements.BackgroundGradient, 0.16, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			Tween(Window.UIElements.Main.Background, 0.18, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if MacWindowBorder then
				Tween(MacWindowBorder, 0.16, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			if BGImage then
				if BGImage:IsA("VideoFrame") then
					BGImage.Visible = false
				else
					Tween(BGImage, 0.18, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end
			end
			Tween(Blur, 0.16, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(BottomDragFrame, 0.16, { Size = UDim2.new(0, 0, 0, 4), ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(ResizeHandle.ImageLabel, 0.16, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

			task.delay(0.21, function()
				if toggleAnimToken == myToken and Window.LibraryHidden and not Window.Destroyed then
					Window.UIElements.Main.Visible = false
				end
			end)
		else
			if Window.Closed then
				Window:Open()
				return Window
			end
			if not Window.LibraryHidden then
				return Window
			end
			toggleAnimToken = toggleAnimToken + 1
			Window.LibraryHidden = false

			if Window.NavBar and Window.NavBar.SetLibraryHidden then
				Window.NavBar:SetLibraryHidden(false)
			end

			local targetPos = restoredPosition or UDim2.new(0.5, 0, getNewFormCenterScaleY(Window.LayoutMode == "NewForm"), 0)
			local targetSize = Window.Size

			Window.UIElements.Main.Position = UDim2.new(targetPos.X.Scale, targetPos.X.Offset, targetPos.Y.Scale, targetPos.Y.Offset + 16)
			Window.UIElements.Main.Size = UDim2.new(
				targetSize.X.Scale * 0.92,
				math.floor(targetSize.X.Offset * 0.92),
				targetSize.Y.Scale * 0.92,
				math.floor(targetSize.Y.Offset * 0.92)
			)
			Window.UIElements.Main.Visible = true
			if Window.UIElements.Main:FindFirstChild("Main") then
				Window.UIElements.Main.Main.Visible = true
			end

			Tween(Window.UIElements.Main, 0.26, {
				Size = targetSize,
				Position = targetPos,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

			if Window.UIElements.BackgroundGradient then
				Tween(Window.UIElements.BackgroundGradient, 0.20, { ImageTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			Tween(Window.UIElements.Main.Background, 0.24, {
				ImageTransparency = Window.Transparent and Config.WindUI.TransparencyValue or 0,
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			if MacWindowBorder then
				local targetBorderTrans = Creator.GetThemeProperty("WindowBorderTransparency", Creator.Theme) or 0.83
				Tween(MacWindowBorder, 0.24, { ImageTransparency = targetBorderTrans }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			if BGImage then
				if BGImage:IsA("VideoFrame") then
					BGImage.Visible = true
				elseif BGImage.Image ~= "" then
					Tween(BGImage, 0.20, { ImageTransparency = Window.BackgroundImageTransparency }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end
			end
			Tween(Blur, 0.24, { ImageTransparency = Window.ShadowTransparency }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(BottomDragFrame, 0.28, { Size = UDim2.new(0, Window.DragFrameSize, 0, 4), ImageTransparency = 0.8 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			WindowDragModule:Set(not Window.IsFullscreen)
			if Window.Resizable and not Window.IsFullscreen then
				Tween(ResizeHandle.ImageLabel, 0.28, { ImageTransparency = 0.8 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Window.CanResize = true
			end
			Window.CanDropdown = true
			updateTopbarCenterLayout(false)
			Config.WindUI:ToggleAcrylic(true)
		end
		return Window
	end

	function Window:ToggleLibraryHidden()
		return Window:SetLibraryHidden(not Window.LibraryHidden)
	end

	function Window:Toggle()
		if Window.Closed then
			Window:Open()
		elseif Window.LibraryHidden then
			Window:SetLibraryHidden(false)
		else
			Window:Close()
		end
	end

	function Window:ToggleTransparency(Value)
		Window.Transparent = Value
		Config.WindUI.Transparent = Value

		Window.UIElements.Main.Background.ImageTransparency = Value and Config.WindUI.TransparencyValue or 0
	end

	function Window:LockAll()
		for _, element in next, Window.AllElements do
			if element.Lock then
				element:Lock()
			end
		end
	end
	function Window:UnlockAll()
		for _, element in next, Window.AllElements do
			if element.Unlock then
				element:Unlock()
			end
		end
	end
	function Window:GetLocked()
		local LockedElements = {}

		for _, element in next, Window.AllElements do
			if element.Locked then
				table.insert(LockedElements, element)
			end
		end

		return LockedElements
	end
	function Window:GetUnlocked()
		local UnlockedElements = {}

		for _, element in next, Window.AllElements do
			if element.Locked == false then
				table.insert(UnlockedElements, element)
			end
		end

		return UnlockedElements
	end

	function Window:GetUIScale(v)
		return Config.WindUI.UIScale
	end

	function Window:SetUIScale(v, instant)
		local baseScale = math.clamp(tonumber(v) or 1, 0.3, 2)
		Window._BaseUIScale = baseScale
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize
		local isCompact = isTouchOnly or (vp and (vp.X <= 900 or vp.Y <= 480))
		local mult = (Window.LayoutMode == "NewForm" and not isCompact) and (Window.NewFormScaleFactor or 0.85) or 1
		local safeScale = math.clamp(baseScale * mult, 0.3, 2)
		Config.WindUI.UIScale = safeScale
		Creator.UIScale = safeScale
		if instant then
			Config.WindUI.UIScaleObj.Scale = safeScale
		else
			Tween(Config.WindUI.UIScaleObj, 0.22, { Scale = safeScale }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
		task.defer(function()
			updateTopbarCenterLayout(false)
		end)
		return Window
	end

	function Window:SetToTheCenter()
		local yTarget = getNewFormCenterScaleY(Window.LayoutMode == "NewForm")
		Tween(
			Window.UIElements.Main,
			0.45,
			{ Position = UDim2.new(0.5, 0, yTarget, 0) },
			Enum.EasingStyle.Quint,
			Enum.EasingDirection.Out
		):Play()
		return Window
	end

	function Window:SetCurrentConfig(ConfigModule)
		Window.CurrentConfig = ConfigModule
	end

	function Window:MarkConfigDirty(element)
		if Window.Destroyed then
			return
		end
		if Window.CurrentConfig and Window.CurrentConfig.AutoSave and Window.CurrentConfig.ScheduleAutoSave then
			if not element or not element.Flag or (Window.CurrentConfig.Elements and Window.CurrentConfig.Elements[element.Flag]) then
				Window.CurrentConfig:ScheduleAutoSave()
			end
		end
	end

	do
		local Margin = 40
		local cameraViewportConn = nil

		local function applyAutoScale(instant)
			if Window.Destroyed or Window.IsFullscreen or not Window.AutoScale then
				return
			end
			local cam = workspace.CurrentCamera
			if not cam then
				return
			end
			local ViewportSize = cam.ViewportSize
			local WindowSize = Vector2.new(Window.Size.X.Offset, Window.Size.Y.Offset)
			if WindowSize.X <= 0 or WindowSize.Y <= 0 then
				return
			end

			local isCompact = isTouchOnly or ViewportSize.X <= 900 or ViewportSize.Y <= 480
			local topInset = 0
			local okInset, insetTopLeft = pcall(function()
				return GuiService:GetGuiInset()
			end)
			if okInset and typeof(insetTopLeft) == "Vector2" then
				topInset = insetTopLeft.Y
			end

			local MarginX = isCompact and 12 or Margin
			local MarginY = isCompact and (12 + math.floor(topInset * 0.5)) or ((Window.LayoutMode == "NewForm") and 54 or Margin)
			local AvailableWidth = ViewportSize.X - (MarginX * 2)
			local AvailableHeight = ViewportSize.Y - (MarginY * 2)

			local ScaleX = AvailableWidth / WindowSize.X
			local ScaleY = AvailableHeight / WindowSize.Y

			local RequiredScale = math.min(ScaleX, ScaleY)
			local FinalScale = math.clamp(RequiredScale, 0.3, 1.0)

			local CurrentBase = Window._BaseUIScale or 1
			local targetMult = (Window.LayoutMode == "NewForm" and not isCompact) and (Window.NewFormScaleFactor or 0.85) or 1
			if math.abs(FinalScale - CurrentBase) > 0.05 or math.abs((Window:GetUIScale() or 1) - FinalScale * targetMult) > 0.02 then
				Window:SetUIScale(FinalScale, instant == true)
			end
		end

		local function bindCameraViewport()
			if cameraViewportConn then
				cameraViewportConn:Disconnect()
				cameraViewportConn = nil
			end
			local cam = workspace.CurrentCamera
			if cam then
				CurrentCamera = cam
				cameraViewportConn = Creator.AddSignal(cam:GetPropertyChangedSignal("ViewportSize"), function()
					applyAutoScale(false)
				end)
			end
			applyAutoScale(true)
		end

		Creator.AddSignal(workspace:GetPropertyChangedSignal("CurrentCamera"), bindCameraViewport)
		Creator.AddSignal(Window.UIElements.Main.Destroying, function()
			if cameraViewportConn then
				cameraViewportConn:Disconnect()
				cameraViewportConn = nil
			end
		end)
		bindCameraViewport()
	end

	if Window.OpenButtonMain then
		if Window.OpenButtonMain.OnRestore then
			Window.OpenButtonMain:OnRestore(function()
				Window:Open()
			end)
		end
		if Window.OpenButtonMain.OnSearch then
			Window.OpenButtonMain:OnSearch(function()
				Window:Open()
				task.delay(0.18, function()
					if Window.OpenSearch then
						Window:OpenSearch()
					end
				end)
			end)
		end
	end

	Creator.AddSignal(UserInputService.InputBegan, function(input, isProcessed)
		if isProcessed or Window.WorkspaceSuspended or Window.Destroyed then
			return
		end

		if Window.ToggleKey then
			if input.KeyCode == Window.ToggleKey then
				Window:Toggle()
			end
		end
	end)

	task.spawn(function()
		--task.wait(1.38583)
		Window:Open()
	end)

	function Window:EditOpenButton(OpenButtonConfig)
		return Window.OpenButtonMain:Edit(OpenButtonConfig)
	end

	if Window.OpenButton and typeof(Window.OpenButton) == "table" then
		Window:EditOpenButton(Window.OpenButton)
	end

	local TabModuleMain = require("./Tab")
	local SectionModule = require("./Section")
	local TabModule = TabModuleMain.Init(Window, Config.WindUI, Config.WindUI.TooltipGui)
	TabModule:OnChange(function(t)
		Window.CurrentTab = t
		WorkspaceManager:Refresh()
	end)

	Window.TabModule = TabModule
	Window.NavBar = require("./NavBar").New(Window, Config.WindUI, Window.NavBarConfig)

	function Window:Tab(TabConfig)
		TabConfig.Parent = Window.UIElements.SideBar.Frame
		return TabModule.New(TabConfig, Config.WindUI.UIScale)
	end

	function Window:SelectTab(Tab)
		TabModule:SelectTab(Tab)
	end

	function Window:Section(SectionConfig)
		return SectionModule.New(
			SectionConfig,
			Window.UIElements.SideBar.Frame,
			Window.Folder,
			Config.WindUI.UIScale,
			Window
		)
	end

	function Window:IsResizable(v)
		Window.Resizable = v
		Window.CanResize = v
	end

	function Window:SetPanelBackground(v)
		if typeof(v) == "boolean" then
			Window.HidePanelBackground = not v

			Window.UIElements.MainBar.Background.Visible = v

			if TabModule then
				local pad = v and 18 or 12
				for _, Container in next, TabModule.Containers do
					Container.ScrollingFrame.UIPadding.PaddingTop = UDim.new(0, pad)
					Container.ScrollingFrame.UIPadding.PaddingLeft = UDim.new(0, pad)
					Container.ScrollingFrame.UIPadding.PaddingRight = UDim.new(0, pad)
					Container.ScrollingFrame.UIPadding.PaddingBottom = UDim.new(0, pad)
				end
			end
		end
	end

	function Window:Divider()
		local isCompact = (Window.SidebarMode == "IconOnly") and not Window.SidebarCollapsed
		local Divider = New("Frame", {
			Size = isCompact and UDim2.fromOffset(26, 1) or UDim2.new(1, 0, 0, 1),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			ThemeTag = {
				BackgroundColor3 = Window.IsMacOS and "WindowDivider" or "Text",
				BackgroundTransparency = Window.IsMacOS and "WindowDividerTransparency" or nil,
			},
			BackgroundTransparency = Window.IsMacOS and nil or 0.9,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})
		local MainDivider = New("Frame", {
			Name = "SidebarDivider",
			Parent = Window.UIElements.SideBar.Frame,
			Size = isCompact and UDim2.new(1, 0, 0, 12) or UDim2.new(1, -7, 0, 5),
			BackgroundTransparency = 1,
		}, {
			Divider,
		})

		table.insert(Window.SidebarDividers, {
			Container = MainDivider,
			Line = Divider,
		})

		return MainDivider
	end

	local DialogModule = require("./Dialog")
	function Window:Dialog(DialogConfig)
		local DialogTable = {
			Title = DialogConfig.Title or "Dialog",
			Width = DialogConfig.Width or 320,
			Content = DialogConfig.Content,
			Buttons = DialogConfig.Buttons or {},

			TextPadding = 14,
		}
		local Dialog = DialogModule.Create(false, "Dialog", Window, Config.WindUI, Window.UIElements.Main.Main)

		Dialog.UIElements.Main.Size = UDim2.new(0, DialogTable.Width, 0, 0)

		local DialogTopColFrame = New("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = "Y",
			BackgroundTransparency = 1,
			Parent = Dialog.UIElements.Main,
		}, {
			New("UIListLayout", {
				FillDirection = "Vertical",
				Padding = UDim.new(0, 8),
			}),
		})

		local DialogTopRowFrame = New("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = "Y",
			BackgroundTransparency = 1,
			Parent = DialogTopColFrame,
		}, {
			New("UIListLayout", {
				FillDirection = "Horizontal",
				Padding = UDim.new(0, Dialog.UIPadding),
				VerticalAlignment = "Center",
			}),
			New("UIPadding", {
				PaddingTop = UDim.new(0, DialogTable.TextPadding / 2),
				PaddingLeft = UDim.new(0, DialogTable.TextPadding / 2),
				PaddingRight = UDim.new(0, DialogTable.TextPadding / 2),
			}),
		})

		local Icon
		if DialogConfig.Icon then
			Icon = Creator.Image(
				DialogConfig.Icon,
				DialogTable.Title .. ":" .. DialogConfig.Icon,
				0,
				Window.Folder or "Temp",
				"Dialog",
				true,
				DialogConfig.IconThemed
			)
			Icon.Size = UDim2.new(0, 22, 0, 22)
			Icon.Parent = DialogTopRowFrame
		end

		Dialog.UIElements.UIListLayout = New("UIListLayout", {
			Padding = UDim.new(0, 14),
			FillDirection = "Vertical",
			HorizontalAlignment = "Left",
			Parent = Dialog.UIElements.Main,
		})

		New("UISizeConstraint", {
			MinSize = Vector2.new(180, 20),
			MaxSize = Vector2.new(400, math.huge),
			Parent = Dialog.UIElements.Main,
		})

		Dialog.UIElements.Title = New("TextLabel", {
			Text = DialogTable.Title,
			TextSize = Window.IsMacOS and 16 or 20,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			TextXAlignment = "Left",
			TextWrapped = true,
			RichText = true,
			Size = UDim2.new(1, Icon and -26 - Dialog.UIPadding or 0, 0, 0),
			AutomaticSize = "Y",
			ThemeTag = {
				TextColor3 = "Text",
			},
			BackgroundTransparency = 1,
			Parent = DialogTopRowFrame,
		})
		if DialogTable.Content then
			local Content = New("TextLabel", {
				Text = DialogTable.Content,
				TextSize = Window.IsMacOS and 13 or 18,
				TextTransparency = 0.4,
				TextWrapped = true,
				RichText = true,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				TextXAlignment = "Left",
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = "Y",
				LayoutOrder = 2,
				ThemeTag = {
					TextColor3 = "Text",
				},
				BackgroundTransparency = 1,
				Parent = DialogTopColFrame,
			}, {
				New("UIPadding", {
					PaddingLeft = UDim.new(0, DialogTable.TextPadding / 2),
					PaddingRight = UDim.new(0, DialogTable.TextPadding / 2),
					PaddingBottom = UDim.new(0, DialogTable.TextPadding / 2),
				}),
			})
		end

		local ButtonsLayout = New("UIListLayout", {
			Padding = UDim.new(0, 6),
			FillDirection = "Horizontal",
			HorizontalAlignment = "Center",
			HorizontalFlex = "Fill",
		})

		local ButtonsContent = New("Frame", {
			Size = UDim2.new(1, 0, 0, 36),
			AutomaticSize = "None",
			BackgroundTransparency = 1,
			Parent = Dialog.UIElements.Main,
			LayoutOrder = 4,
		}, {
			ButtonsLayout,
		})

		local Buttons = {}

		for _, Button in next, DialogTable.Buttons do
			local ButtonFrame =
				CreateButton(Button.Title, Button.Icon, Button.Callback, Button.Variant, ButtonsContent, Dialog, true)
			table.insert(Buttons, ButtonFrame)
			ButtonFrame.Size = UDim2.new(1, 0, 1, 0)
		end

		Dialog.UIElements.ContentColumn = DialogTopColFrame
		Dialog:Open()

		return Dialog
	end

	function Window:Prompt(PromptConfig)
		PromptConfig = typeof(PromptConfig) == "table" and PromptConfig or {}
		local currentValue = tostring(PromptConfig.Value or "")
		local CreateInput = require("../ui/Input").New

		local dialog = Window:Dialog({
			Title = PromptConfig.Title or "Input",
			Content = PromptConfig.Content,
			Icon = PromptConfig.Icon,
			IconThemed = PromptConfig.IconThemed,
			Width = PromptConfig.Width or 340,
			Buttons = {
				{
					Title = PromptConfig.CancelText or "Cancel",
					Variant = "Secondary",
					Callback = function()
						if PromptConfig.CancelCallback then
							Creator.SafeCallback(PromptConfig.CancelCallback)
						end
					end,
				},
				{
					Title = PromptConfig.ConfirmText or "Confirm",
					Variant = "Primary",
					Callback = function()
						if PromptConfig.Callback then
							Creator.SafeCallback(PromptConfig.Callback, currentValue)
						end
					end,
				},
			},
		})

		if dialog and dialog.UIElements and dialog.UIElements.ContentColumn then
			local inputFrame = CreateInput(
				PromptConfig.Placeholder or "Enter value...",
				PromptConfig.InputIcon or false,
				dialog.UIElements.ContentColumn,
				PromptConfig.Type or "Input",
				function(val)
					currentValue = val
				end,
				true,
				10,
				PromptConfig.ClearTextOnFocus or false,
				false,
				{
					Masked = PromptConfig.Masked == true,
					ClearButton = PromptConfig.ClearButton ~= false,
				}
			)
			inputFrame.LayoutOrder = 3
			inputFrame.Size = UDim2.new(1, 0, 0, PromptConfig.Type == "Textarea" and 110 or 40)
			if currentValue ~= "" then
				inputFrame.Frame.Frame.TextBox.Text = currentValue
			end
		end

		return dialog
	end

	function Window:CreateSettingsTab(SettingsConfig)
		return require("./SettingsTab").Create(Window, Config.WindUI, SettingsConfig)
	end

	local ClickedClose = false

	function Window:_RequestDestroy()
		if not ClickedClose then
			if not Window.IgnoreAlerts then
				ClickedClose = true
				Window:Dialog({
					Title = "Close Window",
					Content = "Do you want to close this window? You will not be able to open it again.",
					Buttons = {
						{
							Title = "Cancel",
							Callback = function()
								ClickedClose = false
							end,
							Variant = "Secondary",
						},
						{
							Title = "Close Window",
							Callback = function()
								ClickedClose = false
								Window:Destroy()
							end,
							Variant = "Destructive",
						},
					},
				})
			else
				Window:Destroy()
			end
		end
	end

	Window:CreateTopbarButton("Close", "x", function()
		Window:_RequestDestroy()
	end, (Window.Topbar.ButtonsType == "Default" and 999 or 997), nil, Color3.fromHex("#FF5F57"))

	function Window:Tag(TagConfig)
		hasCenterTags = true
		TagConfig.Window = Window
		local created = Tag:New(TagConfig, Window.UIElements.Main.Main.Topbar.Center.Holder)
		table.insert(Window._Tags, {
			Title = TagConfig.Title or "Tag",
			Icon = TagConfig.Icon,
			Color = TagConfig.Color,
			Tag = created,
		})
		if Window.NavBar and Window.NavBar.RefreshHubInfo then
			Window.NavBar:RefreshHubInfo()
		end
		updateTopbarCenterLayout(false)
		task.defer(function()
			if not Window.Destroyed then
				updateTopbarCenterLayout(false)
			end
		end)
		return created
	end

	local CurResizeInput = Config.WindUI.GenerateGUID()
	local isResizing = false
	local initialSize = nil
	local initialInputPosition = nil

	local function startResizing(input)
		if Window.CanResize then
			isResizing = true
			FullScreenIcon.Active = true
			initialSize = Window.UIElements.Main.Size
			initialInputPosition = input.Position
			Tween(ResizeHandle.ImageLabel, 0.1, { ImageTransparency = 0.35 }):Play()

			Creator.AddSignal(input.Changed, function()
				if input.UserInputState == Enum.UserInputState.End then
					if Config.WindUI.CurrentInput and Config.WindUI.CurrentInput ~= CurResizeInput then
						return
					end

					Config.WindUI.CurrentInput = nil

					isResizing = false
					FullScreenIcon.Active = false
					Tween(ResizeHandle.ImageLabel, 0.17, { ImageTransparency = 0.8 }):Play()
				end
			end)
		end
	end

	Creator.AddSignal(ResizeHandle.InputBegan, function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			if Config.WindUI.CurrentInput and Config.WindUI.CurrentInput ~= CurResizeInput then
				return
			end
			Config.WindUI.CurrentInput = CurResizeInput

			if Window.CanResize then
				startResizing(input)
			end
		end
	end)

	Creator.AddSignal(UserInputService.InputChanged, function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch
		then
			if isResizing and Window.CanResize and initialSize and initialInputPosition then
				local scale = math.max(Config.WindUI.UIScale or 1, 0.1)
				local delta = (input.Position - initialInputPosition) / scale
				local newSize = UDim2.new(0, initialSize.X.Offset + delta.X * 2, 0, initialSize.Y.Offset + delta.Y * 2)

				newSize = UDim2.new(
					newSize.X.Scale,
					math.clamp(newSize.X.Offset, Window.MinSize.X, Window.MaxSize.X),
					newSize.Y.Scale,
					math.clamp(newSize.Y.Offset, Window.MinSize.Y, Window.MaxSize.Y)
				)

				Tween(Window.UIElements.Main, 0.08, {
					Size = newSize,
				}, Enum.EasingStyle.Quad, Enum.EasingDirection.Out):Play()

				Window.Size = newSize
			end
		end
	end)

	Creator.AddSignal(ResizeHandle.MouseEnter, function()
		if Config.WindUI.CurrentInput and Config.WindUI.CurrentInput ~= CurResizeInput then
			return
		end
		if not isResizing then
			Tween(ResizeHandle.ImageLabel, 0.1, { ImageTransparency = 0.35 }):Play()
		end
	end)
	Creator.AddSignal(ResizeHandle.MouseLeave, function()
		if Config.WindUI.CurrentInput and Config.WindUI.CurrentInput ~= CurResizeInput then
			return
		end
		if not isResizing then
			Tween(ResizeHandle.ImageLabel, 0.17, { ImageTransparency = 0.8 }):Play()
		end
	end)

	-- / Double click /

	local LastUpTime = 0
	local DoubleClickWindow = 0.4
	local InitialPosition = nil
	local ClickCount = 0

	local function onDoubleClick()
		Window:SetToTheCenter()
	end

	Creator.AddSignal(BottomDragFrame.Frame.MouseButton1Up, function()
		local currentTime = tick()
		local currentPosition = Window.Position

		ClickCount = ClickCount + 1

		if ClickCount == 1 then
			LastUpTime = currentTime
			InitialPosition = currentPosition

			task.spawn(function()
				task.wait(DoubleClickWindow)
				if ClickCount == 1 then
					ClickCount = 0
					InitialPosition = nil
				end
			end)
		elseif ClickCount == 2 then
			if currentTime - LastUpTime <= DoubleClickWindow and currentPosition == InitialPosition then
				onDoubleClick()
			end

			ClickCount = 0
			InitialPosition = nil
			LastUpTime = 0
		else
			ClickCount = 1
			LastUpTime = currentTime
			InitialPosition = currentPosition
		end
	end)

	-- / Search Bar (macOS Spotlight — universal in NewForm & Classic + Cross-Workspace jump) /

	local openSearchOverlay = nil
	local closeSearchOverlay = nil
	local activeSearchBar = nil
	local searchEnabled = (Config.DisableSearch ~= true) and (Config.Search ~= false)

	if searchEnabled then
		local SearchBar = require("../search/Init")
		local IsOpen = false

		closeSearchOverlay = function(instant)
			if activeSearchBar then
				local inst = activeSearchBar
				activeSearchBar = nil
				IsOpen = false
				inst:Close(instant ~= true)
			else
				IsOpen = false
			end
			if Window.NavBar and Window.NavBar.RefreshUtilityState then
				Window.NavBar:RefreshUtilityState()
			end
		end

		openSearchOverlay = function()
			if IsOpen or Window.Destroyed or Window.WorkspaceSuspended then
				return
			end
			if WorkspaceManager and WorkspaceManager.IsOpen then
				WorkspaceManager:Close(false)
			end
			if Window.NavBar and Window.NavBar.HubInfoOpen and Window.NavBar.HideHubInfo then
				Window.NavBar:HideHubInfo(false)
			end

			IsOpen = true
			Window.CanResize = false

			activeSearchBar = SearchBar.new(Window.TabModule, Window.Parent or Window.UIElements.Main, function()
				IsOpen = false
				activeSearchBar = nil
				if Window.Resizable and not Window.IsFullscreen then
					Window.CanResize = true
				end
				if Window.NavBar and Window.NavBar.RefreshUtilityState then
					Window.NavBar:RefreshUtilityState()
				end
			end, {
				Window = Window,
				WorkspaceManager = WorkspaceManager,
			})

			if Window.NavBar and Window.NavBar.RefreshUtilityState then
				Window.NavBar:RefreshUtilityState()
			end
		end

		Creator.AddSignal(UserInputService.InputBegan, function(input, isProcessed)
			if Window.Destroyed or Window.WorkspaceSuspended or Window.Closed then
				return
			end
			if input.KeyCode == Enum.KeyCode.K then
				local ctrlHeld = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
					or UserInputService:IsKeyDown(Enum.KeyCode.RightControl)
					or UserInputService:IsKeyDown(Enum.KeyCode.LeftSuper)
					or UserInputService:IsKeyDown(Enum.KeyCode.RightSuper)
				if ctrlHeld then
					local focused = UserInputService:GetFocusedTextBox()
					if focused and not IsOpen then
						return
					end
					if IsOpen then
						closeSearchOverlay(false)
					elseif not isProcessed then
						openSearchOverlay()
					end
				end
			end
		end)

		if not Window.HideSearchBar then
			local SearchLabel = CreateLabel("Search", "search", Window.UIElements.SideBarContainer, true, Window.IsMacOS and 8 or 10)
			SearchLabel.Size = UDim2.new(1, Window.IsMacOS and -16 or (-Window.UIPadding / 2), 0, Window.IsMacOS and 32 or 39)
			SearchLabel.Position = UDim2.new(0, Window.IsMacOS and 8 or (Window.UIPadding / 2), 0, Window.IsMacOS and 4 or 0)
			SearchLabel.Visible = (Window.LayoutMode ~= "NewForm") and (not Window.SidebarCollapsed)
			Window._SearchLabel = SearchLabel

			Creator.AddSignal(SearchLabel.MouseButton1Click, openSearchOverlay)
		end
	end

	function Window:OpenSearch()
		if openSearchOverlay then
			openSearchOverlay()
		end
	end

	function Window:CloseSearch(instant)
		if closeSearchOverlay then
			closeSearchOverlay(instant)
		end
	end

	function Window:ToggleSearch()
		if activeSearchBar and activeSearchBar.IsOpen then
			Window:CloseSearch(false)
			return false
		elseif openSearchOverlay then
			openSearchOverlay()
			return true
		end
		return false
	end

	function Window:IsSearchOpen()
		return (activeSearchBar ~= nil and activeSearchBar.IsOpen == true)
	end

	function Window:SearchElements(query, opts)
		local o = typeof(opts) == "table" and opts or {}
		if o.Window == nil then
			o.Window = Window
		end
		return WorkspaceManager:Search(query, o)
	end

	if Window.LayoutMode == "NewForm" then
		Window:SetLayoutMode("NewForm", false)
	elseif Window.SidebarMode == "IconOnly" and Window._ApplySidebarLayout then
		Window._ApplySidebarLayout(false)
	end

	-- / Keybind Menu /

	function Window:GetKeybinds()
		return Window.Keybinds
	end

	function Window:CreateKeybindMenu(menuCfg)
		if Window.KeybindMenu and not Window.KeybindMenu.Destroyed then
			Window.KeybindMenu:Refresh()
			return Window.KeybindMenu
		end
		local KeybindMenuMod = require("./KeybindMenu")
		local cfg = typeof(menuCfg) == "table" and menuCfg
			or (typeof(Window.KeybindMenuConfig) == "table" and Window.KeybindMenuConfig or {})
		Window.KeybindMenu = KeybindMenuMod.New(Window, Config.WindUI, cfg)
		return Window.KeybindMenu
	end

	function Window:UpdateKeybindMenu()
		if Window.KeybindMenu and not Window.KeybindMenu.Destroyed and Window.KeybindMenu.Refresh then
			Window.KeybindMenu:Refresh()
		end
	end

	function Window:SetKeybindMenuVisible(visible)
		if visible and (not Window.KeybindMenu or Window.KeybindMenu.Destroyed) then
			Window:CreateKeybindMenu({ Visible = true })
		end
		if Window.KeybindMenu and not Window.KeybindMenu.Destroyed then
			Window.KeybindMenu:SetVisible(visible and true or false)
		end
		if Window.NavBar and Window.NavBar.RefreshUtilityState then
			Window.NavBar:RefreshUtilityState()
		end
		return Window.KeybindMenu
	end

	function Window:ToggleKeybindMenu()
		if not Window.KeybindMenu or Window.KeybindMenu.Destroyed then
			Window:CreateKeybindMenu({ Visible = true })
			if Window.NavBar and Window.NavBar.RefreshUtilityState then
				Window.NavBar:RefreshUtilityState()
			end
			return true
		end
		local res = Window.KeybindMenu:Toggle()
		if Window.NavBar and Window.NavBar.RefreshUtilityState then
			Window.NavBar:RefreshUtilityState()
		end
		return res
	end

	function Window:ResetAllKeybinds()
		for _, kb in ipairs(Window.Keybinds) do
			if kb and kb.Reset then
				kb:Reset()
			elseif kb and kb.Clear then
				kb:Clear()
			end
		end
		Window:UpdateKeybindMenu()
	end

	if Window.KeybindMenuConfig == true or typeof(Window.KeybindMenuConfig) == "table" then
		local kmCfg = typeof(Window.KeybindMenuConfig) == "table" and Window.KeybindMenuConfig or { Visible = true }
		if kmCfg.Enabled ~= false then
			Window:CreateKeybindMenu(kmCfg)
		end
	end

	-- / Virtual Desktop / Workspace Switcher API /

	function Window:OpenWorkspaceSwitcher(animate)
		return WorkspaceManager:Open(animate)
	end

	function Window:CloseWorkspaceSwitcher(animate)
		return WorkspaceManager:Close(animate)
	end

	function Window:ToggleWorkspaceSwitcher(animate)
		return WorkspaceManager:Toggle(animate)
	end

	function Window:SwitchWorkspace(idOrTitle, animate)
		return WorkspaceManager:SwitchTo(idOrTitle, animate)
	end

	function Window:GetWorkspaces()
		return WorkspaceManager:GetWorkspaces()
	end

	function Window:GetWorkspaceCount()
		return WorkspaceManager:GetCount()
	end

	function Window:IsWorkspaceSwitcherOpen()
		return WorkspaceManager.IsOpen == true
	end

	if Window.Topbar.ButtonsType ~= "Default" then
		if Window.Topbar.KeybindButton ~= false then
			Window:AddToolbarButton({
				Name = "KeybindMenu",
				Icon = "command",
				LayoutOrder = 1,
				Callback = function()
					Window:ToggleWorkspaceSwitcher()
				end,
			})
		end
		if openSearchOverlay and Window.Topbar.SearchButton ~= false then
			Window:AddToolbarButton({
				Name = "SpotlightSearch",
				Icon = "search",
				LayoutOrder = 2,
				Callback = function()
					Window:ToggleSearch()
				end,
			})
		end
	end

	-- / Background Image Runtime API /

	function Window:SetBackgroundImage(imageSource, transparency)
		Window.Background = imageSource
		if transparency ~= nil then
			Window.BackgroundImageTransparency = math.clamp(tonumber(transparency) or 0, 0, 1)
		end
		if BGImage and not BGImage:IsA("VideoFrame") then
			if typeof(imageSource) == "string" and imageSource ~= "" then
				loadAsyncBgImageToLabel(BGImage, imageSource, Window.BackgroundImageTransparency)
			else
				BGImage.Image = ""
				BGImage.ImageTransparency = 1
			end
		end
		WorkspaceManager:Refresh()
		return Window
	end

	function Window:SetBackgroundImageTransparency(transparency)
		Window.BackgroundImageTransparency = math.clamp(tonumber(transparency) or 0, 0, 1)
		if BGImage and not BGImage:IsA("VideoFrame") and BGImage.Image ~= "" then
			Tween(BGImage, 0.24, { ImageTransparency = Window.BackgroundImageTransparency }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
		return Window
	end

	-- / Welcome Tab (iPadOS "hello" Stroke Animation + Full-Bleed Background + Hidden Topbar keeping 3 buttons) /

	function Window:CreateWelcomeTab(welcomeCfg)
		if Window.WelcomeTab then
			return Window.WelcomeTab
		end
		local cfg = typeof(welcomeCfg) == "table" and welcomeCfg
			or (typeof(Window.WelcomeConfig) == "table" and Window.WelcomeConfig or {})
		local WelcomeMod = require("./WelcomeTab")
		Window.WelcomeTab = WelcomeMod.Create(Window, Config.WindUI, cfg)
		return Window.WelcomeTab
	end

	function Window:ShowWelcome()
		if not Window.WelcomeTab then
			Window:CreateWelcomeTab()
		end
		if Window.WelcomeTab and Window.WelcomeTab.Select then
			Window.WelcomeTab:Select()
		end
		return Window.WelcomeTab
	end

	-- Auto-create & land on Welcome Tab on first UI load (disable anytime via Welcome = false)
	local welcomeDisabled = (Window.WelcomeConfig == false)
		or (typeof(Window.WelcomeConfig) == "table" and Window.WelcomeConfig.Enabled == false)
	if not welcomeDisabled then
		local wTab = Window:CreateWelcomeTab(Window.WelcomeConfig)
		if wTab and wTab.Select then
			wTab:Select()
			if wTab._HideTopbarOnSelect ~= false then
				Window:_SetWelcomeChrome(true, false)
			end
		end
	end

	-- / TopBar Edit /

	function Window:DisableTopbarButtons(btns)
		for _, b in next, btns do
			for _, i in next, Window.TopBarButtons do
				if i.Name == b then
					i.Object.Visible = false
				end
			end
			for _, t in next, Window.ToolbarButtons do
				if t.Name == b then
					t.Object.Visible = false
				end
			end
			if SidebarToggleBtn and b == "SidebarToggle" then
				SidebarToggleBtn.Visible = false
			end
		end
	end

	function Window:SetToggleStyle(style)
		return ToggleUI.SetGlobalStyle(style)
	end

	function Window:GetToggleStyle()
		return ToggleUI.GetGlobalStyle()
	end

	function Window:SetCustomCursor(enabledOrConfig)
		local mgr = CursorModule.Get()
		if typeof(enabledOrConfig) == "table" then
			mgr:Configure(enabledOrConfig)
			return mgr:IsEnabled()
		end
		return mgr:SetEnabled(enabledOrConfig)
	end

	function Window:GetCustomCursor()
		return CursorModule.Get():IsEnabled()
	end

	function Window:SetCursorPreset(preset)
		return CursorModule.Get():SetPreset(preset)
	end

	function Window:SetCursorImage(imageOrUrl, hotspotX, hotspotY)
		return CursorModule.Get():SetImage(imageOrUrl, hotspotX, hotspotY)
	end

	function Window:SetCursorSize(px)
		return CursorModule.Get():SetSize(px)
	end

	function Window:SetCursorColor(col)
		return CursorModule.Get():SetColor(col)
	end

	function Window:SetCursorOnlyOverUI(onlyOver)
		return CursorModule.Get():SetOnlyOverUI(onlyOver)
	end

	if Config.ToggleStyle then
		ToggleUI.SetGlobalStyle(Config.ToggleStyle)
	end

	CursorModule.Get():RegisterWindow(Window)
	if Config.Cursor ~= nil then
		CursorModule.Get():Configure(Config.Cursor)
	elseif Config.CustomCursor ~= nil then
		CursorModule.Get():Configure(Config.CustomCursor)
	end

	-- Register this Hub into the cross-script WorkspaceManager (solo-active virtual desktop)
	WorkspaceManager:Register(Window, Config.WindUI, Creator, Config.Workspace)
	Window._WorkspaceUnsub = WorkspaceManager:Subscribe(function()
		if not Window.Destroyed and not Window.WorkspaceSuspended and Window.NavBar and Window.NavBar.RefreshUtilityState then
			Window.NavBar:RefreshUtilityState()
		end
	end)
	if Window.NavBar and Window.NavBar.RefreshUtilityState then
		Window.NavBar:RefreshUtilityState()
	end

	task.defer(function()
		if not Window.Destroyed then
			updateTopbarCenterLayout(false)
		end
	end)

	return Window
end
