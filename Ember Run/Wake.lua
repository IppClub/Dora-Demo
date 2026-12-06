local D = require("Dora")
local Route = require("Route")
local Color, Vec3 = D.Color, D.Vec3
local Wake = {}

local poolSize = 4
local function clamp(x)
	return math.max(0, math.min(x, 1))
end

local function smooth(x)
	x = clamp(x)
	return x*x*(3-2*x)
end

local function tint(distance, boost)
	local tunnel = smooth((distance-Route.tunnelIn+18)/36)
		* smooth((Route.tunnelOut+18-distance)/36)
	local cool = .58*tunnel + .42*clamp(boost)
	local r, g, b = math.floor(211-40*cool), math.floor(226-9*cool), math.floor(230+11*cool)
	return (r << 16) | (g << 8) | b
end

local function newFan(scene)
	local node = assert(D.Model3D("Art/SlipSpray.glb"), "SlipSpray.glb")
	scene:addChild(node)
	node.visible = false
	return {node=node, material=assert(node:getMaterial(0), "SlipSpray material")}
end

function Wake.new(scene,excludeFromReflection)
	local fans = {}
	for i = 1, poolSize do
		fans[i] = {left=newFan(scene),right=newFan(scene)}
		excludeFromReflection(fans[i].left.node)
		excludeFromReflection(fans[i].right.node)
	end
	local cursor, cadence, previousDistance = 1, 0, nil
	local running = false

	local function clear()
		for _, fan in ipairs(fans) do
			fan.age = nil
			fan.left.node.visible, fan.right.node.visible = false, false
		end
		cadence, cursor = 0, 1
	end

	local function place(wake, side, fan, opacity, spread, throw)
		local t = fan.age / fan.lifetime
		local width = .58 + .48*t + .38*fan.energy
		local height = .57 + .26*t + .34*fan.energy
		local length = .76 + .42*fan.energy + .22*t
		local offset = fan.x + side*(1.58 + spread) - fan.drift * t*.032
		Route.place(wake.node, fan.distance - throw, offset, .13 + .18*t)
		wake.node.scale = Vec3(side*width,height,length)
		wake.material.baseColor = Color((opacity << 24) | fan.color)
		wake.node.visible = opacity > 0
	end

	local function update(g, dt, travel, boost)
		if g.calm or g.mode == "title" or g.mode == "launch" or g.mode == "wreck"
			or (previousDistance and travel < previousDistance-.01) then
			if running then clear() end
			running = false
			previousDistance = travel
			return
		end
		if dt <= 0 then return end
		running = true
		local step = previousDistance and travel - previousDistance or 0
		local energy = smooth((g.speed-18)/57)
		local hall = Route.atmosphere(travel)
		local spray = 1-.36*hall
		local skim = g.skimPulse or 0
		if g.mode == "run" and energy > 0 and step > 0 then
			cadence = cadence + dt
			local interval = .071 - .026*energy - .008*boost
			if cadence >= interval then
				cadence = cadence % interval
				local fan = fans[cursor]
				cursor = cursor % poolSize + 1
				fan.age = cadence
				fan.lifetime = .254 + .063*energy
				fan.energy, fan.drift = clamp(energy+.16*skim), g.vx
				fan.distance, fan.x = travel-1.56-cadence*g.speed, g.x-cadence*g.vx
				fan.strength = (.61 + .27*boost + .17*skim) * energy * spray
				fan.color = tint(travel, boost)
			end
		else
			cadence = 0
		end
		previousDistance = travel

		for _, fan in ipairs(fans) do
			if fan.age then
				local t = fan.age / fan.lifetime
				if t >= 1 then
					fan.age = nil
					fan.left.node.visible, fan.right.node.visible = false, false
				else
					local opacity = math.floor(255 * fan.strength * smooth(t*8) * (1-t)^1.5)
					local spread = t * (.49 + .55*fan.energy)
					local throw = t * (1.05 + .91*fan.energy)
					place(fan.left, -1, fan, opacity, spread, throw)
					place(fan.right, 1, fan, opacity, spread, throw)
					fan.age = fan.age+dt
				end
			end
		end
	end

	return {update=update}
end

return Wake
