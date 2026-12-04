local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local Element = {}

function Element:New(Config)
	local Values = Config.Values or { "A", "B" }
	local Segmented = {
		__type = "Segmented",
		Title = Creator.NormalizeDisplayValue(Config.Title, "Segmented"),
		Desc = Config.Desc ~= nil and Creator.NormalizeDisplayValue(Config.Desc, "") or nil,
		Values = Values,
		Value = Config.Value ~= nil and Config.Value or Values[1],
		Locked = Config.Locked or false,
		LockedTitle = Config.LockedTitle,
		Callback = Config.Callback or function() end,
		Width = Config.Width or 180,
		UIElements = {},
	}

	local CanCallback = not Segmented.Locked
	local useStacked = Config.Stacked == true
		or (Config.Stacked ~= false and (#Values >= 4 or (Segmented.Desc ~= nil and #Values >= 3)))

	local function calcInlineWidth(vals)
		if Config.Width then
			return math.clamp(Config.Width, 96, 280)
		end
		local count = math.max(#(vals or {}), 1)
		local maxLen = 0
		for _, v in ipairs(vals or {}) do
			local lbl = Creator.NormalizeDisplayValue(v, "")
			if #lbl > maxLen then
				maxLen = #lbl
			end
		end
		local scale = math.clamp((Creator.GetLiveScale and Creator.GetLiveScale()) or Creator.UIScale or 1, 0.5, 1.5)
		local minVisualW = (maxLen >= 6 or count >= 3) and 184 or 116
		local perSegVisual = math.clamp(math.ceil(maxLen * 7.4) + 18, 56, 118)
		local perSeg = math.ceil(perSegVisual / scale)
		local minLogicalW = math.ceil(minVisualW / scale)
		return math.clamp(math.max(count * perSeg, minLogicalW), 116, 296)
	end

	local inlineW = calcInlineWidth(Values)

	Segmented.SegmentedFrame = require("../components/window/Element")({
		Title = Segmented.Title,
		Desc = Segmented.Desc,
		Parent = Config.Parent,
		TextOffset = useStacked and 0 or (inlineW + 6),
		Hover = false,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = Segmented,
		ParentConfig = Config,
		Tags = Config.Tags,
	})

	local radius = 7
	local thumbRadius = 5

	local initWin11 = Config.Window and Config.Window.IsWindows11 == true
	local ThumbCorner = New("UICorner", { CornerRadius = UDim.new(0, initWin11 and 3 or thumbRadius) })
	local Thumb = New("Frame", {
		Name = "Thumb",
		Size = UDim2.new(0.5, 0, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BorderSizePixel = 0,
		Visible = false,
		ThemeTag = {
			BackgroundColor3 = "SegmentedThumb",
			BackgroundTransparency = "SegmentedThumbTransparency",
		},
	}, {
		ThumbCorner,
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			ThemeTag = {
				Color = "SegmentedThumbBorder",
				Transparency = "SegmentedThumbBorderTransparency",
			},
		}),
	})

	local ButtonsContainer = New("Frame", {
		Name = "Buttons",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 2,
	})

	local HolderCorner = New("UICorner", { CornerRadius = UDim.new(0, initWin11 and 5 or radius) })
	local Holder = New("Frame", {
		Name = "MacSegmented",
		Size = useStacked and UDim2.new(1, 0, 0, 26) or UDim2.new(0, inlineW, 0, 26),
		Position = useStacked and UDim2.new(0, 0, 0, 0) or UDim2.new(1, 0, 0.5, 0),
		AnchorPoint = useStacked and Vector2.new(0, 0) or Vector2.new(1, 0.5),
		BorderSizePixel = 0,
		LayoutOrder = 2,
		ThemeTag = {
			BackgroundColor3 = "SegmentedTrack",
			BackgroundTransparency = "SegmentedTrackTransparency",
		},
		Parent = useStacked and Segmented.SegmentedFrame.UIElements.Container
			or (Segmented.SegmentedFrame.UIElements.Content or Segmented.SegmentedFrame.UIElements.Main),
	}, {
		HolderCorner,
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			ThemeTag = {
				Color = "ElementBorder",
				Transparency = "ElementBorderTransparency",
			},
		}),
		New("UIPadding", {
			PaddingTop = UDim.new(0, 2),
			PaddingBottom = UDim.new(0, 2),
			PaddingLeft = UDim.new(0, 2),
			PaddingRight = UDim.new(0, 2),
		}),
		Thumb,
		ButtonsContainer,
	})

	if Config.Window and Config.Window.OnStyleChanged then
		local unsubStyle = Config.Window:OnStyleChanged(function(st)
			local isW11 = (st == "Windows11")
			if HolderCorner and HolderCorner.Parent then
				HolderCorner.CornerRadius = UDim.new(0, isW11 and 5 or radius)
			end
			if ThumbCorner and ThumbCorner.Parent then
				ThumbCorner.CornerRadius = UDim.new(0, isW11 and 3 or thumbRadius)
			end
		end)
		Holder.Destroying:Once(function()
			if unsubStyle then
				pcall(unsubStyle)
				unsubStyle = nil
			end
		end)
	end

	Segmented.UIElements.Holder = Holder
	Segmented.UIElements.Thumb = Thumb

	local ButtonsByValue = {}
	local IndexByValue = {}
	local Dividers = {}

	local function renderSelection(instant)
		local count = math.max(#Segmented.Values, 1)
		local activeIdx = IndexByValue[Segmented.Value]

		if activeIdx then
			Thumb.Visible = true
			local targetSize = UDim2.new(1 / count, 0, 1, 0)
			local targetPos = UDim2.new((activeIdx - 1) / count, 0, 0, 0)
			if instant then
				Thumb.Size = targetSize
				Thumb.Position = targetPos
			else
				Tween(Thumb, 0.2, {
					Size = targetSize,
					Position = targetPos,
				}, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
			end
		else
			Thumb.Visible = false
		end

		for val, btn in pairs(ButtonsByValue) do
			local active = (val == Segmented.Value)
			local title = btn:FindFirstChild("Title")
			if title then
				title.FontFace = Font.new(Creator.Font, active and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium)
				if instant then
					title.TextTransparency = active and 0 or 0.35
				else
					Tween(title, 0.16, {
						TextTransparency = active and 0 or 0.35,
					}):Play()
				end
			end
		end

		for idx, div in pairs(Dividers) do
			local hideDivider = activeIdx ~= nil and (idx == activeIdx or idx == activeIdx - 1)
			local targetTrans = hideDivider and 1 or 0.84
			if instant then
				div.BackgroundTransparency = targetTrans
			else
				Tween(div, 0.14, { BackgroundTransparency = targetTrans }):Play()
			end
		end
	end

	local function syncInlineLayout()
		if useStacked or not Holder or not Holder.Parent then
			return
		end
		local newInlineW = calcInlineWidth(Segmented.Values)
		Holder.Size = UDim2.new(0, newInlineW, 0, 26)
		if Segmented.SegmentedFrame and Segmented.SegmentedFrame.SetTextOffset then
			Segmented.SegmentedFrame:SetTextOffset(newInlineW + 6)
		end
	end

	if not useStacked and Config.Window then
		local unsubAdapt = Config.Window.OnScreenAdaptChanged and Config.Window:OnScreenAdaptChanged(syncInlineLayout) or nil
		local unsubLayout = Config.Window.OnLayoutModeChanged and Config.Window:OnLayoutModeChanged(syncInlineLayout) or nil
		Holder.Destroying:Once(function()
			if type(unsubAdapt) == "function" then
				pcall(unsubAdapt)
			elseif type(unsubAdapt) == "table" and unsubAdapt.Disconnect then
				pcall(function() unsubAdapt:Disconnect() end)
			end
			if type(unsubLayout) == "function" then
				pcall(unsubLayout)
			elseif type(unsubLayout) == "table" and unsubLayout.Disconnect then
				pcall(function() unsubLayout:Disconnect() end)
			end
		end)
	end

	function Segmented:Refresh(newValues)
		Segmented.Values = newValues or {}
		for _, child in next, ButtonsContainer:GetChildren() do
			child:Destroy()
		end
		ButtonsByValue = {}
		IndexByValue = {}
		Dividers = {}

		local count = #Segmented.Values
		if count == 0 then
			Thumb.Visible = false
			return
		end

		syncInlineLayout()

		for idx, val in ipairs(Segmented.Values) do
			local labelText = Creator.NormalizeDisplayValue(val, "")
			local btnValue = typeof(val) == "table" and (val.Value ~= nil and val.Value or labelText) or val
			IndexByValue[btnValue] = idx

			local pill = New("TextButton", {
				Name = "Segment_" .. tostring(idx),
				Size = UDim2.new(1 / count, 0, 1, 0),
				Position = UDim2.new((idx - 1) / count, 0, 0, 0),
				BackgroundTransparency = 1,
				Text = "",
				AutoButtonColor = false,
				ZIndex = 3,
				Parent = ButtonsContainer,
			}, {
				New("TextLabel", {
					Name = "Title",
					Size = UDim2.new(1, -6, 1, 0),
					Position = UDim2.new(0.5, 0, 0.5, 0),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BackgroundTransparency = 1,
					Text = labelText,
					TextSize = 12,
					TextTruncate = "AtEnd",
					FontFace = Font.new(
						Creator.Font,
						(btnValue == Segmented.Value) and Enum.FontWeight.SemiBold or Enum.FontWeight.Medium
					),
					TextTransparency = (btnValue == Segmented.Value) and 0 or 0.35,
					ZIndex = 3,
					ThemeTag = {
						TextColor3 = "Text",
					},
				}),
			})

			if idx < count then
				local divider = New("Frame", {
					Name = "Divider_" .. tostring(idx),
					Size = UDim2.new(0, 1, 0, 12),
					Position = UDim2.new(idx / count, 0, 0.5, 0),
					AnchorPoint = Vector2.new(0.5, 0.5),
					BorderSizePixel = 0,
					BackgroundTransparency = 0.84,
					ZIndex = 2,
					ThemeTag = {
						BackgroundColor3 = "Text",
					},
					Parent = ButtonsContainer,
				})
				Dividers[idx] = divider
			end

			ButtonsByValue[btnValue] = pill

			Creator.AddSignal(pill.MouseButton1Click, function()
				if CanCallback then
					Segmented:Set(btnValue, true)
				end
			end)
		end
		renderSelection(true)
	end

	function Segmented:Set(val, fireCallback)
		if IndexByValue[val] == nil and typeof(val) == "table" then
			local norm = Creator.NormalizeDisplayValue(val, "")
			if norm ~= "" and IndexByValue[norm] ~= nil then
				val = norm
			end
		end
		if Segmented.Value ~= val then
			Segmented.Value = val
			renderSelection(false)
			if fireCallback ~= false then
				Creator.SafeCallback(Segmented.Callback, val)
			end
			if Config.Window and Config.Window.MarkConfigDirty then
				Config.Window:MarkConfigDirty(Segmented)
			end
		else
			renderSelection(false)
		end
	end

	function Segmented:Get()
		return Segmented.Value
	end

	function Segmented:Lock()
		Segmented.Locked = true
		CanCallback = false
		return Segmented.SegmentedFrame:Lock(Segmented.LockedTitle)
	end

	function Segmented:Unlock()
		Segmented.Locked = false
		CanCallback = true
		return Segmented.SegmentedFrame:Unlock()
	end

	Segmented:Refresh(Segmented.Values)

	if Segmented.Locked then
		Segmented:Lock()
	end

	return Segmented.__type, Segmented
end

return Element
