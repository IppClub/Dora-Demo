-- Simulation uses the deck's XZ plane. Graphics and sound consume events after each step.
local timing = require("STTiming")
local Perks = require("STPerks")
local pilots = require("STPilots")
local kits = require("STMoves")
local enemies = require("STEnemies")
local terrain = require("STTerrain")
local Battle = {}
Battle.__index = Battle
local min, max, abs, sqrt, sin, cos = math.min, math.max, math.abs, math.sqrt, math.sin, math.cos
local waveSizes = {20, 30, 40, 15}
local function unit(x,z)
    local d = sqrt(x*x+z*z)
    if d < .0001 then return 0, -1, 0 end
    return x/d, z/d, d
end

local function signal(self, kind, who, value)
    local q = self.events
    q[#q+1] = {kind=kind, who=who, value=value}
end

Battle.emit=signal

local function capacity(self,pilot)
    return math.floor(pilot.hp*(1+.10*(self.mods.hull or 0))+.5)
end

local function charge(self,n)
    self.player.charge=min(100,self.player.charge+n*(1+.12*(self.mods.reactor or 0)))
end

function Battle.new(slot)
    return setmetatable({
        mods={}, perks={}, waves=waveSizes, maxHP=pilots[slot or 1].hp,
        phase="hangar", slot=slot or 1, pilot=pilots[slot or 1], enemies={}, events={},
        player={x=0,z=4,dx=0,dz=-1, hp=pilots[slot or 1].hp, charge=32, anim="Idle"},
        wave=0, time=0, kills=0, score=0, combo=0, best=0, chain=0, serial=0,
        dodge=0, heavy=0, switch=0, invuln=0, ice=0, fury=0, comboTime=0,
        chainTime=0, slow=0, rest=0, spawnTime=0, pending=0, damage=0, ultimate=0,
        stop=0, supplyTime=0, waveTitle=0, perfect=0, inputTime=0, actionCount=0,
    }, Battle)
end

function Battle:select(slot)
    if self.entryTime or self.victoryTime or not pilots[slot] or slot == self.slot or self.switch>0 or self.ultimate>0 then return end
    if self.assist and slot==self.assist.slot then return end
    if self.phase~="hangar" and slot>(self.roster or #pilots) then return end
    -- Carry damage across chassis without losing fractions to repeated rounding.
    local p=self.player
    local nextMax=capacity(self,pilots[slot])
    p.hp=p.hp/self.maxHP*nextMax
    self.maxHP=nextMax
    self.slot, self.pilot = slot, pilots[slot]
    self.action,self.chain,self.chainTime,self.inputTime,self.stop=nil,0,0,0,0
    p.anim="Idle"
    if self.phase == "play" then
        self.switch = 1.5
        self.invuln = max(self.invuln,.43)
        signal(self, "switch", self.player)
        if self.mods.relay==1 then self:pulse(p.x,p.z,6,38,10) end
    else
        signal(self, "select")
    end
end

function Battle:spawn()
    self.serial = self.serial+1
    local n = self.waveSize-self.pending
    local boss = self.bossWave and n==0
    local elite = not boss and self.wave>1 and n%6==3
    local role,marked=enemies.role(self,n,boss,elite)
    elite=marked or role=="elite" or role=="shield" or false
    local x,z
    if boss then
        x,z = 0,self.terrain.rects and -21 or -10
    elseif self.terrain.rects then
        x,z=terrain.spawn(self.terrain,self.serial,self.wave)
    elseif n < 12 and self.wave==1 then
        local a = (n%6-2.5)*.49
        local r = n<6 and 7 or 11
        x,z = r*sin(a),4-r*cos(a)
    else
        local a = self.serial*2.39996
        x,z = 22*sin(a),22*cos(a)
    end
    x,z=terrain.project(self.terrain,x,z)
    local hp = boss and 1280 or (elite and 132 or 35+self.wave*5)
    if self.endless then
        -- Increase durability by circuit, keeping movement readable in long runs.
        local lap=math.floor((self.wave-1)/4)
        hp=math.floor((boss and 1150 or elite and 115 or 35+min(4,self.wave)*5)*(1+.24*lap))
    end
    if self.hard then hp=math.floor(hp*1.42) end
    local e = {x=x,z=z, id=self.serial, hp=hp,maxHp=hp, vx=0,vz=0, y=0,vy=0,
        dx=0,dz=1,boss=boss,elite=elite, anim="Run", radius=boss and 1.61 or elite and .83 or .64,
        speed=(boss and 3.7 or (3.5+.31*min(8,self.wave)+(n%5)*.22))*(self.hard and 1.2 or 1), attack=0,
        stunned=0, flash=0, cd=.52+n%4*.17, turn=0, attackId=0}
    e.role,e.marked=role,marked
    enemies.tune(self,e)
    self.enemies[#self.enemies+1] = e
    if boss then self.boss=e end
    self.pending = self.pending-1
    signal(self, "spawn", e)
end

function Battle:beginWave()
    self.assist,self.assistUsed=nil,false
    self.wave=self.wave+1
    local index=self.endless and (self.wave-1)%#self.waves+1 or self.wave
    self.waveSize=self.waves[index]
    self.pending=self.waveSize
    self.bossWave=index==#self.waves and
        (not self.mission or self.mission.boss~=nil or self.mission.kind=="boss")
    self.boss=nil
    Perks.wave(self)
    enemies.objective(self)
    self.waveTitle=1.85
    self.spawnTime=1.6
    self.rest=0
    if self.wave>1 then
        self.player.hp=min(self.maxHP,self.player.hp+((self.mission or self.endless) and 10 or 22))
        self.player.charge=min(100,self.player.charge+((self.mission or self.endless) and 8 or 16))
    end
    local initial=self.bossWave and 6 or min(18,12+self.wave*2)
    if self.mission and self.wave==1 and self.mission.id<=2 then
        -- Give a new pilot room to learn the controls before the second group.
        initial=self.mission.id==1 and 4 or 6
        self.spawnTime=3.2
    end
    for _=1,min(self.pending,initial) do self:spawn() end
    signal(self,"wave")
end

function Battle:start(withEntry)
    self.phase="play"
    self.terrain=terrain.get(self.mission)
    if self.slot>(self.roster or #pilots) then
        self.slot,self.pilot=1,pilots[1]
    end
    self.maxHP=capacity(self,self.pilot)
    self.player.hp=self.maxHP
    self.entryTime=withEntry and 0 or nil
    self.waves=self.mission and self.mission.waves or waveSizes
    self:beginWave()
end

-- Critical repairs are a safety net and never cost the player a draft.
function Battle:resupply()
    local p,o=self.player,self.objective
    self.repair=nil
    if p.hp*100+1e-7<self.maxHP*34 or (o and o.hp and o.hp<45) then
        p.hp=min(self.maxHP,p.hp+math.ceil(self.maxHP*.24))
        self.repair="已应急修复装甲"
        if o and o.hp then
            o.hp=min(o.maxHp,o.hp+18)
            self.repair="已抢修机体和守护目标"
        end
    end
end

function Battle:choose(index)
    if self.phase~="draft" then return false end
    local card=self.cards[index]
    if not card or not Perks.apply(self,card) then return false end
    self.cards,self.choice,self.phase=nil,nil,"play"
    self.supply,self.supplyTime=card,2.75
    signal(self,"supply",self.player,card)
    return true
end

local dodge = {anim="Boost",duration=.22,step=0}
local burst = {anim="Heavy",duration=timing.strike,step=0}
local specials = {
    {count=3, radius=9.5, damage=58}, {count=1, radius=11, damage=154},
    {count=1, radius=13, damage=115}, {count=1, radius=32, damage=93},
    {count=1, radius=14, damage=215}, {count=5, radius=10, damage=34},
    {count=1, radius=10, damage=133},
}

local function face(self,p,x,z,moving,range)
    local best,nearest = range,range
    for _,e in ipairs(self.enemies) do
        local dx,dz,d=unit(e.x-p.x,e.z-p.z)
        local cost = d-e.radius-(moving and (dx*x+dz*z)*2.6 or 0)
        if cost < best and (not self.terrain.rects or self.slot==4 or terrain.clear(self.terrain,p.x,p.z,e.x,e.z)) then
            best,nearest,p.dx,p.dz=cost,d-e.radius,dx,dz
        end
    end
    if best==range then
        if moving then p.dx,p.dz=x,z
        elseif self.mission then return 0 end
    end
    return nearest
end

function Battle:beginMove(move,x,z,moving)
    local p=self.player
    local step = move.step
    local duration=move.duration
    if move==dodge then
        if moving then p.dx,p.dz=x,z end
        self.dodge=self.pilot.dashCD*(1-.07*(self.mods.drive or 0))
        step=self.pilot.dash
        self.invuln=max(self.invuln,.32)
        for _,e in ipairs(self.enemies) do
            local target=e.zone or e
            if self.ice<=0 and e.attack>0 and not e.struck and e.attack<=e.duration*.5+.19
                and (p.x-target.x)^2+(p.z-target.z)^2<(e.reach+1)^2 then
                self.slow, self.perfect = 1.05, 1.05
                charge(self,19)
                if self.mods.reflex==1 then self:pulse(p.x,p.z,8,65,9) end
                Perks.perfect(self)
                signal(self,"perfect",p)
                break
            end
        end
        Perks.dash(self)
    elseif move==burst then
        self.ultimate=duration
        self.invuln=max(self.invuln, self.slot==2 and 4.5 or self.slot==6 and 3 or duration+.35)
        self.chain=0
    else
        local distance=face(self,p,x,z,moving,max(9,move.radius))
        if not move.lane then step=min(step,max(0,distance-.95)) end
        if move.heavy then
            self.heavy=self.pilot.heavyCD
            self.invuln=max(self.invuln,move.lane and duration or .28)
        end
    end
    self.actionCount=self.actionCount+1
    self.action={move=move, elapsed=0, duration=duration, hits=0,step=step,x=p.x,z=p.z,cut=move.lane and {} or nil}
    p.anim=move.anim
    signal(self,"move",p,move==burst and "ultimate" or move==dodge and "boost" or move.heavy and "heavy" or "slash")
end

-- Reel the targets in during windup, before the lethal part of the swing.
-- This lets even light enemies travel inward and sets up the following sweep.
function Battle:reel(move)
    local p=self.player
    for _,e in ipairs(self.enemies) do
        local dx,dz,d=unit(e.x-p.x,e.z-p.z)
        if not e.boss and d<=move.radius+e.radius and terrain.clear(self.terrain,p.x,p.z,e.x,e.z) then
            local speed=min(33,max(0,d-2)*5)*(e.elite and .76 or 1)
            e.attack,e.stunned,e.anim=0,.48,"Idle"
            e.vx,e.vz,e.vy=-dx*speed,-dz*speed,3
        end
    end
    signal(self,"pull",p,move.radius)
end

-- All damage, including secondary effects, goes through the same kill path.
local function damageEnemy(self,i,amount)
    local e=self.enemies[i]
    e.hp,e.flash=e.hp-amount,.095
    if e.stage then enemies.updateStage(self,e) end
    signal(self,"hit",e,amount)
    if e.hp>0 then return end
    self.kills=self.kills+1
    self.score=self.score+(e.boss and 5000 or e.elite and 420 or 100)
    local heal=self.slot==3 and 2 or 0
    self.player.hp=min(self.maxHP,self.player.hp+heal)
    if e.marked then
        -- Dropping a marked commander interrupts its wing. The boss has
        -- an independent control loop and continues the telegraphed attack.
        self.objective.count=self.objective.count+1
        self.player.charge=min(100,self.player.charge+16)
        for _,foe in ipairs(self.enemies) do
            if not foe.boss and foe~=e then
                foe.attack,foe.zone,foe.anim=0,nil,"Idle"
                foe.stunned=max(foe.stunned,1)
            end
        end
        signal(self,"ring",e,5)
    end
    table.remove(self.enemies,i)
    -- Hold the actual last casualty, even when a delayed relay capture or
    -- the rest of an overdrive separates this hit from the victory check.
    if not self.endless and self.wave==#self.waves and self.pending==0 and #self.enemies==0 then
        self.lastTarget=e
        self.lastColor=self.pilot.color
    end
    signal(self,"kill",e)
    Perks.kill(self,e)
end
Battle.damageEnemy=damageEnemy

function Battle:pulse(x,z,radius,damage,push)
    signal(self,"flare",{x=x,z=z},radius)
    for i=#self.enemies,1,-1 do
        local e=self.enemies[i]
        if (x-e.x)^2+(z-e.z)^2<=(radius+e.radius)^2 then
            if push and not e.boss then
                local dx,dz=unit(e.x-x,e.z-z)
                e.attack,e.anim,e.stunned=0,"Idle",max(.28,e.stunned)
                e.vx,e.vz=dx*push,dz*push
            end
            damageEnemy(self,i,damage)
        end
    end
end

-- The next unlocked pilot provides one assist per wave. Switching the lead
-- changes the available assist without requiring a second loadout menu.
function Battle:wingman()
    if (self.mission or self.endless) and (self.roster or 1)>1 then return self.slot%self.roster+1 end
end
function Battle:support(dt,trigger)
    local p=self.player
    if trigger and not self.assistUsed and not self.assist and self.ultimate<=0 and #self.enemies>0 then
        local slot=self:wingman()
        if slot then
            self.assist={slot=slot,x=p.x,z=p.z,dx=p.dx,dz=p.dz,t=0}
            self.assistUsed=true
            signal(self,"support",p,slot)
        end
    end
    local a=self.assist
    if not a then return end
    local before=a.t
    a.t=a.t+dt
    if before<.72 and a.t>=.72 then
        local slot=a.slot
        self:pulse(a.x,a.z,8,slot==5 and 92 or 46,8)
        if slot==1 then p.charge=min(100,p.charge+35)
        elseif slot==2 then self.invuln=max(self.invuln,2)
        elseif slot==3 then p.hp=min(self.maxHP,p.hp+26)
        elseif slot==4 then self.ice=max(self.ice,1.8)
        elseif slot==6 then self.dodge=0;self.heavy=0
        elseif slot==7 then self.fury=max(self.fury,2.4) end
        Perks.support(self,a)
        signal(self,"supportHit",p,slot)
    end
    if a.t>=1.85 then self.assist=nil end
end

function Battle:hitArea(move, ring)
    local p=self.player
    local radius,power,arc=move.radius,move.damage,move.arc
    local ult=move==burst
    if ult then
        local spec=specials[self.slot]
        radius,power,arc=spec.radius*(.65+.35*ring/spec.count),spec.damage,-1
        if self.slot==3 then p.hp=min(self.maxHP,p.hp+36)
        elseif self.slot==4 then self.ice=4
        elseif self.slot==7 then self.fury=6 end
    else
        if self.slot==5 then power=power*(1+min(.4,math.floor(self.combo/10)*.05)) end
        if self.slot==7 and p.hp<self.maxHP*.5 then power=power*1.3 end
        if self.fury>0 then power=power*2 end
    end
    power=power*(1+.07*(self.mods.power or 0))
    if move.beam or move.cone then
        signal(self,move.beam and "beam" or "cone",{x=p.x,z=p.z,dx=p.dx,dz=p.dz},move)
    end
    local hits,first,ignite=0,nil,nil
    for i=#self.enemies,1,-1 do
        local e=self.enemies[i]
        local dx,dz,d=unit(e.x-p.x,e.z-p.z)
        local dot=dx*p.dx+dz*p.dz
        local inRange=d<=radius+e.radius and (d<1.85 or dot>=arc-.001)
        if move.beam then
            local along=d*dot
            local lateral=abs(dx*p.dz-dz*p.dx)*d
            inRange=along>=-e.radius and along<=radius+e.radius and lateral<=move.beam+e.radius
        elseif move.lane then
            -- Sweep the entire travelled segment, even on a low frame rate.
            local act=self.action
            local tx,tz,length=unit(p.x-act.x,p.z-act.z)
            local ex,ez=e.x-act.x,e.z-act.z
            local t=min(length,max(0,ex*tx+ez*tz))
            inRange=not act.cut[e] and (ex-tx*t)^2+(ez-tz*t)^2<=(move.lane+e.radius)^2
            if inRange then act.cut[e]=true end
        end
        if inRange and self.terrain.rects and not ult and not move.beam then
            inRange=terrain.clear(self.terrain,p.x,p.z,e.x,e.z)
        end
        if inRange then
            hits=hits+1
            first=first or e
            local block=e.role=="shield" and e.stunned<=0 and not ult and not move.heavy
                and e.dx*dx+e.dz*dz<-.25
            local amount=math.floor(power*(block and .35 or 1)+.5)
            self.combo=self.combo+1
            self.comboTime=2.6
            self.best=max(self.best,self.combo)
            self.score=self.score+10+min(100,self.combo)
            if not ult then
                charge(self,(self.slot==1 and 4.2 or 3)*(e.boss and 2.1 or 1))
            end
            if not block and not e.boss and (not e.elite or e.attack==0 or ult or move.heavy) then
                local force=(move.push or 13)*(e.elite and .65 or 1)
                if move.barrage and ring==3 then force=9 end
                e.attack,e.stunned=0,move.lift and .68 or .24
                e.vx,e.vz,e.vy=dx*force,dz*force,move.lift or (ult and 7 or 0)
                e.anim="Idle"
            end
            if move.heavy and self.mods.flare==1 and self.action and not self.action.ignited then
                self.action.ignited=true
                ignite=e
            end
            damageEnemy(self,i,amount)
        end
    end
    -- Resolve secondary damage only after iterating the primary hit list.
    if ignite then self:pulse(ignite.x,ignite.z,4.5,45) end
    if first and not ult then Perks.strike(self,move,first) end
    if hits>0 and not move.lane then
        self.stop=(ult or move.beam or move.barrage) and .014 or min(.064,.025+.005*hits)
    end
    if ult or (not move.beam and not move.pull and arc==-1) then
        signal(self,"ring",p,min(radius,15))
    elseif move.barrage and ring==3 then
        signal(self,"ring",p,radius)
    end
end

function Battle:playerStep(dt, input)
    local p=self.player
    local x,z,d=unit(input.x or 0,input.z or 0)
    local moving=d>.12
    local kit=kits[self.pilot.id]
    local mobility=self.pilot.speed*(1+.06*(self.mods.drive or 0))
    if input.ult and p.charge>=100 then self.queued="ult";self.inputTime=.4
    elseif input.heavy and self.heavy<=0 then self.queued="heavy";self.inputTime=.35
    elseif input.light and self.inputTime<=0 then self.queued="light";self.inputTime=.18 end
    if input.dash and self.dodge<=0 and self.ultimate<=0 then
        self:beginMove(dodge,x,z,moving)
        self.inputTime=0
    elseif not self.action then
        local press=self.inputTime>0 and self.queued
        if press=="heavy" and self.heavy<=0 then self:beginMove(kit.heavy,x,z,moving)
        elseif input.light or press=="light" then
            self.chain=self.chainTime>0 and self.chain%#kit+1 or 1
            self.chainTime=.94
            self:beginMove(kit[self.chain],x,z,moving)
        end
        self.inputTime=0
    end
    local act=self.action
    if act then
        local move=act.move
        local was=act.elapsed/act.duration
        act.elapsed=act.elapsed+dt
        local t=min(1,act.elapsed/act.duration)
        local stride=act.step*((1-was)^2-(1-t)^2)
        p.x,p.z=p.x+p.dx*stride,p.z+p.dz*stride
        if moving and move~=dodge and move~=burst and not move.lane then
            local strafe=dt*(move.beam and 6.4 or 3.7)*mobility
            p.x,p.z=p.x+x*strafe,p.z+z*strafe
        end
        if move==burst then
            self.ultimate=max(0,act.duration-act.elapsed)
            local count=specials[self.slot].count
            while act.hits<count and t>=timing.impact+.50*act.hits/count do
                act.hits=act.hits+1
                self:hitArea(move,act.hits)
            end
        elseif move.lane then
            terrain.clamp(self.terrain,p,24.7)
            self:hitArea(move)
        elseif move.pull then
            if was<.12 and t>=.12 then self:reel(move) end
            if t>=.5 and act.hits==0 then
                act.hits=1
                self:hitArea(move)
            end
        elseif move.barrage then
            while act.hits<3 and t>=.36+.17*act.hits do
                act.hits=act.hits+1
                self:hitArea(move,act.hits)
            end
        elseif move~=dodge and t>=.4 and act.hits==0 then
            act.hits=1
            self:hitArea(move)
        end
        if t>=1 then self.action=nil end
    elseif moving then
        p.anim="Run"
        p.dx,p.dz=x,z
        local speed=8.1*mobility*dt
        p.x,p.z=p.x+x*speed,p.z+z*speed
    else p.anim="Idle" end
    terrain.clamp(self.terrain,p,24.7)
end

function Battle:damagePlayer(e)
    local p=self.player
    local dx,dz,d=unit(p.x-e.x,p.z-e.z)
    if e.zone then d=sqrt((p.x-e.zone.x)^2+(p.z-e.zone.z)^2) end
    if self.invuln>0 or d>e.reach or (not e.area and dx*e.dx+dz*e.dz<.18) then return end
    local amount=e.boss and (e.area and 25 or 19) or (e.elite and 13 or 8)
    if e.damage then amount=e.damage end
    if self.hard then amount=math.ceil(amount*1.38) end
    local guarded=self.slot==2 and p.dx*dx+p.dz*dz<0
    if guarded then
        amount=math.ceil(amount*.65)
        signal(self,"guard",p)
    end
    p.hp=max(0,p.hp-amount)
    if p.hp<1e-6 then p.hp=0 end
    self.invuln,self.damage=.58,.36
    self.combo,self.comboTime=0,0
    charge(self,6)
    if not guarded then p.x,p.z=p.x+dx*.52,p.z+dz*.52 end
    terrain.clamp(self.terrain,p,24.7)
    signal(self,"hurt",p,amount)
    if p.hp==0 then self.phase="lost";signal(self,"lost",p) end
end

local function separate(e,other,dt)
    local x,z=e.x-other.x,e.z-other.z
    local gap=e.radius+other.radius
    local d2=x*x+z*z
    if d2>=gap*gap then return end
    local d=sqrt(d2)
    if d<.001 then x,z,d=1,0,1 end
    local strength=(gap-d)*min(.5,dt*9)/d
    local a=other.boss and 1 or e.boss and 0 or .5
    e.x,e.z=e.x+x*strength*a,e.z+z*strength*a
    other.x,other.z=other.x-x*strength*(1-a),other.z-z*strength*(1-a)
end

function Battle:enemyStep(dt)
    local p=self.player
    for i,e in ipairs(self.enemies) do
        e.flash=max(0,e.flash-dt)
        e.cd=max(0,e.cd-dt)
        e.stunned=max(0,e.stunned-dt)
        e.x,e.z=e.x+e.vx*dt,e.z+e.vz*dt
        e.vx,e.vz=e.vx*math.exp(-5*dt),e.vz*math.exp(-5*dt)
        e.vy=e.vy-21*dt
        e.y=max(0,e.y+e.vy*dt)
        if e.y==0 then e.vy=0 end
        local dx,dz,d=unit(p.x-e.x,p.z-e.z)
        local near=e.boss and 3.55 or e.elite and 2.25 or 1.88
        if e.stunned<=0 and e.y==0 then
            enemies.advance(self,e,i,dt)
            if self.phase=="lost" then return end
        end
        for j=1,i-1 do separate(e,self.enemies[j],dt) end
        if not e.siege and d<near-.3 and p.anim~="Boost" and not (self.action and self.action.move.lane) then
            local s=(near-.3-d)*min(1,dt*12)
            e.x,e.z=e.x-dx*s,e.z-dz*s
        end
    end
    -- Separation can push either member of a pair. Project only after all pairs moved.
    for _,e in ipairs(self.enemies) do terrain.clamp(self.terrain,e,25.2) end
end

local timers={"dodge","heavy","switch","invuln","ice","fury","comboTime","chainTime","slow",
              "damage","supplyTime","waveTitle","perfect","inputTime"}
function Battle:step(dt,input)
    if self.phase~="play" then return end
    if self.victoryTime then
        self.victoryTime=self.victoryTime+dt
        if input.skip or self.victoryTime>=timing.victory then
            self.victoryTime,self.phase=nil,"won"
            signal(self,"won",self.player)
        end
        return
    end
    if self.entryTime then
        local old=self.entryTime
        self.entryTime=old+dt
        local shot=timing.entrance(self)
        if not input.skip then
            if old<shot.touchdown and self.entryTime>=shot.touchdown then
                signal(self,"land",self.player)
            end
            if old<shot.close and self.entryTime>=shot.close then
                signal(self,"ignite",self.player)
            end
        end
        if input.skip or self.entryTime>=shot.entry then
            self.entryTime=nil
            signal(self,"ready",self.player)
        end
        return
    end
    if input.slot then self:select(input.slot) end
    -- Reserve the charge now. No Heavy clip, attack event, assist, AI, damage
    -- or cooldown advances until the close-up has run its full duration.
    if self.ultimate==0 and not self.action and self.player.charge>=100 and
        (input.ult or (self.queued=="ult" and self.inputTime>0)) then
        self.ultimate=timing.ultimate
        self.player.charge,self.player.anim=0,"Idle"
        self.chain,self.queued,self.inputTime,self.stop=0,nil,0,0
        signal(self,"portrait",self.player)
    end
    if timing.inPortrait(self) then
        local remaining=self.ultimate-timing.strike
        if remaining>dt+1e-8 then
            self.ultimate=self.ultimate-dt
            return
        end
        self:beginMove(burst)
        dt=max(0,dt-remaining)
        if dt==0 then return end
        input={}
    end
    self.time=self.time+dt
    for _,key in ipairs(timers) do self[key]=max(0,self[key]-dt) end
    if self.comboTime==0 then self.combo=0 end
    self:support(dt,input.assist)
    if self.stop>0 then
        self.stop=max(0,self.stop-dt)
        if not (input.dash or input.ult or input.heavy) then return end
    end
    self:playerStep(dt,input)
    Perks.step(self,dt)
    if self.ice<=0 then
        self:enemyStep(dt*(self.slow>0 and .24 or self.ultimate>0 and .15 or 1))
    end
    if self.phase~="play" then return end
    local o=self.objective
    if o and o.kind=="relay" and o.progress<1 then
        if (self.player.x-o.x)^2+(self.player.z-o.z)^2<=o.radius^2 then
            o.progress=min(1,o.progress+dt/2)
            if o.progress>=1 then
                self.score=self.score+500
                signal(self,"capture",o)
            end
        end
    end
    if self.pending>0 then
        self.spawnTime=self.spawnTime-dt
        if self.spawnTime<=0 and #self.enemies<18 then
            for _=1,min(8,self.pending) do self:spawn() end
            self.spawnTime=1.45
        end
    elseif #self.enemies==0 then
        if o and o.kind=="relay" and o.progress<1 then return end
        -- Finish the last hit and restore the combat camera before scoring.
        if self.ultimate>0 then return end
        if not self.endless and self.wave==#self.waves then
            -- Score and save now. Viewing, skipping or pausing the recap
            -- must not change time bonuses or award the same win twice.
            self.victoryTime=self.lastTarget and 0 or timing.breakEnd
            self.score=self.score+math.floor(max(0,180-self.time)*25)+math.floor(self.player.hp/self.maxHP*1500+.5)
            signal(self,"clear",self.player)
        else
            local draft=self.mission or self.endless
            local before=self.rest
            self.rest=before+dt
            if draft and self.combo>0 then self.comboTime=2.6 end
            if draft and before<.30 and self.rest>=.30 then
                self:resupply()
                -- A press intended for the last target must not spend the
                -- full gauge when the player returns from the card screen.
                self.queued,self.inputTime=nil,0
                self.cards,self.choice=Perks.deal(self),1
                self.phase="draft"
                signal(self,"draft",self.player)
            elseif self.rest>=(draft and .92 or 2) then
                self:beginWave()
            end
        end
    end
end
return Battle
