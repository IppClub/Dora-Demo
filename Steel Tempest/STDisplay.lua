local D = require("Dora")
local pilots = require("STPilots")
local K=require("STKit")
local T=require("STTiming")
local Draft=require("STDraft")
local terrain=require("STTerrain")
local V,C = D.Vec2,D.Color
local node,canvas,rect,poly,panel,shade=K.node,K.canvas,K.rect,K.poly,K.panel,K.shade
local text,set,faceRect,face,key,meter=K.text,K.set,K.faceRect,K.face,K.key,K.meter
local logo,band,timecode=K.logo,K.band,K.timecode
local sin,floor,min,max,sqrt = math.sin,math.floor,math.min,math.max,math.sqrt
local amber,white,muted,ink=K.amber,K.white,K.muted,K.ink
local aqua,red,lavender=0xff68f3de,0xffff695c,0xffc698ff
local maxHP,maxSpeed,maxDash=0,0,0
for _,p in ipairs(pilots) do
    maxHP,maxSpeed,maxDash=max(maxHP,p.hp),max(maxSpeed,p.speed),max(maxDash,p.dash)
end
local Display = {}
Display.__index = Display

function Display:hangar()
    local g=self.menu
    local d=canvas(g)
    rect(d,-1600,-540,1599,2100,0xf3060e19)
    shade(d,0,-540,444,2100,0xfa060e19,0xe1070f1b)
    shade(d,444,-540,318,2100,0xe1070f1b,0x00070f1b)
    shade(d,-1600,517,4500,203,0x00050d17,0xfe050d17,true)
    rect(d,-1600,720,4500,1200,0xfe050d17)
    -- Flight insignia and masthead
    poly(d,amber,68,38,84,52,100,38,84,65)
    poly(d,white,49,34,67,41,80,63,63,48)
    poly(d,white,119,34,101,41,88,63,105,48)
    poly(d,amber,84,29,87,36,94,39,87,41,84,48,81,41,74,39,81,36)
    text(g,"DORA  SSR",136,48,21,white,0,2)
    text(g,"/   第七机动队",279,48,17,muted)
    panel(d,432,33,109,31,0xe028384a,7)
    self.level=text(g,"",486,48,18,amber,.5,1)
    logo(d,"STEEL",59,97,1.13,white)
    logo(d,"TEMPEST",48,196,1.02,0xffff9d31)
    text(g,"钢 铁 风 暴",55,309,26,white,0,2)
    rect(d,223,298,2,24,amber)
    text(g,"机 甲 无 双",248,310,22,amber,0,2)
    self.progress=text(g,"",535,310,17,white,1)
    rect(d,55,341,480,1,0x4da3c7ed)
    self.faces={}
    for i=1,#pilots do
        local x=55+(i-1)*70
        self.faces[i]=face(g,self.texture,i,x,374,61)
        key(g,x-4,366,70,82,function() self.buttons.slot=i end)
    end
    self.border=canvas(g)
    rect(d,55,457,108,108,0xff2c455d)
    self.bigPortrait=face(g,self.texture,1,57,459,104)
    self.name=text(g,"",178,473,29,white)
    self.callsign=text(g,"",258,474,17,amber,0,1)
    self.class=text(g,"",534,474,17,muted,1,1)
    self.trait=text(g,"",178,513,17,white)
    self.ultimate=text(g,"",178,548,16,amber)
    -- One row keeps all the launch modes within thumb reach on landscape displays.
    panel(d,50,587,149,60,amber,12)
    text(g,"战役",69,617,22,ink,0,1)
    text(g,"ENTER",124,617,15,ink)
    self.chevron=text(g,"»",170,616,25,ink)
    key(g,48,582,144,69,function() self.buttons.enter=true end)
    local function mode(x,w,caption,shortcut,tone,action)
        panel(d,x,587,w,60,0xff1b3045,12)
        panel(d,x+10,587,w-12,3,tone,2)
        text(g,caption,x+15,617,19,white)
        text(g,shortcut,x+w-21,617,17,tone,1)
        key(g,x-3,582,w-2,69,function() self.buttons[action]=true end)
    end
    mode(197,92,"机能","U",aqua,"tech")
    mode(287,131,"经典挑战","C",muted,"arcade")
    mode(416,131,"无尽生存","V",lavender,"endless")
    self.pointBadge=canvas(g)
    self.points=text(g,"",265,587,14,ink,.5)
    self.mode=text(g,"",54,682,17,white)
    key(g,43,655,134,57,function() self.buttons.mode=true end)
    text(g,"A / D  选人    1–7  直选    M  静音",194,682,15,muted)
    self.record=text(g,"",546,682,14,muted,1)
    -- The right footer belongs to the frame. Keep pilot abilities beside the portrait.
    self.frameMarks=canvas(g)
    self.mech=text(g,"",671,624,31,white,0,1)
    self.weapon=text(g,"",766,626,21,amber,0,1)
    self.style=text(g,"",1228,626,18,white,1)
    self.specs={}
    for i,label in ipairs({"装甲","移速","冲刺距离"}) do
        local x=650+(i-1)*201
        text(g,label,x,665,17,muted)
        self.specs[i]=text(g,"",x+173,664,20,white,1)
    end
