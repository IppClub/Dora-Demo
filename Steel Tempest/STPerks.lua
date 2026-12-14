-- Sortie-only upgrades. The simulation owns targeting and impact timing.
-- The renderer consumes snapshots so killing or moving a target is harmless.
local Terrain=require("STTerrain")
local M={}
local min,max,floor=math.min,math.max,math.floor

local order={"arc","phantom","blast","drone","reflex","siphon","twin"}
local specs={
    arc={"雷霆连锁","普攻有 50% 概率引雷\n连锁两次，单次伤害 14","普攻有 75% 概率引雷\n连锁三次，单次伤害 18"},
    phantom={"幻影推进","冲刺后残影追斩\n沿途造成 22 点伤害","冲刺后残影追斩\n范围扩大，伤害升至 38"},
    blast={"过载核心","重击命中后引爆\n周围敌机受 30 点伤害","重击命中后引爆\n周围敌机受 50 点伤害"},
    drone={"浮游机群","部署 1 架浮游机\n每秒自动攻击，伤害 16","部署 2 架浮游机\n每架每秒造成 16 点伤害"},
    reflex={"极限反应","完美闪避触发时停\n冻结敌机 0.8 秒","完美闪避触发时停\n冻结敌机 1.5 秒"},
    siphon={"能量虹吸","击破任意敌机\n额外恢复 2 点无双能量","击破任意敌机\n额外恢复 4 点无双能量"},
    twin={"双重共鸣","援护追加一次冲击\n造成原伤害的 60%","援护追加一次冲击\n造成原伤害的 100%"},
}

-- Once the endless deck runs low, keep every remaining upgrade on offer.
-- Supply cards never consume a permanent or temporary upgrade slot.
local supplies={
    {id="repair",name="应急整备",rank=0,desc="修复 15% 装甲\n下波开始无敌 1.5 秒"},
    {id="charge",name="瞬时充能",rank=0,desc="恢复 35 点无双能量\n溢出暂存，上限 35 点"},
    {id="fury",name="熔核暴走",rank=0,desc="下波开始暴走 3 秒\n普攻与重击伤害翻倍"},
}

-- Separate Park-Miller streams: attacking more often cannot change future
-- offers. Schrage's method keeps intermediate products within signed 32 bits.
local function roll(b,key,n)
    local seed=b[key] or b.draftSeed or 1
    if seed<1 or seed>=2147483647 then seed=1+seed%2147483646 end
    seed=48271*(seed%44488)-3399*floor(seed/44488)
    if seed<=0 then seed=seed+2147483647 end
    b[key]=seed
    return 1+seed%n
end

