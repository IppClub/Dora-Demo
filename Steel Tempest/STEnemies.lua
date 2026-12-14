-- Enemy behavior shared by the story missions and the original arcade mode.
-- A zone is locked at windup. The same circle drives the warning and impact.
local terrain=require("STTerrain")
local E={}
local min,max,sqrt=math.min,math.max,math.sqrt
local stations={{-8,-6},{9,2},{0,-12},{-8,7}}
local pods={{0,0},{-7,-4},{6,-5},{0,4}}

local function marks(n)
    return math.min(3,math.ceil(n/9))
end

function E.objective(b)
    local m=b.mission
    if not m then return end
    local i=(b.wave-1)%4+1
    if m.kind=="relay" then
        local point=stations[i]
        local x,z=point[1],point[2]
        if b.terrain.rects then x,z=terrain.station(b.terrain,b.wave) end
        b.objective={kind="relay",x=x,z=z,radius=4,progress=0}
    elseif m.kind=="defend" then
        local point=pods[i]
        local x,z=point[1],point[2]
        if b.terrain.rects then
            x,z=terrain.station(b.terrain,b.wave)
            x,z=terrain.project(b.terrain,x*.45,z*.45)
        end
        b.objective={kind="defend",x=x,z=z,radius=3.8,
            maxHp=100,hp=b.objective and b.objective.hp or 100}
    elseif m.kind=="hunt" and not b.objective then
        local total=0
        for i,n in ipairs(m.waves) do
            total=total+marks(n-((i==#m.waves and m.boss) and 1 or 0))
        end
        b.objective={kind="hunt",count=0,total=total}
    end
end

function E.role(b,n,boss,elite)
    if boss then return "boss" end
    local m=b.mission
    if b.endless and b.wave>1 and not elite and n%8==2 then
        return ({"charger","gunner","shield"})[(b.wave-2+math.floor(n/8))%3+1]
    end
    if not m then return elite and "elite" or "raider" end
    if b.bossWave then n=n-1 end
    -- Leave the first pack free of special attacks. Later waves introduce
    -- one new pressure point at a time, before the mixed squads arrive.
    if m.id==1 and b.wave>1 and n==2 then return "charger" end
    if n==5 and ((m.id==1 and b.wave==3) or (m.id==2 and b.wave>1)) then return "gunner" end
    if m.kind=="hunt" and n%9==0 and n<27 then
        return ({"charger","shield","gunner"})[(b.wave+math.floor(n/9)-1)%3+1],true
    end
    if m.id>=3 and n%9==4 then return "gunner" end
    if m.id>=2 and n%8==2 then return "charger" end
    if m.id>=4 and n%8==6 then return "shield" end
    if m.id>=5 and n%9==0 and not elite then return "charger" end
    return elite and "elite" or "raider"
end

function E.tune(b,e)
    local m=b.mission
    if b.endless then
        e.pressure=min(1,(b.wave-1)*.11)
        if e.boss then e.stage,e.chapter=1,5 end
        return
    end
    if not m then return end
    e.chapter=m.id
    local mult=1+(m.id-1)*.075
    if e.boss then
        e.stage=1
        local integrity={[2]=680,[4]=995,[5]=1570,[7]=2200}
        e.hp=(integrity[m.id] or 1280)*(b.hard and 1.35 or 1)
    else
        if e.role=="charger" then e.speed=e.speed*1.23 end
        if e.role=="shield" then e.speed=e.speed*.8 end
        if e.marked then
            e.hp=218*(b.hard and 1.4 or 1)
            e.radius=1.02
        elseif e.role=="gunner" then e.hp=e.hp*.87 end
        e.hp=e.hp*mult
    end
    e.hp=math.floor(e.hp+.5)
    e.maxHp=e.hp
    -- Escorts are harassed by a subset of the force. Other foes screen it.
    e.siege=m.kind=="defend" and not e.boss and e.id%3~=0 and e.role~="gunner"
    if m.id==1 and b.wave==1 then return end
    -- The first mission teaches the red circles. By the last sector enemies
    -- recover much sooner, especially the ones covering a boss.
    local pressure=min(1,(m.id+b.wave*.5-1)/7)
    e.pressure=pressure
    e.speed=e.speed*(1.06+.18*pressure)
    if e.role=="raider" and not e.siege and e.id%3~=0 then
        e.flank=e.id%3==1 and 1 or -1
    end
    if e.role=="gunner" or e.role=="charger" then
        -- Offset the first volley of units that arrive on the same frame.
        e.cd=.35+.25*(e.id%5)
    end
end

local function beginAttack(b,e,target,dx,dz,d)
    e.turn=e.turn+1
    e.damage=nil
    e.area=e.boss and e.turn%2==0
    e.duration=e.boss and (e.area and 2.28 or 1.55) or 1.12
    e.reach=e.area and 8.4 or e.boss and 4.55 or e.elite and 3.25 or 2.88
    e.zone,e.rush,e.victim=nil,false,target
    local function circle(at,radius,duration,damage,rush)
        e.area,e.duration,e.damage,e.rush=true,duration,damage,rush
        e.zone={x=at.x,z=at.z,radius=radius}
    end
    -- Lead a moving pilot by at most half the radius. Standing still or
    -- reversing direction can beat a prediction, and telegraphs never track.
    local function lead(radius,duration,damage)
        circle(target,radius,duration,damage)
        if target.anim=="Run" then
            local ahead=radius*.5
            e.zone.x,e.zone.z=terrain.project(b.terrain,target.x+target.dx*ahead,target.z+target.dz*ahead)
        end
    end
    if e.stage then
        -- Breaker charges, Iris marks a fixed impact point, Titan punishes
        -- close combat. Beacon chains all three in a predictable cycle.
        if e.chapter==2 then
            if d>4 or e.turn%2==1 then circle(target,2.6+.35*e.stage,2.05,15,true)
            else circle(e,4+.8*e.stage,2.28,20) end
        elseif e.chapter==4 then
            local large=e.turn%3==0
            if large then circle(target,6,2.15,22)
            else lead(2.65+.45*e.stage,1.65,13) end
        elseif e.chapter==7 then
            if e.turn%3==1 then circle(target,3.6,1.75,18,true)
            elseif e.turn%3==2 then lead(3+e.stage,1.85,21)
            else circle(e,6+e.stage,2.35,27) end
        else
            if e.turn%2==0 then circle(e,5.2+e.stage,2.3,27)
            else circle(e,4.9,1.61,18) end
        end
    elseif e.role=="gunner" then
        if e.turn%2==1 then lead(3.35,1.84,11)
        else circle(target,3.9,2.08,12) end
    elseif e.role=="charger" and d>4 then
        circle(target,2.9,1.65,12,true)
    elseif e.siege then
        e.area=true
        e.zone={x=target.x,z=target.z,radius=2.3}
    elseif e.role=="shield" then
        circle(e,4.2,1.48,15)
    elseif e.pressure then
        e.duration=1.08-.18*e.pressure
        e.reach=e.reach+.33
    end
    if e.zone then e.reach=e.zone.radius end
    if e.stage then e.duration=e.duration*(1-.07*(e.stage-1)) end
    if b.hard then e.duration=e.duration*.83 end
    if e.pressure then
        -- Impact lands halfway through the animation. Keep enough time for
        -- a deliberate dodge even in the last phase on the higher setting.
        e.duration=max(e.duration,e.zone and 1.2 or .82)
    end
    e.attack,e.struck=e.duration,false
    e.attackId=e.attackId+1
    e.anim,e.dx,e.dz="Attack",dx,dz
    b:emit("warn",e)
end

local function impact(b,e)
    e.struck=true
    if e.area then b:emit("shock",e.zone or e,e.reach) end
    if e.victim==b.objective and e.siege then
        local o=b.objective
        local amount=e.elite and 7 or 4
        if e.chapter==2 then amount=amount-1 end
        if b.hard then amount=amount+1 end
        o.hp=max(0,o.hp-amount)
        b:emit("breach",o,amount)
        if o.hp<=0 then
            b.phase="lost"
            b:emit("lost",b.player)
            return
        end
    end
    b:damagePlayer(e)
end

-- Resolve thresholds at damage time, even under freeze or hit stop. Active
-- telegraphs keep their original duration and location through a transition.
function E.updateStage(b,e)
    local ratio=e.hp/e.maxHp
    local stage=ratio<.30 and 3 or ratio<.66 and 2 or 1
    if e.stage>=stage then return end
    e.speed=e.speed*1.14^(stage-e.stage)
    e.stage=stage
    e.cd=min(e.cd,.14)
    if e.hp>0 then b:emit("enrage",e,stage) end
end

function E.advance(b,e,i,dt)
    if e.attack>0 then
        e.attack=max(0,e.attack-dt)
        local remaining=e.attack-e.duration*.5
        if e.rush and not e.struck and remaining<.22 then
            local f=min(1,dt/max(dt,remaining+dt))
            e.x,e.z=e.x+(e.zone.x-e.x)*f,e.z+(e.zone.z-e.z)*f
        end
        if remaining<=0 and not e.struck then impact(b,e) end
        if e.attack<=0 then
            e.cd=e.boss and .46 or .78+.17*(i%6)
            if e.stage then
                e.cd=e.chapter==4 and .21 or .50-.11*e.stage
            elseif e.pressure then
                e.cd=(.53+.12*(e.id%5))*(1-.29*e.pressure)
                if e.siege then e.cd=e.cd+.24 end
            end
            e.zone,e.rush=nil,false
        end
        return
    end
    local target=e.siege and b.objective or b.player
    local tx,tz=target.x,target.z
    if b.terrain.rects then tx,tz=terrain.aim(b.terrain,e,target) end
    local routing=tx~=target.x or tz~=target.z
    local dx,dz=tx-e.x,tz-e.z
    local d=sqrt(dx*dx+dz*dz)
    if d<.0001 then dx,dz=0,-1 else dx,dz=dx/d,dz/d end
    local near=e.boss and 3.55 or e.elite and 2.25 or 1.88
    local distance=near+.46
    if e.role=="gunner" then
        -- Once the squad is broken, the gunner pursues between volleys.
        -- A remaining guard can finish a wave without abandoning the pod.
        if b.pending==0 and #b.enemies<=3 and e.turn>0 then near,distance=2.2,4
        else near,distance=9.5,15.5 end
    elseif e.role=="charger" then
        distance=11
    elseif e.role=="shield" and not e.siege then
        distance=3.7
    elseif e.chapter==2 and e.boss then
        distance=10
    elseif e.chapter==4 and e.boss then
        near,distance=7,15
    elseif e.chapter==7 and e.boss then
        distance=e.turn%3==2 and 5.2 or 13.5
    elseif e.chapter==5 and e.boss then
        distance=e.turn%2==1 and 5.3+e.stage or 4.5
    elseif e.pressure and not e.siege then
        distance=distance+.34
    end
    if routing then near=0 end
    if e.role=="gunner" and not routing and d<distance and e.cd<=0 then
        -- Even after a long approach or a stun, split fresh volleys into
        -- distinct warnings rather than stacking several circles at once.
        for _,other in ipairs(b.enemies) do
            if other.role=="gunner" and other.attack>0 and not other.struck then
                e.cd=max(e.cd,.48-(other.duration-other.attack))
            end
        end
    end
    if not routing and d<distance and e.cd<=0 then
        beginAttack(b,e,target,dx,dz,d)
    else
        e.dx,e.dz=dx,dz
        if d>near then
            local v=min(d-near,e.speed*dt)
            -- Split the pack around the player instead of queuing all
            -- raiders in one melee arc. Stay on the current bridge.
            if e.flank and not routing and d>3.4 and d<12 and #b.enemies>3 then
                local x,z=.8*dx-.6*dz*e.flank,.8*dz+.6*dx*e.flank
                if terrain.clear(b.terrain,e.x,e.z,e.x+x*1.5,e.z+z*1.5) then
                    dx,dz=x,z
                end
            end
            e.x,e.z=e.x+dx*v,e.z+dz*v
            e.anim="Run"
        else e.anim="Idle" end
    end
end

return E
