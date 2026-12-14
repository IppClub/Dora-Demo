local D = require("Dora")
local V,C,R = D.Vec2,D.Color,D.Rect
local floor,min,max = math.floor,math.min,math.max
local amber,white,muted,ink = 0xffffaa40,0xfff3f7ff,0xffb4c4d5,0xff0a121d

-- The authoring project keeps PNG masters. Release packages can use WebP.
local function art(name)
    local path="UI/"..name
    if D.Content:exist(path..".webp") then return path..".webp" end
    -- The gallery delivers the hangar atlas first. Its format identifies the
    -- rest of the gallery art when an image has yet to arrive.
    if D.App.platform=="Web" and not D.Content:exist(path..".png") and D.Content:exist("UI/Squad.webp") then
        return path..".webp"
    end
    return path..".png"
end

-- All instruments use a 1280 x 720 design space with a top-left origin.
local function node(parent)
    local n=D.Node()
    parent:addChild(n)
    return n
end
local function canvas(parent)
    local d=D.DrawNode()
    parent:addChild(d)
    return d
end
local function rect(d,x,y,w,h,c)
    if w>0 and h>0 then d:drawRect(R(x,-y-h,w,h),C(c)) end
end
local function poly(d,c,...)
    local nums={...}
    local pts={}
    for i=1,#nums,2 do pts[#pts+1]=V(nums[i],-nums[i+1]) end
    d:drawPolygon(pts,C(c))
end
local function panel(d,x,y,w,h,c,s)
    s=s or 10
    poly(d,c,x+s,y,x+w,y,x+w-s,y+h,x,y+h)
end
local function shade(d,x,y,w,h,a,b,vertical)
    local p,q,r,s={V(x,-y),C(a)},{V(x+w,-y),C(vertical and a or b)},
        {V(x+w,-y-h),C(b)},{V(x,-y-h),C(vertical and b or a)}
    d:drawVertices({p,q,r,p,r,s})
end
local function text(parent,s,x,y,size,color,anchor,spacing)
    local l=assert(D.Label("sarasa-mono-sc-regular",size*2))
    l.anchor=V(anchor or 0,.5)
    l.scaleX,l.scaleY=.5,.5
    l.position=V(x,-y)
    l.color=C(color or white)
    l.spacing=(spacing or 0)*2
    l.text=s
    parent:addChild(l)
    return l
end
local function set(l,s)
    if l.text~=s then l.text=s end
end
local function faceRect(i)
    return R((i-1)%4*443.5+6,floor((i-1)/4)*443.5+6,431,431)
end
local function face(parent,tex,i,x,y,w)
    local s=D.Sprite(tex,faceRect(i))
    s.size=D.Size(w,w)
    s.position=V(x+w*.5,-y-w*.5)
    parent:addChild(s)
    return s
end
local function key(parent,x,y,w,h,fn,off)
    local n=node(parent)
    n.size=D.Size(w,h)
    n.position=V(x+w/2,-y-h/2)
    n.swallowTouches=true
    n:onTapBegan(fn)
    if off then n:onTapEnded(off) end
    return n
end
local function meter(d,x,y,w,h,n,f,c)
    panel(d,x-3,y-2,w+6,h+4,0xdb030b13,4)
    local dx=w/n
    for i=0,n-1 do
        local x0=x+i*dx
        panel(d,x0,y,dx-2,h,0xff273749,3)
        local a=min(1,f*n-i)
        if a>0 then panel(d,x0,y,(dx-2)*a,h,c,3*a) end
    end
end

-- Faceted, slanted lettering drawn as vectors so the logo stays sharp on Retina.
local letters={
    V={{0,0,20,0,34,55,48,0,68,0,45,79,22,79}},
    I={{0,0,19,0,19,79,0,79}},
    C={{11,0,62,0,62,16,19,16,19,63,62,63,62,79,11,79,0,68,0,11}},
    O={{11,0,53,0,64,11,64,68,53,79,11,79,0,68,0,63,45,63,45,16,0,16,0,11},{0,15,19,15,19,64,0,64}},
    R={{0,0,54,0,64,10,64,39,51,49,68,79,46,79,30,50,18,50,18,79,0,79,0,35,45,35,45,15,0,15},{0,14,18,14,18,36,0,36}},
    Y={{0,0,21,0,35,29,49,0,70,0,45,47,45,79,25,79,25,47}},

    S={{10,0,62,0,62,15,18,15,18,29,54,29,62,37,62,69,52,79,0,79,0,64,44,64,44,50,8,50,0,42,0,10}},
    T={{0,0,65,0,65,16,42,16,42,79,23,79,23,16,0,16}},
    E={{0,0,60,0,60,15,18,15,18,31,54,31,54,46,18,46,18,64,60,64,60,79,0,79}},
    L={{0,0,19,0,19,63,58,63,58,79,0,79}},
    M={{0,0,22,0,38,32,55,0,76,0,76,79,58,79,58,33,39,66,36,66,18,33,18,79,0,79}},
    P={{0,0,53,0,63,10,63,42,53,52,18,52,18,79,0,79,0,37,44,37,44,15,0,15},{0,14,18,14,18,38,0,38}},
}
local function logo(d,str,x,y,s,c)
    for ch in str:gmatch(".") do
        local w=0
        for _,coords in ipairs(letters[ch]) do
            local pts={}
            for j=1,#coords,2 do
                local u,v=coords[j],coords[j+1]
                pts[#pts+1]=V(x+(u+(79-v)*.19)*s,-y-v*s)
                w=max(w,u)
            end
            d:drawPolygon(pts,C(c))
        end
        x=x+(w+6)*s
    end
end

local function band(parent,x,y,wide)
    local d=canvas(parent)
    for i=0,2 do panel(d,x+9*i,y,11,15,amber,6) end
    rect(d,x+40,y+7,wide-40,1,0x66ffb762)
end

local function timecode(t)
    local secs=floor(t)
    return string.format("%02d:%02d",floor(secs/60),secs%60)
end

return {
    art=art, node=node, canvas=canvas, rect=rect, poly=poly, panel=panel, shade=shade,
    text=text, set=set, faceRect=faceRect, face=face, key=key, meter=meter,
    logo=logo, band=band, timecode=timecode, amber=amber, white=white, muted=muted, ink=ink,
}
