-- A single, touch-safe matte for drop shots and special moves.
local D=require("Dora")
local T=require("STTiming")
local K=require("STKit")
local V,C=D.Vec2,D.Color
local min,max=math.min,math.max
local Film={}
Film.__index=Film
function Film.new(parent,buttons)
    local g=K.node(parent)
    local self=setmetatable({root=g},Film)
    self.bars=K.canvas(g)
    local title=K.node(g)
    self.title=title
    self.accent=K.canvas(title)
    self.top=K.text(title,"",72,506,18,K.amber,0,2)
    self.name=K.text(title,"",70,554,44,K.white,0,4)
    self.sub=K.text(title,"",73,606,20,K.white,0,2)
    self.win=K.node(g)
    self.plate=K.canvas(self.win)
    self.caption=K.text(self.win,"",73,595,23,K.white,0,3)
    self.skip=K.node(g)
    K.text(self.skip,"跳过   ENTER   »",1216,680,18,K.white,1,1)
    K.key(self.skip,0,0,1280,720,function() buttons().skip=true end)
    return self
end

-- Optical flare projected onto the same 1280x720 frame as the helmet shot.
-- The camera and HUD use the same aspect fit on narrow displays.
local visor={{848,388},{860,375},{875,354},{889,328},{900,312},{905,303},
    {908,294},{905,288},{893,285},{875,284},{853,285},{828,288},{803,292}}
local function ignition(d,q)
    if q<37 or q>=49 then return end
    local i=math.floor(q)-36
    local u=q-math.floor(q)
    local x=visor[i][1]*(1-u)+visor[i+1][1]*u
    local y=visor[i][2]*(1-u)+visor[i+1][2]*u
    local power=math.exp(-math.abs(q-41.6)*.64)
    local function glow(w,h,a,rgb)
        local c=math.floor(power*a)*0x1000000+rgb
        K.shade(d,x-w,y-h,w,2*h,rgb,c)
        K.shade(d,x,y-h,w,2*h,c,rgb)
    end
    for j=1,6 do glow(54+j*18,4+j*4,29-j*3,0x48dfff) end
    glow(420,3,92,0x5adfff)
    glow(350,1.3,216,0xc2faff)
end

local function finishFilm(self,b)
    local t=b.victoryTime
    local open=min(1,t*9)
    local fade=min(1,(T.victory-t)/.17)
    local d=self.bars
    d:clear()
    K.rect(d,-1100,-1600,3480,1600+64*open,0xff03070e)
    K.rect(d,-1100,720-64*open,3480,1600,0xff03070e)
    self.skip.visible=true
    self.skip.opacity=open*fade
    local hit=max(0,1-math.abs(t-T.breakHit)/.07)
    local burst=max(0,1-math.abs(t-T.breakBurst)/.13)
    local cut=max(0,1-math.abs(t-T.breakEnd)/.12)
    local flash=max(hit*.57,burst*.48,cut^2)
    if flash>0 then K.rect(d,-800,64,2880,592,math.floor(173*flash)*0x1000000+0xfff1cd) end
    local f=min(1,max(0,(t-T.salute+.12)/.27))
    self.win.opacity=f*fade
    if f>0 then
        self.win.x=-440*(1-f)^3
        local mark=self.plate
        mark:clear()
        local gold=K.amber
        K.shade(mark,-420,452,974,188,0xf3030b15,0x00030b15)
        K.logo(mark,"VICTORY",66,489,.87,0xd106101d)
        K.logo(mark,"VICTORY",66,484,.87,0xffffcd52)
        for j=1,3 do K.panel(mark,53-j*10,484,16,69,gold,13) end
        K.rect(mark,68,568,351*f,2,gold)
        K.set(self.caption,"作战胜利    /    "..b.pilot.name.."  ·  "..b.pilot.mech)
    end
    if fade<1 then K.rect(d,-900,-800,3100,2500,math.floor(219*(1-fade))*0x1000000+0x03070e) end
end

function Film:update(b)
    local entry=b.entryTime
    local g=self.root
    g.visible=b.phase=="play" and (entry~=nil or b.ultimate>0 or b.victoryTime~=nil)
    if not g.visible then return end
    self.win.visible=b.victoryTime~=nil
    self.title.visible=not self.win.visible
    if self.win.visible then finishFilm(self,b);return end
    local time=entry or T.ultimate-b.ultimate
    local shot=entry and T.entrance(b)
    local t=time/(entry and shot.entry or T.ultimate)
    local title=self.title
    local key=b.slot+(entry and 10+(b.mission and b.mission.id or 0)*10 or 0)
    if self.key~=key then
        self.key=key
        local p,m=b.pilot,b.mission
        local color=entry and K.amber or 0xff000000+p.color
        K.set(self.top,entry and (m and string.format("CH. %02d    /    %s",m.id,m.clock) or b.endless and "SURVIVAL    /    07" or "ARCADE    /    07") or "OVERDRIVE    /    0"..b.slot)
        K.set(self.name,entry and p.mech or p.special)
        K.set(self.sub,entry and (p.name.."    ·    "..(m and m.location or "升降港")) or p.mech.."    /    "..p.name)
        self.top.color=C(color)
        self.accent:clear()
        K.rect(self.accent,50,498,5,113,color)
        for i=1,3 do K.panel(self.accent,71+i*13,584,13,3,color,2) end
    end
    local open=min(1,time*8,(1-t)*6)
    self.skip.visible=entry~=nil
    self.skip.opacity=open
    -- During the close-up the pilot card already carries the skill name.
    local labelTime=entry and (shot.clip=="Arrival" and .98 or .39) or T.portrait
    local f=min(1,max(0,(time-labelTime)*6))
    local fade=math.min(f,math.max(0,(1-t)*4.5))
    title.opacity=fade
    title.x=-64*(1-f)^2
    local d=self.bars
    d:clear()
    local h=(entry and 63 or 52)*open
    K.rect(d,-1100,-1600,3480,1600+h,0xff03070e)
    K.rect(d,-1100,720-h,3480,1600,0xff03070e)
    if fade>0 then
        K.shade(d,0,482,500,164,math.floor(174*fade)*0x1000000+0x050b14,0x00050b14)
    end
    local flash=1-math.abs(time-(entry and shot.touchdown or T.portrait+T.strike*T.impact))/.093
    if shot and shot.clip then
        if shot.clip=="Arrival" then ignition(d,time*24) end
        local sweep=1-math.abs(time-shot.exit)/.078
        flash=max(flash,1.42*sweep)
        if shot.clip=="Finale" or shot.clip=="Debut" then flash=max(flash,.75-math.abs(time-shot.close)/.085) end
    end
    if flash>0 then
        K.rect(d,-800,h,2880,720-2*h,math.floor(89*flash)*0x1000000+0xe8faff)
    end
end
return Film
