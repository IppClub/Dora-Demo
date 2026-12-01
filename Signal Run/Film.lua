local D = require("Dora")
local Timeline=require("Timeline")
local Effects=require("Effects")
local V, Color = D.Vec2, D.Color
local sin, cos, pi, max, min, abs = math.sin, math.cos, math.pi, math.max, math.min, math.abs
local ink, paper, ember, mint = 0xff112c31, 0xffffedcb, 0xffff6540, 0xff9ec4b4
local function clamp(x) return max(0,min(1,x)) end
local function ease(x) x=clamp(x); return x*x*(3-2*x) end
local function group(parent)
	local n=D.Node(); parent:addChild(n); return n
end
local function draw(parent)
	local n=D.DrawNode(); parent:addChild(n); return n
end
local function box(n,x,y,w,h,c)
	n:drawVertices({{V(x,y),Color(c)},{V(x+w,y),Color(c)},{V(x+w,y+h),Color(c)},{V(x,y+h),Color(c)}})
end
local function polygon(n,xy,c)
	local a={}
	for i=1,#xy,2 do a[#a+1]={V(xy[i],xy[i+1]),Color(c)} end
	n:drawVertices(a)
end
local function stroke(n,x,y,x2,y2,w,c)
	n:drawSegment(V(x,y),V(x2,y2),w/2,Color(c))
end
local function label(n,msg,x,y,sz,c,anchor)
	local l=assert(D.Label("sarasa-mono-sc-regular",sz*2))
	l.text=msg; l.anchor=V(anchor or 0,.5); l.scaleX=.5; l.scaleY=.5
	l.x=x; l.y=y; l.color3=D.Color3(c%0x1000000)
	n:addChild(l); return l
end
local function art(n,file,x,y,scale,c,anchor)
	local s=assert(D.Sprite("Art/"..file..".png"))
	s.anchor=V(anchor or 0,.5); s.x=x; s.y=y; s.scaleX=scale; s.scaleY=scale
	if c then s.color3=D.Color3(c%0x1000000) end
	n:addChild(s); return s
end
-- The iris closes on the paper portal, then opens from the same point at sea.
local function dimensionGate(layer,age)
	local duration=age<0 and .65 or .67
	local progress=clamp(abs(age)/duration)
	local aperture=age<0 and ease(progress) or 1-(1-progress)^3
	local radius=1450*aperture
	local x,y=-280,-49
	for i=0,47 do
		local a,b=i*pi/24,(i+1)*pi/24
		local ax,ay,bx,by=cos(a),sin(a),cos(b),sin(b)
		polygon(layer,{x+radius*ax,y+radius*ay,x+radius*bx,y+radius*by,
			x+1600*bx,y+1600*by,x+1600*ax,y+1600*ay},ink)
		if radius>1 and radius<950 then
			local glow=radius+5
			stroke(layer,x+glow*ax,y+glow*ay,x+glow*bx,y+glow*by,6,ember)
			local rim=radius+14
			stroke(layer,x+rim*ax,y+rim*ay,x+rim*bx,y+rim*by,2,paper)
		end
	end
	if abs(age)<.10 then
		local flash=math.floor(170*(1-ease(abs(age)/.10)))
		box(layer,-640,-360,1280,720,flash*0x1000000+0xffd698)
	end
end
local function dial(n,x,y,r,c,step)
	for i=0,119,step or 1 do
		local a=i*pi/60
		local l=i%10==0 and 11 or (i%5==0 and 6 or 2.4)
		stroke(n,x+cos(a)*r,y+sin(a)*r,x+cos(a)*(r-l),y+sin(a)*(r-l),i%5==0 and 1.5 or .8,c)
	end
end

