local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local RunService = cloneref(game:GetService("RunService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local TweenService = cloneref(game:GetService("TweenService"))
local LocalizationService = cloneref(game:GetService("LocalizationService"))
local HttpService = cloneref(game:GetService("HttpService"))

local DynamicShapeModule = require("./DynamicShape")

local RenderStepped = RunService.Heartbeat

local IconsURL = "https://raw.githubusercontent.com/Footagesus/Icons/main/Main-v2.lua"

local Icons = require("../Icons/Main-v2")

Icons.SetIconsType("lucide")

local WindUI

local Creator
Creator = {
	Font = "rbxassetid://12187365364",
	Localization = nil,
	CanDraggable = true,
	Theme = nil,
	Themes = nil,
	Icons = Icons,
	Signals = {},
	Objects = {},
	LocalizationObjects = {},
	UIScale = 1,
	FontObjects = {},
	Language = string.match(tostring(LocalizationService and LocalizationService.SystemLocaleId or "en-us"), "^[a-z]+") or "en",
	Request = http_request or (syn and syn.request) or request,
	DefaultProperties = {
		ScreenGui = {
			ResetOnSpawn = false,
			ZIndexBehavior = "Sibling",
		},
		CanvasGroup = {
			BorderSizePixel = 0,
			BackgroundColor3 = Color3.new(1, 1, 1),
		},
		Frame = {
			BorderSizePixel = 0,
			BackgroundColor3 = Color3.new(1, 1, 1),
		},
		TextLabel = {
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Text = "",
			RichText = true,
			TextColor3 = Color3.new(1, 1, 1),
			TextSize = 14,
		},
		TextButton = {
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			TextColor3 = Color3.new(1, 1, 1),
			TextSize = 14,
		},
		TextBox = {
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderColor3 = Color3.new(0, 0, 0),
			ClearTextOnFocus = false,
			Text = "",
			TextColor3 = Color3.new(0, 0, 0),
			TextSize = 14,
		},
		ImageLabel = {
			BackgroundTransparency = 1,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		},
		ImageButton = {
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			AutoButtonColor = false,
		},
		UIListLayout = {
			SortOrder = "LayoutOrder",
		},
		ScrollingFrame = {
			ScrollBarImageTransparency = 1,
			BorderSizePixel = 0,
		},
		VideoFrame = {
			BorderSizePixel = 0,
		},
	},
	Colors = {
		Red = "#e53935",
		Orange = "#f57c00",
		Green = "#43a047",
		Blue = "#039be5",
		White = "#ffffff",
		Grey = "#484848",
	},
	ThemeFallbacks = nil,
	--[[Shapes = {
		["Square"] = "rbxassetid://82909646051652",
		["Square-Outline"] = "rbxassetid://72946211851948",

		["Squircle"] = "rbxassetid://80999662900595",
		["SquircleOutline"] = "rbxassetid://117788349049947",
		["Squircle-Outline"] = "rbxassetid://117817408534198",

		["SquircleOutline2"] = "rbxassetid://117817408534198",

		["Shadow-sm"] = "rbxassetid://84825982946844",

		["Squircle-TL-TR"] = "rbxassetid://73569156276236",
		["Squircle-BL-BR"] = "rbxassetid://93853842912264",
		["Squircle-TL-TR-Outline"] = "rbxassetid://136702870075563",
		["Squircle-BL-BR-Outline"] = "rbxassetid://75035847706564",

		["Glass-0.7"] = "rbxassetid://79047752995006",
		["Glass-1"] = "rbxassetid://97324581055162",
		["Glass-1.4"] = "rbxassetid://95071123641270",
	},]]
	ThemeChangeCallbacks = {},
}

function Creator.Init(WindUITable)
	WindUI = WindUITable

	Creator.ThemeFallbacks = require("../themes/Fallbacks")(Creator)

	Creator.UIScale = WindUITable.UIScale

	DynamicShapeModule:Init(Creator)
end

function Creator.GetLiveScale()
	local live = WindUI and WindUI.UIScaleObj and WindUI.UIScaleObj.Scale
	return math.max(live or Creator.UIScale or 1, 0.1)
end

function Creator.AddSignal(Signal, Function)
	local conn = Signal:Connect(Function)
	table.insert(Creator.Signals, conn)
	return conn
end

function Creator.DisconnectAll()
	for idx = #Creator.Signals, 1, -1 do
		local Connection = table.remove(Creator.Signals, idx)
		if Connection then
			pcall(function()
				Connection:Disconnect()
			end)
		end
	end
	table.clear(Creator.Objects)
	table.clear(Creator.FontObjects)
	table.clear(Creator.LocalizationObjects)
end

function Creator.SafeCallback(Function, ...)
	if not Function then
		return
	end

	local Success, Event = pcall(Function, ...)
	if not Success then
		if WindUI and WindUI.Window and WindUI.Window.Debug then
			local _, i = Event:find(":%d+: ")

			warn("[ WindUI: DEBUG Mode ] " .. Event)

			return WindUI:Notify({
				Title = "DEBUG Mode: Error",
				Content = not i and Event or Event:sub(i + 1),
				Duration = 8,
			})
		end
	end
end

function Creator.Gradient(stops, props)
	if WindUI and WindUI.Gradient then
		return WindUI:Gradient(stops, props)
	end

	local colorSequence = {}
	local transparencySequence = {}

	for posStr, stop in next, stops do
		local position = tonumber(posStr)
		if position then
			position = math.clamp(position / 100, 0, 1)
			table.insert(colorSequence, ColorSequenceKeypoint.new(position, stop.Color))
			table.insert(transparencySequence, NumberSequenceKeypoint.new(position, stop.Transparency or 0))
		end
	end

	table.sort(colorSequence, function(a, b)
		return a.Time < b.Time
	end)
	table.sort(transparencySequence, function(a, b)
		return a.Time < b.Time
	end)

	if #colorSequence < 2 then
		error("ColorSequence requires at least 2 keypoints")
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

local ThemePropCache = setmetatable({}, { __mode = "k" })
local ThemeMissSentinel = {}
local GradientObjects = {}

local function setPropSafe(obj, prop, val)
	obj[prop] = val
end

local function syncFontFaceSafe(obj, fontId)
	local ff = obj.FontFace
	if ff and ff.Family ~= fontId then
		obj.FontFace = Font.new(fontId, ff.Weight, ff.Style)
	end
end

function Creator.SetTheme(Theme)
	local PreviousTheme = Creator.Theme
	Creator.Theme = Theme
	if Theme then
		ThemePropCache[Theme] = nil
	end
	Creator.UpdateTheme(nil, false)

	for _, Callback in next, Creator.ThemeChangeCallbacks do
		Creator.SafeCallback(Callback, Theme, PreviousTheme)
	end
end

function Creator.IsThemeDark(theme)
	theme = theme or Creator.Theme
	if not theme then
		return true
	end
	local bg = Creator.GetThemeProperty("WindowBackground", theme) or Creator.GetThemeProperty("Background", theme)
	if typeof(bg) == "Color3" then
		return Creator.GetPerceivedBrightness(bg) < 0.5
	end
	return true
end

function Creator.AddFontObject(Object)
	if not Object then
		return
	end
	Creator.FontObjects[#Creator.FontObjects + 1] = Object
	pcall(syncFontFaceSafe, Object, Creator.Font)
end

function Creator.UpdateFont(FontId)
	Creator.Font = FontId
	for i = #Creator.FontObjects, 1, -1 do
		local Obj = Creator.FontObjects[i]
		if Obj and Obj.Parent ~= nil then
			pcall(syncFontFaceSafe, Obj, FontId)
		elseif not Obj then
			table.remove(Creator.FontObjects, i)
		end
	end
end

local function parseRawThemeVal(value, themeTable)
	if value == nil then
		return nil, false
	end
	local t = typeof(value)
	if t == "Color3" or t == "number" then
		return value, true
	end
	if t == "string" then
		if string.byte(value, 1) == 35 then -- '#'
			return Color3.fromHex(value), true
		end
		return value, false
	end
	if t == "table" and value.Color and value.Transparency then
		return value, true
	end
	if t == "function" then
		return value(themeTable), false -- dynamic function: do not memoize
	end
	return value, true
end

local function resolveThemePropertyUncached(Property, Theme, depth)
	if depth > 6 then
		return nil, true
	end

	local raw = Theme[Property]
	if raw ~= nil then
		local val, cacheable = parseRawThemeVal(raw, Theme)
		if typeof(val) == "string" and string.byte(val, 1) ~= 35 then
			local refVal, refCacheable = resolveThemePropertyUncached(val, Theme, depth + 1)
			if refVal ~= nil then
				return refVal, cacheable and refCacheable
			end
		elseif val ~= nil then
			return val, cacheable
		end
	end

	local fallbackProperty = Creator.ThemeFallbacks and Creator.ThemeFallbacks[Property]
	if fallbackProperty ~= nil then
		if typeof(fallbackProperty) == "string" and string.byte(fallbackProperty, 1) ~= 35 then
			return resolveThemePropertyUncached(fallbackProperty, Theme, depth + 1)
		else
			return parseRawThemeVal(fallbackProperty, Theme)
		end
	end

	local darkTheme = Creator.Themes and (Creator.Themes["MacOS"] or Creator.Themes["Dark"])
	if darkTheme and darkTheme ~= Theme then
		local dRaw = darkTheme[Property]
		if dRaw ~= nil then
			local dVal, dCacheable = parseRawThemeVal(dRaw, darkTheme)
			if typeof(dVal) == "string" and string.byte(dVal, 1) ~= 35 then
				local refVal, refCacheable = resolveThemePropertyUncached(dVal, darkTheme, depth + 1)
				if refVal ~= nil then
					return refVal, dCacheable and refCacheable
				end
			elseif dVal ~= nil then
				return dVal, dCacheable
			end
		end

		if fallbackProperty ~= nil then
			if typeof(fallbackProperty) == "string" and string.byte(fallbackProperty, 1) ~= 35 then
				return resolveThemePropertyUncached(fallbackProperty, darkTheme, depth + 1)
			else
				return parseRawThemeVal(fallbackProperty, darkTheme)
			end
		end
	end

	return nil, true
end

function Creator.GetThemeProperty(Property, Theme)
	Theme = Theme or Creator.Theme or (Creator.Themes and (Creator.Themes.MacOS or Creator.Themes.Dark))
	if not Theme then
		return nil
	end

	local cache = ThemePropCache[Theme]
	if cache then
		local hit = cache[Property]
		if hit ~= nil then
			return hit ~= ThemeMissSentinel and hit or nil
		end
	end

	local resolved, cacheable = resolveThemePropertyUncached(Property, Theme, 0)
	if cacheable then
		if not cache then
			cache = {}
			ThemePropCache[Theme] = cache
		end
		cache[Property] = resolved ~= nil and resolved or ThemeMissSentinel
	end
	return resolved
end

function Creator.AddThemeObject(Object, Properties, skipUpdate)
	if not Object then
		return nil
	end
	local existing = Creator.Objects[Object]
	if existing then
		local existingProps = existing.Properties
		for prop, value in pairs(Properties) do
			existingProps[prop] = value
		end
	else
		Creator.Objects[Object] = { Object = Object, Properties = Properties }
	end

	if not skipUpdate then
		Creator.UpdateTheme(Object, false)
	end
	return Object
end

function Creator.AddLangObject(idx)
	local currentObj = Creator.LocalizationObjects[idx]
	if not currentObj then
		return
	end

	local Object = currentObj.Object

	Creator.SetLangForObject(idx)

	return Object
end

function Creator.UpdateTheme(TargetObject, isTween, isTweenTarget, Duration, EasingStyle, EasingDirection)
	local activeTheme = Creator.Theme
	local function ApplyTheme(objData)
		local target = objData and objData.Object
		if not target then
			return
		end
		local props = objData.Properties
		if not props then
			return
		end
		for Property, ColorKey in pairs(props) do
			local value = Creator.GetThemeProperty(ColorKey, activeTheme)
			if value ~= nil then
				local valType = typeof(value)
				if valType == "Color3" then
					local gradient = GradientObjects[target]
					if gradient then
						gradient:Destroy()
						GradientObjects[target] = nil
					end

					if isTweenTarget then
						pcall(function()
							Creator.Tween(
								target,
								Duration or 0.2,
								{ [Property] = value },
								EasingStyle or Enum.EasingStyle.Quint,
								EasingDirection or Enum.EasingDirection.Out
							):Play()
						end)
					elseif isTween then
						pcall(function()
							Creator.Tween(target, 0.08, { [Property] = value }):Play()
						end)
					else
						pcall(setPropSafe, target, Property, value)
					end
				elseif valType == "table" and value.Color and value.Transparency then
					pcall(setPropSafe, target, Property, Color3.new(1, 1, 1))

					local gradient = GradientObjects[target] or target:FindFirstChild("LibraryGradient")
					if not gradient then
						gradient = Instance.new("UIGradient")
						gradient.Name = "LibraryGradient"
						gradient.Parent = target
					end
					GradientObjects[target] = gradient

					gradient.Color = value.Color
					gradient.Transparency = value.Transparency

					for prop, propValue in pairs(value) do
						if prop ~= "Color" and prop ~= "Transparency" then
							pcall(setPropSafe, gradient, prop, propValue)
						end
					end
				elseif valType == "number" then
					if isTweenTarget then
						pcall(function()
							Creator.Tween(
								target,
								Duration or 0.2,
								{ [Property] = value },
								EasingStyle or Enum.EasingStyle.Quint,
								EasingDirection or Enum.EasingDirection.Out
							):Play()
						end)
					elseif isTween then
						pcall(function()
							Creator.Tween(target, 0.08, { [Property] = value }):Play()
						end)
					else
						pcall(setPropSafe, target, Property, value)
					end
				end
			else
				local gradient = GradientObjects[target]
				if gradient then
					gradient:Destroy()
					GradientObjects[target] = nil
				end
			end
		end
	end

	if TargetObject then
		local objData = Creator.Objects[TargetObject]
		if objData then
			ApplyTheme(objData)
		end
	else
		for key, objData in pairs(Creator.Objects) do
			if not objData or not objData.Object then
				Creator.Objects[key] = nil
				GradientObjects[key] = nil
			else
				ApplyTheme(objData)
			end
		end
	end
end

function Creator.SetThemeTag(Object, ThemeTag, Duration, EasingStyle, EasingDirection)
	Creator.AddThemeObject(Object, ThemeTag, true)
	Creator.UpdateTheme(Object, false, true, Duration, EasingStyle, EasingDirection)
end

function Creator.SetLangForObject(index)
	if Creator.Localization and Creator.Localization.Enabled then
		local data = Creator.LocalizationObjects[index]
		if not data or not data.Object then
			return
		end

		local obj = data.Object
		local translationId = data.TranslationId

		local translations = Creator.Localization.Translations[Creator.Language]
		if translations and translations[translationId] then
			obj.Text = translations[translationId]
		else
			local enTranslations = Creator.Localization
					and Creator.Localization.Translations
					and Creator.Localization.Translations.en
				or nil
			if enTranslations and enTranslations[translationId] then
				obj.Text = enTranslations[translationId]
			else
				obj.Text = "[" .. translationId .. "]"
			end
		end
	end
end

function Creator:ChangeTranslationKey(object, newKey)
	if Creator.Localization and Creator.Localization.Enabled and type(newKey) == "string" then
		local ParsedKey = string.match(newKey, "^" .. Creator.Localization.Prefix .. "(.+)")
		if ParsedKey then
			for i, data in ipairs(Creator.LocalizationObjects) do
				if data.Object == object then
					data.TranslationId = ParsedKey
					Creator.SetLangForObject(i)
					return
				end
			end

			table.insert(Creator.LocalizationObjects, {
				TranslationId = ParsedKey,
				Object = object,
			})
			Creator.SetLangForObject(#Creator.LocalizationObjects)
		end
	end
end

function Creator.UpdateLang(newLang)
	if newLang then
		Creator.Language = newLang
	end

	for i = #Creator.LocalizationObjects, 1, -1 do
		local data = Creator.LocalizationObjects[i]
		if data and data.Object and data.Object.Parent ~= nil then
			Creator.SetLangForObject(i)
		else
			table.remove(Creator.LocalizationObjects, i)
		end
	end
end

function Creator.SetLanguage(lang)
	Creator.Language = lang
	Creator.UpdateLang()
end

local EMPTY_ICON_FALLBACK = {
	"",
	{
		ImageRectPosition = Vector2.new(0, 0),
		ImageRectSize = Vector2.new(0, 0),
	},
}

function Creator.Icon(Icon, formatdefault)
	local IconData = Icons.Icon2(Icon, nil, formatdefault ~= false)
	if IconData == nil then
		return EMPTY_ICON_FALLBACK
	end
	return IconData
end

function Creator.AddIcons(packName, iconsData)
	return Icons.AddIcons(packName, iconsData)
end

function Creator.New(ClassName, Properties, Children)
	local Object = Instance.new(ClassName)

	local defaults = Creator.DefaultProperties[ClassName]
	if defaults then
		for propName, propValue in next, defaults do
			Object[propName] = propValue
		end
	end

	local targetParent = nil
	if Properties then
		local loc = Creator.Localization
		local locEnabled = loc and loc.Enabled
		for propName, propValue in next, Properties do
			if propName == "Parent" then
				targetParent = propValue
			elseif propName ~= "ThemeTag" then
				Object[propName] = propValue
				if locEnabled and propName == "Text" and type(propValue) == "string" then
					local TranslationId = string.match(propValue, "^" .. loc.Prefix .. "(.+)")
					if TranslationId then
						local currentId = #Creator.LocalizationObjects + 1
						Creator.LocalizationObjects[currentId] = { TranslationId = TranslationId, Object = Object }
						Creator.SetLangForObject(currentId)
					end
				end
			end
		end
	end

	if Children then
		for _, Child in next, Children do
			Child.Parent = Object
		end
	end

	if Properties then
		if Properties.ThemeTag then
			Creator.AddThemeObject(Object, Properties.ThemeTag)
		end
		if Properties.FontFace then
			Creator.AddFontObject(Object)
		end
	end

	if targetParent ~= nil then
		Object.Parent = targetParent
	end
	return Object
end

function Creator.Tween(Object, Time, Properties, ...)
	return TweenService:Create(Object, TweenInfo.new(Time, ...), Properties)
end

--[[function Creator.NewRoundFrame(Radius, Type, Properties, Children, isButton, ReturnTable)
	local function getImageForType(shapeType)
		return Creator.Shapes[shapeType]
	end

	local function getSliceCenterForType(shapeType)
		return not table.find({ "Shadow-sm", "Glass-0.7", "Glass-1", "Glass-1.4" }, shapeType)
				and Rect.new(512 / 2, 512 / 2, 512 / 2, 512 / 2)
			or Rect.new(512, 512, 512, 512)
	end

	local Image = Creator.New(isButton and "ImageButton" or "ImageLabel", {
		Image = getImageForType(Type),
		ScaleType = "Slice",
		SliceCenter = getSliceCenterForType(Type),
		SliceScale = 1,
		BackgroundTransparency = 1,
		ThemeTag = Properties.ThemeTag and Properties.ThemeTag,
	}, Children)

	for k, v in pairs(Properties or {}) do
		if k ~= "ThemeTag" then
			Image[k] = v
		end
	end

	local function UpdateSliceScale(newRadius)
		local sliceScale = not table.find({ "Shadow-sm", "Glass-0.7", "Glass-1", "Glass-1.4" }, Type)
				and (newRadius / (512 / 2))
			or (newRadius / 512)
		Image.SliceScale = math.max(sliceScale, 0.0001)
	end

	local Wrapper = {}

	function Wrapper:SetRadius(newRadius)
		UpdateSliceScale(newRadius)
	end

	function Wrapper:SetType(newType)
		Type = newType
		Image.Image = getImageForType(newType)
		Image.SliceCenter = getSliceCenterForType(newType)
		UpdateSliceScale(Radius)
	end

	function Wrapper:UpdateShape(newRadius, newType)
		if newType then
			Type = newType
			Image.Image = getImageForType(newType)
			Image.SliceCenter = getSliceCenterForType(newType)
		end
		if newRadius then
			Radius = newRadius
		end
		UpdateSliceScale(Radius)
	end

	function Wrapper:GetRadius()
		return Radius
	end

	function Wrapper:GetType()
		return Type
	end

	UpdateSliceScale(Radius)

	return Image, ReturnTable and Wrapper or nil
end]]

function Creator.NewRoundFrame(Radius, Type, Properties, Children, IsButton, ReturnTable)
	return DynamicShapeModule:New(Radius, Type, Properties, Children, IsButton, nil)
end

function Creator.NewShadow(props)
	props = props or {}

	local function resolveShadowAlpha()
		if props.Transparency ~= nil then
			return props.Transparency
		end
		local dark = if Creator.IsThemeDark then Creator.IsThemeDark() else true
		return dark and (props.DarkTransparency or 0.56) or (props.LightTransparency or 0.80)
	end

	local shadowProps = {
		Name = props.Name or "Shadow",
		Image = "rbxassetid://8992230677",
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(99, 99, 99, 99),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ImageColor3 = props.Color or Color3.new(0, 0, 0),
		ImageTransparency = resolveShadowAlpha(),
		Size = props.Size or UDim2.new(1, 28, 1, 28),
		Position = props.Position or UDim2.new(0.5, 0, 0.5, 4),
		AnchorPoint = props.AnchorPoint or Vector2.new(0.5, 0.5),
		ZIndex = props.ZIndex ~= nil and props.ZIndex or 0,
		Visible = props.Visible ~= false,
		ThemeTag = props.Tag,
		Parent = props.Parent,
	}

	local Shadow = Creator.New("ImageLabel", shadowProps)

	if props.NativeUIShadow == true then
		local okProbe, probe = pcall(Instance.new, "UIShadow")
		if okProbe and probe then
			local isUiComp = false
			pcall(function()
				isUiComp = probe:IsA("UIComponent")
			end)
			if isUiComp then
				pcall(function()
					probe.Color = props.Color or Color3.new(0, 0, 0)
					if props.CornerRadius ~= nil then
						probe.Radius = props.CornerRadius
					end
					probe.Parent = Shadow
				end)
			else
				pcall(function()
					probe:Destroy()
				end)
			end
		end
	end

	if props.AutoTheme ~= false and props.Transparency == nil and not (props.Tag and props.Tag.ImageTransparency) then
		local themeConn = Creator:OnThemeChange(function()
			if Shadow and Shadow.Parent then
				Shadow.ImageTransparency = resolveShadowAlpha()
			end
		end)
		if themeConn and themeConn.Disconnect then
			Shadow.Destroying:Once(function()
				pcall(function()
					themeConn:Disconnect()
				end)
			end)
		end
	end

	return Shadow
end

local function normalizeDisplayValueInner(value, fallback, depth)
	local fb = fallback ~= nil and tostring(fallback) or ""
	if type(value) == "string" then
		if string.match(value, "^table:") then
			return fb
		end
		return value
	elseif type(value) == "table" then
		if depth >= 2 then
			return fb
		end
		local keys = { "Title", "Mode", "Name", "Label", "Text", "Value", 1 }
		for _, k in ipairs(keys) do
			local candidate = value[k]
			if candidate ~= nil then
				local res = normalizeDisplayValueInner(candidate, "", depth + 1)
				if res ~= "" then
					return res
				end
			end
		end
		return fb
	elseif value ~= nil then
		local s = tostring(value)
		if string.match(s, "^table:") then
			return fb
		end
		return s
	end
	return fb
end

function Creator.NormalizeDisplayValue(value, fallback)
	return normalizeDisplayValueInner(value, fallback, 0)
end

local New = Creator.New
local Tween = Creator.Tween

function Creator.SetDraggable(can)
	Creator.CanDraggable = can
end

function Creator.Drag(mainFrame, dragFrames, ondrag, boundsCallback)
	local CurInput = WindUI.GenerateGUID()

	local currentDragFrame = nil
	local dragging = false
	local dragStart, startPos
	local activeInput = nil
	local lastClampedPos = nil
	local dragConnections = {}

	local DragModule = {
		CanDraggable = true,
		BoundsCallback = boundsCallback,
	}

	if not dragFrames or typeof(dragFrames) ~= "table" then
		dragFrames = { mainFrame }
	end

	local function track(signal, fn)
		local conn = Creator.AddSignal(signal, fn)
		table.insert(dragConnections, conn)
		return conn
	end

	local function clampPos(proposedPos, delta)
		if typeof(DragModule.BoundsCallback) == "function" then
			local ok, res = pcall(DragModule.BoundsCallback, proposedPos, mainFrame, delta)
			if ok and typeof(res) == "UDim2" then
				return res
			end
		end
		if mainFrame and mainFrame.GetAttribute and mainFrame:GetAttribute("DragClampToParent") == true then
			local parentObj = mainFrame.Parent
			if parentObj and parentObj.AbsoluteSize then
				local parentW = parentObj.AbsoluteSize.X
				local parentH = parentObj.AbsoluteSize.Y
				local selfW = mainFrame.AbsoluteSize.X
				local selfH = mainFrame.AbsoluteSize.Y
				if parentW > 0 and parentH > 0 and selfW > 0 and selfH > 0 then
					local padL = tonumber(mainFrame:GetAttribute("DragClampLeft")) or 0
					local padR = tonumber(mainFrame:GetAttribute("DragClampRight")) or 0
					local padT = tonumber(mainFrame:GetAttribute("DragClampTop")) or 0
					local padB = tonumber(mainFrame:GetAttribute("DragClampBottom")) or 0

					local anchor = mainFrame.AnchorPoint or Vector2.new(0, 0)
					local minX = padL + selfW * anchor.X
					local maxX = math.max(minX, parentW - padR - selfW * (1 - anchor.X))
					local minY = padT + selfH * anchor.Y
					local maxY = math.max(minY, parentH - padB - selfH * (1 - anchor.Y))

					local targetX = proposedPos.X.Scale * parentW + proposedPos.X.Offset
					local targetY = proposedPos.Y.Scale * parentH + proposedPos.Y.Offset

					local clampedX = math.clamp(targetX, minX, maxX)
					local clampedY = math.clamp(targetY, minY, maxY)

					return UDim2.new(
						proposedPos.X.Scale,
						clampedX - proposedPos.X.Scale * parentW,
						proposedPos.Y.Scale,
						clampedY - proposedPos.Y.Scale * parentH
					)
				end
			end
		end
		return proposedPos
	end

	local function update(input)
		if not dragging or not DragModule.CanDraggable then
			return
		end

		local delta = input.Position - dragStart
		local proposed = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
		local finalPos = clampPos(proposed, delta)
		lastClampedPos = finalPos
		Creator.Tween(mainFrame, 0.02, {
			Position = finalPos,
		}):Play()
	end

	for _, dragFrame in pairs(dragFrames) do
		track(dragFrame.InputBegan, function(input)
			if not DragModule.CanDraggable or dragging then
				return
			end

			if
				input.UserInputType == Enum.UserInputType.MouseButton1
				or input.UserInputType == Enum.UserInputType.Touch
			then
				if WindUI and WindUI.CurrentInput and WindUI.CurrentInput ~= CurInput then
					return
				end

				WindUI.CurrentInput = CurInput

				dragging = true
				activeInput = input
				currentDragFrame = dragFrame
				dragStart = input.Position
				startPos = mainFrame.Position

				if ondrag and typeof(ondrag) == "function" then
					ondrag(true, currentDragFrame)
				end
			end
		end)
	end

	track(UserInputService.InputChanged, function(input)
		if not dragging or not activeInput then
			return
		end
		if WindUI and WindUI.CurrentInput and WindUI.CurrentInput ~= CurInput then
			return
		end

		if activeInput.UserInputType == Enum.UserInputType.MouseButton1 then
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				update(input)
			end
		elseif activeInput.UserInputType == Enum.UserInputType.Touch then
			if input == activeInput then
				update(input)
			end
		end
	end)

	track(UserInputService.InputEnded, function(input)
		if not dragging or not activeInput or (WindUI and WindUI.CurrentInput ~= CurInput) then
			return
		end

		if
			input == activeInput
			or (
				activeInput.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseButton1
			)
		then
			if WindUI then
				WindUI.CurrentInput = nil
			end
			dragging = false
			activeInput = nil
			currentDragFrame = nil

			if lastClampedPos and mainFrame then
				mainFrame.Position = lastClampedPos
				lastClampedPos = nil
			end

			if ondrag and typeof(ondrag) == "function" then
				ondrag(false, nil)
			end
		end
	end)

	function DragModule:Set(v)
		DragModule.CanDraggable = v
	end

	function DragModule:SetBoundsCallback(fn)
		DragModule.BoundsCallback = fn
	end

	function DragModule:Destroy()
		if dragging and WindUI and WindUI.CurrentInput == CurInput then
			WindUI.CurrentInput = nil
		end
		dragging = false
		activeInput = nil
		for i = #dragConnections, 1, -1 do
			local conn = table.remove(dragConnections, i)
			if conn then
				pcall(function()
					conn:Disconnect()
				end)
			end
		end
	end

	return DragModule
end

Icons.Init(New, "Icon")

function Creator.SanitizeFilename(url)
	local filename = url:match("([^/]+)$") or url

	filename = filename:gsub("%.[^%.]+$", "")

	filename = filename:gsub("[^%w%-_]", "_")

	if #filename > 50 then
		filename = filename:sub(1, 50)
	end

	return filename
end

function Creator.Image(Img, Name, Corner, Folder, Type, IsThemeTag, Themed, ThemeTagName)
	Folder = (type(Folder) == "string" and Folder ~= "") and Folder or "Temp"
	local rawName = (type(Name) == "string" and Name ~= "") and Name or tostring(Img or "image")
	Name = Creator.SanitizeFilename(rawName)
	if Name == "" then
		Name = Creator.SanitizeFilename(tostring(Img or "image"))
	end
	if Name == "" then
		Name = "asset"
	end

	local ImageFrame = New("Frame", {
		Size = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
	}, {
		New("ImageLabel", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			ScaleType = "Crop",
			ThemeTag = (Icons.Icon2(Img) or Themed) and {
				ImageColor3 = IsThemeTag and (ThemeTagName or "Icon") or nil,
			} or nil,
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, Corner),
			}),
		}),
	})
	if Icons.Icon2(Img) then
		ImageFrame.ImageLabel:Destroy()

		local IconLabel = Icons.Image({
			Icon = Img,
			Size = UDim2.new(1, 0, 1, 0),
			Colors = {
				(IsThemeTag and (ThemeTagName or "Icon") or false),
				"Button",
			},
		}).IconFrame
		IconLabel.Parent = ImageFrame
	elseif typeof(Img) == "string" and string.find(Img, "http") and not string.find(Img, "roblox.com") then
		local baseFolder = "WindUI/" .. Folder
		local assetsFolder = baseFolder .. "/assets"
		local FileName = assetsFolder .. "/." .. tostring(Type or "Asset") .. "-" .. Name .. ".png"

		task.spawn(function()
			local ok, err = pcall(function()
				if not RunService:IsStudio() and writefile then
					if isfolder and makefolder then
						if not isfolder("WindUI") then
							makefolder("WindUI")
						end
						if not isfolder(baseFolder) then
							makefolder(baseFolder)
						end
						if not isfolder(assetsFolder) then
							makefolder(assetsFolder)
						end
					end

					if not (isfile and isfile(FileName)) then
						local body = nil
						if Creator.Request then
							local reqOk, req = pcall(Creator.Request, {
								Url = Img,
								Method = "GET",
								Headers = {
									["User-Agent"] = "Roblox/WinInet",
								},
							})
							if reqOk and type(req) == "table" and type(req.Body) == "string" and req.Body ~= "" then
								body = req.Body
							end
						end
						if (not body or body == "") and game.HttpGet then
							local getOk, res = pcall(function()
								return game:HttpGet(Img)
							end)
							if getOk and type(res) == "string" and res ~= "" then
								body = res
							end
						end
						if not body or body == "" then
							error("Empty HTTP response for image URL")
						end
						writefile(FileName, body)
					end
				end

				if typeof(getcustomasset) ~= "function" then
					error("getcustomasset is unavailable")
				end

				local asset = getcustomasset(FileName)
				if ImageFrame and ImageFrame:FindFirstChild("ImageLabel") then
					ImageFrame.ImageLabel.Image = asset
				end
			end)

			if not ok then
				ImageFrame.Visible = false
			end
		end)
	elseif Img == "" or Img == nil then
		ImageFrame.Visible = false
	else
		ImageFrame.ImageLabel.Image = Img
	end

	return ImageFrame
