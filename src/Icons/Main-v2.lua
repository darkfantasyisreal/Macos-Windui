-- This is a new version

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local RunService = cloneref(game:GetService("RunService"))
local HttpService = cloneref(game:GetService("HttpService"))
local ReplicatedStorage = cloneref(game:GetService("ReplicatedStorage"))

local function IsExploit()
	return request and true or false
end

local function Get(url)
	if IsExploit() then
		return game:HttpGet(url)
	else
		local Success, Result = pcall(function()
			return HttpService:GetAsync(url)
		end)
		if Success then
			return Result
		else
			return ReplicatedStorage:WaitForChild("Request", 9999):InvokeServer({ Url = url })
		end
	end
end

local function Loadstring(src)
	if not IsExploit() and ReplicatedStorage:WaitForChild("Loadstring", 9999) then
		return function()
			return ReplicatedStorage:WaitForChild("Loadstring", 9999):InvokeServer(src)
		end
	else
		return loadstring(src)
	end
end

local PackedIcons = require("./PackedIcons")

local function getSharedIconCache()
	local env = nil
	if typeof(getgenv) == "function" then
		local ok, g = pcall(getgenv)
		if ok and typeof(g) == "table" then
			env = g
		end
	end
	env = env or (typeof(shared) == "table" and shared) or (typeof(_G) == "table" and _G)
	if env then
		if typeof(env.__WindUI_IconPackCache_v2) ~= "table" then
			env.__WindUI_IconPackCache_v2 = { Packs = {}, FlatHits = {}, SheetHits = {} }
		end
		return env.__WindUI_IconPackCache_v2
	end
	return { Packs = {}, FlatHits = {}, SheetHits = {} }
end

local SharedCache = getSharedIconCache()
local MISS_SENTINEL = false
local DEFAULT_ICON_META = {
	ImageRectSize = Vector2.new(0, 0),
	ImageRectPosition = Vector2.new(0, 0),
}

