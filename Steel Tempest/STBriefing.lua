local D=require("Dora")
local K=require("STKit")
local campaign=require("STCampaign")
local pilots=require("STPilots")
local comic=require("STPanels")
local save=require("STSave")
local V,C=D.Vec2,D.Color
local rect,panel,shade,poly,canvas,key=K.rect,K.panel,K.shade,K.poly,K.canvas,K.key
local text,set,meter=K.text,K.set,K.meter
local amber,white,muted,ink=K.amber,K.white,K.muted,K.ink
local teal=0xff6ce6da
local pages={}
pages.__index=pages
local fmt=string.format
local function number(i) return fmt("%02d",i) end
local function button(self,g,x,y,width,s,id,primary)
    local d=canvas(g)
    panel(d,x,y,width,52,primary and amber or 0xff1f3347,12)
    text(g,s,x+width/2,y+26,19,primary and ink or white,.5,1)
    key(g,x,y-2,width,57,function()self.buttons[id]=true end)
end
local function fit(g)
    local size=D.App.bufferSize
    local s=math.min(size.width/1280,size.height/720)
    g.scaleX,g.scaleY=s,s
    g.position=V(-640*s,360*s)
end
function pages.new()
    local self=setmetatable({root=D.Node(),buttons={},timer=0},pages)
    D.Director.ui:addChild(self.root)
    self.font=assert(D.Texture2D(K.art("Squad")))
    self.page=K.node(self.root)
    self.tip=K.node(self.root)
    local d=canvas(self.tip)
    panel(d,307,97,666,51,0xf8091624,11)
    panel(d,308,97,16,51,amber,10)
    self.message=text(self.tip,"",640,123,20,white,.5)
    self.tip.visible=false
    return self
end
function pages:notify(s)
    self.timer=1.95
    set(self.message,s)
end
local function badge(p)
    if save.status()=="session" then return "本次会话存档" end
    return save.status()=="saved" and "进度已保存" or "新战役"
