-- Permanent upgrades remain in the workshop. Supply readouts never take focus.
local D=require("Dora")
local K=require("STKit")
local Draft=require("STDraft")
local tech=require("STCampaign").tech
local node,canvas,rect,poly,panel,shade=K.node,K.canvas,K.rect,K.poly,K.panel,K.shade
local text,set,key,meter=K.text,K.set,K.key,K.meter
local white,ink,amber,muted=K.white,K.ink,K.amber,K.muted
local V,C=D.Vec2,D.Color
local cos,sin,pi=math.cos,math.sin,math.pi
local min,max,floor=math.min,math.max,math.floor
local Garage={}
Garage.__index=Garage

local palette={
    force=0xffff9c43,guard=0xff64c4ff,surge=0xffffe69d,rush=0xff5aefe4,
}
local keys={power="force",hull="guard",drive="rush",reactor="surge",reflex="reflex",relay="relay",flare="flare"}
palette.reflex,palette.relay,palette.flare=0xffb69aff,0xff71dcff,0xffff795f
local function accent(id)
    return palette[keys[id] or id] or amber
end
local function tint(color,alpha) return color%0x1000000+alpha*0x1000000 end

-- Stencils are in a small, shared Cartesian frame, so one mark works both
-- as a row badge and as the enlarged card illustration.
local function glyph(d,id,x,y,scale,color)
    id=keys[id] or id
    local function shape(c,...)
        local p={...}
        for i=1,#p,2 do p[i],p[i+1]=x+scale*p[i],y+scale*p[i+1] end
        poly(d,c,table.unpack(p))
    end
    local function dot(a,b,r,c)
        d:drawDot(V(x+a*scale,-y-b*scale),r*scale,C(c))
    end
    local function arc(a,b,r,h,c)
        d:drawRing(V(x+a*scale,-y-b*scale),(r-h)*scale,r*scale,C(c))
    end
    if id=="guard" then
        shape(color,-36,-28,0,-42,36,-28,31,14,0,46,-31,14)
        shape(ink,-26,-21,0,-31,26,-21,22,9,0,32,-22,9)
        shape(color,2,-24,20,-17,17,7,2,24)
        shape(white,-19,-17,-3,-24,-3,-16,-19,-9)
    elseif id=="surge" then
        shape(color,-1,-43,29,-43,7,-10,-9,4,-33,4)
        shape(color,-33,4,10,-10,34,-10,-22,43,-5,4)
        shape(white,3,-37,17,-37,-21,-1)
    elseif id=="rush" then
        for i=-1,1 do
            local a=i*24
            shape(i==1 and white or color,a-21,-29,a-5,-29,a+17,0,a+1,0)
            shape(i==1 and white or color,a+1,0,a+17,0,a-5,29,a-21,29)
        end
    elseif id=="relay" then
        for i=0,2 do
            local a=i*2*pi/3-pi*.5
            local dx,dy=cos(a),sin(a)
            local tx,ty=cos(a+2*pi/3),sin(a+2*pi/3)
            shape(color,dx*31,dy*31,dx*36,dy*36,tx*36,ty*36,tx*31,ty*31)
            dot(dx*34,dy*34,12,color)
            dot(dx*34,dy*34,6,ink)
        end
        arc(0,0,11,5,white)
    elseif id=="reflex" then
        for _,s in ipairs({-1,1}) do
            shape(color,0,-42,42*s,0,29*s,0,0,-29)
            shape(color,0,42,42*s,0,29*s,0,0,29)
        end
        arc(0,0,17,4,white)
        dot(0,0,7,color)
    elseif id=="flare" then
        for i=0,7 do
            local a=i*pi/4
            local x1,y1=cos(a),sin(a)
            local r=i%2==0 and 46 or 34
            shape(color,x1*15-y1*6,y1*15+x1*6,x1*r,y1*r,x1*15+y1*6,y1*15-x1*6)
        end
        dot(0,0,10,white)
    else
        for _,s in ipairs({-1,1}) do
            shape(color,0,-42,38*s,-5,25*s,-5,0,-27)
            shape(color,0,-15,33*s,17,19*s,17,0,0)
        end
        shape(white,-9,14,9,14,9,39,-9,39)
    end
end