end

function Creator.Color3ToHSB(color)
	local r, g, b = color.R, color.G, color.B
	local max = math.max(r, g, b)
	local min = math.min(r, g, b)
	local delta = max - min

	local h = 0
	if delta ~= 0 then
		if max == r then
			h = (g - b) / delta % 6
		elseif max == g then
			h = (b - r) / delta + 2
		else
			h = (r - g) / delta + 4
		end
		h = h * 60
	else
		h = 0
	end

	local s = (max == 0) and 0 or (delta / max)
	local v = max

	return {
		h = math.floor(h + 0.5),
		s = s,
		b = v,
	}
end

function Creator.GetPerceivedBrightness(color)
	local r = color.R
	local g = color.G
	local b = color.B
	return 0.299 * r + 0.587 * g + 0.114 * b
end

function Creator.GetTextColorForHSB(color, contrast)
	local hsb = Creator.Color3ToHSB(color)
	local h, s, b = hsb.h, hsb.s, hsb.b
	if Creator.GetPerceivedBrightness(color) > (contrast or 0.5) then
		return Color3.fromHSV(h / 360, 0, 0.05)
	else
		return Color3.fromHSV(h / 360, 0, 0.98)
	end
end

function Creator.GetAverageColor(gradient)
	local r, g, b = 0, 0, 0
	local keypoints = gradient.Color.Keypoints
	for _, k in ipairs(keypoints) do
		-- bruh
		r = r + k.Value.R
		g = g + k.Value.G
		b = b + k.Value.B
	end
	local n = #keypoints
	return Color3.new(r / n, g / n, b / n)
