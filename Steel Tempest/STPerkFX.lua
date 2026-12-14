-- Scene-space feedback for the seven sortie cards. Positions are copied on
-- contact so a killed unit or a pilot switch cannot move an effect's origin.
local D=require("Dora")
local Perks=require("STPerks")
local pilots=require("STPilots")
local V,C,RGB=D.Vec3,D.Color,D.Color3
local sin,cos,pi,min,max=math.sin,math.cos,math.pi,math.min,math.max
local life={arc=.27,phantom=.35,blast=.48,drone=.19,reflex=.8,siphon=.46,twin=.56}
local FX={}
FX.__index=FX

local function tint(color,alpha)
    return C(RGB(color),math.floor(min(1,max(0,alpha))*255))
end

function FX.new()
    return setmetatable({pools={},events={},aim={}},FX)
end

function FX:reset()
    if self.root then self.root:removeFromParent() end
    self.root=nil
    self.pools,self.events,self.aim={},{},{}
end

-- Allocate only up to the simultaneous peak of each mesh. Sample beams
-- explicitly, since the trail shader needs aging and would expire in pause.
local function take(self,name)
    local pool=self.pools[name]
    if not pool then
        pool={used=0,shown=0}
        self.pools[name]=pool
    end
    local i=pool.used+1
    pool.used=i
    local node=pool[i]
    if not node then
        node=assert(D.Model3D("Models/"..name..".glb"),name)
        node.updateWhenVisible=true
        node.speed=0
        self.root:addChild(node)
        pool[i]=node
    end
    if i>pool.shown then node.visible=true end
    return node
end

local function mesh(self,name,color,alpha,x,y,z,sx,sy,sz,rx,ry,rz)
    local m=take(self,name)
    m.position,m.scale,m.angles=V(x,y,z),V(sx,sy,sz),V(rx,ry,rz)
    m:getMaterial(0).baseColor=tint(color,alpha)
end

local function beam(self,x,y,z,tx,ty,tz,w,color,alpha)
    local dx,dy,dz=tx-x,ty-y,tz-z
    -- Node3D applies Y before X to the beam's local +Z axis.
    local yz=dy*dy+dz*dz
    local len=math.sqrt(dx*dx+yz)
    if len<.01 then return end
    mesh(self,"Beam",color,alpha,x,y,z,w,w,len+.015,
        math.deg(math.atan(-dy,dz)),math.deg(math.atan(dx,math.sqrt(yz))),0)
end

local function spark(self,x,y,z,scale,color,alpha)
    mesh(self,"ODStar",color,alpha,x,y,z,scale,scale,scale,-25,0,0)
end