local function ring(d,x,y,color,r)
    local center=V(x,-y)
    d:drawDot(center,r,C(tint(color,15)))
    d:drawRing(center,r-1,r,C(tint(color,88)))
    d:drawRing(center,r-12,r-11,C(tint(color,45)))
    for i=0,47 do
        local a=i*pi/24
        local x0,y0=cos(a),sin(a)
        local outer=r+4
        local inner=r+(i%6==0 and 14 or 7)
        local w=i%6==0 and 1.6 or .65
        poly(d,tint(color,i%6==0 and 210 or 104),
            x+x0*outer-y0*w,y+y0*outer+x0*w,x+x0*outer+y0*w,y+y0*outer-x0*w,
            x+x0*inner+y0*w,y+y0*inner-x0*w,x+x0*inner-y0*w,y+y0*inner+x0*w)
    end
end

local function activity(parent,x,y,r)
    local n=canvas(parent)
    n.position=V(x,-y)
    for i=0,2 do
        local a=i*pi*2/3
        n:drawDot(V(r*cos(a),-r*sin(a)),i==0 and 3 or 2,C(white))
        for k=1,10 do
            local b=a-.052*k
            local outer,inner=r+1,r-1
            poly(n,tint(white,20*(11-k)),
                cos(b)*outer,sin(b)*outer,cos(b+.053)*outer,sin(b+.053)*outer,
                cos(b+.053)*inner,sin(b+.053)*inner,cos(b)*inner,sin(b)*inner)
        end
    end
    return n
end

local function surface(root,title,sub)
    local g=node(root)
    local d=canvas(g)
    shade(d,-1800,-1200,4900,3300,0xf30a1725,0xe0050c16,true)
    shade(d,-1800,420,4900,510,0x00122437,0xee040b12,true)
    for i=0,11 do
        panel(d,57+i*10,48,9,16,i<3 and amber or 0x383f607f,5)
    end
    text(g,sub,192,56,15,amber,0,2)
    text(g,title,55,105,40,white,0,2)
    rect(d,55,150,1170,1,0x486488a0)
    return g,d
end

function Garage:supplyLabel()
    local g=node(self.root)
    self.popup=g
    self.mark=canvas(g)
    self.label=text(g,"",93,207,19,white,0,1)
    self.desc=text(g,"",93,233,16,muted)
end
function Garage:updateSupply(b)
    if self.bonus~=b.supply then
        self.bonus=b.supply
        local d=self.mark
        local card=b.supply
        local color=Draft.colors[card.id] or amber
        d:clear()
        shade(d,20,192,430,65,0xef071421,0x00071421)
        rect(d,20,192,3,65,color)
        if self.icon then self.icon:removeFromParent() end
        self.icon=Draft.icon(self.popup,card.id,57,222,.38)
        set(self.label,card.name..(card.rank>0 and "    LV."..card.rank or ""))
        self.label.color=C(color)
        set(self.desc,card.desc:gsub("\n"," · "))
    end
    local v=min(1,(2.75-b.supplyTime)*6,b.supplyTime*3)
    self.popup.opacity=v
    self.popup.x=-34*(1-v)^2
end

function Garage:techPage()
    local g,d=surface(self.root,"机能整备","SQUAD   /   SYSTEMS")
    self.tech=g
    text(g,"全队共享",278,110,19,muted)
    self.level=text(g,"",688,85,19,white)
    self.xp=text(g,"",980,85,17,muted,1)
    self.balance=text(g,"",1222,99,24,amber,1)
    self.techArt=canvas(g)
    self.rows={}
    for i,v in ipairs(tech) do
        local y=173+(i-1)*64
        self.rows[i]={
            name=text(g,v.name,148,y+28,22,white),
            status=text(g,"",626,y+28,17,muted,1),
        }
        key(g,57,y,594,57,function() self.buttons.choice=i end)
    end
    local x=958
    self.dial=activity(g,x,303,80)
    self.systemName=text(g,"",x,442,29,white,.5,2)
    self.systemDesc=text(g,"",x,489,19,white,.5)
    self.cost=text(g,"",x,560,20,ink,.5)
    key(g,759,532,398,58,function() self.buttons.choice=self.focus end)
    rect(d,56,638,1168,1,0x556888a8)
    text(g,"W / S   选择       ENTER   升级",58,675,18,muted)
    self.refund=text(g,"",780,675,17,muted,1)
    for i,label in ipairs({"重配   R","返回   B"}) do
        local left=812+(i-1)*214
        panel(d,left,652,196,47,0xff25384a,10)
        text(g,label,left+98,675,19,white,.5)
        key(g,left,644,196,66,function()
            if i==1 then self.buttons.respec=true else self.buttons.back=true end
        end)
    end
