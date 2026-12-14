-- Unanimated thumbnail crops for the map and the debrief.
local D=require("Dora")
local K=require("STKit")
local WebAssets=require("STWebAssets")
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
    local path=K.art("Signal"..math.ceil(id/4))
    local function draw(root)
        local source=assert(D.Texture2D(path))
        local s=D.Sprite(source,crop(id,w,h,zoom,u,v))
        s.size=D.Size(w,h)
        s.position=V(x+w/2,-y-h/2)
        root:addChild(s)
        return s
    end
    if D.App.platform~="Web" or D.Content:exist(path) then return draw(parent) end
    -- Keep the map interactive while its preview image arrives. The slot
    -- preserves the layer order and is discarded if the player changes rows.
    local slot=K.node(parent)
    local caption=K.text(slot,"图像载入中",x+w/2,y+h/2,20,K.muted,.5)
    local active=true
    slot:onCleanup(function() active=false end)
    WebAssets.load({path},nil,function(ok)
        if not active then return end
        if ok then
            caption:removeFromParent()
            draw(slot)
        else K.set(caption,"图像载入失败") end
    end)
    return slot
end
return P
