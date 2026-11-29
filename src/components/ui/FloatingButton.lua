local FloatingButton = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

function FloatingButton.New(WindUI, Config)
	Config = Config or {}
	local state = Config.InitialState == true
	local toggleMode = Config.ToggleMode ~= false

	local obj = {
		Title = Config.Title or "Action",
		Icon = Config.Icon,
		State = state,
		Callback = Config.Callback or function() end,
		UIElements = {},
	}

	local iconFrame
	if obj.Icon and obj.Icon ~= "" then
		iconFrame = Creator.Image(
			obj.Icon,
			"FloatingBtn:" .. tostring(obj.Icon),
			0,
			(WindUI.Window and WindUI.Window.Folder) or "Temp",
			"FloatingButton",
			true,
			Config.IconThemed
		)
		iconFrame.Size = UDim2.new(0, 18, 0, 18)
		iconFrame.LayoutOrder = 1
	end

	local statusDot = New("Frame", {
		Size = UDim2.new(0, 8, 0, 8),
		BackgroundColor3 = state and (Config.OnColor or Color3.fromHex("#30D158"))
			or (Config.OffColor or Color3.fromHex("#8E8E93")),
		Visible = toggleMode,
		LayoutOrder = 0,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
	})

	local titleLabel = New("TextLabel", {
		Text = obj.Title,
		TextSize = 13,
		FontFace = Font.new(Creator.Font, Enum.FontWeight.SemiBold),
		BackgroundTransparency = 1,
		AutomaticSize = "XY",
		LayoutOrder = 2,
		ThemeTag = {
			TextColor3 = "Text",
		},
	})

	local contentLayout = New("UIListLayout", {
		FillDirection = "Horizontal",
		VerticalAlignment = "Center",
		HorizontalAlignment = "Center",
		SortOrder = "LayoutOrder",
		Padding = UDim.new(0, 7),
	})

	local contentPadding = New("UIPadding", {
		PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 14),
	})

	local function estimateWidth()
		local textW = math.ceil(#tostring(obj.Title or "") * 7.4)
		local dotW = toggleMode and (8 + 7) or 0
		local iconW = iconFrame and (18 + 7) or 0
		return math.max(56, textW + dotW + iconW + 26)
	end

	local container = New("Frame", {
		Name = "WindUI_FloatingButton",
		Position = Config.Position or UDim2.new(1, -92, 0.22, 0),
		AnchorPoint = Config.AnchorPoint or Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(estimateWidth(), 36),
		BackgroundTransparency = 1,
		Parent = Config.Parent or WindUI.ScreenGui,
		Active = true,
		ZIndex = 120,
	})

	New("ImageLabel", {
		Name = "Shadow",
		Size = UDim2.new(1, 22, 1, 22),
		Position = UDim2.new(0.5, 0, 0.5, 4),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Image = "rbxassetid://8992230677",
		ImageColor3 = Color3.new(0, 0, 0),
		ImageTransparency = 0.65,
		ScaleType = "Slice",
		SliceCenter = Rect.new(99, 99, 99, 99),
		ZIndex = 0,
		Parent = container,
	})

	local pill = New("TextButton", {
		Name = "Pill",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.new(0, 0, 0, 0),
		AnchorPoint = Vector2.new(0, 0),
		Text = "",
		AutoButtonColor = false,
		BorderSizePixel = 0,
		BackgroundTransparency = 0.06,
		ThemeTag = {
			BackgroundColor3 = "DialogBackground",
		},
		Parent = container,
		Active = true,
		ZIndex = 1,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(1, 0),
		}),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.78,
			ThemeTag = {
				Color = "WindowBorder",
			},
		}),
		New("Frame", {
			Name = "Content",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
		}, {
			contentLayout,
			contentPadding,
			statusDot,
			iconFrame,
			titleLabel,
		}),
	})

	local function syncPillWidth()
		if not container or not container.Parent then
			return
		end
		local contentW = contentLayout.AbsoluteContentSize.X
		local padX = contentPadding.PaddingLeft.Offset + contentPadding.PaddingRight.Offset
		local targetW = contentW > 0 and math.max(56, math.ceil(contentW + padX)) or estimateWidth()
		container.Size = UDim2.fromOffset(targetW, 36)
	end

	Creator.AddSignal(contentLayout:GetPropertyChangedSignal("AbsoluteContentSize"), syncPillWidth)
	Creator.AddSignal(titleLabel:GetPropertyChangedSignal("AbsoluteSize"), syncPillWidth)
	task.defer(syncPillWidth)

	obj.UIElements.Container = container
	obj.UIElements.Pill = pill

	local dragStartedPos = nil
	local movedDuringPress = false
	local dragModule
	if Config.Draggable ~= false then
		dragModule = Creator.Drag(container, { pill }, function(isDragging)
			if isDragging then
				dragStartedPos = container.Position
				movedDuringPress = false
			elseif dragStartedPos then
				local dx = container.Position.X.Offset - dragStartedPos.X.Offset
				local dy = container.Position.Y.Offset - dragStartedPos.Y.Offset
				movedDuringPress = (dx * dx + dy * dy) > 36
			end
		end)
	end

	local function applyVisual(newState)
		if not toggleMode then
			return
		end
		local onColor = Config.OnColor or Color3.fromHex("#30D158")
		local offColor = Config.OffColor or Color3.fromHex("#8E8E93")
		Tween(statusDot, 0.15, {
			BackgroundColor3 = newState and onColor or offColor,
		}):Play()
	end

	function obj:SetState(newState, fireCallback)
		obj.State = newState and true or false
		applyVisual(obj.State)
		if fireCallback then
			Creator.SafeCallback(obj.Callback, obj.State)
		end
	end

	function obj:SetTitle(newTitle)
		obj.Title = tostring(newTitle or "")
		titleLabel.Text = obj.Title
		syncPillWidth()
		task.defer(syncPillWidth)
	end

	function obj:SetVisible(visible)
		container.Visible = visible and true or false
	end

	function obj:Destroy()
		if dragModule and dragModule.Destroy then
			dragModule:Destroy()
		end
		if container then
			container:Destroy()
		end
		if WindUI.FloatingButtons then
			local idx = table.find(WindUI.FloatingButtons, obj)
			if idx then
				table.remove(WindUI.FloatingButtons, idx)
			end
		end
	end

	Creator.AddSignal(pill.MouseButton1Click, function()
		if movedDuringPress then
			movedDuringPress = false
			return
		end
		if toggleMode then
			obj:SetState(not obj.State, true)
		else
			Creator.SafeCallback(obj.Callback)
		end
	end)

	if WindUI.FloatingButtons then
		table.insert(WindUI.FloatingButtons, obj)
	end

	return obj
end

return FloatingButton
