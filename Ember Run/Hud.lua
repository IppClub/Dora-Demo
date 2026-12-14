local D = require("Dora")
local Color, Vec2 = D.Color, D.Vec2
local Hud = {}

local ink = 0xffedf3f6
local muted = 0xffa4b5c8
local amber = 0xfff4bd7c
local cyan = 0xff89dfed
local dark = 0xda0f171b

local function alpha(rgb,value)
	return (math.floor(math.max(0,math.min(1,value))*255) << 24) | (rgb & 0xffffff)
end

local function label(parent, size, tint, hero)
	local font = hero and "Art/BarlowCondensed-SemiBoldItalic.ttf" or "sarasa-mono-sc-regular"
	local node = assert(D.Label(font, size), font)
	node.anchor = Vec2(0, 0.5)
	node.color = Color(tint)
	node.outlineWidth = hero and 0.03 or 0.18
	node.outlineColor = Color(0xd9000711)
	parent:addChild(node)
	return node
end

local function quad(draw, x1, y1, x2, y2, low, high)
	local a, b = Color(low), Color(high or low)
	local bl, br, tl, tr = Vec2(x1,y1), Vec2(x2,y1), Vec2(x1,y2), Vec2(x2,y2)
	draw:drawVertices({{bl,a}, {br,a}, {tr,b}, {bl,a}, {tr,b}, {tl,b}})
end

local function rect(draw, x, y, w, h, tint)
	quad(draw, x, y, x+w, y+h, tint)
end

local function wedge(draw, x, y, w, h, tint)
	draw:drawPolygon({
		Vec2(x,y), Vec2(x+w-9,y), Vec2(x+w,y+h), Vec2(x+9,y+h)
	}, Color(tint), 0, Color(tint))
end

local function text(node, value, x, y)
	if node.text ~= value then node.text = value end
	node.position = Vec2(x,y)
end

local function centered(node, value, x, y)
	text(node, value, x, y)
	node.x = x - node.width*0.5
end

local function diamond(draw, x, y, width, height, tint)
	draw:drawPolygon({Vec2(x-width,y),Vec2(x,y-height),Vec2(x+width,y),Vec2(x,y+height)},
		Color(tint),0,Color(tint))
end

local function routePreview(draw, center, g, course)
	local bottom, height, laneWidth = 40, 77, 30
	quad(draw,center-56,bottom-3,center+56,bottom+height+5,0xb009171e,0x1011212a)
	for lane = -1, 1 do
		local x = center+laneWidth*lane
		rect(draw,x-.5,bottom,1,height,0x607590a2)
	end
	for _, block in ipairs(course.blocks) do
		local ahead = block.distance-g.distance
		if ahead > 0 and ahead <= course.range then
			local x = center+block.lane*laneWidth
			local y = bottom+height*ahead/course.range
			local tint = ahead < 65 and 0xffff9d67 or 0xcbdc946f
			rect(draw,x-8,y-2,16,4,tint)
		end
	end
	local nextCore, nextDistance
	for _, core in ipairs(course.cores) do
		local ahead = core.distance-g.distance
		if ahead > 0 and ahead <= course.range then
			if not nextCore then nextCore,nextDistance = core,math.floor(ahead) end
			diamond(draw,center+core.lane*laneWidth,bottom+height*ahead/course.range,4,4,cyan)
		end
	end
	local x = center+laneWidth*g.x/course.spacing
	draw:drawPolygon({Vec2(x-5,bottom-2),Vec2(x+5,bottom-2),Vec2(x,bottom+6)},Color(ink),0,Color(ink))
	return nextCore,nextDistance
end

