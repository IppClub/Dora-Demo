-- The cinematic is entirely visual. The combatants, collision bodies and
-- mission clock remain where Battle:start placed them until the ready cue.
local D=require("Dora")
local V,RGB,C=D.Vec3,D.Color3,D.Color
local sin,cos,rad,min,max=math.sin,math.cos,math.rad,math.min,math.max
local Debut=require("STDebut")
local Arrival={}
local function fade(v)
    v=min(1,max(0,v))
    return v*v*(3-2*v)
end
local function pulse(q,at,len)
    return max(0,1-math.abs(q-at)/len)
end
local function crossed(state,q,mark)
    return state.last<mark and q>=mark
end

-- Interpolate the dolly and crane at the display rate. The hard cuts at
-- either end of Dora's visor shot must not interpolate through her helmet.
local function sample(state,q)
    local n=math.floor(q)
    local a,b=state.track[n+1],state.track[n+2]
    local f=q-n
    if not b or state.slot==1 and (n==33 or n==49) then return a end
    local row=state.row
    for i=1,#a do row[i]=a[i]+(b[i]-a[i])*f end
    return row
end
local function prop(state,name)
    local m=assert(D.Model3D("Models/"..name..".glb"),name)
    D.Director.entry:addChild(m)
    state.props[#state.props+1]=m
    m.visible=false
    return m
end
local function begin(s,b,shot)
    local state={slot=b.slot,track=require("STArrivalTracks")[b.slot],row={},
        shot=shot,last=-1,props={},hero=s.hero,shadowDistance=s.sun.shadowDistance}
    s.arrival=state
    s.sun.shadowDistance=24
    s.pilotRing.visible=false
    s.environment.sky.scale=V(1,2.05,1)
    s.hero:play(shot.clip,false,0)
    s.hero.speed=0
    s.heroAnim,s.heroAction=shot.clip,-1
    if shot.clip~="Finale" then
        state.shadows={}
        for i=1,b.slot==1 and 5 or 3 do state.shadows[i]=prop(state,"Sole") end
        if b.slot==1 then
            state.exhaust={prop(state,"Exhaust"),prop(state,"Exhaust")}
        else
            Debut.prepare(state,prop)
        end
    else
        -- Two stunt doubles. They do not appear in the radar or kill count.
        state.targets=b.slot==6 and {{1.07,1.08,19.6,-1,"Shield"},{1.82,8.85,36.2,-1,"Charger"}}
            or {{1.18,1.98,17.45,1,"Shield"},{-1.09,5.85,26.9,-1,"Raid"}}
        for _,hit in ipairs(state.targets) do
            hit.model=prop(state,hit[5])
            hit.model:play("Attack",false,0)
            hit.model.speed=0
        end
    end
    return state
end
local function clearShot(s,state)
    for _,m in ipairs(state.props) do m:removeFromParent() end
    state.props={}
    state.hero:getMaterial(2).emissiveIntensity=3
    s.sun.shadowDistance=state.shadowDistance
    s.environment.sky.angleY=0
    s.environment.sky.scale=V(1,1,1)
    s.environment.fit=nil
    s.environment:fitCamera()
    for _,list in ipairs({s.tracks,s.offhand,s.jets}) do
        for _,t in ipairs(list) do t:clear() end
    end
    for _,fx in ipairs({s.aura,s.smoke,s.sparks,s.burst,s.blast}) do fx:clear() end
    -- A skip on an impact frame must not leave the expanding ring in play.
    for i=#s.pulses,1,-1 do
        if s.pulses[i]==state.ring then
            table.remove(s.pulses,i).m:removeFromParent()
        end
    end
    s.flash.intensity=0
end
function Arrival.finish(s)
    local state=s.arrival
    if not state then return end
    clearShot(s,state)
    state.hero.angles=V(0,180,0)
    state.hero.speed=1
    s.heroAnim,s.heroAction=nil,-1
    s.arrival=nil
end

local function shadow(m,x,z,w,d,alpha,angle)
    m.visible=alpha>.015
    if not m.visible then return end
    m.position=V(x,.016,z)
    m.scale=V(w,1,d)
    m.angleY=angle or 0
    m:getMaterial(0).baseColor=C(RGB(0xffffff),math.floor(255*min(1,alpha)))
end
local function contact(state,m)
    local pads=state.shadows
    shadow(pads[1],m.x,m.z,1.89,1.09,.47*(1-m.y*.3))
    for i,k in ipairs({"FootR","FootL"}) do
        local p=m:getBoneWorldPosition(k)
        shadow(pads[i+1],p.x,p.z-.061,.41,.61,.92*min(1,1.64-p.y*2.8),i==1 and -15 or 15)
    end
    if not pads[4] then return end
    local hand=m:getBoneWorldPosition("HandL")
    shadow(pads[4],hand.x,hand.z,.32,.32,.87*(1.25-hand.y*2.5))
    local tip=m:getBoneWorldPosition("Tip")
    shadow(pads[5],tip.x,tip.z,.48,.11,.72*(1-tip.y*2))
end
local function edge(s,list,suffix)
    local a=s.hero:getBoneWorldPosition("Tip"..suffix)
    local b=s.hero:getBoneWorldPosition("Edge"..suffix)
    for j,t in ipairs(list) do
        local k=(j-1)*.28
        t:addPoint(V(a.x+(b.x-a.x)*k,a.y+(b.y-a.y)*k,a.z+(b.z-a.z)*k))
    end
    s.aura:emitAt(a,2)
end
local function impact(s,v,power,color)
    s.burst:emitAt(v,36)
    s.sparks:emitAt(v,52)
    s.flash.position,s.flash.color,s.flash.intensity=v,RGB(color),power
end
local function strider(s,state,q,advance)
    local m=s.hero
    contact(state,m)
    for i,k in ipairs({"JetR","JetL"}) do
        local f=state.exhaust[i]
        f.visible=q<18 or q>62
        if f.visible then
            local p=m:getBoneWorldPosition(k)
            f.position=p
            f.angles=V(q<18 and 34 or 95,0,(i==1 and -1 or 1)*(q<18 and 17 or 5))
            local len=q<18 and min(1,(18-q)/4)*3.2 or min(1,(q-62)/4)*2.2
            f.scale=V(.77,len*(.93+.09*sin(q*2.53)),.77)
            if advance then s.jets[i]:addPoint(p);s.aura:emitAt(p,3) end
        end
    end
    if crossed(state,q,19) then
        for _,k in ipairs({"FootR","FootL"}) do
            local p=m:getBoneWorldPosition(k)
            local v=V(p.x,.11,p.z)
            impact(s,v,76,0x62d5ff)
            s.smoke:emitAt(v,9)
        end
        s:pulse({x=m.x,z=m.z},5.8,0x42dfff)
        state.ring=s.pulses[#s.pulses]
    end
    local tip=m:getBoneWorldPosition("Tip")
    if crossed(state,q,22) then
        local hand=m:getBoneWorldPosition("HandL")
        s.sparks:emitAt(V(hand.x,.08,hand.z),18)
        s.sparks:emitAt(V(tip.x,.07,tip.z),32)
    end
    if q>=22 and q<28 and advance then s.sparks:emitAt(V(tip.x,.07,tip.z),3) end
    if q>=48 and q<64 and advance then edge(s,s.tracks,"") end
    if crossed(state,q,63) then
        local v=V(m.x,.12,m.z+.41)
        impact(s,v,65,0x49d8ff)
        s.smoke:emitAt(v,14)
    end
    m:getMaterial(2).emissiveIntensity=(q>22 and q<39.8 and .64 or 3.3)+pulse(q,41.6,3.6)*7.7
end

local function duel(s,state,q,row,advance)
    local m,echo=s.hero,state.slot==6
    if advance then
        for j,k in ipairs({"JetR","JetL"}) do
            local v=m:getBoneWorldPosition(k)
            if not echo or q<15 or q>29 then s.jets[j]:addPoint(v) end
            if not echo and q>9 and q<26 then s.aura:emitAt(v,1) end
        end
        if echo then
            if q>12 and q<24 or q>38 then edge(s,s.tracks,"") end
            if q>29 and q<43 then edge(s,s.offhand,"L") end
        else
            if q<7 or q>27 and q<34 then
                local tip=m:getBoneWorldPosition("Tip")
                s.sparks:emitAt(V(tip.x,.12,tip.z),4)
            end
            if q>9 and q<23 then edge(s,s.offhand,"L") end
            if q>13 and q<32 or q>40 then edge(s,s.tracks,"") end
            if crossed(state,q,7) or crossed(state,q,27.1) then
                local v=V(m.x,.16,m.z)
                impact(s,v,65,0xff702b)
                s.smoke:emitAt(v,10)
                if q>27 then
                    s:pulse({x=m.x,z=m.z},5.9,0xff622a)
                    state.ring=s.pulses[#s.pulses]
                end
            end
        end
    end
    for i,hit in ipairs(state.targets) do
        local x,z,when,sign=table.unpack(hit)
        local t,foe=max(0,q-when),hit.model
        foe.visible=t<13 and q>when-18
        if foe.visible then
            -- Work relative to the hero so both contacts still land on
            -- the narrow crosswalk in the last chapter.
            local dx,dz=x-row[1],z-row[3]
            local flyX=echo and -sign*.25 or i==1 and -.39 or -.68
            local flyZ=echo and .95 or i==1 and 1.04 or .53
            local height=echo and .54-.017*t or i==1 and .66-.014*t or .46-.03*t
            local lead=max(0,when-q)*(echo and .063 or i==1 and .043 or .101)
            foe.elapsed=min(.77,max(0,(q-when+7)*.07))
            foe.position=V(m.x-dx-flyX*t,t*height,m.z-dz-lead-flyZ*t)
            foe.angles=V(-14*t,-48*sign+t*7,-t*sign*12)
            if crossed(state,q,when) then
                local v=V(m.x-dx,not echo and i==1 and 2.18 or 1.69,m.z-dz+.14)
                impact(s,v,68,0xff9452)
                s.blast:emitAt(v,12)
            end
        end
    end
end
local function frame(s,state,q,row)
    local m=s.hero
    local x,y,z=m.x,m.y,m.z
    local dora=state.slot==1
    local a,r,h,p,offset,tilt,fov=table.unpack(row,dora and 4 or 7)
    local yaw=rad(a+180)
    if dora then
        local j=q<19 and 0 or math.exp(-(q-19)*.297)
        offset=offset+.118*j*sin(q*2.42)
        tilt=tilt+3.1*j*cos(q*1.87)
        p=p+.154*j*sin(q*2.67)
    elseif state.targets then
        for _,hit in ipairs(state.targets) do p=p+.095*pulse(q,hit[3]+2,2.5)*sin(q*3) end
    else
        local j=pulse(q,state.shot.touchdown*24+1,2.6)+pulse(q,state.shot.close*24+1,3.4)
        p=p+.085*j*sin(2.87*q)
        tilt=tilt+1.54*j*cos(2.01*q)
    end
    s.environment.sky.angleY=180+a*(dora and .75+.25*fade((q-61)/6) or .78)
    s.rim.position=V(x+sin(yaw+.94)*1.81,y+2.4,z+cos(yaw+.94)*1.81)
    s.rim.intensity=dora and 11+5*pulse(q,55,4) or state.slot==6 and 12 or 18
    if dora and q>=34 and q<50 then
        local e=m:getBoneWorldPosition("Head")
        x,y,z=e.x,e.y+.16,e.z-.22
        s.rim.position=V(x+sin(yaw+1.07)*1.49,y+.53,z+cos(yaw+1.07)*1.49)
        s.rim.intensity=6+14*pulse(q,42,5)
    end
    D.View.fieldOfView=math.deg(2*math.atan(math.tan(rad(fov*.5))/s.environment.fit))
    local aim=V(x+offset*cos(yaw),y+h,z-offset*sin(yaw))
    local up=V(sin(rad(tilt))*cos(yaw),cos(rad(tilt)),-sin(rad(tilt))*sin(yaw))
    s.camera:lookAt(V(aim.x+sin(yaw)*r,aim.y+p,aim.z+cos(yaw)*r),aim,up)
end

-- Cut on the thrust, then brake into the exact spawn and follow camera.
local function follow(s,state,b,shot,advance)
    local m,p=s.hero,b.player
    local f=(b.entryTime-shot.exit)/(shot.entry-shot.exit)
    if not state.returning then
        clearShot(s,state)
        state.returning=true
        m:play("Boost",false,0)
        m.speed=0
        s.heroAnim="Boost"
    end
    local drift=(1-f)^2
    m.position=V(p.x,.22*drift,p.z+1.65*drift)
    m.angles=V(6*drift,180,0)
    m.elapsed=m:getAnimationDuration("Boost")*min(1,.27+f*.73)
    if f<.55 and advance then
        for i,k in ipairs({"JetR","JetL"}) do s.jets[i]:addPoint(m:getBoneWorldPosition(k)) end
    end
    local w=fade(f)
    local zoom=s.rangeZoom+(b.terrain.rects and 1 or 0)
    local shoulder=(1-w)*1.86
    s.camera:lookAt(V(p.x+shoulder,2.06+(4.79+zoom*.82)*w,p.z+6.6+(4.1+zoom)*w),
        V(p.x+shoulder*.28,1.75-.75*w,p.z-1.72-s.rangeZoom*.74))
    s.rim.position=V(p.x,1.45,p.z-1.4)
    s.rim.intensity=7
end
function Arrival.play(s,b,shot,dt)
    local state=s.arrival or begin(s,b,shot)
    local q=b.entryTime*24
    local advance=dt>0 and q>state.last
    if b.entryTime>=shot.exit then
        follow(s,state,b,shot,advance)
    else
        local row=sample(state,q)
        local m,p=s.hero,b.player
        -- Rotate the local +Z action to face down the actual mission's -Z.
        -- Shorten the travel on maps with open water either side of the road.
        local length=state.track[1+math.floor(shot.exit*24+.5)][3]-row[3]
        local span=b.terrain.model=="Circuit" and 2 or state.slot==6 and 15 or 10
        local travel=min(1,span/(state.track[#state.track][3]-state.track[1][3]))
        m.position=V(p.x-row[1],row[2],p.z+1.25+travel*length)
        m.angles=state.slot==1 and V(0,180,0) or V(row[4],180+row[5],row[6])
        m.elapsed=b.entryTime
        s.flash.intensity=s.flash.intensity*math.exp(-14*dt)
        if state.slot==1 then strider(s,state,q,advance)
        elseif state.targets then duel(s,state,q,row,advance)
        else
            contact(state,m)
            Debut.play(s,state,q,advance,edge,impact)
        end
        frame(s,state,q,row)
    end
    state.last=q
end
return Arrival
