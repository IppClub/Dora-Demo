-- [ts]: init.ts
local ____lualib = require("lualib_bundle") -- 1
local __TS__New = ____lualib.__TS__New -- 1
local Error = ____lualib.Error -- 1
local RangeError = ____lualib.RangeError -- 1
local ReferenceError = ____lualib.ReferenceError -- 1
local SyntaxError = ____lualib.SyntaxError -- 1
local TypeError = ____lualib.TypeError -- 1
local URIError = ____lualib.URIError -- 1
local Set = ____lualib.Set -- 1
local __TS__ArraySetLength = ____lualib.__TS__ArraySetLength -- 1
local __TS__ArraySplice = ____lualib.__TS__ArraySplice -- 1
local ____exports = {} -- 1
local ____Dora = require("Dora") -- 1
local Audio = ____Dora.Audio -- 1
local Color = ____Dora.Color -- 1
local Content = ____Dora.Content -- 1
local Director = ____Dora.Director -- 1
local DrawNode = ____Dora.DrawNode -- 1
local Label = ____Dora.Label -- 1
local Node = ____Dora.Node -- 1
local Path = ____Dora.Path -- 1
local Size = ____Dora.Size -- 1
local tolua = ____Dora.tolua -- 1
local Vec2 = ____Dora.Vec2 -- 1
local View = ____Dora.View -- 1
local ____FlightModel = require("FlightModel") -- 2
local FlightModel = ____FlightModel.FlightModel -- 2
local Art = require("FlightArt") -- 3
local FLIGHT_HEIGHT = 640 -- 5
local model = __TS__New(FlightModel, 360) -- 6
local root = Node() -- 7
root.anchor = Vec2(0, 0) -- 8
root:addTo(Director.entry) -- 9
local scenery = DrawNode() -- 11
scenery:addTo(root) -- 12
local deck = Node() -- 13
deck:addTo(root) -- 14
local card = DrawNode() -- 15
card:addTo(root) -- 16
local cardLabels = Node() -- 17
cardLabels:addTo(root) -- 18
local bestFile = Path(Content.writablePath, "cloud-cruise-best.txt") -- 20
local best = 0 -- 21
pcall(function() -- 22
	if Content:exist(bestFile) then -- 22
		best = tonumber(Content:load(bestFile)) or 0 -- 23
	end -- 23
end) -- 22
local function saveBest() -- 26
	if model.score <= best then -- 26
		return -- 27
	end -- 27
	best = model.score -- 28
	pcall(function() return Content:save( -- 29
		bestFile, -- 29
		tostring(best) -- 29
	) end) -- 29
end -- 26
local function label(parent, value, size, tint) -- 32
	if tint == nil then -- 32
		tint = Art.ink -- 32
	end -- 32
	local result = Label("sarasa-mono-sc-regular", size, true) -- 33
	if not result then -- 33
		error( -- 34
			__TS__New(Error, "Missing Dora font"), -- 34
			0 -- 34
		) -- 34
	end -- 34
	result.text = value -- 35
	result.color = Color(tint) -- 36
	result:addTo(parent) -- 37
	return result -- 38
end -- 32
local title = label(deck, "云际巡航", 25) -- 41
local score = label(deck, "穿越  00", 15) -- 42
local record = label(deck, "最佳  00", 13, Art.muted) -- 43
local pauseIcon = label(deck, "Ⅱ", 18) -- 44
local soundIcon = label(deck, "♪", 22) -- 45
local heading = label(cardLabels, "云际巡航", 28) -- 46
local subtitle = label(cardLabels, "拖动升降，松手平飞", 14, Art.muted) -- 47
local detail = label(cardLabels, "穿越移动航道，挑战渐进难度", 12, Art.muted) -- 48
local actionLabel = label(cardLabels, "开 始 飞 行", 16, 4294966512) -- 49
local restartLabel = label(cardLabels, "", 12, Art.muted) -- 50
local width = 360 -- 52
local lastViewWidth = 0 -- 53
local lastViewHeight = 0 -- 54
local function layout() -- 56
	local view = View.size -- 58
	local scale = view.height / FLIGHT_HEIGHT -- 59
	width = math.max(320, view.width / scale) -- 60
	local camera = tolua.cast(Director.currentCamera, "Camera2D") -- 61
	if camera then -- 61
		camera.zoom = scale -- 62
	end -- 62
	root.position = Vec2(-width / 2, -FLIGHT_HEIGHT / 2) -- 63
	root.size = Size(width, FLIGHT_HEIGHT) -- 64
	model:resize(width) -- 65
	title.position = Vec2(91, 604) -- 67
	score.position = Vec2(88, 570) -- 68
	record.position = Vec2(width - 87, 570) -- 69
	pauseIcon.position = Vec2(width - 34, 604) -- 70
	soundIcon.position = Vec2(width - 76, 604) -- 71
	heading.position = Vec2(width / 2, 382) -- 72
	subtitle.position = Vec2(width / 2, 343) -- 73
	detail.position = Vec2(width / 2, 315) -- 74
	actionLabel.position = Vec2(width / 2, 250) -- 75
	restartLabel.position = Vec2(width / 2, 205) -- 76
	lastViewWidth = view.width -- 77
	lastViewHeight = view.height -- 78
