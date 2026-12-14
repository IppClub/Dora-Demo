-- Map-specific geometry, lighting, weather and tactical beacons.
local D=require("Dora")
local Terrain=require("STTerrain")
local timing=require("STTiming")
local RGB,C,V=D.Color3,D.Color,D.Vec3
local sin,max=math.sin,math.max
local Stage={}
Stage.__index=Stage

-- The whole campaign takes place on one artificial archipelago, between
-- the last launch at sunset and the first sunlight hitting the orbital lift.
local locations={
    {fog=0x586884, density=.017, sky=0xffffff, sun=0xffb676, lux=7, key=0xd5e8ff, lamps=0x9addff, floor=0xffffff, dust=0xffc777},
    {prop="Pier",fog=0x20466c, density=.028, sky=0xe3edff, sun=0x79baff, lux=4.7, key=0x7adeff, lamps=0x43fff7, floor=0x75b6ea, rain=260},
    {prop="Dishes",fog=0x493f75, density=.024, sky=0xffacec, sun=0xd19eff, lux=4.4, key=0x8baeff, lamps=0xcf89ff, floor=0xc4a3f4, dust=0xc79dff},
    {prop="Smelter",fog=0x88382a, density=.023, sky=0xdf291a, sun=0xff7022, lux=6.2, key=0xffb070, lamps=0xff5b12, floor=0xffb793, dust=0xff6320},
    {prop="Tempest",fog=0x304472, density=.033, sky=0xbac9ee, sun=0x6c9fff, lux=4.2, key=0xb4ceff, lamps=0x66bcff, floor=0x96b4f0, rain=640},
    {prop="Reactor",fog=0x174b56, density=.022, sky=0x8cffd3, sun=0x8fffea, lux=4.5, key=0x88cbff, lamps=0x1bffd8, floor=0x87dcca, dust=0x45fff5},
    {prop="Orrery",fog=0xc6a093, density=.015, sky=0xffecbb, sun=0xffd084, lux=7.2, key=0xfff6e8, lamps=0xffde73, floor=0xffefcc, dust=0xffeca1},
}
local function atNight(id)
    return id==2 or id==3 or id==5 or id==6
end
function Stage.collectModels(mission,add)
    if not mission then return end
    if atNight(mission.id) then add("Midnight") end
    local map=Terrain.get(mission)
    if map.rects then add("Horizon");add(map.model) end
    local location=locations[mission.id]
    if location.prop then add(location.prop) end
    if mission.kind=="relay" then add("Station")
    elseif mission.kind=="defend" then add("Haven") end
end
local function tint(color,opacity)
    return C(RGB(color),math.floor(opacity))
end
local function glow(m,id,color,power)
    local mat=m:getMaterial(id)
    mat.emissive,mat.emissiveIntensity=RGB(color),power
end
function Stage.new(model,emitter,point)
    return setmetatable({model=model,emitter=emitter,point=point,nodes={}},Stage)