end

function Display:select(b)
    local i,p=b.slot,b.pilot
    local roster=b.roster or #pilots
    local d=self.border
    d:clear()
    for j,f in ipairs(self.faces) do
        local locked=j>roster
        f.color=C(j==i and 0xffffffff or locked and 0xff657182 or 0xffabb8cb)
        if locked then
            local x=55+(j-1)*70+49
            panel(d,x-12,410,25,25,0xf2091322,4)
            d:drawRing(V(x,-420),3,5,C(white))
            rect(d,x-6,420,12,9,white)
            rect(d,x-1,422,2,4,ink)
        end
    end
    local x=55+(i-1)*70
    rect(d,x-3,370,67,3,amber)
    rect(d,x-3,436,67,3,amber)
    rect(d,x-3,372,3,65,amber)
    rect(d,x+61,372,3,65,amber)
    poly(d,amber,x+24,357,x+37,357,x+30,364)
    set(self.name,p.name)
    set(self.callsign,p.id.."   /   0"..i)
    set(self.class,i>roster and "预览  ·  "..p.title or p.title)
    set(self.trait,i>roster and string.format("通关第 %02d 章入队  ·  经典挑战可试驾",i-1) or p.trait)
    self.trait.color=C(i>roster and aqua or white)
    set(self.ultimate,p.special.." · "..p.desc)
    set(self.mech,p.mech)
    set(self.weapon,p.weapon)
    set(self.style,p.style)
    set(self.specs[1],tostring(p.hp))
    set(self.specs[2],string.format("%.0f%%",p.speed*100))
    set(self.specs[3],string.format("%.1f",p.dash))
    local marks=self.frameMarks
    marks:clear()
    local accent=0xff000000+p.color
    panel(marks,651,611,12,27,accent,7)
    rect(marks,752,615,1,21,0x8cb4c4d5)
    for k,value in ipairs({p.hp/maxHP,p.speed/maxSpeed,p.dash/maxDash}) do
        meter(marks,652+(k-1)*201,684,173,6,10,value,accent)
    end
    self.bigPortrait.textureRect=faceRect(i)
    self.portrait.textureRect=faceRect(i)
    set(self.pilotName,p.name.."   /   "..p.id)
    self.cutIn.textureRect=faceRect(i)
    self.last,self.lastRoster=i,roster
end

