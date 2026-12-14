local D = require('Dora')
local V, C, RGB = D.Vec3, D.Color, D.Color3
local camera=require("STCamera")
local arrival=require("STArrival")
local victory=require("STVictory")
local timing=require("STTiming")
local Stage = require("STStage")
local Scene = {}
Scene.__index = Scene

local function model(name)
    local m = assert(D.Model3D('Models/' .. name .. '.glb'), name)
    D.Director.entry:addChild(m)
    return m
end

function Scene.new()
    local self = setmetatable({units={}, scrap={}, pulses={}, tracks={}, offhand={}, jets={}, hangarModels={}, shake=0, kick=0}, Scene)
    local world = D.Director.entry
    self.camera = D.Camera3D()
    D.View.fieldOfView = 44
    D.View.farPlaneDistance = 400
    D.View.nearPlaneDistance = .1
    D.Director:pushCamera(self.camera)
    D.Director.clearColor = C(0xff223148)
    world.shadowMapSize = 2048
    world:setEnvironmentMap("Models/Lighting.png")
    world:setEnvironmentIntensity(.72, 1.42, 1.11)
    world:setFog(RGB(0x586884), .017, 14, .018, 0, RGB(0xff975e), .8, .88)
    local sun = D.DirectionalLight3D()
    sun.angleX, sun.angleY = -26, 138
    sun.color, sun.intensity = RGB(0xffb676), 7.0
    sun.castShadow, sun.shadowDistance = true, 40
    sun.shadowBias, sun.shadowNormalBias, sun.shadowSoftness = .001, .015, 1.6
    world:addChild(sun)
    self.sun = sun
    local key = D.DirectionalLight3D()
    key.angleX, key.angleY = -38, -47
    key.color, key.intensity = RGB(0xd5e8ff), 2.65
    world:addChild(key)
    self.key=key
    self.sky = model('Dusk')
    self.deck = model('Deck')
    self.hero = model('Strider')
    self.hangarModels.Strider=self.hero
    self:initFX()
    self.overdrive=require("STOverdrive").new()
    self.perkFX=require("STPerkFX").new()
    self:reset()
    return self
end

-- Pose each chassis to keep its dominant hand clear of the pilot panel.
local framing={
    DORA={1,5.86,1.32,1.9}, TOTO={10,6.65,1.34,2.05},
    SERA={20,6.08,1.43,2.02}, TINIE={-13,5.77,1.43,1.73},
    ROLA={-17,5.77,1.33,1.76}, ECHO={-5,6.67,1.41,1.84},
    BLAZE={-12,6.56,1.43,1.82},
}
function Scene:hangar(t)
    local f=framing[self.active.id]
    self.hero.angleY=f[1]+5*math.sin(t*.5)
    local size=D.App.bufferSize
    local fit=math.min(1,size.width*9/(size.height*16))
    self.camera:lookAt(V(-.15,1.40,f[2]/fit),V(-f[4],f[3],0))
    self.flash.color,self.flash.position=RGB(0xffe8d0),V(.65,2.4,2.6)
    self.flash.intensity=self.active.id=="SERA" and 21 or 6
end
local min, max, sin, cos, abs = math.min, math.max, math.sin, math.cos, math.abs
local function emitter(shape,capacity,life,r0,r1,c0,c1,intensity)
    local e = D.Particle3D(capacity)
    e.emitting, e.worldSpace, e.additive = false,true,true
    e.shape,e.lifetime,e.lifetimeVariance=shape,life,life*.24
    e.startSize,e.endSize=r0,r1
    e.startColor,e.endColor,e.emissiveIntensity=C(c0),C(c1),intensity
    e.velocity,e.velocityVariance,e.gravity,e.spawnBox=V(0,0,0),V(0,0,0),V(0,0,0),V(0,0,0)
    D.Director.entry:addChild(e)
    return e
end

local function ribbon(width,lifetime)
    local trail=D.Trail3D(36)
    trail.width,trail.endWidth,trail.lifetime=width,.008,lifetime
    trail.minDistance,trail.emitting,trail.additive=.014,false,true
    D.Director.entry:addChild(trail)
    return trail
end

local function point(color,range,intensity)
    local light=D.PointLight3D()
    light.color,light.range,light.intensity=RGB(color),range,intensity
    D.Director.entry:addChild(light)
    return light
