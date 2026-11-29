local Code = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween

local Highlighter = require("../../modules/Highlighter")

function Code.New(Code, Window, Parent, Callback, UIScale)
	local CodeModule = {
		Radius = Window.ElementConfig.UICorner,
		Padding = Window.NewElements and Window.ElementConfig.UIPadding + 4 or Window.ElementConfig.UIPadding,

		CodeFrame = nil,
	}

	local TextLabel = New("TextLabel", {
		Text = "",
		TextColor3 = Color3.fromHex("#CDD6F4"),
		TextTransparency = 0,
		TextSize = Code.CodeSize,
		TextWrapped = false,
		LineHeight = 1.15,
		RichText = true,
		TextXAlignment = "Left",
		Size = UDim2.new(0, 0, 0, 0),
		BackgroundTransparency = 1,
		AutomaticSize = "XY",
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, CodeModule.Padding + 3),
			PaddingLeft = UDim.new(0, CodeModule.Padding + 3),
			PaddingRight = UDim.new(0, CodeModule.Padding + 3),
			PaddingBottom = UDim.new(0, CodeModule.Padding + 3),
		}),
	})
	TextLabel.Font = "Code"

	local ScrollingFrame = New("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		AutomaticCanvasSize = Code.Height ~= nil and "XY" or "X",
		ScrollingDirection = Code.Height ~= nil and "XY" or "X",
		ElasticBehavior = "Never",
		CanvasSize = UDim2.new(0, 0, 0, 0),
		ScrollBarThickness = 0,
	}, {
		TextLabel,
	})

	local CopyIconData = Creator.Icon("sfsymbols:documentOnDocument") or Creator.Icon("copy")
	local CopyButton = Code.CanCopied
			and New("TextButton", {
				BackgroundTransparency = 1,
				Size = UDim2.new(0, 35, 0, 35),
				Position = UDim2.new(1, -CodeModule.Padding / 2, 0, CodeModule.Padding / 2),
				AnchorPoint = Vector2.new(1, 0),
				Visible = Callback and true or false,
			}, {
				Creator.NewRoundFrame(CodeModule.Radius - 4, "Squircle", {
					-- ThemeTag = {
					--     ImageColor3 = "Text",
					-- },
					ImageColor3 = Color3.fromHex("#ffffff"),
					ImageTransparency = 1, -- .95
					Size = UDim2.new(1, 0, 1, 0),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0.5, 0, 0.5, 0),
					Name = "Button",
				}, {
					New("UIScale", {
						Scale = 1, -- .9
					}),
					New("ImageLabel", {
						Image = CopyIconData and CopyIconData[1],
						ImageRectSize = CopyIconData and CopyIconData[2] and CopyIconData[2].ImageRectSize,
						ImageRectOffset = CopyIconData and CopyIconData[2] and CopyIconData[2].ImageRectPosition,
						BackgroundTransparency = 1,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.new(0.5, 0, 0.5, 0),
						Size = UDim2.new(0, 12, 0, 12),
						-- ThemeTag = {
						--     ImageColor3 = "Icon",
						-- },
						ImageColor3 = Color3.fromHex("#ffffff"),
						ImageTransparency = 0.1,
					}),
				}),
			})
		or nil

	local OutlineFrame, OutlineFrameModule = Creator.NewRoundFrame(CodeModule.Radius, "SquircleOutline", {
		Size = UDim2.new(1, 0, 1, 0),
		-- ThemeTag = {
		--     ImageColor3 = "Text"
		-- },
		ImageColor3 = Color3.fromHex("#ffffff"),
		ImageTransparency = 0.955,
		Visible = false,
	})

	local isMac = Window and Window.IsMacOS == true
	local headerHeight = isMac and 34 or (20 + (CodeModule.Padding * 2))

	local MacDots = isMac
			and New("Frame", {
				Name = "MacCodeDots",
				Size = UDim2.new(0, 38, 0, 10),
				BackgroundTransparency = 1,
				LayoutOrder = 0,
			}, {
				New("UIListLayout", {
					FillDirection = "Horizontal",
					VerticalAlignment = "Center",
					Padding = UDim.new(0, 6),
				}),
				New("Frame", {
					Size = UDim2.new(0, 8, 0, 8),
					BackgroundColor3 = Color3.fromHex("#FF5F57"),
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				New("Frame", {
					Size = UDim2.new(0, 8, 0, 8),
					BackgroundColor3 = Color3.fromHex("#FEBC2E"),
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
				New("Frame", {
					Size = UDim2.new(0, 8, 0, 8),
					BackgroundColor3 = Color3.fromHex("#28C840"),
					BorderSizePixel = 0,
				}, { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }),
			})
		or nil

	local titleWidthOffset = (CopyButton and (-20 - (CodeModule.Padding * 2)) or 0) - (MacDots and 50 or 0)

	local TopbarFrame, TopbarFrameModule = Creator.NewRoundFrame(CodeModule.Radius, "Squircle-TL-TR", {
		ImageColor3 = Color3.fromHex("#ffffff"),
		ImageTransparency = 0.96,
		Size = UDim2.new(1, 0, 0, headerHeight),
		Visible = Code.Title and true or false,
	}, {
		MacDots,
		New("TextLabel", {
			Text = Code.Title or "",
			TextColor3 = Color3.fromHex("#ffffff"),
			TextTransparency = 0.24,
			TextSize = isMac and 12 or 18,
			AutomaticSize = "Y",
			FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
			TextXAlignment = "Left",
			BackgroundTransparency = 1,
			TextTruncate = "AtEnd",
			LayoutOrder = 1,
			Size = UDim2.new(1, titleWidthOffset, 0, 0),
		}),
		New("UIPadding", {
			PaddingLeft = UDim.new(0, CodeModule.Padding + 3),
			PaddingRight = UDim.new(0, CodeModule.Padding + 3),
		}),
		New("UIListLayout", {
			Padding = UDim.new(0, math.min(CodeModule.Padding, 10)),
			FillDirection = "Horizontal",
			VerticalAlignment = "Center",
			SortOrder = "LayoutOrder",
		}),
	})

	local CodeFrame, CodeFrameModule = Creator.NewRoundFrame(CodeModule.Radius, "Squircle", {
		ImageColor3 = Color3.fromHex("#1B1B1F"),
		ImageTransparency = 0.035,
		Size = Code.Height ~= nil
				and UDim2.new(1, 0, Code.Height.Scale, Code.Height.Offset == 0 and -20 * 2 or Code.Height.Offset)
			or UDim2.new(1, 0, 0, (Code.Title and headerHeight or 0) + 40),
		AutomaticSize = "None",
		Parent = Parent,
	}, {
		OutlineFrame,
		New("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
		}, {
			TopbarFrame,
			ScrollingFrame,
			New("UIListLayout", {
				Padding = UDim.new(0, 0),
				FillDirection = "Vertical",
			}),
		}),
		CopyButton,
	}, nil, true)

	CodeModule.CodeFrame = CodeFrame
	CodeModule.CodeFrameModule = CodeFrameModule
	CodeModule.OutlineFrame = OutlineFrame
	CodeModule.OutlineFrameModule = OutlineFrameModule
	CodeModule.TopbarFrame = TopbarFrame
	CodeModule.TopbarFrameModule = TopbarFrameModule

	local function updateCodeHeight()
		if Code.Height ~= nil then
			ScrollingFrame.Size = UDim2.new(1, 0, 1, Code.Title ~= nil and -headerHeight or 0)
		else
			local liveScale = (Creator.GetLiveScale and Creator.GetLiveScale()) or math.max(Creator.UIScale or UIScale or 1, 0.1)
			local scrollH = math.max(24, math.ceil((TextLabel.TextBounds.Y / liveScale) + ((CodeModule.Padding + 3) * 2)))
			ScrollingFrame.Size = UDim2.new(1, 0, 0, scrollH)
			CodeFrame.Size = UDim2.new(1, 0, 0, (Code.Title ~= nil and headerHeight or 0) + scrollH)
		end
	end

	Creator.AddSignal(TextLabel:GetPropertyChangedSignal("TextBounds"), updateCodeHeight)
	task.defer(updateCodeHeight)

	function CodeModule.Set(code)
		TextLabel.Text = Highlighter.run(code or "", Code.CodeTheme)
	end

	function CodeModule.Destroy()
		if CodeFrame then
			CodeFrame:Destroy()
		end
		CodeModule = nil
	end

	CodeModule.Set(Code.Code)

	if CopyButton then
		Creator.AddSignal(CopyButton.InputBegan, function(Input: InputObject)
			if
				Input.UserInputType == Enum.UserInputType.MouseButton1
				or Input.UserInputType == Enum.UserInputType.Touch
			then
				Tween(CopyButton.Button, 0.05, { ImageTransparency = 0.95 }):Play()
				Tween(CopyButton.Button.UIScale, 0.05, { Scale = 0.9 }):Play()
			end
		end)
		Creator.AddSignal(CopyButton.InputEnded, function()
			Tween(CopyButton.Button, 0.08, { ImageTransparency = 1 }):Play()
			Tween(CopyButton.Button.UIScale, 0.08, { Scale = 1 }):Play()
		end)
		Creator.AddSignal(CopyButton.MouseButton1Click, function()
			if Callback then
				Creator.SafeCallback(Callback)
				local CheckIcon = Creator.Icon("sfsymbols:checkmark") or Creator.Icon("check")
				if CheckIcon and CopyButton and CopyButton.Parent then
					CopyButton.Button.ImageLabel.Image = CheckIcon[1]
					CopyButton.Button.ImageLabel.ImageRectSize = CheckIcon[2].ImageRectSize
					CopyButton.Button.ImageLabel.ImageRectOffset = CheckIcon[2].ImageRectPosition
				end

				task.delay(1, function()
					if not CopyButton or not CopyButton.Parent then
						return
					end
					local CopyIcon = Creator.Icon("sfsymbols:documentOnDocument") or Creator.Icon("copy")
					if CopyIcon then
						CopyButton.Button.ImageLabel.Image = CopyIcon[1]
						CopyButton.Button.ImageLabel.ImageRectSize = CopyIcon[2].ImageRectSize
						CopyButton.Button.ImageLabel.ImageRectOffset = CopyIcon[2].ImageRectPosition
					end
				end)
			end
		end)
	end

	return CodeModule
end

return Code