function M.deal(b)
    local pool,upgrades={},{}
    for _,id in ipairs(order) do
        local rank=(b.perks[id] or 0)+1
        if rank<=2 and (id~="twin" or b:wingman()) then
            local spec=specs[id]
            pool[#pool+1]={id=id,name=spec[1],desc=spec[rank+1],rank=rank}
            if rank==2 then upgrades[#upgrades+1]=#pool end
        end
    end
    -- One evolution is guaranteed whenever available, in a random slot.
    local cards={}
    if #upgrades>0 then
        cards[1]=table.remove(pool,upgrades[roll(b,"draftSeed",#upgrades)])
    end
    while #cards<3 and #pool>0 do
        cards[#cards+1]=table.remove(pool,roll(b,"draftSeed",#pool))
    end
    if #cards<3 and b.endless then
        local options={supplies[1],supplies[2],supplies[3]}
        while #cards<3 do
            cards[#cards+1]=table.remove(options,roll(b,"draftSeed",#options))
        end
    end
    for j=#cards,2,-1 do
        local i=roll(b,"draftSeed",j)
        cards[j],cards[i]=cards[i],cards[j]
    end
    return cards
end

function M.apply(b,card)
    local id=card.id
    if b.endless and card.rank==0 then
        local p=b.player
        if id=="repair" then
            p.hp=min(b.maxHP,p.hp+math.ceil(b.maxHP*.15))
            b.pendingGuard=true
        elseif id=="charge" then
            b.bankedCharge=min(35,(b.bankedCharge or 0)+max(0,p.charge+35-100))
            p.charge=min(100,p.charge+35)
        elseif id=="fury" then
            b.pendingFury=true
        else return false end
        return true
    end
    if not specs[id] or card.rank~=(b.perks[id] or 0)+1 or card.rank>2
        or (id=="twin" and not b:wingman()) then return false end
    b.perks[id]=card.rank
    return true
end

function M.wave(b)
    -- Pending hits cannot cross a wave or strike newly spawned enemies.
    b.perkBlast,b.perkTwin,b.perkDash=nil,nil,nil
    b.droneDelay,b.nextDrone=.25,1
    if b.pendingGuard then b.invuln=max(b.invuln,1.5); b.pendingGuard=nil end
    if b.pendingFury then b.fury=max(b.fury,3); b.pendingFury=nil end
end

local function point(e)
    return {x=e.x,y=(e.y or 0)+1,z=e.z}
end

local function effect(b,id,from,to,radius,index)
    local info=to and point(to) or {}
    info.id,info.rank,info.radius,info.index=id,b.perks[id],radius,index
    b:emit("perk",from,info)
end

-- Secondary damage shares the ordinary rewards and objective handling, but
-- never enters the player's strike loop or triggers another secondary attack.
function M.kill(b,e)
    local rank=b.perks.siphon
    if not rank then return end
    local p=b.player
    p.charge=min(100,p.charge+rank*2)
    effect(b,"siphon",point(e),p)
end

function M.perfect(b)
    local rank=b.perks.reflex
    if not rank then return end
    b.ice=max(b.ice,rank==1 and .8 or 1.5)
    effect(b,"reflex",point(b.player),nil,10)
end

function M.dash(b)
    if not b.perks.phantom then return end
    local p=b.player
    b.perkDash={x=p.x,y=1,z=p.z,dx=p.dx,dz=p.dz,slot=b.slot}
end

function M.support(b,a)
    local rank=b.perks.twin
    if not rank then return end
    local power=a.slot==5 and 92 or 46
    b.perkTwin={x=a.x,y=1,z=a.z,delay=.34,radius=8,
        damage=rank==1 and floor(power*.6+.5) or power}
end

local function nearest(b,from,range,seen)
    local dist,index=range*range
    for i,e in ipairs(b.enemies) do
        local d=(e.x-from.x)^2+(e.z-from.z)^2
        if d<=dist and (not seen or not seen[e]) and Terrain.clear(b.terrain,from.x,from.z,e.x,e.z) then
            dist,index=d,i
        end
    end
    return index
end

-- Called once after all primary targets in a hit have been resolved. A
-- multi-hit heavy (Blaze, Echo) can only plant one charge per action.
function M.strike(b,move,first)
    if move.heavy then
        local rank=b.perks.blast
        if rank and b.action and not b.action.planted then
            b.action.planted=true
            b.perkBlast={x=first.x,y=1,z=first.z,delay=.20,radius=5.2,damage=rank==1 and 30 or 50}
        end
        return
    end
    local rank=b.perks.arc
    if not rank or roll(b,"arcSeed",4)>rank+1 then return end
    local seen,from={[first]=true},first
    for _=1,rank+1 do
        local i=nearest(b,from,7,seen)
        if not i then break end
        local target=b.enemies[i]
        effect(b,"arc",point(from),target)
        seen[target],from=true,target
        b:damageEnemy(i,rank==1 and 14 or 18)
    end
end

local function detonate(b,id,hit,dt)
    hit.delay=hit.delay-dt
    if hit.delay>0 then return hit end
    effect(b,id,hit,nil,hit.radius)
    for i=#b.enemies,1,-1 do
        local e=b.enemies[i]
        if (hit.x-e.x)^2+(hit.z-e.z)^2<=(hit.radius+e.radius)^2 then
            b:damageEnemy(i,hit.damage)
        end
    end
end

-- Sample the actual clamped end position instead of projecting the dash
-- through a deck edge. The capsule includes both endpoints.
local function trace(b,start)
    local p,rank=b.player,b.perks.phantom
    local width=rank==1 and 1.85 or 2.6
    local dx,dz=p.x-start.x,p.z-start.z
    local length2=max(.0001,dx*dx+dz*dz)
    effect(b,"phantom",start,p,width)
    for i=#b.enemies,1,-1 do
        local e=b.enemies[i]
        local x,z=e.x-start.x,e.z-start.z
        local t=min(1,max(0,(x*dx+z*dz)/length2))
        if (x-t*dx)^2+(z-t*dz)^2<=(width+e.radius)^2
            and Terrain.clear(b.terrain,start.x,start.z,e.x,e.z) then
            b:damageEnemy(i,rank==1 and 22 or 38)
        end
    end
end

function M.drone(b,i)
    local p,t=b.player,b.time
    local side=i==1 and -1 or 1
    return p.x+side*(2.15+.17*math.sin(t*2)),2.65+.19*math.sin(t*4+side),p.z+.65+.46*math.cos(t*2+side)
end

function M.step(b,dt)
    if b.ultimate>0 then
        if b.bankedCharge then
            b.player.charge=min(100,b.player.charge+b.bankedCharge)
            b.bankedCharge=nil
        end
        return
    end
    if b.perkDash and (not b.action or b.player.anim~="Boost") then
        trace(b,b.perkDash)
        b.perkDash=nil
    end
    if b.perkTwin then b.perkTwin=detonate(b,"twin",b.perkTwin,dt) end
    if b.perkBlast then b.perkBlast=detonate(b,"blast",b.perkBlast,dt) end
    local rank=b.perks.drone
    if not rank then return end
    b.droneDelay=b.droneDelay-dt
    if b.droneDelay>0 then return end
    local i=nearest(b,b.player,12)
    if not i then b.droneDelay=.1; return end
    local index=b.nextDrone
    local x,y,z=M.drone(b,index)
    effect(b,"drone",{x=x,y=y,z=z},b.enemies[i],nil,index)
    b:damageEnemy(i,16)
    b.droneDelay,b.nextDrone=b.droneDelay+1/rank,index%rank+1
end

return M
