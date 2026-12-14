-- World-space overdrive sequences. All tracks are sampled from the combat
-- clock, including the camera, so pause and hit stop hold the entire pose.
local timing=require("STTiming")
local D = require("Dora")
local V,Color,RGB = D.Vec3,D.Color,D.Color3
local max,min,sin,cos,pi = math.max,math.min,math.sin,math.cos,math.pi
local Overdrive = {}
Overdrive.__index=Overdrive

local function phase(t,a,b)
    return min(1,max(0,(t-a)/(b-a)))
end

local function ramp(t,a,b)
    local x=phase(t,a,b)
    return x*x*(3-2*x)
end

local function pulse(t,a,b)
    local p=phase(t,a,b)
    return 4*p*(1-p)
end

function Overdrive.new()
    return setmetatable({nodes={},lit={}},Overdrive)
end

function Overdrive:reset()
    for k,m in pairs(self.lit) do m.visible=false;self.lit[k]=nil end
    self.slot=nil
end

-- Keep only one instance per concurrent layer. The same rings are reused
-- on later activations, without spawning or deleting a model each frame.
function Overdrive:layer(name,n,opacity,x,y,z,sx,sy,sz,rx,ry,rz)
    local key=name..n
    local m=self.nodes[key]
    if opacity<.006 then
        if m then m.visible=false;self.lit[key]=nil end
        return
    end
    if not m then
        m=assert(D.Model3D("Models/OD"..name..".glb"),name)
        D.Director.entry:addChild(m)
        m.updateWhenVisible=true
        self.nodes[key]=m
    end
    m.visible=true
    self.lit[key]=m
    m.position=V(self.x+x,y,self.z+z)
    m.scale=V(sx,sy,sz)
    m.angles=V(rx,ry,rz)
    m:getMaterial(0).baseColor=Color(RGB(0xffffff),math.floor(min(1,opacity)*255))
end

-- The rear holograms sit beyond the suit, angled toward the wide camera.
local function crest(self,name,n,fade,height,size,roll)
    self:layer(name,n,fade,-.62,height,-1.88,size,size,size,-16,17,roll or 0)
end

local sequences={}
function sequences.DORA(self,t,open,fade)
    crest(self,"Star",1,fade,2.3,1.5+1.44*open,45*(1-open)-90*t)
    for i=1,3 do
        local k=i-1
        local v=phase(t,.35+k/6,.64+k/6)
        local dir=i==2 and -1 or 1
        local r=4-1.2*open+5.7*(1-(1-v)^3)
        self:layer("Comet",i,fade*(1-v)*(.64+.36*open),0,1.32-.84*v,0,r,1,r,
            (20-18*k)*(1-v),dir*(t*312+i*95),dir*(15-4*i)*(1-v))
    end
    return -1.5*sin(2*pi*t),.66*open,1.12*open,.3*open
end

function sequences.TOTO(self,t,open,fade)
    local drop=ramp(t,.22,.36)
    local wave=phase(t,.35,.87)
    local r=2.7+5.8*(1-(1-wave)^3)
    crest(self,"Guard",1,fade*.94,3.62-.83*drop,.78+1.06*open)
    self:layer("Honeycomb",1,fade*.62,0,.08,0,r,2.2+.87*open-2.6*wave,r,0,18*drop,0)
    self:layer("Honeycomb",2,fade*.27*drop,0,.06,0,2.7,1.92,2.7,0,47,0)
    return -.84*open,(2.01*drop-.64)*open,.87+.51*drop,.71*open
end

function sequences.SERA(self,t,open,fade)
    for i=1,2 do
        local v=phase(t,.25+i*.105,.88+i*.06)
        local radius=1.54+.86*i+v*3.83
        self:layer("Bloom",i,fade*(i==1 and .88 or .62),0,.08+v*.21,0,
            radius,.37+open*(1.85+v),radius,0,217*t+i*83,0)
    end
    self:layer("Grain",1,fade,-.37,.21,-1.49,2.77*open,3.2*open,1,-15,17,0)
    return -1.4*open,.75*open,.95*open,.33*open
end

function sequences.TINIE(self,t,open,fade)
    local stop=ramp(t,0,.365)
    local size=1.53+1.26*open+.34*ramp(t,.73,1)
    crest(self,"Clock",1,fade,2.29,size,30*(1-stop))
    crest(self,"Hand",1,fade,2.29,size,267*(1-stop))
    crest(self,"Hand",2,fade,2.29,size*.71,108*(1-stop)-56)
    local extent=2.53+3.6*ramp(t,.27,.63)
    self:layer("Clock",2,fade*.68,0,.13,0,extent,extent,extent,90,0,-95*stop)
    return -1.92*open,.85*stop,1.57*stop,.66*open
end

