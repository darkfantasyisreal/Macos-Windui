local cloneref = (cloneref or clonereference or function(instance) return instance end)


local RunService = cloneref(game:GetService("RunService"))
local HttpService = cloneref(game:GetService("HttpService"))

local Window 

local ConfigManager
ConfigManager = {
    Folder = nil,
    Path = nil,
    Configs = {},
    Parser = {
        Colorpicker = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Default:ToHex(),
                    transparency = obj.Transparency or nil,
                }
            end,
            Load = function(element, data)
                if element and element.Update then
                    element:Update(Color3.fromHex(data.value), data.transparency or nil)
                end
            end
        },
        Dropdown = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value,
                }
            end,
            Load = function(element, data)
                if element and element.Select then
                    element:Select(data.value)
                end
            end
        },
        Input = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value,
                }
            end,
            Load = function(element, data)
                if element and element.Set then
                    element:Set(data.value)
                end
            end
        },
        Keybind = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value,
                    mode = obj.Mode,
                }
            end,
            Load = function(element, data)
                if element and element.Set then
                    element:Set(data.value)
                end
                if element and data.mode and element.SetMode then
                    element:SetMode(data.mode)
                end
            end
        },
        Slider = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value.Default,
                }
            end,
            Load = function(element, data)
                if element and element.Set then
                    element:Set(tonumber(data.value))
                end
            end
        },
        RangeSlider = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value.Default,
                }
            end,
            Load = function(element, data)
                if element and element.Set and typeof(data.value) == "table" then
                    element:Set(data.value)
                end
            end
        },
        ProgressBar = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value.Default,
                }
            end,
            Load = function(element, data)
                if element and element.Set and data.value ~= nil then
                    element:Set(tonumber(data.value))
                end
            end
        },
        Segmented = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value,
                }
            end,
            Load = function(element, data)
                if element and element.Set then
                    element:Set(data.value)
                end
            end
        },
        Toggle = {
            Save = function(obj)
                return {
                    __type = obj.__type,
                    value = obj.Value,
                }
            end,
            Load = function(element, data)
                if element and element.Set then
                    element:Set(data.value)
                end
            end
        },
    }
}

function ConfigManager:Init(WindowTable)
    if not WindowTable.Folder then
        warn("[ WindUI.ConfigManager ] Window.Folder is not specified.")
        return false
    end
    if RunService:IsStudio() or not writefile then
        warn("[ WindUI.ConfigManager ] The config system doesn't work in the studio.")
        return false
    end
    
    Window = WindowTable
    ConfigManager.Folder = Window.Folder
    ConfigManager.Path = "WindUI/" .. tostring(ConfigManager.Folder) .. "/config/"
    
    if not isfolder(ConfigManager.Path) then
        makefolder(ConfigManager.Path)
    end
    
    local files = ConfigManager:AllConfigs()
    
    for _, f in next, files do
        local fullPath = ConfigManager.Path .. f .. ".json"
        if isfile and readfile and isfile(fullPath) then
            local ok, decoded = pcall(function()
                return HttpService:JSONDecode(readfile(fullPath))
            end)
            ConfigManager:CreateConfig(f, ok and decoded and decoded.__autoload or false, {
                SkipSetCurrent = true,
                SkipAutoLoad = true,
            })
        end
    end
    
    return ConfigManager
end

function ConfigManager:SetPath(customPath)
    if not customPath then
        warn("[ WindUI.ConfigManager ] Custom path is not specified.")
        return false
    end
    
    ConfigManager.Path = customPath
    if not customPath:match("/$") then
        ConfigManager.Path = customPath .. "/"
    end
    
    if not isfolder(ConfigManager.Path) then
        makefolder(ConfigManager.Path)
    end
    
    return true
end

