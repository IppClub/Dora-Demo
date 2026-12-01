-- GROOVE RIDER advances on cartridge frames, including when the film seeks.
local D=require("Dora")
local Effects=require("Effects")
local cart="Cartridge/GrooveRider.tic"
local width,height=240,136
local beat=2/3
local function cartridgePalette()
	local bytes=assert(D.Content:load(cart),"Missing "..cart)
	local pos=1
	while pos+3<=#bytes do
		local kind,lo,hi=bytes:byte(pos,pos+2)
		local size=lo+hi*256
		if kind==12 and size>=48 then
			local colors={}
			for i=0,15 do
				local r,g,b=bytes:byte(pos+4+i*3,pos+6+i*3)
				colors[i]=D.Color(0xff000000+r*65536+g*256+b)
			end
			return colors
		end
		pos=pos+4+size
	end
	error("Missing palette in "..cart)
end

-- Portable path for Dora Web builds compiled without the fantasy console core.
-- TIC exposes a top-left raster; RenderTarget has bottom-left coordinates.
local function portable(parent)
	local target=D.RenderTarget(width,height)
	local screen=D.Sprite(target.texture)
	local holder=D.Node()
	holder.visible=false
	parent:addChild(holder)
	local draw=D.DrawNode()
	holder:addChild(draw)
	local colors=cartridgePalette()
	local active,input,background=false,0,colors[1]
	local v=D.Vec2
	local trunc=math.modf
	local function rect(x,y,w,h,c)
		if not active then return end
		x,y,w,h=trunc(x),trunc(y),trunc(w),trunc(h)
		if w<=0 or h<=0 or x>=width or y>=height or x+w<=0 or y+h<=0 then return end
		local col=colors[c]
		local bottom,top=height-y-h,height-y
		draw:drawVertices({{v(x,bottom),col},{v(x+w,bottom),col},{v(x+w,top),col},{v(x,top),col}})
	end
	local function tri(x1,y1,x2,y2,x3,y3,c)
		if not active then return end
		local col=colors[c]
		draw:drawVertices({{v(x1,height-y1),col},{v(x2,height-y2),col},{v(x3,height-y3),col}})
	end
	local function circ(x,y,r,c)
		if not active then return end
		x,y,r=trunc(x),trunc(y),trunc(r)
		for dy=math.max(-r,-y),math.min(r,height-1-y) do
			local half=math.floor(math.sqrt(r*r-dy*dy)+.5)
			rect(x-half,y+dy,2*half+1,1,c)
		end
	end
	local function line(x1,y1,x2,y2,c)
		if not active then return end
		local steps=math.max(1,math.ceil(math.max(math.abs(x2-x1),math.abs(y2-y1))))
		for i=0,steps do
			local t=i/steps
			rect(x1+t*(x2-x1),y1+t*(y2-y1),1,1,c)
		end
	end
	local program=require("Cartridge.Groove")({
		cls=function(c) if active then draw:clear(); background=colors[c] end end,
		btn=function(b) return (b==2 and input<0) or (b==3 and input>0) end,
		rect=rect,tri=tri,circ=circ,line=line
	})
	local function advance(start,finish,dir)
		input=dir
		for i=start,finish do
			active=i==finish
			program()
		end
		target:renderWithClear(draw,background)
	end
	return screen,advance,function() holder:removeFromParent(true) end
end

local function browserCore()
	if D.App.platform~="Web" then return end
	local ok,provider=pcall(require,"WebGroove")
	if not ok then return end
	local web=provider.new()
	if not web then return end
	return web.sprite,function(_,frame,dir)
		web.update(frame,dir<0 and 4 or dir>0 and 8 or 0)
	end,web.stop or web.reset
end

local function nativeCore(parent)
	if not D.TIC80Node then return end
	local node=assert(D.TIC80Node(cart),"Unable to load "..cart)
	parent:addChild(node)
	-- Give even a detached export tree a registered, explicitly driven update.
	local clock=D.Scheduler()
	node.scheduler=clock
	node.keyboardEnabled=false
	node.touchEnabled=false
	local previous=0
	local function advance(first,last,direction)
		if direction~=previous then
			if previous~=0 then node:emit("KeyUp",previous<0 and "Left" or "Right") end
			if direction~=0 then node:emit("KeyDown",direction<0 and "Left" or "Right") end
			previous=direction
		end
		-- The internal fixed loop uses a strict >. This tiny margin is many
		-- orders smaller than one cartridge frame over the complete sequence.
		clock:update((last-first+1)*(1/60+1e-9))
	end
	return node,advance
end

local M={}
function M.new(parent)
	local screen,advance,dispose,crt
	local frame=-1
	local function stop()
		if dispose then dispose() end
		if screen and screen.parent then screen:removeFromParent(true) end
		screen,advance,dispose,crt=nil,nil,nil,nil
		frame=-1
	end
	local function open()
		screen,advance,dispose=browserCore()
		if not screen then screen,advance,dispose=nativeCore(parent) end
		if not screen then screen,advance,dispose=portable(parent) end
		if not screen.parent then parent:addChild(screen) end
		screen.filter="Point"
		screen.scaleX=1280/screen.width
		screen.scaleY=720/screen.height
		crt=Effects.attach(screen,"crt")
	end
	local function update(t,state)
		if t<0 or t>=8 then stop(); return end
		local target=math.min(479,math.floor(t*60+1e-6))
		if target<frame then stop() end
		if not screen then open() end
		if target>frame then
			local input=state and state.retroDirection
			if input==nil and state and state.live then
				local keys=D.Keyboard
				input=(keys:isKeyPressed("Right") and 1 or 0)-(keys:isKeyPressed("Left") and 1 or 0)
			end
			local direction=(input or 0)<0 and -1 or (input or 0)>0 and 1 or 0
			advance(frame+1,target,direction)
			frame=target
		end
		crt(t,.23+.33*math.exp(-6*((t/beat)%1)))
	end
	return {update=update,stop=stop}
end
return M
