local D = require("Dora")
local EngineFX = {}

-- Probe each material once. Older Dora userdata rejects unknown properties.
function EngineFX.emissive(material, initial)
	if not material then return function() end end
	local ok = pcall(function() material.emissiveIntensity = initial end)
	if not ok then return function() end end
	return function(intensity) material.emissiveIntensity = intensity end
end

function EngineFX.emissives(model, initial)
	local slots = {}
	for i = 0, model.materialCount-1 do
		slots[#slots+1] = EngineFX.emissive(model:getMaterial(i),initial)
	end
	return function(intensity)
		for _, set in ipairs(slots) do set(intensity) end
	end
end

function EngineFX.spot(parent, position, pitch, yaw, color, range, inner, outer, intensity)
	local ok,light = pcall(function()
		if not D.SpotLight3D then return end
		local spot = D.SpotLight3D()
		spot.position,spot.angleX,spot.angleY = position,pitch,yaw
		spot.color,spot.range,spot.innerAngle,spot.outerAngle = D.Color3(color),range,inner,outer
		spot.intensity = intensity
		parent:addChild(spot)
		return spot
	end)
	if ok then return light end
end

return EngineFX
