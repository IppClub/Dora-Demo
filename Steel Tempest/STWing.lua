-- One temporary reinforcement. Its animation is sampled from the combat timer,
-- so pausing or abandoning an encounter cannot leave a flying unit behind.
local D=require("Dora")
local pilots=require("STPilots")
local Timing=require("STTiming")
local V,C,RGB=D.Vec3,D.Color,D.Color3
local sin,pi,min,max=math.sin,math.pi,math.min,math.max
local Wing={}
Wing.__index=Wing

local function pace(t,a,b)
    return min(1,max(0,(t-a)/(b-a)))
end
local function ease(t,a,b)
    local f=pace(t,a,b)
    return f*f*(3-2*f)
end
local function rgba(color,opacity)
    return C(RGB(color),math.floor(min(1,max(0,opacity))*255))
end

function Wing.new()
    return setmetatable({parts={}},Wing)
end

function Wing:reset()
    for _,node in ipairs(self.parts) do node:removeFromParent() end
    self.parts={}
    self.suit,self.first,self.second,self.column,self.ring=nil,nil,nil,nil,nil
    self.lamp,self.clip,self.slot,self.last=nil,nil,nil,nil
end

function Wing:begin(a)
    local pilot=pilots[a.slot]
    local function add(node)
        self.parts[#self.parts+1]=node
        D.Director.entry:addChild(node)
        return node
    end
    local function model(name)
        return add(assert(D.Model3D("Models/"..name..".glb"),name))
    end
    self.slot,self.color=a.slot,pilot.color
    -- Fly in on the open side, never from directly in front of the camera.
    self.side=a.dx>.12 and -1 or 1
    local suit=model(pilot.model)
    self.suit=suit
    suit.speed=0
    suit.scale=V(.87,.87,.87)
    suit:getMaterial(0).baseColor=rgba(pilot.paint,1)
    local c=rgba(pilot.trim,1)
    local function linear(v) return math.floor(255*(v/255)^2.2+.5) end
    suit:getMaterial(1).baseColor=C(linear(c.r),linear(c.g),linear(c.b),255)
    local glow=suit:getMaterial(2)
    glow.baseColor,glow.emissive,glow.emissiveIntensity=rgba(self.color,1),RGB(self.color),3

    local function effect(name)
        local m=model(name)
        local mat=m:getMaterial(0)
        mat.emissive,mat.emissiveIntensity=RGB(self.color),1.85
        return m
    end
    self.first,self.second=effect("Beam"),effect("Beam")
    self.column,self.ring=effect("Beam"),effect("Pulse")
    self.lamp=add(D.PointLight3D())
    self.lamp.range,self.lamp.color=6,RGB(self.color)
end

local function jet(m,anchor,color,boost,side)
    local w=.16+boost*.18
    m.position=anchor
    m.angles=V(74,0,side*(6+boost*24))
    m.scale=V(w,w,.74+2.32*boost)
    m:getMaterial(0).baseColor=rgba(color,.76+.22*boost)
end

function Wing:update(b,dt)
    local a=b.assist
    if not a or b.victoryTime or Timing.inPortrait(b) or a.t>=1.85 or b.phase=="won" or b.phase=="lost" then
        if self.suit then self:reset() end
        return
    end
    local t=a.t
    if self.slot~=a.slot or (self.last and t<self.last) then
        self:reset()
        self:begin(a)
    end
    if t==self.last then return end
    self.last=t
    local suit,side=self.suit,self.side
    local incoming=(1-pace(t,0,.47))^2
    local outgoing=pace(t,1.23,1.85)^2
    local boost=max(incoming,outgoing)
    local drop=ease(t,.50,.72)*(1-ease(t,.72,1.06))
    local x=a.x+side*(2.78+incoming*6.8+outgoing*4.5)
    local y=1.08+.09*sin(t*8)-.72*drop+incoming*5.3+outgoing*10
    local z=a.z-1.05-outgoing*5
    -- If the player moves toward the landing point, drift outward to keep
    -- both silhouettes readable. The shock wave stays at the call position.
    local p=b.player
    local overlap=1-ease(math.abs(x-p.x),0,2.54)
    x=x+side*overlap*1.83
    z=z-overlap*1.75
    suit.position=V(x,y,z)
    suit.angles=V(-11*incoming+15*outgoing,math.deg(math.atan(a.dx,a.dz)),side*(incoming*31-outgoing*35))

    -- The Heavy clip strikes at 40% of its duration, here at t = 0.72.
    local clip=t<.36 and "Boost" or t<1.26 and "Heavy" or "Boost"
    if self.clip~=clip then
        self.clip=clip
        suit:play(clip,false,0)
    end
    local f=t<.36 and (.22+.78*pace(t,0,.36))
        or t<1.26 and pace(t,.36,1.26) or .57*ease(t,1.26,1.74)
    suit.elapsed=f*suit:getAnimationDuration(clip)
    jet(self.first,suit:getBoneWorldPosition("JetL"),self.color,boost,1)
    jet(self.second,suit:getBoneWorldPosition("JetR"),self.color,boost,-1)

    local flash=ease(t,.58,.72)*(1-ease(t,.72,1.06))
    self.lamp.position=V(x,1.4,z)
    self.lamp.intensity=12+79*flash
    local column=self.column
    column.visible=flash>.01
    if column.visible then
        local r=.32+1.04*flash
        column.position=V(x,.05,z)
        column.angleX=-90
        column.scale=V(r,r,7.8)
        column:getMaterial(0).baseColor=rgba(self.color,flash*.6)
    end
    local ripple=pace(t,.72,1.32)
    local r=1.22+(8-1.22)*(1-(1-ripple)^3)
    local ring=self.ring
    ring.visible=t>.28 and ripple<1
    if ring.visible then
        local lock=ease(t,.56,.72)
        ring.position=V(x+(a.x-x)*lock,.12,z+(a.z-z)*lock)
        ring.scale=V(r,1,r)
        ring.angleY=138*t
        ring:getMaterial(0).baseColor=rgba(self.color,(1-ripple)*ease(t,.28,.57)*.9)
    end
end

return Wing