local function opening(parent)
	local page=draw(parent)
	box(page,-640,-360,1280,720,ink)
	local diagram=draw(parent)
	for i=0,75 do
		local x=-600+(i*353%1181); local y=-249+(i*601%491)
		box(diagram,x,y,1.7,1.7,0xff4a6461)
	end
	dial(diagram,280,6,246,0xff547974)
	for _,s in ipairs({-1,1}) do
		stroke(diagram,280+s*246,6,280+s*264,6,1.5,mint)
		stroke(diagram,280,6+s*246,280,6+s*260,1.5,mint)
	end
	stroke(diagram,-585,278,585,278,1,0xff52716d)
	stroke(diagram,-585,-275,585,-275,1,0xff52716d)
	box(diagram,-585,298,7,12,ember)
	label(parent,"DORA SSR   /   ENGINE FILMS",-566,304,17,paper)
	label(parent,"GROOVE MIX   /   090 BPM",585,304,16,mint,1)
	label(parent,"一部可以玩的实时短片",-582,-305,19,paper)
	label(parent,"56 SEC     /     STEREO",585,-305,16,mint,1)
	local g=group(parent); g.x=275; g.y=6
	local lens=require("Optics").new(g)
	local words=group(parent)
	local top=art(words,"Signal",-596,97,.68,paper)
	local second=art(words,"Run",-596,-61,.64,paper)
	local cn=art(words,"TitleZH",-269,-94,.44,ember)
	local tag=label(words,"开源游戏引擎   /   多萝珍奇引擎",-578,-207,20,mint)
	local line=draw(words)
	box(line,-578,-165,53,4,ember)
	return function(t)
		local land=ease(t/.65)
		local launch=ease((t-3.50)/.50)
		top.x=-596-85*(1-land)-110*launch
		second.x=-596-125*(1-ease((t-.10)/.66))-80*launch
		cn.opacity=ease((t-.32)/.4)*(1-launch)
		tag.opacity=ease((t-.28)/.55)
		words.opacity=.12+.88*ease(t/.32)
		g.x=275+80*(1-land)-82*launch
		lens(t,1.16+.40*(1-land)+.95*launch)
	end
end

local function ending(parent)
	local plate=draw(parent)
	box(plate,-640,-360,1280,720,paper)
	-- Passport-like cancellation mark for the signal delivered at sea.
	local ring=draw(parent)
	for _,r in ipairs({166,190,202}) do dial(ring,0,0,r,r==190 and 0xffad9473 or 0xffd7c29f,r==190 and 1 or 2) end
	ring.x=342; ring.y=2
	local mark=art(parent,"DoraMark",342,2,.50,nil,.5)
	local baseline=draw(parent)
	stroke(baseline,-585,279,585,279,1,0xffb9a887)
	stroke(baseline,-585,-275,585,-275,1,0xffb9a887)
	for j=0,2 do polygon(baseline,{-578+j*16,-169,-568+j*16,-169,-561+j*16,-153,-571+j*16,-153},ember) end
	box(baseline,-585,298,7,12,ember)
	label(parent,"SIGNAL RUN    /    越维",-566,304,17,ink)
	label(parent,"END OF TRANSMISSION",585,304,16,ink,1)
	label(parent,"MADE WITH",-578,147,23,0xff86533e)
	local title=art(parent,"DoraSSR",-591,43,.64,ink)
	label(parent,"用 Dora，把想象做成游戏。",-580,-76,34,ink)
	label(parent,"DORA-SSR.NET",-578,-218,23,ink)
	local result=label(parent,"多萝珍奇引擎    /    开源游戏引擎",-582,-304,18,ink)
	local right=label(parent,"2D  ×  3D     /     REALTIME",585,-304,16,ink,1)
	return function(t,state)
		local enter=ease(t/.60)
		title.x=-591-54*(1-enter)
		ring.angle=-5-t*3
		mark.scaleX=.50+.13*(1-enter); mark.scaleY=mark.scaleX
		if state and state.manual then
			result.text=string.format("中继信标  %d / 3     ·     %s",state.hits or 0,state.sent and "终端已接收" or "终端待激活")
		else result.text="多萝珍奇引擎    /    开源游戏引擎" end
		right.text=(state and state.live and t>=2) and "再飞一次   /   R 或轻触" or "2D  ×  3D     /     REALTIME"
	end
end

