-- Light cues in cel coordinates. fx(name) travels with the named joint.
local D=require("Dora")
local V,C=D.Vec2,D.Color
local sin,cos,min,max,floor=math.sin,math.cos,math.min,math.max,math.floor
local gold,ice,red,violet=0xffb73f,0x5efaff,0xff4437,0xe496ff
local Signals=require("STSignals")
local knocks=Signals.knocks
local function tint(rgb,a)
    return C(rgb+0x1000000*floor(255*min(1,max(0,a))))
end
local function glow(d,x,y,r,rgb,a)
    if a<.01 then return end
    local p=V(x,-y)
    for i=6,1,-1 do d:drawDot(p,r*i/6,tint(rgb,a*.32/i)) end
end
local function glint(d,x,y,r,rgb,a)
    glow(d,x,y,r,rgb,a)
    if a<.01 then return end
    local center,edge=tint(0xfffcea,a),tint(rgb,0)
    local p={V(x,-y),center}
    local l,r1={V(x-r,-y),edge},{V(x+r,-y),edge}
    local u,v={V(x,-y+r*.10),edge},{V(x,-y-r*.10),edge}
    d:drawVertices({p,l,u,p,u,r1,p,r1,v,p,v,l})
    d:drawDot(V(x,-y),r*.06,tint(0xffffff,a))
end
local function ripple(d,x,y,r,rgb,u)
    if u<0 or u>=1 then return end
    local s=r*(.16+.84*u)
    d:drawRing(V(x,-y),s,s+1.1,tint(rgb,.84*(1-u)^2))
    glow(d,x,y,r*.65,rgb,(1-u)^3)
end
local function answer(d,x,y,r,rgb,t,single)
    for i=1,single and 1 or 3 do ripple(d,x,y,r,rgb,(t-knocks[i])/.84) end
end
local lamps={{"boat1",290,366},{"boat2",407,366},{"boat3",496,371},{"boat4",585,366}}
local stations={{"west",76,121},{"east",700,210},{"island",196,287}}
local function fuse(d,t)
    local p=V(339,-331)
    for i=1,15 do
        local u=(t-i%4*.042)/(.32+.06*(i%5))
        if u>0 and u<1 then
            local a=i*2.4
            local dx,dy=cos(a)*(35+i*2),sin(a)*39+22
            local function at(q) return p+V(dx*q,dy*q-47*q*q) end
            d:drawSegment(at(max(0,u-.08)),at(u),.8,tint(0xffec93,1-u*u))
        end
    end
    ripple(d,339,331,81,0xeaff8c,t/.56)
end

