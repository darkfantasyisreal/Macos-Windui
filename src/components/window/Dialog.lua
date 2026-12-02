local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local DialogModule = {
	Holder = nil,
	Parent = nil,
}

function DialogModule.Create(Key, Type, Window, WindUI, Parent)
	local Dialog = {
		UICorner = Key and 18 or 16,
		UIPadding = Key and 0 or 14,

		Window = Window,
		WindUI = WindUI,

		UIElements = {},
	}

	Type = Type or "Dialog"

	if not Key then
		Dialog.UIElements.FullScreen = New("Frame", {
			ZIndex = 999,
			BackgroundTransparency = 1,
			BackgroundColor3 = Color3.fromHex("#000000"),
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 1, 0),
			Active = false,
			Visible = false,
			Parent = Parent
				or DialogModule.Parent
				or (Window and Window.UIElements and Window.UIElements.Main and Window.UIElements.Main.Main),
		}, {
			New("UICorner", {
				CornerRadius = UDim.new(0, (Window and Window.UICorner) or 14),
			}),
		})
	end

	local DialogBorderStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Transparency = 1,
		ThemeTag = {
			Color = "WindowBorder",
		},
	}, {
		New("UIGradient", {
			Rotation = 90,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.4, 0.35),
				NumberSequenceKeypoint.new(1, 0.65),
			}),
		}),
	})

	local DialogScale = New("UIScale", {
		Scale = 0.94,
	})

	Dialog.UIElements.Main = New("Frame", {
		Size = UDim2.new(0, 300, 0, 0),
		ThemeTag = {
			BackgroundColor3 = Type .. "Background",
		},
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 99999,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, Dialog.UIPadding),
			PaddingLeft = UDim.new(0, Dialog.UIPadding),
			PaddingRight = UDim.new(0, Dialog.UIPadding),
			PaddingBottom = UDim.new(0, Dialog.UIPadding),
		}),
	})

	Dialog.UIElements.MainContainer = New("Frame", {
		Visible = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = (not Key and Dialog.UIElements.FullScreen) or Parent,
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		AutomaticSize = "XY",
		ThemeTag = {
			BackgroundColor3 = Type .. "Background",
		},
		ZIndex = 9999,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, Dialog.UICorner),
		}),
		DialogScale,
		DialogBorderStroke,
		Dialog.UIElements.Main,
	})

	local shadowParent = (not Key and Dialog.UIElements.FullScreen) or Parent
	local DialogShadow = nil
	local dialogOpened = false
	local function syncDialogShadowSize()
		if not DialogShadow or not DialogShadow.Parent or not Dialog.UIElements.MainContainer then
			return
		end
		local s = Dialog.UIElements.MainContainer.AbsoluteSize
		local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or 1
		if s and s.X > 0 and s.Y > 0 then
			DialogShadow.Size = UDim2.fromOffset(
				math.floor(s.X / scale + 34),
				math.floor(s.Y / scale + 34)
			)
		end
	end

	if shadowParent then
		DialogShadow = Creator.NewShadow({
			Name = "WindUIDialogShadow",
			Size = UDim2.new(0, 334, 0, 160),
			Position = UDim2.new(0.5, 0, 0.5, 7),
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 9998,
			Transparency = 1,
			Visible = false,
			Parent = shadowParent,
		})
		Creator.AddSignal(Dialog.UIElements.MainContainer:GetPropertyChangedSignal("AbsoluteSize"), syncDialogShadowSize)
		if Creator.OnThemeChange then
			local shadowThemeConn = Creator:OnThemeChange(function()
				if dialogOpened and DialogShadow and DialogShadow.Parent and DialogShadow.Visible then
					local dark = if Creator.IsThemeDark then Creator.IsThemeDark() else true
					DialogShadow.ImageTransparency = dark and 0.54 or 0.78
				end
			end)
			if shadowThemeConn and shadowThemeConn.Disconnect then
				DialogShadow.Destroying:Once(function()
					pcall(function()
						shadowThemeConn:Disconnect()
					end)
				end)
			end
		end
	end

	function Dialog:Open()
		dialogOpened = true
		if not Key and Dialog.UIElements.FullScreen then
			Dialog.UIElements.FullScreen.Visible = true
			Dialog.UIElements.FullScreen.Active = true
		end

		task.spawn(function()
			Dialog.UIElements.MainContainer.Visible = true
			Dialog.UIElements.Main.Visible = true

			local hasExternalShadow = Dialog.UIElements.FullScreen and Dialog.UIElements.FullScreen:FindFirstChild("DialogShadow") ~= nil
			if DialogShadow and not hasExternalShadow then
				syncDialogShadowSize()
				DialogShadow.Visible = true
				local dark = if Creator.IsThemeDark then Creator.IsThemeDark() else true
				Tween(DialogShadow, 0.16, { ImageTransparency = dark and 0.54 or 0.78 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			elseif DialogShadow then
				DialogShadow.Visible = false
			end

			if not Key and Dialog.UIElements.FullScreen then
				Tween(Dialog.UIElements.FullScreen, 0.16, { BackgroundTransparency = 0.5 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
			Tween(Dialog.UIElements.MainContainer, 0.16, { BackgroundTransparency = Key and 0.04 or 0.02 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(DialogBorderStroke, 0.16, { Transparency = 0.74 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Tween(DialogScale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()
		end)
	end

	function Dialog:Close()
		dialogOpened = false
		if not Key and Dialog.UIElements.FullScreen then
			Tween(Dialog.UIElements.FullScreen, 0.14, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			Dialog.UIElements.FullScreen.Active = false
		end
		Dialog.UIElements.Main.Visible = false

		if DialogShadow and DialogShadow.Parent then
			Tween(DialogShadow, 0.12, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		end
		Tween(Dialog.UIElements.MainContainer, 0.14, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(DialogBorderStroke, 0.12, { Transparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(DialogScale, 0.14, { Scale = 0.94 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()

		task.delay(0.16, function()
			if DialogShadow and DialogShadow.Parent then
				DialogShadow:Destroy()
			end
			if not Key then
				if Dialog.UIElements.FullScreen and Dialog.UIElements.FullScreen.Parent then
					Dialog.UIElements.FullScreen:Destroy()
				end
			else
				if Dialog.UIElements.MainContainer and Dialog.UIElements.MainContainer.Parent then
					Dialog.UIElements.MainContainer:Destroy()
				end
			end
		end)

		return function() end
	end

	return Dialog
end

return DialogModule
