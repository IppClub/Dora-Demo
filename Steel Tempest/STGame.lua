-- Steel Tempest / 第八个信号. All gameplay runs in Dora SSR.
local D=require("Dora")
local Battle=require("STBattle")
local Timing=require("STTiming")
local Campaign=require("STCampaign")
local pilots=require("STPilots")
local save=require("STSave")
local WebAssets=require("STWebAssets")
local Scene=require("STScene")
local Book=require("STFrames")
local profile=Campaign.decode(save.read())
local scene=Scene.new()
local wing=require("STWing").new()
local ui=require("STDisplay").new()
local draft=require("STDraft").new(ui.root)
local garage=require("STGarage").new()
local panels=Book.new()
local pages=require("STBriefing").new()
local keys,pad,audio=D.Keyboard,D.Controller,D.Audio
local score=require("STScore").new(D.AudioSource)
local b=Battle.new(profile.slot)
b.hard,b.profile,b.roster=profile.hard,profile,profile.roster
local chapter=math.min(7,profile.cleared+1)
local focus,origin,report=1,"hangar",nil
local time,auto=0,true
local fxAt={}
local playing=nil
local tracks={"harbor","rain","rain","steam","steam","rain","harbor","harbor"}
local web=D.App.platform=="Web"
local pending

local function afterAssets(paths,description,go)
    local missing=WebAssets.missing(paths)
    if #missing==0 then go();return end
    local request={label=description,loaded=0,total=#missing}
    pending=request
    WebAssets.load(missing,function(loaded) request.loaded=loaded end,function(ok)
        if pending~=request then return end
        pending=nil
        if ok then
            pages.timer=0
            go()
        else
            pages:notify("资源加载失败    请重试")
        end
    end)
end

local function sortieAssets(mission,slot,endless)
    local names={
        "Beam","Exhaust","Sigil","Sole","Thread","Wave",
        "ODBloom","ODClock","ODComet","ODCorona","ODFlight","ODGrain",
        "ODGuard","ODHand","ODHoneycomb","ODLion","ODMagma","ODPinion","ODRake","ODStar",
    }
    local paths={}
    local function addModel(name) paths[#paths+1]=WebAssets.model(name) end
    addModel(pilots[slot].model)
    for i=1,mission and profile.roster or #pilots do addModel(pilots[i].model) end
    for _,name in ipairs(names) do addModel(name) end
    Scene.collectCombatModels(mission,addModel)
    for _,name in ipairs({"boost","defeat","explosion","heavy","hit","rupture","slash",
        "ultimate","victory","toto","toto_heavy","sera","sera_heavy","tinie","tinie_heavy",
        "rola","rola_heavy","echo","echo_heavy","blaze","blaze_heavy"}) do
        paths[#paths+1]="Audio/"..name..".wav"
    end
    local id=mission and mission.id or 1
    paths[#paths+1]="Audio/"..tracks[id]..".ogg"
    local scoreTrack=(endless or id>=4) and "overdrive" or "breakwater"
    paths[#paths+1]="Audio/"..scoreTrack..".ogg"
    if not mission or mission.boss then
        paths[#paths+1]=id==7 and "Audio/gatekeeper.ogg" or "Audio/titan.ogg"
    end
    return paths
end

local function sound(id)
    if profile.muted or time<(fxAt[id] or 0) then return end
    fxAt[id]=time+(id=="explosion" and .15 or .085)
    audio:play("Audio/"..id..".wav")
end
local function ambience()
    local phase=b.phase
    local id=phase=="story" and panels.id or b.mission and b.mission.id or 1
    local loop=phase~="paused" and phase~="lost" and not profile.muted and tracks[id] or nil
    if loop==playing then return end
    if playing then audio:stopStream(.15) end
    playing=loop
    if loop then audio:playStream("Audio/"..loop..".ogg",true,.36) end
end
local function commit()
    save.write(Campaign.encode(profile))
end
local function hangar(slot)
    b=Battle.new(slot or profile.slot)
    b.hard,b.profile,b.roster=profile.hard,profile,profile.roster
    wing:reset()
    scene:reset()
    ui:release()
    panels.root.visible=false
    report=nil
end
local function map(id,slot)
    local locked=slot and slot>profile.roster
    if locked then slot=profile.slot end
    hangar(slot or profile.slot)
    b.phase="map"
    chapter=math.min(id or profile.cleared+1,7)
    if locked then pages:notify("这位机师尚未入队，已切回 "..b.pilot.name) end
end
local function startSortie(mission,slot,retrying,endless)
    panels.root.visible=false
    wing:reset()
    scene:reset()
    ui:release()
    b=Battle.new(slot)
    b.mission,b.hard,b.endless=mission,profile.hard,endless
    if endless then b.roster=#pilots end
    -- Use independent streams so attacks never change the next hand.
    b.draftSeed=math.random(1,1000000000)
    b.arcSeed=math.random(1,1000000000)
    if mission then
        b.roster,b.mods=profile.roster,profile.mods
        profile.slot=slot<=b.roster and slot or 1
        scene:stage(mission)
        commit()
    end
    report=nil
    b:start(not retrying)
    sound(retrying and "switch" or "boost")
end
local function launch(mission,slot,retrying,endless)
    if mission and not Campaign.available(profile,mission.id) then return end
    if web then
        afterAssets(sortieAssets(mission,slot,endless),"出击准备",function()
            startSortie(mission,slot,retrying,endless)
        end)
    else startSortie(mission,slot,retrying,endless) end
end
local function story(id)
    local function open()
        b.phase="story"
        panels:open(id,auto)
        sound("page")
        if web and Campaign.missions[id] then
            WebAssets.load(WebAssets.missing(sortieAssets(Campaign.missions[id],b.slot)))
        end
    end
    if web then
        local paths=Book.assets(id)
        paths[#paths+1]="Audio/"..tracks[id]..".ogg"
        paths[#paths+1]="Audio/answer.ogg"
        paths[#paths+1]="Audio/tap.wav"
        afterAssets(paths,"剧情准备",open)
    else open() end
end
local function finishStory()
    if panels.id==8 then
        panels.root.visible=false
        profile.ending=true
        commit()
        map(7)
        pages:notify("全员返航   /   可重玩各章，挑战极限难度")
    else
        launch(Campaign.missions[panels.id],b.slot)
    end
end
local function tech()
    origin,focus=b.phase,1
    b.phase="tech"
    sound("select")
end
local function pause()
    if b.phase=="play" then b.phase="paused"
    elseif b.phase=="paused" then b.phase="play" end
    ui:release()
end
local accents={[2]="toto_heavy",[3]="sera_heavy",[4]="tinie_heavy",[5]="rola_heavy"}
local function events()
    for _,ev in ipairs(b.events) do
        scene:handle(ev,b.pilot,b)
        local k=ev.kind
        if k=="move" then
            local id=ev.value
            if b.slot~=1 and (id=="slash" or id=="heavy") then
                id=b.pilot.id:lower()..(id=="heavy" and "_heavy" or "")
            end
            sound(id)
        elseif k=="kill" and not b.victoryTime then sound("explosion")
        elseif k=="hit" or k=="hurt" then sound("hit")
        elseif k=="perfect" or k=="switch" then sound("switch")
        elseif k=="support" then sound("boost")
        elseif k=="supportHit" then sound("heavy")
        elseif k=="select" then sound(k)
        elseif k=="shock" then sound("heavy")
        elseif k=="land" then
            sound(Timing.entrance(b).clip=="Finale" and "hit" or "heavy")
        elseif k=="ignite" then
            local clip=Timing.entrance(b).clip
            sound(clip=="Debut" and accents[b.slot] or clip=="Finale" and "heavy" or "switch")
        elseif k=="draft" then
            ui:release()
            sound("page")
        elseif k=="supply" then
            ui:release()
            sound("select")
        elseif k=="perk" and (ev.value.id=="blast" or ev.value.id=="twin") then sound("heavy")
        elseif k=="clear" then
            report=Campaign.settle(profile,b)
            if b.mission then
                profile.slot=report.recruit or b.slot
                chapter=math.min(b.mission.id+1,7)
            end
            commit()
            ui:release()
            pages.timer=0
        elseif k=="lost" then
            local xp=Campaign.consolation(profile,b)
            if xp>0 then
                commit()
                pages:notify("回收战斗记录   +"..xp.." EXP    /    可在机库调整机能")
            end
            ui:release()
            sound("defeat")
        end
    end
    b.events={}
end
local function down(name) return keys:isKeyDown(name) end
local function held(name) return keys:isKeyPressed(name) end
local function button(name) return pad:isButtonDown(0,name) end
local function consume(layer)
    local tap=layer.buttons
    layer.buttons={}
    return tap
end
local function pilotInput(tap)
    local slot=tap.slot
    local hang=b.phase=="hangar"
    local count=hang and 7 or b.roster or 7
    for i=1,7 do if down(tostring(i)) then slot=i end end
    if down("Q") or button("leftshoulder") or (hang and (down("A") or down("Left") or button("dpleft"))) then
        slot=(b.slot-2)%count+1
    elseif down("E") or button("rightshoulder") or tap.next or (hang and (down("D") or down("Right") or button("dpright"))) then
        slot=b.slot%count+1
    end
    if slot and b.assist and slot==b.assist.slot then
        pages:notify("援护进行中，请等待机师归队")
        return nil
    end
    if slot and slot>count then
        pages:notify(pilots[slot].name.."  ·  通关第 "..(slot-1).." 章后加入")
        return nil
    end
    return slot
end
local function fight(dt,tap)
    local x,z=ui.mx,ui.mz
    if held("A") or held("Left") then x=x-1 end
    if held("D") or held("Right") then x=x+1 end
    if held("W") or held("Up") then z=z-1 end
    if held("S") or held("Down") then z=z+1 end
    local ax,az=pad:getAxis(0,"leftx"),pad:getAxis(0,"lefty")
    if ax*ax+az*az>.055 then x,z=ax,az end
    b:step(dt,{
        x=x,z=z,slot=pilotInput(tap),
        light=held("J") or down("J") or tap.light or ui.held or pad:isButtonPressed(0,"x"),
        assist=down("F") or button("rightstick") or tap.assist,
        heavy=down("K") or button("y") or tap.heavy,
        dash=down("Space") or button("a") or tap.dash,
        ult=down("L") or button("b") or tap.ult,
    })
end
local function change(i,delta,count)
    if delta~=0 then sound("select") end
    return (i+delta-1)%count+1
end
local function tick(dt)
    dt=math.min(.05,dt)
    time=time+dt
    local tap,extra,shop,book=consume(ui),consume(pages),consume(garage),consume(panels)
    local pick=consume(draft).choice
    local phase=b.phase
    local confirm=down("Return") or button("a") or button("start") or tap.enter or extra.enter
    local back=down("B") or down("Escape") or button("b") or tap.back or extra.back or shop.back
    local retry=down("R") or button("x") or tap.retry or extra.retry
    local upgrade=down("U") or tap.tech or extra.tech or button("back")
    local up=down("W") or down("Up") or button("dpup")
    local dn=down("S") or down("Down") or button("dpdown")
    local left=down("A") or down("Left") or button("dpleft")
    local right=down("D") or down("Right") or button("dpright")
    local dir=(up or left) and -1 or (dn or right) and 1 or 0
    if down("M") then
        profile.muted=not profile.muted
        commit()
        sound("select")
    end
    if pending then
        if back then
            pending=nil
            pages.timer=0
        else
            pages:notify(string.format("%s    %02d%%",pending.label,100*pending.loaded//pending.total))
        end
    elseif phase=="hangar" or phase=="map" then
        local slot=pilotInput(phase=="map" and extra or tap)
        if slot then
            afterAssets({WebAssets.model(pilots[slot].model)},"机甲准备",function()
                b:select(slot)
                if slot<=profile.roster then profile.slot=slot;commit() end
            end)
        end
        if not pending and (down("H") or tap.mode or extra.mode or button("y")) then
            profile.hard=not profile.hard
            b.hard=profile.hard
            commit()
            sound("select")
        end
        if not pending then
            if upgrade then tech()
            elseif phase=="hangar" then
                if down("V") or tap.endless or button("rightstick") then launch(nil,b.slot,false,true)
                elseif down("C") or tap.arcade or button("x") then launch(nil,b.slot)
                elseif confirm then map(nil,b.slot);sound("page") end
            elseif back then hangar(b.slot)
            elseif (down("T") or extra.ending) and profile.cleared==7 then story(8)
            else
                if extra.row then
                    chapter=extra.row
                    sound("select")
                else chapter=change(chapter,dir,7) end
                if confirm or retry then
                    if not Campaign.available(profile,chapter) then
                        pages:notify("先完成第 "..(chapter-1).." 章")
                    elseif retry and chapter<=profile.cleared then
                        launch(Campaign.missions[chapter],b.slot)
                    else story(chapter) end
                end
            end
        end
    elseif phase=="story" then
        if back then
            map(math.min(7,panels.id),b.slot)
        elseif down("S") or book.skip or button("start") then finishStory()
        else
            if down("A") or book.auto or button("y") then
                auto=not panels.auto
                panels.auto=auto
            end
            local nextBeat=panels:update(dt)
            if panels.cue then sound(panels.cue) end
            if down("Left") or button("dpleft") or book.prev then panels:advance(-1);sound("page")
            elseif nextBeat or confirm or book.next or right or down("Space") then
                if panels:advance(1) then finishStory() else sound("page") end
            end
        end
    elseif phase=="play" then
        if down("P") or down("Escape") or tap.pause or button("start") then pause()
        elseif b.victoryTime then
            local old=b.victoryTime
            b:step(dt,{skip=confirm or down("Space") or tap.skip})
            local now=b.victoryTime or Timing.victory
            if b.victoryTime then
                if old<Timing.breakHit and now>=Timing.breakHit then sound("rupture") end
                if old<Timing.breakBurst and now>=Timing.breakBurst then sound("explosion") end
                if old<Timing.breakEnd and now>=Timing.breakEnd then sound("switch") end
                if old<Timing.breakEnd+.48 and now>=Timing.breakEnd+.48 then
                    sound(b.slot==1 and "slash" or b.pilot.id:lower())
                end
            end
            if old<Timing.salute and now>=Timing.salute then sound("victory") end
        elseif b.entryTime then
            local old=b.entryTime
            b:step(dt,{skip=confirm or down("Space") or tap.skip})
            if b.entryTime and Timing.entrance(b).clip then
                local function cue(frame,name)
                    if old<frame/24 and b.entryTime>=frame/24 then sound(name) end
                end
                if b.slot==1 then
                    cue(23,"hit");cue(51,"slash");cue(63,"boost")
                elseif b.slot==2 then
                    cue(5,"boost");cue(26,"switch");cue(43,"toto");cue(55,"boost")
                elseif b.slot==3 then
                    cue(19,"switch");cue(29,"sera");cue(53,"boost")
                elseif b.slot==4 then
                    cue(20,"switch");cue(32,"tinie");cue(54,"boost")
                elseif b.slot==5 then
                    cue(8,"hit");cue(29,"rola");cue(50,"boost")
                elseif b.slot==6 then
                    cue(13,"echo");cue(30,"echo_heavy");cue(40,"boost")
                else
                    cue(7,"boost");cue(10,"blaze_heavy");cue(24,"blaze");cue(40,"blaze")
                end
            end
        else fight(dt,tap) end
    elseif phase=="draft" then
        b.choice=change(b.choice,dir,#b.cards)
        if pick or down("Return") or button("a") then b:choose(pick or b.choice) end
    elseif phase=="tech" then
        focus=shop.choice or change(focus,dir,#Campaign.tech)
        if back then b.phase=origin
        elseif down("R") or shop.respec or button("x") then
            Campaign.respec(profile)
            commit()
            pages:notify("已返还全部机能点")
            sound("switch")
        elseif confirm or shop.choice then
            local m=Campaign.tech[focus]
            if Campaign.learn(profile,focus) then
                commit()
                pages:notify(m.name.."    "..profile.mods[m.id].." / "..m.max)
                sound("switch")
            else
                pages:notify(m.gate>profile.cleared and "通关第 "..m.gate.." 章后开放" or
                    profile.mods[m.id]>=m.max and "已达到上限" or "机能点不足，完成战役可获得经验")
            end
        end
    elseif phase=="paused" then
        if retry then launch(b.mission,b.slot,true,b.endless)
        elseif down("Escape") or down("P") or confirm then pause()
        elseif back then hangar() end
    elseif phase=="won" then
        if upgrade and b.mission then tech()
        elseif back then hangar()
        elseif retry then launch(b.mission,b.slot,true,b.endless)
        elseif confirm then
            if not b.mission then launch(nil,b.slot,true)
            elseif b.mission.id==7 then story(8)
            else map(b.mission.id+1,report.recruit or b.slot) end
        end
    elseif phase=="lost" then
        if back then hangar()
        elseif confirm or retry then launch(b.mission,b.slot,true,b.endless) end
    end
    if phase=="tech" and b.phase~="tech" then pages.timer=0 end
    scene:suit(b.pilot)
    events()
    ambience()
    score:update(dt,b,profile.muted,b.phase=="story" and panels.cue=="tap")
    if b.phase=="hangar" then scene:hangar(time)
    elseif b.phase=="play" or b.phase=="draft" or b.phase=="paused" or b.phase=="lost" or b.phase=="won" then
        scene:play(b,dt)
        wing:update(b,dt)
    end
    ui:update(b,time,profile.muted,Campaign.record(profile,nil,b.hard))
    draft:update(b,dt)
    garage:update(b,profile,focus,time)
    pages:update(b,profile,b.phase=="map" and chapter or 0,report,dt)
    return false
end
ui.root:onAppEvent(function(event)
    if event=="WillEnterBackground" or event=="WindowFocusLost" then
        if b.phase=="play" then pause()
        elseif b.phase=="story" then panels.auto=false end
    end
end)
ui.root:onCleanup(function()
    pending=nil
    score:stop(.12)
    audio:stopStream(.12)
end)
D.threadLoop(function() return tick(D.App.deltaTime) end)
