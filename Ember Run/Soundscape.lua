local D = require("Dora")
local Soundscape = {}
Soundscape.__index = Soundscape

local function clamp(value, lower, upper)
	return math.max(lower, math.min(upper, value))
end

local function smooth(value)
	value = clamp(value, 0, 1)
	return value*value*(3-2*value)
end

local function approach(now, target, factor)
	return now + (target-now)*factor
end

local function setPosition(node, x, y, z)
	node.x, node.y, node.z = x, y, z
end

local function loadSource(parent, name, bus, loop)
	local file = "Audio/Soundscape/" .. name .. ".ogg"
	if D.Cache then assert(D.Cache:load(file), file) end
	local source = assert(D.AudioSource(file, false, bus), file)
	source.volume, source.looping = 0, loop
	parent:addChild(source)
	return source
end

local function setSpatial(source, near, far, doppler)
	source:setMinMaxDistance(near, far)
	source:setAttenuation("LinearDistance", .91)
	source:setDopplerFactor(doppler)
end

local function start(source, volume, spatial)
	if source.playing then return end
	source.volume = volume or 0
	if spatial then
		source:play3D(-1)
	else
		source:play()
	end
end

local function stop(source)
	if source.playing then source:stop() end
end

local worldSounds = {
	water = {sample="Water", near=9, far=72, gain=.42, doppler=.14},
	fan = {sample="Fan", near=5, far=64, gain=.61, doppler=.59},
	steam = {sample="Steam", near=3.5, far=53, gain=.60, doppler=.68},
	vent = {sample="Vent", near=3.8, far=56, gain=.53, doppler=.63},
	relay = {sample="Relay", near=4.8, far=42, gain=.45, doppler=.74},
	reactor = {sample="Reactor", near=11, far=130, gain=.63, doppler=.48},
}

local defaultEmitters = {
	{kind="vent", x=-15,y=4,z=-85}, {kind="relay",x=17,y=7,z=-323},
	{kind="vent", x=-14,y=3,z=-665}, {kind="vent",x=13,y=4,z=-814},
	{kind="relay", x=-13,y=6,z=-985}, {kind="vent",x=15,y=8,z=-1132},
	{kind="relay", x=-17,y=7,z=-1425}, {kind="reactor",x=0,y=14,z=-1710},
}

local cueProperties = {
	core = {samples={"Pickup1","Pickup2","Pickup3"}, volume=.56, near=7, far=32, duck=.25},
	hit = {samples={"Strike1","Strike2","Strike3"}, volume=.85, near=8, far=38, duck=.57},
	pass = {samples={"Pass","Pass"}, volume=.51, near=6, far=32},
	reliefArm = {samples={"ReliefArm"}, volume=.83, near=17, far=140, doppler=.29, duck=.36},
	reliefRelease = {samples={"ReliefRelease"}, volume=.90, near=27, far=170, doppler=.33, duck=.69},
	thunder = {samples={"Thunder","Thunder"}, volume=.68, near=100, far=295},
	skim = {samples={"Skim","Skim"}, volume=.44, near=7, far=28},
	launch = {samples={"Launch"}, volume=.62},
	boost = {samples={"Engage"}, volume=.72, duck=.18},
	boostRelease = {samples={"CompressorDown"}, volume=.39},
	brake = {samples={"AeroBrake"}, volume=.66, duck=.18},
	count = {samples={"Count"}, volume=.69},
	go = {samples={"Go"}, volume=.72, duck=.24},
	finish = {samples={"Clear"}, volume=.76, duck=.54},
	wreck = {samples={"Wreck"}, volume=.74, duck=.59},
}

