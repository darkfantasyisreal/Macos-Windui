local Creator = require("../modules/Creator")
local New = Creator.New

local Element = {}

local function ParseAspectRatio(aspectRatio)
    if type(aspectRatio) == "string" then
        local width, height = aspectRatio:match("(%d+):(%d+)")
        if width and height and tonumber(height) ~= 0 then
            return tonumber(width) / tonumber(height)
        end
    elseif type(aspectRatio) == "number" then
        return aspectRatio
    end
    return nil
end

function Element:New(Config)
    local ImageModule = {
        __type = "Image",
        Image = Config.Image or "",
        AspectRatio = Config.AspectRatio or "16:9",
        Radius = Config.Radius or Config.Window.ElementConfig.UICorner,
        UIElements = {},
    }

    local MainImage
    local aspectRatioConstraint

    local function build(image)
        local img = Creator.Image(
            image,
            image,
            ImageModule.Radius,
            Config.Window.Folder,
            "Image",
            false
        )
        if not img then
            return nil
        end
        img.Parent = Config.Parent
        img.Size = UDim2.new(1, 0, 0, 0)
        img.BackgroundTransparency = 1
        if Config.Index then
            img.LayoutOrder = Config.Index
        end

        local aspectRatio = ParseAspectRatio(ImageModule.AspectRatio)
        if aspectRatio then
            aspectRatioConstraint = New("UIAspectRatioConstraint", {
                Parent = img,
                AspectRatio = aspectRatio,
                AspectType = "ScaleWithParentSize",
                DominantAxis = "Width",
            })
        end
        return img
    end

    -- local MainImage = New("ImageLabel", {
    --     Parent = Config.Parent,
    --     Size = UDim2.new(1, 0, 0, 0),
    --     Image = ,
    --     BackgroundTransparency = 1,
    -- }, {
    --     New("UICorner", {
    --         CornerRadius = UDim.new(0,ImageModule.Radius)
    --     })
    -- })

    MainImage = build(ImageModule.Image)
    ImageModule.ElementFrame = MainImage
    ImageModule.UIElements.Main = MainImage

    function ImageModule:SetImage(image)
        ImageModule.Image = image or ""
        local layoutOrder = MainImage and MainImage.LayoutOrder
        if MainImage then
            MainImage:Destroy()
        end
        MainImage = build(ImageModule.Image)
        if MainImage and layoutOrder then
            MainImage.LayoutOrder = layoutOrder
        end
        ImageModule.ElementFrame = MainImage
        ImageModule.UIElements.Main = MainImage
        return ImageModule
    end

    function ImageModule:SetAspectRatio(ratio)
        ImageModule.AspectRatio = ratio
        local parsed = ParseAspectRatio(ratio)
        if aspectRatioConstraint and aspectRatioConstraint.Parent then
            if parsed then
                aspectRatioConstraint.AspectRatio = parsed
            else
                aspectRatioConstraint:Destroy()
                aspectRatioConstraint = nil
            end
        elseif parsed and MainImage then
            aspectRatioConstraint = New("UIAspectRatioConstraint", {
                Parent = MainImage,
                AspectRatio = parsed,
                AspectType = "ScaleWithParentSize",
                DominantAxis = "Width",
            })
        end
        return ImageModule
    end

    function ImageModule:Destroy()
        if MainImage then
            MainImage:Destroy()
            MainImage = nil
        end
    end

    return ImageModule.__type, ImageModule
end

return Element