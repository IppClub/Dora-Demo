-- Warm up the common meshes off the entry frame. Only the active map,
-- chapter artwork and newly selected chassis are loaded on demand.
local D=require("Dora")
local K=require("STKit")
local splash=D.Node()
D.Director.ui:addChild(splash)
local view=D.App.bufferSize
local scale=math.min(view.width/1280,view.height/720)
splash.scaleX,splash.scaleY=scale,scale
splash.position=D.Vec2(-640*scale,360*scale)
local bg=K.canvas(splash)
K.rect(bg,-1400,-920,4300,2650,0xff07111c)
K.shade(bg,0,0,1280,720,0xff15293c,0xff07111c,true)
K.logo(bg,"STEEL",398,195,1.13,K.white)
K.logo(bg,"TEMPEST",388,293,1.02,K.amber)
K.text(splash,"第 八 个 信 号",402,413,23,K.white,0,2)
local status=K.text(splash,"机库准备中",877,415,17,K.muted,1)
local meter=K.canvas(splash)
local function progress(x)
    meter:clear()
    K.meter(meter,402,470,475,8,25,x,K.amber)
    K.set(status,string.format("机库准备中    %02d%%",math.floor(x*100)))
end
progress(0)
D.thread(function()
    D.sleep()
    local assets={"Models/Strider.glb","Models/Deck.glb","Models/Dusk.glb",K.art("Squad"),
        "Models/Pulse.glb","Models/Arc.glb","Models/Claw.glb","Models/Lighting.png"}
    if D.App.platform=="Web" then
        D.Cache:loadAsync(assets,progress)
    else
        -- Native simulator builds may not deliver every callback for a
        -- mixed-model batch. Publish one completed import per rendered frame.
        for i,file in ipairs(assets) do
            D.Cache:load(file)
            progress(i/#assets)
            D.sleep()
        end
    end
    D.sleep()
    require("STGame")
    splash:removeFromParent()
end)