function ConfigManager:CreateConfig(configFilename, autoload, options)
    options = typeof(options) == "table" and options or {}
    local ConfigModule = {
        Path = ConfigManager.Path .. configFilename .. ".json",
        Elements = {},
        CustomData = {},
        AutoLoad = autoload or false,
        AutoSave = false,
        AutoSaveDelay = 0.6,
        Version = 1.2,
    }
    
    if not configFilename or configFilename == "" then
        return false, "No config file is selected"
    end

    local autoSaveToken = 0
    
    function ConfigModule:SetAsCurrent()
        Window:SetCurrentConfig(ConfigModule)
    end
    
    function ConfigModule:Register(Name, Element)
        ConfigModule.Elements[Name] = Element
    end
    
    function ConfigModule:Set(key, value)
        ConfigModule.CustomData[key] = value
        if ConfigModule.AutoSave then
            ConfigModule:ScheduleAutoSave()
        end
    end
    
    function ConfigModule:Get(key)
        return ConfigModule.CustomData[key]
    end
    
    function ConfigModule:SetAutoLoad(Value)
        ConfigModule.AutoLoad = Value
    end

    function ConfigModule:SetAutoSave(enabled, delaySeconds)
        ConfigModule.AutoSave = enabled and true or false
        if tonumber(delaySeconds) then
            ConfigModule.AutoSaveDelay = math.max(0.1, tonumber(delaySeconds))
        end
    end

    function ConfigModule:ScheduleAutoSave()
        if not ConfigModule.AutoSave then
            return
        end
        autoSaveToken = autoSaveToken + 1
        local token = autoSaveToken
        task.delay(ConfigModule.AutoSaveDelay or 0.6, function()
            if autoSaveToken == token and ConfigModule.AutoSave and not (Window and Window.Destroyed) then
                pcall(function()
                    ConfigModule:Save()
                end)
            end
        end)
    end

    local function buildSavePayload()
        if Window.PendingFlags then
            for flag, element in next, Window.PendingFlags do
                ConfigModule:Register(flag, element)
            end
        end

        local saveData = {
            __version = ConfigModule.Version,
            __elements = {},
            __autoload = ConfigModule.AutoLoad,
            __custom = ConfigModule.CustomData
        }

        for name, element in next, ConfigModule.Elements do
            if ConfigManager.Parser[element.__type] then
                saveData.__elements[tostring(name)] = ConfigManager.Parser[element.__type].Save(element)
            end
        end

        return saveData
    end

    local function applyLoadedData(loadData)
        if not loadData.__version then
            loadData = {
                __version = ConfigModule.Version,
                __elements = loadData,
                __custom = {}
            }
        end

        if Window.PendingFlags then
            for flag, element in next, Window.PendingFlags do
                ConfigModule:Register(flag, element)
            end
        end

        Window.PendingConfigData = Window.PendingConfigData or {}
        for name, data in next, (loadData.__elements or {}) do
            if typeof(data) == "table" and ConfigManager.Parser[data.__type] then
                if ConfigModule.Elements[name] then
                    task.spawn(function()
                        pcall(function()
                            ConfigManager.Parser[data.__type].Load(ConfigModule.Elements[name], data)
                        end)
                    end)
                else
                    Window.PendingConfigData[name] = data
                end
            end
        end

        ConfigModule.CustomData = loadData.__custom or {}
        return ConfigModule.CustomData
    end

    function ConfigModule:Export()
        return HttpService:JSONEncode(buildSavePayload())
    end

    function ConfigModule:Import(jsonOrTable, applyNow)
        local data = jsonOrTable
        if type(jsonOrTable) == "string" then
            local ok, decoded = pcall(function()
                return HttpService:JSONDecode(jsonOrTable)
            end)
            if not ok or typeof(decoded) ~= "table" then
                return false, "Invalid JSON config payload"
            end
            data = decoded
        elseif typeof(jsonOrTable) ~= "table" then
            return false, "Config payload must be JSON string or table"
        end

        if writefile then
            writefile(ConfigModule.Path, HttpService:JSONEncode(data))
        end
        if applyNow ~= false then
            applyLoadedData(data)
        end
        return true
    end
    
    function ConfigModule:Save()
        local saveData = buildSavePayload()
        local jsonData = HttpService:JSONEncode(saveData)
        if writefile then 
            writefile(ConfigModule.Path, jsonData)
        end
        
        return saveData
    end
    
    function ConfigModule:Load()
        if isfile and not isfile(ConfigModule.Path) then 
            return false, "Config file does not exist" 
        end
        
        local success, loadData = pcall(function()
            local readfn = readfile or function() 
                warn("[ WindUI.ConfigManager ] The config system doesn't work in the studio.") 
                return nil 
            end
            return HttpService:JSONDecode(readfn(ConfigModule.Path))
        end)
        
        if not success or typeof(loadData) ~= "table" then
            return false, "Failed to parse config file"
        end
        
        return applyLoadedData(loadData)
    end
    
    function ConfigModule:Delete()
        if not delfile then
            return false, "delfile function is not available"
        end
        
        if not isfile(ConfigModule.Path) then
            return false, "Config file does not exist"
        end
        
        local success, err = pcall(function()
            delfile(ConfigModule.Path)
        end)
        
        if not success then
            return false, "Failed to delete config file: " .. tostring(err)
        end
        
        ConfigManager.Configs[configFilename] = nil
        
        if Window.CurrentConfig == ConfigModule then
            Window.CurrentConfig = nil
        end
        
        return true, "Config deleted successfully"
    end
    
    function ConfigModule:GetData()
        return {
            elements = ConfigModule.Elements,
            custom = ConfigModule.CustomData,
            autoload = ConfigModule.AutoLoad
        }
    end
    
    if not options.SkipAutoLoad and isfile(ConfigModule.Path) then
        local success, configData = pcall(function()
            return HttpService:JSONDecode(readfile(ConfigModule.Path))
        end)
        
        if success and configData and configData.__autoload then
            ConfigModule.AutoLoad = true
            
            task.spawn(function()
                task.wait(0.5)
                local ok, result = pcall(function()
                    return ConfigModule:Load()
                end)
                if ok then
                    if Window.Debug then print("[ WindUI.ConfigManager ] AutoLoaded config: " .. configFilename) end
                else
                    warn("[ WindUI.ConfigManager ] Failed to AutoLoad config: " .. configFilename .. " - " .. tostring(result))
                end
            end)
        end
    end
    
    if not options.SkipSetCurrent then
        ConfigModule:SetAsCurrent()
    end
    ConfigManager.Configs[configFilename] = ConfigModule
    return ConfigModule
