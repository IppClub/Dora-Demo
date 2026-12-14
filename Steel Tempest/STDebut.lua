-- The four recruit sequences share the pilot's in-game rig. All timing is
-- in source frames (24 Hz), including the clock hands and the gold threads.
local D=require("Dora")
local V,C,RGB=D.Vec3,D.Color,D.Color3
local min,max=math.min,math.max
local Debut={}
local function ramp(q,a,b)
    local t=min(1,max(0,(q-a)/(b-a)))
    return t*t*(3-2*t)
end
local function layer(m,alpha,x,y,z,w,h,d,rx,ry,rz)
    m.visible=alpha>.01
    if not m.visible then return end
    m.position,m.scale,m.angles=V(x,y,z),V(w,h,d),V(rx,ry,rz)
    m:getMaterial(0).baseColor=C(RGB(0xffffff),math.floor(255*alpha))
end
function Debut.prepare(state,prop)
    local slot=state.slot
    if slot==2 then
        state.wall=prop(state,"ODHoneycomb")
        state.guard=prop(state,"ODGuard")
    elseif slot==3 then
        state.bloom=prop(state,"ODBloom")
        state.threads={prop(state,"Thread"),prop(state,"Thread")}
    elseif slot==4 then
        state.dial=prop(state,"ODClock")
        state.hands={prop(state,"ODHand"),prop(state,"ODHand")}
        state.beam=prop(state,"Beam")
        local mat=state.beam:getMaterial(0)
        mat.emissive,mat.emissiveIntensity=RGB(0xd8a0ff),3
    else
        state.lion=prop(state,"ODLion")
        state.wave=prop(state,"ODCorona")
    end
end
local function midpoint(a,b)
    return V((a.x+b.x)*.5,(a.y+b.y)*.5,(a.z+b.z)*.5)
end
local function toto(s,state,q,step,hit,edge)
    local m=s.hero
    local shield=m:getBoneWorldPosition("HandL")
    local k=ramp(q,26,34)
    local alpha=k*(1-ramp(q,35,43))
    local radius=2.47+.86*ramp(q,33,42)
    layer(state.wall,.43*alpha,m.x,.06,m.z,radius,k*2.61,radius,0,8,0)
    local w=.41+.49*k
    layer(state.guard,.79*alpha,shield.x,shield.y,shield.z-.74,w,w,w,0,180,0)
    if step and q>38 and q<50 then edge(s,s.tracks,"") end
    if hit then return V(shield.x,shield.y,shield.z-.77) end
end
local function sera(s,state,q,step,hit,edge)
    local m=s.hero
    local p=m:getBoneWorldPosition("HandL")
    local k=ramp(q,16,25)*(1-ramp(q,32,39))
    -- Both strands unwind from the palm, then gather into the sweep.
    for i,motion in ipairs(state.threads) do
        local twist=(i-1)*180+(q-19)*13
        layer(motion,k,p.x,p.y,p.z-.15,k,k,k,twist,8,7)
    end
    local a=ramp(q,28,36)*(1-ramp(q,38,49))
    local r=1.31+2.55*ramp(q,30,50)
    layer(state.bloom,.75*a,m.x,.08,m.z,r,.38+a*.55,r,0,6*q,0)
    if step and q>25 and q<49 then edge(s,s.tracks,"") end
    if hit then return midpoint(m:getBoneWorldPosition("Tip"),m:getBoneWorldPosition("Edge")) end
end
local function tinie(s,state,q,step,hit)
    local m=s.hero
    local p=m:getBoneWorldPosition("HandL")
    local k=ramp(q,17,24)*(1-ramp(q,33,38))
    local r=.48*k
    local x,y,z=p.x-.54,p.y+.05,p.z-.27
    local rewind=ramp(q,23,33)
    layer(state.dial,.96*k,x,y,z,r,r,r,-7,181,0)
    -- The second hand runs back exactly nine ticks (54 degrees).
    for i,hand in ipairs(state.hands) do
        local length=r*(i==1 and 1 or .64)
        local angle=i==1 and -54+54*rewind or 117+.9*rewind
        layer(hand,k,x,y,z-i*.012,length,length,length,-7,181,angle)
    end
    local tip=m:getBoneWorldPosition("Tip")
    if step and q>32 and q<40 then s.aura:emitAt(tip,3) end
    local beam=ramp(q,39,40)*(1-ramp(q,41,45))
    layer(state.beam,beam,tip.x,tip.y,tip.z,.145*beam,.145*beam,10*beam,-5,174,0)
    if hit then return tip end
end
local function rola(s,state,q,step,hit,edge)
    local m=s.hero
    local a=ramp(q,20,31)*(1-ramp(q,36,43))
    local k=1.38+.68*a
    layer(state.lion,.87*a,m.x-.17,2.73,m.z+1.73,k,k,k,-11,165,0)
    local t=ramp(q,36,47)
    local r=1.04+4.8*t
    layer(state.wave,ramp(q,35,37)*(1-t),m.x,.29+t*.47,m.z-.8,r,1,r,0,7*q,0)
    if step and q>32 and q<40 then edge(s,s.tracks,"") end
    if hit then return m:getBoneWorldPosition("Tip") end
end
local cues={[2]=toto,[3]=sera,[4]=tinie,[5]=rola}
function Debut.play(s,state,q,step,edge,impact)
    local m,slot=s.hero,state.slot
    local at=state.shot.close*24
    local hit=state.last<at and q>=at
    local color=s.active.color
    local land=slot==5 and 8 or state.shot.touchdown*24
    if state.last<land and q>=land then
        for _,name in ipairs({"FootR","FootL"}) do
            local p=m:getBoneWorldPosition(name)
            local v=V(p.x,.08,p.z)
            s.smoke:emitAt(v,slot==2 and 11 or 5)
            s.sparks:emitAt(v,slot==2 and 25 or 9)
        end
    end
    if slot==5 and state.last<19 and q>=19 then
        local p=midpoint(m:getBoneWorldPosition("Tip"),m:getBoneWorldPosition("TipL"))
        impact(s,V(p.x,p.y+.105,p.z-.26),43,color)
    end
    local v=cues[slot](s,state,q,step,hit,edge)
    if v then
        impact(s,v,58,color)
        s:pulse({x=m.x,z=m.z},slot==2 and 6.4 or 4.65,color)
        state.ring=s.pulses[#s.pulses]
    end
    if step and (slot~=5 and q<land or q>53) then
        for i,name in ipairs({"JetR","JetL"}) do
            local p=m:getBoneWorldPosition(name)
            s.jets[i]:addPoint(p)
            s.aura:emitAt(p,2)
        end
    end
    m:getMaterial(2).emissiveIntensity=3+4.7*ramp(q,at-9,at)*(1-ramp(q,at,at+5))
end
return Debut
