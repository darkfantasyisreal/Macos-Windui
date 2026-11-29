local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local Element = {}

function Element:New(Config)
	local isDefaultChevron = (Config.Icon == nil)
	local defaultMacChevron = Creator.Icon("sfsymbols:chevronRight") and "sfsymbols:chevronRight" or "chevron-right"

	local Button = {
		__type = "Button",
		Title = Config.Title or "Button",
		Desc = Config.Desc or nil,
		Icon = isDefaultChevron and defaultMacChevron or Config.Icon,
		IconThemed = Config.IconThemed or false,
		IconColor = Config.IconColor or nil,
		Color = Config.Color,
		Justify = Config.Justify or "Between",
		IconAlign = Config.IconAlign or "Right",
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Confirm = Config.Confirm or false,
		ConfirmTitle = Config.ConfirmTitle or "Confirm?",
		ConfirmDuration = Config.ConfirmDuration or 3,
		Callback = Config.Callback or function() end,
		UIElements = {},
	}

	local CanCallback = true
	local Confirming = false
	local ConfirmToken = 0

	Button.ButtonFrame = require("../components/window/Element")({
		Title = Button.Title,
		Desc = Button.Desc,
		Parent = Config.Parent,
		Window = Config.Window,
		Color = Button.Color,
		Justify = Button.Justify,
		TextOffset = 20,
		Hover = true,
		Scalable = true,
		Tab = Config.Tab,
		Index = Config.Index,
		ElementTable = Button,
		ParentConfig = Config,
		Size = Config.Size,
		Tags = Config.Tags,
	})

	Button.UIElements.ButtonIcon = Creator.Image(
		Button.Icon,
		Button.Icon,
		0,
		Config.Window.Folder,
		"Button",
		not (Button.Color or Button.IconColor) and true or nil,
		Button.IconThemed,
		"Icon"
	)

	local iconPx = isDefaultChevron and 12 or 14
	if Button.IconColor then
		Button.UIElements.ButtonIcon.ImageLabel.ImageColor3 = Button.IconColor
	elseif isDefaultChevron then
		Button.UIElements.ButtonIcon.ImageLabel.ImageTransparency = 0.44
	end

	Button.UIElements.ButtonIcon.Size = UDim2.fromOffset(iconPx, iconPx)
	Button.UIElements.ButtonIcon.Parent = Button.Justify == "Between"
			and (Button.ButtonFrame.UIElements.Content or Button.ButtonFrame.UIElements.Main)
		or Button.ButtonFrame.UIElements.Container.TitleFrame
	Button.UIElements.ButtonIcon.LayoutOrder = Button.IconAlign == "Left" and -99999 or 99999
	Button.UIElements.ButtonIcon.AnchorPoint = Vector2.new(1, 0.5)
	Button.UIElements.ButtonIcon.Position = UDim2.new(1, 0, 0.5, 0)

	Button.ButtonFrame:Colorize(Button.UIElements.ButtonIcon.ImageLabel, "ImageColor3")

	if isDefaultChevron and Button.Justify == "Between" then
		Creator.AddSignal(Button.ButtonFrame.UIElements.Main.MouseEnter, function()
			if CanCallback then
				Tween(Button.UIElements.ButtonIcon, 0.14, { Position = UDim2.new(1, 2, 0.5, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				Tween(Button.UIElements.ButtonIcon.ImageLabel, 0.14, { ImageTransparency = 0.15 }):Play()
			end
		end)
		Creator.AddSignal(Button.ButtonFrame.UIElements.Main.MouseLeave, function()
			Tween(Button.UIElements.ButtonIcon, 0.14, { Position = UDim2.new(1, 0, 0.5, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(Button.UIElements.ButtonIcon.ImageLabel, 0.14, { ImageTransparency = 0.42 }):Play()
		end)
	end

	function Button:Lock()
		Button.Locked = true
		CanCallback = false
		Confirming = false
		Button.ButtonFrame:SetTitle(Button.Title)
		return Button.ButtonFrame:Lock(Button.LockedTitle)
	end
	function Button:Unlock()
		Button.Locked = false
		CanCallback = true
		return Button.ButtonFrame:Unlock()
	end

	if Button.Locked then
		Button:Lock()
	end

	Creator.AddSignal(Button.ButtonFrame.UIElements.Main.MouseButton1Click, function()
		if not CanCallback then
			return
		end

		if Button.Confirm and not Confirming then
			Confirming = true
			ConfirmToken = ConfirmToken + 1
			local token = ConfirmToken
			Button.ButtonFrame:SetTitle(Button.ConfirmTitle)

			task.delay(Button.ConfirmDuration, function()
				if ConfirmToken == token and Confirming and not Button.Locked then
					Confirming = false
					Button.ButtonFrame:SetTitle(Button.Title)
				end
			end)
			return
		end

		if Confirming then
			Confirming = false
			ConfirmToken = ConfirmToken + 1
			Button.ButtonFrame:SetTitle(Button.Title)
		end

		task.spawn(function()
			Creator.SafeCallback(Button.Callback)
		end)
	end)
	return Button.__type, Button
end

return Element
