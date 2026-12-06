local D = require("Dora")
local Route = require("Route")
local Vec3 = D.Vec3
local sin,cos,exp = math.sin,math.cos,math.exp

local function smooth(a,b,v)
	local t = math.max(0,math.min(1,(v-a)/(b-a)))
	return t*t*(3-2*t)
end

local function mix(a,b,f)
	return a+(b-a)*f
end

local function mixPoint(a,b,f)
	return Vec3(mix(a.x,b.x,f),mix(a.y,b.y,f),mix(a.z,b.z,f))
end

local function chase(s,x,vx,boost)
	return Route.point(s-11.8-2.7*boost,x*.90-vx*.055,4.60-.48*boost),
		Route.point(s+23+9*boost,x*.63+vx*.16,1.25)
end

local function hangar(clock,calm)
	local swing = calm and 0 or sin(clock*.22)*.27
	return Route.point(-10*cos(.46+swing),-10*sin(.46+swing),4.04+.47*swing),
		Route.point(3,-.63,2.0)
end

local Cinematics = {}
function Cinematics.new(camera)
	local shoulder,fov,roll = 0,44,0
	local view = D.View
	view.nearPlaneDistance,view.farPlaneDistance = .45,2600
	view.fieldOfView = fov
	local function update(g, dt, clock, boost, flightDistance, bank)
		local mode = g.mode == "pause" and g.previousMode or g.mode
		shoulder = mix(shoulder,g.x,1-exp(-dt*(g.calm and 24 or 12)))
		local eye,aim = chase(flightDistance,shoulder,g.vx,g.calm and 0 or boost)
		local lens = g.calm and 48 or (48+8.5*boost+2.7*g.pickupPulse+3.5*g.skimPulse)
		if mode == "title" or mode == "launch" then
			local startEye,startAim = hangar(clock,g.calm)
			if mode == "title" then
				eye,aim = startEye,startAim
				lens = 44
			else
				local f = smooth(.16,2.50,2.65-g.countdown)
				eye,aim = mixPoint(startEye,eye,f),mixPoint(startAim,aim,f)
				lens = mix(44,lens,f)
			end
		elseif mode == "run" and g.demo and not g.calm then
			-- The spectator cameras reveal the open course and the generator hall.
			-- Manual flight keeps a continuous chase camera through lane decisions.
			local s = flightDistance
			local pass = smooth(150,183,s)*(1-smooth(249,298,s))
			local reveal = smooth(1192,1230,s)*(1-smooth(1300,1360,s))
			local gallery = smooth(820,853,s)*(1-smooth(909,937,s))
			local weight = math.max(pass,reveal,gallery*.56)
			local side = reveal >= math.max(pass,gallery) and 1 or -1
			local sideEye = Route.point(s-7.3,g.x+side*5.8,3.55)
			local sideAim = Route.point(s+10,g.x-side*3.9,2.11)
			eye,aim = mixPoint(eye,sideEye,weight*.81),mixPoint(aim,sideAim,weight*.81)
			lens = mix(lens,45,weight*.6)
		elseif mode == "finish" then
			local f = g.calm and 0 or smooth(.15,2.35,g.endAge)
			local sweep = .38*smooth(.95,5.2,g.endAge)
			local outroEye = Route.point(flightDistance+3.5+5*sweep,g.x-9.4+2.5*sweep,3.66+1.1*sweep)
			local outroAim = Route.point(flightDistance+1.6,g.x-1.85,2.05)
			eye,aim = mixPoint(eye,outroEye,f),mixPoint(aim,outroAim,f)
			lens = mix(lens,42,f)
		elseif mode == "wreck" and not g.calm then
			local sweep = 1.48*smooth(.05,3.7,g.endAge)
			local f = smooth(0,1.10,g.endAge)
			local direction = g.x > 0 and -1 or 1
			local orbitEye = Route.point(flightDistance-10*cos(sweep),g.x+direction*10*sin(sweep),3.4+1.4*f)
			local orbitAim = Route.point(flightDistance+.4,g.x-.85,1.25)
			eye,aim = mixPoint(eye,orbitEye,f),mixPoint(aim,orbitAim,f)
			lens = mix(lens,43,f)
		end

		local shake = g.calm and 0 or (g.damageFlash^.8)*.36
		if shake > 0 then
			eye = Vec3(eye.x+sin(clock*86)*shake,eye.y+cos(clock*73)*shake,eye.z)
		end
		fov = mix(fov,lens,1-exp(-dt*5.3))
		if math.abs(view.fieldOfView-fov) > .015 then view.fieldOfView = fov end
		local rollTarget = mode == "run" and math.max(-2.5,math.min(2.5,bank*.14)) or 0
		roll = g.calm and 0 or mix(roll,rollTarget,1-exp(-dt*6))
		local dx,dz = aim.x-eye.x,aim.z-eye.z
		local inv = 1/math.max(.001,math.sqrt(dx*dx+dz*dz))
		local tilt = sin(math.rad(roll))*inv
		camera:lookAt(eye,aim,Vec3(-dz*tilt,cos(math.rad(roll)),dx*tilt))
		return eye
	end
	return update
end
return Cinematics