end

function Scene:stage(mission)
    self.environment:load(self,mission)
end

function Scene:initFX()
    self.environment=Stage.new(model,emitter,point)
    local P=D.Particle3D
    self.sparks=emitter(P.Streak,840,.39,.055,.004,0xfffff3b4,0x00ff3e0b,4)
    self.sparks.velocity,self.sparks.velocityVariance,self.sparks.gravity=V(0,3,0),V(8,7,8),V(0,-22,0)
    self.sparks.streakLength=1.16
    self.blast=emitter(P.Orb,330,.34,1.22,.08,0xc4ff943e,0x00f52900,3)
    self.blast.velocity,self.blast.velocityVariance=V(0,2,0),V(2.7,2.5,2.7)
    self.smoke=emitter(P.Orb,240,.88,.72,2.6,0x99404754,0x00232127,1)
    self.smoke.additive=false
    self.smoke.velocity,self.smoke.velocityVariance=V(0,2.4,0),V(1.7,1.5,1.7)
    self.fireflies=emitter(P.Orb,200,1.65,.038,0,0xffffc777,0x00ff5136,2.1)
    self.fireflies.velocity,self.fireflies.velocityVariance=V(-1.3,.84,0),V(.62,.58,.42)
    self.fireflies.spawnBox=V(19,5,12)
    self.fireflies.rate,self.fireflies.emitting=42,true
    self.fireflies.position=V(0,2,0)
    self.fireflies:emit(45)
    self.aura=emitter(P.Orb,260,.14,.38,.02,0x90bbfaff,0x0033cdff,2.7)
    self.burst=emitter(P.Streak,400,.49,.062,.004,0xffd1f8ff,0x009eeaff,4)
    self.burst.velocity,self.burst.velocityVariance=V(0,2,0),V(12,6,12)
    self.burst.streakLength=2.4
    for i=1,3 do
        self.tracks[i]=ribbon(i==1 and .32 or .095,.19-i*.015)
        self.offhand[i]=ribbon(i==1 and .28 or .095,.19-i*.015)
    end
    for i=1,2 do self.jets[i]=ribbon(.18,.22) end
    self.rim=point(0x79e4ff,5,10)
    self.flash=point(0xffaa56,8,0)
    self.pilotRing=model("Pulse")
    self.slash=model("Arc")
    self.claws=model("Claw")
    self.slash.visible,self.claws.visible=false,false
    self.sweep=self.slash
end

local function alpha(rgb,a)
    return C(RGB(rgb),math.floor(a))
end

function Scene:suit(pilot)
    if self.active==pilot then return end
    self.active=pilot
    self.hero.visible=false
    self.hero.speed=0
    self.sweep.visible=false
    self.sweep=pilot.id=="BLAZE" and self.claws or self.slash
    local hero=self.hangarModels[pilot.model]
    if not hero then
        hero=model(pilot.model)
        self.hangarModels[pilot.model]=hero
    end
    self.hero=hero
    hero.visible,hero.speed=true,1
    hero.position,hero.angles=V(0,0,0),V(0,0,0)
    hero:play("Idle",true,0)
    self.heroAnim,self.heroAction,self.heroSpeed="Idle",0,1
    self.hero:getMaterial(0).baseColor=alpha(pilot.paint,255)
    local trim=alpha(pilot.trim,255)
    -- Material factors use linear RGB. Keep the saturated trim distinct from bare metal.
    local function linear(c) return math.floor(255*(c/255)^2.2+.5) end
    self.hero:getMaterial(1).baseColor=C(linear(trim.r),linear(trim.g),linear(trim.b),255)
    local glow=self.hero:getMaterial(2)
    glow.baseColor,glow.emissive,glow.emissiveIntensity=alpha(pilot.color,255),RGB(pilot.color),3
    for _,trails in ipairs({self.tracks,self.offhand,self.jets}) do
        for i,trail in ipairs(trails) do
            trail:clear()
            trail.color=alpha(i==2 and 0xeaffff or pilot.color,215)
            trail.endColor=alpha(pilot.color,0)
            trail.emissiveIntensity=2.8
        end
    end
    self.aura.startColor,self.aura.endColor=alpha(pilot.color,138),alpha(pilot.color,0)
    self.burst.startColor,self.burst.endColor=alpha(pilot.color,255),alpha(pilot.color,0)
    self.rim.color=RGB(pilot.color)
    self.pilotRing:getMaterial(0).baseColor=alpha(pilot.color,150)
    self.pilotRing:getMaterial(0).emissive=RGB(pilot.color)