function sequences.ROLA(self,t,open,fade)
    local roar=phase(t,.34,.78)
    crest(self,"Lion",1,fade,3.15,1.03+open*1.10+.28*pulse(t,.31,.54))
    crest(self,"Lion",2,.44*pulse(t,.32,.72),2.84,2.1+roar*3.29)
    for i=1,2 do
        local f=phase(t,.18+i*.12,.58+i*.17)
        local r=2.05+f*7.66
        self:layer("Corona",i,fade*(1-f)*.93,0,.29+.86*f,0,r,1,r,
            0,134*t+i*45,0)
    end
    return -1.75*open,-.42*open,1.65*open,.88*open
end

function sequences.ECHO(self,t,open,fade)
    for _,side in ipairs({-1,1}) do
        local spread=1.06+.34*open+.18*sin(t*pi*3)
        local angle=33*(1-open)+11*sin(t*pi*3)
        self:layer("Pinion",side,fade,.29*side-.34,1.92,-1.08,side*spread,1.08*open,1,
            -12,16,side*angle)
    end
    -- Five independently timed passes coincide with the five damage ticks.
    for i=1,5 do
        local v=phase(t,.17+.1*i,.41+.1*i)
        local side=i%2==0 and 1 or -1
        self:layer("Flight",i,.87*sin(v*pi)*fade,(v-.5)*side*6,1.75+(v-.5)*3,-.66,
            4.68,1.72,1,-9,17,side*(19+i*3))
    end
    return -3.3*open+sin(t*4*pi)*.82,.7*open,1.31*open,.46*open
end

function sequences.BLAZE(self,t,open,fade)
    local blast=phase(t,.31,.92)
    local radius=2.23+blast*4.66
    self:layer("Magma",1,fade*.94,0,.1,0,radius,.72+2.15*pulse(t,.2,.85),radius,
        0,24*blast,0)
    for i=1,2 do
        local side=i==1 and 1 or -1
        local cut=ramp(t,.12*i,.12*i+.28)
        self:layer("Rake",i,pulse(t,.082*i,.74+.085*i)*fade,
            -.5+(cut-.88)*side*5,2.32+3.21*(1-cut),-1.45,
            .3+cut*3.98,2.08,1,-13,16,-side*37)
    end
    return -.92*open,-.84*open,1.24*open,.35*open
end

-- The base skeletal strike plays beneath the chassis motion. Keep offsets
-- local to the visual model and do not displace the simulation or hit area.
local function motion(id,t,hero,p)
    local angle,lift,thrust,sideways=0,0,0,0
    if id=="DORA" then
        angle=360*ramp(t,.18,.83)
        lift=.34*pulse(t,.28,.83)
    elseif id=="TOTO" then
        thrust=.43*pulse(t,.27,.63)-.19*pulse(t,0,.26)
        angle=-13*pulse(t,0,.34)
    elseif id=="SERA" then
        angle=-360*ramp(t,.13,.81)
        lift=.27*pulse(t,.14,.77)
    elseif id=="TINIE" then
        lift=.81*ramp(t,0,.29)*(1-ramp(t,.51,.94))
        angle=21*pulse(t,.07,.82)
    elseif id=="ROLA" then
        thrust=.62*pulse(t,.27,.61)-.26*pulse(t,0,.27)
        angle=18*pulse(t,0,.36)-14*pulse(t,.35,.62)
    elseif id=="ECHO" then
        local pass=pulse(t,.13,.88)
        sideways=.92*sin(10*pi*(t-.3))*pass
        angle=30*cos(10*pi*(t-.3))*pass
        lift=.91*pulse(t,.06,.92)
    elseif id=="BLAZE" then
        thrust=.87*pulse(t,.19,.66)
        angle=-37*pulse(t,.1,.35)+45*pulse(t,.34,.63)
    end
    hero.angleY=math.deg(math.atan(p.dx,p.dz))+angle
    hero.position=V(p.x+thrust*p.dx+sideways*p.dz,hero.y+lift,p.z+thrust*p.dz-sideways*p.dx)
end

function Overdrive:update(b,dt,hero)
    if b.ultimate<=0 or timing.inPortrait(b) or b.phase=="won" or b.phase=="lost" then
        if self.slot then self:reset() end
        return 0,0,0,0
    end
    if self.slot~=b.slot then
        self:reset()
        self.slot=b.slot
    end
    self.x,self.z=b.player.x,b.player.z
    local t=timing.progress(b)
    if hero then motion(b.pilot.id,t,hero,b.player) end
    local open=ramp(t,0,.30)
    local fade=ramp(t,.045,.28)*(1-ramp(t,.65,1))
    local dx,dy,dz,ty=sequences[b.pilot.id](self,t,open,fade)
    local impact=pulse(t,.31,.53)
    return dx*fade,(dy+.49*impact)*fade,(dz+1.11*impact)*fade,ty*fade
end

return Overdrive