function Display:instruments()
    local g=self.hud
    local bg=canvas(g)
    rect(bg,-1200,-1500,3700,1400,0xfa050e19)
    shade(bg,-1200,-100,3700,222,0xfa050e19,0x00050e19,true)
    shade(bg,-1200,612,3700,180,0x00050e19,0xf5050e19,true)
    rect(bg,-1200,792,3700,1400,0xf5050e19)
    poly(bg,0xc9050c16,20,22,410,22,374,108,20,108)
    rect(bg,19,22,5,86,amber)
    self.portrait=face(g,self.texture,1,25,22,86)
    self.pilotName=text(g,"",126,40,20,white)
    self.hp=text(g,"",379,41,16,white,1)
    self.heat=text(g,"",368,90,13,white,1)
    self.objectiveBG=canvas(g)
    panel(self.objectiveBG,444,75,392,52,0xdf0a1420,9)
    self.bars=canvas(g)
    self.wave=text(g,"",640,33,21,white,.5,1)
    self.timer=text(g,"",640,61,15,muted,.5,1)
    self.kills=text(g,"",1101,37,26,white,1)
    self.score=text(g,"",1101,67,16,amber,1,1)
    self.combo=text(g,"",1238,218,48,amber,1)
    self.comboSub=text(g,"连击   /   HITS",1236,248,16,white,1,1)
    self.status=text(g,"",1240,282,17,white,1)
    self.objective=text(g,"",640,92,17,white,.5)
    self.missionSide=text(g,"",640,92,17,white,.5)
    self.notice=text(g,"",640,153,24,white,.5,1)
    self.pointer=text(g,"",640,400,17,aqua,.5)
    self.alert=text(g,"",640,572,19,white,.5,1)
    self.lesson=text(g,"",38,626,17,white)
    self.shift=text(g,"",23,129,15,white)
    self.loadout=node(g)
    key(g,18,15,106,123,function() self.buttons.next=true end)
    panel(bg,1183,156,68,35,0xd3091422,5)
    text(g,"暂停",1216,173,15,white,.5)
    key(g,1173,151,88,48,function() self.buttons.pause=true end)
    self.support=node(g)
    local console=canvas(self.support)
    panel(console,606,642,163,64,0xe70a1b2d,11)
    rect(console,616,642,150,3,aqua)
    self.linkFace=face(self.support,self.texture,1,618,652,43)
    self.linkName=text(self.support,"",671,662,16,white)
    self.linkState=text(self.support,"",671,686,14,aqua)
    key(self.support,606,638,163,72,function() self.buttons.assist=true end)
    self.skills={}
    for i,binding in ipairs({"J","K","SPACE","L"}) do
        local x=786+(i-1)*119
        local id=({"light","heavy","dash","ult"})[i]
        local caption=text(g,"",x+49,664,20,white,.5)
        local hotkey=text(g,binding,x+49,691,14,muted,.5,1)
        self.skills[i]={x=x,label=caption,hint=hotkey,binding=binding}
        key(g,x-6,632,116,84,function()
            if id=="light" then self.held=true end
            self.buttons[id]=true
        end,function() if id=="light" then self.held=false end end)
    end
    self.walk=text(g,"WASD  移动     Q / E  换人     P  暂停",30,675,16,white)
    self.soundIcon=text(g,"",24,156,14,amber)
    local function move(touch)
        if self.finger~=touch.id then return end
        local dx,dz=touch.location.x-self.ax,self.ay-touch.location.y
        local m=max(36,math.sqrt(dx*dx+dz*dz))
        self.mx,self.mz=dx/m,dz/m
    end
    local stick=key(g,0,250,600,470,function(t)
        if self.finger then return end
        self.ax,self.ay=t.location.x,t.location.y
        self.finger=t.id
    end,function(t)
        if self.finger==t.id then self:release() end
    end)
    stick:onTapMoved(move)
    -- The same pilot card is used for switching and for the close-up,
    -- when the combat HUD has faded out completely.
    self.callout=node(self.root)
    local banner=canvas(self.callout)
    poly(banner,0xdc060f1e,0,195,331,195,292,275,0,275)
    rect(banner,0,192,331,3,amber)
    self.cutIn=face(self.callout,self.texture,1,0,174,105)
    self.skillName=text(self.callout,"",122,222,25,white)
    self.skillHint=text(self.callout,"",123,255,15,amber,0,1)
    self.vignette=canvas(g)