function FX:event(e,b)
    if e.kind~="perk" then return end
    local from,v=e.who,e.value
    local event={id=v.id,rank=v.rank,t=0,x=from.x,y=from.y or 1.2,z=from.z,
        tx=v.x,ty=v.y or 1.2,tz=v.z,r=v.radius,slot=from.slot or b.slot,
        dx=from.dx,dz=from.dz}
    event.life=v.id=="reflex" and v.rank==2 and 1.5 or life[v.id]
    if v.id=="drone" then
        self.aim[v.index]={angle=math.deg(math.atan(v.x-from.x,v.z-from.z)),t=0}
    elseif v.id=="siphon" then
        -- A single heavy strike can destroy an entire swarm at once.
        local count=0
        for _,a in ipairs(self.events) do if a.id=="siphon" then count=count+1 end end
        if count>=8 then return end
    end
    self.events[#self.events+1]=event
end

-- Allied pods have white plating, a mint reactor and a thin hover ring.
-- Follow the simulated muzzle position, aiming at the last beam's endpoint.
local function pod(self,b,i,dt)
    local x,y,z=Perks.drone(b,i)
    local m=take(self,"Gunner")
    if m.current~="Idle" then
        m:play("Idle",true,0)
        m:getMaterial(0).baseColor=tint(0x355276,1)
        m:getMaterial(1).baseColor=tint(0xeffbff,1)
        local visor=m:getMaterial(2)
        visor.baseColor,visor.emissive=tint(0x49ffd1,1),RGB(0x21ffd2)
    end
    m.elapsed=(b.time+i*.36)%m:getAnimationDuration("Idle")
    local aim=self.aim[i]
    if aim then aim.t=aim.t+dt end
    local kick=aim and max(0,1-aim.t/.17)^2 or 0
    local angle=aim and aim.angle or math.deg(math.atan(b.player.dx,b.player.dz))
    m:getMaterial(2).emissiveIntensity=3+6*kick
    m.position,m.scale=V(x,y-.91,z),V(.65,.61,.65)
    m.angles=V(-6*kick,angle,3*sin(b.time*4+i))
    local halo=.54+.05*sin(b.time*6+i)
    mesh(self,"Pulse",0x46fbd0,.78,x,y-.42,z,halo,1,halo,0,132*b.time,0)
end

local draw={}
function draw.drone(self,a,t)
    beam(self,a.x,a.y,a.z,a.tx,a.ty,a.tz,.105*(1-t*t),0x64ffdc,1-t)
    spark(self,a.tx,a.ty,a.tz,.22+.43*t,0x8affdc,1-t)
end

function draw.arc(self,a,t)
    local x,y,z=a.x,a.y,a.z
    local dx,dy,dz=a.tx-a.x,a.ty-a.y,a.tz-a.z
    local d=math.sqrt(dx*dx+dz*dz)
    local angle=math.floor(t*5)*3.6+a.x*3+a.z
    local gain=min(.17,.63/max(.1,d))
    for j=1,7 do
        local f=j/7
        local amp=sin(f*pi)
        local side=gain*amp*sin(j*3.84+angle)
        local u,v,w=a.x+dx*f+dz*side,a.y+dy*f+amp*(.45+.29*cos(j*2.9-angle)),a.z+dz*f-dx*side
        beam(self,x,y,z,u,v,w,.11*(1-t*.7),0x70e1ff,1-t*t)
        x,y,z=u,v,w
    end
    spark(self,a.tx,a.ty,a.tz,.75-.5*t,0x84dfff,1-t)
end

function draw.phantom(self,a,t)
    local m=take(self,pilots[a.slot].model)
    if m.current~="Boost" then
        m:play("Boost",false,0)
        for i=0,m.materialCount-1 do
            local mat=m:getMaterial(i)
            mat.alphaMode=D.Material3D.Blend
            mat.emissive,mat.emissiveIntensity=RGB(i==2 and 0x96dfff or 0x702ad8),1.5
        end
    end
    local shade=tint(0x9970ff,.32*(1-t*t))
    for i=0,m.materialCount-1 do m:getMaterial(i).baseColor=shade end
    m.elapsed=(.12+.75*t)*m:getAnimationDuration("Boost")
    local f=1-(1-t)^2
    local x,z=a.x+(a.tx-a.x)*f,a.z+(a.tz-a.z)*f
    local yaw=math.deg(math.atan(a.dx,a.dz))
    m.position,m.angleY=V(x,.14,z),yaw
    local r=a.r*(.58+.54*f)
    mesh(self,"Arc",0xcfafff,1-t,x,1.14,z,r,r,r,14,yaw+125*t-60,9)
    for side=-1,1,2 do
        local ox,oz=side*a.dz*.45,-side*a.dx*.45
        beam(self,a.x+ox,.55,a.z+oz,x+ox,1.44,z+oz,.13,0xb689ff,.8*(1-t))
    end
end

function draw.blast(self,a,t)
    local r=max(.01,a.r*(1-(1-t)^4))
    local height=a.rank==2 and 3.4 or 2.3
    mesh(self,"ODMagma",0xffb879,1-t,a.x,.12,a.z,r*.78,height*(1-t),r*.78,0,57*t,0)
    mesh(self,"Pulse",0xff672d,1-t*t,a.x,.17,a.z,r,1,r,0,90*t,0)
end

function draw.reflex(self,a,t)
    local r=max(.01,min(5.1,a.r)*(1-(1-t)^7))
    local alpha=.85*(1-t*t)
    mesh(self,"ODClock",0xc9eaff,alpha,a.x,.12,a.z,r,r,r,90,0,0)
    mesh(self,"ODHand",0xf6faff,alpha,a.x,.17,a.z,r,r,r,90,0,276*(1-t)^10-45)
end

function draw.siphon(self,a,t,b)
    local p=b.player
    local x,y,z
    for j=0,3 do
        local f=t*(.47+.53*j/3)
        local bend=sin(f*pi)
        local u=a.x+(p.x-a.x)*f+.87*bend
        local w=a.z+(p.z-a.z)*f-.62*bend
        local v=a.y+(1.65-a.y)*f+1.85*bend
        if j>0 then beam(self,x,y,z,u,v,w,.048*j,0xff6095,.74*(1-t*t)) end
        x,y,z=u,v,w
    end
    spark(self,x,y,z,.32,0xff8daa,1-t^6)
end

function draw.twin(self,a,t)
    for i=0,1 do
        local f=max(0,(t-i*.2)/(1-i*.2))
        if f>0 then
            local r=a.r*(1-(1-f)^3)
            mesh(self,"ODCorona",i==0 and 0xffca56 or 0xfff1a8,1-f*f,
                a.x,.32+i*.42,a.z,r,2,r,0,(i*2-1)*f*105,0)
        end
    end
end

function FX:update(b,dt,portrait)
    if b.phase=="won" or b.phase=="lost" then
        if self.root or #self.events>0 then self:reset() end
        return
    end
    if portrait then
        if self.root then self.root.visible=false end
        return
    end
    if b.phase~="play" then dt=0 end
    local count=b.perks.drone or 0
    if not self.root then
        if count==0 and #self.events==0 then return end
        self.root=D.Node3D()
        D.Director.entry:addChild(self.root)
    end
    self.root.visible=true
    for i=1,count do pod(self,b,i,dt) end
    for i=#self.events,1,-1 do
        local a=self.events[i]
        a.t=a.t+dt
        local t=a.t/a.life
        if t>=1 then
            table.remove(self.events,i)
        else
            draw[a.id](self,a,t,b)
        end
    end
    for _,pool in pairs(self.pools) do
        for i=pool.used+1,pool.shown do pool[i].visible=false end
        pool.shown,pool.used=pool.used,0
    end
end

return FX
