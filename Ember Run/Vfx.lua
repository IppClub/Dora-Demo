local D = require("Dora")
local Route = require("Route")
local Vec3, Color = D.Vec3, D.Color
local abs, floor, min, max = math.abs, math.floor, math.min, math.max

local Vfx = {}
local sides = {-1,1}
local zero = Vec3(0,0,0)
local cyan, cyanTail = Color(0xe06ceeff),Color(0x000e44ff)
local ringCyan, ringGold = Color(0x8899f5ff),Color(0x98ffdb74)
local ringBlue, ringAmber = Color(0x000e86ff),Color(0x00ff7219)
local hot, ember = Color(0xfffff0b8),Color(0x00ff4808)
local fresh, ice = Color(0xffd4ffff),Color(0x005aaaff)

local function particle(root, capacity, shape, config)
	local ok, node = pcall(function()
		local api = D.Particle3D
		local emitter = assert(api(capacity))
		emitter.emitting,emitter.worldSpace = false,true
		emitter.shape = assert(api[shape])
		for key,value in pairs(config) do emitter[key] = value end
		assert(type(emitter.clear) == "function" and type(emitter.emitAt) == "function")
		root:addChild(emitter)
		return emitter
	end)
	if ok then return node end
end

local function trail(aircraft, offset, vapor)
	local ok,node = pcall(function()
		local ribbon = assert(D.Trail3D(64))
		ribbon.position = offset
		ribbon.emitting,ribbon.additive = false,true
		ribbon.width,ribbon.endWidth = vapor and .16 or .30,vapor and .012 or .015
		ribbon.lifetime,ribbon.minDistance = vapor and .48 or .28,vapor and .20 or .18
		ribbon.color,ribbon.endColor = vapor and Color(0x00e7faff) or cyan,vapor and Color(0x008cbaff) or cyanTail
		ribbon.emissiveIntensity = vapor and 1.65 or 2.6
		assert(type(ribbon.clear) == "function")
		aircraft:addChild(ribbon)
		return ribbon
	end)
	if ok then return node end
end

local function motion(s, across, up, backwards)
	local _,_,slope,inv = Route.frame(s)
	return Vec3((across-slope*backwards)*inv,up,(across*slope+backwards)*inv)
end

