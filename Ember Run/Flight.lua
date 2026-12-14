local D = require("Dora")
local Hud = require("Hud")
local Route = require("Route")
local EngineFX = require("EngineFX")
local World = require("World")
local Vfx = require("Vfx")
local ReliefStation = require("ReliefStation")
local Cinematics = require("Cinematics")
local Soundscape = require("Soundscape")

local Vec3, Color3 = D.Vec3, D.Color3
local sin, cos, exp, abs = math.sin, math.cos, math.exp, math.abs
local clamp = function(x, a, b) return math.max(a, math.min(x, b)) end
local mix = function(a, b, f) return a+(b-a)*f end

local view = D.Director.entry
local scene = view.scene
local root = D.Node()
D.Director.ui:addChild(root)
local hud = Hud.new(root)
local camera = D.Camera3D()
D.Director:pushCamera(camera)
D.Director.clearColor = D.Color(0xff222e35)
local world = World.new(view,camera,root)
root:slot("Cleanup",world.clearFog)
local cameraUpdate = Cinematics.new(camera)
local post = require("Post").install(root,camera,{bloom=.34,vignette=.14,antialias=.42,renderWetDeck=world.renderWetDeck})
local sound = Soundscape.new(root,{boundaries=World.boundaries,emitters=world.emitters})

local function model(name, parent)
	local node = assert(D.Model3D("Art/"..name..".glb"), name)
	local container = parent or scene
	container:addChild(node)
	return node
end