local function lookupFlatPacked(packName, iconName)
	local blob = PackedIcons.Flat and PackedIcons.Flat[packName]
	if not blob or type(iconName) ~= "string" or iconName == "" then
		return nil
	end
	local packHits = SharedCache.FlatHits[packName]
	if not packHits then
		packHits = {}
		SharedCache.FlatHits[packName] = packHits
	end
	local hit = packHits[iconName]
	if hit ~= nil then
		return hit ~= MISS_SENTINEL and hit or nil
	end

	local _, eqEnd = string.find(blob, ";" .. iconName .. "=", 1, true)
	if not eqEnd then
		packHits[iconName] = MISS_SENTINEL
		return nil
	end
	local sepPos = string.find(blob, ";", eqEnd + 1, true)
	local rawB36 = string.sub(blob, eqEnd + 1, (sepPos or (#blob + 1)) - 1)
	local numId = tonumber(rawB36, 36)
	if not numId then
		packHits[iconName] = MISS_SENTINEL
		return nil
	end
	local assetStr = "rbxassetid://" .. string.format("%.0f", numId)
	packHits[iconName] = assetStr
	return assetStr
end

local function lookupSheetPacked(packName, iconName)
	local sheetPack = PackedIcons.Sheets and PackedIcons.Sheets[packName]
	if not sheetPack or type(iconName) ~= "string" or iconName == "" then
		return nil
	end
	local packHits = SharedCache.SheetHits[packName]
	if not packHits then
		packHits = {}
		SharedCache.SheetHits[packName] = packHits
	end
	local hit = packHits[iconName]
	if hit ~= nil then
		return hit ~= MISS_SENTINEL and hit or nil
	end

	local blob = sheetPack.Data
	local _, eqEnd = string.find(blob, ";" .. iconName .. "=", 1, true)
	if not eqEnd then
		packHits[iconName] = MISS_SENTINEL
		return nil
	end
	local sepPos = string.find(blob, ";", eqEnd + 1, true)
	local raw = string.sub(blob, eqEnd + 1, (sepPos or (#blob + 1)) - 1)

	local parts = nil
	local pipeIdx = string.find(raw, "|", 1, true)
	local mainPart = raw
	if pipeIdx then
		mainPart = string.sub(raw, 1, pipeIdx - 1)
		local partsStr = string.sub(raw, pipeIdx + 1)
		if partsStr ~= "" then
			parts = string.split(partsStr, ",")
		end
	end

	local imgStr, xStr, yStr, wStr, hStr = string.match(mainPart, "^([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)$")
	if not imgStr then
		packHits[iconName] = MISS_SENTINEL
		return nil
	end

	local entry = {
		Image = tonumber(imgStr) or imgStr,
		ImageRectPosition = Vector2.new(tonumber(xStr) or 0, tonumber(yStr) or 0),
		ImageRectSize = Vector2.new(tonumber(wStr) or 0, tonumber(hStr) or 0),
		Parts = parts,
	}
	packHits[iconName] = entry
	return entry
end

local function getOrCreatePackProxy(packName)
	local existing = SharedCache.Packs[packName]
	if existing ~= nil then
		return existing
	end

	if PackedIcons.Flat and PackedIcons.Flat[packName] then
		local proxy = setmetatable({}, {
			__index = function(_, key)
				return lookupFlatPacked(packName, key)
			end,
		})
		SharedCache.Packs[packName] = proxy
		return proxy
	end

	local sheetPack = PackedIcons.Sheets and PackedIcons.Sheets[packName]
	if sheetPack then
		local iconsProxy = setmetatable({}, {
			__index = function(_, key)
				return lookupSheetPacked(packName, key)
			end,
		})
		local proxy = {
			Spritesheets = sheetPack.Spritesheets,
			Icons = iconsProxy,
		}
		SharedCache.Packs[packName] = proxy
		return proxy
	end

	return nil
end

local IconsProxy = setmetatable({}, {
	__index = function(_, key)
		return getOrCreatePackProxy(key)
	end,
	__newindex = function(_, key, value)
		SharedCache.Packs[key] = value
	end,
})

local IconModule = {
	IconsType = "lucide",

	New = nil,
	IconThemeTag = nil,

	Icons = IconsProxy,
}

local function parseIconString(iconString)
	if type(iconString) == "string" then
		local splitIndex = string.find(iconString, ":", 1, true)
		if splitIndex then
			local iconType = string.sub(iconString, 1, splitIndex - 1)
			local iconName = string.sub(iconString, splitIndex + 1)
			return iconType, iconName
		end
	end
	return nil, iconString
end

function IconModule.AddIcons(packName, iconsData)
	if type(packName) ~= "string" or type(iconsData) ~= "table" then
		error("AddIcons: packName must be string, iconsData must be table")
		return
	end

	local pack = IconModule.Icons[packName]
	if not pack or not pack.Icons or not pack.Spritesheets then
		pack = {
			Icons = {},
			Spritesheets = {},
		}
		IconModule.Icons[packName] = pack
	end

	for iconName, iconValue in pairs(iconsData) do
		if type(iconValue) == "number" or (type(iconValue) == "string" and iconValue:match("^rbxassetid://")) then
			local imageId = iconValue
			if type(iconValue) == "number" then
				imageId = "rbxassetid://" .. tostring(iconValue)
			end

			pack.Icons[iconName] = {
				Image = imageId,
				ImageRectSize = Vector2.new(0, 0),
				ImageRectPosition = Vector2.new(0, 0),
				Parts = nil,
			}
			pack.Spritesheets[imageId] = imageId
		elseif type(iconValue) == "table" then
			if iconValue.Image and iconValue.ImageRectSize and iconValue.ImageRectPosition then
				local imageId = iconValue.Image
				if type(imageId) == "number" then
					imageId = "rbxassetid://" .. tostring(imageId)
				end

				pack.Icons[iconName] = {
					Image = imageId,
					ImageRectSize = iconValue.ImageRectSize,
					ImageRectPosition = iconValue.ImageRectPosition,
					Parts = iconValue.Parts,
				}

				if not pack.Spritesheets[imageId] then
					pack.Spritesheets[imageId] = imageId
				end
			else
				warn("AddIcons: Invalid spritesheet data format for icon '" .. iconName .. "'")
			end
		else
			warn("AddIcons: Unsupported data type for icon '" .. iconName .. "': " .. type(iconValue))
		end
	end
end

function IconModule.SetIconsType(iconType)
	IconModule.IconsType = iconType
end

function IconModule.Init(New, IconThemeTag)
	IconModule.New = New
	IconModule.IconThemeTag = IconThemeTag

	return IconModule
end

function IconModule.Icon(Icon, Type, DefaultFormat)
	DefaultFormat = DefaultFormat ~= false
	local iconType, iconName = parseIconString(Icon)

	local targetType = iconType or Type or IconModule.IconsType
	local targetName = iconName

	local iconSet = IconModule.Icons[targetType]
	if not iconSet then
		return nil
	end

	if iconSet.Icons then
		local entry = iconSet.Icons[targetName]
		if entry then
			return {
				iconSet.Spritesheets[tostring(entry.Image)],
				entry,
			}
		end
	end

	local flatVal = iconSet[targetName]
	if type(flatVal) == "string" and string.find(flatVal, "rbxassetid://", 1, true) then
		return DefaultFormat and { flatVal, DEFAULT_ICON_META } or flatVal
	end
	return nil
end

function IconModule.GetIcon(Icon, Type)
	return IconModule.Icon(Icon, Type, false)
end

function IconModule.Icon2(Icon, Type, DefaultFormat)
	return IconModule.Icon(Icon, Type, true)
end

function IconModule.Image(IconConfig)
	local Icon = {
		Icon = IconConfig.Icon or nil,
		Type = IconConfig.Type,
		Colors = IconConfig.Colors or { (IconModule.IconThemeTag or Color3.new(1, 1, 1)), Color3.new(1, 1, 1) },
		Size = IconConfig.Size or UDim2.new(0, 24, 0, 24),

		IconFrame = nil,
	}

	local Colors = {}

	for _, color in next, Icon.Colors do
		Colors[_] = {
			ThemeTag = typeof(color) == "string" and color,
			Color = typeof(color) == "Color3" and color,
		}
	end

	local IconLabel = IconModule.Icon2(Icon.Icon, Icon.Type)
	local isrbxassetid = typeof(IconLabel) == "string" and string.find(IconLabel, "rbxassetid://")

	if IconModule.New then
		local New = IconModule.New

		local IconFrame = New("ImageLabel", {
			Size = Icon.Size,
			BackgroundTransparency = 1,
			ImageColor3 = Colors[1].Color or nil,
			ThemeTag = Colors[1].ThemeTag and {
				ImageColor3 = Colors[1].ThemeTag,
			},
			Image = isrbxassetid and IconLabel or IconLabel[1],
			ImageRectSize = isrbxassetid and nil or IconLabel[2].ImageRectSize,
			ImageRectOffset = isrbxassetid and nil or IconLabel[2].ImageRectPosition,
		})

		if not isrbxassetid and IconLabel[2].Parts then
			for _, part in next, IconLabel[2].Parts do
				local IconPartLabel = IconModule.Icon(part, Icon.Type)

				local IconPart = New("ImageLabel", {
					Size = UDim2.new(1, 0, 1, 0),
					BackgroundTransparency = 1,
					ImageColor3 = Colors[1 + _].Color or nil,
					ThemeTag = Colors[1 + _].ThemeTag and {
						ImageColor3 = Colors[1 + _].ThemeTag,
					},
					Image = IconPartLabel[1],
					ImageRectSize = IconPartLabel[2].ImageRectSize,
					ImageRectOffset = IconPartLabel[2].ImageRectPosition,
					Parent = IconFrame,
				})
			end
		end

		Icon.IconFrame = IconFrame
	else
		local IconFrame = Instance.new("ImageLabel")
		IconFrame.Size = Icon.Size
		IconFrame.BackgroundTransparency = 1
		IconFrame.ImageColor3 = Colors[1].Color
		IconFrame.Image = isrbxassetid and IconLabel or IconLabel[1]
		IconFrame.ImageRectSize = isrbxassetid and nil or IconLabel[2].ImageRectSize
		IconFrame.ImageRectOffset = isrbxassetid and nil or IconLabel[2].ImageRectPosition

		if not isrbxassetid and IconLabel[2].Parts then
			for _, part in next, IconLabel[2].Parts do
				local IconPartLabel = IconModule.Icon(part, Icon.Type)

				local IconPart = Instance.New("ImageLabel")
				IconPart.Size = UDim2.new(1, 0, 1, 0)
				IconPart.BackgroundTransparency = 1
				IconPart.ImageColor3 = Colors[1 + _].Color
				IconPart.Image = IconPartLabel[1]
				IconPart.ImageRectSize = IconPartLabel[2].ImageRectSize
				IconPart.ImageRectOffset = IconPartLabel[2].ImageRectPosition
				IconPart.Parent = IconFrame
			end
		end

		Icon.IconFrame = IconFrame
	end

	return Icon
end

return IconModule
