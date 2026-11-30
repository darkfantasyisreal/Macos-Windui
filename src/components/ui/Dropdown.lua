local DropdownMenu = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Players = cloneref(game:GetService("Players"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer and LocalPlayer:GetMouse()

local CreateInput = require("./Input").New

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local TabBackgroundTransparency = 0.72
local TabHoverTransparency = 0.88

function DropdownMenu.New(Config, Dropdown, Element, Type)
	local DropdownModule = {}

	if Dropdown.IsMenu == true then
		Type = "Menu"
	elseif Dropdown.IsMenu == false then
		Type = Type or "Dropdown"
	elseif not Dropdown.Callback and not Dropdown.Multi and Dropdown.Value == nil and not Dropdown.AllowNone then
		Type = "Menu"
	end

	local showMultiActions = (Type == "Dropdown" and Dropdown.Multi == true and Dropdown.MultiActions == true)
	local multiBarHeight = 28
	local openToken = 0
	local checkIconData = Creator.Icon("sfsymbols:checkmark") or Creator.Icon("check")

	Dropdown.UIElements.UIListLayout = New("UIListLayout", {
		Padding = UDim.new(0, math.max(2, math.floor(Element.MenuPadding / 1.8))),
		FillDirection = "Vertical",
		HorizontalAlignment = "Center",
	})

	local listHeightOffset = (Dropdown.SearchBarEnabled and (-Element.MenuPadding - Element.SearchBarHeight) or 0)
		+ (showMultiActions and (-Element.MenuPadding - multiBarHeight) or 0)

	local MenuOutline = Creator.NewRoundFrame(Element.MenuCorner, "Squircle-Outline", {
		Name = "Border",
		Size = UDim2.new(1, 0, 1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		ImageTransparency = 1,
		ThemeTag = {
			ImageColor3 = "WindowBorder",
		},
		ZIndex = 10,
	})

	local MenuShadow = New("ImageLabel", {
		Name = "Shadow",
		Size = UDim2.new(1, 28, 1, 28),
		Position = UDim2.new(0.5, 0, 0.5, 6),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = "rbxassetid://8992230677",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ScaleType = "Slice",
		SliceCenter = Rect.new(99, 99, 99, 99),
		ZIndex = 0,
	})

	local MenuScale = New("UIScale", {
		Scale = math.max(Creator.UIScale or 1, 0.1),
	})

	Dropdown.UIElements.Menu = Creator.NewRoundFrame(Element.MenuCorner, "Squircle", {
		ThemeTag = {
			ImageColor3 = "DropdownBackground",
		},
		ImageTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		ClipsDescendants = true,
		ZIndex = 2,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, Element.MenuPadding),
			PaddingLeft = UDim.new(0, Element.MenuPadding),
			PaddingRight = UDim.new(0, Element.MenuPadding),
			PaddingBottom = UDim.new(0, Element.MenuPadding),
		}),
		New("UIListLayout", {
			FillDirection = "Vertical",
			Padding = UDim.new(0, Element.MenuPadding),
			SortOrder = "LayoutOrder",
		}),
		New("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, listHeightOffset),
			ClipsDescendants = true,
			LayoutOrder = 999,
			Name = "Frame",
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, math.max(4, Element.MenuCorner - Element.MenuPadding)),
			}),
			New("ScrollingFrame", {
				Size = UDim2.new(1, 0, 1, 0),
				ScrollBarThickness = 2,
				ScrollingDirection = "Y",
				AutomaticCanvasSize = "Y",
				CanvasSize = UDim2.new(0, 0, 0, 0),
				BackgroundTransparency = 1,
				ScrollBarImageTransparency = 0.7,
				ThemeTag = {
					ScrollBarImageColor3 = "Text",
				},
			}, {
				Dropdown.UIElements.UIListLayout,
			}),
		}),
	})

	local baseMenuWidth = math.max(170, (Dropdown.MenuWidth or 180) + 52)

	Dropdown.UIElements.MenuCanvas = New("Frame", {
		Size = UDim2.new(0, baseMenuWidth, 0, 300),
		BackgroundTransparency = 1,
		Position = UDim2.new(-10, 0, -10, 0),
		Visible = false,
		Active = false,
		Parent = Config.WindUI.DropdownGui,
		AnchorPoint = Vector2.new(1, 0),
	}, {
		MenuScale,
		MenuShadow,
		Dropdown.UIElements.Menu,
		MenuOutline,
	})

	local function getEstimatedContentY()
		local pad = Dropdown.UIElements.UIListLayout.Padding.Offset
		local total = 0
		local count = 0
		if Dropdown.UIElements.Menu and Dropdown.UIElements.Menu:FindFirstChild("Frame") then
			for _, child in next, Dropdown.UIElements.Menu.Frame.ScrollingFrame:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					count += 1
					local h = child.Size.Y.Offset
					if h <= 0 then
						h = 32
					end
					total += h
				end
			end
		end
		if count > 1 then
			total += (count - 1) * pad
		end
		return total
	end

	local function RecalculateCanvasSize()
		if Dropdown.UIElements.Menu and Dropdown.UIElements.Menu.Parent then
			local liveScale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
			local measuredY = math.floor(Dropdown.UIElements.UIListLayout.AbsoluteContentSize.Y / liveScale)
			local contentY = measuredY > 0 and measuredY or getEstimatedContentY()
			Dropdown.UIElements.Menu.Frame.ScrollingFrame.CanvasSize = UDim2.fromOffset(0, contentY)
		end
	end

	local function RecalculateListSize()
		local liveScale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
		MenuScale.Scale = liveScale

		local guiHeight = Config.WindUI.DropdownGui.AbsoluteSize.Y
		local maxLogicalFromScreen = guiHeight > 0 and math.floor((guiHeight - 32) / liveScale) or 340
		local MaxHeight = math.clamp(maxLogicalFromScreen, 120, 340)

		local measuredY = Dropdown.UIElements.UIListLayout.AbsoluteContentSize.Y / liveScale
		local ContentY = measuredY > 0 and measuredY or getEstimatedContentY()
		local SearchBarOffset = (Dropdown.SearchBarEnabled and (Element.SearchBarHeight + Element.MenuPadding) or 0)
			+ (showMultiActions and (multiBarHeight + Element.MenuPadding) or 0)
			+ (Element.MenuPadding * 2)
		local TotalY = math.max(42, math.ceil(ContentY + SearchBarOffset))

		local targetWidth = math.max(170, (Dropdown.MenuWidth or 180) + 52)
		local guiWidth = Config.WindUI.DropdownGui.AbsoluteSize.X
		if guiWidth > 0 then
			local maxLogicalWidth = math.max(140, math.floor((guiWidth - 24) / liveScale))
			targetWidth = math.min(targetWidth, maxLogicalWidth)
		end
		if TotalY > MaxHeight then
			Dropdown.UIElements.MenuCanvas.Size = UDim2.fromOffset(targetWidth, MaxHeight)
		else
			Dropdown.UIElements.MenuCanvas.Size = UDim2.fromOffset(targetWidth, TotalY)
		end
	end

	local function UpdatePosition()
		local button = Dropdown.UIElements.Dropdown or (Dropdown.DropdownFrame and Dropdown.DropdownFrame.UIElements.Main)
		if not button or not button.Parent then
			return
		end
		local menu = Dropdown.UIElements.MenuCanvas
		local dropdownGui = Config.WindUI.DropdownGui
		if not menu or not dropdownGui then
			return
		end

		local liveScale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
		MenuScale.Scale = liveScale

		local guiPos = dropdownGui.AbsolutePosition
		local guiSize = dropdownGui.AbsoluteSize

		local menuWidth = menu.AbsoluteSize.X
		local menuHeight = menu.AbsoluteSize.Y
		if menuWidth <= 0 then
			menuWidth = menu.Size.X.Offset * liveScale
		end
		if menuHeight <= 0 then
			menuHeight = menu.Size.Y.Offset * liveScale
		end

		local margin = 12
		local gap = math.max(6, math.floor(Element.MenuPadding * liveScale))

		local screenLeft = guiPos.X + margin
		local screenRight = guiPos.X + guiSize.X - margin
		local screenTop = math.max(margin, guiPos.Y + margin)
		local screenBottom = guiPos.Y + guiSize.Y - margin

		local desiredRightX = button.AbsolutePosition.X + button.AbsoluteSize.X
		local minRightX = screenLeft + menuWidth
		local maxRightX = math.max(minRightX, screenRight)
		local clampedRightX = math.clamp(desiredRightX, minRightX, maxRightX)

		local belowY = button.AbsolutePosition.Y + button.AbsoluteSize.Y + gap
		local aboveY = button.AbsolutePosition.Y - menuHeight - gap
		local spaceBelow = screenBottom - belowY
		local spaceAbove = (button.AbsolutePosition.Y - gap) - screenTop

		local openAbove = false
		local desiredY = belowY
		if spaceBelow < menuHeight and spaceAbove > spaceBelow then
			desiredY = aboveY
			openAbove = true
		end
		local maxY = math.max(screenTop, screenBottom - menuHeight)
		local clampedY = math.clamp(desiredY, screenTop, maxY)

		local anchorY = openAbove and 1 or 0
		Dropdown.UIElements.Menu.AnchorPoint = Vector2.new(1, anchorY)
		Dropdown.UIElements.Menu.Position = UDim2.new(1, 0, anchorY, 0)
		MenuOutline.AnchorPoint = Vector2.new(1, anchorY)
		MenuOutline.Position = UDim2.new(1, 0, anchorY, 0)

		menu.Position = UDim2.fromOffset(
			math.floor(clampedRightX - guiPos.X + 0.5),
			math.floor(clampedY - guiPos.Y + 0.5)
		)
	end

	local SearchLabel

	function DropdownModule:Display()
		local Values = Dropdown.Values or {}
		local Str = ""

		if Dropdown.Multi then
			local selected = {}
			if typeof(Dropdown.Value) == "table" then
				for _, item in ipairs(Dropdown.Value) do
					local title = typeof(item) == "table" and item.Title or item
					selected[title] = true
				end
			end

			for _, value in ipairs(Values) do
				local title = typeof(value) == "table" and value.Title or value
				if selected[title] then
					Str = Str .. tostring(title) .. ", "
				end
			end

			if #Str > 0 then
				Str = Str:sub(1, #Str - 2)
			end
		else
			local val = typeof(Dropdown.Value) == "table" and (Dropdown.Value.Title or Dropdown.Value[1])
				or Dropdown.Value
			Str = val ~= nil and tostring(val) or ""
		end

		if Dropdown.UIElements.Dropdown then
			Dropdown.UIElements.Dropdown.Frame.Frame.TextLabel.Text = (Str == "" and "--" or Str)
		end
	end

	local function Callback(customCallback)
		DropdownModule:Display()
		if Config.Window and Config.Window.MarkConfigDirty then
			Config.Window:MarkConfigDirty(Dropdown)
		end
		if Dropdown.Locked then
			return
		end

		if Dropdown.Callback then
			task.spawn(function()
				if Dropdown.Locked then
					return
				end
				Creator.SafeCallback(Dropdown.Callback, Dropdown.Value)
			end)
		elseif customCallback then
			task.spawn(function()
				if Dropdown.Locked then
					return
				end
				Creator.SafeCallback(customCallback)
			end)
		end
	end

	local function applyTabVisual(tab, animate)
		if not tab or not tab.UIElements or not tab.UIElements.TabItem then
			return
		end
		local dur = animate and 0.1 or 0
		local item = tab.UIElements.TabItem
		local titleLabel = item.Frame.Title.TextLabel
		local iconObj = tab.UIElements.TabIcon
		local checkIcon = tab.UIElements.CheckIcon

		if tab.Locked then
			if dur > 0 then
				Tween(item, dur, { ImageTransparency = 1 }):Play()
				Tween(titleLabel, dur, { TextTransparency = 0.6 }):Play()
				if iconObj then
					Tween(iconObj.ImageLabel, dur, { ImageTransparency = 0.6 }):Play()
				end
				if checkIcon then
					Tween(checkIcon, dur, { ImageTransparency = 1 }):Play()
				end
			else
				item.ImageTransparency = 1
				titleLabel.TextTransparency = 0.6
				if iconObj then
					iconObj.ImageLabel.ImageTransparency = 0.6
				end
				if checkIcon then
					checkIcon.ImageTransparency = 1
				end
			end
			item.Active = false
			return
		end

		item.Active = true
		if tab.Selected then
			if dur > 0 then
				Tween(item, dur, { ImageTransparency = TabBackgroundTransparency }):Play()
				Tween(titleLabel, dur, { TextTransparency = 0 }):Play()
				if iconObj then
					Tween(iconObj.ImageLabel, dur, { ImageTransparency = 0 }):Play()
				end
				if checkIcon then
					Tween(checkIcon, dur, { ImageTransparency = 0 }):Play()
				end
			else
				item.ImageTransparency = TabBackgroundTransparency
				titleLabel.TextTransparency = 0
				if iconObj then
					iconObj.ImageLabel.ImageTransparency = 0
				end
				if checkIcon then
					checkIcon.ImageTransparency = 0
				end
			end
		else
			local idleTitleTrans = Type == "Dropdown" and 0.25 or 0.05
			local idleIconTrans = Type == "Dropdown" and 0.2 or 0
			if dur > 0 then
				Tween(item, dur, { ImageTransparency = 1 }):Play()
				Tween(titleLabel, dur, { TextTransparency = idleTitleTrans }):Play()
				if iconObj then
					Tween(iconObj.ImageLabel, dur, { ImageTransparency = idleIconTrans }):Play()
				end
				if checkIcon then
					Tween(checkIcon, dur, { ImageTransparency = 1 }):Play()
				end
			else
				item.ImageTransparency = 1
				titleLabel.TextTransparency = idleTitleTrans
				if iconObj then
					iconObj.ImageLabel.ImageTransparency = idleIconTrans
				end
				if checkIcon then
					checkIcon.ImageTransparency = 1
				end
			end
		end
	end

	local isMenuDirty = true
	local pendingLockedValues = nil

	function DropdownModule:LockValues(lockedItems)
		if not lockedItems then
			return
		end
		pendingLockedValues = lockedItems
		if isMenuDirty then
			return
		end

		for _, tab in next, Dropdown.Tabs do
			if tab and tab.UIElements and tab.UIElements.TabItem then
				local itemName = tab.Name
				local isLocked = false

				for _, lockedItem in next, lockedItems do
					if itemName == lockedItem then
						isLocked = true
						break
					end
				end

				tab.Locked = isLocked
				applyTabVisual(tab, true)
			end
		end
	end

	local MultiActionsBar

	local function buildMenuItems()
		if Config.Window.Destroyed then
			return
		end
		local Values = Dropdown.Values or {}
		isMenuDirty = false

		for _, Elementt in next, Dropdown.UIElements.Menu.Frame.ScrollingFrame:GetChildren() do
			if not Elementt:IsA("UIListLayout") then
				Elementt:Destroy()
			end
		end

		Dropdown.Tabs = {}

		if Dropdown.SearchBarEnabled then
			if not SearchLabel then
				SearchLabel = CreateInput("Search...", "search", Dropdown.UIElements.Menu, nil, function(val)
					local q = string.lower(tostring(val or ""))
					for _, tab in next, Dropdown.Tabs do
						if q == "" or string.find(string.lower(tostring(tab.Name)), q, 1, true) then
							tab.UIElements.TabItem.Visible = true
						else
							tab.UIElements.TabItem.Visible = false
						end
					end
					RecalculateListSize()
					RecalculateCanvasSize()
				end, true)
				SearchLabel.Size = UDim2.new(1, 0, 0, Element.SearchBarHeight)
				SearchLabel.Position = UDim2.new(0, 0, 0, 0)
				SearchLabel.LayoutOrder = 1
				SearchLabel.Name = "SearchBar"
			end
		end

		if showMultiActions and not MultiActionsBar then
			local function makeMiniBtn(label, onClick)
				local b = Creator.NewRoundFrame(math.max(4, Element.MenuCorner - Element.MenuPadding), "Squircle", {
					Size = UDim2.new(0.5, -3, 1, 0),
					ImageTransparency = 0.92,
					ThemeTag = {
						ImageColor3 = "Text",
					},
					Active = true,
				}, {
					New("TextLabel", {
						Size = UDim2.new(1, 0, 1, 0),
						BackgroundTransparency = 1,
						Text = label,
						TextSize = 12,
						FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
						ThemeTag = {
							TextColor3 = "Text",
						},
						TextTransparency = 0.2,
					}),
				}, true)
				Creator.AddSignal(b.MouseButton1Click, onClick)
				return b
			end

			MultiActionsBar = New("Frame", {
				Name = "MultiActions",
				Size = UDim2.new(1, 0, 0, multiBarHeight),
				BackgroundTransparency = 1,
				LayoutOrder = 2,
				Parent = Dropdown.UIElements.Menu,
			}, {
				New("UIListLayout", {
					FillDirection = "Horizontal",
					Padding = UDim.new(0, 6),
					VerticalAlignment = "Center",
				}),
				makeMiniBtn("Select All", function()
					if DropdownModule.SelectAll then
						DropdownModule:SelectAll()
					end
				end),
				makeMiniBtn("Clear", function()
					if DropdownModule.ClearSelection then
						DropdownModule:ClearSelection()
					end
				end),
			})
		end

		local itemCorner = math.max(4, Element.MenuCorner - Element.MenuPadding)

		for Index, Tab in next, Values do
			if typeof(Tab) ~= "table" or Tab.Type ~= "Divider" then
				local TabMain = {
					Name = typeof(Tab) == "table" and Tab.Title or Tab,
					Desc = typeof(Tab) == "table" and Tab.Desc or nil,
					Icon = typeof(Tab) == "table" and Tab.Icon or nil,
					IconSize = typeof(Tab) == "table" and Tab.IconSize or nil,
					Original = Tab,
					Selected = false,
					Locked = typeof(Tab) == "table" and Tab.Locked or false,
					UIElements = {},
				}
				local TabIcon
				if TabMain.Icon then
					TabIcon = Creator.Image(TabMain.Icon, TabMain.Icon, 0, Config.Window.Folder, "Dropdown", true)
					TabIcon.Size =
						UDim2.new(0, TabMain.IconSize or Element.TabIcon, 0, TabMain.IconSize or Element.TabIcon)
					TabIcon.ImageLabel.ImageTransparency = Type == "Dropdown" and 0.2 or 0
					TabIcon.LayoutOrder = 1
					TabMain.UIElements.TabIcon = TabIcon
				end

				local CheckIcon
				if Type == "Dropdown" and checkIconData then
					CheckIcon = New("ImageLabel", {
						Name = "CheckIcon",
						Size = UDim2.new(0, 14, 0, 14),
						BackgroundTransparency = 1,
						Image = checkIconData[1],
						ImageRectSize = checkIconData[2].ImageRectSize,
						ImageRectOffset = checkIconData[2].ImageRectPosition,
						ImageTransparency = 1,
						LayoutOrder = 1000,
						ThemeTag = {
							ImageColor3 = "Primary",
						},
					})
					TabMain.UIElements.CheckIcon = CheckIcon
				end

				local titleReserve = (TabIcon and (Element.TabPadding + (TabMain.IconSize or Element.TabIcon)) or 0)
					+ (CheckIcon and (Element.TabPadding + 14) or 0)

				TabMain.UIElements.TabItem = Creator.NewRoundFrame(
					itemCorner,
					"Squircle",
					{
						Size = UDim2.new(1, 0, 0, TabMain.Desc and 0 or 32),
						AutomaticSize = TabMain.Desc and "Y" or "None",
						ImageTransparency = 1,
						Parent = Dropdown.UIElements.Menu.Frame.ScrollingFrame,
						ThemeTag = {
							ImageColor3 = "DropdownTabBackground",
						},
						Active = not TabMain.Locked,
					},
					{
						New("Frame", {
							Size = TabMain.Desc and UDim2.new(1, 0, 0, 0) or UDim2.new(1, 0, 1, 0),
							AutomaticSize = TabMain.Desc and "Y" or "None",
							BackgroundTransparency = 1,
						}, {
							TabMain.Desc and New("UISizeConstraint", {
								MinSize = Vector2.new(0, 32),
							}) or nil,
							New("UIListLayout", {
								Padding = UDim.new(0, Element.TabPadding),
								FillDirection = "Horizontal",
								VerticalAlignment = "Center",
								SortOrder = "LayoutOrder",
							}),
							New("UIPadding", {
								PaddingTop = UDim.new(0, math.max(5, Element.TabPadding - 2)),
								PaddingLeft = UDim.new(0, Element.TabPadding),
								PaddingRight = UDim.new(0, Element.TabPadding),
								PaddingBottom = UDim.new(0, math.max(5, Element.TabPadding - 2)),
							}),
							New("UICorner", {
								CornerRadius = UDim.new(0, itemCorner),
							}),
							TabIcon,
							New("Frame", {
								Size = UDim2.new(1, -titleReserve, 0, 0),
								BackgroundTransparency = 1,
								AutomaticSize = "Y",
								LayoutOrder = 2,
								Name = "Title",
							}, {
								New("TextLabel", {
									Text = tostring(TabMain.Name),
									TextXAlignment = "Left",
									FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
									ThemeTag = {
										TextColor3 = "Text",
										BackgroundColor3 = "Text",
									},
									TextSize = 14,
									BackgroundTransparency = 1,
									TextTransparency = Type == "Dropdown" and 0.25 or 0.05,
									TextTruncate = "AtEnd",
									LayoutOrder = 1,
									AutomaticSize = "Y",
									Size = UDim2.new(1, 0, 0, 0),
								}),
								New("TextLabel", {
									Text = TabMain.Desc or "",
									TextXAlignment = "Left",
									FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
									ThemeTag = {
										TextColor3 = "Text",
										BackgroundColor3 = "Text",
									},
									TextSize = 12,
									BackgroundTransparency = 1,
									TextTransparency = Type == "Dropdown" and 0.5 or 0.35,
									LayoutOrder = 2,
									AutomaticSize = "Y",
									TextWrapped = true,
									Size = UDim2.new(1, 0, 0, 0),
									Visible = TabMain.Desc and true or false,
									Name = "Desc",
								}),
								New("UIListLayout", {
									Padding = UDim.new(0, 2),
									FillDirection = "Vertical",
									SortOrder = "LayoutOrder",
								}),
							}),
							CheckIcon,
						}),
					},
					true
				)

				if Dropdown.Multi and typeof(Dropdown.Value) == "string" then
					for _, i in next, Dropdown.Values do
						if typeof(i) == "table" then
							if i.Title == Dropdown.Value then
								Dropdown.Value = { i }
							end
						else
							if i == Dropdown.Value then
								Dropdown.Value = { Dropdown.Value }
							end
						end
					end
				end

				if Dropdown.Multi then
					local found = false
					if typeof(Dropdown.Value) == "table" then
						for _, item in ipairs(Dropdown.Value) do
							local itemName = typeof(item) == "table" and item.Title or item
							if itemName == TabMain.Name then
								found = true
								break
							end
						end
					end
					TabMain.Selected = found
				else
					local currentValue = typeof(Dropdown.Value) == "table" and Dropdown.Value.Title or Dropdown.Value
					TabMain.Selected = currentValue == TabMain.Name
				end

				applyTabVisual(TabMain, false)

				Dropdown.Tabs[Index] = TabMain

				if not TabMain.Locked then
					Creator.AddSignal(TabMain.UIElements.TabItem.MouseEnter, function()
						if not TabMain.Locked and not TabMain.Selected then
							Tween(TabMain.UIElements.TabItem, 0.08, { ImageTransparency = TabHoverTransparency }):Play()
						end
					end)
					Creator.AddSignal(TabMain.UIElements.TabItem.MouseLeave, function()
						if not TabMain.Locked and not TabMain.Selected then
							Tween(TabMain.UIElements.TabItem, 0.08, { ImageTransparency = 1 }):Play()
						end
					end)
				end

				if Type == "Dropdown" then
					Creator.AddSignal(TabMain.UIElements.TabItem.MouseButton1Click, function()
						if Dropdown.Locked or TabMain.Locked then
							return
						end

						if Dropdown.Multi then
							if typeof(Dropdown.Value) ~= "table" then
								Dropdown.Value = {}
							end
							if not TabMain.Selected then
								TabMain.Selected = true
								applyTabVisual(TabMain, true)
								table.insert(Dropdown.Value, TabMain.Original)
							else
								if not Dropdown.AllowNone and #Dropdown.Value == 1 then
									return
								end
								TabMain.Selected = false
								applyTabVisual(TabMain, true)

								for i, v in next, Dropdown.Value do
									if (typeof(v) == "table" and v.Title == TabMain.Name) or (v == TabMain.Name) then
										table.remove(Dropdown.Value, i)
										break
									end
								end
							end
						else
							for _, TabPisun in next, Dropdown.Tabs do
								if TabPisun ~= TabMain and TabPisun.Selected then
									TabPisun.Selected = false
									applyTabVisual(TabPisun, true)
								end
							end
							TabMain.Selected = true
							applyTabVisual(TabMain, true)
							Dropdown.Value = TabMain.Original
							if Dropdown.KeepOpen ~= true then
								DropdownModule:Close()
							end
						end
						Callback()
					end)
				elseif Type == "Menu" then
					Creator.AddSignal(TabMain.UIElements.TabItem.MouseButton1Click, function()
						if Dropdown.Locked or TabMain.Locked then
							return
						end
						Callback(typeof(Tab) == "table" and Tab.Callback or function() end)
						DropdownModule:Close()
					end)
				end
			else
				require("../../elements/Divider"):New({ Parent = Dropdown.UIElements.Menu.Frame.ScrollingFrame })
			end
		end

		Dropdown.UIElements.MenuCanvas.Size = UDim2.new(
			0,
			math.max(170, (Dropdown.MenuWidth or 180) + 52),
			Dropdown.UIElements.MenuCanvas.Size.Y.Scale,
			Dropdown.UIElements.MenuCanvas.Size.Y.Offset
		)
		RecalculateCanvasSize()
		if pendingLockedValues then
			DropdownModule:LockValues(pendingLockedValues)
		end

		RecalculateListSize()
		if Dropdown.UIElements.MenuCanvas and Dropdown.UIElements.MenuCanvas.Visible then
			UpdatePosition()
		end
	end

	function DropdownModule:Refresh(Values, skipCallback)
		if Config.Window.Destroyed then
			return
		end
		Dropdown.Values = Values or {}

		if Dropdown.Multi and typeof(Dropdown.Value) == "string" then
			for _, item in next, Dropdown.Values do
				if typeof(item) == "table" and item.Title == Dropdown.Value then
					Dropdown.Value = { item }
					break
				elseif item == Dropdown.Value then
					Dropdown.Value = { Dropdown.Value }
					break
				end
			end
		end

		isMenuDirty = true
		if Dropdown.UIElements.MenuCanvas and Dropdown.UIElements.MenuCanvas.Visible then
			buildMenuItems()
		end

		if skipCallback then
			DropdownModule:Display()
		else
			Callback()
		end
	end

	DropdownModule:Refresh(Dropdown.Values, true)

	function DropdownModule:Select(Items, skipCallback)
		if Items ~= nil then
			Dropdown.Value = Items
		else
			if Dropdown.Multi then
				Dropdown.Value = {}
			else
				Dropdown.Value = nil
			end
		end
		DropdownModule:Refresh(Dropdown.Values, skipCallback)
	end

	function DropdownModule:SelectAll(skipCallback)
		if not Dropdown.Multi then
			return
		end
		local all = {}
		for _, v in next, (Dropdown.Values or {}) do
			if typeof(v) ~= "table" or (v.Type ~= "Divider" and not v.Locked) then
				table.insert(all, v)
			end
		end
		Dropdown.Value = all
		if not isMenuDirty then
			for _, tab in next, (Dropdown.Tabs or {}) do
				if tab and not tab.Locked then
					tab.Selected = true
					applyTabVisual(tab, true)
				end
			end
		end
		if skipCallback then
			DropdownModule:Display()
		else
			Callback()
		end
	end

	function DropdownModule:ClearSelection(skipCallback)
		if Dropdown.Multi then
			Dropdown.Value = {}
		else
			Dropdown.Value = nil
		end
		if not isMenuDirty then
			for _, tab in next, (Dropdown.Tabs or {}) do
				if tab and tab.Selected then
					tab.Selected = false
					applyTabVisual(tab, true)
				end
			end
		end
		if skipCallback then
			DropdownModule:Display()
		else
			Callback()
		end
	end

	Creator.AddSignal(Dropdown.UIElements.UIListLayout:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		if isMenuDirty then
			return
		end
		RecalculateCanvasSize()
		RecalculateListSize()
		if Dropdown.UIElements.MenuCanvas and Dropdown.UIElements.MenuCanvas.Visible then
			UpdatePosition()
		end
	end)

	function DropdownModule:Open()
		if not Dropdown.Locked then
			if isMenuDirty then
				buildMenuItems()
			end
			openToken += 1
			local token = openToken

			Dropdown.UIElements.Menu.Visible = true
			Dropdown.UIElements.MenuCanvas.Visible = true
			Dropdown.UIElements.MenuCanvas.Active = true
			Dropdown.UIElements.Menu.Size = UDim2.new(1, 0, 1, 0)
			MenuOutline.Size = UDim2.new(1, 0, 1, 0)

			RecalculateCanvasSize()
			RecalculateListSize()
			UpdatePosition()

			Dropdown.UIElements.Menu.Size = UDim2.new(1, 0, 0, 0)
			MenuOutline.Size = UDim2.new(1, 0, 0, 0)
			Tween(Dropdown.UIElements.Menu, 0.14, {
				Size = UDim2.new(1, 0, 1, 0),
				ImageTransparency = 0.03,
			}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
			Tween(MenuOutline, 0.14, {
				Size = UDim2.new(1, 0, 1, 0),
				ImageTransparency = 0.78,
			}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
			Tween(MenuShadow, 0.16, { ImageTransparency = 0.62 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()

			task.spawn(function()
				task.wait(0.08)
				if token ~= openToken or Dropdown.Locked then
					return
				end
				Dropdown.Opened = true
			end)
		end
	end

	function DropdownModule:Close()
		openToken += 1
		local token = openToken
		Dropdown.Opened = false

		Tween(Dropdown.UIElements.Menu, 0.18, {
			Size = UDim2.new(1, 0, 0, 0),
			ImageTransparency = 1,
		}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
		Tween(MenuOutline, 0.18, {
			Size = UDim2.new(1, 0, 0, 0),
			ImageTransparency = 1,
		}, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()
		Tween(MenuShadow, 0.12, { ImageTransparency = 1 }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out):Play()

		task.delay(0.18, function()
			if token ~= openToken then
				return
			end
			if Dropdown.UIElements.Menu then
				Dropdown.UIElements.Menu.Visible = false
			end
			if Dropdown.UIElements.MenuCanvas then
				Dropdown.UIElements.MenuCanvas.Visible = false
				Dropdown.UIElements.MenuCanvas.Active = false
			end
		end)
	end

	local DropdownButton = Dropdown.UIElements.Dropdown or Dropdown.DropdownFrame.UIElements.Main

	Creator.AddSignal(DropdownButton.MouseButton1Click, function()
		if Dropdown.Opened then
			DropdownModule:Close()
		else
			DropdownModule:Open()
		end
	end)

	Creator.AddSignal(UserInputService.InputBegan, function(Input)
		if
			Input.UserInputType == Enum.UserInputType.MouseButton1
			or Input.UserInputType == Enum.UserInputType.Touch
		then
			if not Dropdown.Opened or not Config.Window.CanDropdown then
				return
			end

			local px = Input.UserInputType == Enum.UserInputType.Touch and Input.Position.X
				or (Mouse and Mouse.X or Input.Position.X)
			local py = Input.UserInputType == Enum.UserInputType.Touch and Input.Position.Y
				or (Mouse and Mouse.Y or Input.Position.Y)

			local menuCanvas = Dropdown.UIElements.MenuCanvas
			local AbsPos, AbsSize = menuCanvas.AbsolutePosition, menuCanvas.AbsoluteSize

			local ButtonAbsPos = DropdownButton.AbsolutePosition
			local ButtonAbsSize = DropdownButton.AbsoluteSize

			local isClickOnDropdown = px >= ButtonAbsPos.X
				and px <= ButtonAbsPos.X + ButtonAbsSize.X
				and py >= ButtonAbsPos.Y
				and py <= ButtonAbsPos.Y + ButtonAbsSize.Y

			local isClickOnMenu = px >= AbsPos.X
				and px <= AbsPos.X + AbsSize.X
				and py >= AbsPos.Y
				and py <= AbsPos.Y + AbsSize.Y

			if not isClickOnDropdown and not isClickOnMenu then
				DropdownModule:Close()
			end
		end
	end)

	Creator.AddSignal(DropdownButton:GetPropertyChangedSignal("AbsolutePosition"), function()
		if Dropdown.UIElements.MenuCanvas and Dropdown.UIElements.MenuCanvas.Visible then
			UpdatePosition()
		end
	end)

	DropdownButton.Destroying:Once(function()
		if Dropdown.UIElements.MenuCanvas then
			Dropdown.UIElements.MenuCanvas:Destroy()
		end
	end)

	return DropdownModule
end

return DropdownMenu