function Vfx.new(scene, aircraft, excludeFromReflection)
	local root = D.Node3D()
	scene:addChild(root)
	excludeFromReflection(root)
	-- Ribbons inherit the aircraft's bank/pitch and its existing mirror exclusion.
	local trails, nozzles = {},{}
	local jetCount = 0
	for i,side in ipairs(sides) do
		nozzles[i] = Vec3(side*1.42,-.08,2.55)
		local ion = trail(aircraft,nozzles[i],false)
		local vapor = trail(aircraft,Vec3(side*2.85,.08,.95),true)
		if ion then jetCount = jetCount+1 end
		trails[i] = {ion=ion,vapor=vapor}
	end

	local rain = particle(root,420,"Streak",{
		rate=340,lifetime=.55,lifetimeVariance=.12,spawnBox=Vec3(26,11,42),
		velocity=Vec3(-6,-38,26),streakLength=1.65,startSize=.018,endSize=.010,
		startColor=Color(0x4acdeeff),endColor=Color(0x0088b8d8),emissiveIntensity=1.05,additive=true,
	})
	-- Native size/tint are read at draw time, not snapshotted per particle.
	-- Keep the four overlapping ring looks isolated within a 24-particle budget.
	local function ringPool(capacity, first, last, life, energy, gold)
		return particle(root,capacity,"Ring",{
			rate=0,lifetime=life,lifetimeVariance=0,startSize=first,endSize=last,
			velocityVariance=zero,gravity=zero,
			startColor=gold and ringGold or ringCyan,endColor=gold and ringAmber or ringBlue,
			emissiveIntensity=energy,additive=true,
		})
	end
	local rings = {
		boost=ringPool(12,1.8,4.6,.24,2.6),
		core=ringPool(6,1.8,12.5,.44,3.2),
		relief=ringPool(2,3.2,22.0,.62,3.8),
		skim=ringPool(4,1.6,8.0,.32,3.2,true),
	}
	local plasma = particle(root,140,"Streak",{
		rate=0,lifetime=.22,lifetimeVariance=.075,startSize=.030,endSize=.008,streakLength=1.15,
		velocityVariance=Vec3(1.8,1.1,3.2),startColor=fresh,endColor=ice,emissiveIntensity=3.2,additive=true,
	})
	local sparks = particle(root,220,"Streak",{
		rate=26,lifetime=.37,lifetimeVariance=.12,startSize=.07,endSize=.022,streakLength=1.1,
		velocityVariance=Vec3(10,9,12),gravity=Vec3(0,-22,0),
		startColor=hot,endColor=ember,emissiveIntensity=7.5,additive=true,
	})
	local skimSparks = sparks and particle(root,45,"Streak",{
		rate=0,lifetime=.30,lifetimeVariance=.075,startSize=.065,endSize=.018,streakLength=1.1,
		velocityVariance=Vec3(10,9,12),gravity=Vec3(0,-22,0),
		startColor=hot,endColor=ice,emissiveIntensity=7.5,additive=true,
	})
	-- One alpha-blended batch shares the hover spray and both relief outlets.
	local mist = particle(root,180,"Orb",{
		rate=0,lifetime=.46,lifetimeVariance=.11,startSize=.75,endSize=2.8,
		velocityVariance=Vec3(2.8,1.5,3.2),gravity=Vec3(0,-4,0),
		startColor=Color(0x52c8e2ee),endColor=Color(0x00a4c8d8),emissiveIntensity=1,additive=false,
	})

	local wasRain,wasWreck,wasCalm = false,false,false
	local boostTime, jetBudget, mistBudget, fallsBudget = 0,0,0,0
	local wasBoosting,lastVaporAlpha = false,-1
	local function clearTrails()
		for _,pair in ipairs(trails) do
			if pair.ion then pair.ion.emitting = false; pair.ion:clear() end
			if pair.vapor then pair.vapor.emitting = false; pair.vapor:clear() end
		end
	end

	local function stop(node)
		if node then node.emitting = false; node:clear() end
	end

	local function reset()
		clearTrails()
		stop(rain)
		for _,emitter in pairs(rings) do stop(emitter) end
		stop(plasma)
		stop(sparks)
		stop(skimSparks)
		stop(mist)
		wasRain,wasWreck,wasBoosting = false,false,false
		boostTime,jetBudget,mistBudget,fallsBudget = 0,0,0,0
	end

	local function ring(point, kind, s)
		local emitter = rings[kind]
		if not emitter then return end
		emitter.velocity = motion(s,0,0,kind == "boost" and -32 or -4)
		emitter:emitAt(point,1)
	end

	local sparkCounts = {hit=110,rail=55,skim=45,core=22}
	local function burst(kind, s, x, y)
		local point = Route.point(s,x,y)
		local cool = kind == "core" or kind == "skim"
		if cool then ring(point,kind,s) end
		local count = sparkCounts[kind]
		local emitter = cool and skimSparks or sparks
		if not emitter or not count then return end
		local rail = kind == "rail"
		emitter.velocity = motion(s,rail and (x > 0 and -12 or 12) or 0,rail and 5 or 8,rail and 18 or 13)
		emitter:emitAt(point,count)
	end

	-- Emit identical counts at both origins through one batch. Keep the fractional
	-- remainder so the requested rate doesn't depend on the display refresh.
	local function pairedBudget(budget, dt, rate)
		budget = budget + dt*rate*.5
		local count = floor(budget)
		return budget-count,count
	end

	local function falls(s, height, dt)
		if not mist or height <= .025 or dt <= 0 then fallsBudget = 0; return end
		local count
		fallsBudget,count = pairedBudget(fallsBudget,dt,38*height)
		if count == 0 then return end
		for _,side in ipairs(sides) do
			mist.velocity = motion(s,-side*4.5,2.2,1.5)
			mist:emitAt(Route.point(s,side*21.8,.5),count)
		end
	end

	local function update(g, dt, travel, boost)
		if g.calm then
			if not wasCalm then reset() end
			wasCalm = true
			return
		end
		wasCalm = false
		local flying = g.mode == "run"
		local paused = g.mode == "pause"
		local covered = travel >= Route.tunnelIn and travel <= Route.tunnelOut
		local raining = flying and not covered
		local wrecked = g.mode == "wreck"

		if rain then
			if raining then rain.position = Route.point(travel+26,g.x,7.5) end
			rain.emitting = raining
			if covered and wasRain then rain:clear() end
		end
		if not paused then wasRain = raining end

		local drawTrails = flying and dt > 0
		local opacity = floor(205*min(1,max(0,(g.speed-22)/48)) *
			min(1,.36 + abs(g.vx)/18 + .55*boost))
		local vaporColor = opacity ~= lastVaporAlpha and Color((opacity << 24) | 0xe7faff)
		for _,pair in ipairs(trails) do
			if pair.ion then
				pair.ion.emitting = drawTrails
				if drawTrails then
					pair.ion.width,pair.ion.lifetime = .30+.14*boost,.28+.12*boost
					pair.ion.emissiveIntensity = 2.6+1.8*boost
				end
			end
			if pair.vapor then
				pair.vapor.emitting = drawTrails and opacity >= 8
				if vaporColor then pair.vapor.color = vaporColor end
			end
		end
		lastVaporAlpha = opacity

		if sparks then
			if wrecked then
				sparks.position = aircraft.position
				if not wasWreck then sparks.velocity = motion(travel,0,5,7) end
			end
			sparks.emitting = wrecked
		end
		if wrecked and not wasWreck then
			clearTrails()
			stop(plasma)
			stop(mist)
		end
		wasWreck = wrecked
		if paused then return end
		if not flying then
			wasBoosting,boostTime,jetBudget,mistBudget = false,0,0,0
			return
		end

		if g.boosting then
			boostTime = boostTime-dt
			if not wasBoosting or boostTime <= 0 then
				ring(Route.point(travel-1.8,g.x,(g.hover or 1.25) + .35),"boost",travel)
				boostTime = not wasBoosting and .58 or boostTime+.58
			end
		end
		wasBoosting = g.boosting

		if plasma then
			local count
			jetBudget,count = pairedBudget(jetBudget,dt,g.boosting and 180 or 20)
			if count > 0 then
				plasma.velocity = motion(travel,-g.vx*.15,0,g.boosting and 22 or 14)
				for _,nozzle in ipairs(nozzles) do
					plasma:emitAt(aircraft:convertToWorldSpace(nozzle),count)
				end
			end
		end
		if mist and g.speed > 23 then
			local count
			mistBudget,count = pairedBudget(mistBudget,dt,(20+36*boost)*(covered and .54 or 1))
			if count > 0 then
				for _,side in ipairs(sides) do
					mist.velocity = motion(travel,side*4.2,.65,6)
					mist:emitAt(Route.point(travel-1.7,g.x+side*1.85,.19),count)
				end
			end
		end
	end

	print(("[EMBER RUN] native VFX ionTrails=%d rain=%s rings=%s plasma=%s sparks=%s mist=%s"):format(
		jetCount,tostring(rain ~= nil),tostring(rings.boost ~= nil),tostring(plasma ~= nil),
		tostring(sparks ~= nil),tostring(mist ~= nil)))
	return {reset=reset,update=update,burst=burst,falls=falls,hasSparks=sparks ~= nil,
		hasMist=mist ~= nil,hasIon=jetCount == 2,
		relief=function(s) ring(Route.point(s,0,5),"relief",s) end}
end

return Vfx
