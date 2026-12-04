local ScreenAdapt = {}

function ScreenAdapt.NormalizeMode(raw)
	if raw == false then
		return "Off"
	elseif raw == true or raw == nil then
		return "Auto"
	end
	if type(raw) ~= "string" then
		return "Auto"
	end
	local s = string.lower((string.gsub(raw, "[%s_%-]+", "")))
	if s == "off" or s == "none" or s == "manual" or s == "disabled" or s == "false" then
		return "Off"
	elseif s == "compact" or s == "mobile" or s == "phone" or s == "small" then
		return "Compact"
	elseif s == "standard" or s == "normal" or s == "tablet" or s == "default" or s == "medium" then
		return "Standard"
	elseif s == "large" or s == "big" or s == "desktop" or s == "wide" or s == "full" then
		return "Large"
	end
	return "Auto"
end

local function classifyViewport(vp, isTouchOnly)
	if vp.X <= 760 or vp.Y <= 440 or (isTouchOnly and vp.X <= 920 and vp.Y <= 480) then
		return "Phone"
	elseif vp.X <= 1180 or vp.Y <= 680 then
		return "Tablet"
	end
	return "Desktop"
end

function ScreenAdapt.Attach(Window, Config, deps)
	deps = deps or {}
	local Creator = deps.Creator
	local Tween = deps.Tween
	local GuiService = deps.GuiService
	local updateTopbarCenterLayout = deps.updateTopbarCenterLayout
	local isTouchOnly = deps.isTouchOnly == true

	local baseSizeVec = Vector2.new(
		math.max(320, Window.Size and Window.Size.X.Offset or 640),
		math.max(240, Window.Size and Window.Size.Y.Offset or 470)
	)
	Window._LogicalBaseSize = baseSizeVec
	Window._ScreenAdaptListeners = Window._ScreenAdaptListeners or {}

	local rawCfg = Config and Config.ScreenAdapt
	local initialMode
	if rawCfg ~= nil then
		if typeof(rawCfg) == "table" then
			initialMode = rawCfg.Enabled == false and "Off" or ScreenAdapt.NormalizeMode(rawCfg.Mode or rawCfg.Preset or "Auto")
		else
			initialMode = ScreenAdapt.NormalizeMode(rawCfg)
		end
	elseif Config and Config.AutoScale == false then
		initialMode = "Off"
	else
		initialMode = "Auto"
	end

	local cfgTable = typeof(rawCfg) == "table" and rawCfg or {}
	local state = {
		Enabled = initialMode ~= "Off",
		Mode = initialMode,
		MinScale = math.clamp(tonumber(cfgTable.MinScale) or 0.35, 0.25, 1.0),
		MaxScale = math.clamp(tonumber(cfgTable.MaxScale) or 1.25, 0.6, 2.0),
		SafeMargin = math.clamp(tonumber(cfgTable.SafeMargin) or 28, 6, 80),
		AutoResizeWindow = cfgTable.AutoResizeWindow ~= false,
		AutoSidebar = cfgTable.AutoSidebar ~= false,
		DeviceClass = "Desktop",
		ViewportSize = Vector2.new(1280, 720),
		AppliedScale = Window._BaseUIScale or 1,
		AppliedSize = baseSizeVec,
	}
	Window._ScreenAdaptState = state
	Window.AutoScale = state.Enabled

	local cameraViewportConn = nil
	local cameraChangeConn = nil
	local autoSwitchedIconOnly = false
	local lastDevClass = nil

	local function getStateSnapshot()
		return {
			Enabled = state.Enabled,
			Mode = state.Mode,
			MinScale = state.MinScale,
			MaxScale = state.MaxScale,
			SafeMargin = state.SafeMargin,
			AutoResizeWindow = state.AutoResizeWindow,
			AutoSidebar = state.AutoSidebar,
			DeviceClass = state.DeviceClass,
			ViewportSize = state.ViewportSize,
			AppliedScale = state.AppliedScale,
			AppliedSize = state.AppliedSize,
		}
	end

	local function notifyListeners()
		local snap = getStateSnapshot()
		local list = Window._ScreenAdaptListeners
		if not list then
			return
		end
		for i = #list, 1, -1 do
			local cb = list[i]
			if typeof(cb) == "function" then
				local ok = pcall(cb, snap)
				if not ok then
					table.remove(list, i)
				end
			else
				table.remove(list, i)
			end
		end
	end

	local function computeAdaptedWindowBounds(vp, devClass)
		local base = Window._LogicalBaseSize or baseSizeVec
		local minW = (Window.MinSize and Window.MinSize.X) or 560
		local minH = (Window.MinSize and Window.MinSize.Y) or 360
		local maxW = (Window.MaxSize and Window.MaxSize.X) or 960
		local maxH = (Window.MaxSize and Window.MaxSize.Y) or 680

		if not state.AutoResizeWindow or state.Mode == "Off" then
			return base.X, base.Y
		end

		local targetW = base.X
		local targetH = base.Y
		local mode = state.Mode

		if mode == "Compact" then
			targetW = math.clamp(math.floor(base.X * 0.88), math.max(360, minW - 120), base.X)
			targetH = math.clamp(math.floor(base.Y * 0.80), math.max(280, minH - 60), base.Y)
		elseif mode == "Large" then
			targetW = math.clamp(math.floor(base.X * 1.12), base.X, math.min(maxW, math.max(base.X, vp.X - 64)))
			targetH = math.clamp(math.floor(base.Y * 1.10), base.Y, math.min(maxH, math.max(base.Y, vp.Y - 72)))
		elseif mode == "Standard" then
			targetW = math.clamp(base.X, minW, maxW)
			targetH = math.clamp(base.Y, minH, maxH)
		else
			-- "Auto": gracefully shape bounds for Phone & Tablet viewports so text stays crisp
			if devClass == "Phone" then
				local phoneMinW = math.min(minW, math.max(340, vp.X - 44))
				local phoneMinH = math.min(minH - 40, math.max(280, vp.Y - 40))
				targetW = math.clamp(math.min(base.X, math.floor(vp.X * 0.92)), phoneMinW, maxW)
				targetH = math.clamp(math.min(base.Y, math.floor(base.Y * 0.80)), phoneMinH, maxH)
			elseif devClass == "Tablet" then
				targetW = math.clamp(math.min(base.X, math.floor(vp.X * 0.88)), math.min(minW, vp.X - 56), maxW)
				targetH = math.clamp(math.min(base.Y, math.floor(vp.Y * 0.86)), math.min(minH, vp.Y - 64), maxH)
			end
		end

		return math.floor(targetW + 0.5), math.floor(targetH + 0.5)
	end

	local function getSafeInsets(vp, devClass)
		local topInset = 0
		if GuiService then
			local okInset, insetTopLeft = pcall(function()
				return GuiService:GetGuiInset()
			end)
			if okInset and typeof(insetTopLeft) == "Vector2" then
				topInset = insetTopLeft.Y
			end
		end

		local isPhone = (devClass == "Phone") or vp.X <= 900 or vp.Y <= 480
		local baseM = state.SafeMargin
		local leftM = isPhone and 14 or baseM
		local rightM = isPhone and 14 or baseM
		local topM = isPhone and math.max(36, topInset + 8) or math.max(36, topInset + 10)
		local botM = isPhone and 16 or baseM

		if Window.LayoutMode == "NewForm" then
			local nav = Window.NavBar
			local navShowing = (not nav) or (nav.Enabled ~= false and not nav.UserHidden)
			if navShowing then
				local navPos = (nav and nav.Position) or Window.NavBarPosition or "Bottom"
				if navPos == "Bottom" then
					botM = math.max(botM, 68)
				elseif navPos == "Top" then
					topM = math.max(topM, 68)
				elseif navPos == "Left" then
					leftM = math.max(leftM, 68)
				elseif navPos == "Right" then
					rightM = math.max(rightM, 68)
				end
			end
		elseif Window.LayoutMode == "Classic" then
			topM = math.max(topM, isPhone and 28 or 38)
			botM = math.max(botM, isPhone and 16 or 24)
		end

		return {
			Left = leftM,
			Right = rightM,
			Top = topM,
			Bottom = botM,
		}
	end

	local function syncDragClampAttributes(insets)
		local mainFrame = Window.UIElements and Window.UIElements.Main
		if mainFrame and mainFrame.SetAttribute then
			mainFrame:SetAttribute("DragClampToParent", true)
			mainFrame:SetAttribute("DragClampLeft", insets.Left)
			mainFrame:SetAttribute("DragClampRight", insets.Right)
			mainFrame:SetAttribute("DragClampTop", insets.Top)
			mainFrame:SetAttribute("DragClampBottom", insets.Bottom)
		end
	end

	local function syncWindowSize(adaptedW, adaptedH, instant)
		if Window.IsFullscreen then
			return
		end
		local nextSize = UDim2.new(0, adaptedW, 0, adaptedH)
		Window.Size = nextSize
		state.AppliedSize = Vector2.new(adaptedW, adaptedH)
		local mainFrame = Window.UIElements and Window.UIElements.Main
		if not mainFrame or not mainFrame.Parent or Window.Closed then
			return
		end
		local cur = mainFrame.Size
		if cur.X.Scale == 0 and cur.Y.Scale == 0 and cur.X.Offset == adaptedW and cur.Y.Offset == adaptedH then
			return
		end
		if instant or not Tween then
			mainFrame.Size = nextSize
		else
			Tween(mainFrame, 0.24, { Size = nextSize }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
	end

	local function applyAutoSidebar(devClass)
		if Window.LayoutMode == "NewForm" then
			lastDevClass = nil
			return
		end
		if not state.AutoSidebar or lastDevClass == devClass then
			lastDevClass = devClass
			return
		end
		lastDevClass = devClass
		if devClass == "Phone" and Window.SidebarMode == "Full" and Window.SetSidebarMode then
			autoSwitchedIconOnly = true
			Window:SetSidebarMode("IconOnly")
		elseif devClass == "Desktop" and autoSwitchedIconOnly and Window.SidebarMode == "IconOnly" and Window.SetSidebarMode then
			autoSwitchedIconOnly = false
			Window:SetSidebarMode("Full")
		end
	end

	local function apply(instant)
		if Window.Destroyed then
			return
		end
		local cam = workspace.CurrentCamera
		if not cam then
			return
		end
		local vp = cam.ViewportSize
		if vp.X <= 0 or vp.Y <= 0 then
			return
		end

		local devClass = classifyViewport(vp, isTouchOnly)
		state.ViewportSize = vp
		state.DeviceClass = devClass

		if Window.TahoeHeader and Window.TahoeHeader.SetCompact then
			Window.TahoeHeader:SetCompact(devClass == "Phone")
		end

		local insets = getSafeInsets(vp, devClass)
		syncDragClampAttributes(insets)

		if not state.Enabled or state.Mode == "Off" then
			local base = Window._LogicalBaseSize or baseSizeVec
			syncWindowSize(base.X, base.Y, instant == true)
			if Window.SetUIScale then
				Window:SetUIScale(1.0, instant == true)
			end
			state.AppliedScale = Window:GetUIScale() or 1
			notifyListeners()
			return
		end

		local adaptedW, adaptedH = computeAdaptedWindowBounds(vp, devClass)
		applyAutoSidebar(devClass)

		if Window.IsFullscreen then
			syncWindowSize(adaptedW, adaptedH, instant == true)
			notifyListeners()
			return
		end

		local centerScaleY = 0.5
		if Window.LayoutMode == "NewForm" then
			local nav = Window.NavBar
			local navShowing = (not nav) or (nav.Enabled ~= false and not nav.UserHidden)
			if navShowing then
				local navPos = (nav and nav.Position) or Window.NavBarPosition or "Bottom"
				if navPos == "Bottom" then
					centerScaleY = 0.475
				elseif navPos == "Top" then
					centerScaleY = 0.525
				end
			end
		end

		local centerX = vp.X * 0.5
		local centerY = vp.Y * centerScaleY
		local availW = math.max(220, 2 * math.floor(math.min(centerX - insets.Left, (vp.X - insets.Right) - centerX)))
		local availH = math.max(160, 2 * math.floor(math.min(centerY - insets.Top, (vp.Y - insets.Bottom) - centerY)))

		-- Fit Window logical bounds directly inside asymmetric safe insets before UIScale
		-- so Phone/compact viewports keep crisp ~1.0x typography instead of shrinking via tiny UIScale!
		if state.AutoResizeWindow then
			adaptedW = math.min(adaptedW, availW)
			adaptedH = math.min(adaptedH, availH)
		end

		local fitScale = math.min(availW / adaptedW, availH / adaptedH)

		local modeTarget = 1.0
		if state.Mode == "Compact" then
			modeTarget = 0.88
		elseif state.Mode == "Large" then
			modeTarget = 1.08
		elseif state.Mode == "Auto" then
			if devClass == "Phone" then
				modeTarget = 0.94
			elseif devClass == "Tablet" then
				modeTarget = 0.98
			end
		end

		local finalBaseScale = math.clamp(math.min(fitScale, modeTarget), state.MinScale, state.MaxScale)
		local curBase = Window._BaseUIScale or 1
		local isCompactVP = isTouchOnly or vp.X <= 900 or vp.Y <= 480
		local targetMult = (Window.LayoutMode == "NewForm" and not isCompactVP) and (Window.NewFormScaleFactor or 0.85) or 1
		local effScale = math.max(0.1, finalBaseScale * targetMult)

		-- Guarantee rendered Window size fits strictly within asymmetric safe insets (even if AutoResizeWindow == false or scale > 1)
		if adaptedW * effScale > availW then
			adaptedW = math.max(220, math.floor(availW / effScale))
		end
		if adaptedH * effScale > availH then
			adaptedH = math.max(160, math.floor(availH / effScale))
		end
		syncWindowSize(adaptedW, adaptedH, instant == true)

		local liveScale = Window.GetUIScale and (Window:GetUIScale() or 1) or 1

		if math.abs(finalBaseScale - curBase) > 0.02 or math.abs(liveScale - finalBaseScale * targetMult) > 0.015 then
			if Window.SetUIScale then
				Window:SetUIScale(finalBaseScale, instant == true)
			end
		end

		state.AppliedScale = Window.GetUIScale and (Window:GetUIScale() or finalBaseScale) or finalBaseScale
		if updateTopbarCenterLayout then
			updateTopbarCenterLayout(false)
		end
		notifyListeners()
	end

	local function bindCameraViewport()
		if cameraViewportConn then
			cameraViewportConn:Disconnect()
			cameraViewportConn = nil
		end
		local cam = workspace.CurrentCamera
		if cam and Creator and Creator.AddSignal then
			cameraViewportConn = Creator.AddSignal(cam:GetPropertyChangedSignal("ViewportSize"), function()
				apply(false)
			end)
		end
		apply(true)
	end

	if Creator and Creator.AddSignal then
		cameraChangeConn = Creator.AddSignal(workspace:GetPropertyChangedSignal("CurrentCamera"), bindCameraViewport)
		if Window.UIElements and Window.UIElements.Main then
			Creator.AddSignal(Window.UIElements.Main.Destroying, function()
				if cameraViewportConn then
					cameraViewportConn:Disconnect()
					cameraViewportConn = nil
				end
				if cameraChangeConn then
					cameraChangeConn:Disconnect()
					cameraChangeConn = nil
				end
			end)
		end
	end
	bindCameraViewport()

	function Window:SetScreenAdapt(modeOrConfig, instant)
		if typeof(modeOrConfig) == "table" then
			if modeOrConfig.Mode ~= nil or modeOrConfig.Preset ~= nil then
				state.Mode = ScreenAdapt.NormalizeMode(modeOrConfig.Mode or modeOrConfig.Preset)
			end
			if modeOrConfig.Enabled ~= nil then
				state.Enabled = modeOrConfig.Enabled == true
				if not state.Enabled then
					state.Mode = "Off"
				elseif state.Mode == "Off" then
					state.Mode = "Auto"
				end
			else
				state.Enabled = state.Mode ~= "Off"
			end
			if modeOrConfig.MinScale ~= nil then
				state.MinScale = math.clamp(tonumber(modeOrConfig.MinScale) or state.MinScale, 0.25, 1.0)
			end
			if modeOrConfig.MaxScale ~= nil then
				state.MaxScale = math.clamp(tonumber(modeOrConfig.MaxScale) or state.MaxScale, 0.6, 2.0)
			end
			if modeOrConfig.SafeMargin ~= nil then
				state.SafeMargin = math.clamp(tonumber(modeOrConfig.SafeMargin) or state.SafeMargin, 6, 80)
			end
			if modeOrConfig.AutoResizeWindow ~= nil then
				state.AutoResizeWindow = modeOrConfig.AutoResizeWindow == true
			end
			if modeOrConfig.AutoSidebar ~= nil then
				state.AutoSidebar = modeOrConfig.AutoSidebar == true
			end
		else
			state.Mode = ScreenAdapt.NormalizeMode(modeOrConfig)
			state.Enabled = state.Mode ~= "Off"
		end
		Window.AutoScale = state.Enabled
		apply(instant == true)
		return Window
	end

	function Window:GetScreenAdapt()
		return getStateSnapshot()
	end

	function Window:UpdateScreenAdapt(instant)
		apply(instant == true)
		return Window
	end

	function Window:OnScreenAdaptChanged(callback)
		if typeof(callback) ~= "function" then
			return function() end
		end
		table.insert(Window._ScreenAdaptListeners, callback)
		return function()
			for i = #Window._ScreenAdaptListeners, 1, -1 do
				if Window._ScreenAdaptListeners[i] == callback then
					table.remove(Window._ScreenAdaptListeners, i)
					break
				end
			end
		end
	end

	return {
		Apply = apply,
		GetState = getStateSnapshot,
		GetSafeInsets = function()
			local cam = workspace.CurrentCamera
			local vp = (cam and cam.ViewportSize) or Vector2.new(1280, 720)
			return getSafeInsets(vp, classifyViewport(vp, isTouchOnly))
		end,
	}
end

return ScreenAdapt
