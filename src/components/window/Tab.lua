local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Players = cloneref(game:GetService("Players"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local Mouse = Players.LocalPlayer and Players.LocalPlayer:GetMouse() or nil

local Creator = require("../../modules/Creator")
local New = Creator.New

local CreateToolTip = require("../ui/Tooltip").New
local CreateScrollSlider = require("../ui/ScrollSlider").New

local Window = nil
local WindUI = nil

local TabModule = {
	Tabs = {},
	Containers = {},
	SelectedTab = nil,
	TabCount = 0,
	ToolTipParent = nil,
	TabHighlight = nil,

	OnChangeFunc = function(v) end,
}

function TabModule.Init(WindowTable, WindUITable, ToolTipParent, TabHighlight)
	Window = WindowTable
	WindUI = WindUITable
	TabModule.ToolTipParent = ToolTipParent
	TabModule.TabHighlight = TabHighlight
	return TabModule
end

local function syncTabGradient(tabObj)
	local mainBtn = tabObj and tabObj.UIElements and tabObj.UIElements.Main
	if not mainBtn then
		return
	end
	local grad = mainBtn:FindFirstChild("ActivePillGradient")
	if not grad then
		return
	end
	local isActive = (tabObj.Selected == true)
	local hasLibGrad = mainBtn:FindFirstChild("LibraryGradient") ~= nil
	grad.Enabled = isActive and (not hasLibGrad)
	if grad.Enabled then
		local dark = if Creator.IsThemeDark then Creator.IsThemeDark(Creator.Theme) else true
		if dark then
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(221, 232, 255)),
			})
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 0.14),
			})
		else
			grad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(239, 244, 255)),
			})
			grad.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 0.08),
			})
		end
	end
end

