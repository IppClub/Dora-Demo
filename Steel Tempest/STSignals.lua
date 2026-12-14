-- The receiver shares its clock with the character joints and the sound cues.
local D=require("Dora")
local K=require("STKit")
local C,V=D.Color,D.Vec2
local floor,sin,min,max=math.floor,math.sin,math.min,math.max
local S={knocks={.34,1.04,1.32},weld=1.03,stagger=.405}
local ice,gold,dim,red=0xff69ece8,K.amber,0xff30485d,0xffff795f
-- Only pages with information on the radio have a readout.
local feeds={
    [1]={"fleet","extra","taps",nil,"single","origin"},
    [2]={[2]="paw",[5]="taps"},
    [3]={[5]="offline",[6]="offline"},
    [4]={"linked","missing","missing","noise"},
    [5]={"missing"},
    [7]={"aboard","gate","gate","gate","gate","gate"},
    [8]={"safe",[5]="taps",[6]="answer"},
}
local labels={
    fleet="离港回报   07",extra="未知信号   08",origin="信号来源   东堤",safe="平安回报   08",
    taps="公共频道",single="公共频道",paw="托托",answer="托托",noise="过滤记录   00:09",
    offline="中继站   0 / 3",linked="中继站   3 / 3",missing="被困人数   23",aboard="登艇人数   23 / 23",
    gate="出港闸门   关闭中",
}
function S.new(parent)
    local group=K.node(parent)
    local label=K.text(group,"",1234,548,17,K.muted,1,1)
    local ink=K.canvas(group)
    return function(id,n,t,prev,f)
        local mode=feeds[id] and feeds[id][n]
        group.visible=mode~=nil
        if not mode then
            if id==3 and n==3 and prev<S.weld and t>=S.weld then return "switch" end
            return
        end
        group.opacity=min(1,t*6)
        ink:clear()
        K.set(label,labels[mode])
        if mode=="fleet" or mode=="extra" or mode=="origin" or mode=="safe" then
            -- Seven confirmed reports and one differently coloured distress call.
            for i=1,8 do
                local x=952+i*34
                local special=i==8
                local lit=(not special and (mode~="fleet" or t>i*.12))
                    or (special and mode~="fleet" and t>.55)
                local h=lit and (special and mode~="safe" and 13+8*sin(6*t) or 10) or 2
                local tint=lit and (special and mode~="safe" and gold or ice) or dim
                K.panel(ink,x-12,606-h,24,h,tint,3)
                if lit then ink:drawDot(V(x+1,h-599),2.6,C(tint)) end
            end
        elseif mode=="missing" or mode=="aboard" then
            for i=1,23 do
                local x,y=991+(i-1)%12*21,577+floor((i-1)/12)*28
                local hue=t<i*.061 and dim or mode=="aboard" and ice or gold
                ink:drawDot(V(x,-y),3,C(hue))
                ink:drawRoundedRect(D.Rect(x-5,-y-14,10,9),3,C(hue))
            end
        elseif mode=="offline" or mode=="linked" then
            K.rect(ink,1001,594,200,2,dim)
            for i=1,3 do
                local x=908+96*i
                local on=mode=="linked" and t>.24*i
                local hue=on and ice or red
                ink:drawDot(V(x,-595),13,C(0xff07101a))
                ink:drawRing(V(x,-595),10,12,C(hue))
                if on then ink:drawDot(V(x,-595),5,C(ice))
                else K.rect(ink,x-5,594,10,2,red) end
            end
        elseif mode=="gate" then
            local depth=math.min(121,22+26*(n-2+f))
            K.rect(ink,978,574,252,2,dim)
            K.rect(ink,978,615,252,2,dim)
            for i=0,1 do
                local x=i==0 and 978 or 1230-depth
                K.rect(ink,x,578,depth,35,0xff4c2b31)
                K.rect(ink,x+(1-i)*(depth-4),578,4,35,red)
                for k=1,floor((depth-7)/13) do
                    K.panel(ink,x+13*k-7,584,10,22,0xffa34d42,6)
                end
            end
        else
            local offset=mode=="paw" and S.stagger or 0
            local reply=mode=="answer" or mode=="paw"
            local cue
            for i=1,mode=="single" and 1 or #S.knocks do
                local at=S.knocks[i]+offset
                if prev<at and t>=at and mode~="noise" and mode~="answer" then cue="tap" end
            end
            for i=0,62 do
                local x=977+4*i
                local u=t-offset-i*.034
                local a=0
                for j=1,mode=="single" and 1 or #S.knocks do
                    a=max(a,1-8*math.abs(u-S.knocks[j]))
                end
                if mode=="noise" then a=.5+.45*sin(i*17+t*7) end
                local h=1+a*(7+16*sin(i*2.77)^2)
                K.rect(ink,x,596-h,2,2*h,a>0 and (reply and gold or ice) or dim)
            end
            return cue
        end
    end
end
return S
