local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local UserInputService = cloneref(game:GetService("UserInputService"))
local Players = cloneref(game:GetService("Players"))
local HttpService = cloneref(game:GetService("HttpService"))

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer and LocalPlayer:GetMouse()

local CreateButton = require("../components/ui/Button").New

local Element = {
	UICorner = 6,
}

local DEFAULT_SAVED_COLORS = {
	"#0A84FF",
	"#30D158",
	"#FF453A",
	"#BF5AF2",
	"#FF9F0A",
}

local MAX_SAVED_SLOTS = 9
local MAX_SAVED_COLORS = MAX_SAVED_SLOTS - 1

local ActiveSlider = nil

local function getSavedColorsPath(Window)
	local folder = (Window and Window.Folder and Window.Folder ~= "" and Window.Folder) or "WindUI"
	return folder .. "/saved_colors.json", folder
end

local function loadSavedColors(WindUI, Window)
	if WindUI and typeof(WindUI._SavedColors) == "table" then
		return WindUI._SavedColors
	end

	local list = nil
	if typeof(isfile) == "function" and typeof(readfile) == "function" then
		local path = getSavedColorsPath(Window)
		local ok, decoded = pcall(function()
			if isfile(path) then
				return HttpService:JSONDecode(readfile(path))
			end
			return nil
		end)
		if ok and typeof(decoded) == "table" then
			local cleaned = {}
			for _, hex in ipairs(decoded) do
				if typeof(hex) == "string" then
					local valid = pcall(Color3.fromHex, hex)
					if valid then
						local normalized = "#" .. Color3.fromHex(hex):ToHex():upper()
						table.insert(cleaned, normalized)
						if #cleaned >= MAX_SAVED_COLORS then
							break
						end
					end
				end
			end
			list = cleaned
		end
	end

	if not list then
		list = {}
		for _, hex in ipairs(DEFAULT_SAVED_COLORS) do
			table.insert(list, hex)
		end
	end

	if WindUI then
		WindUI._SavedColors = list
	end
	return list
end

local function persistSavedColors(WindUI, Window, list)
	if WindUI then
		WindUI._SavedColors = list
	end
	if typeof(writefile) == "function" then
		local path, folder = getSavedColorsPath(Window)
		pcall(function()
			if typeof(isfolder) == "function" and typeof(makefolder) == "function" and not isfolder(folder) then
				makefolder(folder)
			end
			writefile(path, HttpService:JSONEncode(list))
		end)
	end
end

