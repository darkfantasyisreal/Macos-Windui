local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local CreateToggle = require("../components/ui/Toggle").New
local CreateCheckbox = require("../components/ui/Checkbox").New

local Element = {}

function Element:New(Config)
	local Toggle = {
		__type = "Toggle",
		Title = Config.Title or "Toggle",
		Desc = Config.Desc or nil,
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Value = Config.Value,
		Icon = Config.Icon or nil,
		IconSize = Config.IconSize or 23, -- from 26 to 0
		Type = Config.Type or "Toggle",
		Callback = Config.Callback or function() end,
		UIElements = {},
	}
	Toggle.ToggleFrame = require("../components/window/Element")({
		Title = Toggle.Title,
		Desc = Toggle.Desc,
		-- Image = Config.Image,
		-- ImageSize = Config.ImageSize,
		-- Thumbnail = Config.Thumbnail,
		-- ThumbnailSize = Config.ThumbnailSize,
		Window = Config.Window,
		Parent = Config.Parent,
		TextOffset = 56,
		Hover = false,
		Tab = Config.Tab,
		Index = Config.Index,
		ElementTable = Toggle,
		ParentConfig = Config,
		Tags = Config.Tags,
	})

	local CanCallback = true

	if Toggle.Value == nil then
		Toggle.Value = false
	end

	function Toggle:Lock()
		Toggle.Locked = true
		CanCallback = false
		return Toggle.ToggleFrame:Lock(Toggle.LockedTitle)
	end
	function Toggle:Unlock()
		Toggle.Locked = false
		CanCallback = true
		return Toggle.ToggleFrame:Unlock()
	end

	if Toggle.Locked then
		Toggle:Lock()
	end

	local Toggled = Toggle.Value

	local controlParent = Toggle.ToggleFrame.UIElements.Content or Toggle.ToggleFrame.UIElements.Main
	local ToggleFrame, ToggleFunc
	if Toggle.Type == "Toggle" then
		ToggleFrame, ToggleFunc = CreateToggle(
			Toggled,
			Toggle.Icon,
			Toggle.IconSize,
			controlParent,
			Toggle.Callback,
			Config.Window.NewElements,
			Config
		)
	elseif Toggle.Type == "Checkbox" then
		ToggleFrame, ToggleFunc = CreateCheckbox(
			Toggled,
			Toggle.Icon,
			Toggle.IconSize,
			controlParent,
			Toggle.Callback,
			Config
		)
	else
		error("Unknown Toggle Type: " .. tostring(Toggle.Type))
	end

	ToggleFrame.AnchorPoint = Vector2.new(1, 0.5)
	ToggleFrame.Position = UDim2.new(1, 0, 0.5, 0)

	function Toggle:Set(v, isCallback, isAnim)
		if CanCallback then
			ToggleFunc:Set(v, isCallback, isAnim or false)
			Toggled = v
			Toggle.Value = v
			if Toggle._floatingBtn and Toggle._floatingBtn.SetState then
				Toggle._floatingBtn:SetState(v)
			end
			if Toggle._boundKeybind and Toggle._boundKeybind.Active ~= v then
				Toggle._boundKeybind.Active = v and true or false
				if Config.Window and Config.Window.UpdateKeybindMenu then
					Config.Window:UpdateKeybindMenu()
				end
			end
			if Config.Window and Config.Window.MarkConfigDirty then
				Config.Window:MarkConfigDirty(Toggle)
			end
		end
	end

	function Toggle:BindKey(keyConfig, modeArg)
		local KeybindMod = require("./Keybind")
		local UserInputService = (cloneref or clonereference or function(i) return i end)(game:GetService("UserInputService"))
		if Toggle._boundKeybind and Toggle._boundKeybind.Destroy then
			Toggle._boundKeybind:Destroy()
		end

		local opts = type(keyConfig) == "table" and keyConfig or { Value = keyConfig, Mode = modeArg }
		local initialKey = opts.Value ~= nil and KeybindMod.NormalizeKeyCode(opts.Value) or "None"
		local initialMode = KeybindMod.NormalizeMode(opts.Mode)

		local kb = {
			__type = "Keybind",
			Title = opts.Title or Toggle.Title,
			Value = initialKey,
			DefaultValue = initialKey,
			Mode = initialMode,
			DefaultMode = initialMode,
			Active = initialMode == "Always" or Toggle.Value == true,
			CanChange = opts.CanChange ~= false,
			AllowNone = opts.AllowNone ~= false,
			AllowModeChange = opts.AllowModeChange ~= false,
			ShowInMenu = opts.ShowInMenu ~= false,
			Locked = false,
			Picking = false,
		}

		local pickBeganConn, pickEndedConn
		local function notifyMenu()
			if Config.Window and Config.Window.UpdateKeybindMenu then
				Config.Window:UpdateKeybindMenu()
			end
		end

		local function stopPick(nextKey)
			kb.Picking = false
			if pickBeganConn then
				pickBeganConn:Disconnect()
				pickBeganConn = nil
			end
			if pickEndedConn then
				pickEndedConn:Disconnect()
				pickEndedConn = nil
			end
			if nextKey ~= nil then
				kb:Set(nextKey)
			else
				notifyMenu()
			end
		end

		function kb:GetState()
			return kb.Mode == "Always" or kb.Active == true
		end
		function kb:SetState(active, fireCallback)
			local nextState = (kb.Mode == "Always") and true or (active and true or false)
			kb.Active = nextState
			Toggle:Set(nextState, fireCallback ~= false, false)
			notifyMenu()
			return nextState
		end
		function kb:Set(v, m)
			kb.Value = (v == nil or v == "None") and "None" or KeybindMod.NormalizeKeyCode(v)
			if m ~= nil then
				kb.Mode = KeybindMod.NormalizeMode(m)
			end
			notifyMenu()
		end
		function kb:SetMode(m)
			kb.Mode = KeybindMod.NormalizeMode(m)
			if kb.Mode == "Always" then
				kb:SetState(true, true)
			end
			notifyMenu()
			return kb.Mode
		end
		function kb:CycleMode()
			local idx = table.find(KeybindMod.MODE_ORDER, kb.Mode) or 1
			return kb:SetMode(KeybindMod.MODE_ORDER[(idx % #KeybindMod.MODE_ORDER) + 1])
		end
		function kb:Clear()
			kb:Set("None")
		end
		function kb:Reset()
			kb:Set(kb.DefaultValue, kb.DefaultMode)
		end
		function kb:StartPicking()
			if kb.Picking then
				stopPick(kb.AllowNone and "None" or nil)
				return
			end
			kb.Picking = true
			notifyMenu()
			local pendingKey = nil
			task.defer(function()
				if not kb.Picking then
					return
				end
				pickBeganConn = UserInputService.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.Touch then
						return
					end
					if input.KeyCode == Enum.KeyCode.Escape then
						stopPick(kb.AllowNone and "None" or nil)
						return
					end
					local name = KeybindMod.GetInputKeyName(input)
					if not name then
						return
					end
					pendingKey = name
					if pickEndedConn then
						pickEndedConn:Disconnect()
					end
					pickEndedConn = UserInputService.InputEnded:Connect(function(endInput)
						if pendingKey and KeybindMod.GetInputKeyName(endInput) == pendingKey then
							stopPick(pendingKey)
						end
					end)
				end)
			end)
		end

		local beganConn = Creator.AddSignal(UserInputService.InputBegan, function(input, gpe)
			if gpe or UserInputService:GetFocusedTextBox() or Toggle.Locked or kb.Picking or kb.Value == "None" then
				return
			end
			if KeybindMod.GetInputKeyName(input) == kb.Value then
				if kb.Mode == "Always" or kb.Mode == "Hold" then
					kb:SetState(true, true)
				else
					kb:SetState(not Toggle.Value, true)
				end
			end
		end)
		local endedConn = Creator.AddSignal(UserInputService.InputEnded, function(input)
			if Toggle.Locked or kb.Picking or kb.Value == "None" or kb.Mode ~= "Hold" then
				return
			end
			if KeybindMod.GetInputKeyName(input) == kb.Value and Toggle.Value then
				kb:SetState(false, true)
			end
		end)

		function kb:Destroy()
			stopPick(nil)
			if beganConn then
				beganConn:Disconnect()
				beganConn = nil
			end
			if endedConn then
				endedConn:Disconnect()
				endedConn = nil
			end
			if Config.Window and Config.Window.Keybinds then
				for i = #Config.Window.Keybinds, 1, -1 do
					if Config.Window.Keybinds[i] == kb then
						table.remove(Config.Window.Keybinds, i)
					end
				end
				notifyMenu()
			end
			if Toggle._boundKeybind == kb then
				Toggle._boundKeybind = nil
			end
		end

		if Config.Window then
			Config.Window.Keybinds = Config.Window.Keybinds or {}
			table.insert(Config.Window.Keybinds, kb)
		end
		Creator.AddSignal(Toggle.ToggleFrame.UIElements.Main.Destroying, function()
			kb:Destroy()
		end)

		Toggle._boundKeybind = kb
		notifyMenu()
		return kb
	end

	function Toggle:PinButton(pinConfig)
		pinConfig = pinConfig or {}
		if Toggle._floatingBtn then
			Toggle._floatingBtn:Destroy()
		end
		pinConfig.Title = pinConfig.Title or Toggle.Title
		pinConfig.InitialState = Toggle.Value
		pinConfig.Callback = function(state)
			Toggle:Set(state, true, false)
		end
		Toggle._floatingBtn = Config.WindUI:CreateFloatingButton(pinConfig)
		return Toggle._floatingBtn
	end

	Toggle:Set(Toggled, false, true)
	if Config.Keybind then
		Toggle:BindKey(Config.Keybind, Config.KeybindMode)
	end

	local CurInput = Config.WindUI.GenerateGUID()

	if Toggle.Type == "Toggle" and ToggleFunc.Animate then
		Creator.AddSignal(ToggleFrame.ToggleFrame.Hitbox.InputBegan, function(Input)
			if
				CanCallback
				and not Toggle.Locked
				and not Config.Window.IsToggleDragging
				and (
					Input.UserInputType == Enum.UserInputType.MouseButton1
					or Input.UserInputType == Enum.UserInputType.Touch
				)
			then
				if Config.WindUI.CurrentInput and Config.WindUI.CurrentInput ~= CurInput then
					return
				end

				Config.WindUI.CurrentInput = CurInput
				ToggleFunc:Animate(Input, Toggle)
			end
		end)
	elseif Toggle.Type == "Toggle" then
		Creator.AddSignal(ToggleFrame.ToggleFrame.Hitbox.MouseButton1Click, function()
			Toggle:Set(not Toggle.Value, true, false)
		end)
	elseif Toggle.Type == "Checkbox" then
		Creator.AddSignal(ToggleFrame.MouseButton1Click, function()
			Toggle:Set(not Toggle.Value, true, false)
		end)
	end

	return Toggle.__type, Toggle
end

return Element
