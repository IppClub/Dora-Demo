-- Story direction and gutters are independent of the cell animation rigs.
-- A tap advances the whole beat; the panels within that beat reveal in order.
local D=require("Dora")
local V,C=D.Vec2,D.Color
local K=require("STKit")
local stories=require("STStory")
local Cel=require("STCel")
local Signals=require("STSignals")
local pilots=require("STPilots")
local chapters=require("STCampaign").missions
local min,max,sin=math.min,math.max,math.sin
local text,rect,poly,set,key,shade=K.text,K.rect,K.poly,K.set,K.key,K.shade
local amber,white,muted=K.amber,K.white,K.muted
local gutter=0xff070d16
local P={}
P.__index=P

function P.assets(id)
    local paths,seen={},{}
    local function add(path)
        if not seen[path] then
            seen[path]=true
            paths[#paths+1]=path
        end
    end
    for _,line in ipairs(stories[id]) do
        for i=3,#line do Cel.collectAssets(line[i][1],add) end
    end
    return paths
end

local function smooth(x)
    x=min(1,max(0,x))
    return x*x*(3-2*x)
end

local function fit(g)
    local size=D.App.bufferSize
    local s=min(size.width/1280,size.height/720)
    g.scaleX,g.scaleY=s,s
    g.position=V(-640*s,360*s)
end
local function number(i) return string.format("%02d",i) end
function P.new()
    local self=setmetatable({root=D.Node(),buttons={}},P)
    D.Director.ui:addChild(self.root)
    self.root.visible=false
    return self
end

function P:open(id,auto)
    self.id,self.beat,self.clock,self.auto=id,1,0,auto
    self.buttons={}
    local g=self.root
    fit(g)
    g:removeAllChildren()
    g.visible=true
    local d=K.canvas(g)
    rect(d,-2000,-2000,5280,4720,gutter)
    shade(d,0,0,1280,720,0xff122331,0xff040911,true)
    local m=chapters[id]
    rect(d,46,24,5,28,amber)
    text(g,m and "第 "..number(id).." 章" or "尾 声",66,37,18,amber,0,1)
    text(g,m and m.name or "第八盏灯",161,36,24,white,0,1)
    text(g,m and m.clock.."   /   "..m.location or "06:07   /   海平线",637,37,16,muted,.5,1)
    self.autoLabel=text(g,"",1006,38,18,white,.5,1)
    K.panel(d,1100,16,133,42,0xff213446,8)
    text(g,"跳过   S",1166,37,18,white,.5)
    self.frames=K.node(g)
    self.fx=K.canvas(g)
    self.receiver=Signals.new(g)
    self.speaker=text(g,"",62,546,21,0xff081523,0,1)
    self.one=text(g,"",46,595,29,white,0,1)
    self.two=text(g,"",46,636,29,white,0,1)
    self.next=text(g,"",1233,683,18,amber,1,1)
    self.page=text(g,"",45,685,15,muted,0,2)
    text(g,"‹  回看",883,683,17,muted,0,1)
    key(g,0,70,1280,589,function()self.buttons.next=true end)
    key(g,812,659,177,61,function()self.buttons.prev=true end)
    key(g,989,659,291,61,function()self.buttons.next=true end)
    key(g,910,0,184,70,function()self.buttons.auto=true end)
    key(g,1094,0,186,70,function()self.buttons.skip=true end)
    self:refresh()
end

-- Left/right pairs at the top & bottom edges of each panel in canvas pixels.
local function panes(count,reverse)
    if count==1 then return {{0,1280,0,1280}} end
    if count==2 then
        local w=reverse and 706 or 520
        return {{0,w+52,0,w-44},{w+64,1280,w-32,1280}}
    end
    return {{0,421,0,334},{433,860,346,785},{872,1280,797,1280}}
end
local top,height=73,433
local function addPanel(root,spec,plan,index)
    local a,b,c,d=table.unpack(plan)
    local x,w=min(a,c),max(b,d)-min(a,c)
    local anchor=K.node(root)
    local mask=D.DrawNode()
    poly(mask,white,a-x,0,b-x,0,d-x,height,c-x,height)
    local clip=D.ClipNode(mask)
    anchor:addChild(clip)
    local cel=Cel.new(clip,spec[1])
    -- Fade the assembled frame from ink. Fading the group multiplies
    -- opacity into every sprite, exposing the backing art at each overlap.
    local curtain=K.canvas(clip)
    rect(curtain,0,0,w,height,gutter)
    local edge=K.canvas(anchor)
    if index>1 then
        poly(edge,0xffe2e8e6,a-x-3,0,a-x+1,0,c-x+1,height,c-x-3,height)
        local px=(c-a)*.2
        poly(edge,amber,a-x-9,0,a-x-3,0,a-x-3+px,86,a-x-9+px,86)
    end
    local zoom=max(w/790,height/min(math.abs(spec[4]),424))
    return {cel=cel,anchor=anchor,curtain=curtain,spec=spec,x=x,w=w,zoom=zoom,delay=(index-1)*Signals.stagger}
end

function P:refresh()
    local chapter=stories[self.id]
    local line=chapter[self.beat]
    self.elapsed,self.cue=0,nil
    self.duration=max(3.15+(#line-3)*Signals.stagger,utf8.len(line[2])*.164+1.12)
    self.frames:removeAllChildren()
    self.panels={}
    local layout=panes(#line-2,self.beat%2==1)
    for i=3,#line do
        self.panels[i-2]=addPanel(self.frames,line[i],layout[i-2],i-2)
    end
    local pilot=pilots[line[1]]
    self.hue=pilot and 0xff000000+pilot.color or amber
    local tag=pilot and pilot.name.."   /   "..pilot.id or line[1]
    local first,second=line[2]:match("^([^\n]*)\n?(.*)$")
    self.tagWidth=max(153,utf8.len(tag)*17+46)
    set(self.one,first)
    set(self.two,second)
    set(self.speaker,tag)
    set(self.page,number(self.beat).." / "..number(#chapter))
    set(self.next,(self.beat==#chapter and (self.id==8 and "返回战役" or "出击") or "下一页").."   ENTER  »")
    self:update(0)
end
function P:advance(delta)
    if self.beat+delta>#stories[self.id] then return true end
    self.beat=max(1,self.beat+delta)
    self:refresh()
    return false
end

local function display(panel,time,f,beat,i)
    local t=time-panel.delay
    local anchor=panel.anchor
    anchor.visible=t>=0
    if not anchor.visible then return end
    local s=panel.spec
    local u=1-(1-min(1,t/.29))^3
    anchor.position=V(panel.x+(1-u)*(i==1 and -23 or 79),-top)
    panel.curtain.opacity=.88*(1-u)
    panel.curtain.visible=u<1
    local direction=s[4]<0 and 1-f or f
    local zoom=panel.zoom*(1+.073*direction+.028*(1-u))
    local x,y=panel.w/2,height/2
    local cx,cy=x/zoom,y/zoom
    local faceX,faceY=s[2]+5+(f-.5)*10,s[3]+5+4*(1-2*f)
    local ax=max(cx+18,min(818-cx,faceX))
    local ay=max(cy+18,min(452-cy,faceY))
    local cel=panel.cel
    cel.root.scaleX,cel.root.scaleY=zoom,zoom
    cel.root.position=V(x-ax*zoom,ay*zoom-y)
    cel:update(t,f,beat,i)
end

local function weather(self,d)
    local rain=self.id==2 or self.id==3 or self.id==6
    local tm=self.clock
    for k=1,rain and 66 or 24 do
        local rate=1+sin(k*61)*.3
        local x=(k*267.31+tm*rate*(rain and -148 or 21))%1280
        local y=top+4+(k*713.34+tm*rate*(rain and 647 or -37))%(height-32)
        if rain then
            local edge=C(0x00c5ebff)
            local mid={V(x-1,-y-5),C(0x3bc5ebff)}
            d:drawVertices({mid,{V(x,-y),edge},{V(x-2.4,-y-5),edge},
                {V(x-6,-y-28),edge},{V(x+.4,-y-5),edge},{V(x,-y),edge}})
        else d:drawDot(V(x,-y),.6+rate*(1+sin(k+tm*3))*.68,C(self.id==8 and 0xaaffffff or 0xb9ffcd82)) end
    end
end
function P:update(dt)
    fit(self.root)
    local old=self.elapsed
    self.elapsed,self.clock=old+dt,self.clock+dt
    local t,n,id=self.elapsed,self.beat,self.id
    local f=min(1,t/self.duration)
    self.cue=self.receiver(id,n,t,old,f)
    for i,pane in ipairs(self.panels) do display(pane,t,f,n,i) end
    local d=self.fx
    d:clear()
    weather(self,d)
    rect(d,0,top-1,1280,1,0x656f99b2)
    rect(d,0,top+height,1280,1,0x774e7187)
    K.panel(d,44,528,self.tagWidth,37,self.hue,9)
    local count=#stories[id]
    local w=420/count
    for i=1,count do
        local x=155+(i-1)*w
        rect(d,x,683,w-6,4,0xff344759)
        local progress=i<n and 1 or i==n and (self.auto and f or 1) or 0
        rect(d,x,683,(w-6)*progress,4,i==n and amber or white)
    end
    self.one.opacity=smooth(t/.21)
    self.two.opacity=smooth((t-min(.78,.21*#self.panels))/.24)
    self.next.opacity=.87+.13*sin(self.clock*4)
    set(self.autoLabel,self.auto and "自动播放   A" or "手动翻页   A")
    return self.auto and f>=1
end
return P