function Soundscape.new(parent, options)
	options = options or {}
	local root = D.Node()
	parent:addChild(root)
	local listener = D.Node()
	root:addChild(listener)
	local self = setmetatable({
		root=root, listener=listener, previousListener=D.Audio.listener,
		music=D.AudioBus(), cockpit=D.AudioBus(), air=D.AudioBus(),
		space=D.AudioBus(), foley=D.AudioBus(), low=D.AudioBus(), high=D.AudioBus(),
		boundaries=options.boundaries or {640, 1280}, emitters={}, cues={},
		duck=0, lastMode=nil, lastBoost=false, lastBrake=false, lastCount=nil,
		muted=false, pause=false, timer=0, mixElapsed=0, cutoff=6900, reverb=.065,
	}, Soundscape)
	D.Audio.listener = listener
	D.Audio:setListenerUp(0,1,0)
	for _, bus in ipairs({self.music,self.cockpit,self.air,self.space,self.foley,self.low,self.high}) do
		bus.volume = 0
	end
	self.space:setFilter(0, "FreeVerb")
	self.space:setFilterParameter(0,0,.065)
	self.space:setFilterParameter(0,2,.64)
	self.space:setFilterParameter(0,3,.56)
	self.space:setFilterParameter(0,4,.68)
	self.air:setFilter(0, "BiquadResonant")
	self.air:setFilterParameter(0,0,.64)
	self.air:setFilterParameter(0,1,0)
	self.air:setFilterParameter(0,2,6900)
	self.air:setFilterParameter(0,3,.75)
	self.title = loadSource(root,"Title",self.music,true)
	self.tracks = {
		loadSource(root,"ScoreBed",self.music,true),
		loadSource(root,"ScoreTunnel",self.music,true),
		loadSource(root,"ScoreSpillway",self.music,true)
	}
	self.engineLow = loadSource(root,"DriveLow",self.low,true)
	self.engineHigh = loadSource(root,"DriveHigh",self.high,true)
	self.nozzle = loadSource(root,"Nozzle",self.cockpit,true)
	self.afterburn = loadSource(root,"Afterburn",self.cockpit,true)
	self.rush = loadSource(root,"Slipstream",self.air,true)
	self.coreLock = loadSource(root,"CoreLock",self.foley,false)
	self.wind = loadSource(root,"Wind",self.air,true)
	self.rain = loadSource(root,"Rain",self.air,true)
	for _, entry in ipairs(options.emitters or defaultEmitters) do
		local config = assert(worldSounds[entry.kind], entry.kind)
		local source = loadSource(root, config.sample, self.space, true)
		local radius = entry.far or config.far
		setSpatial(source, entry.near or config.near, radius, entry.doppler or config.doppler)
		setPosition(source,entry.x,entry.y,entry.z)
		self.emitters[#self.emitters+1] = {
			node=source, x=entry.x, y=entry.y, z=entry.z, radius=radius,
			gain=entry.gain or config.gain, velocity=entry.velocity,
		}
	end
	for name, config in pairs(cueProperties) do
		local voices = {index=0}
		for i, sample in ipairs(config.samples) do
			local bus = config.near and self.space or self.foley
			local node = loadSource(root,sample,bus,false)
			if config.near then setSpatial(node,config.near,config.far,config.doppler or .48) end
			voices[i] = node
		end
		self.cues[name] = voices
	end
	root:slot("Cleanup", function()
		root:eachChild(function(node)
			if node ~= listener then stop(node) end
			return false
		end)
		if D.Audio.listener == listener then
			D.Audio.listener = self.previousListener
			D.Audio:setListenerAt(0,0,1)
			D.Audio:setListenerVelocity(0,0,0)
		end
	end)
	return self
end

function Soundscape:cue(name, x, y, z)
	if self.muted or self.pause then return end
	local config = assert(cueProperties[name],name)
	local pool = self.cues[name]
	pool.index = pool.index % #pool + 1
	local node = pool[pool.index]
	stop(node)
	if config.near then
		x, y, z = x or self.listener.x, y or self.listener.y, z or self.listener.z
		setPosition(node,x,y,z)
	end
	start(node, config.volume, config.near ~= nil)
	-- The ring sounds at its world position while the pilot hears a dry,
	-- centered lock confirming that the charge was awarded.
	if name == "core" then
		stop(self.coreLock)
		start(self.coreLock,.47)
	end
	self.duck = math.max(self.duck,config.duck or 0)
end

local function stopRelief(self)
	stop(self.cues.reliefArm[1])
	stop(self.cues.reliefRelease[1])
end