end

local function removeUnit(u)
    if u.warn then u.warn:removeFromParent() end
    if u.mark then u.mark:removeFromParent() end
    u.m:removeFromParent()
end
function Scene:clearField()
    self.overdrive:reset()
    self.perkFX:reset()
    for _,list in ipairs({self.units,self.scrap,self.pulses}) do
        for _,u in pairs(list) do removeUnit(u) end
    end
    self.units,self.scrap,self.pulses={},{},{}
    for _,list in ipairs({self.tracks,self.offhand,self.jets}) do
        for _,t in ipairs(list) do t:clear() end
    end
    for _,fx in ipairs({self.sparks,self.aura,self.smoke,self.blast,self.burst}) do fx:clear() end
    self.sweep.visible=false
    self.pilotRing.visible=false
    self.shake,self.kick,self.flash.intensity=0,0,0
end
function Scene:reset()
    arrival.finish(self)
    victory.finish(self)
    self:clearField()
    self:stage(nil)
    self.cx,self.cz,self.kick,self.shake,self.rangeZoom=0,4,0,0,0
    self.beaconLift=0
    self.hero.position,self.hero.angles=V(0,0,0),V(0,0,0)
    self.hero.speed=1
    self.hero:play("Idle",true,0)
    self.heroAnim,self.heroAction,self.heroSpeed="Idle",0,1
    self.rim.position=V(-1,1.6,1)
    self.rim.intensity=1.3
    self.fireflies.position=V(0,2,0)
end

