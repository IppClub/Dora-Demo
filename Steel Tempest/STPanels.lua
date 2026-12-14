-- Unanimated thumbnail crops for the map and the debrief.
local D=require("Dora")
local K=require("STKit")
local V,R=D.Vec2,D.Rect
local min,floor=math.min,math.floor
local P={new=require("STFrames").new}
local function crop(id,w,h,zoom,u,v)
    local x=(id-1)%2*836+5
    local y=floor((id-1)%4/2)*470+5
    local cw=min(826,460*w/h)/(zoom or 1)
    local ch=cw*h/w
    return R(x+(826-cw)*(u or .5),y+(460-ch)*(v or .5),cw,ch)
end
function P.picture(parent,id,x,y,w,h,zoom,u,v)
    local source=assert(D.Texture2D(K.art("Signal"..math.ceil(id/4))))
    local s=D.Sprite(source,crop(id,w,h,zoom,u,v))
    s.size=D.Size(w,h)
    s.position=V(x+w/2,-y-h/2)
    parent:addChild(s)
    return s
end
return P
