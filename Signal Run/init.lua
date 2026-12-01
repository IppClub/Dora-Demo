local D=require("Dora")
local Film=require("Film")
local Timeline=require("Timeline")
local Pilot=require("Pilot")
-- A CLI launch can leave the native editor covering the game window.
if D.App.platform=="macOS" or D.App.platform=="Windows" then
	D.emit("AppWebView","/ide/hide",false)
end
local root=D.Node()
D.Director.entry:addChild(root)
local film=Film.new(root)
local matte=D.DrawNode()
root:addChild(matte)
D.Director.clearColor=D.Color(0xff112c31)
local input=D.Node()
input.size=D.Size(1280,720)
root:addChild(input)
local keys=D.Keyboard
local p
local touchTurn,held=0,false
local function replay()
	p=Pilot.new()
	held=false; touchTurn=0
	D.Audio:playStream("Audio/SignalRun.ogg",false,0)
	film.update(0,p)
end
local function pointer(t)
	if not t.first then return end
	local loc=t.location
	if p.time<Timeline.title then
		touchTurn=loc.x<590 and -1 or loc.x>690 and 1 or 0
	elseif p.time<Timeline.strait then
		p.setLane(loc.y>=480 and 1 or loc.y<=240 and -1 or 0)
	else
		p.take()
		touchTurn=math.max(-1,math.min(1,(loc.x-640)/390))
	end
end
input:onTapBegan(function(t)
	if not t.first then return end
	if p.time>=Timeline.ending+2 then replay(); return end
	p.touch=true; held=true; pointer(t)
end)
input:onTapMoved(function(t) if held then pointer(t) end end)
input:onTapEnded(function(t)
	if t.first then held=false; touchTurn=0 end
end)
local lastWidth,lastHeight
local function fit()
	local size=D.View.size
	if size.width==lastWidth and size.height==lastHeight then return end
	lastWidth,lastHeight=size.width,size.height
	local scale=math.min(size.width/1280,size.height/720)
	root.scaleX=scale; root.scaleY=scale
	-- The artwork extends past its trim edge for camera motion. Cover the
	-- bleed in windows with another aspect ratio.
	local w,h=size.width/scale/2+3,size.height/scale/2+3
	local color=D.Color(0xff112c31)
	matte:clear()
	local function rect(x,y,a,b)
		if b<=y or a<=x then return end
		matte:drawVertices({{D.Vec2(x,y),color},{D.Vec2(a,y),color},{D.Vec2(a,b),color},{D.Vec2(x,b),color}})
	end
	rect(-w,-h,-640,h); rect(640,-h,w,h); rect(-640,360,640,h); rect(-640,-h,640,-360)
end
fit()
replay()
root:onCleanup(function() D.Audio:stopStream(0) end)
root:schedule(function(dt)
	fit()
	if keys:isKeyDown("R") then replay(); return false end
	if p.time>=Timeline.duration then return false end
	if p.time>=Timeline.title then
		if keys:isKeyDown("Up") or keys:isKeyDown("W") then p.switch(1) end
		if keys:isKeyDown("Down") or keys:isKeyDown("S") then p.switch(-1) end
	end
	local left=keys:isKeyPressed("Left") or keys:isKeyPressed("A")
	local right=keys:isKeyPressed("Right") or keys:isKeyPressed("D")
	local throttle=keys:isKeyPressed("Space") or held
	local turn=left and -1 or right and 1 or touchTurn
	p.retroDirection=turn
	if p.time>=Timeline.title and (left or right or throttle) then p.take() end
	p.advance(dt,turn,throttle)
	film.update(p.time,p)
	return false
end)
return root