function Scene:pulse(e,radius,color,inward)
    local m=model("Pulse")
    m.position=V(e.x,.09,e.z)
    m:getMaterial(0).emissive=RGB(color)
    m:getMaterial(0).emissiveIntensity=2.5
    self.pulses[#self.pulses+1]={m=m,color=color,t=0,radius=radius,inward=inward}
end

local enemies={charger="Charger",gunner="Gunner",shield="Shield"}
local bosses={[2]="Breaker",[4]="Iris",[5]="Titan",[7]="Beacon"}
function Scene.collectCombatModels(mission,add)
    for _,name in pairs(enemies) do add(name) end
    add("Raid")
    if not mission then add("Titan")
    elseif bosses[mission.id] then add(bosses[mission.id]) end
    Stage.collectModels(mission,add)
end
local function enemyModel(e)
    local name=e.boss and (bosses[e.chapter] or "Titan") or enemies[e.role] or "Raid"
    local m=model(name)
    if e.marked then
        m.scale=V(1.16,1.16,1.16)
    elseif e.elite and not enemies[e.role] then
        m.scale=V(1.23,1.23,1.23)
        m:getMaterial(1).baseColor=C(0xffff990f)
        m:getMaterial(2).emissive=RGB(0xffc53d)
    end
    return m,name
end
function Scene:handle(event,pilot,b)
    local e,kind=event.who,event.kind
    if kind=="perk" then self.perkFX:event(event,b);return end
    if kind=="portrait" then
        -- Keep the previous swing and explosions out of the reverse shot.
        for _,list in ipairs({self.tracks,self.offhand,self.jets}) do
            for _,trail in ipairs(list) do trail:clear() end
        end
        for _,fx in ipairs({self.sparks,self.smoke,self.blast,self.burst,self.aura}) do fx:clear() end
        self.shake,self.kick,self.flash.intensity=0,0,0
        return
    end
    if kind=="spawn" then
        local m=enemyModel(e)
        local u={m=m, drop=e.id>12 and 3 or 0}
        self.units[e]=u
        if e.marked then
            u.mark=model("Sigil")
            local top=u.mark:getMaterial(1)
            top.baseColor=alpha(0xffca35,255)
            top.emissive,top.emissiveIntensity=RGB(0xffa311),2.8
        end
        m.updateWhenVisible=true
    elseif kind=="kill" then
        local u=self.units[e]
        self.units[e]=nil
        u.t,u.x,u.z,u.y=0,e.x,e.z,e.y
        u.vx,u.vz,u.lift=e.vx,e.vz,math.max(.84,e.vy*.22)
        if u.warn then u.warn.visible=false end
        if u.mark then u.mark.visible=false end
        self.scrap[#self.scrap+1]=u
        local pos=V(e.x,(e.boss and e.chapter==7 and 4.9 or 1.2)+e.y,e.z)
        self.blast:emitAt(pos,e.boss and 42 or 10)
        self.smoke:emitAt(pos,6)
        self.sparks:emitAt(pos,16)
        self.flash.color,self.flash.position,self.flash.intensity=RGB(0xff8840),pos,96
    elseif kind=="hit" then
        local pos=V(e.x,e.y+(e.boss and 2.2 or 1.2),e.z)
        self.sparks:emitAt(pos,18)
        self.aura:emitAt(pos,4)
        self.shake=max(self.shake,.075)
        self.kick=max(self.kick,.24)
    elseif kind=="hurt" or kind=="lost" then
        self.sparks:emitAt(V(e.x,1,e.z),38)
        self.shake=.22
        if kind=="lost" then self.blast:emitAt(V(e.x,1,e.z),25) end
    elseif kind=="beam" or kind=="cone" then
        local move=event.value
        local beam=move.beam
        local m=model(beam and "Beam" or "Wave")
        m.angleY=math.deg(math.atan(e.dx,e.dz))
        local tip=self.hero:getBoneWorldPosition("Tip")
        m.position=beam and tip or V(e.x,1.28,e.z)
        local color=pilot.color
        m:getMaterial(0).emissive=RGB(color)
        m:getMaterial(0).emissiveIntensity=2.3
        local length=move.radius
        if beam then
            local dx,dz=e.x+e.dx*length-tip.x,e.z+e.dz*length-tip.z
            local dy=1.18-tip.y
            local yz=dy*dy+dz*dz
            length=math.sqrt(dx*dx+yz)
            m.angleY=math.deg(math.atan(dx,math.sqrt(yz)))
            m.angleX=math.deg(math.atan(-dy,dz))
        end
        self.pulses[#self.pulses+1]={m=m,color=color,t=0,radius=length,beam=beam,
            life=move.heavy and .33 or .16,cone=move.cone}
        self.burst:emitAt(tip,move.heavy and 30 or 10)
        self.flash.position,self.flash.color,self.flash.intensity=tip,RGB(color),move.heavy and 94 or 40
        self.kick=move.heavy and .6 or .18
    elseif (kind=="land" or kind=="ignite") and b and timing.entrance(b).clip then
        -- These cues need the animated joints for this frame, sampled in play().
        return
    elseif kind=="land" then
        self:pulse(e,5.4,pilot.color)
        local pos=V(e.x,.18,e.z)
        self.sparks:emitAt(pos,64)
        self.smoke:emitAt(pos,12)
        self.burst:emitAt(pos,48)
        self.flash.position,self.flash.color,self.flash.intensity=pos,RGB(pilot.color),76
        self.shake=.16
    elseif kind=="ignite" then
        self.aura:emitAt(self.hero:getBoneWorldPosition("Head"),9)
    elseif kind=="ready" then
        arrival.finish(self)
        self.environment.sky.angleY=0
        self.environment.sky.scale=V(1,1,1)
        for _,trail in ipairs(self.jets) do trail:clear() end
        self.hero.angles=V(0,180,0)
        self.shake,self.flash.intensity=0,0
    elseif kind=="guard" then
        self.sparks:emitAt(V(e.x+e.dx,1.48,e.z+e.dz),32)
        self:pulse(e,2.35,0xffde48)
    elseif kind=="shock" or kind=="ring" or kind=="switch" or kind=="perfect" or kind=="pull" then
        local color=kind=="shock" and 0xff3a22 or pilot.color
        self:pulse(e,event.value or 4,color,kind=="pull")
        self.burst:emitAt(V(e.x,1,e.z),event.value and 72 or 35)
        self.flash.color,self.flash.position,self.flash.intensity=RGB(color),V(e.x,2,e.z),100
        self.shake=max(self.shake,.12)
    elseif kind=="capture" or kind=="breach" or kind=="flare" or kind=="enrage" then
        local rgb=kind=="capture" and 0x58ffbd or kind=="breach" and 0xff5151 or kind=="flare" and pilot.color or 0xff8b29
        local pos=V(e.x,1.2,e.z)
        self:pulse(e,kind=="flare" and event.value or kind=="enrage" and 6 or 3.8,rgb)
        self.burst:emitAt(pos,kind=="enrage" and 95 or 40)
        self.flash.position,self.flash.color,self.flash.intensity=pos,RGB(rgb),69
        if kind=="enrage" and self.units[e] then
            local glow=self.units[e].m:getMaterial(2)
            glow.emissive,glow.emissiveIntensity=RGB(event.value==3 and 0xff300a or 0xff8314),4
        end
    elseif kind=="move" then
        if event.value=="boost" then self.burst:emitAt(V(e.x,.5,e.z),23) end
        if event.value=="ultimate" then self:pulse(e,3,pilot.color) end
    end
end

local function face(m, dx, dz)
    m.angleY=math.deg(math.atan(dx,dz))
end

-- Match the chapter 7 rush, target lock and ground shock in STEnemies.
local beaconAttacks={"Attack","LockOn","Shockwave"}

-- A dash can put the whole wingspan between the follow camera and the pilot.
-- Fade only this instance. The last material is the translucent lens flare.
local function beaconVisibility(u,e,p)
    local dx,dz=abs(e.x-p.x),e.z-p.z
    local overlap=min(dz-.65,14-dz,min(5.6,2.6+.68*dz)-dx)
    local opacity=math.floor(255-234*max(0,min(1,overlap)))
    if opacity==(u.opacity or 255) then return end
    u.opacity=opacity
    local m=u.m
    for i=0,m.materialCount-1 do
        local mat=m:getMaterial(i)
        mat.alphaMode=(opacity<255 or i==m.materialCount-1) and D.Material3D.Blend or D.Material3D.Opaque
        mat.baseColor=alpha(0xffffff,opacity)
    end
end

function Scene:enemies(b,dt,stopped)
    local portrait=timing.inPortrait(b)
    local landing=b.entryTime and b.entryTime<timing.entrance(b).exit
    for e,u in pairs(self.units) do
        local m=u.m
        m.visible=not (portrait or landing)
        if u.mark then u.mark.visible=m.visible end
        u.drop=max(0,u.drop-dt*14)
        m.position=V(e.x,e.y+u.drop,e.z)
        face(m,e.dx,e.dz)
        if u.mark then u.mark.position=V(e.x,e.y+u.drop+3.27+.12*sin(b.time*6),e.z) end
        m.angleX=e.stunned>0 and -min(48,20+e.y*34) or 0
        if u.anim~=e.anim or u.attackId~=e.attackId then
            u.anim,u.attackId=e.anim,e.attackId
            local attacking=e.anim=="Attack"
            local clip=e.anim
            if attacking and e.boss and e.chapter==7 then
                clip=beaconAttacks[(e.turn-1)%3+1]
            end
            local duration=m:play(clip,not attacking,.075)
            u.rate=attacking and duration/e.duration or 1
        end
        m.speed=(stopped or b.ice>0) and 0 or u.rate*(b.slow>0 and .24 or b.ultimate>0 and .15 or 1)
        local warning=e.attack>0 and not e.struck
        local lit=e.flash>0 and 0xff6134 or b.ice>0 and 0x229bfc or warning and 0xff2711 or 0
        if lit~=u.lit then
            u.lit=lit
            local layer=m:getMaterial(1)
            layer.emissive=RGB(lit)
            layer.emissiveIntensity=e.flash>0 and .96 or .53
        end
        if e.boss and e.chapter==7 then beaconVisibility(u,e,b.player) end
        if warning then
            if not u.warn then
                u.warn=model("Pulse")
                u.warn:getMaterial(0).emissive=RGB(0xff1c04)
            end
            local at=e.zone or e
            local r=e.zone and e.zone.radius or e.boss and e.reach or e.radius+ .42
            u.warn.visible=m.visible
            u.warn.scale=V(r,1,r)
            u.warn.position=V(at.x,.085,at.z)
            u.warn.angleY=90*b.time
            u.warn:getMaterial(0).baseColor=alpha(0xff2c12,140+110*min(1,2*(1-e.attack/e.duration)))
        elseif u.warn then u.warn.visible=false end
    end
    for i=#self.scrap,1,-1 do
        local u=self.scrap[i]
        u.m.visible=not portrait
        u.t=u.t+dt
        local f=min(1,u.t/.4)
        local scale=1-f*f
        u.m.scale=V(scale,scale,scale)
        local flight=(1-math.exp(-5*u.t))/5
        u.m.position=V(u.x+u.vx*flight,u.y+sin(f*math.pi)*u.lift,u.z+u.vz*flight)
        u.m.angleX=-123*f
        if f==1 then removeUnit(u);table.remove(self.scrap,i) end
    end
    for i=#self.pulses,1,-1 do
        local u=self.pulses[i]
        u.m.visible=not portrait
        u.t=u.t+dt
        local f=min(1,u.t/(u.life or .44))
        local r=u.radius*(u.inward and (1-f)^2 or 1-(1-f)^3)
        if u.beam then
            local width=u.beam*(1-f*f)
            u.m.scale=V(width,width,u.radius)
        else
            u.m.scale=V(r,u.cone and 3 or 1,r)
        end
        u.m:getMaterial(0).baseColor=alpha(u.color,255*(1-f))
        if f==1 then removeUnit(u);table.remove(self.pulses,i) end
    end
end

local function traceBlade(self,m,trails,suffix)
    local a,c=m:getBoneWorldPosition("Tip"..suffix),m:getBoneWorldPosition("Edge"..suffix)
    for i,trail in ipairs(trails) do
        local f=(i-1)*.22
        trail:addPoint(V(a.x+(c.x-a.x)*f,a.y+(c.y-a.y)*f,a.z+(c.z-a.z)*f))
    end
    self.aura:emitAt(a,2)
end

function Scene:play(b,dt)
    self.environment:fitCamera()
    if b.victoryTime then
        self.environment:update(self,b,b.phase=="paused")
        victory.play(self,b,model,enemyModel)
        return
    end
    victory.finish(self)
    local p,act,m=b.player,b.action,self.hero
    local finished=b.phase=="won" or b.phase=="lost"
    if finished then act=nil end
    local portrait=timing.inPortrait(b)
    local stopped=b.phase=="paused" or b.phase=="draft" or (b.phase=="play" and b.stop>0)
    if stopped then dt=0 end
    self:enemies(b,dt,portrait or stopped or b.entryTime~=nil)
    self.environment:update(self,b,portrait or stopped)
    self.perkFX:update(b,dt,portrait)
    local id=b.pilot.id
    local target=id=="TINIE" and 3.2 or id=="ECHO" and 1.15 or 0
    if b.entryTime then
        self.rangeZoom=target
        local shot=timing.entrance(b)
        if shot.clip then arrival.play(self,b,shot,dt)
        else camera.drop(self,b,dt) end
        return
    end
    if finished and self.heroAnim~="Idle" then
        self.heroAnim,self.heroSpeed="Idle",1
        m:play("Idle",true,.2)
    elseif not finished and (self.heroAnim~=p.anim or self.heroAction~=b.actionCount) then
        self.heroAnim,self.heroAction=p.anim,b.actionCount
        m:play(p.anim,not act,portrait and 0 or act and .045 or .12)
        self.heroSpeed=act and m:getAnimationDuration(p.anim)/act.duration or (p.anim=="Run" and b.pilot.speed or 1)
        if act then
            for _,trail in ipairs(self.tracks) do trail:clear() end
            for _,trail in ipairs(self.offhand) do trail:clear() end
        end
    end
    m.speed=stopped and 0 or self.heroSpeed or 1
    local dash=act and p.anim=="Boost"
    local progress=act and act.elapsed/act.duration or 0
    local slash=act and not dash and progress>.14 and progress<.82
    local jump=0
    if act and p.anim=="Heavy" and progress<.4 then
        local height=id=="DORA" and 1.05 or id=="BLAZE" and 1.17 or id=="TOTO" and .38 or 0
        jump=height*sin(progress*math.pi*2.5)
    end
    if id=="ECHO" and (dash or (act and act.move.lane)) then
        jump=sin(math.pi*progress)*.48
    end
    m.position=V(p.x,jump,p.z)
    face(m,p.dx,p.dz)
    local ox,oy,oz,ty=self.overdrive:update(b,dt,self.hero)
    self.pilotRing.visible=not portrait
    self.pilotRing.position=V(p.x,.052,p.z)
    self.pilotRing.angleY=-36*b.time
    self.pilotRing.scale=V(1.28,1,1.28)
    local arc=self.sweep
    arc.visible=slash and not act.move.beam and id~="ROLA" and id~="TINIE"
        and (p.anim~="Heavy" or act.move.pull or act.move.barrage) and progress>=.25
    if arc.visible then
        local f=(progress-.25)/.57
        local r=act.move.radius*(.49+.59*(1-(1-f)^3))
        if act.move.pull then r=r*(1.03-.68*f) end
        local sign=p.anim=="Slash" and 1 or -1
        arc.position=V(p.x,1.38,p.z)
        arc.scale=V(r,(id=="BLAZE" and 1 or r)*sign,r)
        arc.angleY=math.deg(math.atan(p.dx,p.dz))+sign*(.35-f)*(act.move.pull and 340 or 116)
        local mat=arc:getMaterial(0)
        mat.baseColor=alpha(b.pilot.color,math.min(255,255*math.sin(f*math.pi)^.56*1.15))
        mat.emissive=RGB(b.pilot.color)
        mat.emissiveIntensity=1.75
    end
    if dt>0 and slash then
        if act.move.beam then
            if progress<.4 then self.aura:emitAt(m:getBoneWorldPosition("Tip"),act.move.heavy and 7 or 2) end
        else
            if not b.pilot.dual or p.anim~="Reverse" then traceBlade(self,m,self.tracks,"") end
            if b.pilot.dual and p.anim~="Slash" then traceBlade(self,m,self.offhand,"L") end
        end
    end
    if dt>0 and not portrait then
        for i,name in ipairs({"JetL","JetR"}) do
            local pos=m:getBoneWorldPosition(name)
            self.aura:emitAt(pos,dash and 4 or 1)
            if dash or p.anim=="Run" then self.jets[i]:addPoint(pos) end
        end
    end
    self.rim.position=V(p.x+p.dx*1.4,1.45,p.z+p.dz*1.4)
    self.rim.intensity=slash and 48 or dash and 38 or 7
    self.flash.intensity=self.flash.intensity*math.exp(-10*dt)
    self.fireflies.position=V(p.x,2,p.z-3)
    self.shake=self.shake*math.exp(-13*dt)
    self.kick=self.kick*math.exp(-8*dt)
    self.cx=self.cx+(p.x-self.cx)*(1-math.exp(-10*dt))
    self.cz=self.cz+(p.z-self.cz)*(1-math.exp(-10*dt))
    local sx,sy=self.shake*sin(b.time*109),self.shake*cos(b.time*137)
    local ult=b.ultimate>0 and sin(math.pi*timing.progress(b)) or 0
    local x,z=self.cx,self.cz
    local zoom=b.boss and b.boss.hp>0 and min(1.6,math.max(0,1.85-b.waveTitle)*3) or 0
    -- Pull back so a ranged pilot can see more of the line of fire.
    self.rangeZoom=self.rangeZoom+(target-self.rangeZoom)*(1-math.exp(-dt*5))
    zoom=zoom+self.rangeZoom
    if b.terrain and b.terrain.rects then zoom=zoom+1 end
    -- Leave headroom for the guardian while keeping the player's feet in view.
    local lift=0
    if b.boss and b.boss.chapter==7 and b.boss.hp>0 then
        lift=2.5*min(1,max(0,(p.z-b.boss.z+3)/5))
    end
    self.beaconLift=self.beaconLift+(lift-self.beaconLift)*(1-math.exp(-dt*6))
    zoom=zoom+self.beaconLift*.4
    local eye=V(x+sx+ult*3+ox,6.85+sy-ult*2+zoom*.82+oy,z+10.7-self.kick-ult*2+zoom+oz)
    local look=V(x+sx*.42,1+sy*.45+ty+self.beaconLift*(1-ult),z-1.72+ult*1.4-self.rangeZoom*.74)
    if b.ultimate>0 and not finished then camera.strike(self,b,eye,look)
    else self.camera:lookAt(eye,look) end
end
return Scene
