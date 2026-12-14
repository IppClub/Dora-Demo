-- The recap uses the last target's chassis, location and heading. It never
-- reinstates an enemy in the simulation or calls a damage / reward handler.
local D=require("Dora")
local T=require("STTiming")
local V,C,RGB=D.Vec3,D.Color,D.Color3
local sin,cos,rad,min,max=math.sin,math.cos,math.rad,math.min,math.max
local Win={}
local function ease(q,a,b)
    local t=min(1,max(0,(q-a)/(b-a)))
    return t*t*(3-2*t)
end
local function pulse(q,at,len)
    return max(0,1-math.abs(q-at)/len)
end
local function crossed(state,t,mark)
    return state.last<mark and t>=mark
end
local function own(state,m)
    state.objects[#state.objects+1]=m
    return m
end
local function clear(s,state)
    for _,m in ipairs(state.objects) do m:removeFromParent() end
    state.objects={}
    s:clearField()
end
function Win.finish(s)
    local state=s.victory
    if not state then return end
    clear(s,state)
    s.hero.visible,s.hero.speed=true,1
    s.rim.color=RGB(s.active.color)
    s.hero:getMaterial(2).emissiveIntensity=3
    s.heroAnim,s.heroAction=nil,-1
    s.hero.angles=V(0,180,0)
    s.sun.shadowDistance=state.shadow
    s.environment.sky.angleY=0
    s.environment.sky.scale=V(1,1,1)
    s.environment.fit=nil
    s.environment:fitCamera()
    s.victory=nil
end

local function camera(s,center,angle,r,h,offset,roll,fov)
    local a=rad(angle)
    local x,z=center.x+offset*cos(a),center.z-offset*sin(a)
    local y=center.y
    local tilt=rad(roll)
    D.View.fieldOfView=math.deg(2*math.atan(math.tan(rad(fov*.5))/s.environment.fit))
    s.camera:lookAt(V(x+r*sin(a),max(.22,y+h),z+r*cos(a)),V(x,y,z),
        V(sin(tilt)*cos(a),cos(tilt),-sin(tilt)*sin(a)))
end
local function layer(m,v,scale,angles,opacity,color)
    m.visible=opacity>.003
    if not m.visible then return end
    m.position,m.scale,m.angles=v,scale,angles
    m:getMaterial(0).baseColor=C(RGB(color or 0xffffff),math.floor(255*min(1,opacity)))
end

-- Scale the lens move and the contact plane to the actual enemy silhouette.
-- Scale, core height, front surface, additional framing for broad wings.
local profiles={
    Raid={1,1.39,.48},Shield={1.05,1.46,.76},Charger={.91,1.27,.53},
    Gunner={.82,1.54,.44},Breaker={1.89,2.12,1.88,1.19},
    Iris={1.97,2.38,1.37},Titan={2.21,3.05,1.05},Beacon={3.85,4.94,2.37,1.35},
}
local function beginImpact(s,state,b,model,enemyModel)
    local e=b.lastTarget
    local m,name=enemyModel(e)
    state.foe=own(state,m)
    local spec=profiles[name]
    local size=m.scale.x
    state.scale=spec[1]*size
    state.height=spec[2]*size
    state.depth=spec[3]*size
    state.wide=spec[4] or 1
    state.bearing=math.deg(math.atan(e.dx,e.dz))
    m.position=V(e.x,e.y,e.z)
    m.angleY=state.bearing
    m:play("Defeat",false,0)
    m.speed=0
    state.cut=own(state,model("Beam"))
    state.halo=own(state,model("Pulse"))
    state.wave=own(state,model("ODCorona"))
    s.hero.visible=false
    s.environment.sky.angleY=state.bearing
end
local function impact(s,state,b,t)
    local e,m=b.lastTarget,state.foe
    local k,heading=state.scale,state.bearing
    local a=rad(heading)
    local q=t*24
    local hit=T.breakHit*24
    local burst=T.breakBurst*24
    m.elapsed=t
    -- The real armour assemblies separate in the skinned Defeat clip.
    -- The second pressure front accelerates the fragments out of frame.
    local kick=ease(q,hit,hit+3)
    local recoil=.15*kick+.11*ease(q,8,22)+.43*ease(q,22,36)
    local hot=pulse(q,hit+1,4)
    local flare=pulse(q,burst,5)
    local power=hot+.77*flare
    local x,z=e.x-recoil*k*sin(a),e.z-recoil*k*cos(a)
    local y=e.y+state.height+k*(.09*kick+.21*ease(q,8,34))
    local v=V(x+state.depth*sin(a),y,z+state.depth*cos(a))
    local rgb=b.lastColor
    local glow=m:getMaterial(2)
    glow.emissiveIntensity=2.8+power*9+ease(q,11,22)*4
    local plating=m:getMaterial(1)
    plating.emissive=RGB(0xff420c)
    plating.emissiveIntensity=hot*.76+flare*1.16
    local radius=k*(.18+2.15*(1-(1-ease(q,4,25))^2))
    layer(state.halo,v,V(radius,1,radius),V(90,heading,0),.83*ease(q,4,6)*(1-ease(q,8,22)),rgb)
    local width=k*(.03+.073*hot)
    local swipe=ease(q,1,8)
    -- Pilot-coloured hit streak crosses the impact point on the contact frame.
    local start=k*(5.7*swipe-5.6)
    local side=heading+90
    local origin=V(v.x+start*cos(a),y+.34*start,v.z-start*sin(a))
    layer(state.cut,origin,V(width,width,k*5.6),V(-19,side,0),ease(q,1,4)*(1-ease(q,7,12)),rgb)
    local wave=(.35+3.7*ease(q,21,36))*k
    layer(state.wave,V(x,y,z),V(wave,k,wave),V(12,heading+q*5,-12),
        ease(q,20,24)*(1-ease(q,26,36)))
    if crossed(state,t,T.breakHit) then
        s.sparks:emitAt(v,67)
        s.burst:emitAt(v,54)
    end
    if crossed(state,t,T.breakBurst) then
        s.sparks:emitAt(v,126)
        s.blast:emitAt(v,58)
        s.smoke:emitAt(V(x,y,z),18)
    end
    if state.last<t and q>6 and q<30 then
        s.sparks:emitAt(V(x+k*cos(q)*.41,y+.29*k*sin(q*1.3),z),3)
    end
    s.rim.position=V(x-k*1.1*cos(a),y+.67*k,z+k*1.1*sin(a))
    s.rim.color,s.rim.intensity=RGB(rgb),17*k
    s.flash.position,s.flash.color=v,RGB(q<11 and rgb or 0xff9c32)
    s.flash.intensity=k*(6+power*89)
    local pan=ease(q,0,36)
    local push=1-ease(q,-3,6)
    local out=ease(q,17,36)
    local shock=pulse(q,hit+1,3)+pulse(q,burst+1,4)
    local angle=heading-31+62*pan
    local r=state.wide*k*(3.12+1.57*push+.52*pan+1.74*out)
    local target=V(x,y+k*(.12-.25*out),z)
    camera(s,target,angle,r,k*(-.48+.79*pan+.082*shock*sin(q*2.84)),
        k*(-.24+.44*pan),-7+14*pan+shock*2.3*sin(q*2),43+out*10)
end

-- Opening azimuth, hero azimuth, final radius, target height, side bias.
local poses={
    {40,-9,3.97,2.32,-.45}, {33,-18,4.97,1.96,-.46},
    {44,7,4.35,2.17,-.49}, {29,-7,3.89,2.25,-.52},
    {-46,9,5.13,2.63,-.61}, {43,5,6.07,1.52,-.51},
    {38,-14,5.62,2.01,-.53},
}
local function beginSalute(s,state,b,model)
    clear(s,state)
    state.saluting=true
    local m=s.hero
    m.visible=true
    m.position=V(b.player.x,0,b.player.z)
    m.angles=V(0,180,0)
    m:play("Victory",false,0)
    m.speed=0
    s.heroAnim,s.heroAction="Victory",-1
    state.pad=own(state,model("Sole"))
    state.pad.scale=V(1.68,1,1.05)
    state.pad.position=V(m.x,.016,m.z)
    if b.slot==3 then state.grain=own(state,model("ODGrain")) end
    s.rim.color=RGB(b.pilot.color)
    s.environment.sky.angleY=180
end
local function salute(s,state,b,t)
    local m=s.hero
    local q=(t-T.breakEnd)*24
    local last=(state.last-T.breakEnd)*24
    m.elapsed=q/24
    local slot=b.slot
    local pose=poses[slot]
    local shift=ease(q,1,43)
    local breath=ease(q,35,54)
    local lift=ease(q,1,29)
    local angle=pose[1]+(pose[2]-pose[1])*shift+(pose[2]>0 and 3 or -3)*breath
    local raise=pulse(q,34,6)
    local r=5.65+.91*ease(q,0,13)+(pose[3]-6.56)*ease(q,16,42)-.22*breath
    local h=1.45+(pose[4]-1.45)*lift
    local up=-.98-.18*shift+.58*ease(q,25,48)
    if slot==4 then up=up+1.28*ease(q,0,15)*(1-ease(q,23,36)) end
    local bias=pose[5]*ease(q,18,36)
    local roll=(pose[1]<0 and 1 or -1)*(5*(1-shift)-2*shift)
    camera(s,V(m.x,h,m.z),180+angle,r,up,bias,roll,44-4*shift)
    local head=m:getBoneWorldPosition("Head")
    s.rim.position=V(head.x+1.38,head.y+.49,head.z+.65)
    s.rim.intensity=15+12*raise
    s.flash.position=V(head.x-.84,head.y+.65,head.z-1.74)
    s.flash.color=RGB(0xffdfae)
    s.flash.intensity=8+6*lift+7*raise
    m:getMaterial(2).emissiveIntensity=2.7+raise*3.6+lift*.7
    s.fireflies.position=V(m.x,2,m.z+.82)
    if slot==3 then
        local hand=m:getBoneWorldPosition("HandL")
        local k=ease(q,29,39)
        layer(state.grain,V(hand.x,hand.y+.13,hand.z),V(.14*k,.39*k,1),V(-7,180,0),k)
    end
    if t<=state.last then return end
    if (slot==1 and q>8 and q<26) or (slot==3 and q>7 and q<29)
        or ((slot==6 or slot==7) and q>26 and q<36) then
        s.tracks[1]:addPoint(m:getBoneWorldPosition(slot==3 and "Edge" or "Tip"))
        if b.pilot.dual then s.offhand[1]:addPoint(m:getBoneWorldPosition("TipL")) end
    end
    if slot==6 and last<17 and q>=17 then
        s.sparks:emitAt(V(m.x+.03,1.94,m.z-1.28),19)
    elseif slot==2 and last<25 and q>=25 then
        s.sparks:emitAt(V(m.x-.54,1.53,m.z-1.39),22)
    elseif slot==2 and last<37 and q>=37 then
        s.sparks:emitAt(V(m.x+1.25,.035,m.z-.59),24)
    end
    if last<32 and q>=32 then
        for _,name in ipairs({"JetL","JetR"}) do
            local jet=m:getBoneWorldPosition(name)
            s.aura:emitAt(jet,8)
            s.sparks:emitAt(jet,12)
        end
    end
end
function Win.play(s,b,model,enemyModel)
    local t=b.victoryTime
    local state=s.victory
    if not state then
        s:clearField()
        state={objects={},last=-1,shadow=s.sun.shadowDistance}
        s.victory=state
        s.sun.shadowDistance=30
        s.environment.sky.scale=V(1,2.05,1)
        if t<T.breakEnd then beginImpact(s,state,b,model,enemyModel) end
    end
    if t<T.breakEnd then
        impact(s,state,b,t)
    else
        if not state.saluting then beginSalute(s,state,b,model) end
        salute(s,state,b,t)
    end
    state.last=t
end
return Win
