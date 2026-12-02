return {
	Elements = {
		Paragraph = require("./Paragraph"),
		Button = require("./Button"),
		Toggle = require("./Toggle"),
		Slider = require("./Slider"),
		RangeSlider = require("./RangeSlider"),
		ProgressBar = require("./ProgressBar"),
		Keybind = require("./Keybind"),
		Input = require("./Input"),
		Dropdown = require("./Dropdown"),
		Segmented = require("./Segmented"),
		Code = require("./Code"),
		Console = require("./Console"),
		StatCard = require("./StatCard"),
		Colorpicker = require("./Colorpicker"),
		Section = require("./Section"),
		Divider = require("./Divider"),
		Space = require("./Space"),
		Image = require("./Image"),
		Group = require("./Group"),
		ControlBar = require("./ControlBar"),
		HStack = require("./HStack"),
		VStack = require("./VStack"),
		Viewport = require("./Viewport"),
		--Video       = require("./Video"),
	},
	Load = function(tbl, Container, Elements, Window, WindUI, OnElementCreateFunction, ElementsModule, UIScale, Tab)
		local function removeElementRef(list, target)
			if not list then
				return
			end
			for i = #list, 1, -1 do
				if list[i] == target then
					table.remove(list, i)
				end
			end
		end

		local function hasLinkedElements(list, owner)
			if not list then
				return false
			end
			for _, v in next, list do
				if v ~= nil and (not v._ParentTable or v._ParentTable == owner) and v.Linked == true then
					return true
				end
			end
			return false
		end

		for name, module in next, Elements do
			tbl[name] = function(self, config)
				config = config or {}
				config.Tab = Tab or tbl
				config.ParentType = tbl.__type
				config.ParentTable = tbl
				config.Index = #tbl.Elements + 1
				config.GlobalIndex = #Window.AllElements + 1
				config.Parent = Container
				config.Window = Window
				config.WindUI = WindUI
				config.UIScale = UIScale
				config.ElementsModule = ElementsModule

				local _elementInstance, content = module:New(config)
				if typeof(content) == "table" then
					content._ParentTable = tbl
					content._Tab = Tab or tbl
					if config.Linked ~= nil then
						content.Linked = config.Linked == true
					end
				end

				if config.Flag and typeof(config.Flag) == "string" and config.Flag ~= "" then
					content.Flag = config.Flag
					if WindUI and WindUI.Flags then
						WindUI.Flags[config.Flag] = content
					end

					if Window.CurrentConfig then
						Window.CurrentConfig:Register(config.Flag, content)

						if Window.PendingConfigData and Window.PendingConfigData[config.Flag] then
							local data = Window.PendingConfigData[config.Flag]

							local ConfigManager = Window.ConfigManager
							if ConfigManager and ConfigManager.Parser[data.__type] then
								task.defer(function()
									local success, err = pcall(function()
										ConfigManager.Parser[data.__type].Load(content, data)
									end)

									if success then
										Window.PendingConfigData[config.Flag] = nil
									else
										warn(
											"[ WindUI ] Failed to apply pending config for '"
												.. config.Flag
												.. "': "
												.. tostring(err)
										)
									end
								end)
							end
						end
					else
						Window.PendingFlags = Window.PendingFlags or {}
						Window.PendingFlags[config.Flag] = content
					end
				end

				local function cleanupElement(el)
					removeElementRef(Window.AllElements, el)
					removeElementRef(tbl.Elements, el)
					if Tab and Tab ~= tbl then
						removeElementRef(Tab.Elements, el)
					end
					if el.Flag then
						if WindUI and WindUI.Flags and WindUI.Flags[el.Flag] == el then
							WindUI.Flags[el.Flag] = nil
						end
						if Window.PendingFlags and Window.PendingFlags[el.Flag] == el then
							Window.PendingFlags[el.Flag] = nil
						end
						if Window.CurrentConfig and Window.CurrentConfig.Elements then
							Window.CurrentConfig.Elements[el.Flag] = nil
						end
					end
					local mode = Window and Window.LayoutMode
					if
						(mode ~= "Tahoe" and (Window.NewElements or mode == "NewForm"))
						or tbl.Linked == true
						or el.Linked == true
						or (mode == "Tahoe" and hasLinkedElements(tbl.Elements, tbl))
					then
						tbl:UpdateAllElementShapes(tbl)
					end
				end

				local frame
				for key, value in next, content do
					if typeof(value) == "table" and key ~= "ElementFrame" and key:match("Frame$") then
						frame = value
						break
					end
				end

				if frame then
					content.ElementFrame = frame.UIElements.Main
					content._ElementWrapper = frame
					function content:SetTitle(title)
						content.Title = title
						return frame.SetTitle and frame:SetTitle(title)
					end
					function content:SetDesc(desc)
						content.Desc = desc
						return frame.SetDesc and frame:SetDesc(desc)
					end
					function content:SetImage(image, size)
						return frame.SetImage and frame:SetImage(image, size)
					end
					function content:SetThumbnail(image, size)
						return frame.SetThumbnail and frame:SetThumbnail(image, size)
					end
					function content:Highlight()
						frame:Highlight()
					end
					local destroyed = false
					function content:Destroy()
						if destroyed then
							return
						end
						destroyed = true
						frame:Destroy()
						cleanupElement(content)
					end
				elseif typeof(content) == "table" and (type(content.Destroy) == "function" or content.ElementFrame ~= nil) then
					local origDestroy = type(content.Destroy) == "function" and content.Destroy or nil
					local destroyed = false
					function content:Destroy(...)
						if destroyed then
							return
						end
						destroyed = true
						if origDestroy then
							origDestroy(self, ...)
						elseif content.ElementFrame and content.ElementFrame.Destroy then
							content.ElementFrame:Destroy()
						end
						cleanupElement(content)
					end
				end

				table.insert(Window.AllElements, content)
				table.insert(tbl.Elements, content)
				if Tab and Tab ~= tbl then
					table.insert(Tab.Elements, content)
				end

				local mode = Window and Window.LayoutMode
				if (mode ~= "Tahoe" and (Window.NewElements or mode == "NewForm")) or tbl.Linked == true or config.Linked == true then
					tbl:UpdateAllElementShapes(tbl)
				end

				if OnElementCreateFunction then
					OnElementCreateFunction(content, tbl.Elements)
				end
				return content
			end
		end
		function tbl:UpdateAllElementShapes(bbb)
			for i, element in next, bbb.Elements do
				if element and (not element._ParentTable or element._ParentTable == bbb) then
					local frame
					for key, value in pairs(element) do
						if typeof(value) == "table" and key ~= "ElementFrame" and key:match("Frame$") then
							frame = value
							break
						end
					end

					if not frame and element.UpdateShape then
						frame = element
					end

					if frame then
						--print("idx changed : " .. i .. " " .. (element.Title or "not found"))
						frame.Index = i
						if frame.UpdateShape then
							--print(" .changed: " .. i)
							frame.UpdateShape(bbb)
						end
					end
				end
			end
		end
	end,
}
