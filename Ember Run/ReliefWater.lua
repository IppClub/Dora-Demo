local D = require("Dora")

local ReliefWater = {}
local frameCount, frameRate = 12, 20

function ReliefWater.preload()
	local paths = {}
	for index = 0, frameCount-1 do
		paths[#paths+1] = ("Art/Facility/ReliefWater/Flow-%02d.dds"):format(index)
	end
	return paths
end

function ReliefWater.new(left, right, leftTint, rightTint)
	local leftWater, rightWater = left:getMaterial(0), right:getMaterial(0)
	leftWater.baseColor = D.Color(leftTint or 0xffa0ddff)
	rightWater.baseColor = D.Color(rightTint or 0xffffba91)

	local frames = {}
	for index, file in ipairs(ReliefWater.preload()) do
		local texture = D.Content:exist(file) and D.Texture2D(file)
		if not texture then return function() end end
		frames[index] = texture
	end

	local lastLeft, lastRight
	return function(clock, calm)
		if not left.visible and not right.visible then return end
		local frame = calm and 1 or (1+math.floor(clock*frameRate)%frameCount)
		local other = calm and frame or (1+(frame+4)%frameCount)
		if frame ~= lastLeft then
			leftWater:setBaseColorTexture(frames[frame])
			lastLeft = frame
		end
		if other ~= lastRight then
			rightWater:setBaseColorTexture(frames[other])
			lastRight = other
		end
	end
end

return ReliefWater