end -- 56
layout() -- 80
local trail = {} -- 84
local sparks = {} -- 85
local keys = __TS__New(Set) -- 86
local clock = 0 -- 87
local muted = false -- 88
local dragging = false -- 89
local dragStartY = 0 -- 90
local dragStartTarget = 320 -- 91
local function beep(sound) -- 93
	if not muted then -- 93
		pcall(function() return Audio:play(("Audio/" .. sound) .. ".wav") end) -- 94
	end -- 94
end -- 93
local function resetInput() -- 97
	dragging = false -- 98
	keys:clear() -- 99
end -- 97
local function startFlight() -- 102
	saveBest() -- 103
	model:start() -- 104
	__TS__ArraySetLength(trail, 0) -- 104
	__TS__ArraySetLength(sparks, 0) -- 104
	resetInput() -- 107
	beep("start") -- 108
end -- 102
local function activateCard() -- 111
	if model.state == "menu" or model.state == "over" then -- 111
		startFlight() -- 112
	elseif model.state == "paused" then -- 112
		model:pause() -- 113
	end -- 113
end -- 111
root:onTapBegan(function(touch) -- 116
	if not touch.first then -- 116
		return -- 117
	end -- 117
	local ____touch_location_0 = touch.location -- 118
	local x = ____touch_location_0.x -- 118
	local y = ____touch_location_0.y -- 118
	if y > 581 then -- 118
		if x > width - 54 then -- 118
			model:pause() -- 121
			resetInput() -- 122
		elseif x > width - 97 then -- 122
			muted = not muted -- 124
		end -- 124
		return -- 126
	end -- 126
	if model.state ~= "playing" then -- 126
		if x > width / 2 - 110 and x < width / 2 + 110 and y > 225 and y < 275 then -- 126
			activateCard() -- 129
		elseif model.state == "paused" and y > 185 and y < 221 then -- 129
			startFlight() -- 130
		end -- 130
		return -- 131
	end -- 131
	dragging = true -- 133
	dragStartY = y -- 134
	dragStartTarget = model.target -- 135
end) -- 116
root:onTapMoved(function(touch) -- 137
	if touch.first and dragging and model.state == "playing" then -- 137
		model:setTarget(dragStartTarget + (touch.location.y - dragStartY) * 1.25) -- 139
	end -- 139
end) -- 137
root:onTapEnded(function(touch) -- 142
	if touch.first and dragging then -- 142
		dragging = false -- 144
		model:release() -- 145
	end -- 145
end) -- 142
root:onKeyDown(function(key) -- 148
	keys:add(key) -- 149
	repeat -- 149
		local ____switch32 = key -- 149
		local ____cond32 = ____switch32 == "Space" or ____switch32 == "Return" -- 149
		if ____cond32 then -- 149
			if model.state == "playing" then -- 149
				model:pause() -- 153
			else -- 153
				activateCard() -- 154
			end -- 154
			break -- 155
		end -- 155
		____cond32 = ____cond32 or (____switch32 == "P" or ____switch32 == "Escape") -- 155
		if ____cond32 then -- 155
			model:pause() -- 158
			resetInput() -- 159
			break -- 160
		end -- 160
		____cond32 = ____cond32 or ____switch32 == "R" -- 160
		if ____cond32 then -- 160
			startFlight() -- 161
			break -- 161
		end -- 161
		____cond32 = ____cond32 or ____switch32 == "M" -- 161
		if ____cond32 then -- 161
			muted = not muted -- 162
			break -- 162
		end -- 162
	until true -- 162
end) -- 148
root:onKeyUp(function(key) -- 165
	keys:delete(key) -- 165
end) -- 165
root:onAppEvent(function(event) -- 166
	if event == "DidEnterBackground" then -- 166
		resetInput() -- 168
		if model.state == "playing" then -- 168
			model:pause() -- 169
		end -- 169
		saveBest() -- 170
	end -- 170
end) -- 166
local function updateFlight(dt) -- 174
	if model.state == "playing" then -- 174
		local up = keys:has("Up") or keys:has("W") -- 176
		local down = keys:has("Down") or keys:has("S") -- 177
		model:axis((up and 1 or 0) - (down and 1 or 0)) -- 178
		model:update(dt) -- 179
		if #trail == 0 or clock - trail[#trail].born > 0.025 then -- 179
			trail[#trail + 1] = {x = model.x - 27, y = model.y, born = clock} -- 181
		end -- 181
	end -- 181
	for ____, event in ipairs(model.events) do -- 184
		if event.kind == "pass" then -- 184
			beep("pass") -- 185
		elseif event.kind == "crash" then -- 185
			beep("crash") -- 187
			saveBest() -- 188
			resetInput() -- 189
			do -- 189
				local i = 1 -- 190
				while i <= 22 do -- 190
					local angle = i * 2.39996 -- 191
					local speed = 30 + i * 4 -- 192
					sparks[#sparks + 1] = { -- 193
						x = model.x, -- 193
						y = model.y, -- 193
						vx = math.cos(angle) * speed, -- 193
						vy = math.sin(angle) * speed, -- 193
						life = 1 -- 193
					} -- 193
					i = i + 1 -- 190
				end -- 190
			end -- 190
		end -- 190
	end -- 190
	__TS__ArraySetLength(model.events, 0) -- 190
end -- 174
local function drawFlight(dt) -- 200
	scenery:clear() -- 201
	Art.sky(scenery, width, clock, model.state == "menu" and clock * 20 or model.distance) -- 202
	for ____, gate in ipairs(model.gates) do -- 203
		Art.gate(scenery, gate, clock) -- 203
	end -- 203
	do -- 203
		local i = #trail - 1 -- 205
		while i >= 0 do -- 205
			local point = trail[i + 1] -- 206
			if model.state == "playing" then -- 206
				point.x = point.x - model.speed * dt -- 207
			end -- 207
			local age = clock - point.born -- 208
			if age > 1 or point.x < -20 then -- 208
				__TS__ArraySplice(trail, i, 1) -- 209
			else -- 209
				Art.dot( -- 210
					scenery, -- 210
					point.x, -- 210
					point.y, -- 210
					1.1 + age * 2.5, -- 210
					1358954495 -- 210
				) -- 210
			end -- 210
			i = i - 1 -- 205
		end -- 205
	end -- 205
	local planeY = model.state == "menu" and 320 + math.sin(clock * 1.5) * 6 or model.y -- 212
	local bank = model.state == "menu" and math.sin(clock) * 3 or model.bank -- 213
	Art.plane( -- 214
		scenery, -- 214
		model.x, -- 214
		planeY, -- 214
		bank, -- 214
		clock, -- 214
		1 -- 214
	) -- 214
	do -- 214
		local i = #sparks - 1 -- 216
		while i >= 0 do -- 216
			local spark = sparks[i + 1] -- 217
			spark.life = spark.life - dt -- 218
			spark.x = spark.x + spark.vx * dt -- 219
			spark.y = spark.y + spark.vy * dt -- 220
			spark.vy = spark.vy - 90 * dt -- 221
			if spark.life <= 0 then -- 221
				__TS__ArraySplice(sparks, i, 1) -- 222
			else -- 222
				Art.dot( -- 223
					scenery, -- 223
					spark.x, -- 223
					spark.y, -- 223
					spark.life * 3.5, -- 223
					i % 2 == 1 and Art.orange or 4294959523 -- 223
				) -- 223
			end -- 223
			i = i - 1 -- 216
		end -- 216
	end -- 216
end -- 200
local function drawDeck() -- 227
	Art.box( -- 228
		scenery, -- 228
		0, -- 228
		554, -- 228
		width, -- 228
		86, -- 228
		3941856745 -- 228
	) -- 228
	Art.line( -- 229
		scenery, -- 229
		20, -- 229
		552, -- 229
		width - 20, -- 229
		552, -- 229
		0.7, -- 229
		4286620327 -- 229
	) -- 229
	Art.pill( -- 230
		scenery, -- 230
		width - 95, -- 230
		585, -- 230
		38, -- 230
		37, -- 230
		4293126880 -- 230
	) -- 230
	Art.pill( -- 231
		scenery, -- 231
		width - 53, -- 231
		585, -- 231
		38, -- 231
		37, -- 231
		4293126880 -- 231
	) -- 231
	score.text = string.format("穿越  %02d", model.score) -- 232
	record.text = string.format( -- 233
		"最佳  %02d", -- 233
		math.max(best, model.score) -- 233
	) -- 233
	soundIcon.text = muted and "×" or "♪" -- 234
	pauseIcon.text = model.state == "paused" and "▶" or "Ⅱ" -- 235
end -- 227
local function drawCard() -- 238
	card:clear() -- 239
	cardLabels.visible = model.state ~= "playing" -- 240
	if not cardLabels.visible then -- 240
		return -- 241
	end -- 241
	local center = width / 2 -- 242
	Art.box( -- 243
		card, -- 243
		0, -- 243
		0, -- 243
		width, -- 243
		553, -- 243
		1715561585 -- 243
	) -- 243
	Art.box( -- 244
		card, -- 244
		center - 143, -- 244
		181, -- 244
		286, -- 244
		269, -- 244
		540166480 -- 244
	) -- 244
	Art.box( -- 245
		card, -- 245
		center - 141, -- 245
		187, -- 245
		282, -- 245
		269, -- 245
		4294965223 -- 245
	) -- 245
	Art.box( -- 246
		card, -- 246
		center - 141, -- 246
		450, -- 246
		72, -- 246
		6, -- 246
		Art.orange -- 246
	) -- 246
	Art.pill( -- 247
		card, -- 247
		center - 110, -- 247
		226, -- 247
		220, -- 247
		48, -- 247
		Art.orange -- 247
	) -- 247
	if model.state == "menu" then -- 247
		heading.text = "云际巡航" -- 250
		subtitle.text = "拖动升降，松手平飞" -- 251
		detail.text = "穿越移动航道，挑战渐进难度" -- 252
		actionLabel.text = "开 始 飞 行" -- 253
		restartLabel.text = "" -- 254
	elseif model.state == "paused" then -- 254
		heading.text = "飞行暂停" -- 256
		subtitle.text = ("已穿越 " .. tostring(model.score)) .. " 道障碍" -- 257
		detail.text = "飞机将保持当前飞行状态" -- 258
		actionLabel.text = "继 续 飞 行" -- 259
		restartLabel.text = "重新开始" -- 260
	else -- 260
		heading.text = "本次飞行结束" -- 262
		subtitle.text = (("穿越 " .. tostring(model.score)) .. " 道障碍  ·  最佳 ") .. tostring(best) -- 263
		detail.text = "提前调整高度，对准航道" -- 264
		actionLabel.text = "再 飞 一 次" -- 265
		restartLabel.text = "" -- 266
	end -- 266
end -- 238
local debugEnabled = Content:exist("test-mode.txt") -- 270
local debugFile = Path(Content.writablePath, "flight-debug.json") -- 271
local lastDebugTime = 0 -- 272
local function updateDebugFile() -- 273
	if not debugEnabled or clock - lastDebugTime <= 0.08 then -- 273
		return -- 274
	end -- 274
	lastDebugTime = clock -- 275
	local nearest -- 276
	for ____, gate in ipairs(model.gates) do -- 277
		if gate.x > model.x - 48 and (not nearest or gate.x < nearest.x) then -- 277
			nearest = gate -- 278
		end -- 278
	end -- 278
	local snapshot = string.format( -- 280
		"{\"state\":\"%s\",\"y\":%.3f,\"vy\":%.3f,\"target\":%.3f,\"score\":%d,\"best\":%d,\"width\":%.2f,\"x\":%.2f,\"gateX\":%.2f,\"gateY\":%.2f,\"gap\":%.2f,\"speed\":%.2f,\"muted\":%s}", -- 281
		model.state, -- 282
		model.y, -- 282
		model.vy, -- 282
		model.target, -- 282
		model.score, -- 282
		best, -- 282
		width, -- 282
		model.x, -- 282
		nearest and nearest.x or -999, -- 283
		nearest and nearest.center or 320, -- 283
		nearest and nearest.gap or 192, -- 283
		model.speed, -- 283
		tostring(muted) -- 283
	) -- 283
	Content:save(debugFile, snapshot) -- 285
end -- 273
root:schedule(function(dt) -- 288
	dt = math.min(dt, 0.05) -- 289
	clock = clock + dt -- 290
	local view = View.size -- 291
	if view.width ~= lastViewWidth or view.height ~= lastViewHeight then -- 291
		layout() -- 292
	end -- 292
	updateFlight(dt) -- 293
	drawFlight(dt) -- 294
	drawDeck() -- 295
	drawCard() -- 296
	updateDebugFile() -- 297
	return false -- 298
end) -- 288
____exports.default = root -- 301
return ____exports -- 301