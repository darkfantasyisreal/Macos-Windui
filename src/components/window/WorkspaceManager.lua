local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local TweenService = cloneref(game:GetService("TweenService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local Players = cloneref(game:GetService("Players"))
local CoreGui = cloneref(game:GetService("CoreGui"))

local SHARED_KEY = "__WindUI_WorkspaceManager_v1"
local MANAGER_VERSION = 2

local DEFAULT_FONT = "rbxassetid://12187365364"
local CARD_W = 154
local CARD_H = 114
local CARD_GAP = 10
local SHELF_PAD_X = 12
local HEADER_H = 34
local STRIP_PAD_TOP = 6
local STRIP_PAD_BOTTOM = 8
local SHELF_H = HEADER_H + 1 + STRIP_PAD_TOP + CARD_H + STRIP_PAD_BOTTOM -- 163px compact
local MATCH_HEADER_H = 19
local MATCH_ROW_H = 28
local MATCH_MAX_H = 118

local function getSharedEnv()
	if typeof(getgenv) == "function" then
		local ok, env = pcall(getgenv)
		if ok and typeof(env) == "table" then
			return env
		end
	end
	if typeof(shared) == "table" then
		return shared
	end
	if typeof(_G) == "table" then
		return _G
	end
	return nil
end

local function getGuiParent()
	if typeof(gethui) == "function" then
		local ok, h = pcall(gethui)
		if ok and h then
			return h
		end
	end
	local okCore, core = pcall(function()
		return CoreGui
	end)
	if okCore and core then
		return core
	end
	local lp = Players and Players.LocalPlayer
	if lp then
		return lp:FindFirstChildOfClass("PlayerGui")
	end
	return nil
end

local function make(className, props, children)
	local inst = Instance.new(className)
	if props then
		for k, v in pairs(props) do
			if k ~= "Parent" then
				pcall(function()
					inst[k] = v
				end)
			end
		end
	end
	if children then
		for _, child in ipairs(children) do
			if child then
				child.Parent = inst
			end
		end
	end
	if props and props.Parent ~= nil then
		inst.Parent = props.Parent
	end
	return inst
end

local function tween(obj, dur, props, style, dir)
	if not obj then
		return nil
	end
	local ok, t = pcall(function()
		return TweenService:Create(
			obj,
			TweenInfo.new(dur or 0.18, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out),
			props
		)
	end)
	if ok and t then
		t:Play()
		return t
	end
	return nil
end

local function getLuminance(col)
	if typeof(col) ~= "Color3" then
		return 0.12
	end
	return col.R * 0.299 + col.G * 0.587 + col.B * 0.114
end

local function pickColor(theme, keys, fallback)
	if typeof(theme) == "table" then
		for _, key in ipairs(keys) do
			local v = theme[key]
			if typeof(v) == "Color3" then
				return v
			elseif typeof(v) == "string" and string.sub(v, 1, 1) == "#" then
				local ok, parsed = pcall(Color3.fromHex, v)
				if ok and parsed then
					return parsed
				end
			end
		end
	end
	return fallback
end

local function isColorTooNeutral(col)
	if typeof(col) ~= "Color3" then
		return true
	end
	local maxC = math.max(col.R, col.G, col.B)
	local minC = math.min(col.R, col.G, col.B)
	local sat = maxC - minC
	return sat < 0.08
end

local function isTintableIconName(icon, iconThemed)
	if iconThemed == false then
		return false
	end
	if iconThemed == true then
		return true
	end
	if type(icon) ~= "string" or icon == "" then
		return true
	end
	if
		string.find(icon, "^rbxassetid://")
		or string.find(icon, "^rbxasset://")
		or string.find(icon, "^http://")
		or string.find(icon, "^https://")
	then
		return false
	end
	return true
end

local function extractWorkspaceMeta(entry)
	local win = entry.Window
	local windUI = entry.WindUI
	local creator = entry.Creator
	local theme = (creator and creator.Theme) or (windUI and windUI.Theme) or {}

	local windowBg = pickColor(theme, { "WindowBackground", "Background" }, Color3.fromHex("#1C1C1F"))
	local isLight = getLuminance(windowBg) > 0.56
	local sidebarBg = pickColor(
		theme,
		{ "SidebarBackground", "Dialog", "PanelBackground" },
		isLight and Color3.fromHex("#ECEEF3") or Color3.fromHex("#242428")
	)
	local elementBg = pickColor(
		theme,
		{ "ElementBackground", "Button" },
		isLight and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2B2B30")
	)
	local textColor = pickColor(
		theme,
		{ "Text" },
		isLight and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F5F5F7")
	)
	local subTextColor = pickColor(
		theme,
		{ "Placeholder", "Icon" },
		isLight and Color3.fromHex("#6E6E73") or Color3.fromHex("#8E8E93")
	)
	local borderColor = pickColor(
		theme,
		{ "WindowBorder", "Outline" },
		isLight and Color3.fromHex("#000000") or Color3.fromHex("#FFFFFF")
	)
	local toggleColor = pickColor(theme, { "Toggle" }, Color3.fromHex("#30D158"))

	local accentColor = pickColor(theme, { "Primary", "TabIconActive", "Slider", "Accent" }, Color3.fromHex("#0A84FF"))
	if isColorTooNeutral(accentColor) then
		accentColor = pickColor(theme, { "Slider", "Checkbox", "Toggle" }, Color3.fromHex("#0A84FF"))
	end

	local activeTabTitle = ""
	local tabCount = 0
	if win and win.TabModule and typeof(win.TabModule.Tabs) == "table" then
		for idx, tab in pairs(win.TabModule.Tabs) do
			if typeof(tab) == "table" and not tab._IsWelcomeTab then
				tabCount = tabCount + 1
				if win.TabModule.SelectedTab == idx or win.CurrentTab == idx then
					activeTabTitle = tostring(tab.Title or "")
				end
			end
		end
		if activeTabTitle == "" and win.CurrentTab and win.TabModule.Tabs[win.CurrentTab] then
			local ct = win.TabModule.Tabs[win.CurrentTab]
			if typeof(ct) == "table" then
				activeTabTitle = tostring(ct.Title or "")
			end
		end
	end

	local bgImage = ""
	local bgTrans = (win and tonumber(win.BackgroundImageTransparency)) or 0
	if win and win.UIElements and win.UIElements.Main then
		local bgObj = win.UIElements.Main:FindFirstChild("BackgroundImage")
		if bgObj and bgObj:IsA("ImageLabel") and type(bgObj.Image) == "string" and bgObj.Image ~= "" then
			bgImage = bgObj.Image
		end
	end
	if bgImage == "" and win and type(win.Background) == "string" then
		if
			string.find(win.Background, "^rbxassetid://")
			or string.find(win.Background, "^rbxasset://")
			or string.find(win.Background, "^rbxthumb://")
		then
			bgImage = win.Background
		end
	end

	local hasNavBar = false
	if win and win.NavBar and not win.NavBar.Destroyed then
		hasNavBar = (win.NavBar.Enabled == true) and (not win.NavBar.UserHidden) and (not win.Closed)
	end

	local themeName = (typeof(theme) == "table" and type(theme.Name) == "string" and theme.Name ~= "") and theme.Name
		or "MacOS"

	return {
		Id = entry.Id,
		Title = tostring((win and win.Title) or "WindUI"),
		Author = tostring((win and win.Author) or ""),
		Icon = win and win.Icon or "sfsymbols:squareStack3dUp",
		IconThemed = win and win.IconThemed,
		LayoutMode = (win and win.LayoutMode) or "Classic",
		ThemeName = themeName,
		IsLight = isLight,
		WindowBg = windowBg,
		SidebarBg = sidebarBg,
		ElementBg = elementBg,
		TextColor = textColor,
		SubTextColor = subTextColor,
		BorderColor = borderColor,
		AccentColor = accentColor,
		ToggleColor = toggleColor,
		ActiveTabTitle = activeTabTitle,
		TabCount = tabCount,
		BackgroundImage = bgImage,
		BackgroundImageTransparency = bgTrans,
		IsMinimized = win and win.Closed == true or false,
		IsLibraryHidden = win and win.LibraryHidden == true or false,
		HasNavBar = hasNavBar,
		NavBarPosition = (win and win.NavBar and win.NavBar.Position) or (win and win.NavBarPosition) or "Bottom",
		Font = (creator and creator.Font) or DEFAULT_FONT,
	}
end

local SEARCH_ELEMENT_ICONS = {
	Tab = { "sfsymbols:rectangleStack", "table-of-contents" },
	Workspace = { "sfsymbols:macwindow", "layout-grid" },
	Toggle = { "sfsymbols:switch2", "toggle-right" },
	Slider = { "sfsymbols:sliderHorizontal3", "sliders-horizontal" },
	RangeSlider = { "sfsymbols:sliderHorizontal3", "sliders-horizontal" },
	Dropdown = { "sfsymbols:chevronUpChevronDown", "chevrons-up-down" },
	Button = { "sfsymbols:handTap", "square-mouse-pointer" },
	Keybind = { "sfsymbols:command", "command" },
	Input = { "sfsymbols:characterCursorIbeam", "text-cursor-input" },
	Colorpicker = { "sfsymbols:paintpalette", "palette" },
	Segmented = { "sfsymbols:squareGrid2x2", "layout-grid" },
	ProgressBar = { "sfsymbols:chartBar", "chart-bar" },
	Paragraph = { "sfsymbols:docText", "type" },
	Code = { "sfsymbols:chevronLeftForwardslashChevronRight", "terminal" },
	Console = { "sfsymbols:terminal", "terminal" },
	StatCard = { "sfsymbols:waveformPathEcg", "activity" },
	Image = { "sfsymbols:photo", "image" },
	Viewport = { "sfsymbols:cube", "box" },
	Section = { "sfsymbols:folder", "folder" },
}

local SEARCH_SKIP_TYPES = {
	Space = true,
	Divider = true,
	Section = true,
	Group = true,
	HStack = true,
	VStack = true,
}

local function trimQuery(q)
	if type(q) ~= "string" then
		return ""
	end
	return (string.gsub(q, "^%s*(.-)%s*$", "%1"))
end

local function scoreTextMatch(str, queryLower)
	if type(str) ~= "string" or str == "" or queryLower == "" then
		return 0
	end
	local lower = string.lower(str)
	if lower == queryLower then
		return 100
	end
	local pos = string.find(lower, queryLower, 1, true)
	if pos then
		if pos == 1 then
			return 86
		end
		local prev = string.byte(lower, pos - 1)
		if prev == 32 or prev == 95 or prev == 45 or prev == 47 or prev == 58 or prev == 46 then
			return 74
		end
		return 58
	end
	-- Compact linear subsequence fallback for abbreviations like "ws" -> "Walk Speed"
	local qLen = #queryLower
	local sLen = #lower
	if qLen >= 2 and qLen <= 16 and sLen <= 72 then
		local qi = 1
		local qByte = string.byte(queryLower, 1)
		for si = 1, sLen do
			if string.byte(lower, si) == qByte then
				qi = qi + 1
				if qi > qLen then
					return 22
				end
				qByte = string.byte(queryLower, qi)
			end
		end
	end
	return 0
end

local function getElementSectionTitle(elem, tab)
	if typeof(elem) ~= "table" then
		return nil
	end
	local cursor = elem._ParentTable
	local guard = 0
	while typeof(cursor) == "table" and cursor ~= tab and guard < 6 do
		guard = guard + 1
		if cursor.__type == "Section" and type(cursor.Title) == "string" and cursor.Title ~= "" then
			return cursor.Title
		end
		cursor = cursor._ParentTable
	end
	return nil
end

local function formatElementValueBadge(elem)
	if typeof(elem) ~= "table" then
		return nil, nil
	end
	local t = elem.__type
	if t == "Toggle" then
		local isOn = elem.Value == true
		return isOn and "ON" or "OFF", isOn
	elseif t == "Slider" then
		if typeof(elem.Value) == "table" and elem.Value.Default ~= nil then
			return tostring(elem.Value.Default), nil
		elseif type(elem.Value) == "number" then
			return tostring(elem.Value), nil
		end
	elseif t == "RangeSlider" then
		if typeof(elem.Value) == "table" and typeof(elem.Value.Default) == "table" then
			local a, b = elem.Value.Default[1], elem.Value.Default[2]
			if a ~= nil and b ~= nil then
				return tostring(a) .. "-" .. tostring(b), nil
			end
		end
	elseif t == "Keybind" then
		if type(elem.Value) == "string" and elem.Value ~= "" and elem.Value ~= "None" then
			return elem.Value, nil
		end
	elseif t == "Segmented" then
		if type(elem.Value) == "string" and elem.Value ~= "" then
			return elem.Value, nil
		end
	elseif t == "Dropdown" then
		if type(elem.Value) == "string" and elem.Value ~= "" then
			return elem.Value, nil
		elseif typeof(elem.Value) == "table" then
			if type(elem.Value.Title) == "string" and elem.Value.Title ~= "" then
				return elem.Value.Title, nil
			elseif #elem.Value > 0 then
				return tostring(#elem.Value) .. " sel", nil
			end
		end
	end
	return nil, nil
end

local function createManager()
	local Manager = {
		Version = MANAGER_VERSION,
		Workspaces = {},
		ById = {},
		ActiveId = nil,
		NextSeq = 0,
		IsOpen = false,
		SearchQuery = "",
		Listeners = {},
		_animToken = 0,
		_overlay = nil,
		_overlayConns = {},
		_cardConns = {},
		_matchConns = {},
		_lastFilteredWorkspaces = {},
		_lastMatchedItems = {},
	}

	local function disconnectList(list)
		for i = #list, 1, -1 do
			local conn = list[i]
			list[i] = nil
			if conn and conn.Disconnect then
				pcall(function()
					conn:Disconnect()
				end)
			end
		end
	end

	local function trackOverlay(sig, fn)
		if not sig or not sig.Connect then
			return nil
		end
		local ok, conn = pcall(function()
			return sig:Connect(fn)
		end)
		if ok and conn then
			table.insert(Manager._overlayConns, conn)
			return conn
		end
		return nil
	end

	local function trackCard(sig, fn)
		if not sig or not sig.Connect then
			return nil
		end
		local ok, conn = pcall(function()
			return sig:Connect(fn)
		end)
		if ok and conn then
			table.insert(Manager._cardConns, conn)
			return conn
		end
		return nil
	end

	local function trackMatch(sig, fn)
		if not sig or not sig.Connect then
			return nil
		end
		local ok, conn = pcall(function()
			return sig:Connect(fn)
		end)
		if ok and conn then
			table.insert(Manager._matchConns, conn)
			return conn
		end
		return nil
	end

	local function notifyListeners(reason, payload)
		for i = #Manager.Listeners, 1, -1 do
			local fn = Manager.Listeners[i]
			if type(fn) == "function" then
				pcall(fn, reason, payload)
			end
		end
	end

	local function pruneDestroyed()
		local changed = false
		for i = #Manager.Workspaces, 1, -1 do
			local entry = Manager.Workspaces[i]
			local win = entry and entry.Window
			local dead = (not win) or (win.Destroyed == true)
			if not dead and entry.WindUI and entry.WindUI.ScreenGui then
				if entry.WindUI.ScreenGui.Parent == nil then
					dead = true
				end
			end
			if dead then
				Manager.ById[entry.Id] = nil
				table.remove(Manager.Workspaces, i)
				if Manager.ActiveId == entry.Id then
					Manager.ActiveId = nil
				end
				changed = true
			end
		end
		if changed and not Manager.ActiveId and #Manager.Workspaces > 0 then
			Manager.ActiveId = Manager.Workspaces[#Manager.Workspaces].Id
		end
		return changed
	end

	local function setEntrySurfaceEnabled(entry, enabled)
		local windUI = entry.WindUI
		local win = entry.Window
		if not win or win.Destroyed then
			return
		end

		if enabled then
			win.WorkspaceSuspended = false
			if windUI then
				if windUI.ScreenGui and windUI.ScreenGui.Parent then
					windUI.ScreenGui.Enabled = true
				end
				if windUI.DropdownGui and windUI.DropdownGui.Parent then
					windUI.DropdownGui.Enabled = true
				end
				if windUI.TooltipGui and windUI.TooltipGui.Parent then
					windUI.TooltipGui.Enabled = true
				end
				if entry._preSuspendAcrylic and not win.Closed and not win.LibraryHidden then
					pcall(function()
						windUI:ToggleAcrylic(true)
					end)
				end
				entry._preSuspendAcrylic = nil
			end
			if win.NavBar and not win.NavBar.Destroyed then
				if win.NavBar.RefreshUtilityState then
					pcall(function()
						win.NavBar:RefreshUtilityState()
					end)
				end
				if win.NavBar.SyncActiveLens then
					pcall(function()
						win.NavBar:SyncActiveLens(true)
					end)
				end
			end
		else
			win.WorkspaceSuspended = true
			if win.CloseSearch then
				pcall(function()
					win:CloseSearch(true)
				end)
			end
			if win.NavBar and not win.NavBar.Destroyed then
				if win.NavBar.CancelScrub then
					pcall(function()
						win.NavBar:CancelScrub()
					end)
				end
				if win.NavBar.HubInfoOpen and win.NavBar.HideHubInfo then
					pcall(function()
						win.NavBar:HideHubInfo(false)
					end)
				end
			end
			if windUI then
				entry._preSuspendAcrylic = win.Acrylic == true
				if entry._preSuspendAcrylic then
					pcall(function()
						windUI:ToggleAcrylic(false)
					end)
				end
				if windUI.ScreenGui and windUI.ScreenGui.Parent then
					windUI.ScreenGui.Enabled = false
				end
				if windUI.DropdownGui and windUI.DropdownGui.Parent then
					windUI.DropdownGui.Enabled = false
				end
				if windUI.TooltipGui and windUI.TooltipGui.Parent then
					windUI.TooltipGui.Enabled = false
				end
			end
		end
	end

	local function resolveEntryIcon(entry, iconName)
		if type(iconName) ~= "string" or iconName == "" then
			return nil
		end
		if
			string.find(iconName, "^rbxassetid://")
			or string.find(iconName, "^rbxasset://")
			or string.find(iconName, "^rbxthumb://")
		then
			return { iconName, nil }
		end
		if entry and entry.Creator and entry.Creator.Icon then
			local ok, res = pcall(entry.Creator.Icon, iconName)
			if ok and typeof(res) == "table" and res[1] then
				return res
			end
		end
		for _, ws in ipairs(Manager.Workspaces) do
			if ws.Creator and ws.Creator.Icon then
				local ok, res = pcall(ws.Creator.Icon, iconName)
				if ok and typeof(res) == "table" and res[1] then
					return res
				end
			end
		end
		return nil
	end

	local function resolveTypeIcon(entry, elemType, customIcon)
		if type(customIcon) == "string" and customIcon ~= "" then
			local resolved = resolveEntryIcon(entry, customIcon)
			if resolved then
				return resolved, isTintableIconName(customIcon, nil)
			end
		end
		local pair = SEARCH_ELEMENT_ICONS[elemType]
		if pair then
			local primary = resolveEntryIcon(entry, pair[1])
			if primary then
				return primary, true
			end
			local fallback = resolveEntryIcon(entry, pair[2])
			if fallback then
				return fallback, true
			end
		end
		local def = resolveEntryIcon(entry, "sfsymbols:circleFill") or resolveEntryIcon(entry, "circle-dot")
		return def, true
	end

	local function applyIconToImage(imgLabel, iconData, tintColor, isTintable)
		if not iconData or not iconData[1] then
			imgLabel.Visible = false
			return
		end
		imgLabel.Visible = true
		imgLabel.Image = iconData[1]
		if iconData[2] and iconData[2].ImageRectSize then
			imgLabel.ImageRectSize = iconData[2].ImageRectSize
			imgLabel.ImageRectOffset = iconData[2].ImageRectPosition or Vector2.zero
		else
			imgLabel.ImageRectSize = Vector2.zero
			imgLabel.ImageRectOffset = Vector2.zero
		end
		imgLabel.ImageColor3 = isTintable and tintColor or Color3.new(1, 1, 1)
	end

	local function destroyOverlay()
		disconnectList(Manager._cardConns)
		disconnectList(Manager._matchConns)
		disconnectList(Manager._overlayConns)
		if Manager._overlay and Manager._overlay.Gui then
			pcall(function()
				Manager._overlay.Gui:Destroy()
			end)
		end
		Manager._overlay = nil
		Manager.IsOpen = false
	end

	local function getViewportSize()
		local cam = workspace and workspace.CurrentCamera
		if cam and cam.ViewportSize and cam.ViewportSize.X > 0 and cam.ViewportSize.Y > 0 then
			return cam.ViewportSize
		end
		return Vector2.new(1280, 720)
	end

	local function getActiveEntry()
		pruneDestroyed()
		if Manager.ActiveId and Manager.ById[Manager.ActiveId] then
			return Manager.ById[Manager.ActiveId]
		end
		if #Manager.Workspaces > 0 then
			Manager.ActiveId = Manager.Workspaces[#Manager.Workspaces].Id
			return Manager.Workspaces[#Manager.Workspaces]
		end
		return nil
	end

	function Manager:Search(query, opts)
		pruneDestroyed()
		opts = typeof(opts) == "table" and opts or {}
		local trimmed = trimQuery(query)
		local queryLower = string.lower(trimmed)
		local limit = tonumber(opts.Limit) or 28
		local filterWindow = opts.Window
		local includeOtherWorkspaces = opts.IncludeOtherWorkspaces ~= false

		local matchedWorkspaces = {}
		local items = {}

		for wsIndex, entry in ipairs(Manager.Workspaces) do
			local win = entry.Window
			if win and not win.Destroyed then
				local isTargetWin = (not filterWindow) or (win == filterWindow)
				if isTargetWin or includeOtherWorkspaces then
					local meta = extractWorkspaceMeta(entry)
					local isActiveWs = (entry.Id == Manager.ActiveId)
					local activeBonus = isActiveWs and 18 or 0
					local wsDirectScore = 0

					if queryLower == "" then
						wsDirectScore = 10 + activeBonus
					else
						wsDirectScore = math.max(
							scoreTextMatch(meta.Title, queryLower),
							math.floor(scoreTextMatch(meta.ActiveTabTitle, queryLower) * 0.72),
							math.floor(scoreTextMatch(meta.ThemeName, queryLower) * 0.55),
							math.floor(scoreTextMatch(tostring(win.Author or ""), queryLower) * 0.65),
							math.floor(scoreTextMatch(tostring(win.Desc or ""), queryLower) * 0.55)
						)
					end

					local wsMatchCount = 0
					local wsBestItemScore = 0
					local wsTopMatchTitle = nil

					if queryLower ~= "" and win.TabModule and typeof(win.TabModule.Tabs) == "table" then
						local orderedTabs = {}
						for tabIdx, tab in pairs(win.TabModule.Tabs) do
							if typeof(tab) == "table" and not tab._IsWelcomeTab then
								table.insert(orderedTabs, { idx = tabIdx, tab = tab })
							end
						end
						table.sort(orderedTabs, function(a, b)
							return (tonumber(a.idx) or 0) < (tonumber(b.idx) or 0)
						end)

						local seenElements = {}
						for _, tabWrap in ipairs(orderedTabs) do
							local tab = tabWrap.tab
							local tabTitle = tostring(tab.Title or "Tab")
							local tabScore = scoreTextMatch(tabTitle, queryLower)
							if tabScore > 0 then
								local totalTabScore = tabScore + activeBonus + 4
								wsMatchCount = wsMatchCount + 1
								if totalTabScore > wsBestItemScore then
									wsBestItemScore = totalTabScore
									wsTopMatchTitle = tabTitle
								end
								table.insert(items, {
									Kind = "Tab",
									Score = totalTabScore,
									Title = tabTitle,
									Desc = "",
									Subtitle = isActiveWs and "Tab" or (meta.Title .. " • Tab"),
									TypeLabel = "Tab",
									ValueText = nil,
									ToggleOn = nil,
									IconName = tab.Icon,
									ElementType = "Tab",
									Entry = entry,
									WorkspaceId = entry.Id,
									WorkspaceTitle = meta.Title,
									IsActiveWorkspace = isActiveWs,
									Window = win,
									Tab = tab,
									TabIndex = tab.Index or tabWrap.idx,
									Element = nil,
								})
							end

							if typeof(tab.Elements) == "table" then
								for _, elem in ipairs(tab.Elements) do
									if
										typeof(elem) == "table"
										and not seenElements[elem]
										and not SEARCH_SKIP_TYPES[elem.__type]
									then
										seenElements[elem] = true
										local eTitle = type(elem.Title) == "string" and elem.Title or ""
										local eDesc = type(elem.Desc) == "string" and elem.Desc or ""
										local eFlag = type(elem.Flag) == "string" and elem.Flag or ""
										local eType = type(elem.__type) == "string" and elem.__type or "Element"
										if eTitle ~= "" or eDesc ~= "" or eFlag ~= "" then
											local secTitle = getElementSectionTitle(elem, tab)
											local sTitle = scoreTextMatch(eTitle, queryLower)
											local sFlag = math.floor(scoreTextMatch(eFlag, queryLower) * 0.85)
											local sDesc = math.floor(scoreTextMatch(eDesc, queryLower) * 0.65)
											local sSec = secTitle and math.floor(scoreTextMatch(secTitle, queryLower) * 0.62) or 0
											local sType = math.floor(scoreTextMatch(eType, queryLower) * 0.50)
											local sTab = math.floor(tabScore * 0.48)
											local best = math.max(sTitle, sFlag, sDesc, sSec, sType, sTab)
											if best > 0 then
												local totalScore = best + activeBonus
												wsMatchCount = wsMatchCount + 1
												if totalScore > wsBestItemScore then
													wsBestItemScore = totalScore
													wsTopMatchTitle = eTitle ~= "" and eTitle or eType
												end
												local breadcrumb = secTitle and (tabTitle .. " › " .. secTitle) or tabTitle
												local valText, toggleOn = formatElementValueBadge(elem)
												table.insert(items, {
													Kind = "Element",
													Score = totalScore,
													Title = eTitle ~= "" and eTitle or (eFlag ~= "" and eFlag or eType),
													Desc = eDesc,
													Subtitle = breadcrumb,
													TypeLabel = eType,
													ValueText = valText,
													ToggleOn = toggleOn,
													IconName = nil,
													ElementType = eType,
													Entry = entry,
													WorkspaceId = entry.Id,
													WorkspaceTitle = meta.Title,
													IsActiveWorkspace = isActiveWs,
													Window = win,
													Tab = tab,
													TabIndex = tab.Index or tabWrap.idx,
													Element = elem,
												})
											end
										end
									end
								end
							end
						end
					end

					if queryLower == "" or wsDirectScore > 0 or wsMatchCount > 0 then
						local combinedWsScore = math.max(wsDirectScore + activeBonus, wsBestItemScore)
						table.insert(matchedWorkspaces, {
							Index = wsIndex,
							Entry = entry,
							Meta = meta,
							Score = combinedWsScore,
							DirectScore = wsDirectScore,
							MatchCount = wsMatchCount,
							TopMatchTitle = wsTopMatchTitle,
							IsActive = isActiveWs,
						})
					end
				end
			end
		end

		if queryLower ~= "" then
			table.sort(matchedWorkspaces, function(a, b)
				if a.Score ~= b.Score then
					return a.Score > b.Score
				end
				return a.Index < b.Index
			end)
			table.sort(items, function(a, b)
				if a.Score ~= b.Score then
					return a.Score > b.Score
				end
				if a.IsActiveWorkspace ~= b.IsActiveWorkspace then
					return a.IsActiveWorkspace
				end
				return string.lower(a.Title) < string.lower(b.Title)
			end)
		end

		local totalItems = #items
		if totalItems > limit then
			local trimmedItems = {}
			for i = 1, limit do
				trimmedItems[i] = items[i]
			end
			items = trimmedItems
		end

		return {
			Query = trimmed,
			Workspaces = matchedWorkspaces,
			Items = items,
			TotalItems = totalItems,
		}
	end

	function Manager:JumpTo(result)
		if typeof(result) ~= "table" then
			return false
		end
		local wsId = result.WorkspaceId or (result.Entry and result.Entry.Id)
		if wsId and wsId ~= Manager.ActiveId then
			Manager:SwitchTo(wsId, true)
		end

		local win = result.Window or (result.Entry and result.Entry.Window)
		if not win or win.Destroyed then
			return false
		end

		if win.Closed and win.Open then
			pcall(function()
				win:Open()
			end)
		elseif win.LibraryHidden and win.SetLibraryHidden then
			pcall(function()
				win:SetLibraryHidden(false)
			end)
		end

		local tab = result.Tab
		if tab then
			if tab.Select then
				pcall(function()
					tab:Select()
				end)
			elseif win.TabModule and win.TabModule.SelectTab and result.TabIndex then
				pcall(function()
					win.TabModule:SelectTab(result.TabIndex)
				end)
			end
			if result.Element and tab.ScrollToTheElement then
				task.defer(function()
					if win and not win.Destroyed and tab.ScrollToTheElement then
						pcall(function()
							tab:ScrollToTheElement(result.Element)
						end)
					end
				end)
			end
		end

		return true
	end

	local function ensureOverlay()
		if Manager._overlay and Manager._overlay.Gui and Manager._overlay.Gui.Parent then
			return Manager._overlay
		end

		destroyOverlay()

		local parent = getGuiParent()
		if not parent then
			return nil
		end

		local gui = make("ScreenGui", {
			Name = "WindUI/WorkspaceSwitcher",
			DisplayOrder = 10050,
			IgnoreGuiInset = true,
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Enabled = false,
			Parent = parent,
		})

		local scrim = make("TextButton", {
			Name = "Scrim",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0, 0),
			BackgroundColor3 = Color3.fromRGB(8, 9, 12),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 1,
			Parent = gui,
		})

		local shelfScale = make("UIScale", {
			Scale = 0.95,
		})

		local shelfShadow = make("Frame", {
			Name = "ShelfShadow",
			Size = UDim2.fromOffset(340, SHELF_H + 14),
			Position = UDim2.new(0.5, 0, 1, -60),
			AnchorPoint = Vector2.new(0.5, 1),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.78,
			BorderSizePixel = 0,
			ZIndex = 2,
			Parent = gui,
		}, {
			make("UICorner", { CornerRadius = UDim.new(0, 18) }),
		})

		local shelfStroke = make("UIStroke", {
			Thickness = 1,
			Color = Color3.fromRGB(255, 255, 255),
			Transparency = 0.84,
		})

		local shelfGradient = make("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(232, 236, 242)),
			}),
		})

		local shelfTopMeniscus = make("Frame", {
			Name = "TopMeniscus",
			Size = UDim2.new(1, -28, 0, 1),
			Position = UDim2.new(0.5, 0, 0, 1),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.56,
			BorderSizePixel = 0,
			ZIndex = 6,
		}, {
			make("UICorner", { CornerRadius = UDim.new(1, 0) }),
			make("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0.0, 1),
					NumberSequenceKeypoint.new(0.22, 0.28),
					NumberSequenceKeypoint.new(0.50, 0.0),
					NumberSequenceKeypoint.new(0.78, 0.28),
					NumberSequenceKeypoint.new(1.0, 1),
				}),
			}),
		})

		local shelf = make("Frame", {
			Name = "Shelf",
			Size = UDim2.fromOffset(368, SHELF_H),
			Position = UDim2.new(0.5, 0, 1, -66),
			AnchorPoint = Vector2.new(0.5, 1),
			BackgroundColor3 = Color3.fromHex("#1E1F24"),
			BackgroundTransparency = 0,
			BorderSizePixel = 0,
			Active = true,
			ClipsDescendants = true,
			ZIndex = 3,
			Parent = gui,
		}, {
			make("UICorner", { CornerRadius = UDim.new(0, 14) }),
			shelfStroke,
			shelfGradient,
			shelfTopMeniscus,
			shelfScale,
		})

		-- Header row (compact 34px)
		local headerTitle = make("TextLabel", {
			Name = "Title",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			BackgroundTransparency = 1,
			Text = "Workspaces",
			TextSize = 12,
			FontFace = Font.new(DEFAULT_FONT, Enum.FontWeight.SemiBold),
			TextColor3 = Color3.fromHex("#F5F5F7"),
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = 1,
		})

		local countBadgeText = make("TextLabel", {
			Name = "CountText",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			BackgroundTransparency = 1,
			Text = "1",
			TextSize = 10,
			FontFace = Font.new(DEFAULT_FONT, Enum.FontWeight.Medium),
			TextColor3 = Color3.fromHex("#A1A1A6"),
			TextXAlignment = Enum.TextXAlignment.Center,
		})

		local countBadge = make("Frame", {
			Name = "CountBadge",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 16),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.91,
			BorderSizePixel = 0,
			LayoutOrder = 2,
		}, {
			make("UICorner", { CornerRadius = UDim.new(0, 999) }),
			make("UIPadding", {
				PaddingLeft = UDim.new(0, 6),
				PaddingRight = UDim.new(0, 6),
			}),
			countBadgeText,
		})

		local headerLeft = make("Frame", {
			Name = "Left",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			Position = UDim2.fromOffset(SHELF_PAD_X, 0),
			BackgroundTransparency = 1,
		}, {
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 6),
			}),
			headerTitle,
			countBadge,
		})

		-- Compact native macOS inline search pill inside Workspace Shelf header
		local searchIcon = make("ImageLabel", {
			Name = "SearchIcon",
			Size = UDim2.fromOffset(11, 11),
			Position = UDim2.new(0, 7, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundTransparency = 1,
			ImageColor3 = Color3.fromHex("#98989F"),
			ZIndex = 2,
		})

		local searchClearIcon = make("ImageLabel", {
			Name = "ClearIcon",
			Size = UDim2.fromOffset(8, 8),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ImageColor3 = Color3.fromHex("#D1D1D6"),
		})

		local searchClearFallback = make("TextLabel", {
			Name = "Fallback",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "×",
			TextSize = 11,
			FontFace = Font.new(DEFAULT_FONT, Enum.FontWeight.Medium),
			TextColor3 = Color3.fromHex("#D1D1D6"),
			Visible = false,
		})

		local searchClearBtn = make("TextButton", {
			Name = "SearchClearBtn",
			Size = UDim2.fromOffset(14, 14),
			Position = UDim2.new(1, -4, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Visible = false,
			ZIndex = 3,
		}, {
			make("UICorner", { CornerRadius = UDim.new(0, 999) }),
			searchClearIcon,
			searchClearFallback,
		})

		local searchBox = make("TextBox", {
			Name = "WorkspaceSearchBox",
			Size = UDim2.new(1, -42, 1, 0),
			Position = UDim2.fromOffset(22, 0),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			PlaceholderText = "Search...",
			TextSize = 11,
			FontFace = Font.new(DEFAULT_FONT, Enum.FontWeight.Regular),
			TextColor3 = Color3.fromHex("#F5F5F7"),
			PlaceholderColor3 = Color3.fromHex("#8E8E93"),
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			ClipsDescendants = true,
			ZIndex = 2,
		})

		local searchWrapStroke = make("UIStroke", {
			Thickness = 1,
			Color = Color3.fromRGB(255, 255, 255),
			Transparency = 0.88,
		})

		local searchWrap = make("Frame", {
			Name = "SearchWrap",
			Size = UDim2.fromOffset(132, 22),
			BackgroundColor3 = Color3.fromRGB(0, 0, 0),
			BackgroundTransparency = 0.72,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			LayoutOrder = 1,
		}, {
			make("UICorner", { CornerRadius = UDim.new(0, 7) }),
			searchWrapStroke,
			searchIcon,
			searchBox,
			searchClearBtn,
		})

		local keybindsIcon = make("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(11, 11),
			BackgroundTransparency = 1,
			ImageColor3 = Color3.fromHex("#D1D1D6"),
			LayoutOrder = 1,
		})

		local keybindsLabel = make("TextLabel", {
			Name = "Label",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			BackgroundTransparency = 1,
			Text = "Keybinds",
			TextSize = 10,
			FontFace = Font.new(DEFAULT_FONT, Enum.FontWeight.Medium),
			TextColor3 = Color3.fromHex("#D1D1D6"),
			LayoutOrder = 2,
		})

		local keybindsBtnStroke = make("UIStroke", {
			Thickness = 1,
			Color = Color3.fromRGB(255, 255, 255),
			Transparency = 0.88,
		})

		local keybindsBtn = make("TextButton", {
			Name = "KeybindsBtn",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 22),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.93,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = 2,
		}, {
			make("UICorner", { CornerRadius = UDim.new(0, 7) }),
			keybindsBtnStroke,
			make("UIPadding", {
				PaddingLeft = UDim.new(0, 6),
				PaddingRight = UDim.new(0, 6),
			}),
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 4),
			}),
			keybindsIcon,
			keybindsLabel,
		})

		local closeBtnIcon = make("ImageLabel", {
			Name = "Icon",
			Size = UDim2.fromOffset(11, 11),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ImageColor3 = Color3.fromHex("#D1D1D6"),
		})

		local closeBtnFallback = make("TextLabel", {
			Name = "FallbackX",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "×",
			TextSize = 14,
			FontFace = Font.new(DEFAULT_FONT, Enum.FontWeight.Medium),
			TextColor3 = Color3.fromHex("#D1D1D6"),
			Visible = false,
		})

		local closeBtn = make("TextButton", {
			Name = "CloseBtn",
			Size = UDim2.fromOffset(22, 22),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = 3,
		}, {
			make("UICorner", { CornerRadius = UDim.new(0, 7) }),
			closeBtnIcon,
			closeBtnFallback,
		})

		local headerRight = make("Frame", {
			Name = "Right",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			Position = UDim2.new(1, -SHELF_PAD_X, 0, 0),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
		}, {
			make("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 5),
			}),
			searchWrap,
			keybindsBtn,
			closeBtn,
		})

		local header = make("Frame", {
			Name = "Header",
			Size = UDim2.new(1, 0, 0, HEADER_H),
			BackgroundTransparency = 1,
			ZIndex = 4,
			Parent = shelf,
		}, {
			headerLeft,
			headerRight,
		})

		local divider = make("Frame", {
			Name = "Divider",
			Size = UDim2.new(1, -SHELF_PAD_X * 2, 0, 1),
			Position = UDim2.new(0.5, 0, 0, HEADER_H),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.90,
			BorderSizePixel = 0,
			ZIndex = 4,
			Parent = shelf,
		})

		local cardsListLayout = make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, CARD_GAP),
		})

		local cardsScroll = make("ScrollingFrame", {
			Name = "CardsScroll",
			Size = UDim2.new(1, 0, 0, CARD_H + STRIP_PAD_TOP + STRIP_PAD_BOTTOM),
			Position = UDim2.fromOffset(0, HEADER_H + 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 2,
			ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255),
			ScrollBarImageTransparency = 0.72,
			ScrollingDirection = Enum.ScrollingDirection.X,
			CanvasSize = UDim2.fromOffset(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			ClipsDescendants = true,
			ZIndex = 4,
			Parent = shelf,
		}, {
			make("UIPadding", {
				PaddingTop = UDim.new(0, STRIP_PAD_TOP),
				PaddingBottom = UDim.new(0, STRIP_PAD_BOTTOM),
				PaddingLeft = UDim.new(0, SHELF_PAD_X),
				PaddingRight = UDim.new(0, SHELF_PAD_X),
			}),
			cardsListLayout,
		})

		-- Collapsible cross-workspace matched elements strip (0px height unless user types a query with hits)
		local matchDivider = make("Frame", {
			Name = "MatchDivider",
			Size = UDim2.new(1, -SHELF_PAD_X * 2, 0, 1),
			Position = UDim2.new(0.5, 0, 0, SHELF_H),
			AnchorPoint = Vector2.new(0.5, 0),
			BackgroundColor3 = Color3.fromRGB(255, 255, 255),
			BackgroundTransparency = 0.90,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 4,
			Parent = shelf,
		})

		local matchHeaderTitle = make("TextLabel", {
			Name = "Title",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			Position = UDim2.fromOffset(SHELF_PAD_X, 0),
			BackgroundTransparency = 1,
			Text = "Elements & Tabs",
			TextSize = 10,
			FontFace = Font.new(DEFAULT_FONT, Enum.FontWeight.SemiBold),
			TextColor3 = Color3.fromHex("#8E8E93"),
			TextXAlignment = Enum.TextXAlignment.Left,
		})

		local matchHeaderCount = make("TextLabel", {
			Name = "Count",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 1, 0),
			Position = UDim2.new(1, -SHELF_PAD_X, 0, 0),
			AnchorPoint = Vector2.new(1, 0),
			BackgroundTransparency = 1,
			Text = "",
			TextSize = 10,
			FontFace = Font.new(DEFAULT_FONT, Enum.FontWeight.Medium),
			TextColor3 = Color3.fromHex("#8E8E93"),
			TextXAlignment = Enum.TextXAlignment.Right,
		})

		local matchHeader = make("Frame", {
			Name = "MatchHeader",
			Size = UDim2.new(1, 0, 0, MATCH_HEADER_H),
			Position = UDim2.fromOffset(0, SHELF_H + 3),
			BackgroundTransparency = 1,
			Visible = false,
			ZIndex = 4,
			Parent = shelf,
		}, {
			matchHeaderTitle,
			matchHeaderCount,
		})

		local matchListLayout = make("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Left,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 2),
		})

		local matchScroll = make("ScrollingFrame", {
			Name = "MatchScroll",
			Size = UDim2.new(1, 0, 0, 0),
			Position = UDim2.fromOffset(0, SHELF_H + 3 + MATCH_HEADER_H),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ScrollBarThickness = 2,
			ScrollBarImageColor3 = Color3.fromRGB(255, 255, 255),
			ScrollBarImageTransparency = 0.72,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			CanvasSize = UDim2.fromOffset(0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			ClipsDescendants = true,
			Visible = false,
			ZIndex = 4,
			Parent = shelf,
		}, {
			make("UIPadding", {
				PaddingTop = UDim.new(0, 2),
				PaddingBottom = UDim.new(0, 6),
				PaddingLeft = UDim.new(0, SHELF_PAD_X - 2),
				PaddingRight = UDim.new(0, SHELF_PAD_X - 2),
			}),
			matchListLayout,
		})

		local overlay = {
			Gui = gui,
			Scrim = scrim,
			Shelf = shelf,
			ShelfShadow = shelfShadow,
			ShelfScale = shelfScale,
			ShelfStroke = shelfStroke,
			ShelfGradient = shelfGradient,
			ShelfTopMeniscus = shelfTopMeniscus,
			HeaderTitle = headerTitle,
			CountBadge = countBadge,
			CountBadgeText = countBadgeText,
			SearchWrap = searchWrap,
			SearchWrapStroke = searchWrapStroke,
			SearchIcon = searchIcon,
			SearchBox = searchBox,
			SearchClearBtn = searchClearBtn,
			SearchClearIcon = searchClearIcon,
			SearchClearFallback = searchClearFallback,
			KeybindsBtn = keybindsBtn,
			KeybindsBtnStroke = keybindsBtnStroke,
			KeybindsIcon = keybindsIcon,
			KeybindsLabel = keybindsLabel,
			CloseBtn = closeBtn,
			CloseBtnIcon = closeBtnIcon,
			CloseBtnFallback = closeBtnFallback,
			Divider = divider,
			CardsScroll = cardsScroll,
			CardsLayout = cardsListLayout,
			MatchDivider = matchDivider,
			MatchHeader = matchHeader,
			MatchHeaderTitle = matchHeaderTitle,
			MatchHeaderCount = matchHeaderCount,
			MatchScroll = matchScroll,
			MatchLayout = matchListLayout,
			SearchFocused = false,
			AccentColor = Color3.fromHex("#0A84FF"),
			BaseSearchW = 132,
			ExpandedSearchW = 172,
			IsLight = false,
			TargetYOffset = -66,
		}

		Manager._overlay = overlay

		-- Overlay signals (owned directly by WorkspaceManager, independent of any single hub!)
		trackOverlay(scrim.MouseButton1Click, function()
			Manager:Close(true)
		end)

		trackOverlay(closeBtn.MouseButton1Click, function()
			Manager:Close(true)
		end)

		trackOverlay(closeBtn.MouseEnter, function()
			tween(closeBtn, 0.12, {
				BackgroundTransparency = overlay.IsLight and 0.88 or 0.86,
			})
		end)
		trackOverlay(closeBtn.MouseLeave, function()
			tween(closeBtn, 0.12, { BackgroundTransparency = 1 })
		end)

		trackOverlay(keybindsBtn.MouseEnter, function()
			tween(keybindsBtn, 0.12, {
				BackgroundTransparency = overlay.IsLight and 0.84 or 0.84,
			})
		end)
		trackOverlay(keybindsBtn.MouseLeave, function()
			tween(keybindsBtn, 0.12, {
				BackgroundTransparency = overlay.IsLight and 0.91 or 0.93,
			})
		end)

		trackOverlay(keybindsBtn.MouseButton1Click, function()
			local active = getActiveEntry()
			Manager:Close(true)
			if active and active.Window and not active.Window.Destroyed and active.Window.ToggleKeybindMenu then
				pcall(function()
					active.Window:ToggleKeybindMenu()
				end)
			end
		end)

		local suppressSearchSignal = false
		local searchDebounceToken = 0
		trackOverlay(searchBox:GetPropertyChangedSignal("Text"), function()
			if suppressSearchSignal then
				return
			end
			local nextText = searchBox.Text or ""
			Manager.SearchQuery = nextText
			searchClearBtn.Visible = nextText ~= ""
			if Manager.IsOpen then
				if #Manager.Workspaces > 16 then
					searchDebounceToken = searchDebounceToken + 1
					local myTok = searchDebounceToken
					task.delay(0.06, function()
						if myTok == searchDebounceToken and Manager.IsOpen then
							Manager:Refresh()
						end
					end)
				else
					Manager:Refresh()
				end
			end
		end)

		trackOverlay(searchBox.Focused, function()
			overlay.SearchFocused = true
			tween(searchWrap, 0.16, { Size = UDim2.fromOffset(overlay.ExpandedSearchW or 168, 22) })
			tween(searchWrapStroke, 0.14, {
				Color = overlay.AccentColor or Color3.fromHex("#0A84FF"),
				Transparency = 0.25,
			})
		end)

		trackOverlay(searchBox.FocusLost, function(enterPressed)
			overlay.SearchFocused = false
			local restW = (Manager.SearchQuery ~= "") and (overlay.ExpandedSearchW or 168) or (overlay.BaseSearchW or 132)
			tween(searchWrap, 0.16, { Size = UDim2.fromOffset(restW, 22) })
			tween(searchWrapStroke, 0.14, {
				Color = overlay.IsLight and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255),
				Transparency = overlay.IsLight and 0.86 or 0.88,
			})
			if enterPressed and Manager.IsOpen then
				if #Manager._lastMatchedItems > 0 then
					local topItem = Manager._lastMatchedItems[1]
					Manager:Close(true)
					Manager:JumpTo(topItem)
				elseif #Manager._lastFilteredWorkspaces > 0 then
					local topWs = Manager._lastFilteredWorkspaces[1]
					if topWs and topWs.Entry then
						Manager:SwitchTo(topWs.Entry.Id, true)
						Manager:Close(true)
					end
				end
			end
		end)

		trackOverlay(searchClearBtn.MouseButton1Click, function()
			suppressSearchSignal = true
			searchBox.Text = ""
			suppressSearchSignal = false
			Manager.SearchQuery = ""
			searchClearBtn.Visible = false
			if not overlay.SearchFocused then
				tween(searchWrap, 0.14, { Size = UDim2.fromOffset(overlay.BaseSearchW or 132, 22) })
			end
			if Manager.IsOpen then
				Manager:Refresh()
			end
		end)

		trackOverlay(UserInputService.InputBegan, function(input, isProcessed)
			if not Manager.IsOpen then
				return
			end
			local focusedBox = UserInputService and UserInputService.GetFocusedTextBox and UserInputService:GetFocusedTextBox()
			local isTypingInSearch = (focusedBox == searchBox)

			if input.KeyCode == Enum.KeyCode.Escape then
				if Manager.SearchQuery ~= "" then
					suppressSearchSignal = true
					searchBox.Text = ""
					suppressSearchSignal = false
					Manager.SearchQuery = ""
					searchClearBtn.Visible = false
					pcall(function()
						searchBox:ReleaseFocus()
					end)
					Manager:Refresh()
				else
					Manager:Close(true)
				end
				return
			end

			if isTypingInSearch or isProcessed then
				return
			end

			if input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.Right then
				pruneDestroyed()
				local count = #Manager.Workspaces
				if count >= 2 then
					local curIdx = 1
					for i, entry in ipairs(Manager.Workspaces) do
						if entry.Id == Manager.ActiveId then
							curIdx = i
							break
						end
					end
					local nextIdx = input.KeyCode == Enum.KeyCode.Right and ((curIdx % count) + 1)
						or (((curIdx - 2) % count) + 1)
					local target = Manager.Workspaces[nextIdx]
					if target then
						Manager:SwitchTo(target.Id, true)
						Manager:Refresh()
					end
				end
				return
			end
			local numKeys = {
				[Enum.KeyCode.One] = 1,
				[Enum.KeyCode.Two] = 2,
				[Enum.KeyCode.Three] = 3,
				[Enum.KeyCode.Four] = 4,
				[Enum.KeyCode.Five] = 5,
				[Enum.KeyCode.Six] = 6,
				[Enum.KeyCode.Seven] = 7,
				[Enum.KeyCode.Eight] = 8,
				[Enum.KeyCode.Nine] = 9,
			}
			local idx = numKeys[input.KeyCode]
			if idx and Manager.Workspaces[idx] then
				Manager:SwitchTo(Manager.Workspaces[idx].Id, true)
				Manager:Close(true)
			end
		end)

		return overlay
	end

	local function buildMiniatureDisplay(parentFrame, meta, isShelfLight)
		-- Clean OS desktop wallpaper backdrop inside miniature Display
		local desktopTop = meta.IsLight and Color3.fromHex("#D5DCE7") or Color3.fromHex("#111216")
		local desktopBot = meta.IsLight and Color3.fromHex("#E6EBF3") or Color3.fromHex("#181A20")

		local wallpaper = make("Frame", {
			Name = "DesktopBackdrop",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = desktopTop,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 1,
			Parent = parentFrame,
		}, {
			make("UICorner", { CornerRadius = UDim.new(0, 8) }),
			make("UIGradient", {
				Rotation = 135,
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, desktopTop),
					ColorSequenceKeypoint.new(1, desktopBot),
				}),
			}),
		})

		local activeTabText = (meta.ActiveTabTitle ~= "" and meta.ActiveTabTitle) or meta.Title

		if meta.LayoutMode == "NewForm" then
			local navPos = meta.NavBarPosition or "Bottom"
			local isTopDock = navPos == "Top"
			local isLeftDock = navPos == "Left"
			local isRightDock = navPos == "Right"
			local isSideDock = isLeftDock or isRightDock

			local miniWinAnchor = isSideDock and Vector2.new(0.5, 0.5) or Vector2.new(0.5, 0)
			local miniWinPos = isTopDock and UDim2.new(0.5, 0, 0, 17)
				or (isLeftDock and UDim2.new(0.5, 6, 0.5, 0))
				or (isRightDock and UDim2.new(0.5, -6, 0.5, 0))
				or UDim2.new(0.5, 0, 0, 7)
			local miniShadowPos = isTopDock and UDim2.new(0.5, 0, 0, 19)
				or (isLeftDock and UDim2.new(0.5, 6, 0.5, 2))
				or (isRightDock and UDim2.new(0.5, -6, 0.5, 2))
				or UDim2.new(0.5, 0, 0, 9)

			-- Subtle macOS elevation shadow beneath miniature NewForm window
			make("Frame", {
				Name = "MiniWindowShadow",
				Size = UDim2.fromOffset(124, 54),
				Position = miniShadowPos,
				AnchorPoint = miniWinAnchor,
				BackgroundColor3 = Color3.fromRGB(0, 0, 0),
				BackgroundTransparency = meta.IsLight and 0.88 or 0.70,
				BorderSizePixel = 0,
				ZIndex = 1,
				Parent = wallpaper,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 7) }),
			})

			-- Miniature NewForm Floating Window (122x54) + 3-Island Edge Glass NavBar
			local miniWin = make("Frame", {
				Name = "MiniWindow_NewForm",
				Size = UDim2.fromOffset(122, 54),
				Position = miniWinPos,
				AnchorPoint = miniWinAnchor,
				BackgroundColor3 = meta.WindowBg,
				BackgroundTransparency = 0.04,
				BorderSizePixel = 0,
				ClipsDescendants = true,
				ZIndex = 2,
				Parent = wallpaper,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 6) }),
				make("UIStroke", {
					Thickness = 1,
					Color = meta.BorderColor,
					Transparency = meta.IsLight and 0.87 or 0.84,
				}),
			})

			if meta.BackgroundImage ~= "" then
				make("ImageLabel", {
					Name = "MiniBgImage",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Image = meta.BackgroundImage,
					ImageTransparency = math.clamp(meta.BackgroundImageTransparency + 0.18, 0.18, 0.75),
					ScaleType = Enum.ScaleType.Crop,
					ZIndex = 1,
					Parent = miniWin,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 6) }),
				})
			end

			-- Authentic top-center 3-dot handle (• • •)
			local dotsRow = make("Frame", {
				Name = "MiniDots",
				Size = UDim2.fromOffset(17, 4),
				Position = UDim2.new(0.5, 0, 0, 4),
				AnchorPoint = Vector2.new(0.5, 0),
				BackgroundTransparency = 1,
				ZIndex = 3,
				Parent = miniWin,
			}, {
				make("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 3),
				}),
			})
			for i = 1, 3 do
				make("Frame", {
					Name = "Dot" .. i,
					Size = UDim2.fromOffset(3, 3),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.56,
					BorderSizePixel = 0,
					Parent = dotsRow,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 999) }),
				})
			end

			-- Active tab micro-header
			make("TextLabel", {
				Name = "MiniTabTitle",
				Size = UDim2.fromOffset(108, 9),
				Position = UDim2.fromOffset(7, 10),
				BackgroundTransparency = 1,
				Text = activeTabText,
				TextSize = 7,
				FontFace = Font.new(meta.Font, Enum.FontWeight.SemiBold),
				TextColor3 = meta.TextColor,
				TextTransparency = 0.16,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 3,
				Parent = miniWin,
			})

			-- Grouped Inset Row 1: Toggle switch preview
			local row1 = make("Frame", {
				Name = "MiniRow1",
				Size = UDim2.fromOffset(110, 12),
				Position = UDim2.fromOffset(6, 22),
				BackgroundColor3 = meta.ElementBg,
				BackgroundTransparency = meta.IsLight and 0.04 or 0.08,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = miniWin,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 3) }),
				make("Frame", {
					Name = "Line",
					Size = UDim2.fromOffset(44, 3),
					Position = UDim2.new(0, 5, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.62,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 2) }),
				}),
				make("Frame", {
					Name = "MiniToggle",
					Size = UDim2.fromOffset(13, 6),
					Position = UDim2.new(1, -4, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					BackgroundColor3 = meta.ToggleColor,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 999) }),
					make("Frame", {
						Name = "Knob",
						Size = UDim2.fromOffset(4, 4),
						Position = UDim2.new(1, -1, 0.5, 0),
						AnchorPoint = Vector2.new(1, 0.5),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BorderSizePixel = 0,
					}, {
						make("UICorner", { CornerRadius = UDim.new(0, 999) }),
					}),
				}),
			})
			local _ = row1

			-- Grouped Inset Row 2: Accent slider preview
			make("Frame", {
				Name = "MiniRow2",
				Size = UDim2.fromOffset(110, 12),
				Position = UDim2.fromOffset(6, 37),
				BackgroundColor3 = meta.ElementBg,
				BackgroundTransparency = meta.IsLight and 0.04 or 0.08,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = miniWin,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 3) }),
				make("Frame", {
					Name = "Line",
					Size = UDim2.fromOffset(34, 3),
					Position = UDim2.new(0, 5, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.68,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 2) }),
				}),
				make("Frame", {
					Name = "Track",
					Size = UDim2.fromOffset(34, 3),
					Position = UDim2.new(1, -4, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.84,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 999) }),
					make("Frame", {
						Name = "Fill",
						Size = UDim2.fromOffset(22, 3),
						BackgroundColor3 = meta.AccentColor,
						BorderSizePixel = 0,
					}, {
						make("UICorner", { CornerRadius = UDim.new(0, 999) }),
					}),
					make("Frame", {
						Name = "Thumb",
						Size = UDim2.fromOffset(5, 5),
						Position = UDim2.new(0, 20, 0.5, 0),
						AnchorPoint = Vector2.new(0, 0.5),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BorderSizePixel = 0,
					}, {
						make("UICorner", { CornerRadius = UDim.new(0, 999) }),
					}),
				}),
			})

			-- Miniature 3-Island Floating Glass NavBar positioned on active edge (Bottom / Top / Left / Right)
			local dockSize = isSideDock and UDim2.fromOffset(9, 54) or UDim2.fromOffset(88, 9)
			local dockPos = isTopDock and UDim2.new(0.5, 0, 0, 5)
				or (isLeftDock and UDim2.new(0, 5, 0.5, 0))
				or (isRightDock and UDim2.new(1, -5, 0.5, 0))
				or UDim2.new(0.5, 0, 1, -5)
			local dockAnchor = isTopDock and Vector2.new(0.5, 0)
				or (isLeftDock and Vector2.new(0, 0.5))
				or (isRightDock and Vector2.new(1, 0.5))
				or Vector2.new(0.5, 1)

			local dockRow = make("Frame", {
				Name = "MiniNavBar",
				Size = dockSize,
				Position = dockPos,
				AnchorPoint = dockAnchor,
				BackgroundTransparency = 1,
				ZIndex = 3,
				Parent = wallpaper,
			}, {
				make("UIListLayout", {
					FillDirection = isSideDock and Enum.FillDirection.Vertical or Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 3),
				}),
			})

			-- Left/Top island
			make("Frame", {
				Name = "LeftIsland",
				Size = isSideDock and UDim2.fromOffset(8, 12) or UDim2.fromOffset(18, 8),
				BackgroundColor3 = meta.SidebarBg,
				BackgroundTransparency = 0.14,
				BorderSizePixel = 0,
				LayoutOrder = 1,
				Parent = dockRow,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 999) }),
				make("UIStroke", {
					Thickness = 1,
					Color = meta.BorderColor,
					Transparency = 0.84,
				}),
			})

			-- Center island with active tab highlight lens
			make("Frame", {
				Name = "CenterIsland",
				Size = isSideDock and UDim2.fromOffset(8, 24) or UDim2.fromOffset(48, 8),
				BackgroundColor3 = meta.SidebarBg,
				BackgroundTransparency = 0.14,
				BorderSizePixel = 0,
				LayoutOrder = 2,
				Parent = dockRow,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 999) }),
				make("UIStroke", {
					Thickness = 1,
					Color = meta.BorderColor,
					Transparency = 0.84,
				}),
				make("Frame", {
					Name = "ActiveLens",
					Size = isSideDock and UDim2.fromOffset(4, 9) or UDim2.fromOffset(17, 4),
					Position = isSideDock and UDim2.new(0.5, 0, 0, 3) or UDim2.new(0, 3, 0.5, 0),
					AnchorPoint = isSideDock and Vector2.new(0.5, 0) or Vector2.new(0, 0.5),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.72,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 999) }),
				}),
			})

			-- Right/Bottom island
			make("Frame", {
				Name = "RightIsland",
				Size = isSideDock and UDim2.fromOffset(8, 12) or UDim2.fromOffset(14, 8),
				BackgroundColor3 = meta.SidebarBg,
				BackgroundTransparency = 0.14,
				BorderSizePixel = 0,
				LayoutOrder = 3,
				Parent = dockRow,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 999) }),
				make("UIStroke", {
					Thickness = 1,
					Color = meta.BorderColor,
					Transparency = 0.84,
				}),
			})
		elseif meta.LayoutMode == "Tahoe" then
			make("Frame", {
				Name = "MiniWindowShadow",
				Size = UDim2.fromOffset(128, 64),
				Position = UDim2.new(0.5, 0, 0.5, 2),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Color3.fromRGB(0, 0, 0),
				BackgroundTransparency = meta.IsLight and 0.88 or 0.70,
				BorderSizePixel = 0,
				ZIndex = 1,
				Parent = wallpaper,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 7) }),
			})

			local miniWin = make("Frame", {
				Name = "MiniWindow_Tahoe",
				Size = UDim2.fromOffset(126, 64),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = meta.WindowBg,
				BackgroundTransparency = 0.04,
				BorderSizePixel = 0,
				ClipsDescendants = true,
				ZIndex = 2,
				Parent = wallpaper,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 7) }),
				make("UIStroke", {
					Thickness = 1,
					Color = meta.BorderColor,
					Transparency = meta.IsLight and 0.87 or 0.84,
				}),
			})

			make("Frame", {
				Name = "MiniTahoeSidebar",
				Size = UDim2.new(0, 34, 1, -8),
				Position = UDim2.fromOffset(4, 4),
				BackgroundColor3 = meta.SidebarBg,
				BackgroundTransparency = 0.04,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = miniWin,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 4) }),
				make("UIStroke", {
					Thickness = 1,
					Color = meta.BorderColor,
					Transparency = meta.IsLight and 0.85 or 0.88,
				}),
				make("Frame", {
					Name = "Dots",
					Size = UDim2.fromOffset(14, 4),
					Position = UDim2.fromOffset(3, 3),
					BackgroundTransparency = 1,
				}, {
					make("UIListLayout", { FillDirection = "Horizontal", VerticalAlignment = "Center", Padding = UDim.new(0, 2) }),
					make("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.fromHex("#FF5F57"), BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
					make("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.fromHex("#FEBC2E"), BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
					make("Frame", { Size = UDim2.fromOffset(3, 3), BackgroundColor3 = Color3.fromHex("#28C840"), BorderSizePixel = 0 }, { make("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				}),
				make("Frame", {
					Size = UDim2.new(1, -6, 0, 7),
					Position = UDim2.fromOffset(3, 11),
					BackgroundColor3 = Color3.fromHex("#0A84FF"),
					BackgroundTransparency = 0.14,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 3) }),
				}),
			})

			for rIdx = 1, 2 do
				make("Frame", {
					Name = "MiniTahoeRow" .. rIdx,
					Size = UDim2.new(1, -46, 0, 14),
					Position = UDim2.fromOffset(42, 16 + (rIdx - 1) * 18),
					BackgroundColor3 = meta.ElementBg,
					BackgroundTransparency = meta.IsLight and 0.04 or 0.08,
					BorderSizePixel = 0,
					ZIndex = 3,
					Parent = miniWin,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 99) }),
				})
			end
		else
			-- Subtle macOS elevation shadow beneath miniature Classic window
			make("Frame", {
				Name = "MiniWindowShadow",
				Size = UDim2.fromOffset(128, 64),
				Position = UDim2.new(0.5, 0, 0.5, 2),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Color3.fromRGB(0, 0, 0),
				BackgroundTransparency = meta.IsLight and 0.88 or 0.70,
				BorderSizePixel = 0,
				ZIndex = 1,
				Parent = wallpaper,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 7) }),
			})

			-- Miniature Classic macOS Window (126x64) with Sidebar + Traffic Lights + Content Pane
			local miniWin = make("Frame", {
				Name = "MiniWindow_Classic",
				Size = UDim2.fromOffset(126, 64),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = meta.WindowBg,
				BackgroundTransparency = 0.04,
				BorderSizePixel = 0,
				ClipsDescendants = true,
				ZIndex = 2,
				Parent = wallpaper,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 6) }),
				make("UIStroke", {
					Thickness = 1,
					Color = meta.BorderColor,
					Transparency = meta.IsLight and 0.87 or 0.84,
				}),
			})

			if meta.BackgroundImage ~= "" then
				make("ImageLabel", {
					Name = "MiniBgImage",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					Image = meta.BackgroundImage,
					ImageTransparency = math.clamp(meta.BackgroundImageTransparency + 0.18, 0.18, 0.75),
					ScaleType = Enum.ScaleType.Crop,
					ZIndex = 1,
					Parent = miniWin,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 6) }),
				})
			end

			-- Mini Sidebar (rounded on left to match MiniWindow, crisp flat right edge against divider)
			local miniSide = make("Frame", {
				Name = "MiniSidebar",
				Size = UDim2.new(0, 34, 1, 0),
				BackgroundColor3 = meta.SidebarBg,
				BackgroundTransparency = 0.08,
				BorderSizePixel = 0,
				ZIndex = 2,
				Parent = miniWin,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 6) }),
				make("Frame", {
					Name = "RightSquareCap",
					Size = UDim2.new(0, 6, 1, 0),
					Position = UDim2.new(1, -6, 0, 0),
					BackgroundColor3 = meta.SidebarBg,
					BackgroundTransparency = 0.08,
					BorderSizePixel = 0,
					ZIndex = 2,
				}),
			})

			-- Traffic lights
			local lights = {
				Color3.fromHex("#FF5F57"),
				Color3.fromHex("#FEBC2E"),
				Color3.fromHex("#28C840"),
			}
			for i, col in ipairs(lights) do
				make("Frame", {
					Name = "Light" .. i,
					Size = UDim2.fromOffset(3, 3),
					Position = UDim2.fromOffset(5 + (i - 1) * 5, 5),
					BackgroundColor3 = col,
					BorderSizePixel = 0,
					ZIndex = 3,
					Parent = miniSide,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 999) }),
				})
			end

			-- Active tab pill in Sidebar
			make("Frame", {
				Name = "MiniActiveTab",
				Size = UDim2.fromOffset(26, 8),
				Position = UDim2.fromOffset(4, 14),
				BackgroundColor3 = meta.AccentColor,
				BackgroundTransparency = 0.24,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = miniSide,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 2) }),
				make("Frame", {
					Size = UDim2.fromOffset(16, 2),
					Position = UDim2.new(0, 4, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = Color3.new(1, 1, 1),
					BackgroundTransparency = 0.15,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 1) }),
				}),
			})

			for r = 1, 2 do
				make("Frame", {
					Name = "MiniSideLine" .. r,
					Size = UDim2.fromOffset(r == 1 and 20 or 16, 3),
					Position = UDim2.fromOffset(6, 26 + (r - 1) * 8),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.76,
					BorderSizePixel = 0,
					ZIndex = 3,
					Parent = miniSide,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 2) }),
				})
			end

			-- Sidebar divider
			make("Frame", {
				Name = "SidebarDivider",
				Size = UDim2.new(0, 1, 1, 0),
				Position = UDim2.fromOffset(34, 0),
				BackgroundColor3 = meta.BorderColor,
				BackgroundTransparency = 0.88,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = miniWin,
			})

			-- Content Pane title
			make("TextLabel", {
				Name = "MiniTabTitle",
				Size = UDim2.fromOffset(80, 9),
				Position = UDim2.fromOffset(40, 5),
				BackgroundTransparency = 1,
				Text = activeTabText,
				TextSize = 7,
				FontFace = Font.new(meta.Font, Enum.FontWeight.SemiBold),
				TextColor3 = meta.TextColor,
				TextTransparency = 0.16,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 3,
				Parent = miniWin,
			})

			-- Row 1: Toggle
			make("Frame", {
				Name = "MiniRow1",
				Size = UDim2.fromOffset(80, 12),
				Position = UDim2.fromOffset(40, 17),
				BackgroundColor3 = meta.ElementBg,
				BackgroundTransparency = meta.IsLight and 0.04 or 0.08,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = miniWin,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 3) }),
				make("Frame", {
					Size = UDim2.fromOffset(32, 3),
					Position = UDim2.new(0, 5, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.62,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 2) }),
				}),
				make("Frame", {
					Size = UDim2.fromOffset(12, 6),
					Position = UDim2.new(1, -4, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					BackgroundColor3 = meta.ToggleColor,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 999) }),
					make("Frame", {
						Size = UDim2.fromOffset(4, 4),
						Position = UDim2.new(1, -1, 0.5, 0),
						AnchorPoint = Vector2.new(1, 0.5),
						BackgroundColor3 = Color3.new(1, 1, 1),
						BorderSizePixel = 0,
					}, {
						make("UICorner", { CornerRadius = UDim.new(0, 999) }),
					}),
				}),
			})

			-- Row 2: Slider
			make("Frame", {
				Name = "MiniRow2",
				Size = UDim2.fromOffset(80, 12),
				Position = UDim2.fromOffset(40, 32),
				BackgroundColor3 = meta.ElementBg,
				BackgroundTransparency = meta.IsLight and 0.04 or 0.08,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = miniWin,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 3) }),
				make("Frame", {
					Size = UDim2.fromOffset(26, 3),
					Position = UDim2.new(0, 5, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.68,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 2) }),
				}),
				make("Frame", {
					Size = UDim2.fromOffset(28, 3),
					Position = UDim2.new(1, -4, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.84,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 999) }),
					make("Frame", {
						Size = UDim2.fromOffset(18, 3),
						BackgroundColor3 = meta.AccentColor,
						BorderSizePixel = 0,
					}, {
						make("UICorner", { CornerRadius = UDim.new(0, 999) }),
					}),
				}),
			})

			-- Row 3: Compact pill row
			make("Frame", {
				Name = "MiniRow3",
				Size = UDim2.fromOffset(80, 11),
				Position = UDim2.fromOffset(40, 47),
				BackgroundColor3 = meta.ElementBg,
				BackgroundTransparency = meta.IsLight and 0.04 or 0.08,
				BorderSizePixel = 0,
				ZIndex = 3,
				Parent = miniWin,
			}, {
				make("UICorner", { CornerRadius = UDim.new(0, 3) }),
				make("Frame", {
					Size = UDim2.fromOffset(38, 3),
					Position = UDim2.new(0, 5, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.72,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 2) }),
				}),
				make("Frame", {
					Size = UDim2.fromOffset(14, 5),
					Position = UDim2.new(1, -4, 0.5, 0),
					AnchorPoint = Vector2.new(1, 0.5),
					BackgroundColor3 = meta.TextColor,
					BackgroundTransparency = 0.82,
					BorderSizePixel = 0,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 2) }),
				}),
			})
		end

		local _ = isShelfLight
	end

	local function renderOverlay()
		pruneDestroyed()
		local overlay = ensureOverlay()
		if not overlay then
			return
		end

		local activeEntry = getActiveEntry()
		local activeMeta = activeEntry and extractWorkspaceMeta(activeEntry) or {
			IsLight = false,
			AccentColor = Color3.fromHex("#0A84FF"),
			HasNavBar = true,
			NavBarPosition = "Bottom",
			Font = DEFAULT_FONT,
		}

		local light = activeMeta.IsLight == true
		overlay.IsLight = light
		overlay.AccentColor = activeMeta.AccentColor or Color3.fromHex("#0A84FF")
		overlay.TargetYOffset = (activeMeta.HasNavBar and (activeMeta.NavBarPosition or "Bottom") == "Bottom") and -66 or -20

		-- Solid opaque macOS frosted-glass Shelf skinning (harmonized with solid macOS NavBar)
		overlay.Scrim.BackgroundColor3 = light and Color3.fromRGB(16, 18, 24) or Color3.fromRGB(6, 7, 10)
		overlay.Shelf.BackgroundColor3 = light and Color3.fromHex("#F0F2F6") or Color3.fromHex("#1E1F24")
		overlay.Shelf.BackgroundTransparency = 0
		overlay.ShelfStroke.Color = light and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255)
		overlay.ShelfStroke.Transparency = light and 0.87 or 0.84
		overlay.ShelfTopMeniscus.BackgroundTransparency = light and 0.16 or 0.56
		overlay.ShelfGradient.Color = light
				and ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 240, 246)),
				})
			or ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(224, 228, 238)),
			})

		local primaryText = light and Color3.fromHex("#1D1D1F") or Color3.fromHex("#F5F5F7")
		local mutedText = light and Color3.fromHex("#6E6E73") or Color3.fromHex("#98989F")
		local chromeTint = light and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255)

		local query = trimQuery(Manager.SearchQuery)
		local searchResult = Manager:Search(query, { Limit = 18 })
		local filteredWorkspaces = searchResult.Workspaces
		local matchedItems = (query ~= "") and searchResult.Items or {}
		Manager._lastFilteredWorkspaces = filteredWorkspaces
		Manager._lastMatchedItems = matchedItems

		local totalWs = #Manager.Workspaces
		local shownWs = #filteredWorkspaces

		overlay.HeaderTitle.TextColor3 = primaryText
		overlay.HeaderTitle.FontFace = Font.new(activeMeta.Font, Enum.FontWeight.SemiBold)
		overlay.CountBadge.BackgroundColor3 = chromeTint
		overlay.CountBadge.BackgroundTransparency = light and 0.92 or 0.90
		overlay.CountBadgeText.TextColor3 = mutedText
		overlay.CountBadgeText.FontFace = Font.new(activeMeta.Font, Enum.FontWeight.Medium)
		overlay.CountBadgeText.Text = (query ~= "") and (tostring(shownWs) .. "/" .. tostring(totalWs)) or tostring(totalWs)

		-- Skin inline macOS search pill
		overlay.SearchWrap.BackgroundColor3 = light and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(0, 0, 0)
		overlay.SearchWrap.BackgroundTransparency = light and 0.94 or 0.72
		if overlay.SearchFocused then
			overlay.SearchWrapStroke.Color = overlay.AccentColor
			overlay.SearchWrapStroke.Transparency = 0.25
		else
			overlay.SearchWrapStroke.Color = chromeTint
			overlay.SearchWrapStroke.Transparency = light and 0.86 or 0.88
		end
		overlay.SearchBox.TextColor3 = primaryText
		overlay.SearchBox.PlaceholderColor3 = mutedText
		overlay.SearchBox.FontFace = Font.new(activeMeta.Font, Enum.FontWeight.Regular)
		overlay.SearchClearBtn.BackgroundColor3 = chromeTint
		overlay.SearchClearBtn.BackgroundTransparency = light and 0.88 or 0.86
		overlay.SearchClearBtn.Visible = (Manager.SearchQuery ~= "")

		local searchIconData = resolveEntryIcon(activeEntry, "sfsymbols:magnifyingglass")
			or resolveEntryIcon(activeEntry, "search")
		applyIconToImage(overlay.SearchIcon, searchIconData, mutedText, true)

		local closeIconData = resolveEntryIcon(activeEntry, "sfsymbols:xmark")
			or resolveEntryIcon(activeEntry, "x")
		if closeIconData then
			applyIconToImage(overlay.SearchClearIcon, closeIconData, mutedText, true)
			overlay.SearchClearFallback.Visible = false
		else
			overlay.SearchClearIcon.Visible = false
			overlay.SearchClearFallback.Visible = true
			overlay.SearchClearFallback.TextColor3 = mutedText
		end

		overlay.KeybindsBtn.BackgroundColor3 = chromeTint
		overlay.KeybindsBtn.BackgroundTransparency = light and 0.91 or 0.93
		overlay.KeybindsBtnStroke.Color = chromeTint
		overlay.KeybindsBtnStroke.Transparency = light and 0.88 or 0.88
		overlay.KeybindsLabel.TextColor3 = light and Color3.fromHex("#3A3A3C") or Color3.fromHex("#D8D8DE")
		overlay.KeybindsLabel.FontFace = Font.new(activeMeta.Font, Enum.FontWeight.Medium)

		local kbIconData = resolveEntryIcon(activeEntry, "sfsymbols:command")
			or resolveEntryIcon(activeEntry, "keyboard")
		applyIconToImage(
			overlay.KeybindsIcon,
			kbIconData,
			light and Color3.fromHex("#3A3A3C") or Color3.fromHex("#D8D8DE"),
			true
		)

		overlay.CloseBtn.BackgroundColor3 = chromeTint
		if closeIconData then
			applyIconToImage(
				overlay.CloseBtnIcon,
				closeIconData,
				light and Color3.fromHex("#3A3A3C") or Color3.fromHex("#D1D1D6"),
				true
			)
			overlay.CloseBtnFallback.Visible = false
		else
			overlay.CloseBtnIcon.Visible = false
			overlay.CloseBtnFallback.Visible = true
			overlay.CloseBtnFallback.TextColor3 = light and Color3.fromHex("#3A3A3C") or Color3.fromHex("#D1D1D6")
		end

		overlay.Divider.BackgroundColor3 = chromeTint
		overlay.Divider.BackgroundTransparency = light and 0.90 or 0.90
		overlay.CardsScroll.ScrollBarImageColor3 = chromeTint
		overlay.MatchDivider.BackgroundColor3 = chromeTint
		overlay.MatchDivider.BackgroundTransparency = light and 0.90 or 0.90
		overlay.MatchHeaderTitle.TextColor3 = mutedText
		overlay.MatchHeaderTitle.FontFace = Font.new(activeMeta.Font, Enum.FontWeight.SemiBold)
		overlay.MatchHeaderCount.TextColor3 = mutedText
		overlay.MatchHeaderCount.FontFace = Font.new(activeMeta.Font, Enum.FontWeight.Medium)
		overlay.MatchScroll.ScrollBarImageColor3 = chromeTint

		-- Clear old cards & match rows
		disconnectList(Manager._cardConns)
		disconnectList(Manager._matchConns)
		for _, child in ipairs(overlay.CardsScroll:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for _, child in ipairs(overlay.MatchScroll:GetChildren()) do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end

		local vp = getViewportSize()
		local cardSlots = math.max(shownWs, 1)
		local contentW = cardSlots * CARD_W + (cardSlots - 1) * CARD_GAP
		local maxShelfW = math.max(296, math.min(vp.X - 24, 676))
		local minShelfW = math.min(maxShelfW, (#matchedItems > 0) and 420 or 356)
		local naturalShelfW = math.max(minShelfW, contentW + SHELF_PAD_X * 2)
		local finalShelfW = math.min(naturalShelfW, maxShelfW)
		local needsScroll = (shownWs > 0) and ((contentW + SHELF_PAD_X * 2) > finalShelfW)

		-- Responsive header fit so Search + Keybinds + Close NEVER collide even on 320px portrait phones
		local compactHeader = finalShelfW < 424
		overlay.KeybindsLabel.Visible = not compactHeader
		local baseSearchW = compactHeader and math.clamp(finalShelfW - 196, 92, 134) or 136
		local expandedSearchW = compactHeader and math.clamp(finalShelfW - 180, 108, 156)
			or math.clamp(finalShelfW - 260, 148, 192)
		overlay.BaseSearchW = baseSearchW
		overlay.ExpandedSearchW = expandedSearchW
		local targetSearchW = (overlay.SearchFocused or Manager.SearchQuery ~= "") and expandedSearchW or baseSearchW
		overlay.SearchWrap.Size = UDim2.fromOffset(targetSearchW, 22)

		-- Compute dynamic height (0px extra when not searching or no element hits)
		local showMatchDrawer = (query ~= "") and (#matchedItems > 0)
		local matchScrollH = 0
		local totalShelfH = SHELF_H
		if showMatchDrawer then
			local matchContentH = #matchedItems * MATCH_ROW_H + math.max(0, #matchedItems - 1) * 2 + 8
			local vpMaxMatchH = math.clamp(vp.Y - (SHELF_H + 130), 64, MATCH_MAX_H)
			matchScrollH = math.min(matchContentH, vpMaxMatchH)
			totalShelfH = SHELF_H + 3 + MATCH_HEADER_H + matchScrollH

			overlay.MatchDivider.Visible = true
			overlay.MatchHeader.Visible = true
			overlay.MatchScroll.Visible = true
			overlay.MatchHeaderCount.Text = searchResult.TotalItems > #matchedItems
					and (tostring(#matchedItems) .. " of " .. tostring(searchResult.TotalItems))
				or tostring(#matchedItems)
			overlay.MatchScroll.Size = UDim2.new(1, 0, 0, matchScrollH)
			overlay.MatchScroll.CanvasSize = UDim2.fromOffset(0, matchContentH)
			overlay.MatchScroll.ScrollingEnabled = matchContentH > matchScrollH
			overlay.MatchScroll.ScrollBarThickness = (matchContentH > matchScrollH) and 2 or 0
		else
			overlay.MatchDivider.Visible = false
			overlay.MatchHeader.Visible = false
			overlay.MatchScroll.Visible = false
			overlay.MatchScroll.Size = UDim2.new(1, 0, 0, 0)
			overlay.MatchScroll.CanvasSize = UDim2.fromOffset(0, 0)
		end

		overlay.Shelf.Size = UDim2.fromOffset(finalShelfW, totalShelfH)
		overlay.ShelfShadow.Size = UDim2.fromOffset(finalShelfW + 14, totalShelfH + 14)
		overlay.CardsLayout.HorizontalAlignment = needsScroll and Enum.HorizontalAlignment.Left
			or Enum.HorizontalAlignment.Center
		overlay.CardsScroll.CanvasSize = UDim2.fromOffset(needsScroll and (contentW + SHELF_PAD_X * 2) or 0, 0)
		overlay.CardsScroll.ScrollingEnabled = needsScroll
		overlay.CardsScroll.ScrollBarThickness = needsScroll and 3 or 0

		local xIconData = closeIconData
		local isTouch = UserInputService and UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		local activeIdx = 1
		for idx, wsHit in ipairs(filteredWorkspaces) do
			if wsHit.Entry.Id == Manager.ActiveId then
				activeIdx = idx
				break
			end
		end

		overlay.RenderToken = (overlay.RenderToken or 0) + 1
		local myRenderToken = overlay.RenderToken

		local function scrollToActiveCard()
			if not overlay or not overlay.CardsScroll or not overlay.CardsScroll.Parent then
				return
			end
			if needsScroll then
				local totalCanvasW = contentW + SHELF_PAD_X * 2
				local cardCenterX = SHELF_PAD_X + (activeIdx - 1) * (CARD_W + CARD_GAP) + CARD_W * 0.5
				local maxScrollX = math.max(0, totalCanvasW - finalShelfW)
				local targetX = math.clamp(math.floor(cardCenterX - finalShelfW * 0.5 + 0.5), 0, maxScrollX)
				pcall(function()
					overlay.CardsScroll.CanvasPosition = Vector2.new(targetX, 0)
				end)
			else
				pcall(function()
					overlay.CardsScroll.CanvasPosition = Vector2.new(0, 0)
				end)
			end
		end

		if shownWs == 0 then
			make("TextLabel", {
				Name = "EmptySearchLabel",
				Size = UDim2.fromOffset(math.max(200, finalShelfW - SHELF_PAD_X * 2), CARD_H),
				BackgroundTransparency = 1,
				Text = query ~= "" and ('No workspaces or elements matching "' .. query .. '"') or "No workspaces",
				TextSize = 11,
				FontFace = Font.new(activeMeta.Font, Enum.FontWeight.Medium),
				TextColor3 = mutedText,
				TextTransparency = 0.15,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = overlay.CardsScroll,
			})
		else
			local function renderWorkspaceCard(idx, wsHit)
				local entry = wsHit.Entry
				local meta = wsHit.Meta
				local isActive = (entry.Id == Manager.ActiveId)

				local card = make("TextButton", {
					Name = "WorkspaceCard_" .. tostring(idx),
					Size = UDim2.fromOffset(CARD_W, CARD_H),
					BackgroundColor3 = chromeTint,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Text = "",
					AutoButtonColor = false,
					LayoutOrder = idx,
					Parent = overlay.CardsScroll,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 10) }),
				})

				local displayStroke = make("UIStroke", {
					Thickness = isActive and 1.8 or 1,
					Color = isActive and meta.AccentColor or chromeTint,
					Transparency = isActive and 0.04 or (light and 0.86 or 0.85),
				})

				local displayFrame = make("Frame", {
					Name = "DisplayPreview",
					Size = UDim2.fromOffset(146, 80),
					Position = UDim2.fromOffset(4, 4),
					BackgroundColor3 = meta.WindowBg,
					BorderSizePixel = 0,
					ClipsDescendants = true,
					ZIndex = 2,
					Parent = card,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 8) }),
					displayStroke,
				})

				buildMiniatureDisplay(displayFrame, meta, light)

				-- Subtle state tag ONLY when hub is minimized or library-hidden
				if meta.IsMinimized or meta.IsLibraryHidden then
					make("TextLabel", {
						Name = "StateTag",
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, 13),
						Position = UDim2.fromOffset(5, 5),
						BackgroundColor3 = Color3.fromRGB(0, 0, 0),
						BackgroundTransparency = 0.42,
						BorderSizePixel = 0,
						Text = meta.IsMinimized and "Min" or "Hidden",
						TextSize = 8,
						FontFace = Font.new(meta.Font, Enum.FontWeight.SemiBold),
						TextColor3 = Color3.fromRGB(245, 245, 247),
						ZIndex = 8,
						Parent = displayFrame,
					}, {
						make("UICorner", { CornerRadius = UDim.new(0, 4) }),
						make("UIPadding", {
							PaddingLeft = UDim.new(0, 4),
							PaddingRight = UDim.new(0, 4),
						}),
					})
				end

				-- Subtle element-hit counter pill ONLY when filtering and this workspace has element/tab hits
				if query ~= "" and wsHit.MatchCount > 0 then
					make("TextLabel", {
						Name = "MatchTag",
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, 13),
						Position = UDim2.new(1, -5, 1, -5),
						AnchorPoint = Vector2.new(1, 1),
						BackgroundColor3 = Color3.fromRGB(16, 17, 22),
						BackgroundTransparency = 0.22,
						BorderSizePixel = 0,
						Text = tostring(wsHit.MatchCount) .. (wsHit.MatchCount == 1 and " hit" or " hits"),
						TextSize = 8,
						FontFace = Font.new(meta.Font, Enum.FontWeight.SemiBold),
						TextColor3 = Color3.fromRGB(245, 245, 247),
						ZIndex = 9,
						Parent = displayFrame,
					}, {
						make("UICorner", { CornerRadius = UDim.new(0, 4) }),
						make("UIPadding", {
							PaddingLeft = UDim.new(0, 4),
							PaddingRight = UDim.new(0, 4),
						}),
					})
				end

				-- Top-right quick Destroy button inside Display preview
				local destroyBtn = make("TextButton", {
					Name = "DestroyWorkspaceBtn",
					Size = UDim2.fromOffset(16, 16),
					Position = UDim2.new(1, -4, 0, 4),
					AnchorPoint = Vector2.new(1, 0),
					BackgroundColor3 = Color3.fromRGB(20, 20, 24),
					BackgroundTransparency = isTouch and 0.34 or 1,
					BorderSizePixel = 0,
					Text = "",
					AutoButtonColor = false,
					ZIndex = 10,
					Parent = displayFrame,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 999) }),
				})

				local destroyGlyph
				if xIconData then
					destroyGlyph = make("ImageLabel", {
						Name = "XIcon",
						Size = UDim2.fromOffset(9, 9),
						Position = UDim2.fromScale(0.5, 0.5),
						AnchorPoint = Vector2.new(0.5, 0.5),
						BackgroundTransparency = 1,
						Image = xIconData[1],
						ImageRectSize = (xIconData[2] and xIconData[2].ImageRectSize) or Vector2.zero,
						ImageRectOffset = (xIconData[2] and xIconData[2].ImageRectPosition) or Vector2.zero,
						ImageColor3 = Color3.fromRGB(245, 245, 247),
						ImageTransparency = isTouch and 0.1 or 1,
						ZIndex = 11,
						Parent = destroyBtn,
					})
				else
					destroyGlyph = make("TextLabel", {
						Name = "XText",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						Text = "×",
						TextSize = 11,
						FontFace = Font.new(meta.Font, Enum.FontWeight.Bold),
						TextColor3 = Color3.fromRGB(245, 245, 247),
						TextTransparency = isTouch and 0.1 or 1,
						ZIndex = 11,
						Parent = destroyBtn,
					})
				end

				-- Bottom hub strip: [ActiveDot] [HubIcon] [HubTitle]
				local footer = make("Frame", {
					Name = "HubLabel",
					Size = UDim2.fromOffset(146, 22),
					Position = UDim2.fromOffset(4, 88),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 2,
					Parent = card,
				}, {
					make("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						HorizontalAlignment = Enum.HorizontalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 5),
					}),
				})

				if isActive then
					make("Frame", {
						Name = "ActiveDot",
						Size = UDim2.fromOffset(5, 5),
						BackgroundColor3 = meta.AccentColor,
						BorderSizePixel = 0,
						LayoutOrder = 1,
						Parent = footer,
					}, {
						make("UICorner", { CornerRadius = UDim.new(0, 999) }),
					})
				end

				local hubIconData = resolveEntryIcon(entry, meta.Icon)
				if hubIconData then
					local hubIconImg = make("ImageLabel", {
						Name = "HubIcon",
						Size = UDim2.fromOffset(13, 13),
						BackgroundTransparency = 1,
						LayoutOrder = 2,
						Parent = footer,
					})
					applyIconToImage(
						hubIconImg,
						hubIconData,
						isActive and primaryText or mutedText,
						isTintableIconName(meta.Icon, meta.IconThemed)
					)
				end

				local maxTitleW = 146 - (isActive and 10 or 0) - (hubIconData and 18 or 0)
				make("TextLabel", {
					Name = "HubTitle",
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.new(0, 0, 1, 0),
					BackgroundTransparency = 1,
					Text = meta.Title,
					TextSize = 11,
					FontFace = Font.new(meta.Font, isActive and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium),
					TextColor3 = isActive and primaryText or mutedText,
					TextTruncate = Enum.TextTruncate.AtEnd,
					LayoutOrder = 3,
					Parent = footer,
				}, {
					make("UISizeConstraint", {
						MaxSize = Vector2.new(math.max(48, maxTitleW), 22),
					}),
				})

				local function setDestroyVisible(vis)
					if isTouch then
						return
					end
					tween(destroyBtn, 0.12, {
						BackgroundTransparency = vis and 0.34 or 1,
					})
					if destroyGlyph:IsA("ImageLabel") then
						tween(destroyGlyph, 0.12, { ImageTransparency = vis and 0.12 or 1 })
					else
						tween(destroyGlyph, 0.12, { TextTransparency = vis and 0.12 or 1 })
					end
				end

				trackCard(card.MouseEnter, function()
					setDestroyVisible(true)
					if not isActive then
						tween(displayStroke, 0.12, { Transparency = light and 0.62 or 0.56 })
					end
					tween(card, 0.12, { BackgroundTransparency = 0.94 })
				end)

				trackCard(card.MouseLeave, function()
					setDestroyVisible(false)
					if not isActive then
						tween(displayStroke, 0.12, { Transparency = light and 0.86 or 0.85 })
					end
					tween(card, 0.12, { BackgroundTransparency = 1 })
				end)

				trackCard(destroyBtn.MouseEnter, function()
					setDestroyVisible(true)
					tween(destroyBtn, 0.10, {
						BackgroundColor3 = Color3.fromHex("#FF453A"),
						BackgroundTransparency = 0.08,
					})
				end)

				trackCard(destroyBtn.MouseLeave, function()
					tween(destroyBtn, 0.10, {
						BackgroundColor3 = Color3.fromRGB(20, 20, 24),
						BackgroundTransparency = 0.34,
					})
				end)

				trackCard(destroyBtn.MouseButton1Click, function()
					Manager:DestroyWorkspace(entry.Id)
				end)

				trackCard(card.MouseButton1Click, function()
					Manager:SwitchTo(entry.Id, true)
					Manager:Close(true)
				end)
			end

			local syncCount = (shownWs > 16) and 12 or shownWs
			for idx = 1, syncCount do
				renderWorkspaceCard(idx, filteredWorkspaces[idx])
			end
			if syncCount < shownWs then
				task.spawn(function()
					local i = syncCount + 1
					local scrolledAfterActive = (activeIdx <= syncCount)
					while i <= shownWs do
						task.wait()
						if overlay.RenderToken ~= myRenderToken or not overlay.Gui or not overlay.Gui.Parent then
							return
						end
						local batchEnd = math.min(shownWs, i + 13)
						for idx = i, batchEnd do
							renderWorkspaceCard(idx, filteredWorkspaces[idx])
						end
						if not scrolledAfterActive and batchEnd >= activeIdx then
							scrolledAfterActive = true
							scrollToActiveCard()
						end
						i = batchEnd + 1
					end
				end)
			end
		end

		-- Render compact cross-workspace Element & Tab quick-jump rows when searching
		if showMatchDrawer then
			local rowW = finalShelfW - (SHELF_PAD_X - 2) * 2
			local showHubBadge = totalWs >= 2
			for rIdx, item in ipairs(matchedItems) do
				local row = make("TextButton", {
					Name = "MatchRow_" .. tostring(rIdx),
					Size = UDim2.new(1, 0, 0, MATCH_ROW_H),
					BackgroundColor3 = chromeTint,
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Text = "",
					AutoButtonColor = false,
					LayoutOrder = rIdx,
					Parent = overlay.MatchScroll,
				}, {
					make("UICorner", { CornerRadius = UDim.new(0, 7) }),
				})

				local iconData, tintable = resolveTypeIcon(item.Entry, item.ElementType, item.IconName)
				local iconImg = make("ImageLabel", {
					Name = "Icon",
					Size = UDim2.fromOffset(12, 12),
					Position = UDim2.new(0, 8, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundTransparency = 1,
					Parent = row,
				})
				applyIconToImage(iconImg, iconData, mutedText, tintable)

				-- Right metadata pills: [Value/Type] [HubTag if multi-hub]
				local rightMeta = make("Frame", {
					Name = "RightMeta",
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.new(0, 0, 1, 0),
					Position = UDim2.new(1, -6, 0, 0),
					AnchorPoint = Vector2.new(1, 0),
					BackgroundTransparency = 1,
					Parent = row,
				}, {
					make("UIListLayout", {
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 4),
					}),
				})

				local metaReserveW = 14
				local badgeText = item.ValueText or item.TypeLabel
				if type(badgeText) == "string" and badgeText ~= "" then
					if #badgeText > 12 then
						badgeText = string.sub(badgeText, 1, 11) .. "…"
					end
					local pillChildren = {
						make("UICorner", { CornerRadius = UDim.new(0, 4) }),
						make("UIPadding", {
							PaddingLeft = UDim.new(0, 5),
							PaddingRight = UDim.new(0, 5),
						}),
						make("UIListLayout", {
							FillDirection = Enum.FillDirection.Horizontal,
							VerticalAlignment = Enum.VerticalAlignment.Center,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 3),
						}),
					}
					if item.ToggleOn ~= nil then
						table.insert(
							pillChildren,
							make("Frame", {
								Name = "Dot",
								Size = UDim2.fromOffset(5, 5),
								BackgroundColor3 = item.ToggleOn and Color3.fromHex("#30D158") or mutedText,
								BackgroundTransparency = item.ToggleOn and 0 or 0.45,
								BorderSizePixel = 0,
								LayoutOrder = 1,
							}, {
								make("UICorner", { CornerRadius = UDim.new(0, 999) }),
							})
						)
					end
					table.insert(
						pillChildren,
						make("TextLabel", {
							Name = "Text",
							AutomaticSize = Enum.AutomaticSize.X,
							Size = UDim2.new(0, 0, 1, 0),
							BackgroundTransparency = 1,
							Text = badgeText,
							TextSize = 9,
							FontFace = Font.new(activeMeta.Font, Enum.FontWeight.Medium),
							TextColor3 = item.ToggleOn and (light and Color3.fromHex("#1F7A38") or Color3.fromHex("#63E683"))
								or mutedText,
							LayoutOrder = 2,
						})
					)
					make("Frame", {
						Name = "ValuePill",
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, 16),
						BackgroundColor3 = chromeTint,
						BackgroundTransparency = light and 0.93 or 0.92,
						BorderSizePixel = 0,
						LayoutOrder = 1,
						Parent = rightMeta,
					}, pillChildren)
					metaReserveW = metaReserveW + math.min(72, #badgeText * 6 + 18)
				end

				if showHubBadge then
					local wsLabel = tostring(item.WorkspaceTitle or "Hub")
					if #wsLabel > 14 then
						wsLabel = string.sub(wsLabel, 1, 13) .. "…"
					end
					make("Frame", {
						Name = "HubPill",
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, 16),
						BackgroundColor3 = item.IsActiveWorkspace and overlay.AccentColor or chromeTint,
						BackgroundTransparency = item.IsActiveWorkspace and 0.84 or (light and 0.92 or 0.92),
						BorderSizePixel = 0,
						LayoutOrder = 2,
						Parent = rightMeta,
					}, {
						make("UICorner", { CornerRadius = UDim.new(0, 4) }),
						make("UIPadding", {
							PaddingLeft = UDim.new(0, 5),
							PaddingRight = UDim.new(0, 5),
						}),
						make("TextLabel", {
							AutomaticSize = Enum.AutomaticSize.X,
							Size = UDim2.new(0, 0, 1, 0),
							BackgroundTransparency = 1,
							Text = wsLabel,
							TextSize = 9,
							FontFace = Font.new(activeMeta.Font, Enum.FontWeight.Medium),
							TextColor3 = item.IsActiveWorkspace and primaryText or mutedText,
						}),
					})
					metaReserveW = metaReserveW + math.min(92, #wsLabel * 6 + 14)
				end

				local textAvailW = math.max(90, rowW - 30 - metaReserveW)
				local lineText = item.Title
				if item.Subtitle and item.Subtitle ~= "" and item.Kind == "Element" then
					lineText = item.Title .. "  ·  " .. item.Subtitle
				end

				make("TextLabel", {
					Name = "Title",
					Size = UDim2.new(0, textAvailW, 1, 0),
					Position = UDim2.fromOffset(26, 0),
					BackgroundTransparency = 1,
					Text = lineText,
					TextSize = 11,
					FontFace = Font.new(activeMeta.Font, Enum.FontWeight.Medium),
					TextColor3 = primaryText,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Parent = row,
				})

				trackMatch(row.MouseEnter, function()
					tween(row, 0.10, { BackgroundTransparency = light and 0.92 or 0.91 })
				end)
				trackMatch(row.MouseLeave, function()
					tween(row, 0.10, { BackgroundTransparency = 1 })
				end)
				trackMatch(row.MouseButton1Click, function()
					Manager:Close(true)
					Manager:JumpTo(item)
				end)
			end
		end

		scrollToActiveCard()
	end

	function Manager:Subscribe(fn)
		if type(fn) ~= "function" then
			return function() end
		end
		table.insert(Manager.Listeners, fn)
		return function()
			for i = #Manager.Listeners, 1, -1 do
				if Manager.Listeners[i] == fn then
					table.remove(Manager.Listeners, i)
					break
				end
			end
		end
	end

	function Manager:GetWorkspaces()
		pruneDestroyed()
		local out = {}
		for _, entry in ipairs(Manager.Workspaces) do
			local meta = extractWorkspaceMeta(entry)
			meta.Active = (entry.Id == Manager.ActiveId)
			meta.Window = entry.Window
			table.insert(out, meta)
		end
		return out
	end

	function Manager:GetCount()
		pruneDestroyed()
		return #Manager.Workspaces
	end

	function Manager:GetActive()
		local entry = getActiveEntry()
		return entry and entry.Window or nil, entry and entry.Id or nil
	end

	function Manager:Register(window, windUI, creator, opts)
		pruneDestroyed()
		if not window then
			return nil
		end

		for _, existing in ipairs(Manager.Workspaces) do
			if existing.Window == window then
				return existing.Id
			end
		end

		Manager.NextSeq = Manager.NextSeq + 1
		local id = "ws_" .. tostring(Manager.NextSeq)
		local entry = {
			Id = id,
			Window = window,
			WindUI = windUI,
			Creator = creator,
			CreatedAt = os.clock(),
		}

		window._WorkspaceId = id
		window.WorkspaceSuspended = false

		table.insert(Manager.Workspaces, entry)
		Manager.ById[id] = entry

		local autoFocus = true
		if typeof(opts) == "table" and opts.AutoFocus == false then
			autoFocus = false
		end

		if not Manager.ActiveId or autoFocus then
			local prevId = Manager.ActiveId
			if prevId and prevId ~= id and Manager.ById[prevId] then
				setEntrySurfaceEnabled(Manager.ById[prevId], false)
			end
			Manager.ActiveId = id
			setEntrySurfaceEnabled(entry, true)
		else
			setEntrySurfaceEnabled(entry, false)
		end

		if Manager.IsOpen then
			renderOverlay()
		end
		notifyListeners("register", id)
		return id
	end

	function Manager:SwitchTo(idOrTitle, animate)
		pruneDestroyed()
		local target = Manager.ById[idOrTitle]
		if not target and type(idOrTitle) == "string" then
			local needle = string.lower(idOrTitle)
			for _, entry in ipairs(Manager.Workspaces) do
				if entry.Window and string.lower(tostring(entry.Window.Title or "")) == needle then
					target = entry
					break
				end
			end
		elseif not target and type(idOrTitle) == "number" then
			target = Manager.Workspaces[idOrTitle]
		end

		if not target or not target.Window or target.Window.Destroyed then
			return false
		end

		local wasSame = (Manager.ActiveId == target.Id)
		for _, entry in ipairs(Manager.Workspaces) do
			if entry.Id ~= target.Id then
				setEntrySurfaceEnabled(entry, false)
			end
		end

		Manager.ActiveId = target.Id
		setEntrySurfaceEnabled(target, true)

		local win = target.Window
		if win.Closed and win.Open then
			pcall(function()
				win:Open()
			end)
		elseif win.LibraryHidden and win.SetLibraryHidden then
			pcall(function()
				win:SetLibraryHidden(false)
			end)
		elseif animate ~= false and not wasSame then
			local scaleObj = target.WindUI and target.WindUI.UIScaleObj
			if scaleObj and typeof(scaleObj.Scale) == "number" then
				local targetScale = math.max(target.WindUI.UIScale or scaleObj.Scale or 1, 0.1)
				scaleObj.Scale = targetScale * 0.96
				tween(scaleObj, 0.18, { Scale = targetScale }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			end
		end

		if Manager.IsOpen then
			renderOverlay()
		end
		notifyListeners("switch", target.Id)
		return true
	end

	function Manager:Unregister(id)
		local entry = id and Manager.ById[id] or nil
		if not entry then
			pruneDestroyed()
			return
		end

		local removedIdx = 1
		for i, item in ipairs(Manager.Workspaces) do
			if item.Id == id then
				removedIdx = i
				table.remove(Manager.Workspaces, i)
				break
			end
		end
		Manager.ById[id] = nil

		local wasActive = (Manager.ActiveId == id)
		if wasActive then
			Manager.ActiveId = nil
		end

		pruneDestroyed()

		if #Manager.Workspaces == 0 then
			destroyOverlay()
			notifyListeners("unregister", id)
			return
		end

		if wasActive then
			local fallbackIdx = math.clamp(removedIdx, 1, #Manager.Workspaces)
			local nextEntry = Manager.Workspaces[fallbackIdx]
			if nextEntry then
				Manager:SwitchTo(nextEntry.Id, true)
			end
		elseif Manager.IsOpen then
			renderOverlay()
		end

		notifyListeners("unregister", id)
	end

	function Manager:DestroyWorkspace(id)
		local entry = Manager.ById[id]
		if not entry then
			return false
		end
		local win = entry.Window
		-- Unregister first so UI & fallback activation respond immediately without waiting 0.32s
		Manager:Unregister(id)
		if win and not win.Destroyed and win.Destroy then
			pcall(function()
				win:Destroy()
			end)
		end
		return true
	end

	function Manager:Refresh()
		pruneDestroyed()
		if Manager.IsOpen then
			if #Manager.Workspaces == 0 then
				destroyOverlay()
			else
				renderOverlay()
			end
		end
	end

	function Manager:SetSearchQuery(query)
		local nextQ = type(query) == "string" and query or ""
		Manager.SearchQuery = nextQ
		local overlay = Manager._overlay
		if overlay and overlay.SearchBox and overlay.SearchBox.Text ~= nextQ then
			overlay.SearchBox.Text = nextQ
		end
		if Manager.IsOpen then
			renderOverlay()
		end
	end

	function Manager:Open(animate)
		pruneDestroyed()
		if #Manager.Workspaces == 0 then
			return false
		end

		local overlay = ensureOverlay()
		if not overlay then
			return false
		end

		Manager.SearchQuery = ""
		if overlay.SearchBox and overlay.SearchBox.Text ~= "" then
			overlay.SearchBox.Text = ""
		end
		if overlay.SearchClearBtn then
			overlay.SearchClearBtn.Visible = false
		end

		renderOverlay()

		Manager._animToken = Manager._animToken + 1
		local myToken = Manager._animToken
		Manager.IsOpen = true

		local targetY = overlay.TargetYOffset
		local targetScrimTrans = overlay.IsLight and 0.64 or 0.56

		overlay.Gui.Enabled = true
		if animate == false then
			overlay.Scrim.BackgroundTransparency = targetScrimTrans
			overlay.Shelf.Position = UDim2.new(0.5, 0, 1, targetY)
			overlay.ShelfShadow.Position = UDim2.new(0.5, 0, 1, targetY + 6)
			overlay.ShelfScale.Scale = 1
		else
			overlay.Scrim.BackgroundTransparency = 1
			overlay.Shelf.Position = UDim2.new(0.5, 0, 1, targetY + 14)
			overlay.ShelfShadow.Position = UDim2.new(0.5, 0, 1, targetY + 20)
			overlay.ShelfScale.Scale = 0.95

			tween(overlay.Scrim, 0.16, { BackgroundTransparency = targetScrimTrans }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			tween(overlay.Shelf, 0.20, { Position = UDim2.new(0.5, 0, 1, targetY) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			tween(overlay.ShelfShadow, 0.20, { Position = UDim2.new(0.5, 0, 1, targetY + 6) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
			tween(overlay.ShelfScale, 0.20, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
		end

		local _ = myToken
		notifyListeners("open", Manager.ActiveId)
		return true
	end

	function Manager:Close(animate)
		if not Manager.IsOpen then
			return false
		end
		Manager.IsOpen = false
		Manager._animToken = Manager._animToken + 1
		local myToken = Manager._animToken

		local overlay = Manager._overlay
		if overlay and overlay.SearchBox then
			pcall(function()
				overlay.SearchBox:ReleaseFocus()
			end)
		end
		if overlay and overlay.Gui and overlay.Gui.Parent then
			if animate == false then
				overlay.Gui.Enabled = false
			else
				local targetY = overlay.TargetYOffset
				tween(overlay.Scrim, 0.14, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
				tween(overlay.Shelf, 0.14, { Position = UDim2.new(0.5, 0, 1, targetY + 12) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
				tween(overlay.ShelfShadow, 0.14, { Position = UDim2.new(0.5, 0, 1, targetY + 18) }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
				tween(overlay.ShelfScale, 0.14, { Scale = 0.96 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In)
				task.delay(0.15, function()
					if Manager._animToken == myToken and not Manager.IsOpen and overlay.Gui and overlay.Gui.Parent then
						overlay.Gui.Enabled = false
					end
				end)
			end
		end

		notifyListeners("close", Manager.ActiveId)
		return true
	end

	function Manager:Toggle(animate)
		if Manager.IsOpen then
			Manager:Close(animate)
			return false
		else
			return Manager:Open(animate)
		end
	end

	return Manager
end

local function getManager()
	local env = getSharedEnv()
	if env then
		local existing = env[SHARED_KEY]
		if
			typeof(existing) == "table"
			and existing.Register
			and existing.SwitchTo
			and existing.Toggle
			and (tonumber(existing.Version) or 1) >= MANAGER_VERSION
		then
			return existing
		end
		local created = createManager()
		if typeof(existing) == "table" and typeof(existing.Workspaces) == "table" then
			if existing.Close then
				pcall(function()
					existing:Close(false)
				end)
			end
			if existing._overlay and existing._overlay.Gui then
				pcall(function()
					existing._overlay.Gui:Destroy()
				end)
			end
			created.NextSeq = tonumber(existing.NextSeq) or 0
			created.ActiveId = existing.ActiveId
			for _, ws in ipairs(existing.Workspaces) do
				if typeof(ws) == "table" and ws.Window and not ws.Window.Destroyed and ws.Id then
					table.insert(created.Workspaces, ws)
					created.ById[ws.Id] = ws
				end
			end
		end
		env[SHARED_KEY] = created
		return created
	end
	return createManager()
end

return getManager()
