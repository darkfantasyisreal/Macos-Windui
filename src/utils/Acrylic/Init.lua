-- Credits: Fluent - Dawid

local cloneref = (cloneref or clonereference or function(instance) return instance end)


local Acrylic = {
	AcrylicBlur = require("./Blur"),
	--CreateAcrylic = require("./"),
	AcrylicPaint = require("./Paint"),
}

function Acrylic.init()
	local Lighting = cloneref(game:GetService("Lighting"))
	local Workspace = cloneref(game:GetService("Workspace"))

	local baseEffect = Instance.new("DepthOfFieldEffect")
	baseEffect.FarIntensity = 0
	baseEffect.InFocusRadius = 0.1
	baseEffect.NearIntensity = 1

	local depthOfFieldDefaults = {}

	function Acrylic.Enable()
		for object in pairs(depthOfFieldDefaults) do
			if object and object.Parent then
				object.Enabled = false
			end
		end
		if baseEffect then
			baseEffect.Parent = Lighting
		end
	end

	function Acrylic.Disable()
		for object, effect in pairs(depthOfFieldDefaults) do
			if object and object.Parent then
				object.Enabled = effect.enabled
			end
		end
		if baseEffect then
			baseEffect.Parent = nil
		end
	end

	function Acrylic.Cleanup()
		Acrylic.Disable()
		if baseEffect then
			baseEffect:Destroy()
			baseEffect = nil
		end
		if Acrylic.AcrylicBlur and Acrylic.AcrylicBlur.Cleanup then
			Acrylic.AcrylicBlur.Cleanup()
		end
	end

	local function registerDefaults()
		local function register(object)
			if object:IsA("DepthOfFieldEffect") and object ~= baseEffect then
				depthOfFieldDefaults[object] = { enabled = object.Enabled }
			end
		end

		for _, child in pairs(Lighting:GetChildren()) do
			register(child)
		end

		if Workspace.CurrentCamera then
			for _, child in pairs(Workspace.CurrentCamera:GetChildren()) do
				register(child)
			end
		end
	end

	registerDefaults()
	Acrylic.Enable()
end

return Acrylic