function Element:Colorpicker(Config, Window, WindUI, OnApply)
	local initialColor = Config.Value or Config.Default or Color3.new(1, 1, 1)
	local initialTransparency = Config.Transparency

	local Colorpicker = {
		__type = "Colorpicker",
		Title = Config.Title or "Colors",
		Desc = Config.Desc,
		Default = initialColor,
		Callback = Config.Callback,
		Transparency = initialTransparency,
		UIElements = Config.UIElements or {},
	}

	local Connections = {}
	local IsTransparency = Colorpicker.Transparency ~= nil
	local CurInput = WindUI.GenerateGUID()
	local cleanedUp = false
	local currentMode = "Map" -- "Map" | "RGB"
	local isPicking = false
	local pickOverlay = nil
	local pickConnections = {}

	local savedColors = loadSavedColors(WindUI, Window)

	function Colorpicker:SetHSVFromRGB(Color)
		local H, S, V = Color3.toHSV(Color)
		Colorpicker.Hue = H
		Colorpicker.Sat = S
		Colorpicker.Vib = V
	end

	Colorpicker:SetHSVFromRGB(Colorpicker.Default)

	local ColorpickerModule = require("../components/window/Dialog")
	local ColorpickerFrame = ColorpickerModule.Create(nil, "Dialog", Window, WindUI, Window.UIElements.Main.Main)
	Colorpicker.ColorpickerFrame = ColorpickerFrame

	-- Classic macOS NSColorPanel compact geometry (246px wide)
	local panelWidth = 246
	local innerPad = 10
	local rowGap = 6
	local contentWidth = panelWidth - (innerPad * 2)

	local existingPad = ColorpickerFrame.UIElements.Main:FindFirstChildOfClass("UIPadding")
	if existingPad then
		existingPad.PaddingTop = UDim.new(0, innerPad)
		existingPad.PaddingBottom = UDim.new(0, innerPad)
		existingPad.PaddingLeft = UDim.new(0, innerPad)
		existingPad.PaddingRight = UDim.new(0, innerPad)
	end

	local mainCorner = ColorpickerFrame.UIElements.MainContainer:FindFirstChildOfClass("UICorner")
	if mainCorner then
		mainCorner.CornerRadius = UDim.new(0, 14)
	end

	New("UIListLayout", {
		FillDirection = "Vertical",
		Padding = UDim.new(0, rowGap),
		SortOrder = "LayoutOrder",
		Parent = ColorpickerFrame.UIElements.Main,
	})

	ColorpickerFrame.UIElements.Main.AutomaticSize = "Y"
	ColorpickerFrame.UIElements.Main.Size = UDim2.new(0, panelWidth, 0, 0)

	local function stopEyedropper(restorePanel)
		isPicking = false
		for _, c in next, pickConnections do
			pcall(function()
				c:Disconnect()
			end)
		end
		pickConnections = {}
		if pickOverlay then
			pcall(function()
				pickOverlay:Destroy()
			end)
			pickOverlay = nil
		end
		if restorePanel and not cleanedUp then
			if ColorpickerFrame.UIElements.FullScreen then
				ColorpickerFrame.UIElements.FullScreen.BackgroundTransparency = 0.5
				ColorpickerFrame.UIElements.FullScreen.Active = true
			end
			if ColorpickerFrame.UIElements.MainContainer then
				ColorpickerFrame.UIElements.MainContainer.Visible = true
			end
		end
	end

	local function cleanup()
		if cleanedUp then
			return
		end
		cleanedUp = true
		stopEyedropper(false)
		Config.IsShowed = false
		ActiveSlider = nil
		if WindUI.CurrentInput == CurInput then
			WindUI.CurrentInput = nil
		end
		for _, Conn in next, Connections do
			pcall(function()
				Conn:Disconnect()
			end)
		end
		Connections = {}
	end

	local function closeCancel()
		cleanup()
		ColorpickerFrame:Close()()
	end

	local function closeApply()
		local finalColor = Color3.fromHSV(Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib)
		local finalTrans = Colorpicker.Transparency
		cleanup()
		ColorpickerFrame:Close()()
		if OnApply then
			OnApply(finalColor, finalTrans)
		end
	end

	if ColorpickerFrame.UIElements.FullScreen then
		table.insert(Connections, ColorpickerFrame.UIElements.FullScreen.Destroying:Connect(cleanup))
	end

	local function ToRGB(color)
		return {
			R = math.floor(color.R * 255 + 0.5),
			G = math.floor(color.G * 255 + 0.5),
			B = math.floor(color.B * 255 + 0.5),
		}
	end

	-- 1. Minimal macOS Header: Title + Segmented [ Map | RGB ] (zero fake traffic lights)
	local SegThumb = New("Frame", {
		Name = "Thumb",
		Size = UDim2.fromOffset(36, 16),
		Position = UDim2.fromOffset(2, 2),
		BorderSizePixel = 0,
		ZIndex = 2,
		ThemeTag = {
			BackgroundColor3 = "SegmentedThumb",
			BackgroundTransparency = "SegmentedThumbTransparency",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 4) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.86,
			ThemeTag = { Color = "SegmentedThumbBorder" },
		}),
	})

	local MapTabBtn = New("TextButton", {
		Name = "MapTab",
		Size = UDim2.fromOffset(36, 16),
		Position = UDim2.fromOffset(2, 2),
		BackgroundTransparency = 1,
		Text = "Map",
		TextSize = 10,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		AutoButtonColor = false,
		ZIndex = 3,
		ThemeTag = { TextColor3 = "Text" },
	})

	local RgbTabBtn = New("TextButton", {
		Name = "RgbTab",
		Size = UDim2.fromOffset(36, 16),
		Position = UDim2.fromOffset(38, 2),
		BackgroundTransparency = 1,
		Text = "RGB",
		TextSize = 10,
		TextTransparency = 0.45,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		AutoButtonColor = false,
		ZIndex = 3,
		ThemeTag = { TextColor3 = "Text" },
	})

	local ModeSegmented = New("Frame", {
		Name = "ModeSwitch",
		Size = UDim2.fromOffset(76, 20),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BorderSizePixel = 0,
		ThemeTag = {
			BackgroundColor3 = "SegmentedTrack",
			BackgroundTransparency = "SegmentedTrackTransparency",
		},
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 6) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.88,
			ThemeTag = { Color = "Outline" },
		}),
		SegThumb,
		MapTabBtn,
		RgbTabBtn,
	})

	local HeaderRow = New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = ColorpickerFrame.UIElements.Main,
	}, {
		New("TextLabel", {
			Name = "Title",
			Size = UDim2.new(1, -82, 1, 0),
			BackgroundTransparency = 1,
			Text = Colorpicker.Title,
			TextSize = 12,
			TextXAlignment = "Left",
			TextTruncate = "AtEnd",
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			ThemeTag = { TextColor3 = "Text" },
		}),
		ModeSegmented,
	})
	Colorpicker.UIElements.Title = HeaderRow

	-- 2. Fixed-Height Picker Body (110px) so Map <-> RGB switches with zero layout jump
	local PickerBody = New("Frame", {
		Name = "PickerBody",
		Size = UDim2.new(1, 0, 0, 110),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = ColorpickerFrame.UIElements.Main,
	})

	-- Helper: authentic solid white macOS circular thumb (14px, crisp dark rim, no inner dot)
	local function createMacThumb(initialX)
		return New("Frame", {
			Name = "Thumb",
			Size = UDim2.fromOffset(14, 14),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(initialX or 0, 0, 0.5, 0),
			BackgroundColor3 = Color3.fromHex("#FFFFFF"),
			BorderSizePixel = 0,
			ZIndex = 4,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", {
				Thickness = 1,
				Color = Color3.fromHex("#000000"),
				Transparency = 0.68,
			}),
		})
	end

	-- 2A. Map Mode: HSV Spectrum (88px) + Hue Bar (16px)
	local MapGroup = New("Frame", {
		Name = "MapGroup",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = true,
		Parent = PickerBody,
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			Padding = UDim.new(0, 6),
			SortOrder = "LayoutOrder",
		}),
	})

	local SatCursor = New("Frame", {
		Size = UDim2.fromOffset(13, 13),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(Colorpicker.Sat, 0, 1 - Colorpicker.Vib, 0),
		BackgroundColor3 = Colorpicker.Default,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		New("UIStroke", {
			Thickness = 2,
			Color = Color3.fromHex("#FFFFFF"),
			Transparency = 0,
		}),
		New("Frame", {
			Size = UDim2.new(1, 4, 1, 4),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			BackgroundTransparency = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", {
				Thickness = 1,
				Color = Color3.fromHex("#000000"),
				Transparency = 0.62,
			}),
		}),
	})

	Colorpicker.UIElements.SatVibMap = New("ImageLabel", {
		Name = "Spectrum",
		Size = UDim2.new(1, 0, 0, 88),
		Image = "rbxassetid://4155801252",
		BackgroundColor3 = Color3.fromHSV(Colorpicker.Hue, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Active = true,
		LayoutOrder = 1,
		Parent = MapGroup,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 7) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.84,
			ThemeTag = { Color = "Outline" },
		}),
		SatCursor,
	})

	local SequenceTable = {}
	for i = 0, 10 do
		local t = i / 10
		table.insert(SequenceTable, ColorSequenceKeypoint.new(t, Color3.fromHSV(t, 1, 1)))
	end

	local HueDrag = createMacThumb(Colorpicker.Hue)

	local HueSlider = New("Frame", {
		Name = "HueSliderRow",
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundTransparency = 1,
		Active = true,
		LayoutOrder = 2,
		Parent = MapGroup,
	}, {
		New("Frame", {
			Name = "Track",
			Size = UDim2.new(1, 0, 0, 8),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIGradient", {
				Color = ColorSequence.new(SequenceTable),
				Rotation = 0,
			}),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = 0.84,
				ThemeTag = { Color = "Outline" },
			}),
		}),
		New("Frame", {
			Name = "ThumbRail",
			Size = UDim2.new(1, -14, 1, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			BackgroundTransparency = 1,
		}, {
			HueDrag,
		}),
	})

	-- 2B. RGB Mode: 3 live-gradient macOS channel sliders (R, G, B)
	local RgbGroup = New("Frame", {
		Name = "RgbGroup",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = PickerBody,
	}, {
		New("UIListLayout", {
			FillDirection = "Vertical",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 10),
			SortOrder = "LayoutOrder",
		}),
	})

	local RgbControls = {}
	local function createRgbChannelRow(key, labelText, order)
		local thumb = createMacThumb(0)
		local grad = New("UIGradient", {
			Rotation = 0,
			Color = ColorSequence.new(Color3.new(0, 0, 0), Color3.new(1, 1, 1)),
		})
		local valLabel = New("TextLabel", {
			Size = UDim2.fromOffset(26, 22),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			BackgroundTransparency = 1,
			Text = "0",
			TextSize = 11,
			TextXAlignment = "Right",
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			ThemeTag = { TextColor3 = "Text" },
		})

		local rail = New("Frame", {
			Name = "ThumbRail",
			Size = UDim2.new(1, -14, 1, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			BackgroundTransparency = 1,
		}, {
			thumb,
		})

		local sliderArea = New("Frame", {
			Name = "Slider_" .. key,
			Size = UDim2.new(1, -48, 0, 22),
			Position = UDim2.fromOffset(18, 0),
			BackgroundTransparency = 1,
			Active = true,
		}, {
			New("Frame", {
				Name = "Track",
				Size = UDim2.new(1, 0, 0, 8),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
			}, {
				New("UICorner", { CornerRadius = UDim.new(1, 0) }),
				grad,
				New("UIStroke", {
					Thickness = 1,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Transparency = 0.84,
					ThemeTag = { Color = "Outline" },
				}),
			}),
			rail,
		})

		New("Frame", {
			Name = "Row_" .. key,
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			LayoutOrder = order,
			Parent = RgbGroup,
		}, {
			New("TextLabel", {
				Size = UDim2.fromOffset(14, 22),
				BackgroundTransparency = 1,
				Text = labelText,
				TextSize = 11,
				TextTransparency = 0.4,
				TextXAlignment = "Left",
				FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
				ThemeTag = { TextColor3 = "Text" },
			}),
			sliderArea,
			valLabel,
		})

		RgbControls[key] = {
			Slider = sliderArea,
			Rail = rail,
			Thumb = thumb,
			Gradient = grad,
			Label = valLabel,
		}
	end

	createRgbChannelRow("R", "R", 1)
	createRgbChannelRow("G", "G", 2)
	createRgbChannelRow("B", "B", 3)

	local function setMode(mode)
		if currentMode == mode then
			return
		end
		currentMode = mode
		local isMap = mode == "Map"
		MapGroup.Visible = isMap
		RgbGroup.Visible = not isMap

		Tween(SegThumb, 0.16, {
			Position = isMap and UDim2.fromOffset(2, 2) or UDim2.fromOffset(38, 2),
		}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()

		MapTabBtn.TextTransparency = isMap and 0 or 0.45
		MapTabBtn.FontFace = Font.new(Creator.Font, isMap and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium)
		RgbTabBtn.TextTransparency = isMap and 0.45 or 0
		RgbTabBtn.FontFace = Font.new(Creator.Font, isMap and Enum.FontWeight.Medium or Enum.FontWeight.SemiBold)
	end

	table.insert(Connections, MapTabBtn.MouseButton1Click:Connect(function()
		setMode("Map")
	end))
	table.insert(Connections, RgbTabBtn.MouseButton1Click:Connect(function()
		setMode("RGB")
	end))

	-- 3. Horizontal Opacity Slider (when IsTransparency is enabled)
	local TransparencySlider, TransparencyDrag, TransparencyColor
	if IsTransparency then
		TransparencyDrag = createMacThumb(1 - (Colorpicker.Transparency or 0))

		TransparencyColor = New("Frame", {
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Colorpicker.Default,
			BorderSizePixel = 0,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIGradient", {
				Rotation = 0,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(1, 0),
				}),
			}),
		})

		TransparencySlider = New("Frame", {
			Name = "AlphaSliderRow",
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Active = true,
			LayoutOrder = 3,
			Parent = ColorpickerFrame.UIElements.Main,
		}, {
			New("Frame", {
				Name = "Track",
				Size = UDim2.new(1, 0, 0, 8),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
			}, {
				New("UICorner", { CornerRadius = UDim.new(1, 0) }),
				New("ImageLabel", {
					Image = "rbxassetid://14204231522",
					ImageTransparency = 0.45,
					ScaleType = Enum.ScaleType.Tile,
					TileSize = UDim2.fromOffset(8, 8),
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
				}, {
					New("UICorner", { CornerRadius = UDim.new(1, 0) }),
				}),
				TransparencyColor,
				New("UIStroke", {
					Thickness = 1,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Transparency = 0.84,
					ThemeTag = { Color = "Outline" },
				}),
			}),
			New("Frame", {
				Name = "ThumbRail",
				Size = UDim2.new(1, -14, 1, 0),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 0),
				BackgroundTransparency = 1,
			}, {
				TransparencyDrag,
			}),
		})
	end

	-- 4. Classic macOS Well + Eyedropper (Pipette) + HEX (+ A%) Strip
	local stripGap = 5
	local wellW = 28
	local pipetteW = 24
	local alphaW = IsTransparency and 44 or 0
	local hexW = contentWidth - wellW - pipetteW - alphaW - (stripGap * (IsTransparency and 3 or 2))

	local ActiveWellFill = New("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colorpicker.Default,
		BackgroundTransparency = Colorpicker.Transparency or 0,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 5) }),
	})

	local ActiveWellBtn = New("TextButton", {
		Name = "ActiveWell",
		Size = UDim2.fromOffset(wellW, 24),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 5) }),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.78,
			ThemeTag = { Color = "Outline" },
		}),
		New("ImageLabel", {
			Image = "rbxassetid://14204231522",
			ImageTransparency = 0.45,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(8, 8),
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 5) }),
		}),
		ActiveWellFill,
	})

	local PipetteIcon = Creator.Image(
		Creator.Icon("sfsymbols:eyedropper") and "sfsymbols:eyedropper" or "pipette",
		"pipette",
		0,
		(Window and Window.Folder) or "WindUI",
		"Colorpicker",
		true
	)
	PipetteIcon.Size = UDim2.fromOffset(13, 13)
	PipetteIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	PipetteIcon.Position = UDim2.new(0.5, 0, 0.5, 0)

	local PipetteStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Transparency = 0.86,
		ThemeTag = { Color = "Outline" },
	})

	local PipetteBtn = New("TextButton", {
		Name = "Eyedropper",
		Size = UDim2.fromOffset(pipetteW, 24),
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = 2,
		BackgroundTransparency = 0.91,
		ThemeTag = { BackgroundColor3 = "Outline" },
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 6) }),
		PipetteStroke,
		PipetteIcon,
	})

	table.insert(Connections, PipetteBtn.MouseEnter:Connect(function()
		Tween(PipetteBtn, 0.1, { BackgroundTransparency = 0.84 }):Play()
	end))
	table.insert(Connections, PipetteBtn.MouseLeave:Connect(function()
		Tween(PipetteBtn, 0.1, { BackgroundTransparency = 0.91 }):Play()
	end))

	local function makeInlineInput(initialValue, width, order)
		local stroke = New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.85,
			ThemeTag = { Color = "Outline" },
		})

		local tb = New("TextBox", {
			Size = UDim2.new(1, -8, 1, 0),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			Text = tostring(initialValue),
			TextSize = 11,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			TextXAlignment = "Center",
			ClearTextOnFocus = false,
			ClipsDescendants = true,
			ThemeTag = {
				TextColor3 = "Text",
				PlaceholderColor3 = "Placeholder",
			},
		})

		local boxFrame = New("Frame", {
			Size = UDim2.fromOffset(width, 24),
			BorderSizePixel = 0,
			LayoutOrder = order,
			ThemeTag = {
				BackgroundColor3 = "LabelBackground",
				BackgroundTransparency = "LabelBackgroundTransparency",
			},
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 6) }),
			stroke,
			tb,
		})

		table.insert(Connections, tb.Focused:Connect(function()
			local primary = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")
			Tween(stroke, 0.12, { Color = primary, Transparency = 0.2 }):Play()
		end))
		table.insert(Connections, tb.FocusLost:Connect(function()
			local outline = Creator.GetThemeProperty("Outline", Creator.Theme) or Color3.fromHex("#FFFFFF")
			Tween(stroke, 0.14, { Color = outline, Transparency = 0.85 }):Play()
		end))

		return tb, boxFrame
	end

	local HexBox, HexFrame = makeInlineInput("#" .. Colorpicker.Default:ToHex():upper(), hexW, 3)
	local AlphaBox, AlphaFrame
	if IsTransparency then
		AlphaBox, AlphaFrame = makeInlineInput(
			tostring(math.floor((1 - (Colorpicker.Transparency or 0)) * 100 + 0.5)) .. "%",
			alphaW,
			4
		)
	end

	local ControlsStrip = New("Frame", {
		Name = "ControlsStrip",
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Parent = ColorpickerFrame.UIElements.Main,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, stripGap),
			SortOrder = "LayoutOrder",
		}),
		ActiveWellBtn,
		PipetteBtn,
		HexFrame,
		AlphaFrame,
	})
	Colorpicker.UIElements.Inputs = ControlsStrip

	-- 5. Hairline Divider + Classic NSColorPanel 1-Row Saved Colors Shelf (+ Save / Tap Apply / Long-Press or Right-Click Remove)
	New("Frame", {
		Name = "SavedDivider",
		Size = UDim2.new(1, 0, 0, 1),
		BorderSizePixel = 0,
		BackgroundTransparency = 0.88,
		LayoutOrder = 5,
		ThemeTag = { BackgroundColor3 = "WindowDivider" },
		Parent = ColorpickerFrame.UIElements.Main,
	})

	local SavedShelf = New("Frame", {
		Name = "SavedShelf",
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		LayoutOrder = 6,
		Parent = ColorpickerFrame.UIElements.Main,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			HorizontalAlignment = "Center",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 5),
			SortOrder = "LayoutOrder",
		}),
	})

	local shelfConnections = {}
	local function rebuildSavedShelf()
		for _, c in next, shelfConnections do
			pcall(function()
				c:Disconnect()
			end)
		end
		shelfConnections = {}

		for _, child in ipairs(SavedShelf:GetChildren()) do
			if not child:IsA("UIListLayout") then
				child:Destroy()
			end
		end

		local filledCount = math.min(#savedColors, MAX_SAVED_COLORS)

		for i = 1, filledCount do
			local hex = savedColors[i]
			local ok, col = pcall(Color3.fromHex, hex)
			if ok and typeof(col) == "Color3" then
				local slotScale = New("UIScale", { Scale = 1 })
				local slotBtn = New("TextButton", {
					Name = "Saved_" .. tostring(i),
					Size = UDim2.fromOffset(20, 20),
					BackgroundColor3 = col,
					BorderSizePixel = 0,
					Text = "",
					AutoButtonColor = false,
					LayoutOrder = i,
					Parent = SavedShelf,
				}, {
					slotScale,
					New("UICorner", { CornerRadius = UDim.new(0, 4) }),
					New("UIStroke", {
						Thickness = 1,
						ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
						Transparency = 0.82,
						ThemeTag = { Color = "Outline" },
					}),
				})

				local holding = false
				local didLongPress = false

				table.insert(shelfConnections, slotBtn.MouseEnter:Connect(function()
					Tween(slotScale, 0.1, { Scale = 1.1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end))
				table.insert(shelfConnections, slotBtn.MouseLeave:Connect(function()
					holding = false
					Tween(slotScale, 0.1, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
				end))

				-- Long-press (0.45s) deletes saved color on mobile touch
				table.insert(shelfConnections, slotBtn.InputBegan:Connect(function(input)
					if
						input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch
					then
						holding = true
						didLongPress = false
						task.delay(0.45, function()
							if holding and not cleanedUp then
								holding = false
								didLongPress = true
								table.remove(savedColors, i)
								persistSavedColors(WindUI, Window, savedColors)
								rebuildSavedShelf()
							end
						end)
					end
				end))

				table.insert(shelfConnections, slotBtn.InputEnded:Connect(function()
					holding = false
				end))

				table.insert(shelfConnections, slotBtn.MouseButton1Click:Connect(function()
					if didLongPress then
						didLongPress = false
						return
					end
					Colorpicker:SetHSVFromRGB(col)
					Colorpicker:Update()
				end))

				-- Right-click deletes saved color on desktop
				table.insert(shelfConnections, slotBtn.MouseButton2Click:Connect(function()
					table.remove(savedColors, i)
					persistSavedColors(WindUI, Window, savedColors)
					rebuildSavedShelf()
				end))
			end
		end

		-- '+' Add button to save current color
		local PlusIcon = Creator.Image(
			Creator.Icon("sfsymbols:plus") and "sfsymbols:plus" or "plus",
			"plus",
			0,
			(Window and Window.Folder) or "WindUI",
			"Colorpicker",
			true
		)
		PlusIcon.Size = UDim2.fromOffset(11, 11)
		PlusIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		PlusIcon.Position = UDim2.new(0.5, 0, 0.5, 0)

		local AddBtn = New("TextButton", {
			Name = "SaveColorBtn",
			Size = UDim2.fromOffset(20, 20),
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 0.91,
			LayoutOrder = filledCount + 1,
			ThemeTag = { BackgroundColor3 = "Outline" },
			Parent = SavedShelf,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 4) }),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = 0.84,
				ThemeTag = { Color = "Outline" },
			}),
			PlusIcon,
		})

		table.insert(shelfConnections, AddBtn.MouseEnter:Connect(function()
			Tween(AddBtn, 0.1, { BackgroundTransparency = 0.83 }):Play()
		end))
		table.insert(shelfConnections, AddBtn.MouseLeave:Connect(function()
			Tween(AddBtn, 0.1, { BackgroundTransparency = 0.91 }):Play()
		end))
		table.insert(shelfConnections, AddBtn.MouseButton1Click:Connect(function()
			local currentColor = Color3.fromHSV(Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib)
			local newHex = "#" .. currentColor:ToHex():upper()
			for idx = #savedColors, 1, -1 do
				if savedColors[idx] == newHex then
					table.remove(savedColors, idx)
				end
			end
			table.insert(savedColors, 1, newHex)
			while #savedColors > MAX_SAVED_COLORS do
				table.remove(savedColors)
			end
			persistSavedColors(WindUI, Window, savedColors)
			rebuildSavedShelf()
		end))

		-- Subtle empty well slots filling remaining shelf positions
		for i = filledCount + 2, MAX_SAVED_SLOTS do
			New("Frame", {
				Name = "EmptySlot_" .. tostring(i),
				Size = UDim2.fromOffset(20, 20),
				BorderSizePixel = 0,
				BackgroundTransparency = 0.96,
				LayoutOrder = i,
				ThemeTag = { BackgroundColor3 = "Outline" },
				Parent = SavedShelf,
			}, {
				New("UICorner", { CornerRadius = UDim.new(0, 4) }),
				New("UIStroke", {
					Thickness = 1,
					ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
					Transparency = 0.9,
					ThemeTag = { Color = "Outline" },
				}),
			})
		end
	end

	table.insert(Connections, SavedShelf.Destroying:Connect(function()
		for _, c in next, shelfConnections do
			pcall(function()
				c:Disconnect()
			end)
		end
		shelfConnections = {}
	end))

	rebuildSavedShelf()

	-- 6. Compact macOS Action Footer (Cancel + Apply)
	local ButtonsContent = New("Frame", {
		Name = "Actions",
		Size = UDim2.new(1, 0, 0, 25),
		BackgroundTransparency = 1,
		LayoutOrder = 7,
		Parent = ColorpickerFrame.UIElements.Main,
	}, {
		New("UIListLayout", {
			Padding = UDim.new(0, 6),
			FillDirection = "Horizontal",
			HorizontalAlignment = "Center",
		}),
	})

	local CancelBtn = CreateButton("Cancel", nil, closeCancel, "Secondary", ButtonsContent, nil, false, 6)
	CancelBtn.Size = UDim2.new(0.5, -3, 1, 0)
	CancelBtn.AutomaticSize = "None"

	local ApplyBtn = CreateButton("Apply", nil, closeApply, "Primary", ButtonsContent, nil, false, 6)
	ApplyBtn.Size = UDim2.new(0.5, -3, 1, 0)
	ApplyBtn.AutomaticSize = "None"

	function Colorpicker:Round(Number, Factor)
		if Factor == 0 then
			return math.floor(Number + 0.5)
		end
		Number = tostring(Number)
		return Number:find("%.") and tonumber(Number:sub(1, Number:find("%.") + Factor)) or Number
	end

	function Colorpicker:Update(color, transparency)
		if color then
			Colorpicker:SetHSVFromRGB(color)
		end
		if transparency ~= nil then
			Colorpicker.Transparency = transparency
		end

		local Hue, Sat, Vib = Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib
		local currentColor = Color3.fromHSV(Hue, Sat, Vib)
		local pureHue = Color3.fromHSV(Hue, 1, 1)

		Colorpicker.UIElements.SatVibMap.BackgroundColor3 = pureHue
		SatCursor.Position = UDim2.new(Sat, 0, 1 - Vib, 0)
		SatCursor.BackgroundColor3 = currentColor

		HueDrag.Position = UDim2.new(Hue, 0, 0.5, 0)
		ActiveWellFill.BackgroundColor3 = currentColor
		HexBox.Text = "#" .. currentColor:ToHex():upper()

		local rgb = ToRGB(currentColor)
		local rNorm, gNorm, bNorm = rgb.R / 255, rgb.G / 255, rgb.B / 255

		RgbControls.R.Thumb.Position = UDim2.new(rNorm, 0, 0.5, 0)
		RgbControls.R.Label.Text = tostring(rgb.R)
		RgbControls.R.Gradient.Color = ColorSequence.new(
			Color3.fromRGB(0, rgb.G, rgb.B),
			Color3.fromRGB(255, rgb.G, rgb.B)
		)

		RgbControls.G.Thumb.Position = UDim2.new(gNorm, 0, 0.5, 0)
		RgbControls.G.Label.Text = tostring(rgb.G)
		RgbControls.G.Gradient.Color = ColorSequence.new(
			Color3.fromRGB(rgb.R, 0, rgb.B),
			Color3.fromRGB(rgb.R, 255, rgb.B)
		)

		RgbControls.B.Thumb.Position = UDim2.new(bNorm, 0, 0.5, 0)
		RgbControls.B.Label.Text = tostring(rgb.B)
		RgbControls.B.Gradient.Color = ColorSequence.new(
			Color3.fromRGB(rgb.R, rgb.G, 0),
			Color3.fromRGB(rgb.R, rgb.G, 255)
		)

		if IsTransparency then
			local t = math.clamp(Colorpicker.Transparency or 0, 0, 1)
			ActiveWellFill.BackgroundTransparency = t
			if TransparencyColor then
				TransparencyColor.BackgroundColor3 = currentColor
			end
			if TransparencyDrag then
				TransparencyDrag.Position = UDim2.new(1 - t, 0, 0.5, 0)
			end
			if AlphaBox then
				AlphaBox.Text = tostring(math.floor((1 - t) * 100 + 0.5)) .. "%"
			end
		end
	end

	-- Tap Active Well to reset back to initial color/transparency
	table.insert(Connections, ActiveWellBtn.MouseButton1Click:Connect(function()
		Colorpicker:SetHSVFromRGB(initialColor)
		Colorpicker.Transparency = initialTransparency
		Colorpicker:Update()
	end))

	-- Eyedropper (Color Picker): samples visible UI objects or 3D BaseParts under tap/click
	local function sampleColorAt(px, py)
		local guiHits = {}
		local fullScreenRef = ColorpickerFrame.UIElements.FullScreen

		local function isIgnored(obj)
			if pickOverlay and (obj == pickOverlay or obj:IsDescendantOf(pickOverlay)) then
				return true
			end
			if fullScreenRef and (obj == fullScreenRef or obj:IsDescendantOf(fullScreenRef)) then
				return true
			end
			return false
		end

		local function tryCollectGui(obj)
			if not obj:IsA("GuiObject") or not obj.Visible or isIgnored(obj) then
				return
			end
			local ap, as = obj.AbsolutePosition, obj.AbsoluteSize
			if as.X <= 0 or as.Y <= 0 then
				return
			end
			if px < ap.X or px > ap.X + as.X or py < ap.Y or py > ap.Y + as.Y then
				return
			end
			local cur = obj.Parent
			while cur and cur:IsA("GuiBase2d") do
				if cur:IsA("GuiObject") and not cur.Visible then
					return
				end
				cur = cur.Parent
			end
			local col = nil
			if obj.BackgroundTransparency < 0.92 then
				col = obj.BackgroundColor3
			elseif (obj:IsA("ImageLabel") or obj:IsA("ImageButton")) and obj.Image ~= "" and obj.ImageTransparency < 0.92 then
				col = obj.ImageColor3
			end
			if col then
				table.insert(guiHits, { color = col, z = obj.ZIndex, area = as.X * as.Y })
			end
		end

		if WindUI and WindUI.ScreenGui then
			for _, obj in ipairs(WindUI.ScreenGui:GetDescendants()) do
				tryCollectGui(obj)
			end
		end

		local pg = LocalPlayer and LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if pg then
			local ok, hits = pcall(function()
				return pg:GetGuiObjectsAtPosition(px, py)
			end)
			if ok and hits then
				for _, obj in ipairs(hits) do
					tryCollectGui(obj)
				end
			end
		end

		if #guiHits > 0 then
			table.sort(guiHits, function(a, b)
				if a.z ~= b.z then
					return a.z > b.z
				end
				return a.area < b.area
			end)
			return guiHits[1].color
		end

		local cam = workspace.CurrentCamera
		if cam then
			local ok, result = pcall(function()
				local ray = cam:ScreenPointToRay(px, py)
				return workspace:Raycast(ray.Origin, ray.Direction * 1500)
			end)
			if ok and result and result.Instance and result.Instance:IsA("BasePart") then
				return result.Instance.Color
			end
		end

		return nil
	end

	local function getPointerPos(input)
		if input and input.Position then
			return input.Position.X, input.Position.Y
		end
		if Mouse then
			return Mouse.X, Mouse.Y
		end
		return 0, 0
	end

	local function startEyedropper()
		if isPicking or cleanedUp then
			return
		end
		isPicking = true
		ActiveSlider = nil

		if ColorpickerFrame.UIElements.MainContainer then
			ColorpickerFrame.UIElements.MainContainer.Visible = false
		end
		if ColorpickerFrame.UIElements.FullScreen then
			ColorpickerFrame.UIElements.FullScreen.BackgroundTransparency = 1
			ColorpickerFrame.UIElements.FullScreen.Active = false
		end

		local overlayParent = (WindUI and (WindUI.TooltipGui or WindUI.ScreenGui))
			or (ColorpickerFrame.UIElements.FullScreen and ColorpickerFrame.UIElements.FullScreen.Parent)

		local liveDot = New("Frame", {
			Size = UDim2.fromOffset(12, 12),
			BackgroundColor3 = Color3.fromHSV(Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib),
			BorderSizePixel = 0,
			LayoutOrder = 1,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", {
				Thickness = 1,
				Transparency = 0.65,
				ThemeTag = { Color = "Outline" },
			}),
		})

		local cancelPickBtn = New("TextButton", {
			Size = UDim2.fromOffset(46, 20),
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			Text = "Cancel",
			TextSize = 11,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			AutoButtonColor = false,
			LayoutOrder = 3,
			ThemeTag = {
				BackgroundColor3 = "Outline",
				TextColor3 = "Primary",
			},
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
		})

		pickOverlay = New("Frame", {
			Name = "MacEyedropperPill",
			Size = UDim2.fromOffset(0, 30),
			AutomaticSize = "X",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 14),
			BackgroundTransparency = 0.04,
			BorderSizePixel = 0,
			ZIndex = 100000,
			ThemeTag = { BackgroundColor3 = "Dialog" },
			Parent = overlayParent,
		}, {
			New("UICorner", { CornerRadius = UDim.new(1, 0) }),
			New("UIStroke", {
				Thickness = 1,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = 0.72,
				ThemeTag = { Color = "Primary" },
			}),
			New("UIPadding", {
				PaddingLeft = UDim.new(0, 10),
				PaddingRight = UDim.new(0, 6),
			}),
			New("UIListLayout", {
				FillDirection = "Horizontal",
				VerticalAlignment = "Center",
				Padding = UDim.new(0, 8),
				SortOrder = "LayoutOrder",
			}),
			liveDot,
			New("TextLabel", {
				Size = UDim2.fromOffset(0, 20),
				AutomaticSize = "X",
				BackgroundTransparency = 1,
				Text = "Tap UI or 3D object to pick color",
				TextSize = 11,
				FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
				LayoutOrder = 2,
				ThemeTag = { TextColor3 = "Text" },
			}),
			cancelPickBtn,
		})

		table.insert(pickConnections, cancelPickBtn.MouseButton1Click:Connect(function()
			stopEyedropper(true)
		end))

		-- Defer 1 frame so opening tap does not immediately sample
		task.defer(function()
			if not isPicking or cleanedUp then
				return
			end

			table.insert(pickConnections, UserInputService.InputChanged:Connect(function(input)
				if not isPicking then
					return
				end
				if input.UserInputType == Enum.UserInputType.MouseMovement then
					local px, py = getPointerPos(input)
					local sampled = sampleColorAt(px, py)
					if sampled then
						liveDot.BackgroundColor3 = sampled
					end
				end
			end))

			table.insert(pickConnections, UserInputService.InputBegan:Connect(function(input)
				if not isPicking then
					return
				end
				if input.KeyCode == Enum.KeyCode.Escape then
					stopEyedropper(true)
					return
				end
				if
					input.UserInputType ~= Enum.UserInputType.MouseButton1
					and input.UserInputType ~= Enum.UserInputType.Touch
				then
					return
				end
				local px, py = getPointerPos(input)
				if pickOverlay then
					local p, s = pickOverlay.AbsolutePosition, pickOverlay.AbsoluteSize
					if px >= p.X and px <= p.X + s.X and py >= p.Y and py <= p.Y + s.Y then
						return
					end
				end
				local sampled = sampleColorAt(px, py)
				stopEyedropper(true)
				if sampled then
					Colorpicker:SetHSVFromRGB(sampled)
					Colorpicker:Update()
				end
			end))
		end)
	end

	table.insert(Connections, PipetteBtn.MouseButton1Click:Connect(startEyedropper))

	Colorpicker:Update(Colorpicker.Default, Colorpicker.Transparency)

	local function clampNum(val, min, max)
		return math.clamp(tonumber(val) or 0, min, max)
	end

	table.insert(Connections, HexBox.FocusLost:Connect(function()
		local hex = (HexBox.Text or ""):gsub("#", ""):gsub("%s+", "")
		local ok, result = pcall(Color3.fromHex, hex)
		if ok and typeof(result) == "Color3" then
			Colorpicker:SetHSVFromRGB(result)
		end
		Colorpicker:Update()
	end))

	if AlphaBox then
		table.insert(Connections, AlphaBox.FocusLost:Connect(function()
			local cleaned = tostring(AlphaBox.Text or ""):gsub("%%", "")
			local pct = clampNum(cleaned, 0, 100)
			Colorpicker.Transparency = 1 - (pct / 100)
			Colorpicker:Update()
		end))
	end

	local function UpdateSatVib(input)
		local map = Colorpicker.UIElements.SatVibMap
		local px, py = getPointerPos(input)
		local spanX = math.max(map.AbsoluteSize.X, 1)
		local spanY = math.max(map.AbsoluteSize.Y, 1)
		Colorpicker.Sat = math.clamp((px - map.AbsolutePosition.X) / spanX, 0, 1)
		Colorpicker.Vib = 1 - math.clamp((py - map.AbsolutePosition.Y) / spanY, 0, 1)
		Colorpicker:Update()
	end

	local function UpdateHue(input)
		local px = getPointerPos(input)
		local rail = HueSlider.ThumbRail
		local spanX = math.max(rail.AbsoluteSize.X, 1)
		Colorpicker.Hue = math.clamp((px - rail.AbsolutePosition.X) / spanX, 0, 1)
		Colorpicker:Update()
	end

	local function UpdateTransparency(input)
		if not TransparencySlider then
			return
		end
		local px = getPointerPos(input)
		local rail = TransparencySlider.ThumbRail
		local spanX = math.max(rail.AbsoluteSize.X, 1)
		local opacity = math.clamp((px - rail.AbsolutePosition.X) / spanX, 0, 1)
		Colorpicker.Transparency = 1 - opacity
		Colorpicker:Update()
	end

	local function UpdateRgbChannel(channelKey, input)
		local ctrl = RgbControls[channelKey]
		if not ctrl then
			return
		end
		local px = getPointerPos(input)
		local spanX = math.max(ctrl.Rail.AbsoluteSize.X, 1)
		local ratio = math.clamp((px - ctrl.Rail.AbsolutePosition.X) / spanX, 0, 1)
		local rgb = ToRGB(Color3.fromHSV(Colorpicker.Hue, Colorpicker.Sat, Colorpicker.Vib))
		rgb[channelKey] = math.floor(ratio * 255 + 0.5)
		Colorpicker:SetHSVFromRGB(Color3.fromRGB(rgb.R, rgb.G, rgb.B))
		Colorpicker:Update()
	end

	local function beginDrag(sliderName, input, updater)
		if isPicking then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		if WindUI.CurrentInput and WindUI.CurrentInput ~= CurInput then
			return
		end
		WindUI.CurrentInput = CurInput
		if ActiveSlider and ActiveSlider ~= sliderName then
			return
		end
		ActiveSlider = sliderName
		updater(input)
	end

	table.insert(Connections, Colorpicker.UIElements.SatVibMap.InputBegan:Connect(function(input)
		beginDrag("SatVib", input, UpdateSatVib)
	end))
	table.insert(Connections, HueSlider.InputBegan:Connect(function(input)
		beginDrag("Hue", input, UpdateHue)
	end))
	if TransparencySlider then
		table.insert(Connections, TransparencySlider.InputBegan:Connect(function(input)
			beginDrag("Transparency", input, UpdateTransparency)
		end))
	end
	for _, key in ipairs({ "R", "G", "B" }) do
		table.insert(Connections, RgbControls[key].Slider.InputBegan:Connect(function(input)
			beginDrag("RGB_" .. key, input, function(inp)
				UpdateRgbChannel(key, inp)
			end)
		end))
	end

	table.insert(Connections, UserInputService.InputChanged:Connect(function(input)
		if isPicking then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		if ActiveSlider == "SatVib" then
			UpdateSatVib(input)
		elseif ActiveSlider == "Hue" then
			UpdateHue(input)
		elseif ActiveSlider == "Transparency" then
			UpdateTransparency(input)
		elseif ActiveSlider == "RGB_R" then
			UpdateRgbChannel("R", input)
		elseif ActiveSlider == "RGB_G" then
			UpdateRgbChannel("G", input)
		elseif ActiveSlider == "RGB_B" then
			UpdateRgbChannel("B", input)
		end
	end))

	table.insert(Connections, UserInputService.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			ActiveSlider = nil
			if WindUI.CurrentInput == CurInput then
				WindUI.CurrentInput = nil
			end
		end
	end))

	-- Dismiss on clicking dimmed backdrop outside the panel
	if ColorpickerFrame.UIElements.FullScreen then
		table.insert(Connections, ColorpickerFrame.UIElements.FullScreen.InputBegan:Connect(function(input)
			if isPicking then
				return
			end
			if
				input.UserInputType ~= Enum.UserInputType.MouseButton1
				and input.UserInputType ~= Enum.UserInputType.Touch
			then
				return
			end
			local mc = ColorpickerFrame.UIElements.MainContainer
			if not mc or not mc.Visible then
				return
			end
			local p, s = mc.AbsolutePosition, mc.AbsoluteSize
			if s.X <= 0 or s.Y <= 0 then
				return
			end
			local px, py = getPointerPos(input)
			local inside = px >= p.X and px <= p.X + s.X and py >= p.Y and py <= p.Y + s.Y
			if not inside then
				closeCancel()
			end
		end))
	end

	return Colorpicker