local aircraft = D.Node3D()
scene:addChild(aircraft)
world.excludeFromReflection(aircraft)
local vfx = Vfx.new(scene,aircraft,world.excludeFromReflection)
local wake = not vfx.hasMist and require("Wake").new(scene,world.excludeFromReflection)
model("Kestrel-Detail", aircraft)
local exhaust = model("Facility/IonTrail", aircraft)
local exhaustIntensity = EngineFX.emissives(exhaust,2.2)
local bloom = {}
for _, side in ipairs({-1,1}) do
	local glow = model("Facility/CyanGlare", aircraft)
	glow.position = Vec3(side*1.42,-.07,2.68)
	bloom[#bloom+1] = {node=glow, intensity=EngineFX.emissives(glow,2.2)}
end
local engineLight = D.PointLight3D()
engineLight.color, engineLight.range = Color3(0x65c9ff), 12
aircraft:addChild(engineLight)
engineLight.position = Vec3(0, -.44, 2.92)
local headlights = {}
for _, side in ipairs({-1,1}) do
	local lamp = EngineFX.spot(aircraft,Vec3(side*.75,.08,-3.2),-6.5,0,0xdff4ff,95,14,28,45)
	if lamp then headlights[#headlights+1] = lamp end
end
local flashLight = D.PointLight3D()
flashLight.position = Vec3(0,.15,-.15)
flashLight.range,flashLight.intensity = 16,0
aircraft:addChild(flashLight)
local coolFlash,hotFlash = Color3(0x59e5ff),Color3(0xff8435)
local sparks = {}
for i = 1, vfx.hasSparks and 0 or 22 do
	local node = model("Spark")
	node.visible = false
	local angle = i*2.39996
	sparks[i] = {node=node,material=node:getMaterial(0),
		x=cos(angle)*(3+i%7),y=sin(angle)*(1+i%5)+2,z=5+(i*7)%19,
		length=.14+(i*5)%13*.026,life=.28+(i*3)%11*.025}
	sparks[i].intensity = EngineFX.emissive(sparks[i].material,6)
	world.excludeFromReflection(node)
end
local finish = Route.length

local gates, obstacles = {}, {}
local schedule = {
	{104,0}, {214,-1}, {340,1}, {482,0}, {611,1}, {738,-1},
	{884,0}, {1009,-1}, {1143,1}, {1286,0}, {1451,1}, {1555,-1}, {ReliefStation.core,0}, {1842,1},
}
local spacing = 9
local railLimit = 12.55
local preview = {range=210, spacing=spacing, cores=gates, blocks=obstacles}
for _, spec in ipairs(schedule) do
	local node = model("Facility/RecoveryCore")
	gates[#gates+1] = {distance=spec[1],lane=spec[2],relief=spec[1]==ReliefStation.core,
		node=node,intensity=EngineFX.emissives(node,2.6)}
end
local barrierPlan = {
	{187,0}, {306,-1}, {439,1}, {558,0}, {558,-1}, {686,1},
	{806,-1}, {806,0}, {939,1}, {1070,0}, {1070,-1}, {1219,1},
	{1360,0}, {1360,-1}, {1511,1}, {1640,-1}, {1640,0}, {1788,0}, {1788,-1},
}
for _, spec in ipairs(barrierPlan) do
	local barrier = model("Facility/Roadblock")
	Route.place(barrier,spec[1],spec[2]*spacing,0)
	obstacles[#obstacles+1] = {distance=spec[1], lane=spec[2], node=barrier}
end

local state = {
	mode="title", finish=finish, coreCount=#gates, muted=false, calm=false, best=nil,
}
local clock, bank, pitch, blur = 0, 0, 0, 0
local frames,frameSum = {},0
local record = "ember-run-floodway-best.txt"
if D.Content:exist(D.Content.writablePath.."/"..record) then
	state.best = tonumber(D.Content:load(D.Content.writablePath.."/"..record))
end

local function spatial(kind, distance, x, y)
	local point = Route.point(distance,x,y)
	sound:cue(kind,point.x,point.y,point.z)
end

local function announce(message, kind)
	state.event, state.eventColor, state.eventTime = message, kind, 1.1
end

local function scatter(kind, distance, x, height)
	local cool = kind == "core" or kind == "skim"
	if not state.calm then
		vfx.burst(kind,distance,x,height)
		if #sparks > 0 then
			state.sparkAge, state.sparkDistance, state.sparkX, state.sparkY = 0, distance, x, height
			state.sparkCount = ({core=15,rail=12,skim=9,wreck=8})[kind] or #sparks
			local primary = Color3(cool and 0x5bdeff or 0xff932e)
			local hot = Color3(kind == "core" and 0xccf8ff or 0xffe5b4)
			for i = 1, state.sparkCount do
				sparks[i].material.emissive = i%4 == 0 and hot or primary
				sparks[i].intensity(kind == "skim" and 4.2 or 6)
			end
		end
	end
	if kind ~= "wreck" then
		state.flashAge,state.flashEnergy = 0,({core=145,skim=48,rail=100,hit=220})[kind]
		flashLight.color = cool and coolFlash or hotFlash
	end
end

local function reset(mode)
	vfx.reset()
	frames,frameSum = {},0
	state.mode, state.countdown = mode, 2.65
	state.endAge, state.glide, state.sectorId = 0, 0, 1
	state.distance, state.time, state.x, state.vx, state.speed = 0, 0, 0, 0, 0
	state.hull,state.charge,state.cores,state.skims,state.combo = 100,.78,0,0,0
	state.skimPulse,state.pickupPulse,state.hitstop,state.wreckSparks = 0,0,0,0
	state.flashAge,state.flashEnergy = 1,0
	state.damageFlash, state.eventTime, state.railCooldown = 0, 0, 0
	state.boosting, state.braking = false, false
	state.sparkAge, state.sparkCount = 1, 0
	state.reliefTime, state.reliefReleased = nil,false
	state.demoLane = nil
	state.sector = "引水栈道"
	for _, gate in ipairs(gates) do gate.passed = false end
	for _, barrier in ipairs(obstacles) do barrier.passed = false end
end

local function launch(demo)
	reset("launch")
	state.demo = demo
	bank, pitch, blur = 0, 0, 0
end

local function complete()
	state.mode = "finish"
	state.boosting, state.braking = false, false
	state.rank = state.cores >= 12 and state.hull >= 80 and "S" or
		(state.cores >= 8 and state.hull >= 50 and "A" or (state.cores >= 4 and "B" or "C"))
	if not state.demo and (not state.best or state.time < state.best) then
		state.best = state.time
		D.Content:save(D.Content.writablePath.."/"..record, ("%.4f"):format(state.best))
	end
	announce("航道已贯通", "core")
	local samples = #frames
	table.sort(frames)
	local average = samples > 0 and frameSum/samples or 0
	local p95 = frames[math.ceil(samples*.95)] or 0
	print(("[EMBER RUN] finished %.2fs hull=%d cores=%d rank=%s skims=%d avgMs=%.2f p95Ms=%.2f frames=%d"):format(
		state.time, math.ceil(state.hull), state.cores, state.rank,state.skims,average,p95,samples))
end

local function held(key) return D.Keyboard:isKeyPressed(key) end
local function down(key) return D.Keyboard:isKeyDown(key) end

local function showcaseControls(g)
	local marker, lane = finish+80, 0
	for _, gate in ipairs(gates) do
		if not gate.passed then
			marker, lane = gate.distance, gate.lane
			break
		end
	end
	local blocked = {}
	local wall = marker
	for _, barrier in ipairs(obstacles) do
		if not barrier.passed and barrier.distance <= wall then
			wall = barrier.distance
			blocked[barrier.lane] = true
		end
	end
	if wall < marker then
		local smallest = math.huge
		for candidate = -1, 1 do
			local cost = abs(candidate*spacing-g.x)*.37 + abs(candidate-lane)*spacing
			if not blocked[candidate] and cost < smallest then
				smallest = cost
				g.demoLane = candidate
			end
		end
		lane = g.demoLane or lane
	end
	local offset = lane*spacing-g.x
	local distance = wall-g.distance
	local steer = clamp((offset-g.vx*.115)*.7, -1, 1)
	local brake = abs(offset) > 2.6 and abs(offset) / 18 + .27 > distance / math.max(24, g.speed)
	local boost = abs(offset) < 2.5 and g.charge > .20 and (g.distance % 280 < 116)
	return steer, brake, boost
end

local skimCandidates = {}
local function fly(dt)
	local g = state
	local steer = (held("D") or held("Right")) and 1 or 0
	steer = steer - ((held("A") or held("Left")) and 1 or 0)
	local brake = held("S") or held("Down")
	local throttle = held("Space") or held("LShift") or held("RShift")
	if g.demo then steer, brake, throttle = showcaseControls(g) end
	g.braking = brake
	g.boosting = not brake and throttle and g.charge > .015
	if g.boosting then g.charge = math.max(0, g.charge-dt*.26) end
	local desired = brake and 25 or (g.boosting and 91 or 56)
	g.speed = mix(g.speed, desired, 1-exp(-dt*(brake and 3.8 or 1.75)))
	local authority = brake and 28 or (g.boosting and 18 or 23)
	g.vx = mix(g.vx, steer*authority, 1-exp(-dt*(brake and 13 or 8.5)))
	local prevX, prevDistance = g.x, g.distance
	local newX = g.x+g.vx*dt
	local advance = g.speed*dt
	g.x = clamp(newX, -railLimit, railLimit)
	g.distance = math.min(finish, g.distance + advance)
	g.railCooldown = math.max(0, g.railCooldown-dt)
	if newX ~= g.x then
		if g.railCooldown == 0 and abs(g.vx) > 3.2 then
			g.railCooldown = .75
			g.hull,g.combo = math.max(0,g.hull-8),0
			g.speed, g.damageFlash, g.boosting = g.speed*.84, .52, false
			local edge = g.x > 0 and 14.6 or -14.6
			scatter("rail",g.distance,edge,.52)
			announce("擦碰护栏", "damage")
			spatial("hit",g.distance,edge,.52)
		end
		g.vx = -g.vx*.20
	end
	if prevDistance < 1284 and g.distance >= 1284 then
		spatial("thunder",g.distance+15,-30,13)
	end
	g.time = g.time + (advance > 0 and dt*(g.distance-prevDistance)/advance or dt)
	local function lineX(distance)
		return mix(prevX,g.x,clamp((distance-prevDistance)/math.max(.00001,g.distance-prevDistance),0,1))
	end
	for _, gate in ipairs(gates) do
		if not gate.passed and g.distance >= gate.distance then
			gate.passed = true
			if abs(lineX(gate.distance)-spacing*gate.lane) < 2.35 then
				g.cores,g.pickupPulse = g.cores+1,1
				g.charge = math.min(1, g.charge+.31)
				scatter("core",gate.distance,spacing*gate.lane,1.72)
				spatial("core",gate.distance,spacing*gate.lane,1.65)
				if gate.relief then
					g.reliefTime = g.time
					announce("联锁核心已回收  /  泄洪站启动", "core")
					spatial("reliefArm",ReliefStation.wheel,0,14)
					print("[EMBER RUN] relief interlock linked")
				else
					announce("核心已回收  /  推进补能", "core")
				end
			end
		end
	end
	local skimCount,hit = 0,false
	for _, barrier in ipairs(obstacles) do
		if not barrier.passed and g.distance >= barrier.distance then
			barrier.passed = true
			local laneX = spacing*barrier.lane
			local dx = abs(lineX(barrier.distance)-laneX)
			if dx < 4.0 then
				hit = true
				g.hull,g.combo = math.max(0,g.hull-29),0
				g.speed,g.damageFlash,g.boosting,g.hitstop = g.speed*.38,1,false,.035
				scatter("hit",barrier.distance,g.x,.78)
				announce("撞击  /  船体受损", "damage")
				spatial("hit",barrier.distance,g.x,1.1)
				if g.hull <= 0 then
					g.distance = barrier.distance-3.8
					break
				end
			elseif dx < 6.4 and g.speed > 45 then
				skimCount = skimCount+1
				skimCandidates[skimCount] = barrier
			end
		end
	end
	if not hit and g.hull > 0 then
		for i = 1,skimCount do
			local pass = skimCandidates[i]
			local x = pass.lane*spacing
			g.charge = math.min(1,g.charge+.13)
			g.skims,g.combo,g.skimPulse = g.skims+1,g.combo+1,1
			scatter("skim",pass.distance,mix(g.x,x,.38),.64)
			spatial("skim",pass.distance,x,1.2)
			announce("极限掠过  /  +13% 推进","core")
		end
	end
	if g.reliefTime and not g.reliefReleased and g.distance >= ReliefStation.waterStart and g.hull > 0 then
		g.reliefReleased = true
		announce("泄压闸开启", "core")
		spatial("reliefRelease",ReliefStation.waterStation,0,8)
		print("[EMBER RUN] relief shutters opened and water released")
	end
	if g.hull <= 0 then
		g.mode,g.eventTime,g.speed,g.wreckSparks = "wreck",0,0,.32
		g.boosting, g.braking = false, false
		print(("[EMBER RUN] wreck at %.1fm cores=%d"):format(g.distance,g.cores))
	elseif g.distance >= finish then
		complete()
	end
end

reset("title")
world.prepareDistant()
local pendingLaunch
local screenshot = 0
local captureId = os.time()
root:schedule(function(delta)
	local dt = math.min(delta, .075)
	local g = state
	if down("M") then g.muted = not g.muted end
	if down("C") then g.calm = not g.calm end
	if down("F12") then
		screenshot = screenshot+1
		local path = D.App:saveScreenshot(("%s/ember-run-%d-%02d"):format(D.Content.writablePath,captureId,screenshot))
		print("[EMBER RUN] screenshot "..path)
	end
	local atMenu = g.mode == "title" or g.mode == "finish" or g.mode == "wreck"
	if atMenu and (down("Return") or down("Tab")) then
		local demo=down("Tab")
		if world.distantState()=="ready" then
			launch(demo)
		else
			pendingLaunch=demo
			world.prepareDistant()
		end
	elseif down("R") and g.mode ~= "title" then
		launch(g.demo)
	elseif down("Escape") then
		pendingLaunch=nil
		if g.mode == "pause" then
			g.mode = g.previousMode
		elseif g.mode == "run" or g.mode == "launch" then
			g.previousMode, g.mode = g.mode, "pause"
		end
	end
	if g.mode=="title" then
		local ready=world.distantState()
		if pendingLaunch~=nil then
			if ready=="ready" then
				launch(pendingLaunch)
				pendingLaunch=nil
			elseif ready=="error" then
				pendingLaunch=nil
			end
		end
		if ready=="error" then
			g.launchMessage="航段加载失败    Enter / Tab 重试"
		elseif pendingLaunch~=nil then
			g.launchMessage="航段载入中    Esc 取消"
		else
			g.launchMessage=nil
		end
	end
	if g.mode ~= "pause" then
		clock = clock+dt
		g.eventTime = math.max(0, g.eventTime-dt)
		g.damageFlash = math.max(0, g.damageFlash-dt*2.6)
		g.sparkAge,g.flashAge = g.sparkAge+dt,g.flashAge+dt
		g.skimPulse = g.skimPulse*exp(-dt*7.0)
		g.pickupPulse = g.pickupPulse*exp(-dt*6.4)
		if g.mode == "run" then
			-- Sample the unclamped app frame interval, not the capped flight timestep.
			local frameMs = D.App.deltaTime*1000
			if frameMs > 0 then
				frames[#frames+1] = frameMs
				frameSum = frameSum+frameMs
			end
			local frozen = math.min(g.hitstop,dt)
			g.hitstop,g.time = g.hitstop-frozen,g.time+frozen
			if dt > frozen then fly(dt-frozen) end
		elseif g.mode == "launch" then
			g.countdown = g.countdown-dt
			if g.countdown <= 0 then
				g.mode, g.speed = "run", 19
				announce("起飞", "core")
			end
		elseif g.mode == "finish" or g.mode == "wreck" then
			g.endAge = g.endAge+dt
			g.speed = g.speed*exp(-dt*2.2)
			if g.mode == "finish" then
				g.glide = g.glide+g.speed*dt
			elseif not vfx.hasSparks and not g.calm and g.endAge >= g.wreckSparks then
				g.wreckSparks = g.endAge+.43+.17*sin(clock*6.3)
				scatter("wreck",g.distance,g.x+.75*sin(clock*23),.45)
			end
		end
	end

	g.fxClock = clock
	local sector = g.distance < Route.tunnelIn and 1 or (g.distance < Route.tunnelOut and 2 or 3)
	if sector ~= g.sectorId then
		g.sectorId = sector
		spatial("pass",g.distance+8,15,5)
	end
	g.sector = ({"引水栈道","水轮机检修廊","泄洪口"})[sector]
	for _, gate in ipairs(gates) do
		local ahead = gate.distance-g.distance
		gate.node.visible = not gate.passed and ahead < 372
		if gate.node.visible then
			Route.place(gate.node,gate.distance,gate.lane*spacing,1.7+.12*sin(clock*3+gate.distance))
			gate.node.angleZ = clock*24
			gate.intensity(3.3+.70*(g.calm and 0 or sin(clock*4+gate.distance)))
		end
	end
	for _, barrier in ipairs(obstacles) do
		local ahead = barrier.distance-g.distance
		barrier.node.visible = ahead > -20 and ahead < 450
	end
	for index, spark in ipairs(sparks) do
		local age = g.sparkAge
		local node = spark.node
		node.visible = index <= g.sparkCount and age < spark.life and not g.calm
		if node.visible then
			local s = g.sparkDistance-spark.z*(age+.027)
			local x = g.sparkX+spark.x*(age+.047)
			local y = math.max(.04,g.sparkY+spark.y*(age+.042)-5.2*age*age)
			Route.place(node,s,x,y,math.deg(math.atan(spark.x,spark.z)))
			node.angleX = -math.deg(math.atan(spark.y-10.4*age,spark.z))
			local fade = (1-age/spark.life)^.58
			node.scale = Vec3(.46*fade,.46*fade,spark.length*fade)
		end
	end

	local travel = g.distance+g.glide
	local ignition = g.mode=="launch" and clamp((2.66-g.countdown)/2.23,0,1) or (g.mode=="title" and 0 or 1)
	local hover = .95+.30*ignition
	if not g.calm then hover = hover+.065*sin(clock*(3.1+1.9*ignition)) end
	if g.mode == "wreck" then hover = mix(hover,.36,1-exp(-g.endAge*3)) end
	Route.place(aircraft,travel,g.x,hover)
	g.worldPosition = aircraft.position
	local ahead = Route.point(travel+1,g.x,hover)
	g.forward = Vec3(ahead.x-aircraft.position.x,ahead.y-aircraft.position.y,ahead.z-aircraft.position.z)
	local motionDt = g.mode == "pause" and 0 or dt
	local targetBank = g.vx*(g.calm and -.32 or -.94)
	if g.mode == "wreck" then
		targetBank = g.calm and -10 or (-18 + 22*sin(g.endAge*8.4)*exp(-g.endAge*3.8))
	end
	bank = mix(bank,targetBank,1-exp(-motionDt*8))
	aircraft.angleZ = bank
	aircraft.angleY = Route.yaw(travel)-bank*.31
	local targetPitch = g.mode == "wreck" and (-9+14*exp(-g.endAge*3.1)) or ((g.braking and 3.7 or 0)-.016*g.speed)
	pitch = mix(pitch,targetPitch,1-exp(-motionDt*7))
	aircraft.angleX = pitch
	local impulse = g.boosting and 1 or 0
	blur = mix(blur,impulse,1-exp(-motionDt*6.2))
	g.boostPulse,g.hover,g.deckGlow = blur,hover,0
	local hall = Route.atmosphere(g.distance)
	local headlight = 280*hall
	local wrecked = g.mode == "wreck"
	if wrecked and g.calm then headlight = headlight*.12 end
	for i, lamp in ipairs(headlights) do
		local flicker = 1
		if not g.calm and (g.hull < 25 or wrecked) then
			flicker = .19+.81*math.max(0,sin(clock*27+i*1.8)*sin(clock*12.7))^2
		end
		local intensity = headlight*flicker*(wrecked and .42 or 1)
		lamp.intensity,lamp.visible = intensity,intensity >= 5
	end
	if not wrecked then g.deckGlow = .35+.22*ignition+.78*blur end
	flashLight.intensity = g.flashAge < .25 and g.flashEnergy*exp(-g.flashAge*18)*
		(1-g.flashAge/.25)*(g.calm and .30 or 1) or 0
	vfx.update(g,motionDt,travel,blur)
	if wake then wake.update(g,motionDt,travel,blur) end
	-- The static flame remains as a nozzle anchor, not a second long boost trail.
	local flightView = g.mode == "run" or (g.mode == "pause" and g.previousMode == "run")
	local nativeIon = vfx.hasIon and not g.calm and flightView
	local length = .50 + .19*ignition + (nativeIon and .28 or .88)*blur + .038*sin(clock*46)
	exhaust.scale = Vec3(1,1,length)
	exhaust.position = Vec3(0,-.012,2.58*(1-length))
	exhaust.visible = g.mode ~= "wreck"
	engineLight.intensity = g.mode == "wreck" and 0 or 6+8*ignition+35*blur
	local engineGlow = 2.2+3.6*blur
	exhaustIntensity(engineGlow)
	for _, glow in ipairs(bloom) do
		glow.node.visible = exhaust.visible
		local size = 1.90+.94*blur
		glow.node.scale = Vec3(size,size*.65,1)
		glow.intensity(engineGlow)
	end

	local eye = cameraUpdate(g,motionDt,clock,blur,travel,bank)
	world.update(g,clock,eye,travel,vfx,motionDt)
	post(dt,g)
	sound:update(dt,g,camera)
	hud(g,preview)
	return false
end)
print("[EMBER RUN] ready")
