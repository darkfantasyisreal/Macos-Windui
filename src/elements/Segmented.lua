local Creator = require("../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local Element = {}

function Element:New(Config)
	local Values = Config.Values or { "A", "B" }
	local Segmented = {
		__type = "Segmented",
		Title = Config.Title or "Segmented",
		Desc = Config.Desc or nil,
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
			return math.clamp(Config.Width, 96, 220)
		end
		local count = math.max(#(vals or {}), 1)
		local maxLen = 0
		for _, v in ipairs(vals or {}) do
			local lbl = typeof(v) == "table" and tostring(v.Title or v[1] or "") or tostring(v)
			if #lbl > maxLen then
				maxLen = #lbl
			end
		end
		local perSeg = math.clamp(math.ceil(maxLen * 6.4) + 14, 52, 68)
		return math.clamp(count * perSeg, 108, 134)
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
		New("UICorner", { CornerRadius = UDim.new(0, thumbRadius) }),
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
		New("UICorner", { CornerRadius = UDim.new(0, radius) }),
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

		if not useStacked then
			local newInlineW = calcInlineWidth(Segmented.Values)
			Holder.Size = UDim2.new(0, newInlineW, 0, 26)
			if Segmented.SegmentedFrame and Segmented.SegmentedFrame.SetTextOffset then
				Segmented.SegmentedFrame:SetTextOffset(newInlineW + 6)
			end
		end

		for idx, val in ipairs(Segmented.Values) do
			local labelText = typeof(val) == "table" and tostring(val.Title or val[1]) or tostring(val)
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
					Size = UDim2.new(1, -8, 1, 0),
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
