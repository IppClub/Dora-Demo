local D = require("Dora")
local Route = require("Route")
local EngineFX = require("EngineFX")
local ReliefWater = require("ReliefWater")
local Vec3, Color3 = D.Vec3, D.Color3

local ReliefStation = {
	core = 1696,
	wheel = 1760,
	waterStart = 1718,
	waterStation = 1782,
	assets = {"PressureRing","Rotor","ReliefCollar","ReliefShutter","ReliefSignal","ReliefWater","ReliefWorks"},
}
ReliefStation.textures = ReliefWater.preload

local function ease(first,last,value)
	local t = math.max(0,math.min(1,(value-first)/(last-first)))
	return t*t*(3-2*t)
end

function ReliefStation.new(scene)
	local root = D.Node3D()
	scene:addChild(root)
	root.visible = false
	local function model(name, station, x, y, yaw)
		local node = assert(D.Model3D("Art/Facility/"..name..".glb"),name)
		root:addChild(node)
		return Route.place(node,station,x,y,yaw)
	end
	local wheel = ReliefStation.wheel
	local waterStation = ReliefStation.waterStation
	local beacon = D.PointLight3D()
	beacon.position = Route.point(wheel,0,9.6)
	beacon.range,beacon.intensity = 34,0
	root:addChild(beacon)
	local ring = model("PressureRing",wheel,0,7.6)
	local rotor = model("Rotor",wheel,0,7.6)
	local collar = model("ReliefCollar",wheel,0,7.6)
	ring.scale,rotor.scale,collar.scale = Vec3(.91,.91,.91),Vec3(.91,.91,.91),Vec3(.91,.91,.91)
	local works = assert(D.Model3D("Art/Facility/ReliefWorks.glb"),"ReliefWorks")
	root:addChild(works)
	local sides, curtains = {},{}
	for i, side in ipairs({-1,1}) do
		local curtain = model("ReliefWater",waterStation,side*23.7,-7.5)
		curtain.visible = false
		local signal = model("ReliefSignal",ReliefStation.core,side*15.47,.87)
		signal.visible = false
		sides[i] = {side=side,shutter=model("ReliefShutter",wheel-6,side*20.2,0),
			curtain=curtain,signal=signal,signalMaterial=signal:getMaterial(0),
			signalIntensity=EngineFX.emissive(signal:getMaterial(0),2.5)}
		curtains[i] = curtain
	end
	local updateWater = ReliefWater.new(curtains[1],curtains[2])
	local orange, cyan = Color3(0xff8c36),Color3(0x50deff)
	local shown, signalColor, slide, waterHeight, wasLinked = false,nil,nil,nil,false
	local function update(state,clock,vfx,dt)
		local s = state.distance
		local linked = state.reliefTime ~= nil
		if linked and not wasLinked and not state.calm then vfx.relief(wheel) end
		wasLinked = linked
		local active = s >= wheel-490 and s <= wheel+126
		if shown ~= active then
			shown,root.visible = active,active
		end
		if not shown then return end

		local age = linked and math.max(0,state.time-state.reliefTime) or 0
		local extraSpin = 630*(age-.17*(1-math.exp(-age/.17)))
		rotor.angleZ = (clock*12+extraSpin)%360
		collar.angleZ = (-clock*8-.73*extraSpin)%360
		local opening = linked and ease(ReliefStation.core+4,ReliefStation.waterStart+12,s) or 0
		local fall = state.reliefReleased and ease(ReliefStation.waterStart-1,ReliefStation.waterStart+20,s) or 0
		local height = fall*(1-ease(wheel+61,wheel+106,s))
		local warning = linked and 0 or ease(1642,1650,s)*(1-ease(ReliefStation.core-6,ReliefStation.core,s))
		local surge = linked and ease(ReliefStation.core,ReliefStation.core+4,s)
			*(1-ease(ReliefStation.waterStart+8,ReliefStation.waterStart+22,s)) or 0
		local strength = math.max(warning,surge)
		local lead = linked and ReliefStation.core+(wheel-ReliefStation.core)*ease(ReliefStation.core,ReliefStation.waterStart+12,s)
			or math.min(ReliefStation.core,s+27)
		local tint = linked and cyan or orange
		local pulse = state.calm and .70 or (.65 + .35*math.sin(clock*(linked and 10 or 6)))
		beacon.color = tint
		beacon.intensity = linked and (145+230*math.exp(-age*1.25))*pulse or (28+67*pulse)
		for _,item in ipairs(sides) do
			local side = item.side
			if opening ~= slide then
				Route.place(item.shutter,wheel-6,side*(20.2+7.3*opening),0)
			end
			if height ~= waterHeight then
				item.curtain.visible = height > .025
				if item.curtain.visible then
					local drop = 24.38*1.10
					item.curtain.scale = Vec3(1.12,height*1.10,1)
					Route.place(item.curtain,waterStation,side*23.7,-7.5+drop*(1-height))
				end
			end
			local signalVisible = strength > .025
			if item.signal.visible ~= signalVisible then item.signal.visible = signalVisible end
			if signalVisible then
				if tint ~= signalColor then item.signalMaterial.emissive = tint end
				item.signalIntensity(2.1+strength*pulse*(linked and 4.8 or 1.5))
				Route.place(item.signal,lead,side*15.47,.87)
				item.signal.scale = Vec3(strength,strength,.42+.72*strength)
			end
		end
		slide,waterHeight = opening,height
		if strength > .025 then signalColor = tint end
		if height > .025 then updateWater(clock,state.calm) end
		if not state.calm then vfx.falls(waterStation,height,dt) end
	end
	return update
end

return ReliefStation