function TabModule.New(Config, UIScale)
	local isMac = Window and Window.IsMacOS == true
	local Tab = {
		__type = "Tab",
		Title = Config.Title or "Tab",
		Desc = Config.Desc,
		Icon = Config.Icon,
		IconColor = Config.IconColor,
		IconShape = Config.IconShape,
		IconThemed = Config.IconThemed,
		Locked = Config.Locked,
		ShowTabTitle = Config.ShowTabTitle,
		TabTitleAlign = Config.TabTitleAlign or "Left",
		CustomEmptyPage = (Config.CustomEmptyPage and next(Config.CustomEmptyPage) ~= nil) and Config.CustomEmptyPage
			or {
				Icon = Creator.Icon("sfsymbols:tray") and "sfsymbols:tray" or "inbox",
				IconSize = 36,
				Title = "This tab is Empty",
				Desc = nil,
			},
		Border = Config.Border,
		_IsSettingsTab = Config._IsSettingsTab == true,
		_IsWelcomeTab = Config._IsWelcomeTab == true,
		_HideInNavBar = Config._HideInNavBar == true,
		Selected = false,
		Index = nil,
		Parent = Config.Parent,
		UIElements = {},
		Elements = {},
		ContainerFrame = nil,
		UICorner = isMac and 8 or (Window.UICorner - (Window.UIPadding / 2)),

		Gap = Window.NewElements and (isMac and 2 or 1) or 6,

		TabPaddingX = isMac and 9 or (4 + (Window.UIPadding / 2)),
		TabPaddingY = isMac and 7 or (3 + (Window.UIPadding / 2)),
		TitlePaddingY = 0,
	}

	if Tab.IconShape then
		Tab.TabPaddingX = 2 + (Window.UIPadding / 4)
		Tab.TabPaddingY = 2 + (Window.UIPadding / 4)
		Tab.TitlePaddingY = 2 + (Window.UIPadding / 4)
	end

	TabModule.TabCount = TabModule.TabCount + 1

	local TabIndex = TabModule.TabCount
	Tab.Index = TabIndex

	Tab.UIElements.Main = Creator.NewRoundFrame(Tab.UICorner, "Squircle", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, isMac and 0 or -7, 0, 32),
		AutomaticSize = "None",
		Parent = Config.Parent,
		ThemeTag = {
			ImageColor3 = "TabBackground",
		},
		ImageTransparency = 1,
	}, {
		New("UIGradient", {
			Name = "ActivePillGradient",
			Rotation = 90,
			Enabled = false,
		}),
		Creator.NewRoundFrame(Tab.UICorner - 1, "Glass-1.4", {
			Size = UDim2.fromScale(1, 1),
			ThemeTag = {
				ImageColor3 = "TabBorder",
			},
			AnchorPoint = Vector2.new(0, 0),
			Position = UDim2.new(0, 0, 0, 0),
			ImageTransparency = 1, -- .7
			Name = "Outline",
		}),
		Creator.NewRoundFrame(Tab.UICorner, "Squircle", {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = "Y",
			ThemeTag = {
				ImageColor3 = "Text",
			},
			ImageTransparency = 1, -- .95
			Name = "Frame",
		}, {
			New("UIListLayout", {
				SortOrder = "LayoutOrder",
				Padding = UDim.new(0, 2 + (Window.UIPadding / 2)),
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
			}),
			New("TextLabel", {
				Text = Tab.Title,
				ThemeTag = {
					TextColor3 = "TabTitle",
				},
				TextTransparency = not Tab.Locked and 0.32 or 0.7,
				TextSize = isMac and 13 or 15,
				Size = UDim2.new(1, 0, 0, 0),
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				TextWrapped = true,
				RichText = true,
				AutomaticSize = "Y",
				LayoutOrder = 2,
				TextXAlignment = "Left",
				BackgroundTransparency = 1,
			}, {
				New("UIPadding", {
					PaddingTop = UDim.new(0, Tab.TitlePaddingY),
					PaddingBottom = UDim.new(0, Tab.TitlePaddingY),
				}),
			}),
			New("UIPadding", {
				PaddingTop = UDim.new(0, Tab.TabPaddingY),
				PaddingLeft = UDim.new(0, Tab.TabPaddingX),
				PaddingRight = UDim.new(0, Tab.TabPaddingX),
				PaddingBottom = UDim.new(0, Tab.TabPaddingY),
			}),
		}),
	}, true)

	local function syncTabItemHeight()
		if Tab.IconOnly or not Tab.UIElements.Main or not Tab.UIElements.Main.Parent then
			return
		end
		local inner = Tab.UIElements.Main:FindFirstChild("Frame")
		if not inner then
			return
		end
		local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
		local h = inner.AbsoluteSize.Y / scale
		if h <= 0 then
			local minIcon = Tab.IconShape and 24 or (isMac and 15 or 16)
			local minText = (isMac and 13 or 15) + 4 + (Tab.TitlePaddingY * 2)
			h = math.max(minIcon, minText) + (Tab.TabPaddingY * 2)
		end
		local targetH = math.max(28, math.ceil(h))
		Tab.UIElements.Main.Size = UDim2.new(1, isMac and 0 or -7, 0, targetH)
	end

	Creator.AddSignal(Tab.UIElements.Main.Frame:GetPropertyChangedSignal("AbsoluteSize"), syncTabItemHeight)
	task.defer(syncTabItemHeight)

	local TextOffset = 0
	local Icon
	local Icon2
	local FallbackMonogram

	if Tab.Icon then
		Icon = Creator.Image(
			Tab.Icon,
			Tab.Icon .. ":" .. Tab.Title,
			0,
			Window.Folder,
			Tab.__type,
			Tab.IconColor and false or true,
			Tab.IconThemed,
			"TabIcon"
		)
		Icon.Size = UDim2.new(0, isMac and 15 or 16, 0, isMac and 15 or 16)
		if Tab.IconColor then
			Icon.ImageLabel.ImageColor3 = Tab.IconColor
		end
		if Tab.IconShape and Tab.IconColor then
			local _IconBG = Creator.NewRoundFrame(
				Tab.IconShape ~= "Circle" and (Tab.UICorner + 5 - (2 + (Window.UIPadding / 4))) or 9999,
				"Squircle",
				{
					Size = UDim2.new(0, 24, 0, 24),
					ImageColor3 = Tab.IconColor,
					Parent = Tab.UIElements.Main.Frame,
				},
				{
					Icon,
					Creator.NewRoundFrame(
						Tab.IconShape ~= "Circle" and (Tab.UICorner + 5 - (2 + (Window.UIPadding / 4))) or 9999,
						"Glass-1.4",
						{
							Size = UDim2.new(1, 0, 1, 0),
							ThemeTag = {
								ImageColor3 = "White",
							},
							ImageTransparency = 0,
							Name = "Outline",
						}
					),
				}
			)
			Icon.AnchorPoint = Vector2.new(0.5, 0.5)
			Icon.Position = UDim2.new(0.5, 0, 0.5, 0)
			Icon.ImageLabel.ImageTransparency = 0
			Icon.ImageLabel.ImageColor3 = Creator.GetTextColorForHSB(Tab.IconColor, 0.68)
			TextOffset = -24 - 2 - (Window.UIPadding / 2)
			Tab.UIElements.Main.Frame.TextLabel.Size = UDim2.new(1, TextOffset, 0, 0)
		else
			Icon.Parent = Tab.UIElements.Main.Frame
			Tab.UIElements.Icon = Icon
			Icon.ImageLabel.ImageTransparency = not Tab.Locked and 0.18 or 0.7
			TextOffset = -(isMac and 15 or 16) - 2 - (Window.UIPadding / 2)
			Tab.UIElements.Main.Frame.TextLabel.Size = UDim2.new(1, TextOffset, 0, 0)
		end

		Icon2 =
			Creator.Image(Tab.Icon, Tab.Icon .. ":" .. Tab.Title, 0, Window.Folder, Tab.__type, true, Tab.IconThemed)
		Icon2.Size = UDim2.new(0, 16, 0, 16)
		Icon2.ImageLabel.ImageTransparency = not Tab.Locked and 0 or 0.7
	else
		local cleanTitle = tostring(Tab.Title or "T"):gsub("<[^>]+>", "")
		local initial = string.upper(string.sub(cleanTitle, 1, 1))
		if initial == "" then
			initial = "T"
		end
		FallbackMonogram = New("TextLabel", {
			Name = "IconMonogram",
			Size = UDim2.fromOffset(20, 20),
			BackgroundTransparency = 1,
			Text = initial,
			TextSize = 13,
			TextTransparency = not Tab.Locked and 0.25 or 0.7,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			TextXAlignment = "Center",
			TextYAlignment = "Center",
			Visible = false,
			LayoutOrder = 1,
			ThemeTag = {
				TextColor3 = "TabIcon",
			},
			Parent = Tab.UIElements.Main.Frame,
		})
	end

	local containerPad = not Window.HidePanelBackground and 18 or (isMac and 14 or 10)
	local ContainerPadding = New("UIPadding", {
		PaddingTop = UDim.new(0, containerPad),
		PaddingLeft = UDim.new(0, containerPad),
		PaddingRight = UDim.new(0, containerPad),
		PaddingBottom = UDim.new(0, containerPad),
	})
	local ContainerListLayout = New("UIListLayout", {
		SortOrder = "LayoutOrder",
		Padding = UDim.new(0, Tab.Gap),
		HorizontalAlignment = "Center",
	})
	Tab.UIElements.ContainerFrame = New("ScrollingFrame", {
		Size = UDim2.new(1, 0, 1, Tab.ShowTabTitle and -((Window.UIPadding * 2.4) + 12) or 0),
		BackgroundTransparency = 1,
		ScrollBarThickness = 0,
		ElasticBehavior = "Never",
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		AutomaticCanvasSize = "Y",
		ScrollingDirection = "Y",
		ClipsDescendants = true,
	}, {
		ContainerPadding,
		ContainerListLayout,
	})

	local function applyTabPaneLayout()
		local mode = Window and Window.LayoutMode or "Classic"
		if mode == "NewForm" then
			-- MainBar already starts at Y = 30 below NewFormWindowHandle (• • •), so scrolled rows clip cleanly!
			ContainerPadding.PaddingTop = UDim.new(0, Tab.ShowTabTitle and 4 or 8)
			ContainerPadding.PaddingBottom = UDim.new(0, 24)
			ContainerPadding.PaddingLeft = UDim.new(0, 16)
			ContainerPadding.PaddingRight = UDim.new(0, 16)
			ContainerListLayout.Padding = UDim.new(0, 12)
		elseif mode == "Tahoe" then
			ContainerPadding.PaddingTop = UDim.new(0, 10)
			ContainerPadding.PaddingBottom = UDim.new(0, 16)
			ContainerPadding.PaddingLeft = UDim.new(0, 16)
			ContainerPadding.PaddingRight = UDim.new(0, 16)
			ContainerListLayout.Padding = UDim.new(0, 8)
		else
			ContainerPadding.PaddingTop = UDim.new(0, containerPad)
			ContainerPadding.PaddingBottom = UDim.new(0, containerPad)
			ContainerPadding.PaddingLeft = UDim.new(0, containerPad)
			ContainerPadding.PaddingRight = UDim.new(0, containerPad)
			ContainerListLayout.Padding = UDim.new(0, Tab.Gap)
		end
		local canvas = Tab.UIElements and Tab.UIElements.ContainerFrameCanvas
		local tabTitleFrame = canvas and canvas:FindFirstChild("TabTitle")
		local tabTitlePad = tabTitleFrame and tabTitleFrame:FindFirstChildOfClass("UIPadding")
		if tabTitlePad then
			tabTitlePad.PaddingTop = UDim.new(0, 4)
			tabTitlePad.PaddingBottom = UDim.new(0, 4)
		end
	end
	applyTabPaneLayout()
	if Window and Window.OnLayoutModeChanged then
		local disconnectTabLayout = Window:OnLayoutModeChanged(applyTabPaneLayout)
		Creator.AddSignal(Tab.UIElements.ContainerFrame.Destroying, function()
			if disconnectTabLayout then
				disconnectTabLayout()
				disconnectTabLayout = nil
			end
		end)
	end

	-- Tab.UIElements.ContainerFrame.UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	--     Tab.UIElements.ContainerFrame.CanvasSize = UDim2.new(0,0,0,Tab.UIElements.ContainerFrame.UIListLayout.AbsoluteContentSize.Y+Window.UIPadding*2)
	-- end)

	Tab.UIElements.ContainerFrameCanvas = New("Frame", {
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		Visible = false,
		Parent = Window.UIElements.MainBar,
		ZIndex = 5,
	}, {
		Tab.UIElements.ContainerFrame,
		New("Frame", {
			Size = UDim2.new(1, -14, 1, -14),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Name = "ScrollSliderHolder",
		}),
		New("Frame", {
			Size = UDim2.new(1, 0, 0, ((Window.UIPadding * 2.4) + 12)),
			BackgroundTransparency = 1,
			Visible = Tab.ShowTabTitle or false,
			Name = "TabTitle",
		}, {
			Icon2,
			New("TextLabel", {
				Text = Tab.Title,
				ThemeTag = {
					TextColor3 = "Text",
				},
				TextSize = (Window and Window.IsMacOS) and 15 or 20,
				TextTransparency = 0.1,
				Size = UDim2.new(0, 0, 1, 0),
				FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
				TextTruncate = "AtEnd",
				RichText = true,
				LayoutOrder = 2,
				TextXAlignment = "Left",
				BackgroundTransparency = 1,
				AutomaticSize = "X",
			}),
			New("UIPadding", {
				PaddingTop = UDim.new(0, 4),
				PaddingLeft = UDim.new(0, 18),
				PaddingRight = UDim.new(0, 18),
				PaddingBottom = UDim.new(0, 4),
			}),
			New("UIListLayout", {
				SortOrder = "LayoutOrder",
				Padding = UDim.new(0, 10),
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				HorizontalAlignment = Tab.TabTitleAlign,
			}),
		}),
		New("Frame", {
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundTransparency = 0.9,
			ThemeTag = {
				BackgroundColor3 = "Text",
			},
			Position = UDim2.new(0, 0, 0, ((Window.UIPadding * 2.4) + 12)),
			Visible = Tab.ShowTabTitle or false,
		}),
	})

	TabModule.Containers[TabIndex] = Tab.UIElements.ContainerFrameCanvas
	TabModule.Tabs[TabIndex] = Tab

	Tab.ContainerFrame = Tab.UIElements.ContainerFrameCanvas

	Creator.AddSignal(Tab.UIElements.Main.MouseButton1Click, function()
		if not Tab.Locked then
			TabModule:SelectTab(TabIndex)
		end
	end)

	if Window.ScrollBarEnabled then
		CreateScrollSlider(
			Tab.UIElements.ContainerFrame,
			Tab.UIElements.ContainerFrameCanvas.ScrollSliderHolder,
			Window,
			4,
			WindUI
		)
	end

	local ToolTip
	local hoverTimer
	local MouseConn
	local IsHovering = false

	-- ToolTip (shows Tab.Desc in Full mode, or Tab.Title [+ Desc] in IconOnly mode)
	if Mouse then
		Creator.AddSignal(Tab.UIElements.Main.MouseEnter, function()
			local tipText = nil
			if Tab.IconOnly then
				tipText = (Tab.Desc and Tab.Desc ~= "") and (Tab.Title .. " • " .. Tab.Desc) or Tab.Title
			elseif Tab.Desc and Tab.Desc ~= "" then
				tipText = Tab.Desc
			end
			if not tipText then
				return
			end

			IsHovering = true
			hoverTimer = task.spawn(function()
				task.wait(Tab.IconOnly and 0.2 or 0.35)
				if IsHovering and not ToolTip then
					ToolTip = CreateToolTip(tipText, TabModule.ToolTipParent, true)
					ToolTip.Container.AnchorPoint = Vector2.new(0.5, 0.5)

					local function updatePosition()
						if ToolTip and Mouse then
							if Tab.IconOnly and Tab.UIElements.Main then
								local p = Tab.UIElements.Main.AbsolutePosition
								local s = Tab.UIElements.Main.AbsoluteSize
								ToolTip.Container.AnchorPoint = Vector2.new(0, 0.5)
								ToolTip.Container.Position = UDim2.new(0, p.X + s.X + 10, 0, p.Y + s.Y * 0.5)
							else
								ToolTip.Container.AnchorPoint = Vector2.new(0.5, 0.5)
								ToolTip.Container.Position = UDim2.new(0, Mouse.X, 0, Mouse.Y - 4)
							end
						end
					end

					updatePosition()
					MouseConn = Mouse.Move:Connect(updatePosition)
					ToolTip:Open()
				end
			end)
		end)
	end

	Creator.AddSignal(Tab.UIElements.Main.MouseEnter, function()
		if not Tab.Locked and not Tab.Selected then
			Creator.SetThemeTag(Tab.UIElements.Main.Frame, {
				ImageTransparency = "TabBackgroundHoverTransparency",
				ImageColor3 = "TabBackgroundHover",
			}, 0.1)
		end
	end)
	Creator.AddSignal(Tab.UIElements.Main.MouseLeave, function()
		IsHovering = false
		if hoverTimer then
			pcall(task.cancel, hoverTimer)
			hoverTimer = nil
		end
		if MouseConn then
			MouseConn:Disconnect()
			MouseConn = nil
		end
		if ToolTip then
			ToolTip:Close()
			ToolTip = nil
		end

		if not Tab.Locked then
			Creator.SetThemeTag(Tab.UIElements.Main.Frame, {
				ImageTransparency = "TabBorderTransparency",
			}, 0.1)
		end
	end)

	function Tab:ScrollToTheElement(elemOrIndex)
		local target = typeof(elemOrIndex) == "table" and elemOrIndex or Tab.Elements[elemOrIndex]
		if not target or not target.ElementFrame then
			return Tab
		end

		local expandedAny = false
		local cursor = target._ParentTable
		local guard = 0
		while typeof(cursor) == "table" and cursor ~= Tab and guard < 8 do
			guard = guard + 1
			if cursor.__type == "Section" and cursor.Opened == false and cursor.Open then
				pcall(function()
					cursor:Open()
				end)
				expandedAny = true
			end
			cursor = cursor._ParentTable
		end

		local function performScroll()
			if not target or not target.ElementFrame or not target.ElementFrame.Parent then
				return
			end
			local container = Tab.UIElements.ContainerFrame
			if not container or not container.Parent then
				return
			end
			local scale = (Creator.GetLiveScale and Creator.GetLiveScale())
				or (Window and Window.GetUIScale and Window:GetUIScale())
				or 1
			if scale <= 0 then
				scale = 1
			end
			local paddingTop = container:FindFirstChildOfClass("UIPadding")
				and container.UIPadding.PaddingTop.Offset
				or 0
			local targetCanvasY = math.max(
				0,
				container.CanvasPosition.Y
					+ ((target.ElementFrame.AbsolutePosition.Y - container.AbsolutePosition.Y) / scale)
					- paddingTop
					- 12
			)

			container.ScrollingEnabled = false

			Creator.Tween(container, 0.36, {
				CanvasPosition = Vector2.new(0, targetCanvasY),
			}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

			task.spawn(function()
				task.wait(0.38)

				if target and target.Highlight then
					pcall(function()
						target:Highlight()
					end)
				end
				if container and container.Parent then
					container.ScrollingEnabled = true
				end
			end)
		end

		if expandedAny then
			task.delay(0.10, performScroll)
		else
			performScroll()
		end

		return Tab
	end

	local ElementsModule = require("../../elements/Init")

	ElementsModule.Load(
		Tab,
		Tab.UIElements.ContainerFrame,
		ElementsModule.Elements,
		Window,
		WindUI,
		nil,
		ElementsModule,
		UIScale,
		Tab
	)

	function Tab:LockAll()
		for _, element in next, Window.AllElements do
			if element.Tab and element.Tab.Index and element.Tab.Index == Tab.Index and element.Lock then
				element:Lock()
			end
		end
	end
	function Tab:UnlockAll()
		for _, element in next, Window.AllElements do
			if element.Tab and element.Tab.Index and element.Tab.Index == Tab.Index and element.Unlock then
				element:Unlock()
			end
		end
	end
	function Tab:GetLocked()
		local LockedElements = {}

		for _, element in next, Window.AllElements do
			if element.Tab and element.Tab.Index and element.Tab.Index == Tab.Index and element.Locked == true then
				table.insert(LockedElements, element)
			end
		end

		return LockedElements
	end
	function Tab:GetUnlocked()
		local UnlockedElements = {}

		for _, element in next, Window.AllElements do
			if element.Tab and element.Tab.Index and element.Tab.Index == Tab.Index and element.Locked == false then
				table.insert(UnlockedElements, element)
			end
		end

		return UnlockedElements
	end

	local baseLabelOffset = Tab.UIElements.Main.Frame.TextLabel.Size.X.Offset
	local function syncBadgeLabelWidth()
		local badge = Tab.UIElements.Badge
		if badge and badge.Visible then
			local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
			local badgeWidth = math.max(20, badge.AbsoluteSize.X / scale)
			Tab.UIElements.Main.Frame.TextLabel.Size = UDim2.new(1, baseLabelOffset - badgeWidth - 8, 0, 0)
		else
			Tab.UIElements.Main.Frame.TextLabel.Size = UDim2.new(1, baseLabelOffset, 0, 0)
		end
	end

	function Tab:SetBadge(badgeValue)
		local hasValue = badgeValue ~= nil and tostring(badgeValue) ~= ""
		if not Tab.UIElements.Badge and hasValue then
			Tab.UIElements.Badge = Creator.NewRoundFrame(99, "Squircle", {
				Name = "Badge",
				Size = UDim2.new(0, 0, 0, 18),
				AutomaticSize = "X",
				LayoutOrder = 99,
				ImageTransparency = 0.15,
				ThemeTag = {
					ImageColor3 = "Primary",
				},
				Parent = Tab.UIElements.Main.Frame,
			}, {
				New("UIPadding", {
					PaddingLeft = UDim.new(0, 6),
					PaddingRight = UDim.new(0, 6),
				}),
				New("TextLabel", {
					Name = "BadgeText",
					Size = UDim2.new(0, 0, 1, 0),
					AutomaticSize = "X",
					BackgroundTransparency = 1,
					Text = "",
					TextSize = 11,
					FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
					ThemeTag = {
						TextColor3 = "White",
					},
				}),
			})
			Creator.AddSignal(Tab.UIElements.Badge:GetPropertyChangedSignal("AbsoluteSize"), syncBadgeLabelWidth)
		end
		if Tab.UIElements.Badge then
			Tab.UIElements.Badge.Visible = hasValue
			if hasValue then
				Tab.UIElements.Badge.BadgeText.Text = tostring(badgeValue)
			end
			syncBadgeLabelWidth()
		end
		return Tab
	end

	function Tab:SetVisible(visible)
		Tab.Hidden = not visible
		Tab.UIElements.Main.Visible = visible and true or false
		if not visible and Tab.Selected then
			for idx, other in next, TabModule.Tabs do
				if other ~= Tab and other.UIElements.Main.Visible and not other.Locked then
					TabModule:SelectTab(idx)
					break
				end
			end
		end
		return Tab
	end

	function Tab:Hide()
		return Tab:SetVisible(false)
	end

	function Tab:Show()
		return Tab:SetVisible(true)
	end

	function Tab:Select()
		return TabModule:SelectTab(Tab.Index)
	end

	task.spawn(function()
		local EmptyPageIcon
		if Tab.CustomEmptyPage.Icon then
			EmptyPageIcon =
				Creator.Image(Tab.CustomEmptyPage.Icon, Tab.CustomEmptyPage.Icon, 0, "Temp", "EmptyPage", true)
			EmptyPageIcon.Size =
				UDim2.fromOffset(Tab.CustomEmptyPage.IconSize or 44, Tab.CustomEmptyPage.IconSize or 44)
		end

		local Empty = New("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, -Window.Topbar.Height),
			Parent = Tab.UIElements.ContainerFrame,
		}, {
			New("UIListLayout", {
				Padding = UDim.new(0, 8),
				SortOrder = "LayoutOrder",
				VerticalAlignment = "Center",
				HorizontalAlignment = "Center",
				FillDirection = "Vertical",
			}),
			EmptyPageIcon,
			Tab.CustomEmptyPage.Title and New("TextLabel", {
				AutomaticSize = "XY",
				Text = Tab.CustomEmptyPage.Title,
				ThemeTag = {
					TextColor3 = "Text",
				},
				TextSize = 16,
				TextTransparency = 0.45,
				BackgroundTransparency = 1,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			}) or nil,
			Tab.CustomEmptyPage.Desc and New("TextLabel", {
				AutomaticSize = "XY",
				Text = Tab.CustomEmptyPage.Desc,
				ThemeTag = {
					TextColor3 = "Text",
				},
				TextSize = 14,
				TextTransparency = 0.6,
				BackgroundTransparency = 1,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
			}) or nil,
		})

		local CreationConn
		CreationConn = Creator.AddSignal(Tab.UIElements.ContainerFrame.ChildAdded, function()
			Empty.Visible = false
			if CreationConn then
				CreationConn:Disconnect()
			end
		end)
	end)

	function Tab:SetIconOnly(iconOnly)
		local isCompact = iconOnly and true or false
		Tab.IconOnly = isCompact

		local mainBtn = Tab.UIElements.Main
		local frame = mainBtn and mainBtn:FindFirstChild("Frame")
		if not mainBtn or not frame then
			return Tab
		end

		local titleLabel = frame:FindFirstChild("TextLabel")
		local listLayout = frame:FindFirstChildOfClass("UIListLayout")
		local pad = frame:FindFirstChildOfClass("UIPadding")

		if isCompact then
			mainBtn.AutomaticSize = Enum.AutomaticSize.None
			mainBtn.Size = UDim2.fromOffset(42, 34)
			frame.AutomaticSize = Enum.AutomaticSize.None
			frame.Size = UDim2.fromScale(1, 1)
			if titleLabel then
				titleLabel.Visible = false
			end
			if listLayout then
				listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
				listLayout.Padding = UDim.new(0, 0)
			end
			if pad then
				pad.PaddingTop = UDim.new(0, 0)
				pad.PaddingBottom = UDim.new(0, 0)
				pad.PaddingLeft = UDim.new(0, 0)
				pad.PaddingRight = UDim.new(0, 0)
			end
			if Tab.UIElements.Icon then
				Tab.UIElements.Icon.Size = UDim2.fromOffset(17, 17)
			end
			if FallbackMonogram then
				FallbackMonogram.Visible = true
			end
		else
			mainBtn.AutomaticSize = Enum.AutomaticSize.None
			frame.AutomaticSize = Enum.AutomaticSize.Y
			frame.Size = UDim2.new(1, 0, 0, 0)
			if titleLabel then
				titleLabel.Visible = true
			end
			if listLayout then
				listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
				listLayout.Padding = UDim.new(0, 2 + (Window.UIPadding / 2))
			end
			if pad then
				pad.PaddingTop = UDim.new(0, Tab.TabPaddingY)
				pad.PaddingBottom = UDim.new(0, Tab.TabPaddingY)
				pad.PaddingLeft = UDim.new(0, Tab.TabPaddingX)
				pad.PaddingRight = UDim.new(0, Tab.TabPaddingX)
			end
			if Tab.UIElements.Icon then
				Tab.UIElements.Icon.Size = UDim2.new(0, isMac and 15 or 16, 0, isMac and 15 or 16)
			end
			if FallbackMonogram then
				FallbackMonogram.Visible = false
			end
			syncTabItemHeight()
			task.defer(syncTabItemHeight)
		end

		return Tab
	end

	if Creator.OnThemeChange then
		local tabThemeConn = Creator:OnThemeChange(function()
			syncTabGradient(Tab)
		end)
		if tabThemeConn and tabThemeConn.Disconnect then
			Creator.AddSignal(Tab.UIElements.Main.Destroying, function()
				pcall(function()
					tabThemeConn:Disconnect()
				end)
			end)
		end
	end

	if Window and Window.SidebarMode == "IconOnly" then
		Tab:SetIconOnly(true)
	end

	if Window and Window.NavBar and Window.NavBar.AddTab then
		Window.NavBar:AddTab(Tab)
	end

	return Tab
