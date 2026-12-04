local Creator = require("../modules/Creator")
local New = Creator.New

-- local Highlighter = require("../Highlighter")
local CodeComponent = require("../components/ui/Code")

local Element = {}

function Element:New(Config)
	local Code = {
		__type = "Code",
		Title = Config.Title,
		Code = Config.Code,
		CodeSize = Config.CodeSize or 18,
		Height = Config.Height,
		CodeTheme = Config.CodeTheme,
		Locked = false,
		CanCopied = Config.CanCopied ~= false,
		OnCopy = Config.OnCopy,

		Index = Config.Index,
	}

	local CanCallback = not Code.Locked

	-- Code.CodeFrame = require("../Components/Element")({
	--     Title = Code.Title,
	--     Desc = Code.Code,
	--     Parent = Config.Parent,
	--     TextOffset = 40,
	--     Hover = false,
	-- })

	-- Code.CodeFrame.UIElements.Main.Title.Desc:Destroy()

	local CodeElement = CodeComponent.New(Code, Config.Window, Config.Parent, function()
		if CanCallback then
			local NewTitle = Code.Title or "code"
			local success, result = pcall(function()
				if toclipboard then
					toclipboard(Code.Code)
				end
				if setclipboard then
					setclipboard(Code.Code)
				end

				if Code.OnCopy then
					Code.OnCopy()
				end
			end)
			if not success then
				Config.WindUI:Notify({
					Title = "Error",
					Content = "The " .. NewTitle .. " is not copied. Error: " .. result,
					Icon = "x",
					Duration = 5,
				})
			end
		end
	end, Config.WindUI.UIScale)

	function Code:SetCode(code)
		CodeElement.Set(code)
		Code.Code = code
	end

	function Code:Set(code)
		return Code:SetCode(code)
	end

	local function isLinked()
		return Config.Linked == true or (Config.ParentTable ~= nil and Config.ParentTable.Linked == true)
	end

	local disconnectLayout = nil
	local disconnectStyle = nil
	local destroyed = false

	function Code:Destroy()
		if destroyed then
			return
		end
		destroyed = true
		if disconnectLayout then
			disconnectLayout()
			disconnectLayout = nil
		end
		if disconnectStyle then
			disconnectStyle()
			disconnectStyle = nil
		end
		if CodeElement and CodeElement.CodeFrame then
			CodeElement.CodeFrame:Destroy()
		elseif CodeElement and CodeElement.Destroy then
			CodeElement.Destroy()
		end
	end

	function Code.UpdateShape(Tab)
		if destroyed or not CodeElement or not CodeElement.CodeFrame or not CodeElement.CodeFrame.Parent then
			return
		end
		if Config.ParentTable and Config.ParentTable ~= Tab then
			return
		end
		if Tab and Tab.Elements then
			for i, el in ipairs(Tab.Elements) do
				if el == Code or (el and el.ElementFrame == Code.ElementFrame) then
					Code.Index = i
					break
				end
			end
		end

		local cardR = (Config.Window and Config.Window.ElementsRadius)
			or ((Config.Window and Config.Window.IsWindows11) and 6 or 12)
		if CodeElement.CodeFrameModule and CodeElement.CodeFrameModule.SetRadius then
			CodeElement.CodeFrameModule:SetRadius(cardR)
		end
		if CodeElement.OutlineFrameModule and CodeElement.OutlineFrameModule.SetRadius then
			CodeElement.OutlineFrameModule:SetRadius(cardR)
		end
		if CodeElement.TopbarFrameModule and CodeElement.TopbarFrameModule.SetRadius then
			CodeElement.TopbarFrameModule:SetRadius(cardR)
		end

		local newShape = Creator:GetElementPosition(
			Tab.Elements,
			Code.Index,
			Config.ParentType == "HStack" or Config.ParentType == "Group"
		)

		if newShape and CodeElement.CodeFrameModule then
			CodeElement.CodeFrameModule:SetType(newShape)
			if CodeElement.TopbarFrameModule then
				local topbarShape = "Square"
				if newShape == "Squircle" or newShape == "Squircle-TL-TR" then
					topbarShape = "Squircle-TL-TR"
				elseif newShape == "SquircleH" or newShape == "SquircleH-TL-TR" then
					topbarShape = "SquircleH-TL-TR"
				end
				CodeElement.TopbarFrameModule:SetType(topbarShape)
			end
		end
	end

	local function refreshCodeShape()
		if destroyed then
			return
		end
		local targetTab = Config.ParentTable or Config.Tab
		if targetTab and targetTab.Elements and Code then
			Code.UpdateShape(targetTab)
		end
	end

	if Config.Window and Config.Window.OnLayoutModeChanged then
		disconnectLayout = Config.Window:OnLayoutModeChanged(refreshCodeShape)
	end
	if Config.Window and Config.Window.OnStyleChanged then
		disconnectStyle = Config.Window:OnStyleChanged(refreshCodeShape)
	end

	if CodeElement and CodeElement.CodeFrame and CodeElement.CodeFrame.Destroying then
		CodeElement.CodeFrame.Destroying:Once(function()
			if disconnectLayout then
				disconnectLayout()
				disconnectLayout = nil
			end
			if disconnectStyle then
				disconnectStyle()
				disconnectStyle = nil
			end
		end)
	end

	Code.UIElements = { Main = CodeElement.CodeFrame }
	Code.ElementFrame = CodeElement.CodeFrame

	return Code.__type, Code
end

return Element