end
function Stage:add(m)
    self.nodes[#self.nodes+1]=m
    return m
end
function Stage:clear()
    for _,m in ipairs(self.nodes) do m:removeFromParent() end
    self.nodes={}
    self.weather,self.marker,self.circle,self.indicator,self.lamp=nil,nil,nil,nil,nil
    self.pylon=nil
    self.chapter=0
end
function Stage:load(scene,mission)
    self:clear()
    local id=mission and mission.id or 0
    self.chapter=id
    local location=locations[id] or locations[1]
    self.location=location
    local world=D.Director.entry
    world:setFog(RGB(location.fog),location.density,14,.018,0,RGB(id==0 and 0xff975e or location.sun),.8,.88)
    local energy=(id==2 or id==5) and .64 or 1
    world:setEnvironmentIntensity(.72*energy,1.42*energy,1.11*energy)
    local night=atNight(id)
    scene.sky.visible=not night
    local sky=night and self:add(self.model("Midnight")) or scene.sky
    self.sky=sky
    sky.angleY=0
    sky.scale=V(1,1,1)
    sky:getMaterial(0).baseColor=tint(location.sky,255)
    scene.sun.color,scene.sun.intensity=RGB(location.sun),location.lux
    scene.sun.angleX,scene.sun.angleY=id==7 and -14 or -26,id==7 and -125 or 138
    scene.key.color=RGB(location.key)
    scene.key.intensity=night and 3.85 or 2.65
    local map=Terrain.get(mission)
    scene.deck.visible=not map.rects
    if map.rects then
        self:add(self.model("Horizon"))
        local road=self:add(self.model(map.model))
        glow(road,4,location.lamps,2.2)
        road:getMaterial(4).baseColor=tint(location.lamps,255)
        local metal=road:getMaterial(7)
        metal.baseColor=tint(location.floor,255)
        metal.metallic,metal.roughness=.44,.64
    else
        local mat=scene.deck:getMaterial(0)
        mat.baseColor,mat.roughness=tint(location.floor,255),location.rain and .52 or 1
        glow(scene.deck,10,location.lamps,location.rain and 5 or 2.8)
    end
    if location.prop then
        local prop=self:add(self.model(location.prop))
        prop:getMaterial(4).baseColor=tint(location.lamps,255)
        glow(prop,4,location.lamps,2.4)
    end
    local motes=scene.fireflies
    motes.emitting=not location.rain
    motes.startColor=tint(location.dust or 0xffc777,185)
    motes.rate=id==4 and 95 or 42
    motes.velocity=V(-1.3,id==4 and 2.6 or .84,0)
    if location.rain then
        local rain=self:add(self.emitter(D.Particle3D.Streak,650,.54,.018,.012,0x6ab8daff,0x066a94cb,1.14))
        rain.velocity,rain.velocityVariance=V(id==5 and -9 or -4,-25,.5),V(1.6,1.6,.75)
        rain.spawnBox=V(33,2,30)
        rain.rate,rain.streakLength,rain.emitting=location.rain,1.36,true
        rain.position=V(0,10,-1)
        self.weather=rain
    end
    if map.rects then
        self.pylon=self:add(self.point(location.lamps,11,30))
    end
    self.baseFov=id==0 and 44 or map.rects and 49 or 46
    self.fit=nil
    D.View.fieldOfView=self.baseFov
end

-- Keep the same horizontal combat area inside the 16:9 HUD on narrow screens.
function Stage:fitCamera()
    local size=D.App.bufferSize
    local fit=math.min(1,max(.2,size.width*9/(16*max(1,size.height))))
    if self.fit==fit then return end
    self.fit=fit
    D.View.fieldOfView=math.deg(2*math.atan(math.tan(math.rad(self.baseFov*.5))/fit))
end

function Stage:objective(o,t)
    if not self.marker then
        self.marker=self:add(self.model(o.kind=="relay" and "Station" or "Haven"))
        self.circle=self:add(self.model("Pulse"))
        self.indicator=self:add(self.model("Sigil"))
        self.lamp=self:add(self.point(0x48ffea,5.5,26))
        self.marker.angleY=-23
    end
    local captured=o.progress and o.progress>=1
    local rgb=captured and 0x88ff71 or o.hp and o.hp<35 and 0xffac41 or 0x35ffdd
    self.lamp.color,self.lamp.position=RGB(rgb),V(o.x,2.28,o.z)
    self.lamp.intensity=27+7*sin(t*4)
    self.marker.position=V(o.x,.025,o.z)
    if o.progress then self.marker.angleY=-t*42 end
    self.indicator.position=V(o.x,(o.progress and 2.75 or 1.97)+.092*sin(t*5),o.z)
    self.indicator.visible=not captured
    self.indicator:getMaterial(1).baseColor=tint(rgb,255)
    glow(self.indicator,1,rgb,2)
    self.circle.position=V(o.x,.055,o.z)
    self.circle.scale=V(o.radius,1,o.radius)
    self.circle.angleY=t*23
    self.circle:getMaterial(0).baseColor=tint(rgb,200+45*sin(t*4))
    glow(self.circle,0,rgb,1.65)
end

function Stage:update(scene,b,stopped)
    local id,t=self.chapter,b.time
    if id==0 then return end
    local p=b.player
    if self.weather then
        self.weather.emitting=not stopped
        self.weather.position=V(p.x+2,10,p.z-3)
    end
    if self.pylon then
        -- Under-deck spill along the machinery side of the route.
        self.pylon.position=V(p.x+6,.96,p.z-4)
        self.pylon.intensity=26+10*sin(t*2.7)
    end
    if id==5 then
        local strike=t%6.8
        local arc=max(0,1-math.abs(strike-4.7)*4)+max(0,1-math.abs(strike-5.05)*8)*.43
        scene.sun.intensity=self.location.lux+6*arc
    end
    if b.objective and b.objective.x then
        -- The first rescue pod sits between the reverse camera and the pilot.
        -- Let the objective enter with the enemies on the over-shoulder cut.
        local framed=b.victoryTime~=nil or (b.entryTime and b.entryTime<timing.entrance(b).exit) or
            timing.inPortrait(b)
        if not framed then self:objective(b.objective,t) end
        if self.marker then
            self.marker.visible=not framed
            self.circle.visible=not framed
            if framed then self.indicator.visible=false; self.lamp.intensity=0 end
        end
    end
end
return Stage
