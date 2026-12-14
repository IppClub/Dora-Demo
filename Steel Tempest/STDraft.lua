-- The battle clock stops while choosing. Card motion follows UI time only.
local D=require("Dora")
local K=require("STKit")
local V,C=D.Vec2,D.Color
local node,canvas,rect,poly,panel,shade=K.node,K.canvas,K.rect,K.poly,K.panel,K.shade
local text,set,key=K.text,K.set,K.key
local white,ink,amber,muted=K.white,K.ink,K.amber,K.muted
local cos,sin,pi=math.cos,math.sin,math.pi
local Draft={}
Draft.__index=Draft
local colors={
    arc=0xff70e1ff,phantom=0xffbda0ff,blast=0xffff8656,drone=0xff68efd3,
    reflex=0xff9bbcff,siphon=0xffff779a,twin=0xffffc758,
    repair=0xff76efaa,charge=0xffffda8f,fury=0xffff704e,
}
Draft.colors=colors
local function tint(c,a) return c%0x1000000+a*0x1000000 end

-- Each emblem is drawn relative to the centre of its instrument.
local function emblem(d,id,c,dial)
    local function ring(x,y,r,w,color) d:drawRing(V(x,-y),r-w,r,C(color)) end
    local function dot(x,y,r,color) d:drawDot(V(x,-y),r,C(color)) end
    local function spoke(a,r,length,w,color)
        local dx,dy=cos(a),sin(a)
        d:drawSegment(V(r*dx,-r*dy),V((r+length)*dx,-(r+length)*dy),w,C(color))
    end
    if dial then
        dot(0,0,84,tint(c,13))
        dot(0,0,67,tint(c,12))
        ring(0,0,84,1,tint(c,80))
        ring(0,0,67,1,tint(c,56))
        for i=0,39 do
            local major=i%5==0
            spoke(i*pi/20,major and 71 or 76,major and 8 or 3,major and 1.5 or .8,tint(c,major and 210 or 82))
        end
    end
    if id=="arc" then
        poly(d,c,1,-48,37,-48,4,-9,-14,7,-42,7)
        poly(d,c,-42,7,4,-9,42,-9,-26,52,-8,7)
        poly(d,white,6,-41,21,-41,-27,0)
        poly(d,white,3,-3,24,-3,-12,28)
    elseif id=="phantom" then
        for i=0,2 do
            local x=i*30-49
            local color=i==2 and white or tint(c,100+i*120)
            for _,s in ipairs({-1,1}) do
                poly(d,color,x,37*s,x+18,37*s,x+40,0,x+22,0)
            end
        end
    elseif id=="blast" then
        for i=0,7 do
            local a=i*pi/4
            local x,y=cos(a),sin(a)
            local r=i%2==0 and 54 or 38
            poly(d,c,x*17-y*6,y*17+x*6,x*r,y*r,x*17+y*6,y*17-x*6)
        end
        ring(0,0,13,6,white)
        ring(0,0,31,2,tint(c,150))
    elseif id=="drone" then
        for _,s in ipairs({-1,1}) do
            poly(d,c,23*s,-13,55*s,-32,38*s,5,23*s,12)
            poly(d,white,23*s,18,35*s,12,16*s,39)
        end
        poly(d,c,0,-36,19,-11,19,11,0,30,-19,11,-19,-11)
        dot(0,-2,13,ink)
        dot(0,-2,7,white)
    elseif id=="reflex" then
        ring(0,1,39,6,c)
        rect(d,-10,-49,20,6,white)
        for i=0,11 do spoke(i*pi/6,26,3,1.6,c) end
        dot(0,1,5,white)
        d:drawSegment(V(0,-1),V(0,19),2.6,C(white))
        d:drawSegment(V(0,-1),V(16,-11),2.6,C(white))
    elseif id=="siphon" then
        poly(d,c,0,-49,31,-2,34,11,27,31,10,42,-10,42,-27,31,-34,11,-31,-2)
        dot(0,10,23,ink)
        poly(d,white,-2,-8,12,-8,3,5,-14,12)
        poly(d,white,-14,12,3,5,14,5,-9,28,-2,12)
    elseif id=="twin" then
        for _,s in ipairs({-1,1}) do
            local color=s==1 and white or c
            poly(d,color,5*s,7,5*s,-36,24*s,-11,24*s,30)
            poly(d,color,29*s,14,29*s,-12,50*s,13,50*s,39)
        end
    elseif id=="repair" then
        rect(d,-37,-10,74,20,c)
        rect(d,-10,-37,20,74,c)
        ring(0,0,46,3,white)
    elseif id=="charge" then
        rect(d,-10,-47,20,8,white)
        rect(d,-27,-36,54,81,c)
        rect(d,-22,-31,44,71,ink)
        for i=0,3 do rect(d,-17,23-i*16,34,12,i==3 and white or c) end
    elseif id=="fury" then
        poly(d,c,-34,10,-23,-25,-7,-5,6,-47,34,1,29,29,0,48,-23,36)
        poly(d,white,-15,22,4,-7,15,24,0,42)
    end
end

-- A compact version of the same symbol appears on the in-battle readout.
function Draft.icon(parent,id,x,y,scale)
    local d=canvas(parent)
    d.position=V(x,-y)
    d.scaleX,d.scaleY=scale,scale
    emblem(d,id,colors[id] or amber,false)
    return d
end