end

function Element:New(Config)
	local Colorpicker = {
		__type = "Colorpicker",
		Title = Config.Title or "Colorpicker",
		Desc = Config.Desc or nil,
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Default = Config.Value or Config.Default or Color3.new(1, 1, 1),
		Callback = Config.Callback or function() end,
		UIScale = Config.UIScale,
		Transparency = Config.Transparency,
		UIElements = {},

		IsShowed = false,
	}

	local CanCallback = true

	Colorpicker.ColorpickerFrame = require("../components/window/Element")({
		Title = Colorpicker.Title,
		Desc = Colorpicker.Desc,
		Parent = Config.Parent,
		TextOffset = 46,
		Hover = false,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = Colorpicker,
		ParentConfig = Config,
		Tags = Config.Tags,
	})

	-- Authentic macOS System Settings Color Well (NSColorWell)
	local SwatchFill = New("Frame", {
		Name = "SwatchFill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colorpicker.Default,
		BackgroundTransparency = Colorpicker.Transparency or 0,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, Element.UICorner) }),
	})

	local SwatchStroke = New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Transparency = 0.72,
		ThemeTag = { Color = "Outline" },
	})

	local SwatchChecker = New("ImageLabel", {
		Name = "Checker",
		Image = "rbxassetid://14204231522",
		ImageTransparency = 0.45,
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(8, 8),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = Colorpicker.Transparency ~= nil,
		ZIndex = 1,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, Element.UICorner) }),
	})

	Colorpicker.UIElements.Colorpicker = New("TextButton", {
		Name = "MacColorWell",
		Size = UDim2.fromOffset(36, 20),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		Active = true,
		ZIndex = 2,
		Parent = Colorpicker.ColorpickerFrame.UIElements.Content or Colorpicker.ColorpickerFrame.UIElements.Main,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, Element.UICorner) }),
		SwatchStroke,
		SwatchChecker,
		SwatchFill,
	})

	Creator.AddSignal(Colorpicker.UIElements.Colorpicker.MouseEnter, function()
		if CanCallback then
			Tween(SwatchStroke, 0.1, { Transparency = 0.4 }):Play()
		end
	end)
	Creator.AddSignal(Colorpicker.UIElements.Colorpicker.MouseLeave, function()
		Tween(SwatchStroke, 0.1, { Transparency = 0.72 }):Play()
	end)

	function Colorpicker:Lock()
		Colorpicker.Locked = true
		CanCallback = false
		return Colorpicker.ColorpickerFrame:Lock(Colorpicker.LockedTitle)
	end
	function Colorpicker:Unlock()
		Colorpicker.Locked = false
		CanCallback = true
		return Colorpicker.ColorpickerFrame:Unlock()
	end

	if Colorpicker.Locked then
		Colorpicker:Lock()
	end

	function Colorpicker:Update(Color, Transparency, fireCallback)
		SwatchFill.BackgroundColor3 = Color
		SwatchFill.BackgroundTransparency = Transparency or 0
		SwatchChecker.Visible = (Transparency ~= nil and Transparency > 0) or (Colorpicker.Transparency ~= nil)
		Colorpicker.Default = Color
		if Transparency ~= nil then
			Colorpicker.Transparency = Transparency
		end
		if fireCallback then
			Creator.SafeCallback(Colorpicker.Callback, Color, Transparency)
		end
		if Config.Window and Config.Window.MarkConfigDirty then
			Config.Window:MarkConfigDirty(Colorpicker)
		end
	end

	function Colorpicker:Set(c, t, fireCallback)
		return Colorpicker:Update(c, t, fireCallback)
	end

	Creator.AddSignal(Colorpicker.UIElements.Colorpicker.MouseButton1Click, function()
		if CanCallback and not Colorpicker.IsShowed then
			Colorpicker.IsShowed = true

			Element:Colorpicker(Colorpicker, Config.Window, Config.WindUI, function(color, transparency)
				Colorpicker:Update(color, transparency, true)
			end).ColorpickerFrame
				:Open()
		end
	end)

	return Colorpicker.__type, Colorpicker
end

return Element