end

function Display:release()
    self.held,self.finger,self.mx,self.mz=false,nil,0,0
end

-- The two enlarged maps are unions of deck rectangles. Preserve gaps on the
-- radar, so movement along the outer lanes remains predictable in a crowd.
local function radar(d,b)
    local x,y,r=1189,-86,62
    local map=b.terrain
    local scale=(r-5)/(map and map.radius or 26)
    d:drawDot(V(x,y),r,C(0xd40b1623))
    d:drawRing(V(x,y),r-1.3,r,C(0x878cb3cc))
    d:drawRing(V(x,y),r*.5-1,r*.5,C(0x408cb3cc))
    if map and map.rects then
        for _,box in ipairs(map.rects) do
            rect(d,x+box[1]*scale,-y+box[2]*scale,(box[3]-box[1])*scale,(box[4]-box[2])*scale,0xff344b5e)
        end
    end
    rect(d,x-r+4,-y,2*r-8,1,0x408cb3cc)
    rect(d,x,-y-r+4,1,2*r-8,0x408cb3cc)
    for _,e in ipairs(b.enemies) do
        local u,v=x+e.x*scale,y-e.z*scale
        if e.marked then
            poly(d,amber,u-5,-v-4,u+5,-v-4,u,-v+5)
        elseif e.role=="gunner" then
            rect(d,u-3,-v-3,6,6,lavender)
        else
            d:drawDot(V(u,v),e.boss and 5 or 2.7,C(e.elite and amber or red))
        end
    end
    local o=b.objective
    if o and o.x then
        local g=V(x+o.x*scale,y-o.z*scale)
        local radius=max(o.radius*scale,6)
        d:drawDot(g,radius,C(0x4448ffe0))
        d:drawRing(g,radius-1.8,radius,C(aqua))
    end
    local p=b.player
    local ax,ay=x+p.x*scale,-y+p.z*scale
    poly(d,white,ax+p.dx*7,ay+p.dz*7,ax-p.dz*5-p.dx*4,ay+p.dx*5-p.dz*4,
        ax+p.dz*5-p.dx*4,ay-p.dx*5-p.dz*4)
end

local function objectiveLabel(b,boss,o)
    if boss and boss.hp>0 then
        local name=b.mission and b.mission.boss or "熔炉巨像"
        return name..(boss.stage and "   /   阶段 0"..boss.stage or "   /   TITAN"),boss.hp/boss.maxHp,red
    end
    if not o then return end
    if o.kind=="defend" then
        local ratio=o.hp/o.maxHp
        local label=b.mission.id==6 and "核心" or "救援舱"
        return string.format("守护%s    %d%%",label,math.ceil(ratio*100)),ratio,ratio>.30 and aqua or red
    elseif o.kind=="relay" then
        local label=o.progress>=1 and "中继站已启动  /  清除余敌" or "进入中继站青色圈    "..floor(o.progress*100).."%"
        return label,o.progress,aqua
    elseif o.kind=="hunt" then
        return string.format("击破标记机   %d / %d",o.count,o.total),o.count/o.total,amber
    end
end

local function target(b)
    local o=b.objective
    if not o then return end
    if o.kind=="relay" and o.progress<1 then return o,aqua end
    if o.kind=="defend" then return o,aqua end
    if o.kind=="hunt" then
        local best,distance
        for _,e in ipairs(b.enemies) do
            if e.marked then
                local d=(b.player.x-e.x)^2+(b.player.z-e.z)^2
                if not distance or d<distance then best,distance=e,d end
            end
        end
        return best,amber
    end
end