local function telemetry(parent)
	local bars=draw(parent)
	box(bars,-640,315,1280,45,ink)
	box(bars,-640,-360,1280,45,ink)
	box(bars,-600,331,5,14,ember)
	local chapter=label(parent,"",-582,337,18,paper)
	label(parent,"DORA SSR",595,337,18,paper,1)
	local mission=label(parent,"",-596,-337,17,paper)
	local mode=label(parent,"",596,-337,15,mint,1)
	local graph=draw(parent)
	local radio=group(parent)
	local radioPlate=draw(radio)
	label(radio,"海上中继台    /    RADIO",-557,0,15,mint)
	local message=label(radio,"",-557,-36,25,paper)
	box(radioPlate,-581,-58,386,83,0xf0193539)
	box(radioPlate,-581,-58,4,83,ember)
	return function(t,state)
		local flat=t<20
		chapter.text=flat and "2D   /   海港接力     RELAY CITY" or "3D   /   孔径海峡     APERTURE SEA"
		if flat then
			local hit=state and state.hits or (t>=16 and 3 or t>=12 and 2 or t>=8 and 1 or 0)
			mission.text=string.format("信标   %d / 3",hit)
			if state and state.manual and state.lastGate and t+Timeline.title-state.lastGate<.95 then
				mission.text=mission.text..(state.lastHit and "     /   已同步" or "     /   错过信标")
			end
		elseif t<39.5 then mission.text="航向   /   海上中继站"
		else mission.text=(state and state.manual and not state.sent and t<42.3) and "按住空格或长按   /   发射信号" or
			((t>=42 and (not state or not state.manual or state.sent)) and "终端   /   信号已接收" or "终端   /   正在接近") end
		if state and state.live then
			if state.manual then
				mode.text=state.touch and (flat and "点选上中下航道   /   长按推进" or "左右拖动转向   /   长按推进") or
					(flat and "↑ ↓  换轨    /    空格推进" or "← →  转向    /    空格推进")
			else mode.text="自动飞行   /   方向键或轻触接管" end
		else mode.text="SIGNAL RUN     /     越维" end
		local line,age,length
		if t>=4.40 and t<7.05 then
			line,age,length="信使，请接通沿岸三枚信标。",t-4.40,2.65
		elseif t>=24.0 and t<26.9 then
			line,age,length="穿过海峡。我们在彼岸等你。",t-24,2.9
		elseif t>=42.35 and t<43.85 then
			line,age,length=(state and state.manual and not state.sent) and "未收到信号。等待下一次传输。" or "信号收到了。返航见。",t-42.35,1.5
		end
		radio.visible=line~=nil
		if line then
			message.text=line
			radio.y=244
			radio.x=-22*(1-ease(age/.22))
			radio.opacity=ease(age/.15)*ease((length-age)/.22)
		end
		graph:clear()
		local k=clamp((t-4)/40)
		box(graph,-105,-338,210,2,0xff47605d)
		if k>0 then box(graph,-105,-338,210*k,2,ember) end
		for _,f in ipairs({.1,.2,.3,.4,.95}) do
			local x=-105+210*f
			box(graph,x,-340,2,6,f<=k and paper or 0xff77928a)
		end
	end
end

local laneTimes={{0,0},{1.45,0},{3.0,1},{4.55,1},{6.95,-1},{8.5,-1},{10.55,0}}
local M={duration=Timeline.duration}
function M.autoBoost(clock)
	if clock<Timeline.strait then
		local swell=.5+.5*cos((clock-Timeline.relay)*2*pi/(4*Timeline.beat))
		return .46+.16*swell
	end
	local t=clock-Timeline.strait
	return .47+.19*ease(t/6)+.16*ease((t-17)/4)+.055*sin(t*.72)
end
function M.autoLane(t)
	for i=2,#laneTimes do
		local a,b=laneTimes[i-1],laneTimes[i]
		if t<b[1] then
			local dt=b[1]-a[1]
			local u=clamp((t-a[1])/dt)
			local delta=b[2]-a[2]
			return a[2]+delta*ease(u),delta*6*u*(1-u)/dt
		end
	end
	return 0,0
end

-- Positive pitch raises the nose in the flight plane. Fast manual lane
-- changes saturate gently so the courier keeps its forward silhouette.
function M.flightPitch(laneVelocity)
	return 19*laneVelocity/math.sqrt(1.15^2+laneVelocity^2)
end