local function updateTrack(source, wanted, gain, factor)
	if wanted then
		start(source)
	end
	if source.playing then
		source.volume = approach(source.volume,gain,factor)
		if not wanted and source.volume < .002 then stop(source) end
	end
end

function Soundscape:update(dt, g, camera)
	local following = g.mode == "run" or g.mode == "launch"
	local transition = g.mode ~= self.lastMode
	local previous = self.lastMode
	self.muted, self.pause = g.muted == true, g.mode == "pause"
	if transition then
		if g.mode == "pause" then
			-- End the transient rather than letting the flood cue run ahead of
			-- the paused animation or carry into another attempt.
			stopRelief(self)
		elseif g.mode == "launch" and previous ~= "pause" then
			stopRelief(self)
			self.lastCount = nil
			self.lastBoost, self.lastBrake = false, false
			for _, track in ipairs(self.tracks) do stop(track) end
			stop(self.cues.finish[1])
			stop(self.cues.wreck[1])
			self:cue("launch")
		elseif g.mode == "run" and previous == "launch" then
			self:cue("go")
		elseif g.mode == "finish" or g.mode == "wreck" then
			self:cue(g.mode)
		end
		self.lastMode = g.mode
	end
	if g.mode == "launch" and not self.pause and g.countdown and g.countdown > .15 then
		local count = math.ceil(g.countdown)
		if count ~= self.lastCount then
			self.lastCount = count
			if count <= 3 then self:cue("count") end
		end
	end
	local braking = g.mode == "run" and g.braking == true
	local boosting = g.mode == "run" and g.boosting == true
	if g.mode == "run" then
		local hit = (g.damageFlash or 0) > .9
		if braking and not self.lastBrake and (g.speed or 0) > 32 and not hit then
			self:cue("brake")
		end
		if boosting and not self.lastBoost then
			self:cue("boost")
		elseif self.lastBoost and not boosting and not braking and not hit then
			self:cue("boostRelease")
		end
		self.lastBoost, self.lastBrake = boosting, braking
	end
	local focus = g.worldPosition
	local x, y, z = g.x or 0, 1.4, -(g.distance or 0)
	if focus then x, y, z = focus.x, focus.y, focus.z end
	setPosition(self.listener,x,y,z)
	local forward = g.forward
	local fx, fy, fz = 0, 0, -1
	if forward then
		fx, fy, fz = forward.x, forward.y, forward.z
	elseif camera then
		local at, eye = camera.target, camera.position
		local dx, dy, dz = at.x-eye.x, at.y-eye.y, at.z-eye.z
		local len = math.max(.001,math.sqrt(dx*dx+dy*dy+dz*dz))
		fx, fy, fz = dx/len, dy/len, dz/len
	end
	local speed = following and (g.speed or 0) or 0
	local lateral = following and (g.vx or 0) or 0
	D.Audio:setListenerAt(fx,fy,fz)
	D.Audio:setListenerVelocity(speed*fx-lateral*fz,speed*fy,speed*fz+lateral*fx)

	-- Listener motion stays frame-rate accurate. Smooth mixer controls at
	-- 30 Hz to avoid locking the audio mixer multiple times on every render.
	self.mixElapsed = self.mixElapsed+dt
	if self.mixElapsed < 1/30 and not transition then return end
	dt, self.mixElapsed = self.mixElapsed, 0
	local exterior, forge = self.boundaries[1], self.boundaries[2]
	local dist = g.distance or 0
	local tunnel = smooth((dist-exterior+18)/45)*(1-smooth((dist-forge+18)/52))
	local spillway = smooth((dist-forge+22)/90)
	local fast = clamp(speed/94,0,1)
	local slipstream = smooth((fast-.19)/.78)
	local reverseThrust = braking and smooth((fast-.27)/.45) or 0
	local envFollow = 1 - math.exp(-dt*6.8)
	local musicFollow = 1 - math.exp(-dt*3.2)
	self.duck = self.duck*math.exp(-dt*4.1)
	local safeGain = self.muted and 0 or 1
	local drivingGain = self.pause and .10*safeGain or safeGain

	self.music.volume = approach(self.music.volume,.98*(1-self.duck*.68)*drivingGain,envFollow)
	self.foley.volume = approach(self.foley.volume,.89*drivingGain,envFollow)
	self.space.volume = approach(self.space.volume,.77*drivingGain,envFollow)
	self.air.volume = approach(self.air.volume,.71*drivingGain*(1-.42*self.duck),envFollow)
	self.cockpit.volume = approach(self.cockpit.volume,.63*drivingGain,envFollow)
	self.low.volume = approach(self.low.volume,.67*drivingGain*(1-.22*self.duck),envFollow)
	self.high.volume = approach(self.high.volume,.58*drivingGain*(1-.22*self.duck),envFollow)
	local cutoff, reverb = 6900-5150*tunnel, .065+.22*tunnel
	if math.abs(cutoff-self.cutoff) > 8 then
		self.cutoff = cutoff
		self.air:setFilterParameter(0,2,cutoff)
	end
	if math.abs(reverb-self.reverb) > .001 then
		self.reverb = reverb
		self.space:setFilterParameter(0,0,reverb)
	end
	local lowPitch = .75+.57*fast+(boosting and .12 or 0)-.08*reverseThrust
	local highPitch = .77+.76*fast+(boosting and .20 or 0)-.14*reverseThrust
	self.low.playSpeed = approach(self.low.playSpeed,lowPitch,envFollow)
	self.high.playSpeed = approach(self.high.playSpeed,highPitch,envFollow)
	self.engineHigh.pan = clamp(lateral*.018,-.42,.42)

	local keepFlight = following or self.pause
	local keepMusic = g.mode == "run" or (self.pause and self.tracks[1].playing)
	local title = g.mode == "title"
	local keepTitle = title or g.mode == "launch" or (self.pause and g.previousMode == "launch")
	local titleGain = title and .84 or (keepTitle and .22 or 0)
	updateTrack(self.title,keepTitle,titleGain,musicFollow)
	updateTrack(self.tracks[1],keepMusic,keepMusic and (.82-.09*tunnel) or 0,musicFollow)
	updateTrack(self.tracks[2],keepMusic,keepMusic and (.05+.73*tunnel) or 0,musicFollow)
	updateTrack(self.tracks[3],keepMusic,keepMusic and (.06+.72*spillway) or 0,musicFollow)
	updateTrack(self.engineLow,keepFlight,keepFlight and .34+.26*fast or 0,envFollow)
	updateTrack(self.engineHigh,keepFlight,keepFlight and .11+.46*fast or 0,envFollow)
	local nozzleGain = keepFlight and (.036+.24*fast+.29*reverseThrust) or 0
	local boostFollow = 1-math.exp(-dt*(boosting and 10 or 4.7))
	updateTrack(self.nozzle,keepFlight,nozzleGain,envFollow)
	updateTrack(self.afterburn,boosting,boosting and (.56+.19*fast) or 0,boostFollow)
	local rushGain = (.70*slipstream+.14*reverseThrust)*(1-.49*tunnel)
	updateTrack(self.rush,keepFlight and rushGain>.004,rushGain,envFollow)
	updateTrack(self.wind,true,(.14+.20*fast)*(1-.63*tunnel),envFollow)
	updateTrack(self.rain,true,(.17+.14*fast)*(1-.95*tunnel),envFollow)

	for _, emitter in ipairs(self.emitters) do
		local ex, ey, ez = emitter.x, emitter.y, emitter.z
		local velocity = emitter.velocity
		if velocity then
			ex, ey, ez = ex+velocity.x*self.timer, ey+velocity.y*self.timer, ez+velocity.z*self.timer
			setPosition(emitter.node,ex,ey,ez)
			emitter.node:setVelocity(velocity.x,velocity.y,velocity.z)
		end
		local dx, dy, dz = ex-x, ey-y, ez-z
		local distanceSq = dx*dx+dy*dy+dz*dz
		local range = emitter.radius
		local active = distanceSq < (range+10)^2
		if active then
			start(emitter.node, emitter.gain, true)
		elseif distanceSq > (range+24)^2 then
			stop(emitter.node)
		end
	end
	if not self.pause then self.timer = self.timer+dt end
end

return Soundscape
