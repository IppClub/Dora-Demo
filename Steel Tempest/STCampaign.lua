-- Persistent squad progression is separate from the perks in each sortie.
local C={}
C.missions={
    {id=1,name="多出来的一声",location="07 区  /  升降港",clock="18:07",kind="clear",waves={10,14,20},
        text="清除甲板上的警戒机，赶往东堤寻找求救的人。",hint="按住 J 连击，敌人围上来时按 K 重击。"},
    {id=2,name="雨里的爪印",location="东堤  /  救援泊位",clock="19:42",kind="defend",waves={14,18,12},boss="碎浪者",
        text="保护橙色救援舱，护送夜班工人上岸。",hint="跟着青色箭头换防，先拦住冲向救援舱的敌机。"},
    {id=3,name="把线接回去",location="北湾  /  中继群岛",clock="21:16",kind="relay",waves={14,18,22},
        text="启动三座中继站，接通海底升降梯的电台。",hint="在每座中继站的青色圈内站满 2 秒，再清除余敌。"},
    {id=4,name="被删掉的九秒",location="西环  /  高架公路",clock="23:59",kind="hunt",waves={16,21,16},boss="巡天眼",
        text="击败巡天眼，从黑匣子里查出升降梯的位置。",hint="击破金色标记机可让杂兵停机 1 秒，并补充 16 点能量。"},
    {id=5,name="逆转熔炉",location="下层  /  动力甲板",clock="02:23",kind="boss",waves={15,21,22,14},boss="熔炉巨像",
        text="击败熔炉巨像，恢复升降梯供电。",hint="巨像抬臂时拉开距离，预留冲刺避开震地。"},
    {id=6,name="她听得见",location="主轴  /  悬索栈桥",clock="04:51",kind="defend",waves={18,23,25,16},
        text="沿栈桥守住升降核心，护送升降梯到顶。",hint="每波开始先找升降核心，拦住冲向它的敌机。"},
    {id=7,name="第八个信号",location="天环  /  升降顶端",clock="05:58",kind="boss",waves={18,24,28,18},boss="守门人",
        text="击败守门人，让八号救生艇驶出港口。",hint="通过岔路迂回，守门人进入新阶段时记得留出冲刺。"},
}
C.tech={
    {id="power",name="功率增幅",desc="每级提升 7% 攻击伤害",max=5,gate=0},
    {id="hull",name="复合装甲",desc="每级提升 10% 装甲上限",max=5,gate=0},
    {id="drive",name="矢量推进",desc="每级移速 +6%，冲刺冷却缩短 7%",max=3,gate=1},
    {id="reactor",name="能量回收",desc="每级提升 12% 无双能量获取",max=3,gate=2},
    {id="reflex",name="瞬时反制",desc="完美闪避时触发反击冲击波",max=1,gate=2},
    {id="relay",name="接力降临",desc="切换机甲时震开周围敌群",max=1,gate=3},
    {id="flare",name="熔核连爆",desc="重击首次命中时引发额外爆燃",max=1,gate=4},
}
local function refresh(p)
    p.level=math.floor(p.xp/100)+1
    p.roster=math.min(7,p.cleared+1)
    p.points=p.level-1
    for _,m in ipairs(C.tech) do p.points=p.points-p.mods[m.id] end
end
function C.respec(p)
    for _,m in ipairs(C.tech) do p.mods[m.id]=0 end
    refresh(p)
end
function C.learn(p,i)
    local m=C.tech[i]
    if not m or p.points<=0 or p.mods[m.id]>=m.max or p.cleared<m.gate then return false end
    p.mods[m.id]=p.mods[m.id]+1
    refresh(p)
    return true
end
function C.new()
    local p={cleared=0,mods={},xp=0,slot=1,hard=true,muted=false,bests={},ending=false}
    C.respec(p)
    for i=1,16 do p.bests[i]=0 end
    return p
end
function C.encode(p)
    local fields={"ST1",p.cleared,p.xp,p.slot,p.hard and 1 or 0,p.muted and 1 or 0,p.ending and 1 or 0}
    for _,m in ipairs(C.tech) do fields[#fields+1]=p.mods[m.id] end
    for _,n in ipairs(p.bests) do fields[#fields+1]=n end
    return table.concat(fields,",")
end
function C.decode(raw)
    if not raw or #raw>600 or not raw:match("^ST1,[0-9,]+$") then return C.new() end
    local values={}
    for n in raw:sub(5):gmatch("%d+") do values[#values+1]=tonumber(n) end
    if #values~=29 or raw:sub(-1)=="," or raw:find(",,",1,true) then return C.new() end
    local p=C.new()
    p.cleared=math.min(7,values[1])
    p.xp=math.min(1900,values[2])
    p.slot=math.min(7,p.cleared+1,math.max(1,values[3]))
    p.hard=values[4]==1
    p.muted=values[5]==1
    p.ending=values[6]==1 and p.cleared==7
    for i,m in ipairs(C.tech) do
        p.mods[m.id]=p.cleared>=m.gate and math.min(m.max,values[i+6]) or 0
    end
    for i=1,16 do p.bests[i]=math.min(9999999,values[13+i]) end
    refresh(p)
    if p.points<0 then C.respec(p) end
    return p
end
function C.record(p,id,hard)
    return p.bests[2*(id or 0)+(hard and 2 or 1)]
end
function C.available(p,id)
    return C.missions[id]~=nil and id<=p.cleared+1
end
function C.settle(p,b)
    if b.mission and not C.available(p,b.mission.id) then return nil end
    local id=b.mission and b.mission.id or 0
    local i=2*id+(b.hard and 2 or 1)
    local result={before=p.xp,old=p.bests[i],initial=p.level}
    p.bests[i]=math.max(p.bests[i],b.score)
    if id>0 then
        local fresh=id==p.cleared+1
        local reward=math.floor(b.kills*.7)+math.min(20,math.floor(b.best*.25))+(b.hard and 35 or 12)
        if fresh then
            p.cleared=id
            reward=reward+95
            if id<7 then result.recruit=id+1 end
        end
        p.xp=math.min(1900,p.xp+reward)
    end
    refresh(p)
    result.earned=p.xp-result.before
    result.leveled=p.level-result.initial
    return result
end
-- A failed run pays for defeated enemies, never for time spent idle.
function C.consolation(p,b)
    local before=p.xp
    if b.mission and C.available(p,b.mission.id) then p.xp=math.min(1900,p.xp+math.min(35,math.floor(b.kills*.65))) end
    refresh(p)
    return p.xp-before
end
return C