end

function ConfigManager:Config(configFilename, autoload)
    return ConfigManager:CreateConfig(configFilename, autoload)
end

function ConfigManager:GetAutoLoadConfigs()
    local autoloadConfigs = {}
    
    for configName, configModule in pairs(ConfigManager.Configs) do
        if configModule.AutoLoad then
            table.insert(autoloadConfigs, configName)
        end
    end
    
    return autoloadConfigs
end

function ConfigManager:DeleteConfig(configName)
    if not delfile then
        return false, "delfile function is not available"
    end
    
    local configPath = ConfigManager.Path .. configName .. ".json"
    
    if not isfile(configPath) then
        return false, "Config file does not exist"
    end
    
    local success, err = pcall(function()
        delfile(configPath)
    end)
    
    if not success then
        return false, "Failed to delete config file: " .. tostring(err)
    end
    
    ConfigManager.Configs[configName] = nil
    
    if Window.CurrentConfig and Window.CurrentConfig.Path == configPath then
        Window.CurrentConfig = nil
    end
    
    return true, "Config deleted successfully"
end

function ConfigManager:AllConfigs()
    if not listfiles then return {} end
    
    local files = {}
    if not isfolder(ConfigManager.Path) then
        makefolder(ConfigManager.Path)
        return files
    end
    
    for _, file in next, listfiles(ConfigManager.Path) do
        local name = file:match("([^\\/]+)%.json$")
        if name then
            table.insert(files, name)
        end
    end
    
    return files
end

function ConfigManager:GetConfig(configName)
    return ConfigManager.Configs[configName]
end

return ConfigManager