function Hud.new(parent)
	local ui = D.Node()
	parent:addChild(ui)
	local backdrop = D.DrawNode()
	ui:addChild(backdrop)
	local words = D.Node()
	ui:addChild(words)
	local title = label(words, 111, ink, true)
	local subtitle = label(words, 23, amber)
	local intro = label(words, 18, ink)
	local call = label(words, 21, amber)
	local help = label(words, 16, muted)
	local left = label(words, 16, ink)
	local right = label(words, 16, ink)
	local speed = label(words, 74, ink, true)
	local units = label(words, 15, muted)
	local route = label(words, 17, ink)
	local elapsed = label(words, 15, muted)
	local remaining = label(words, 14, muted)
	local skims = label(words, 14, cyan)
	local target = label(words, 16, cyan)
	local turbo = label(words, 15, amber)
	local event = label(words, 22, cyan)
	local countdown = label(words, 106, ink, true)
	local mode = label(words, 16, muted)
	local outro = label(words, 85, ink, true)
	local metrics = label(words, 21, cyan)
	local labels = {title, subtitle, intro, call, help, left, right, speed, units,
		route, elapsed, remaining, skims, target, turbo, event, countdown, mode, outro, metrics}

	local titleW,titleH,titleMessage
	local function update(g, course)
		local size = D.App.bufferSize
		-- Title art is static. The moving hangar camera doesn't invalidate HUD geometry.
		if g.mode == "title" then
			if titleW == size.width and titleH == size.height and titleMessage==g.launchMessage then return end
			titleW,titleH,titleMessage = size.width,size.height,g.launchMessage
		else
			titleW,titleH = nil,nil
		end
		local scale = math.min(size.width/1180, size.height/665)
		if scale <= 0 then return end
		ui.scaleX, ui.scaleY = scale, scale
		local w, h = size.width/scale, size.height/scale
		ui.position = Vec2(-size.width*.5, -size.height*.5)
		local edge = 42
		for _, item in ipairs(labels) do item.visible = false end
		local function show(item, value, x, y, center)
			item.visible = true
			if center then centered(item, value, x, y) else text(item, value, x, y) end
		end
		backdrop:clear()
		if g.mode == "title" then
			local base = math.max(52, h*.10)
			rect(backdrop, edge, base+154, 57, 2, amber)
			show(subtitle, "余烬航线", edge, base+172)
			show(title, "EMBER RUN", edge-4, base+100)
			show(intro, "穿越泄洪设施，回收推进核心。", edge+2, base+37)
			wedge(backdrop, edge-9, base-18, 345, 40, dark)
			show(call, g.launchMessage or "[Enter] 起飞   [Tab] 观演", edge+9, base+2)
			show(help, "A / D 转向    Space 推进    S 空力制动", edge+2, base-38)
			return
		end

		quad(backdrop, 0, 0, w, h*.195, 0xa90a1218, 0x000a1218)
		quad(backdrop, 0, h*.87, w, h, 0x000a1218, 0xa40a1218)
		local fraction = math.min(1, g.distance / g.finish)
		show(left, ("船体 %3d%%"):format(math.ceil(g.hull)), edge, h-42)
		local warning = g.hull <= 35
		local pulse = g.calm and .7 or (.72+.28*math.sin(g.fxClock*7.2))
		local hullTint = warning and alpha(g.hull <= 18 and 0xff6841 or amber,pulse) or ink
		left.color = Color(hullTint)
		for i = 1, 10 do
			wedge(backdrop, edge-8+(i-1)*15, h-67, 23, 5, i*10-9 <= g.hull and hullTint or 0x604c647c)
		end
		show(route, g.sector, w*.5, h-39, true)
		local trackWidth = math.min(278, w*.3)
		rect(backdrop, (w-trackWidth)*.5, h-61, trackWidth, 2, 0x9053687c)
		rect(backdrop, (w-trackWidth)*.5, h-61, trackWidth*fraction, 2, amber)
		for i = 0, 3 do
			rect(backdrop, (w-trackWidth)*.5+i*trackWidth/3, h-64, 1, 8, ink)
		end
		show(remaining, ("剩余 %dm"):format(math.ceil(math.max(0,g.finish-g.distance))), w*.5, h-80, true)
		show(elapsed, ("%05.2fs"):format(g.time), w*.5, h-100, true)
		show(right, ("核心 %02d / %02d"):format(g.cores,g.coreCount), w-edge-135, h-42)
		if g.skims > 0 then
			local x = w-edge-137
			local flash = g.calm and 0 or g.skimPulse
			wedge(backdrop,x-7,h-80,104,23,alpha(0x102b39,.77))
			rect(backdrop,x-5,h-79,12,1,alpha(cyan,.50+.50*flash))
			show(skims, ("掠过 x%d"):format(g.skims),x+4,h-68)
		end
		show(speed, ("%03d"):format(math.floor(g.speed*3.6+.5)), edge, 88)
		show(units, "km/h", edge+106, 70)
		local ready = g.charge > .015
		local thrust = g.boosting and 0xffbcf6ff or (ready and cyan or muted)
		turbo.color = Color(g.braking and amber or thrust)
		show(turbo,g.braking and "空力制动" or (g.boosting and "加力推进" or (ready and "推进就绪" or "推进耗尽")),edge,40)
		for i = 0,11 do
			local x = edge+76+i*13
			local amount = math.max(0,math.min(1,g.charge*12-i))
			rect(backdrop,x,36,11,6,0xad304654)
			if amount > 0 then
				local glow = g.boosting and (.20+.20*pulse) or .07
				rect(backdrop,x-1,33,11*amount+2,12,alpha(cyan,glow))
				rect(backdrop,x,36,11*amount,6,thrust)
				if g.boosting then rect(backdrop,x,41,11*amount,1,ink) end
			end
		end
		show(help, g.demo and "自动观演   Esc 暂停" or "Space 推进   S 空力制动   Esc 暂停", w-edge-277, 38)
		if g.mode == "run" or (g.mode == "pause" and g.previousMode == "run") then
			local nextCore,ahead = routePreview(backdrop,w*.5,g,course)
			if nextCore then
				local name = nextCore.relief and "联锁核心" or "核心"
				show(target, ("%s %dm"):format(name,ahead), w*.5, 24, true)
			end
		end
		if g.eventTime > 0 and g.mode ~= "pause" then
			local opacity = math.min(1,g.eventTime/.38,(1.13-g.eventTime)/.09)
			opacity = opacity*opacity*(3-2*opacity)
			local accent = g.eventColor == "damage" and amber or cyan
			event.color = Color(accent)
			event.opacity = opacity
			event.outlineColor = Color(alpha(0x000711,opacity*.85))
			local center,y = w*.5,h*.745
			show(event,g.event,center,y,true)
			local width = event.width+58
			wedge(backdrop,center-width*.5,y-18,width,36,alpha(0x0a1a23,opacity*.88))
			rect(backdrop,center-width*.5+13,y-18,36,2,alpha(accent,opacity*.9))
			diamond(backdrop,center-width*.5+18,y,3,3,alpha(accent,opacity))
		end
		if g.mode == "launch" then
			show(countdown, tostring(math.max(1, math.ceil(g.countdown))), w*.5, h*.58, true)
		elseif g.mode == "pause" or (g.mode == "finish" and g.endAge > 1.20) or (g.mode == "wreck" and g.endAge > .62) then
			local panelX = (g.mode=="finish" or (g.mode=="wreck" and not g.calm)) and w*.288 or w*.5
			wedge(backdrop, panelX-272, h*.5-116, 544, 235, 0xe00a151d)
			rect(backdrop,panelX-235,h*.5+116,470,2,g.mode=="finish" and cyan or amber)
			local head = ({pause="PAUSED", finish="ROUTE CLEAR", wreck="SIGNAL LOST"})[g.mode]
			show(outro, head, panelX, h*.5+50, true)
			if g.mode == "finish" then
				show(metrics, ("%s  |  %05.2fs  |  核心 %d/%d  |  掠过 %d"):format(g.rank,g.time,g.cores,g.coreCount,g.skims), panelX, h*.5-22, true)
				show(mode, g.best and ("最佳 %05.2fs"):format(g.best) or "", panelX, h*.5-51, true)
			elseif g.mode == "wreck" then
				show(metrics, "船体失效 · 航行中止", panelX, h*.5-24, true)
			else
				show(metrics, "C  镜头动效 " .. (g.calm and "关闭" or "开启") ..
					"     M  音效 " .. (g.muted and "关闭" or "开启"), panelX, h*.5-26, true)
			end
			show(call, g.mode == "pause" and "[Esc]  继续     [R]  重飞" or "[Enter] 重飞   [Tab] 观演", panelX, h*.5-82, true)
		end
	end
	return update
end

return Hud