end

function Creator:GenerateUniqueID()
	return HttpService:GenerateGUID(false)
end

function Creator:OnThemeChange(callback)
	if typeof(callback) ~= "function" then
		return
	end

	local id = HttpService:GenerateGUID(false)
	Creator.ThemeChangeCallbacks[id] = callback

	return {
		Disconnect = function()
			Creator.ThemeChangeCallbacks[id] = nil
		end,
	}
end

function Creator:AddColor(base, add, weight)
	weight = math.clamp(weight or 1, 0, 1)
	if typeof(add) == "string" then
		add = Color3.fromHex(add)
	end

	return function(theme)
		local baseColor
		if typeof(base) == "string" and string.sub(base, 1, 1) ~= "#" then
			baseColor = Creator.GetThemeProperty(base, theme)
		elseif typeof(base) == "string" then
			baseColor = Color3.fromHex(base)
		else
			baseColor = base
		end

		if not baseColor or typeof(baseColor) ~= "Color3" then
			return nil
		end

		return Color3.new(
			math.clamp(baseColor.R + add.R * weight, 0, 1),
			math.clamp(baseColor.G + add.G * weight, 0, 1),
			math.clamp(baseColor.B + add.B * weight, 0, 1)
		)
	end
end

function Creator:GetElementPosition(elements, targetIndex, isHStack, isTahoeMode)
	if type(targetIndex) ~= "number" or targetIndex ~= math.floor(targetIndex) then
		return nil, 1
	end

	-- local maxIndex = 0
	-- for k,_ in next, elements do
	--     if type(k) == "number" and k > maxIndex then maxIndex = k end
	-- end

	local maxIndex = #elements
	--print(maxIndex)

	if maxIndex == 0 or targetIndex < 1 or targetIndex > maxIndex then
		return nil, 2
	end

	local target = elements[targetIndex]
	local targetParent = target and target._ParentTable

	local function isForeignParent(el)
		if el == nil then
			return false
		end
		if targetParent ~= nil then
			return el._ParentTable ~= nil and el._ParentTable ~= targetParent
		end
		return el._ParentTable ~= nil
	end

	local function isDelimiter(el)
		if el == nil then
			return true
		end
		local t = el.__type
		if t == "Divider" or t == "Space" or t == "Section" or t == "Group" or t == "HStack" or t == "VStack" then
			return true
		end
		if isTahoeMode then
			local elLinked = el.Linked == true or (el._ParentTable ~= nil and el._ParentTable.Linked == true)
			if not elLinked then
				return true
			end
		end
		return false
	end

	if isDelimiter(target) then
		return nil, 3
	end

	if isHStack then
		return "Squircle"
	end

	local function calculate(pos, size)
		if size == 1 then
			return "Squircle"
		end
		if pos == 1 then
			return "Squircle-TL-TR"
		end
		if pos == size then
			return "Squircle-BL-BR"
		end
		return "Square"
	end

	local groupCount = 0
	local targetPos = nil

	for i = 1, maxIndex do
		local el = elements[i]
		if not isForeignParent(el) then
			if isDelimiter(el) then
				if targetPos ~= nil then
					return calculate(targetPos, groupCount)
				end
				groupCount = 0
			else
				groupCount = groupCount + 1
				if i == targetIndex then
					targetPos = groupCount
				end
			end
		end
	end

	if targetPos ~= nil then
		return calculate(targetPos, groupCount)
	end

	return nil, 4
end

return Creator