function M.new(parent)
	local arcade,intro,harbor,depth,outro=group(parent),group(parent),group(parent),group(parent),group(parent)
	local hud=group(parent)
	local harborTarget=D.RenderTarget(1920,1080)
	local harborScreen=D.Sprite(harborTarget.texture)
	harborScreen.scaleX,harborScreen.scaleY=2/3,2/3
	harbor:addChild(harborScreen)
	local harborGrade=Effects.attach(harborScreen,"print")
	local harborHolder=group(harbor)
	harborHolder.visible=false
	local canvas=group(harborHolder)
	canvas.x,canvas.y=960,540
	canvas.scaleX,canvas.scaleY=1.5,1.5
	local flat=group(canvas)
	local paperClear=D.Color(0xffefce9e)
	local cartridge=require("Retro").new(arcade)
	local title=opening(intro)
	local relay=require("Relay").new(flat)
	local sea=require("Depth").new(depth)
	local seaLens=Effects.attach(sea.screen,"sea")
	local endTitle=ending(outro)
	local readout=telemetry(hud)
	local cut=draw(parent)
	local function update(clock,state)
		clock=max(0,min(Timeline.duration,clock))
		local t=clock-Timeline.title
		arcade.visible=clock<Timeline.title
		intro.visible=t>=0 and t<4; harbor.visible=t>=4 and t<20; depth.visible=t>=20 and t<44
		outro.visible=t>=44; hud.visible=t>=4 and t<44
		if arcade.visible then cartridge.update(clock,state)
		else cartridge.stop() end
		if intro.visible then title(t)
		elseif harbor.visible then
			local u=t-4
			local lane,velocity=M.autoLane(u)
			local pitch=M.flightPitch(velocity)
			if state then lane,pitch=state.lane or lane,state.pitch or pitch end
			local boost=state and state.boost or M.autoBoost(clock)
			relay.update(u,lane,boost,state and state.lastHit,pitch)
			-- Cut on the downbeats at gates one and three. Frame both sides
			-- of each edit around the same gate, keeping the crossing readable.
			local beat=u/Timeline.beat
			local zoom,focusY
			if beat<6 then
				zoom=1+.20*(1-ease(beat/4))
				focusY=-15
			elseif beat<18 then
				zoom=1.47
				-- Give the bottom lip of the low gate room above the HUD.
				focusY=-15-155*ease((beat-6)/5)+73*ease((beat-13)/5)
			else
				local push=ease((beat-20)/3.5)
				zoom=1.00+.25*push
				focusY=-97-155*push
			end
			flat.scaleX=zoom; flat.scaleY=zoom
			flat.x=(1-zoom)*(-280)
			flat.y=(1-zoom)*focusY
			harborGrade(u)
			if D.App.platform=="macOS" or D.App.platform=="Windows" then
				D.emit("AppWebView","/ide/prepare-game-frames",true)
			end
			harborTarget:renderWithClear(canvas,paperClear)
		elseif depth.visible then
			local u=t-20
			local boost=state and state.boost or M.autoBoost(clock)
			sea.update(u,state and state.steer or sin(u*.83)*.48,boost,state and state.look or 0)
			-- Let the sunlight breathe across a two-bar phrase.
			local phrase=.5-.5*cos(u*2*pi/(8*Timeline.beat))
			seaLens(u,.37+.23*phrase+.15*boost,sea.solar)
		elseif outro.visible then endTitle(t-44,state) end
		if hud.visible then readout(t,state) end
		cut:clear()
		-- Three offset shutters follow the diagonal cut of the courier's wing.
		for _,at in ipairs({0,4,44}) do
			local u=(t-at+.35)/.68
			if u>=0 and u<=1 then
				local x=-1620+ease(u)*3390
				for i=0,2 do
					local s=x+i*96
					local w=i==0 and 245 or (i==1 and 152 or 74)
					polygon(cut,{s,-360,s+w,-360,s+w+462,360,s+462,360},({ink,ember,paper})[i+1])
				end
			end
		end
		local portalAge=clock-Timeline.strait
		if portalAge>-.65 and portalAge<.67 then dimensionGate(cut,portalAge) end
	end
	return {update=update}
end
return M