-- A compass pointer stays inside the safe area, avoiding the four ability
-- buttons. A nearby objective is already legible from its 3D marker.
function Display:guide(b)
    local o,color=target(b)
    self.pointer.visible=false
    if not o then return end
    local dx,dz=o.x-b.player.x,o.z-b.player.z
    local distance=sqrt(dx*dx+dz*dz)
    if distance<6 then return end
    if b.terrain and b.terrain.rects then
        -- On a split deck the bearing follows the next walkable corner.
        local tx,tz=terrain.aim(b.terrain,b.player,o)
        dx,dz=tx-b.player.x,tz-b.player.z
    end
    local heading=sqrt(dx*dx+dz*dz)
    if heading<.01 then return end
    dx,dz=dx/heading,dz/heading
    local x,y=640+dx*333,357+dz*164
    local d=self.bars
    poly(d,color,x+dx*13,y+dz*13,x-dz*9-dx*6,y+dx*9-dz*6,x+dz*9-dx*6,y-dx*9-dz*6)
    local u,v=x-dx*42,y-dz*25
    panel(d,u-27,v-12,54,24,0xe5060f1d,5)
    self.pointer.visible=true
    self.pointer.position=V(u,-v)
    self.pointer.color=C(color)
    set(self.pointer,tostring(math.ceil(distance)).." m")
end

local function danger(b)
    if b.ice>0 or b.ultimate>0 then return end
    local closest,time
    for _,e in ipairs(b.enemies) do
        if e.zone and e.attack>0 and not e.struck then
            local z=e.zone
            local due=e.attack-e.duration*.5
            if (b.player.x-z.x)^2+(b.player.z-z.z)^2<=z.radius^2 and (not time or due<time) then
                closest,time=e,due
            end
        end
    end
    if closest and time>0 and time>b.invuln then
        local kind=closest.rush and "突袭" or closest.role=="gunner" and "落弹" or "冲击"
        return kind.."预警    "..(b.dodge<=0 and "冲刺闪避" or "离开红圈")
    end
end

function Display:missionHUD(b)
    local mission=b.mission
    local boss=b.boss and b.boss.hp>0 and b.boss
    local name,ratio,color=objectiveLabel(b,boss,b.objective)
    local split=boss and b.objective~=nil or false
    self.objectiveBG.visible=name~=nil
    self.objective.visible=name~=nil
    self.missionSide.visible=split
    if name then
        self.objective.x=split and 550 or 640
        set(self.objective,name)
        meter(self.bars,462,109,split and 174 or 356,8,split and 8 or 16,ratio,color)
        if split then
            local secondary,f,c=objectiveLabel(b,nil,b.objective)
            set(self.missionSide,secondary)
            self.missionSide.x=731
            meter(self.bars,646,109,172,8,8,f,c)
        end
    end
    self:guide(b)
    local warning=danger(b)
    self.alert.visible=warning~=nil
    if warning then
        panel(self.bars,517,553,246,38,0xea9c2029,9)
        panel(self.bars,524,553,239,2,red,1)
        set(self.alert,warning)
    end
    local hint
    if b.endless and b.time<7 then hint="每波三选一强化，每四波迎战巨像。按 F 呼叫援护。" end
    if mission then
        if b.objective and b.objective.kind=="relay" and b.objective.progress<1 and #b.enemies==0 and b.pending==0 then
            hint="跟着青色箭头，在中继站圈内累计停留 2 秒。"
        elseif b.time<7 then
            hint=mission.hint
        elseif b.time<13 and mission.id==1 and b.player.charge>=100 then
            hint="能量已满！按 L 或点击无双释放。"
        end
    end
    self.lesson.visible=hint and hint~="" and not self.finger or false
    if self.lesson.visible then
        shade(self.bars,23,606,610,40,0xea06121f,0x0006121f)
        rect(self.bars,23,607,3,37,aqua)
        set(self.lesson,hint)
    end
end

