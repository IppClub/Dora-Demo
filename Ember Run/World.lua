local D = require("Dora")
local Route = require("Route")
local EngineFX = require("EngineFX")
local WetDeck = require("WetDeck")
local ReliefStation = require("ReliefStation")
local Vec3, Color3 = D.Vec3, D.Color3

local World = {}
local sections = {610,1180}
local serviceStation = 884
World.boundaries = sections
local distantStructures={"FinishGate","TurbineYard"}

local function distantModels()
	local files={"Art/ServiceDeck/ServiceDeck.glb"}
	for _,names in ipairs({distantStructures,ReliefStation.assets}) do
		for _,name in ipairs(names) do files[#files+1]="Art/Facility/"..name..".glb" end
	end
	for _,file in ipairs(ReliefStation.textures()) do files[#files+1]=file end
	return files
end

-- Textures with external GLB URIs used exclusively by the distant models.
local distantTextures={
	"Art/Facility/Maps/FinishConcrete-Base.jpg",
	"Art/Facility/Maps/FinishConcrete-Normal.png",
	"Art/Facility/Maps/FinishConcrete-ORM.png",
	"Art/Facility/Maps/Relief-Emissive.png",
	"Art/ServiceDeck/Enamel-Base.jpg",
	"Art/ServiceDeck/Enamel-Normal.jpg",
	"Art/ServiceDeck/Enamel-ORM.png",
	"Art/ServiceDeck/Wayfinding.jpg",
}

local function missingDistantFiles()
	local files={}
	if D.App.platform=="Web" then
		for _,paths in ipairs({distantModels(),distantTextures}) do
			for _,file in ipairs(paths) do
				if not D.Content:exist(file) then files[#files+1]=file end
			end
		end
	end
	return files
end

function World.preload()
	local paths = {}
	local function add(folder, names)
		for _, name in ipairs(names) do paths[#paths+1] = "Art/"..folder..name..".glb" end
	end
	add("Facility/",{"Basin","Sky","Skyline","Floodway","WetAsphalt","Catchment","Dispatch","IntakeBridge","OverflowApron","Overflow","Floodgate",
		"RelayTower","Roadblock","RecoveryCore","IonTrail","CyanGlare","Fog","Steam","Shaft","Shadow"})
	add("Scans/",{"Cliff-A","Cliff-B","Ridge","Utility","Cliff-A-Mirror","Cliff-B-Mirror","Ridge-Mirror"})
	add("",{"Kestrel-Detail","Spark","SlipSpray"})
	if #missingDistantFiles()==0 then
		for _,file in ipairs(distantModels()) do paths[#paths+1]=file end
	end
	return paths
end

local function clamp(x,a,b) return math.max(a, math.min(x,b)) end
local function smooth(x)
	x = clamp(x,0,1)
	return x*x*(3-2*x)
end

local function mix(a,b,t) return a+(b-a)*t end
local function mixColor(a,b,t,flash)
	local rgb = 0
	for shift = 16,0,-8 do
		local value = mix((a >> shift) & 255,(b >> shift) & 255,t)
		rgb = rgb | (math.floor(math.min(255,value+flash*(255-value))+.5) << shift)
	end
	return Color3(rgb)
end

local fogActs = {
	{0x4b6372,.0019,48,.022,0,0xffc68a,.55,.88},
	{0x101d28,.0052,18,.008,2,0x6ac8f0,.12,.92},
	{0x5d6166,.0017,52,.020,6,0xffb368,.72,.86},
}

local function mesh(parent, name)
	local node = assert(D.Model3D("Art/"..name..".glb"),name)
	parent:addChild(node)
	return node
end

local function solar(scene, color, pitch, yaw)
	local light = D.DirectionalLight3D()
	light.color, light.angleX, light.angleY = Color3(color), pitch, yaw
	scene:addChild(light)
	return light
end

local function practical(scene,s,x,y,color,range,energy)
	local light = D.PointLight3D()
	light.position = Route.point(s,x,y)
	light.color,light.range,light.intensity = Color3(color),range,energy
	scene:addChild(light)
end

local function orientation(eye, p)
	return math.deg(math.atan(eye.x-p.x,eye.z-p.z))
end

function World.new(view,camera,owner)
	local scene = view.scene
	local model = function(name) return mesh(scene,"Facility/"..name) end
	-- Match the incoming light direction used for the outdoor shadow bake.
	local sunlight = solar(scene, 0xffd2a0, -38, -40)
	-- WetAsphalt carries the outdoor shadow bake and Kestrel has a contact mesh.
	sunlight.castShadow = false
	sunlight.shadowSoftness = 2.0
	sunlight.shadowBias, sunlight.shadowNormalBias = .0004, .0022
	pcall(function() sunlight.shadowDistance = 26 end)
	local rim = solar(scene, 0x82bde8, -29, 132)
	local function overhead(s,x,y,color,range,energy)
		return EngineFX.spot(scene,Route.point(s,x,y),-76,Route.yaw(s),color,range,18,36,energy)
	end
	local dispatchSpot = overhead(1,-3,8,0xffd7b2,23,126)
	local serviceSpot = overhead(881,-7,15,0xb5dcff,28,158)
	local fogProbe,fogSetter = pcall(function() return view.setFog end)
	local engineFog = fogProbe and type(fogSetter) == "function"
	local fogProbed = false
	local function addPractical(s,x,y,color,range,energy)
		practical(scene,s,x,y,color,range,energy)
	end
	addPractical(-2,-3.8,5.2,0xffd1ac,24,150)
	addPractical(3,6.1,5.8,0xa8e6f5,22,110)
	addPractical(27,6,10.2,0xffc188,31,150)
	addPractical(188,-12,13,0xffa363,34,135)
	addPractical(190,13,12,0xffc695,34,112)
	addPractical(844,-18.4,5.8,0xb2edff,30,120)
	addPractical(865,17.6,5.3,0x7ed4ff,31,125)
	addPractical(879,-7.8,15,0xffad63,36,270)
	addPractical(894,18.7,6.3,0xffc386,32,122)
	addPractical(919,-15.8,7.3,0x9adcff,31,132)
	addPractical(936,15.5,7.5,0x8ed9ec,32,124)
	view.shadowMapSize = 1024
	assert(view:setEnvironmentMap("Art/Scans/StormLight.hdr"), "StormLight.hdr")
	local ocean, sky = model("Basin"),model("Sky")
	local skyline = model("Skyline")
	-- Keep the inner basin and remote horizon in front of the camera-following dome.
	sky.scale = Vec3(3.1,3.1,3.1)
	model("Floodway")
	local paving, catchment = model("WetAsphalt"),model("Catchment")
	local structures = {}
	local function structure(name, s, x, y, yaw)
		local node = Route.place(model(name),s,x,y,yaw)
		structures[#structures+1] = {node=node,distance=s}
		return node
	end
	structures[#structures+1] = {node=model("Dispatch"),distance=0,tail=63}
	structures[#structures+1] = {node=model("IntakeBridge"),distance=185,tail=125}
	structures[#structures+1] = {node=model("OverflowApron"),distance=253,tail=70}
	local overflow, overspray = model("Overflow"),model("Steam")
	structure("Floodgate", sections[1], 0, 0, 0)
	structure("Floodgate", sections[2], 0, 0, 180)
	local updateRelief
	local function installDistant()
		local service=Route.place(mesh(scene,"ServiceDeck/ServiceDeck"),serviceStation,0,0)
		service.visible=false
		structures[#structures+1]={node=service,distance=serviceStation,range=310}
		structure("TurbineYard",1372,0,0,0).visible=false
		structure("TurbineYard",1583,0,0,0).visible=false
		updateRelief=ReliefStation.new(scene)
		local finishGate=structure("FinishGate",Route.length,0,0,0)
		finishGate.visible=false
		-- Rake across the front and the lintel return from above the left pier.
		local gateKey=D.PointLight3D()
		gateKey.position=Vec3(-14.5,22.5,11.5)
		gateKey.color,gateKey.range,gateKey.intensity=Color3(0xffe1b7),21.5,210
		finishGate:addChild(gateKey)
	end

	local distantState,alive="idle",true
	if #missingDistantFiles()==0 then
		installDistant()
		distantState="ready"
	end
	owner:onCleanup(function() alive=false end)
	local function prepareDistant()
		if not alive or distantState=="ready" or distantState=="loading" then return end
		distantState="loading"
		D.thread(function()
			local pending=missingDistantFiles()
			local index,remaining,okay=1,#pending,true
			for _=1,math.min(4,#pending) do
				D.thread(function()
					while alive and index<=#pending do
						local path=pending[index]
						index=index+1
						local loaded=pcall(D.Content.loadAsync,D.Content,path)
						okay=okay and loaded and D.Content:exist(path)
						remaining=remaining-1
					end
				end)
			end
			D.wait(function() return remaining==0 or not alive end)
			if not alive then return end
			if okay and D.Cache then
				local called,loaded=pcall(D.Cache.loadAsync,D.Cache,distantModels())
				okay=called and loaded
			end
			if not alive then return end
			if okay then installDistant() end
			distantState=okay and "ready" or "error"
		end)
	end
	for _, spec in ipairs({
		{79,-33},{242,42},{364,-40},{516,26},{1251,-32},{1462,51},{1697,-42},{1904,45},
	}) do
		structure("RelayTower", spec[1],spec[2],-1)
	end

	local scans = {
		{"Cliff-A",-50,-51,-20,1.42,4.5,2.9,92}, {"Cliff-B",23,49,-13,1.48,2.1,2.0,-88},
		{"Cliff-A",108,-57,-17,1.59,3.6,4.8,100}, {"Cliff-B",124,70,-16,2.6,3.8,2.2,-84},
		{"Cliff-A",259,104,-23,1.9,3.05,7.2,-105}, {"Cliff-B",259,-68,-16,2.6,3.6,3.5,80},
		{"Cliff-A",425,-101,-24,1.65,2.5,7.8,112}, {"Cliff-B",475,69,-20,2.8,4.5,5.5,-84},
		{"Cliff-A",601,-69,-19,2.12,3.8,7.1,103}, {"Cliff-A",593,78,-15,1.70,3.9,6.2,-78},
		{"Cliff-A",1205,-64,-17,1.75,6.8,5.0,84}, {"Cliff-A",1218,62,-20,1.46,4.8,3.4,-100},
		{"Cliff-B",1354,74,-25,3.2,3.2,4.2,-90}, {"Cliff-B",1421,-73,-21,3.4,3.9,4.0,78},
		{"Cliff-A",1581,-101,-30,1.9,5.2,4.1,97}, {"Cliff-A",1594,112,-35,2,7.2,4.6,-87},
		{"Cliff-A",1830,-91,-28,2.3,6.4,4.4,77}, {"Cliff-A",1980,72,-37,2.0,7.25,6.2,-102},
		{"Ridge",151,-39,-11,2.8,2.9,3.2,48}, {"Ridge",392,63,-13,3.4,4.8,3.5,-21},
		{"Ridge",563,-65,-10,4.2,2.15,5.4,105}, {"Ridge",1261,58,-10,3.3,3.9,4.5,-78},
		{"Ridge",1487,-72,-19,4.4,3.9,4.3,53}, {"Ridge",1877,72,-17,4.0,5.2,5.2,-45},
	}
	local terrain, reflectionTerrain = D.Node3D(),D.Node3D()
	scene:addChild(terrain)
	scene:addChild(reflectionTerrain)
	reflectionTerrain.visible = false
	for _, spec in ipairs(scans) do
		local name,s,x,y,a,b,c,yaw = table.unpack(spec)
		local node = Route.place(mesh(terrain,"Scans/"..name),s,x,y,yaw)
		node.scale = Vec3(a,b,c)
		local reflected = Route.place(mesh(reflectionTerrain,"Scans/"..name.."-Mirror"),s,x,y,yaw)
		reflected.scale = node.scale
		structures[#structures+1] = {node=node,reflected=reflected,distance=s,range=740}
	end
	for _, spec in ipairs({{25,-19},{225,19},{311,-19},{522,20},{635,-16.7},{1166,17.2},{1334,20},{1653,-19},{1890,19}}) do
		local node = Route.place(mesh(scene,"Scans/Utility"),spec[1],spec[2],0,(spec[2]<0 and 45 or -25))
		structures[#structures+1] = {node=node,distance=spec[1]}
	end

	local fog, steam = {},{}
	local finishFogStations = {2095,2245,2395}
	for i=1,3 do
		fog[i] = model("Fog")
		fog[i].scale = Vec3(180+i*122,17+i*10,1)
	end
	for i=1,5 do steam[i] = model("Steam") end
	local shaft = model("Shaft")
	local inspectionBeam = model("Shaft")
	local shaftPoint, inspectionPoint = Route.point(1184,7.5,13.5),Route.point(880,-8.1,9.3)
	shaft.position,shaft.angleZ,shaft.scale = shaftPoint,-23,Vec3(9.5,24,1)
	inspectionBeam.position,inspectionBeam.angleZ,inspectionBeam.scale = inspectionPoint,-14,Vec3(6.5,21,1)
	overflow.scale = Vec3(10.5,33.4,1)
	local shadow = model("Shadow")
	shadow.scale = Vec3(6.7,1,8.2)
	local hiddenInReflection = {paving,catchment,ocean,shadow,overspray,shaft,inspectionBeam}
	for _,node in ipairs(fog) do hiddenInReflection[#hiddenInReflection+1] = node end
	for _,node in ipairs(steam) do hiddenInReflection[#hiddenInReflection+1] = node end
	local wetDeck = WetDeck.new(paving,view,camera,hiddenInReflection,sunlight,terrain,reflectionTerrain)

	local emitters = {}
	for _, spec in ipairs({
		{"water",246,32,-8},{"water",414,37,-11},{"fan",672,-16,8},{"fan",892,24,7},{"fan",986,17,9},
		{"steam",1204,18,2},{"steam",1372,-22,3},{"reactor",1760,19,13},
	}) do
		local pos = Route.point(spec[2],spec[3],spec[4])
		emitters[#emitters+1] = {kind=spec[1],x=pos.x,y=pos.y,z=pos.z}
	end

	local function update(g, clock, eye, flightDistance, vfx, dt)
		local distance = g.distance
		local cold,spill = Route.atmosphere(distance)
		local lightning = not g.calm and math.exp(-((distance-1254)/17)^2)*.80 or 0
		if wetDeck then
			local rain = not g.calm and (1-cold) or 0
			wetDeck.setFrame(eye,flightDistance,clock,rain,g.boostPulse,g.x,g.hover,g.deckGlow,g.mode == "title")
		end
		if dispatchSpot then dispatchSpot.visible = distance < 70 end
		if serviceSpot then serviceSpot.visible = math.abs(distance-serviceStation) < 82 end
		if engineFog then
			local a,b = fogActs[1],fogActs[2]
			local blend = cold
			if spill > 0 then a,b,blend = fogActs[2],fogActs[3],spill end
			local color = mixColor(a[1],b[1],blend,.25*lightning)
			local sunColor = mixColor(a[6],b[6],blend,.48*lightning)
			local function fog()
				view:setFog(color,mix(a[2],b[2],blend),mix(a[3],b[3],blend),
					mix(a[4],b[4],blend),mix(a[5],b[5],blend),sunColor,
					mix(a[7],b[7],blend)+.20*lightning,mix(a[8],b[8],blend))
			end
			if fogProbed then fog() else
				engineFog = pcall(fog)
				fogProbed = true
			end
		end
		sunlight.intensity = 3.0-2.96*cold+lightning
		rim.intensity = .65-.50*cold
		local chamber = smooth((distance-813)/38)*smooth((960-distance)/44)
		local bay = 1-smooth((distance-33)/56)
		view:setEnvironmentIntensity(.66-.50*cold+.082*chamber+.23*lightning,
			.91-.46*cold+.07*chamber, .98+.05*bay)
		ocean.visible = cold < .98 or distance > 990
		sky.position = eye
		sky.visible = cold < .99 or distance > 990
		skyline.visible = sky.visible
		if updateRelief then updateRelief(g,clock,vfx,dt) end
		for _, item in ipairs(structures) do
			local d = item.distance-distance
			local visible = d > -(item.tail or 320) and d < (item.range or 590)
			if item.visible ~= visible then
				item.visible, item.node.visible = visible,visible
				if item.reflected then item.reflected.visible = visible end
			end
		end

		-- Move the existing haze behind the finish arch so the gate and near
		-- cliffs stay distinct from the distant basin during the approach.
		local finishHaze = smooth((distance-1510)/195)
		for i,layer in ipairs(fog) do
			local d = 118+i*85
			local visible = not engineFog and cold < .23 and (distance+d<610 or distance+d>1180)
			layer.visible = visible
			if visible then
				local s = distance+d
				local station = s+(finishFogStations[i]-s)*finishHaze
				local height = 4+i*3.4-(3+2*i)*finishHaze
				local p = Route.point(station,9*math.sin(clock*.25+i),height)
				layer.position,layer.angleY = p,orientation(eye,p)
			end
		end
		for i,node in ipairs(steam) do
			local origin = i<=2 and 1184 or (i<=4 and 1373 or 1585)
			local visible = math.abs(origin-distance)<160
			node.visible = visible
			if visible then
				local phase = (clock*.41+i*.38)%1
				local p = Route.point(origin+i*2,((i%2==0) and -1 or 1)*(21-phase*8),2+phase*5)
				node.position,node.angleY = p,orientation(eye,p)
				node.scale = Vec3(12+phase*22,5+phase*7,1)
			end
		end
		local showOverflow = distance < 300
		local showSpray = showOverflow and distance > 38
		overflow.visible,overspray.visible = showOverflow,showSpray
		if showOverflow then
			local dy = g.calm and 0 or math.sin(clock*11.6)*.19
			Route.place(overflow,249.58,33,5.2+dy)
		end
		if showSpray then
			local spray = Route.point(247.6+.9*math.sin(clock*.82),32.5,-10)
			overspray.position,overspray.angleY = spray,orientation(eye,spray)
			overspray.scale = Vec3(17.2+1.2*math.sin(clock),6.3,1)
		end
		local shaftFade = 1 - smooth((distance - 1140) / 32)
		local showShaft, showInspection = distance > 1040 and distance < 1172 and shaftFade > .001,chamber > .04
		shaft.visible,inspectionBeam.visible = showShaft,showInspection
		if showShaft then
			shaft.angleY = orientation(eye,shaftPoint)
			shaft.scale = Vec3(9.5 * shaftFade,24 * (.35 + .65 * shaftFade),1)
		end
		if showInspection then inspectionBeam.angleY = orientation(eye,inspectionPoint) end
		Route.place(shadow, flightDistance, g.x, .065)
		local behind = Route.point(flightDistance - 1.5, g.x, 0)
		local ahead = Route.point(flightDistance + 1.5, g.x, 0)
		local dx, dz = ahead.x - behind.x, ahead.z - behind.z
		-- Positive X rotation raises the forward (-Z) edge on an uphill.
		shadow.angleX = math.deg(math.atan(ahead.y - behind.y, math.sqrt(dx*dx + dz*dz)))
		shadow.visible = g.mode ~= "wreck"
	end

	return {update=update, emitters=emitters, renderWetDeck=wetDeck and wetDeck.render, prepareDistant=prepareDistant,
		distantState=function() return distantState end,
		clearFog=function() if engineFog and fogProbed then pcall(function() view:clearFog() end) end end,
		excludeFromReflection=function(node) hiddenInReflection[#hiddenInReflection+1] = node end}
end

return World
