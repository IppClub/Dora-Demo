local Vec3 = require("Dora").Vec3
local sin, cos, exp, sqrt = math.sin, math.cos, math.exp, math.sqrt

local Route = {length=1920, tunnelIn=610, tunnelOut=1180}

-- Keep this analytic centreline in sync with the Ember Run facility generator.
local function centre(s)
	return 70*(1-cos(s/215)) + 30*sin(s/121), 1.8*sin(s/123) + 9/(1+exp(-(s-1180)/58))
end

-- Shared portal blend so fog, light pools, weather and headlights agree.
function Route.atmosphere(s)
	local function smooth(t)
		t = math.max(0,math.min(1,t))
		return t*t*(3-2*t)
	end
	local enter = smooth((s-Route.tunnelIn+22)/44)
	local exit = smooth((s-Route.tunnelOut+22)/44)
	return enter*(1-exit),exit
end

function Route.frame(s)
	local x,y = centre(s)
	local slope = 70/215*sin(s/215) + 30/121*cos(s/121)
	local inv = 1/sqrt(1+slope*slope)
	return x,y,slope,inv
end

function Route.point(s, offset, height)
	local x,y,slope,inv = Route.frame(s)
	return Vec3(x+inv*offset, y+height, -s+inv*slope*offset)
end

function Route.yaw(s)
	local _,_,slope = Route.frame(s)
	return -math.deg(math.atan(slope))
end

function Route.place(node, s, offset, height, yaw)
	node.position = Route.point(s, offset, height)
	node.angleY = Route.yaw(s)+(yaw or 0)
	return node
end

return Route