-- Keep the chosen build legible without opening another menu.
local function loadout(self,b)
    if self.build==b.perks and self.card==b.supply then return end
    self.build,self.card=b.perks,b.supply
    local panelRoot=self.loadout
    panelRoot:removeAllChildren()
    local n=0
    for _,id in ipairs({"arc","phantom","blast","drone","reflex","siphon","twin"}) do
        local rank=b.perks[id]
        if rank then
            local x=40+44*n
            local d=canvas(panelRoot)
            panel(d,x-19,145,40,34,0xe3091422,4)
            Draft.icon(panelRoot,id,x,161,.23)
            for i=1,rank do rect(d,x-14+15*(i-1),176,13,3,Draft.colors[id]) end
            n=n+1
        end
    end
end

function Display:updateHUD(b)
    loadout(self,b)
    local d,p=self.bars,b.player
    d:clear()
    local cap=b.maxHP or b.pilot.hp
    local hpFraction=p.hp/cap
    local hue=hpFraction<.3 and 0xffff5541 or 0xff65efdb
    meter(d,126,61,252,11,10,hpFraction,hue)
    meter(d,126,87,185,6,5,p.charge/100,amber)
    set(self.hp,math.ceil(p.hp-1e-7).." / "..cap)
    set(self.heat,floor(p.charge).."%")
    local m=b.mission
    local wave=string.format("%02d / %02d",b.wave,m and #m.waves or 4)
    set(self.wave,b.endless and string.format("无尽生存   ·   第 %02d 波",b.wave)
        or m and m.name.."   ·   "..wave or "WAVE   "..wave)
    set(self.timer,timecode(b.time).."   ·   "..(b.hard and "极限" or "标准"))
    set(self.kills,string.format("%03d  击破",b.kills))
    set(self.score,string.format("%07d",b.score))
    set(self.shift,b.switch>0 and string.format("换人  %.1fs",b.switch) or b.pilot.special)
    radar(d,b)
    self.combo.visible=b.combo>=2
    self.comboSub.visible=self.combo.visible
    if self.combo.visible then
        set(self.combo,tostring(b.combo))
        rect(d,1135,264,102*b.comboTime/2.6,3,amber)
    end
    local status=b.ice>0 and "时序冻结" or b.fury>0 and "熔核暴走" or b.invuln>.65 and "护盾生效" or ""
    set(self.status,status)
    self:missionHUD(b)
    local note,opacity="",0
    if b.perfect>0 then
        note,opacity="完美闪避",b.perfect
    elseif b.rest>0 then
        note,opacity="区域肃清",b.rest
    elseif b.waveTitle>0 then
        if b.boss and b.boss.hp>0 then
            note="警告   /   "..(m and m.boss or "巨像降临")
        elseif m or b.endless then
            note="第 "..b.wave.." 波   /   "..b.waveSize.." 台敌机"
        else
            note=({"第一波   /   甲板突袭","第二波   /   重装突破","第三波   /   钢铁洪流","警告   /   巨像降临"})[b.wave]
        end
        opacity=b.waveTitle
    end
    self.notice.opacity=min(1,opacity*3)
    set(self.notice,note)
    local cool={0,b.heavy,b.dodge,0}
    local labels={b.pilot.attackLabel,b.pilot.heavyLabel,"冲刺","无双"}
    for i,btn in ipairs(self.skills) do
        local x=btn.x
        local ready=i==4 and p.charge>=100
        panel(d,x,642,108,64,ready and amber or 0xd907111e,10)
        panel(d,x+8,642,99,3,ready and white or i==4 and amber or 0xff92b9ca,2)
        local cooling=cool[i]>0
        set(btn.label,labels[i])
        set(btn.hint,cooling and string.format("%s %.1fs",btn.binding,math.ceil(cool[i]*10)/10) or btn.binding)
        btn.label.color=C(cooling and muted or ready and ink or i==4 and amber or white)
        btn.hint.color=C(cooling and amber or ready and ink or muted)
    end
    local partner=b:wingman()
    self.support.visible=partner~=nil
    if partner then
        local i=b.assist and b.assist.slot or partner
        if self.wing~=i then
            self.wing=i
            self.linkFace.textureRect=faceRect(i)
            set(self.linkName,pilots[i].name.."  F")
        end
        local benefits={"充能","护盾","修复","冻结","重击","冷却","暴走"}
        set(self.linkState,b.assist and "协击中" or b.assistUsed and "已出击" or "援护·"..benefits[i])
        self.support.opacity=b.assistUsed and not b.assist and .48 or 1
    end
    self.walk.visible=not self.finger
    set(self.walk,b.roster==1 and "WASD  移动     P  暂停" or "WASD  移动     Q / E  换机     P  暂停")
    if self.finger then
        local x,y=self.ax,self.ay-720
        d:drawDot(V(x,y),48,C(0x7809172a))
        d:drawRing(V(x,y),46,48,C(0x94dbeffa))
        d:drawDot(V(x+self.mx*36,y-self.mz*36),20,C(0xe0f3f8ff))
    end
    local v=self.vignette
    v:clear()
    if b.damage>0 then
        v.opacity=min(.85,b.damage*2.4)
        shade(v,0,0,158,720,0xddff2914,0x00ff2914)
        shade(v,1122,0,158,720,0x00ff2914,0xddff2914)
    end
end

function Display:updateCallout(b)
    local card=self.callout
    local special=T.inPortrait(b)
    card.visible=self.hud.visible and (special or (b.ultimate==0 and b.switch>.86))
    if not card.visible then return end
    set(self.skillName,special and b.pilot.special or b.pilot.name)
    set(self.skillHint,special and "OVERDRIVE" or "PILOT  /  0"..b.slot)
    if special then
        -- Follow the camera clock through pause and resume. Clear the
        -- card before the first wide shot, even on ultrawide displays.
        local elapsed=T.ultimate-b.ultimate
        local open=min(1,elapsed/.11,(T.portrait-elapsed)/.16)
        card.x=-340*(1-open)^2
        card.opacity=min(1,open*2)
    else
        card.x=-340*max(0,1-(b.switch-.86)*5)
        card.opacity=1
    end
end

function Display:overlay()
    local g=self.cover
    local d=canvas(g)
    rect(d,-1250,-900,4000,2900,0xbe02080e)
    shade(d,270,150,740,427,0xf50b1928,0xf509101a,true)
    rect(d,270,150,740,3,amber)
    band(g,313,181,654)
    self.flag=text(g,"",640,243,42,white,.5,3)
    self.summary=text(g,"",640,310,22,amber,.5)
    self.detail=text(g,"",640,354,18,white,.5)
    self.controls=text(g,"",640,407,17,muted,.5)
    self.secondRow=text(g,"",640,437,17,muted,.5)
    -- Pause and defeat have separate hit regions. Defeat has only one retry.
    local paused,lost=node(g),node(g)
    self.pauseButtons,self.lostButtons=paused,lost
    local function button(group,x,w,caption,color,action)
        panel(canvas(group),x,485,w,55,color)
        text(group,caption,x+w/2,512,20,color==amber and ink or white,.5)
        key(group,x,481,w,66,function() self.buttons[action]=true end)
    end
    button(paused,334,214,"继续  ENTER",amber,"enter")
    button(paused,550,181,"重开  R",0xff395064,"retry")
    button(paused,734,210,"返回机库  B",0xff263a4c,"back")
    button(lost,356,275,"重新出击  R",amber,"enter")
    button(lost,649,275,"返回机库  B",0xff263a4c,"back")
end

function Display.new()
    local self=setmetatable({root=D.Node(),buttons={},mx=0,mz=0},Display)
    D.Director.ui:addChild(self.root)
    self.texture=assert(D.Texture2D(K.art("Squad")))
    self.menu,self.hud,self.cover=node(self.root),node(self.root),node(self.root)
    self:hangar()
    self:instruments()
    self:overlay()
    self.film=require("STFilm").new(self.root,function()return self.buttons end)
    self.muted=text(self.root,"",1225,38,16,amber,1)
    -- Cover the edges of the skybox outside the cinematic frame in portrait.
    self.matte=node(D.Director.ui)
    self.matte.order=20
    self.matte.visible=false
    local d=canvas(self.matte)
    rect(d,-2,-2500,1284,2500,0xff060e18)
    rect(d,-2,720,1284,2500,0xff060e18)
    shade(d,0,-192,1280,192,0x001b344c,0x991b344c,true)
    shade(d,0,720,1280,192,0x991b344c,0x001b344c,true)
    text(self.matte,"横屏游玩体验更佳",640,813,29,muted,.5,3)
    return self
end

function Display:update(b,t,mutedSound,record)
    local size=D.App.bufferSize
    local scale=min(size.width/1280,size.height/720)
    self.root.scaleX,self.root.scaleY=scale,scale
    self.root.position=V(-640*scale,360*scale)
    self.matte.visible=size.width<size.height
    if self.matte.visible then
        self.matte.scaleX,self.matte.scaleY=scale,scale
        self.matte.position=self.root.position
    end
    local menu=b.phase=="hangar"
    local play=b.phase=="play"
    local pause=b.phase=="paused"
    local lost=b.phase=="lost"
    self.root.visible=menu or play or pause or lost or b.phase=="draft"
    if not self.root.visible then
        self:release()
        return
    end
    self.menu.visible=menu
    self.hud.visible=play and b.entryTime==nil and b.victoryTime==nil
    self:updateCallout(b)
    self.film:update(b)
    self.hud.opacity=b.ultimate>0 and max(0,1-b.ultimate*4) or 1
    self.cover.visible=pause or lost
    if b.phase=="draft" then return end
    if self.last~=b.slot or self.lastRoster~=(b.roster or #pilots) then self:select(b) end
    set(self.muted,mutedSound and not play and "M   /   静音" or "")
    set(self.soundIcon,mutedSound and "静音   M" or "")
    if menu then
        self.chevron.x=169+3*sin(t*4)
        local profile=b.profile or {}
        local points=profile.points or 0
        set(self.level,string.format("LV. %02d",profile.level or 1))
        set(self.progress,string.format("战役   %02d / 07",profile.cleared or 0))
        set(self.mode,b.hard and "极限难度  [H]" or "标准难度  [H]")
        set(self.record,(record or 0)>0 and string.format("BEST %07d",record) or "")
        if self.lastPoints~=points then
            self.lastPoints=points
            self.pointBadge:clear()
            if points>0 then panel(self.pointBadge,337,576,33,22,amber,5) end
            set(self.points,points>0 and tostring(points) or "")
        end
    elseif play then
        if self.hud.visible then self:updateHUD(b) end
    else
        local objective=b.objective
        local breach=objective and objective.kind=="defend" and objective.hp<=0
        local reason=b.mission and b.mission.id==6 and "核心失守" or "救援舱失守"
        set(self.flag,pause and "战斗暂停" or b.endless and "无尽生存  /  第 "..b.wave.." 波" or breach and reason or "机体失联")
        set(self.controls,"WASD 移动   J "..b.pilot.attackLabel.."   K "..b.pilot.heavyLabel.."   空格 冲刺   L 无双")
        local switches=(b:wingman() and "F 援护    " or "")..((b.roster or 7)>1 and "Q / E 换机   1–"..(b.roster or 7).." 直选   " or "")
        set(self.secondRow,switches.."M 静音   P 暂停")
        set(self.summary,string.format("击破  %03d    最高连击  %d    用时  %s",b.kills,b.best,timecode(b.time)))
        local tip=pause and (b.mission and b.mission.hint or "红圈预警时冲刺触发完美闪避，能量满后释放无双。")
            or b.endless and string.format("已守住 %d 波，本次得分 %07d。",b.wave-1,b.score)
            or breach and "防护值归零。贴近青色圆圈，先拦住冲向目标的敌机。"
            or "装甲耗尽。红圈预警时按空格冲刺，避开即将落下的攻击。"
        set(self.detail,tip)
        self.pauseButtons.visible=pause
        self.lostButtons.visible=lost
    end
end
return Display