local function newCard(parent,index)
    local g=node(parent)
    g.x=240+400*(index-1)
    local view={root=g,frame=canvas(g),symbol=canvas(g)}
    view.symbol.y=-147
    view.rank=text(g,"",154,33,17,white,1,1)
    view.title=text(g,"",0,276,31,white,.5,3)
    view.trigger=text(g,"",0,331,21,muted,.5)
    view.effect=text(g,"",0,367,22,white,.5)
    return view
end

local function drawCard(view,card,active)
    local c=colors[card.id] or amber
    local d=view.frame
    d:clear()
    local function plate(m,color)
        local x,y,h=182-m,m,406-m
        poly(d,color,-x,y+20,-x+20,y,x,y,x,h-20,x-20,h,-x,h)
    end
    plate(0,active and amber or 0xff395064)
    plate(active and 3 or 1.5,active and 0xff142537 or 0xff0a1826)
    shade(d,-178,44,356,202,tint(c,active and 39 or 21),tint(c,0),true)
    for i=0,2 do
        panel(d,-155+i*11,26,10,14,active and amber or 0xff48627a,5)
    end
    for _,s in ipairs({-1,1}) do
        rect(d,92*s-(s<0 and 66 or 0),147,66,1,tint(c,100))
        rect(d,116*s-(s<0 and 42 or 0),141,42,1,tint(c,60))
        rect(d,116*s-(s<0 and 42 or 0),153,42,1,tint(c,60))
    end
    rect(d,-150,305,300,1,tint(c,65))
    if active then
        rect(d,-118,0,236,6,amber)
        poly(d,amber,-15,406,15,406,0,417)
        shade(d,-156,372,312,30,0x00ffa842,0x18ffa842,true)
    end
    if view.card~=card then
        view.card=card
        view.symbol:clear()
        emblem(view.symbol,card.id,c,true)
        local a,b=card.desc:match("^(.-)\n(.*)$")
        set(view.trigger,a or "")
        set(view.effect,b or card.desc)
        set(view.title,card.name)
        view.title.color=C(c)
        local rank=card.rank or 1
        set(view.rank,rank==0 and "单次补给" or rank==1 and "新强化  LV.1" or "进阶  LV."..(rank-1).." → "..rank)
        view.rank.color=C(rank>1 and amber or muted)
    end
end

function Draft.new(parent)
    local g=node(parent)
    local self=setmetatable({root=g,buttons={},views={}},Draft)
    g.visible=false
    local d=canvas(g)
    rect(d,-1800,-1600,4900,4100,0xbb040d17)
    shade(d,0,0,1280,186,0xe005101c,0x0005101c,true)
    shade(d,0,560,1280,160,0x0005101c,0xe005101c,true)
    K.band(g,58,45,399)
    self.heading=text(g,"",56,107,42,white,0,3)
    self.hint=text(g,"",277,115,20,muted)
    self.wave=text(g,"",1222,78,21,white,1,1)
    self.repair=text(g,"",932,115,19,0xff72eaba,1)
    self.progress=canvas(g)
    rect(d,58,616,1164,1,0x704b708a)
    text(g,"←  →   选择",58,662,20,white)
    panel(d,232,640,103,44,amber,8)
    text(g,"ENTER",283,662,19,ink,.5,1)
    text(g,"确认",350,662,20,white)
    text(g,"手柄    方向键选择    A 键确认",651,662,19,muted,.5)
    text(g,"点击卡片直接确认",1222,662,19,muted,1)
    -- Consume background taps before they reach the paused combat controls.
    key(g,-1800,-1600,4900,4100,function() end)
    for i=1,3 do
        local v=newCard(g,i)
        self.views[i]=v
        key(v.root,-182,0,364,406,function()
            if g.visible then self.buttons.choice=i end
        end)
    end
    return self
end

function Draft:update(b,dt)
    self.root.visible=b.phase=="draft"
    if not self.root.visible then
        self.cards=nil
        return
    end
    if self.cards~=b.cards then
        self.cards,self.choice,self.age=b.cards,nil,0
        local supply=b.cards[1].rank==0 and b.cards[2].rank==0 and b.cards[3].rank==0
        set(self.heading,supply and "选择补给" or "选择强化")
        set(self.hint,supply and "强化已满，选择一项补给迎接下一波" or "三选一，换机后保留，仅本局生效")
        set(self.repair,b.repair or "")
        self.progress:clear()
        if b.endless then
            set(self.wave,string.format("无尽生存   /   第 %02d 波完成",b.wave))
            rect(self.progress,959,107,263,2,amber)
        else
            set(self.wave,string.format("第 %02d 波完成   /   共 %02d 波",b.wave,#b.waves))
            K.meter(self.progress,980,107,242,9,#b.waves,b.wave/#b.waves,amber)
        end
    end
    self.age=self.age+dt
    for i,v in ipairs(self.views) do
        local active=i==b.choice
        if not self.choice or active~=(i==self.choice) then drawCard(v,b.cards[i],active) end
        local enter=math.min(1,math.max(0,(self.age-.04*(i-1))/.23))
        v.root.opacity=.3+.7*enter
        v.root.y=(active and -163 or -176)-25*(1-enter)^3
        local pulse=active and 1+.026*sin(self.age*3.8) or 1
        v.symbol.scaleX,v.symbol.scaleY=pulse,pulse
    end
    self.choice=b.choice
end
return Draft