-- The receiver floats above Echo's palm. Use light only, so the moving
-- cloud plate remains visible through and between the bars.
local function echoTrace(d,t)
    local x,y=594,303
    local energy=.5+.5*sin(6*t+.7*sin(4*t))
    local function halo(rx,ry,a)
        local edge=tint(ice,0)
        local fan={{V(x,-y),tint(ice,a)}}
        for i=0,20 do
            local u=i*math.pi/10
            fan[#fan+1]={V(x+rx*cos(u),-y+ry*sin(u)),edge}
        end
        d:drawVertices(fan)
    end
    halo(83,34,.14+.08*energy)
    halo(96,3.2,.58)
    -- A fine, open sweep follows the upper edge of the display.
    local last
    for i=0,28 do
        local u=i/28
        local p=V(x+92*cos(u*math.pi),-y+19*sin(u*math.pi)+8*cos(u*math.pi))
        local a=sin(u*math.pi)*(.38+.41*cos(u*4-2*t)^6)
        local row={{p+V(0,1),tint(ice,0)},{p,tint(ice,a)},{p-V(0,1),tint(ice,0)}}
        if last then
            for k=1,2 do d:drawVertices({last[k],last[k+1],row[k+1],row[k]}) end
        end
        last=row
    end
    for i=-19,19 do
        local u=math.abs(i)/20
        local alpha=(1-u*u)^2
        local carrier=.5+.5*sin(9*t-i*.67+.5*cos(4*t+i))
        local envelope=23/(1+.088*i*i)+8/(1+.21*(i-9)^2)
        local h=1+envelope*(.32+.68*carrier)*(.85+.35*energy)
        local cx=x+i*4
        local edge,core=tint(ice,0),tint(0xdaffff,.98*alpha)
        local rim=tint(ice,.63*alpha)
        local a,b={V(cx,-y+h),core},{V(cx,-y-h),core}
        for side=-1,1,2 do
            local p,q={V(cx+side,-y+h),rim},{V(cx+side,-y-h),rim}
            local l,r={V(cx+3*side,-y+h+.6),edge},{V(cx+3*side,-y-h-.6),edge}
            d:drawVertices({a,b,q,p})
            d:drawVertices({p,q,r,l})
            d:drawVertices({a,p,l,{V(cx,-y+h+2),edge}})
            d:drawVertices({b,q,r,{V(cx,-y-h-2),edge}})
        end
    end
    -- Flecks rise from the trace and fade before reaching the sky.
    for i=1,10 do
        local f=(i*.382+t*.48)%1
        local px=x+65*sin(i*14)+3*sin(f*4+i)
        d:drawDot(V(px,-y+9+f*34),.55+.5*(i%3),tint(ice,.79*sin(math.pi*f)^2))
    end
end

return function(shot,beat,t,f,fx)
    local breath=.5+.5*sin(t*3.4)
    local flicker=.65+.20*cos(t*13)+.15*cos(t*23)
    if shot==1 then
        for i,b in ipairs(lamps) do
            local u=(t-i*.19)%2.4
            glint(fx(b[1]),b[2],b[3],21,gold,.32+.68*max(0,1-3*u))
        end
        -- The one signal on land has a different colour from the fleet.
        if beat>1 then
            glint(fx(),639,268,32,ice,.5+.5*breath)
            if beat==3 then answer(fx(),639,268,73,ice,t)
            else ripple(fx(),639,268,69,ice,t%1.45/1.45) end
        end
    elseif shot==2 then
        glow(fx("body"),258,181,47,gold,.28+.44*breath)
        glint(fx("hand"),636,281,44,ice,.24+.72*breath)
        if beat==3 then answer(fx("body"),258,181,86,gold,t)
        elseif beat==5 then answer(fx("hand"),636,281,83,ice,t,true) end
    elseif shot==3 then
        glow(fx("body"),666,187,43,gold,.34+.46*breath)
        if beat==2 then answer(fx("paw"),151,304,101,gold,t) end
        if beat==2 or beat==5 then answer(fx("body"),666,187,82,gold,t) end
    elseif shot==4 then
        glint(fx("pod"),446,277,47,gold,.42+.30*breath)
        if beat==5 then answer(fx("pod"),446,277,79,ice,t) end
        if beat==6 then
            glint(fx("mech"),410,45,31,gold,flicker)
            glow(fx("shield"),661,159,72,gold,.7+.3*breath)
            ripple(fx("shield"),661,159,117,gold,(t-.33)/.92)
        end
    elseif shot==5 then
        local contact=beat>3 or (beat==3 and t>=Signals.weld)
        local d=fx("body")
        if contact then glint(d,339,331,49,0xeaff7b,flicker) end
        if beat==3 and t>=Signals.weld and t<1.8 then fuse(d,t-Signals.weld) end
    elseif shot==6 then
        -- Locate each unpowered relay in sequence; the actual repair is playable.
        for i,b in ipairs(stations) do
            local u=(t-.22-(i-1)*.52)%2.65
            glint(fx(b[1]),b[2],b[3],26,red,.25+.75*max(0,1-u*2))
            if beat==5 then ripple(fx(b[1]),b[2],b[3],53,red,u) end
        end
        glint(fx(),516,132,46,ice,beat==4 and flicker or .52)
    elseif shot==7 then
        local d=fx("clock")
        local a=-t*1.8
        glint(d,143+132*cos(a),209+132*sin(a),24,violet,.9)
        glint(fx("dial"),266,224,26,violet,.2+.8*breath)
        if beat==2 then answer(d,143,209,127,violet,t) end
    elseif shot==8 then
        local x=363+68*sin(t*2.1-.8)
        local hotspot={V(475,-122),tint(0xff4634,.8)}
        local clear=tint(red,0)
        local l,c,r={V(x-32,-266),clear},{V(x,-266),tint(red,.44)},{V(x+32,-266),clear}
        fx("eye"):drawVertices({hotspot,l,c,hotspot,c,r})
        glint(fx("iris"),472,94,52,red,.53+.42*breath)
        glint(fx("road"),x,266,27,red,flicker)
    elseif shot==9 then
        glint(fx("body"),363,339,24,gold,.15+.75*breath^4)
        glint(fx("grip"),191,365,18,gold,.12+.61*(1-breath)^5)
        glow(fx(),732,193,72,gold,flicker*.6)
    elseif shot==10 then
        glow(fx("titan"),413,96,61,gold,.48+.52*breath)
        glint(fx("fist1"),133,284,22,gold,flicker)
        glint(fx("fist2"),719,214,23,gold,breath)
    elseif shot==11 then
        glow(fx("body"),185,181,41,ice,.24+.55*breath)
        glint(fx("body"),332,221,9,ice,breath^4)
        echoTrace(fx("wave"),t)
    elseif shot==12 then
        local d=fx("lift")
        local alert=beat>=4 and red or gold
        glint(d,363,82,28,alert,breath)
        glint(d,495,95,28,alert,breath)
        glow(d,414,319,63,ice,.4+.5*breath)
        if beat==2 or beat==3 then ripple(d,407,209,65,ice,(t-.34)/1.2) end
    elseif shot==13 then
        glint(fx("lever"),297,266,27,gold,.3+.7*breath)
        glow(fx("lever"),103,425,46,gold,flicker)
        glint(fx("earring"),655,193,12,gold,.7*breath^5)
    elseif shot==14 then
        local d=fx("keeper")
        local a=t*3.4
        local x,y=84*cos(a),19*sin(a)
        glint(d,475+x,180+y-.26*x,20,gold,.96)
        glint(d,481,155,69,beat==4 and red or gold,.55+.45*breath)
        if beat==4 then ripple(fx("hand"),181,245,86,red,(t-.32)%1.44/1.44) end
    elseif shot==15 then
        glint(fx("boat"),305,227,24,gold,.56+.44*breath)
        glint(fx("escort"),661,211,14,gold,.30+.62*(1-breath))
        for i=1,8 do
            local u=(t*.43+i*.382)%1
            glint(fx(),535+sin(i*17)*(9+i*5),230+i*23,9+i,gold,sin(u*3.14)^7*.76)
        end
    elseif shot==16 then
        glow(fx("body"),188,249,44,gold,.33+.44*breath)
        glow(fx("toto"),645,300,45,gold,.3+.47*(1-breath))
        if beat==5 then answer(fx("toto"),645,300,86,ice,t)
        elseif beat==6 then answer(fx("toto"),497,375,91,gold,t) end
    end
end