end

function Garage:updateTech(profile,focus,t)
    if self.phase~="tech" or self.focus~=focus or self.points~=profile.points or self.xpValue~=profile.xp
        or self.cleared~=profile.cleared then
        self.points,self.xpValue,self.cleared=profile.points,profile.xp,profile.cleared
        local d=self.techArt
        d:clear()
        local level=profile.level
        set(self.level,string.format("小队等级   %02d",level))
        set(self.xp,level>=20 and "MAX" or tostring(profile.xp%100).." / 100  EXP")
        meter(d,689,111,291,8,15,level>=20 and 1 or (profile.xp%100)/100,amber)
        set(self.balance,"可用机能点    "..profile.points)
        local v=tech[focus]
        local used=0
        for i,row in ipairs(self.rows) do
            local spec=tech[i]
            local n=profile.mods[spec.id] or 0
            used=used+n
            local selected=i==focus
            local locked=spec.gate>profile.cleared
            local color=locked and 0xff7f93ab or accent(spec.id)
            local y=173+(i-1)*64
            panel(d,55,y,597,56,selected and 0xff27445b or 0xdd101f30)
            if selected then
                panel(d,55,y,17,56,color)
                rect(d,71,y,569,1,color)
            end
            glyph(d,spec.id,104,y+28,.38,color)
            row.name.color=C(locked and muted or white)
            local status=string.format("%d / %d",n,spec.max)
            if locked then
                status=string.format("通关第 %02d 章",spec.gate)
            else
                meter(d,374,y+24,158,8,spec.max,n/spec.max,color)
                if n==spec.max then status=spec.max==1 and "已启用" or "已满级" end
            end
            set(row.status,status)
            row.status.color=C(locked and muted or selected and white or color)
        end
        set(self.refund,used>0 and "重配可返还 "..used.." 点" or "")
        local color=accent(v.id)
        local locked=v.gate>profile.cleared
        local full=(profile.mods[v.id] or 0)>=v.max
        local canUpgrade=not locked and not full and profile.points>0
        panel(d,687,173,536,440,0xee0a1928,20)
        local top,base=C(tint(color,28)),C(tint(color,0))
        local a,b,c,e={V(707,-173),top},{V(1223,-173),top},{V(1212,-418),base},{V(696,-418),base}
        d:drawVertices({a,b,c,a,c,e})
        for i=1,6 do
            rect(d,738,221+32*i,78,1,0x33527390)
            rect(d,1100,221+32*i,78,1,0x33527390)
        end
        ring(d,958,303,color,80)
        glyph(d,v.id,958,303,1.12,color)
        set(self.systemName,v.name)
        self.systemName.color=C(color)
        set(self.systemDesc,v.desc)
        panel(d,759,532,398,55,canUpgrade and amber or 0xff233447,10)
        local label=locked and string.format("通关第 %02d 章后可解锁",v.gate)
            or full and (v.max==1 and "已启用" or "已满级")
            or profile.points<=0 and "升级小队获取机能点"
            or (v.max==1 and "解锁" or "升级").."    1 点    ENTER"
        set(self.cost,label)
        self.cost.color=C(canUpgrade and ink or muted)
        self.dial.visible=not locked
    end
    self.dial.angle=t*34
end

function Garage.new()
    local self=setmetatable({root=D.Node(),buttons={}},Garage)
    D.Director.ui:addChild(self.root)
    self:supplyLabel()
    self:techPage()
    self.root.visible=false
    return self
end

function Garage:update(b,profile,focus,t)
    local show=b.phase=="play" and not b.victoryTime and b.supplyTime>0 and b.ultimate==0 and b.switch<=.86
    self.root.visible=show or b.phase=="tech"
    if self.root.visible then
        local size=D.App.bufferSize
        local scale=min(size.width/1280,size.height/720)
        self.root.scaleX,self.root.scaleY=scale,scale
        self.root.position=V(-640*scale,360*scale)
        self.popup.visible=show
        self.tech.visible=b.phase=="tech"
        if show then self:updateSupply(b)
        else self:updateTech(profile,focus,t) end
    end
    self.phase,self.focus=b.phase,focus
end
return Garage
