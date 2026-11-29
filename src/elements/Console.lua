local Creator = require("../modules/Creator")
local New = Creator.New

local Element = {}

local LEVEL_COLORS = {
	Success = "#30D158",
	Warn = "#FF9F0A",
	Error = "#FF453A",
}

local function escapeRichText(str)
	return (
		tostring(str)
			:gsub("&", "&amp;")
			:gsub("<", "&lt;")
			:gsub(">", "&gt;")
	)
end

function Element:New(Config)
	local Console = {
		__type = "Console",
		Title = Config.Title or "Console",
		Desc = Config.Desc or nil,
		Height = Config.Height or 160,
		MaxLines = Config.MaxLines or 200,
		AutoScroll = Config.AutoScroll ~= false,
		ShowControls = Config.ShowControls ~= false,
		Lines = {},
		UIElements = {},
	}

	local parentFrame = require("../components/window/Element")({
		Title = Console.Title,
		Desc = Console.Desc,
		Parent = Config.Parent,
		TextOffset = 0,
		Hover = false,
		Tab = Config.Tab,
		Index = Config.Index,
		Window = Config.Window,
		ElementTable = Console,
		ParentConfig = Config,
		Tags = Config.Tags,
		IsButtons = true,
	})
	Console.ConsoleFrame = parentFrame

	local radius = Config.Window.NewElements and 12 or 10
	local Scroll = New("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, Console.Height),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = "Y",
		ScrollingDirection = "Y",
		ScrollBarThickness = 3,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		New("UIPadding", {
			PaddingTop = UDim.new(0, 8),
			PaddingBottom = UDim.new(0, 8),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}),
	})

	local LogLabel = New("TextLabel", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = "Y",
		BackgroundTransparency = 1,
		TextXAlignment = "Left",
		TextYAlignment = "Top",
		TextWrapped = true,
		RichText = true,
		Font = Enum.Font.Code,
		TextSize = 12,
		Text = "",
		ThemeTag = {
			TextColor3 = "Text",
		},
		Parent = Scroll,
	})

	local BoxFrame = New("Frame", {
		Name = "ConsoleBox",
		Size = UDim2.new(1, 0, 0, Console.Height),
		BorderSizePixel = 0,
		ThemeTag = {
			BackgroundColor3 = "LabelBackground",
			BackgroundTransparency = "LabelBackgroundTransparency",
		},
		Parent = parentFrame.UIElements.Container,
	}, {
		New("UICorner", {
			CornerRadius = UDim.new(0, 9),
		}),
		New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			ThemeTag = {
				Color = "ElementBorder",
				Transparency = "ElementBorderTransparency",
			},
		}),
		Scroll,
	})

	if Console.ShowControls then
		local CreateButton = require("../components/ui/Button").New
		local ControlsRow = New("Frame", {
			Size = UDim2.new(1, 0, 0, 26),
			BackgroundTransparency = 1,
			Parent = parentFrame.UIElements.Container,
		}, {
			New("UIListLayout", {
				FillDirection = "Horizontal",
				Padding = UDim.new(0, 6),
				HorizontalAlignment = "Left",
			}),
		})
		local copyIcon = Creator.Icon("sfsymbols:documentOnDocument") and "sfsymbols:documentOnDocument" or "copy"
		local trashIcon = Creator.Icon("sfsymbols:trash") and "sfsymbols:trash" or "trash-2"

		local copyBtn = CreateButton("Copy Logs", copyIcon, function()
			Console:Copy()
		end, "Secondary", ControlsRow, nil, false, 6)
		copyBtn.Size = UDim2.new(0, 0, 1, 0)
		copyBtn.AutomaticSize = "X"

		local clearBtn = CreateButton("Clear", trashIcon, function()
			Console:Clear()
		end, "Tertiary", ControlsRow, nil, false, 6)
		clearBtn.Size = UDim2.new(0, 0, 1, 0)
		clearBtn.AutomaticSize = "X"
	end

	Console.UIElements.Box = BoxFrame
	Console.UIElements.LogLabel = LogLabel

	local function renderLines()
		local buf = {}
		for _, entry in ipairs(Console.Lines) do
			table.insert(buf, entry.rich)
		end
		LogLabel.Text = table.concat(buf, "\n")
		if Console.AutoScroll then
			task.defer(function()
				if Scroll and Scroll.Parent then
					local canvasY = Scroll.AbsoluteCanvasSize and Scroll.AbsoluteCanvasSize.Y or 0
					Scroll.CanvasPosition = Vector2.new(0, math.max(0, canvasY))
				end
			end)
		end
	end

	function Console:Log(message, level)
		level = level or "Info"
		local colorHex = LEVEL_COLORS[level]
		local stamp = os.date("%H:%M:%S")
		local plain = string.format("[%s] [%s] %s", stamp, level:upper(), tostring(message))
		local escaped = escapeRichText(plain)
		local rich = colorHex and string.format('<font color="%s">%s</font>', colorHex, escaped) or escaped

		table.insert(Console.Lines, { plain = plain, rich = rich })
		while #Console.Lines > Console.MaxLines do
			table.remove(Console.Lines, 1)
		end
		renderLines()
	end

	function Console:Info(msg)
		Console:Log(msg, "Info")
	end
	function Console:Success(msg)
		Console:Log(msg, "Success")
	end
	function Console:Warn(msg)
		Console:Log(msg, "Warn")
	end
	function Console:Error(msg)
		Console:Log(msg, "Error")
	end

	function Console:Clear()
		Console.Lines = {}
		renderLines()
	end

	function Console:GetText()
		local buf = {}
		for _, entry in ipairs(Console.Lines) do
			table.insert(buf, entry.plain)
		end
		return table.concat(buf, "\n")
	end

	function Console:Copy()
		local txt = Console:GetText()
		pcall(function()
			if setclipboard then
				setclipboard(txt)
			elseif toclipboard then
				toclipboard(txt)
			end
		end)
		return txt
	end

	return Console.__type, Console
end

return Element