end
function pages:map(b,p,id)
    local g=self.page
    g:removeAllChildren()
    local m=campaign.missions[id]
    local ready=id<=p.cleared+1
    local d=canvas(g)
    rect(d,-1500,-900,4300,2650,0xff060e18)
    shade(d,0,0,1280,720,0xff0d1c2b,0xff050b13,true)
    for i=1,34 do
        rect(d,0,i*22,1280,1,0x0c627f9c)
    end
    K.band(g,52,38,418)
    text(g,"第八个信号",53,96,42,white,0,4)
    text(g,"进度   "..number(p.cleared).." / 07",452,100,17,teal,1,1)
    text(g,"第七机动队     LV. "..number(p.level),497,46,19,white)
    meter(d,705,42,155,8,12,p.level==20 and 1 or p.xp%100/100,teal)
    text(g,"机能点  "..p.points,890,46,17,amber)
    text(g,badge(p),1226,46,16,muted,1)
    rect(d,74,178,2,396,0xff25455e)
    for i,a in ipairs(campaign.missions) do
        local y=146+(i-1)*66
        local sel=i==id
        local color=i<=p.cleared and teal or i==p.cleared+1 and amber or 0xff64788b
        panel(d,52,y,403,57,sel and 0xff273e52 or 0xc80e1a27,12)
        if sel then
            panel(d,52,y,17,57,amber,10)
            rect(d,69,y,383,1,0xa6ffba53)
        end
        text(g,number(i),84,y+28,19,color)
        text(g,a.name,139,y+28,22,sel and white or i<=p.cleared+1 and 0xffc3d5e6 or muted)
        text(g,i<=p.cleared and "完成" or i==p.cleared+1 and "当前" or "锁定",425,y+28,16,color,1)
        key(g,49,y,413,57,function()self.buttons.row=i end)
    end
    self.photo=comic.picture(g,2*id-(id==1 and 1 or 0),492,83,735,330)
    local top=canvas(g)
    shade(top,492,226,735,190,0x00060a10,0xff060d18,true)
    rect(top,492,82,735,2,amber)
    panel(top,509,99,211,36,0xe904111e,9)
    text(g,m.clock.."    /    "..#m.waves.." 波次",529,117,16,white,0,1)
    if not ready then rect(top,492,83,735,330,0x85111d2d) end
    text(g,m.location,516,333,19,amber,0,1)
    text(g,m.text,515,379,23,white)
    local high=campaign.record(p,id,b.hard)
    text(g,m.boss and "首领  /  "..m.boss or id==3 and "任务  /  恢复中继" or id==6 and "任务  /  守护核心" or "任务  /  清理甲板",494,445,18,muted)
    text(g,b.hard and "极限  H" or "标准  H",982,445,18,teal,1)
    key(g,880,417,119,51,function()self.buttons.mode=true end)
    text(g,high>0 and fmt("BEST   %07d",high) or "BEST     —",1224,445,18,muted,1)
    rect(top,493,473,733,1,0xff365069)
    text(g,"出击机师    "..p.roster.." / 7",493,501,18,white)
    if p.roster>1 then text(g,"援护  "..pilots[b.slot%p.roster+1].name.."   /   F",700,501,17,teal) end
    text(g,"Q / E    "..b.pilot.name.."  ·  "..b.pilot.mech,1227,501,18,amber,1)
    for i=1,7 do
        local x=494+(i-1)*106
        local f=K.face(g,self.font,i,x,524,76)
        if i>p.roster then
            f.color=C(0xff425467)
            local v=canvas(g)
            rect(v,x,573,76,27,0xe307101b)
            text(g,number(i-1).." 章",x+38,586,14,muted,.5)
        elseif i==b.slot then
            local v=canvas(g)
            rect(v,x,602,76,4,amber)
            rect(v,x,518,76,4,amber)
        end
        key(g,x,518,84,91,function()self.buttons.slot=i end)
    end
    rect(top,50,625,1177,1,0xff37546c)
    text(g,"W / S  选章    1–7  选人",54,666,17,muted)
    button(self,g,313,641,151,"机库  B","back")
    button(self,g,481,641,147,"机能  U","tech")
    if p.cleared==7 then button(self,g,645,641,153,"尾声  T","ending") end
    if id<=p.cleared then button(self,g,807,641,165,"直达  R","retry") end
    button(self,g,985,641,243,ready and "剧情出击   ENTER" or "尚未解锁","enter",ready)
end
function pages:result(b,p,r)
    local g=self.page
    g:removeAllChildren()
    local m=b.mission
    local final=m and m.id==7
    local d=canvas(g)
    rect(d,-1500,-900,4300,2500,0xf0060f1b)
    local j=r.recruit or b.slot
    local art=j==1 and 2 or j*2-1
    if final then art=15 end
    comic.picture(g,art,655,0,625,720,1,.48,.5)
    local fx=canvas(g)
    shade(fx,655,0,135,720,0xff07121f,0x0007121f)
    shade(fx,655,335,625,385,0x0006101a,0xff040a12,true)
    K.band(g,62,62,509)
    text(g,m and "CHAPTER   "..number(m.id).."    /    "..m.name or "ARCADE   /   经典挑战",64,106,20,amber,0,2)
    text(g,final and "全员返航" or "任务完成",62,183,55,white,0,4)
    text(g,fmt("%07d",b.score),60,270,62,teal,0,2)
    text(g,b.score>r.old and "新纪录" or "本次得分",401,280,21,amber)
    rect(fx,62,326,516,1,0xff426079)
    text(g,fmt("击破  %d       最高连击  %d       %s",b.kills,b.best,K.timecode(b.time)),64,366,21,white)
    if m then
        text(g,"小队等级     LV. "..number(p.level),63,444,22,white)
        text(g,p.level==20 and "MAX" or "+"..r.earned.."  EXP",571,444,21,teal,1)
        self.xp=canvas(g)
        text(g,r.leveled>0 and "升级  +"..r.leveled.."     获得 "..r.leveled.." 点机能点" or "可用机能点  "..p.points,63,525,19,amber)
    else
        self.xp=nil
        text(g,"最佳纪录    "..fmt("%07d",math.max(r.old,b.score)),63,444,23,white)
        text(g,"经典挑战独立计分，战役进度保持不变。",63,495,19,muted)
    end
    local s=pilots[j]
    text(g,final and "S I G N A L   /   0 8" or r.recruit and "新队友已加入" or "出击机师",747,471,20,amber,0,2)
    text(g,final and "一盏灯也没有落下。" or s.name.."   /   "..s.mech,745,527,35,white,0,2)
    text(g,final and "七位驾驶员已全部入队，尾声已解锁。" or s.weapon.."    ·    "..s.style,747,578,18,white)
    button(self,g,57,624,173,"机库  B","back")
    if m then button(self,g,240,624,179,"机能  U","tech") end
    button(self,g,430,624,161,"重试  R","retry")
    button(self,g,922,624,304,final and "观看尾声   ENTER" or m and "下一章   ENTER" or "再次出击   ENTER","enter",true)
end
function pages:update(b,p,focus,report,dt)
    fit(self.root)
    local phase=b.phase
    self.page.visible=phase=="map" or phase=="won"
    if self.page.visible and (self.phase~=phase or self.slot~=b.slot or self.focus~=focus or self.hard~=b.hard) then
        self.slot,self.focus,self.hard,self.age=b.slot,focus,b.hard,0
        if phase=="map" then self:map(b,p,focus)
        else self:result(b,p,report) end
    end
    self.phase=phase
    if self.page.visible then
        self.age=self.age+dt
        local f=math.min(1,self.age/.26)
        self.page.opacity=.38+.62*f
        self.page.x=(1-f)^3*18
        if phase=="won" and self.xp then
            self.xp:clear()
            meter(self.xp,64,473,509,12,22,math.min(1,self.age*1.75)*(p.level==20 and 1 or p.xp%100/100),teal)
        end
    end
    self.timer=math.max(0,self.timer-dt)
    self.tip.visible=self.timer>0
    self.tip.y=b.phase=="tech" and -485 or 0
    if self.tip.visible then self.tip.opacity=math.min(1,self.timer*4) end
end
return pages