end

function TabModule:SetIconOnly(iconOnly)
	for _, TabObject in next, TabModule.Tabs do
		if TabObject and TabObject.SetIconOnly then
			TabObject:SetIconOnly(iconOnly)
		end
	end
end

function TabModule:OnChange(func)
	TabModule.OnChangeFunc = func
end

function TabModule:SelectTab(TabIndex)
	local targetTab = TabModule.Tabs[TabIndex]
	if targetTab and not targetTab.Locked and not targetTab.Hidden then
		TabModule.SelectedTab = TabIndex

		for _, TabObject in next, TabModule.Tabs do
			if not TabObject.Locked then
				Creator.SetThemeTag(TabObject.UIElements.Main, {
					ImageTransparency = "TabBorderTransparency",
				}, 0.15)
				if TabObject.Border then
					Creator.SetThemeTag(TabObject.UIElements.Main.Outline, {
						ImageTransparency = "TabBorderTransparency",
					}, 0.15)
				end
				Creator.SetThemeTag(TabObject.UIElements.Main.Frame.TextLabel, {
					TextTransparency = "TabTextTransparency",
				}, 0.15)
				if TabObject.UIElements.Icon and not TabObject.IconColor then
					Creator.SetThemeTag(TabObject.UIElements.Icon.ImageLabel, {
						ImageColor3 = "TabIcon",
						ImageTransparency = "TabIconTransparency",
					}, 0.15)
				end
				local oldMono = TabObject.UIElements.Main.Frame:FindFirstChild("IconMonogram")
				if oldMono then
					Creator.SetThemeTag(oldMono, {
						TextColor3 = "TabIcon",
						TextTransparency = "TabIconTransparency",
					}, 0.15)
				end
				TabObject.Selected = false
				syncTabGradient(TabObject)
			end
		end

		-- Clear hover overlay on newly active tab
		Creator.SetThemeTag(targetTab.UIElements.Main.Frame, {
			ImageTransparency = "TabBorderTransparency",
		}, 0.1)

		Creator.SetThemeTag(targetTab.UIElements.Main, {
			ImageColor3 = "TabBackgroundActive",
			ImageTransparency = "TabBackgroundActiveTransparency",
		}, 0.15)
		if targetTab.Border then
			Creator.SetThemeTag(targetTab.UIElements.Main.Outline, {
				ImageTransparency = "TabBorderTransparencyActive",
			}, 0.15)
		end
		Creator.SetThemeTag(targetTab.UIElements.Main.Frame.TextLabel, {
			TextTransparency = "TabTextTransparencyActive",
		}, 0.15)
		if targetTab.UIElements.Icon and not targetTab.IconColor then
			Creator.SetThemeTag(targetTab.UIElements.Icon.ImageLabel, {
				ImageColor3 = Window and Window.IsMacOS and "TabIconActive" or "TabIcon",
				ImageTransparency = "TabIconTransparencyActive",
			}, 0.15)
		end
		local activeMono = targetTab.UIElements.Main.Frame:FindFirstChild("IconMonogram")
		if activeMono then
			Creator.SetThemeTag(activeMono, {
				TextColor3 = Window and Window.IsMacOS and "TabIconActive" or "TabIcon",
				TextTransparency = "TabIconTransparencyActive",
			}, 0.15)
		end
		targetTab.Selected = true
		syncTabGradient(targetTab)

		task.spawn(function()
			for _, ContainerObject in next, TabModule.Containers do
				ContainerObject.AnchorPoint = Vector2.new(0, 0.03)
				ContainerObject.Visible = false
			end
			local activeContainer = TabModule.Containers[TabIndex]
			activeContainer.Visible = true
			if targetTab._IsWelcomeTab then
				activeContainer.AnchorPoint = Vector2.new(0, 0)
			else
				Creator.Tween(
					activeContainer,
					0.18,
					{ AnchorPoint = Vector2.new(0, 0) },
					Enum.EasingStyle.Quint,
					Enum.EasingDirection.Out
				):Play()
			end
		end)

		if Window and Window._SetWelcomeChrome then
			local hideTopbar = (targetTab._IsWelcomeTab == true) and (targetTab._HideTopbarOnSelect ~= false)
			Window:_SetWelcomeChrome(hideTopbar, true)
		end

		if targetTab._IsWelcomeTab and targetTab.PlayAnimation and targetTab._ReplayOnSelect ~= false then
			targetTab:PlayAnimation()
		end

		if Window and Window.NavBar and Window.NavBar.SetActiveTab then
			Window.NavBar:SetActiveTab(TabIndex)
		end
		if Window and Window.TahoeHeader and Window.TahoeHeader.SetActiveTab then
			Window.TahoeHeader:SetActiveTab(TabIndex)
		end

		TabModule.OnChangeFunc(TabIndex)
	end
end

return TabModule
