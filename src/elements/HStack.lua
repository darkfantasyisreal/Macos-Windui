local Creator = require("../modules/Creator")
local New = Creator.New

local Element = {}

function Element:New(Config)
	local HStackModule = {
		__type = "HStack",
		AutoSpace = Config.AutoSpace or false,
		Elements = {},
		ElementFrame = nil,
	}

	local HStackFrame = New("Frame", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
		AutomaticSize = "None",
		Parent = Config.Parent,
	}, {
		New("UIListLayout", {
			FillDirection = "Horizontal",
			HorizontalAlignment = "Center",
			VerticalAlignment = "Top",
			Padding = UDim.new(0, Config.Tab and Config.Tab.Gap or (Config.Window.NewElements and 1 or 6)),
		}),
	})

	HStackModule.ElementFrame = HStackFrame

	local syncing = false
	local watchedFrames = {}

	local function getElementHeight(el)
		if el._ElementWrapper and el._ElementWrapper._NaturalHeight then
			return el._ElementWrapper._NaturalHeight
		end
		if el.ElementFrame then
			if el.ElementFrame.Size.Y.Offset > 0 then
				return el.ElementFrame.Size.Y.Offset
			end
			local scale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or 1, 0.1)
			if el.ElementFrame.AbsoluteSize.Y > 0 then
				return math.ceil(el.ElementFrame.AbsoluteSize.Y / scale)
			end
		end
		return 44
	end

	local function syncRowLayout()
		if syncing or not HStackFrame or not HStackFrame.Parent then
			return
		end
		syncing = true

		local Gap = Config.Tab and Config.Tab.Gap or (Config.Window.NewElements and 1 or 6)
		local StretchableElements = {}
		local TotalFixedWidth = 0

		for _, el in next, HStackModule.Elements do
			if el.__type == "Space" then
				TotalFixedWidth = TotalFixedWidth + (el.ElementFrame and el.ElementFrame.Size.X.Offset or 6)
			elseif el.__type == "Divider" then
				TotalFixedWidth = TotalFixedWidth + (el.ElementFrame and el.ElementFrame.Size.X.Offset or 1)
			else
				table.insert(StretchableElements, el)
			end
		end

		local StretchCount = #StretchableElements
		if StretchCount == 0 then
			syncing = false
			return
		end

		local ElementWidthScale = 1 / StretchCount
		local TotalGapWidth = Gap * (StretchCount - 1)
		local TotalOffset = -(TotalGapWidth + TotalFixedWidth)
		local BaseOffset = math.floor(TotalOffset / StretchCount)
		local Remainder = TotalOffset - (BaseOffset * StretchCount)

		local maxRowH = 0
		for _, el in next, StretchableElements do
			local h = getElementHeight(el)
			if h > maxRowH then
				maxRowH = h
			end
		end
		maxRowH = math.max(maxRowH, 28)

		for i, el in next, StretchableElements do
			local Offset = BaseOffset
			if i <= math.abs(Remainder) then
				Offset = Offset - 1
			end

			if el.ElementFrame then
				if el._ElementWrapper then
					el.ElementFrame.Size = UDim2.new(ElementWidthScale, Offset, 0, maxRowH)
				else
					el.ElementFrame.Size = UDim2.new(
						ElementWidthScale,
						Offset,
						el.ElementFrame.Size.Y.Scale,
						el.ElementFrame.Size.Y.Offset
					)
				end
			end
		end

		HStackFrame.Size = UDim2.new(1, 0, 0, maxRowH)
		syncing = false
	end

	HStackModule._SyncRowHeight = syncRowLayout

	local ElementsModule = Config.ElementsModule
	ElementsModule.Load(
		HStackModule,
		HStackFrame,
		ElementsModule.Elements,
		Config.Window,
		Config.WindUI,
		function(CurrentElement)
			if CurrentElement and CurrentElement.ElementFrame and not watchedFrames[CurrentElement.ElementFrame] then
				watchedFrames[CurrentElement.ElementFrame] = true
				Creator.AddSignal(CurrentElement.ElementFrame:GetPropertyChangedSignal("Size"), syncRowLayout)
			end
			syncRowLayout()
			task.defer(syncRowLayout)
		end,
		ElementsModule,
		Config.UIScale,
		Config.Tab
	)

	if HStackModule.AutoSpace then
		for name in next, ElementsModule.Elements do
			if name ~= "Space" and name ~= "Divider" then
				local original = HStackModule[name]
				HStackModule[name] = function(self, config)
					if #HStackModule.Elements > 0 then
						HStackModule:Space()
					end
					return original(self, config)
				end
			end
		end
	end

	return HStackModule.__type, HStackModule
end

return Element
