local Creator = require("../modules/Creator")
local New = Creator.New

local Element = {}

local CreateButton = require("../components/ui/Button").New

function Element:New(ElementConfig)
	ElementConfig.Hover = false
	ElementConfig.TextOffset = 0
	ElementConfig.ParentConfig = ElementConfig
	ElementConfig.IsButtons = ElementConfig.Buttons and #ElementConfig.Buttons > 0 and true or false

	local ParagraphModule = {
		__type = "Paragraph",
		Title = ElementConfig.Title or "Paragraph",
		Desc = ElementConfig.Desc or nil,
		--Color = ElementConfig.Color,
		Locked = ElementConfig.Locked or false,
	}
	ElementConfig.ElementTable = ParagraphModule
	local Paragraph = require("../components/window/Element")(ElementConfig)

	ParagraphModule.ParagraphFrame = Paragraph
	if ElementConfig.Buttons and #ElementConfig.Buttons > 0 then
		local ButtonsContainer = New("Frame", {
			Size = UDim2.new(1, 0, 0, 0),
			BackgroundTransparency = 1,
			AutomaticSize = "Y",
			Parent = Paragraph.UIElements.Container,
		}, {
			New("UIListLayout", {
				Padding = UDim.new(0, 6),
				FillDirection = "Vertical",
			}),
		})

		local isMac = ElementConfig.Window and ElementConfig.Window.IsMacOS
		local btnHeight = isMac and 28 or 36
		local btnRadius = isMac and 7 or (ElementConfig.Window.NewElements and 999 or 10)
		for _, Button in next, ElementConfig.Buttons do
			local ButtonFrame = CreateButton(
				Button.Title,
				Button.Icon,
				Button.Callback,
				Button.Variant or (isMac and "Secondary" or "White"),
				ButtonsContainer,
				nil,
				nil,
				btnRadius
			)
			ButtonFrame.AutomaticSize = "None"
			ButtonFrame.Size = UDim2.new(1, 0, 0, btnHeight)
		end
	end

	return ParagraphModule.__type, ParagraphModule
end

return Element
