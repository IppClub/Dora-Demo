-- Camera cuts use real model joints. Pitch, focal distance and axis depend on
-- the suit. Only the visual model descends, never its collision body.
local D=require("Dora")
local T=require("STTiming")
local V=D.Vec3
local sin,cos,rad,min,max=math.sin,math.cos,math.rad,math.min,math.max
local cam={}
local function ease(t,a,b)
    t=max(0,min(1,(t-a)/(b-a)))
    return t*t*(3-2*t)
end
-- Opening azimuth, sweep, altitude, horizontal approach, closing shoulder.
local landings={
    {58,-52,3.6, 1.9,-1}, {-67,55,1.2,-2.3,1}, {34,-64,6.7,-1.2,-1},
    {-76,87,4.8,2.7,1}, {28,35,1.1,-2.1,-1}, {74,-81,8.5,2.8,-1},
    {-43,79,2.1,-1.9,1},
}
-- Radius of helmet portrait, start angle, end angle, vertical offset.
local framing={
    {1.58, 39,-14,.14},{1.90,-35,16,.15},{1.88,-24,16,.12},
    {1.58,-47,12,.16},{1.70,37,-19,.13},{1.51,-39,23,.14},{1.65,49,-13,.11}
}
local function closeUp(scene,b,t,skill)
    local m=scene.hero
    local n=framing[b.slot]
    local head=m:getBoneWorldPosition("Head")
    local f=ease(t,0,1)*.6+t*.4
    local yaw=rad(m.angleY+(n[2]+(n[3]-n[2])*f)*(skill and -1 or 1))
    local r=n[1]+(1-f)*(skill and .90 or .58)
    local y=head.y+n[4]
    local x,z=head.x,head.z
    -- The authored horizon is an arc, so turn it around for the reverse shot.
    scene.environment.sky.angleY=math.deg(yaw)
    scene.environment.sky.scale=V(1,1.8,1)
    scene.camera:lookAt(V(x+sin(yaw)*r,y-.46+.57*f,z+cos(yaw)*r),V(x,y-.10+.06*f,z))
    scene.rim.position=V(x+sin(yaw+.75)*1.6,y+.5,z+cos(yaw+.75)*1.6)
    scene.rim.intensity=7+8*sin(f*math.pi)
end

function cam.drop(scene,b,dt)
    local m,t,p=scene.hero,b.entryTime,b.player
    local route=landings[b.mission and b.mission.id or 1]
    local falling=max(0,1-t/T.touchdown)
    local high=falling*(4.2+falling*2.9)
    local recoil=sin(math.pi*ease(t,T.touchdown,T.touchdown+.33))
    local anim=falling>0 and "Boost" or "Idle"
    if scene.heroAnim~=anim then
        m:play(anim,anim=="Idle",.12)
        scene.heroAnim,scene.heroAction=anim,-1
        scene.heroSpeed=anim=="Idle" and 1 or m:getAnimationDuration(anim)/T.touchdown
    end
    m.speed=dt>0 and scene.heroSpeed or 0
    m.position=V(p.x+route[4]*falling,high-.15*recoil,p.z+falling*3.2)
    m.angles=V(13*falling+6*recoil,180+route[4]*falling*14,route[4]*falling*4)
    if dt>0 and falling>0 then
        for i,name in ipairs({"JetL","JetR"}) do
            local jet=m:getBoneWorldPosition(name)
            scene.jets[i]:addPoint(jet)
            scene.aura:emitAt(jet,7)
        end
    end
    scene.rim.position=V(m.x+1.3,m.y+2,m.z-2)
    scene.rim.intensity=13+falling*26
    scene.pilotRing.visible=false
    scene.flash.intensity=scene.flash.intensity*math.exp(-10*dt)
    scene.shake=scene.shake*math.exp(-12*dt)
    if t<T.close then
        local f=1-(1-t/T.close)^2
        local yaw=rad(route[1]+route[2]*f)
        scene.environment.sky.angleY=180-math.deg(yaw)
        scene.environment.sky.scale=V(1,1.8,1)
        local range=10.2-4.7*f
        local shake=scene.shake*sin(t*110)
        scene.camera:lookAt(V(m.x+sin(yaw)*range,route[3]*(1-f)+1.24*f+high*.68+shake,m.z-cos(yaw)*range),
            V(m.x-.31*route[5],1.59+high*.79+shake*.25,m.z))
    elseif t<T.exit then
        closeUp(scene,b,(t-T.close)/(T.exit-T.close),false)
    else
        scene.environment.sky.angleY=0
        scene.environment.sky.scale=V(1,1,1)
        local f=ease(t,T.exit,T.entry)
        local shoulder=(1-f)*3.05*route[5]
        local zoom=(b.terrain.rects and 1 or 0)+scene.rangeZoom
        scene.camera:lookAt(V(p.x+shoulder,2.08+(4.77+zoom*.82)*f,p.z+4.9+(5.8+zoom)*f),
            V(p.x+shoulder*.32,1.94-.94*f,p.z-1.72-scene.rangeZoom*.74))
    end
end

function cam.strike(scene,b,eye,look)
    local t=T.progress(b)
    if T.inPortrait(b) then
        closeUp(scene,b,(T.ultimate-b.ultimate)/T.portrait,true)
    else
        -- Cut wide before the windup, then return to the exact
        -- follow-camera transform before input is restored.
        scene.environment.sky.angleY=0
        scene.environment.sky.scale=V(1,1,1)
        local wide=1-ease(t,0,.87)
        local side=b.slot%2==1 and 1 or -1
        scene.camera:lookAt(V(eye.x+side*2.28*wide,eye.y-1.69*wide,eye.z-2.12*wide),
            V(look.x,look.y+.54*wide,look.z+.75*wide))
    end
end
return cam
