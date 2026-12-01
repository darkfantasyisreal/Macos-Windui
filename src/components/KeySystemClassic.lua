local KeySystemClassic = {}

local cloneref = (cloneref or clonereference or function(instance)
	return instance
end)

local Players = cloneref(game:GetService("Players"))
local UserInputService = cloneref(game:GetService("UserInputService"))

local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local function isLightTheme()
	if Creator.IsThemeDark then
		return not Creator.IsThemeDark(Creator.Theme)
	end
	local name = string.lower(tostring(Creator.Theme or ""))
	return string.find(name, "light", 1, true) ~= nil
end

function KeySystemClassic.new(Config, Filename, func, keyValidator)
	Config = Config or {}
	local KeyConfig = typeof(Config.KeySystem) == "table" and Config.KeySystem or {}
	local WindUI = Config.WindUI
	local KeyParent = (WindUI and WindUI.ScreenGui and WindUI.ScreenGui.KeySystem)
		or (WindUI and WindUI.ScreenGui)

	local hubTitle = tostring(KeyConfig.Title or Config.Title or "Key System")
	local noteText = tostring(
		KeyConfig.Note
			or KeyConfig.Description
			or KeyConfig.Desc
			or KeyConfig.Prompt
			or "Enter your key to continue."
	)
	local rawVersion = KeyConfig.Version or Config.Version or (WindUI and WindUI.Version) or "1.6"
	local versionStr = tostring(rawVersion)
	if not string.find(string.lower(versionStr), "^v") then
		versionStr = "v" .. versionStr
	end

	local thumbSource = (typeof(KeyConfig.Thumbnail) == "table" and KeyConfig.Thumbnail.Image)
		or (typeof(KeyConfig.Thumbnail) == "string" and KeyConfig.Thumbnail)
		or nil
	local iconSource = KeyConfig.Icon or Config.Icon

	local CARD_W = math.clamp(tonumber(KeyConfig.Width) or 344, 280, 420)
	local EnteredKey = tostring(KeyConfig.Default or "")
	local isMasked = KeyConfig.Masked == true
	local Services = {}
	local Connections = {}
	local destroyed = false
	local resolved = false

	local function track(sig, fn)
		if not sig then
			return nil
		end
		local c = Creator.AddSignal(sig, fn)
		table.insert(Connections, c)
		return c
	end

	local function getTargetScale()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local availX = math.max(240, vp.X - 32)
		local availY = math.max(180, vp.Y - 40)
		return math.clamp(math.min(availX / CARD_W, availY / 260, 1), 0.65, 1)
	end

	local targetScale = getTargetScale()
	local CardScale = New("UIScale", {
		Scale = targetScale * 0.94,
	})

	local Backdrop = New("Frame", {
		Name = "ClassicKeySystemBackdrop",
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundColor3 = Color3.fromHex("#050608"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 9990,
		Parent = KeyParent,
	})

	local CardHost = New("Frame", {
		Name = "ClassicKeyHost",
		Size = UDim2.new(0, CARD_W, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.new(0.5, 0, 0.5, 10),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 9994,
		Parent = Backdrop,
	}, {
		CardScale,
	})

	local CardShadow = New("ImageLabel", {
		Name = "ClassicKeyShadow",
		Size = UDim2.new(1, 56, 1, 56),
		Position = UDim2.new(0.5, 0, 0.5, 7),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = "rbxassetid://8992230677",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 1,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(99, 99, 99, 99),
		ZIndex = 1,
		Parent = CardHost,
	})

	local light = isLightTheme()
	local CardStroke = New("UIStroke", {
		Name = "ClassicKeyStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = light and Color3.fromHex("#C8CCD6") or Color3.fromHex("#FFFFFF"),
		Transparency = light and 0.25 or 0.85,
	})

	local KeyCard = New("Frame", {
		Name = "ClassicKeyCard",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0.02,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 2,
		ThemeTag = {
			BackgroundColor3 = "DialogBackground",
		},
		Parent = CardHost,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 14) }),
		CardStroke,
		New("UIPadding", {
			PaddingTop = UDim.new(0, 14),
			PaddingBottom = UDim.new(0, 14),
			PaddingLeft = UDim.new(0, 16),
			PaddingRight = UDim.new(0, 16),
		}),
		New("UIListLayout", {
			FillDirection = "Vertical",
			Padding = UDim.new(0, 10),
			SortOrder = "LayoutOrder",
		}),
	})

	if workspace.CurrentCamera then
		track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"), function()
			if not destroyed then
				targetScale = getTargetScale()
				CardScale.Scale = targetScale
			end
		end)
	end

	local function disconnectAll()
		for _, c in ipairs(Connections) do
			pcall(function()
				c:Disconnect()
			end)
		end
		Connections = {}
	end

	local function cleanupAndClose(isSuccess)
		if destroyed then
			return
		end
		destroyed = true
		disconnectAll()
		local exitScale = targetScale * (isSuccess and 1.02 or 0.94)
		Tween(Backdrop, 0.18, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(KeyCard, 0.16, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		Tween(CardStroke, 0.16, { Transparency = 1 }):Play()
		Tween(CardShadow, 0.16, { ImageTransparency = 1 }):Play()
		Tween(CardScale, 0.18, { Scale = exitScale }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
		task.delay(0.20, function()
			if Backdrop and Backdrop.Parent then
				Backdrop:Destroy()
			end
		end)
	end

	local function resolveResult(ok)
		if resolved then
			return
		end
		resolved = true
		if func then
			func(ok)
		end
	end

	-- 1. Header Row (Draggable)
	local HeaderRow = New("Frame", {
		Name = "HeaderRow",
		Size = UDim2.new(1, 0, 0, 26),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = KeyCard,
	})
	Creator.Drag(CardHost, { HeaderRow })

	local LeftMeta = New("Frame", {
		Name = "HeaderLeft",
		Size = UDim2.new(1, -28, 1, 0),
		BackgroundTransparency = 1,
		Parent = HeaderRow,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 7),
			SortOrder = "LayoutOrder",
		}),
	})

	if iconSource and iconSource ~= "" then
		local ic = Creator.Image(iconSource, iconSource, 0, Config.Folder or "Temp", "ClassicKeyIcon", true, KeyConfig.IconThemed ~= false)
		ic.Size = UDim2.fromOffset(16, 16)
		ic.LayoutOrder = 1
		ic.Parent = LeftMeta
	else
		local keyIconData = Creator.Icon("sfsymbols:keyFill") or Creator.Icon("key")
		if keyIconData then
			New("ImageLabel", {
				Name = "HeaderKeyIcon",
				Size = UDim2.fromOffset(15, 15),
				BackgroundTransparency = 1,
				Image = keyIconData[1],
				ImageRectOffset = keyIconData[2] and keyIconData[2].ImageRectPosition or Vector2.zero,
				ImageRectSize = keyIconData[2] and keyIconData[2].ImageRectSize or Vector2.zero,
				LayoutOrder = 1,
				ThemeTag = { ImageColor3 = "Primary" },
				Parent = LeftMeta,
			})
		end
	end

	New("TextLabel", {
		Name = "HubTitle",
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Text = hubTitle,
		TextSize = 14,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		TextXAlignment = "Left",
		LayoutOrder = 2,
		ThemeTag = { TextColor3 = "Text" },
		Parent = LeftMeta,
	})

	New("Frame", {
		Name = "VersionBadge",
		Size = UDim2.fromOffset(0, 17),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		LayoutOrder = 3,
		ThemeTag = { BackgroundColor3 = "Text" },
		Parent = LeftMeta,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		New("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }),
		New("TextLabel", {
			Size = UDim2.fromOffset(0, 17),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Text = versionStr,
			TextSize = 10,
			TextTransparency = 0.28,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
			ThemeTag = { TextColor3 = "Text" },
		}),
	})

	local CloseBtn = New("TextButton", {
		Name = "CloseBtn",
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "×",
		TextSize = 16,
		TextTransparency = 0.42,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		AutoButtonColor = false,
		ThemeTag = {
			BackgroundColor3 = "Text",
			TextColor3 = "Text",
		},
		Parent = HeaderRow,
	}, {
		New("UICorner", { CornerRadius = UDim.new(1, 0) }),
	})
	track(CloseBtn.MouseEnter, function()
		Tween(CloseBtn, 0.10, { BackgroundTransparency = 0.90, TextTransparency = 0.08 }):Play()
	end)
	track(CloseBtn.MouseLeave, function()
		Tween(CloseBtn, 0.10, { BackgroundTransparency = 1, TextTransparency = 0.42 }):Play()
	end)
	track(CloseBtn.MouseButton1Click, function()
		cleanupAndClose(false)
		resolveResult(false)
	end)

	-- Optional compact Thumbnail banner (strictly rounded via direct UICorner)
	if type(thumbSource) == "string" and thumbSource ~= "" then
		local thumbH = math.clamp(tonumber(typeof(KeyConfig.Thumbnail) == "table" and KeyConfig.Thumbnail.Size) or 68, 44, 108)
		New("ImageLabel", {
			Name = "ClassicThumbnail",
			Size = UDim2.new(1, 0, 0, thumbH),
			BackgroundTransparency = 1,
			Image = thumbSource,
			ScaleType = Enum.ScaleType.Crop,
			ClipsDescendants = true,
			LayoutOrder = 2,
			Parent = KeyCard,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 10) }),
		})
	end

	-- 2. Note / Description
	New("TextLabel", {
		Name = "KeyNote",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = noteText,
		RichText = true,
		TextWrapped = true,
		TextSize = 12,
		TextTransparency = 0.30,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Regular),
		TextXAlignment = "Left",
		LayoutOrder = 3,
		ThemeTag = { TextColor3 = "Text" },
		Parent = KeyCard,
	})

	-- 3. Raised Capsule Input Pill (matching Reference Image 2 style)
	local keyInputIconData = Creator.Icon("sfsymbols:keyFill") or Creator.Icon("key")
	local PillStroke = New("UIStroke", {
		Name = "InputStroke",
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = light and Color3.fromHex("#D2D6E0") or Color3.fromHex("#FFFFFF"),
		Transparency = light and 0.25 or 0.85,
	})

	local InputSlot = New("Frame", {
		Name = "ClassicKeyInputSlot",
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundTransparency = 1,
		LayoutOrder = 4,
		Parent = KeyCard,
	})

	local InputPill = New("Frame", {
		Name = "ClassicKeyInputPill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = light and Color3.fromHex("#FFFFFF") or Color3.fromHex("#2B2C32"),
		BackgroundTransparency = light and 0.02 or 0.08,
		BorderSizePixel = 0,
		Parent = InputSlot,
	}, {
		New("UICorner", { CornerRadius = UDim.new(0, 99) }),
		PillStroke,
		New("UIPadding", {
			PaddingLeft = UDim.new(0, 12),
			PaddingRight = UDim.new(0, 12),
		}),
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			Padding = UDim.new(0, 8),
			SortOrder = "LayoutOrder",
		}),
	})

	if keyInputIconData then
		New("ImageLabel", {
			Name = "InputKeyIcon",
			Size = UDim2.fromOffset(14, 14),
			BackgroundTransparency = 1,
			Image = keyInputIconData[1],
			ImageRectOffset = keyInputIconData[2] and keyInputIconData[2].ImageRectPosition or Vector2.zero,
			ImageRectSize = keyInputIconData[2] and keyInputIconData[2].ImageRectSize or Vector2.zero,
			ImageTransparency = 0.28,
			LayoutOrder = 1,
			ThemeTag = { ImageColor3 = "Icon" },
			Parent = InputPill,
		})
	end

	local MaskDisplayLabel
	local KeyTextBox = New("TextBox", {
		Name = "KeyInputBox",
		Size = UDim2.new(1, keyInputIconData and -22 or 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = EnteredKey,
		PlaceholderText = KeyConfig.Placeholder or "Enter key...",
		TextSize = 13,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextXAlignment = "Left",
		ClearTextOnFocus = false,
		ClipsDescendants = true,
		TextTransparency = isMasked and 1 or 0,
		LayoutOrder = 2,
		ThemeTag = {
			TextColor3 = "Text",
			PlaceholderColor3 = "Placeholder",
		},
		Parent = InputPill,
	})

	if isMasked then
		MaskDisplayLabel = New("TextLabel", {
			Name = "MaskedDots",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = string.rep("•", #EnteredKey),
			TextSize = 14,
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Bold),
			TextXAlignment = "Left",
			ClipsDescendants = true,
			Visible = (#EnteredKey > 0),
			ThemeTag = { TextColor3 = "Text" },
			Parent = KeyTextBox,
		})
	end

	track(KeyTextBox:GetPropertyChangedSignal("Text"), function()
		EnteredKey = tostring(KeyTextBox.Text or "")
		if MaskDisplayLabel then
			MaskDisplayLabel.Text = string.rep("•", #EnteredKey)
			MaskDisplayLabel.Visible = (#EnteredKey > 0)
		end
	end)

	track(KeyTextBox.Focused, function()
		local primary = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")
		Tween(PillStroke, 0.14, { Color = primary, Transparency = 0.22 }):Play()
	end)
	track(KeyTextBox.FocusLost, function()
		local l = isLightTheme()
		Tween(PillStroke, 0.16, {
			Color = l and Color3.fromHex("#D2D6E0") or Color3.fromHex("#FFFFFF"),
			Transparency = l and 0.25 or 0.85,
		}):Play()
	end)

	-- Inline Status Feedback
	local StatusLabel = New("TextLabel", {
		Name = "StatusLabel",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = "",
		TextSize = 11,
		TextWrapped = true,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
		TextXAlignment = "Left",
		Visible = false,
		LayoutOrder = 5,
		ThemeTag = { TextColor3 = "Text" },
		Parent = KeyCard,
	})

	local function showStatus(msg, col)
		StatusLabel.Text = tostring(msg or "")
		StatusLabel.Visible = (StatusLabel.Text ~= "")
		if col then
			StatusLabel.TextColor3 = col
		end
	end

	-- Optional API Services List (inline below input when "Get Key" clicked)
	local ServicesHolder = nil
	local function buildServicesList()
		if not (KeyConfig.API and type(KeyConfig.API) == "table" and #KeyConfig.API > 0) then
			return
		end
		ServicesHolder = New("Frame", {
			Name = "ClassicServicesList",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Visible = false,
			LayoutOrder = 6,
			Parent = KeyCard,
		}, {
			New("UIListLayout", {
				FillDirection = "Vertical",
				Padding = UDim.new(0, 4),
				SortOrder = "LayoutOrder",
			}),
		})

		for idx, item in next, KeyConfig.API do
			local serviceDef = WindUI and WindUI.Services and WindUI.Services[item.Type]
			if serviceDef then
				local args = {}
				for _, argName in next, serviceDef.Args do
					table.insert(args, item[argName])
				end
				local serviceInstance = serviceDef.New(table.unpack(args))
				serviceInstance.Type = item.Type
				table.insert(Services, serviceInstance)

				local providerTitle = tostring(item.Title or serviceDef.Name or item.Type or "Key Provider")
				local rowBtn = New("TextButton", {
					Name = "Provider_" .. tostring(idx),
					Size = UDim2.new(1, 0, 0, 28),
					BackgroundTransparency = 0.88,
					BorderSizePixel = 0,
					Text = "Get Key — " .. providerTitle,
					TextSize = 11,
					TextTransparency = 0.14,
					FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
					AutoButtonColor = false,
					LayoutOrder = idx,
					ThemeTag = {
						BackgroundColor3 = "Text",
						TextColor3 = "Text",
					},
					Parent = ServicesHolder,
				}, {
					New("UICorner", { CornerRadius = UDim.new(0, 99) }),
				})
				track(rowBtn.MouseButton1Click, function()
					if serviceInstance.Copy then
						pcall(serviceInstance.Copy)
					end
					showStatus("Copied " .. providerTitle .. " link to clipboard.", Color3.fromHex("#0A84FF"))
					ServicesHolder.Visible = false
					if WindUI and WindUI.Notify then
						WindUI:Notify({
							Title = providerTitle,
							Content = "Copied key link to clipboard.",
							Duration = 2.5,
						})
					end
				end)
			end
		end
	end
	buildServicesList()

	local function shakeInputPill()
		if destroyed or not InputPill or not InputPill.Parent then
			return
		end
		task.spawn(function()
			local offsets = { -8, 7, -5, 3, -2, 0 }
			for _, dx in ipairs(offsets) do
				if destroyed or not InputPill or not InputPill.Parent then
					return
				end
				InputPill.Position = UDim2.new(0, dx, 0, 0)
				task.wait(0.032)
			end
		end)
	end

	-- 4. Bottom Action Row
	local ButtonsRow = New("Frame", {
		Name = "ButtonsRow",
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		LayoutOrder = 7,
		Parent = KeyCard,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			HorizontalAlignment = "Right",
			Padding = UDim.new(0, 8),
			SortOrder = "LayoutOrder",
		}),
	})

	local btnW = math.floor((CARD_W - 32 - 8) / 2)
	local primaryCol = Creator.GetThemeProperty("Primary", Creator.Theme) or Color3.fromHex("#0A84FF")

	local function makeActionBtn(name, title, isPrimary, order, onClick)
		local btnStroke = not isPrimary and New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Color = light and Color3.fromHex("#D2D6E0") or Color3.fromHex("#FFFFFF"),
			Transparency = light and 0.25 or 0.85,
		}) or nil

		local btn = New("TextButton", {
			Name = name,
			Size = UDim2.fromOffset(btnW, 30),
			BackgroundColor3 = isPrimary and primaryCol or (light and Color3.fromHex("#F0F1F5") or Color3.fromHex("#2F3037")),
			BackgroundTransparency = isPrimary and 0.04 or 0.08,
			BorderSizePixel = 0,
			Text = title,
			TextSize = 12,
			TextColor3 = isPrimary and Color3.new(1, 1, 1) or (Creator.GetThemeProperty("Text", Creator.Theme) or Color3.new(1, 1, 1)),
			FontFace = Font.new(Creator.Font, isPrimary and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium),
			AutoButtonColor = false,
			LayoutOrder = order,
			Parent = ButtonsRow,
		}, {
			New("UICorner", { CornerRadius = UDim.new(0, 99) }),
			btnStroke,
		})
		if onClick then
			track(btn.MouseButton1Click, onClick)
		end
		return btn
	end

	local RightBtn
	local function handleSuccess(key)
		if resolved then
			return
		end
		if KeyConfig.SaveKey and writefile and Filename then
			pcall(writefile, (Config.Folder or "Temp") .. "/" .. tostring(Filename) .. ".key", tostring(key))
		end
		Tween(PillStroke, 0.16, { Color = Color3.fromHex("#30D158"), Transparency = 0.20 }):Play()
		if RightBtn then
			RightBtn.Text = "Unlocked"
			RightBtn.BackgroundColor3 = Color3.fromHex("#30D158")
		end
		showStatus("Key verified.", Color3.fromHex("#30D158"))
		task.delay(0.24, function()
			cleanupAndClose(true)
			task.delay(0.18, function()
				resolveResult(true)
			end)
		end)
	end

	local function handleFailure(message)
		showStatus(tostring(message or "Incorrect key. Please try again."), Color3.fromHex("#FF453A"))
		Tween(PillStroke, 0.12, { Color = Color3.fromHex("#FF453A"), Transparency = 0.18 }):Play()
		shakeInputPill()
	end

	local verifying = false
	local function submitKey()
		if verifying or resolved or destroyed then
			return
		end
		local key = tostring((KeyTextBox and KeyTextBox.Text ~= "" and KeyTextBox.Text) or EnteredKey or "")
		if key == "" then
			handleFailure("Please enter a key.")
			return
		end

		verifying = true
		showStatus("Verifying key...", Creator.GetThemeProperty("Text", Creator.Theme) or Color3.new(1, 1, 1))

		local validator = keyValidator or KeyConfig.KeyValidator
		if validator then
			local ok, validOrErr = pcall(validator, key)
			verifying = false
			if ok and validOrErr then
				handleSuccess(key)
			else
				handleFailure(not ok and validOrErr or "Invalid key.")
			end
		elseif not KeyConfig.API then
			verifying = false
			local expected = KeyConfig.Key
			local isKey = false
			if type(expected) == "table" then
				for _, candidate in next, expected do
					if tostring(candidate) == key then
						isKey = true
						break
					end
				end
			elseif expected ~= nil then
				isKey = (tostring(expected) == key)
			end

			if isKey then
				handleSuccess(key)
			else
				handleFailure("Incorrect key. Please try again.")
			end
		else
			local isSuccess, result
			for _, service in next, Services do
				local ok, success, res = pcall(service.Verify, key)
				if ok and success then
					isSuccess, result = true, res
					break
				end
				result = ok and res or success
			end
			verifying = false
			if isSuccess then
				handleSuccess(key)
			else
				handleFailure(result or "Key verification failed.")
			end
		end
	end

	local LeftBtn
	if KeyConfig.URL then
		LeftBtn = makeActionBtn("GetKeyBtn", KeyConfig.GetKeyTitle or "Get Key", false, 1, function()
			pcall(function()
				if setclipboard then
					setclipboard(tostring(KeyConfig.URL))
				elseif toclipboard then
					toclipboard(tostring(KeyConfig.URL))
				end
			end)
			showStatus("Key link copied to clipboard.", primaryCol)
			if WindUI and WindUI.Notify then
				WindUI:Notify({
					Title = hubTitle,
					Content = "Copied key link to clipboard.",
					Duration = 2.5,
				})
			end
		end)
	elseif ServicesHolder then
		LeftBtn = makeActionBtn("GetKeyBtn", KeyConfig.GetKeyTitle or "Get Key", false, 1, function()
			ServicesHolder.Visible = not ServicesHolder.Visible
		end)
	else
		LeftBtn = makeActionBtn("CancelBtn", KeyConfig.CancelTitle or "Cancel", false, 1, function()
			cleanupAndClose(false)
			resolveResult(false)
		end)
	end

	RightBtn = makeActionBtn("SubmitKeyBtn", KeyConfig.SubmitTitle or "Verify Key", true, 2, submitKey)

	track(KeyTextBox.FocusLost, function(enterPressed)
		if enterPressed then
			submitKey()
		end
	end)

	Tween(Backdrop, 0.20, { BackgroundTransparency = 0.52 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	Tween(CardShadow, 0.22, { ImageTransparency = light and 0.78 or 0.54 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	Tween(CardHost, 0.22, { Position = UDim2.new(0.5, 0, 0.5, 0) }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
	Tween(CardScale, 0.22, { Scale = targetScale }, Enum.EasingStyle.Back, Enum.EasingDirection.Out):Play()

	return {
		KeySystemType = "Classic",
		Backdrop = Backdrop,
		Card = KeyCard,
		InputPill = InputPill,
		InputBox = KeyTextBox,
		LeftButton = LeftBtn,
		RightButton = RightBtn,
		StatusLabel = StatusLabel,
		Submit = submitKey,
		Close = function()
			cleanupAndClose(false)
			resolveResult(false)
		end,
	}
end

return KeySystemClassic
