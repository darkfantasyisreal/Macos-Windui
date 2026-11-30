local UserInputService = game:GetService("UserInputService")
local Tooltip = {}

local Creator = require("../../modules/Creator")
local New = Creator.New
local Tween = Creator.Tween


function Tooltip.New(Title, Parent, IsArrow, ColorType, Size, IsTextWrap)
    local TooltipModule = {
        Container = nil,
        TooltipSize = 13,
        
        TooltipArrowSizeX = Size == "Small" and 14 or 18,
        TooltipArrowSizeY = Size == "Small" and 5 or 7,
        
        PaddingX = Size == "Small" and 10 or 12,
        PaddingY = Size == "Small" and 5 or 7,
        
        Radius = 8,
        
        TitleFrame = nil,
    }
    
    ColorType = ColorType or ""
    IsTextWrap = IsTextWrap ~= false
    
    local TooltipTitle = New("TextLabel", {
        AutomaticSize = "XY",
        TextWrapped = IsTextWrap,
        BackgroundTransparency = 1,
        FontFace = Font.new(Creator.Font, Enum.FontWeight.Medium),
        Text = Title,
        TextSize = Size == "Small" and 12 or 13,
        TextTransparency = 1,
        ThemeTag = {
            TextColor3 = "Tooltip" .. ColorType .. "Text",
        }
    })
    
    TooltipModule.TitleFrame = TooltipTitle
    
    local UIScale = New("UIScale", {
        Scale = 0.92
    })
    
    local Container = New("Frame", {
        AnchorPoint = Vector2.new(0.5, 0),
        AutomaticSize = "XY",
        BackgroundTransparency = 1,
        Parent = Parent,
        Visible = false
    }, {
        New("UISizeConstraint", {
            MaxSize = Vector2.new(360, math.huge)
        }),
        New("Frame", {
            AutomaticSize = "XY",
            BackgroundTransparency = 1,
            LayoutOrder = 99,
            Visible = IsArrow,
            Name = "Arrow",
        }, {
            New("ImageLabel", {
                Size = UDim2.new(0, TooltipModule.TooltipArrowSizeX, 0, TooltipModule.TooltipArrowSizeY),
                BackgroundTransparency = 1,
                Image = "rbxassetid://105854070513330",
                ImageTransparency = 1,
                ThemeTag = {
                    ImageColor3 = "Tooltip" .. ColorType,
                },
            }),
        }),
        Creator.NewRoundFrame(TooltipModule.Radius, "Squircle", {
            AutomaticSize = "XY",
            ThemeTag = {
                ImageColor3 = "Tooltip" .. ColorType,
            },
            ImageTransparency = 1,
            Name = "Background",
        }, {
            Creator.NewRoundFrame(TooltipModule.Radius, "Squircle-Outline", {
                Name = "Border",
                Size = UDim2.new(1, 0, 1, 0),
                ThemeTag = {
                    ImageColor3 = "WindowBorder",
                },
                ImageTransparency = 1,
            }),
            New("Frame", {
                AutomaticSize = "XY",
                BackgroundTransparency = 1,
            }, {
                New("UICorner", {
                    CornerRadius = UDim.new(0, TooltipModule.Radius),
                }),
                New("UIListLayout", {
                    Padding = UDim.new(0, 8),
                    FillDirection = "Horizontal",
                    VerticalAlignment = "Center"
                }),
                TooltipTitle,
                New("UIPadding", {
                    PaddingTop = UDim.new(0, TooltipModule.PaddingY),
                    PaddingLeft = UDim.new(0, TooltipModule.PaddingX),
                    PaddingRight = UDim.new(0, TooltipModule.PaddingX),
                    PaddingBottom = UDim.new(0, TooltipModule.PaddingY),
                }),
            })
        }),
        UIScale,
        New("UIListLayout", {
            Padding = UDim.new(0, 0),
            FillDirection = "Vertical",
            VerticalAlignment = "Center",
            HorizontalAlignment = "Center",
        }),
    })
    TooltipModule.Container = Container

    local closeToken = 0
    
    function TooltipModule:Open()
        if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
            return
        end
        closeToken += 1
        Container.Visible = true
        
        Tween(Container.Background, 0.16, { ImageTransparency = 0.04 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
        Tween(Container.Background.Border, 0.16, { ImageTransparency = 0.8 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
        Tween(Container.Arrow.ImageLabel, 0.16, { ImageTransparency = 0.04 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
        Tween(TooltipTitle, 0.16, { TextTransparency = 0 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
        Tween(UIScale, 0.18, { Scale = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
    end
    
    function TooltipModule:Close(IsDestroy)
        closeToken += 1
        local token = closeToken

        Tween(Container.Background, 0.2, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
        Tween(Container.Background.Border, 0.2, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
        Tween(Container.Arrow.ImageLabel, 0.16, { ImageTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
        Tween(TooltipTitle, 0.2, { TextTransparency = 1 }, Enum.EasingStyle.Quint, Enum.EasingDirection.Out):Play()
        Tween(UIScale, 0.22, { Scale = 0.92 }, Enum.EasingStyle.Quint, Enum.EasingDirection.In):Play()
        
        IsDestroy = IsDestroy ~= false
        task.delay(0.24, function()
            if token ~= closeToken then
                return
            end
            if Container and Container.Parent then
                Container.Visible = false
                if IsDestroy then
                    Container:Destroy()
                end
            end
        end)
    end
    
    return TooltipModule
end



return Tooltip