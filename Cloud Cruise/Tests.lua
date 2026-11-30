-- [ts]: Tests.ts
local ____lualib = require("lualib_bundle") -- 1
local __TS__New = ____lualib.__TS__New -- 1
local ____exports = {} -- 1
local ____FlightModel = require("FlightModel") -- 1
local difficulty = ____FlightModel.difficulty -- 1
local FlightModel = ____FlightModel.FlightModel -- 1
local STEP = 1 / 120 -- 3
local checks = 0 -- 4
local function check(condition, message) -- 6
	assert(condition, message) -- 7
	checks = checks + 1 -- 8
end -- 6
local function startFlight() -- 11
	local model = __TS__New( -- 12
		FlightModel, -- 12
		360, -- 12
		function() return 0.5 end -- 12
	) -- 12
	model:start() -- 13
	return model -- 14
end -- 11
local function emptyLane() -- 17
	local model = startFlight() -- 18
	model.gates = {} -- 19
	model.spawningEnabled = false -- 20
	return model -- 21
end -- 17
local function advance(model, seconds) -- 24
	do -- 24
		local i = 0 -- 25
		while i < math.floor(seconds * 120) do -- 25
			model:update(STEP) -- 25
			i = i + 1 -- 25
		end -- 25
	end -- 25
end -- 24
local function seededRandom(seed) -- 28
	return function() -- 29
		seed = seed * 48271 % 2147483647 -- 30
		return seed / 2147483647 -- 31
	end -- 29
end -- 28
local function moving(gate) -- 35
	assert(gate.phase ~= nil, "expected a moving gate") -- 36
	return gate -- 37
end -- 35
local function testFlightControls() -- 40
	local idle = emptyLane() -- 41
	advance(idle, 4) -- 42
	check( -- 43
		math.abs(idle.y - 320) < 0.01, -- 43
		"no gravity without input" -- 43
	) -- 43
	check( -- 44
		math.abs(idle.vy) < 0.01, -- 44
		"idle stable" -- 44
	) -- 44
	local drag = emptyLane() -- 46
	drag:setTarget(430) -- 47
	advance(drag, 1) -- 48
	check(drag.y > 410, "climb") -- 49
	drag:release() -- 50
	advance(drag, 2) -- 51
	local restingHeight = drag.y -- 52
	advance(drag, 1) -- 53
	check( -- 54
		math.abs(drag.y - restingHeight) < 0.15, -- 54
		"release stabilizes" -- 54
	) -- 54
	check( -- 55
		math.abs(drag.vy) < 0.2, -- 55
		"no perpetual drift" -- 55
	) -- 55
	drag:setTarget(210) -- 56
	advance(drag, 1.5) -- 57
	check(drag.y < 230, "descent") -- 58
	drag:setTarget(-999) -- 59
	advance(drag, 3) -- 60
	check(drag.y >= 96, "lower flight limit") -- 61
	drag:setTarget(999) -- 62
	advance(drag, 3) -- 63
	check(drag.y <= 532, "upper flight limit") -- 64
	local keyboard = startFlight() -- 66
	keyboard:axis(1) -- 67
	advance(keyboard, 0.6) -- 68
	check(keyboard.y > 360, "keyboard climb") -- 69
	keyboard:axis(0) -- 70
	advance(keyboard, 2) -- 71
	local releasedHeight = keyboard.y -- 72
	advance(keyboard, 0.3) -- 73
	check( -- 74
		math.abs(keyboard.y - releasedHeight) < 0.2, -- 74
		"keyboard release" -- 74
	) -- 74
	local paused = startFlight() -- 76
	paused:pause() -- 77
	local height = paused.y -- 78
	local gateX = paused.gates[1].x -- 79
	advance(paused, 1) -- 80
	check(paused.y == height and paused.gates[1].x == gateX, "pause freezes") -- 81
	paused:pause() -- 82
	check(paused.state == "playing", "resume") -- 83
end -- 40
local function testPassesAndCollisions() -- 86
	local collision = startFlight() -- 87
	collision.gates = {{x = collision.x, center = collision.y + 160, gap = 160, scored = false}} -- 88
	collision:update(1 / 60) -- 89
	check(collision.state == "over", "hit obstacle") -- 90
	local safe = startFlight() -- 92
	safe.gates = {{x = safe.x, center = safe.y, gap = 160, scored = false}} -- 93
	safe:update(1 / 60) -- 94
	check(safe.state == "playing", "safe gap") -- 95
	local pass = startFlight() -- 97
	pass.gates = {{x = pass.x - 50, center = pass.y, gap = 160, scored = false}} -- 98
	pass:update(1 / 60) -- 99
	check(pass.score == 1, "score once") -- 100
	advance(pass, 0.2) -- 101
	check(pass.score == 1, "no repeat score") -- 102
end -- 86
local function testSimulationLimits() -- 105
	local fast = emptyLane() -- 106
	local slow = emptyLane() -- 107
	fast:setTarget(400) -- 108
	slow:setTarget(400) -- 109
	advance(fast, 1) -- 110
	do -- 110
		local i = 0 -- 111
		while i < 60 do -- 111
			slow:update(1 / 60) -- 111
			i = i + 1 -- 111
		end -- 111
	end -- 111
	check( -- 112
		math.abs(fast.y - slow.y) < 0.01, -- 112
		"frame rate independent" -- 112
	) -- 112
	local highScore = startFlight() -- 114
	highScore.score = 9999 -- 115
	advance(highScore, 0.1) -- 116
	check(highScore.speed <= 225, "speed capped") -- 117
	highScore:spawnGate() -- 118
	check(highScore.gates[#highScore.gates].gap >= 92, "gap remains playable") -- 119
	local resized = startFlight() -- 121
	local distance = resized.gates[1].x - resized.x -- 122
	resized:resize(900) -- 123
	check( -- 124
		math.abs(resized.gates[1].x - resized.x - distance) < 0.1, -- 124
		"resize keeps time to next gate" -- 124
	) -- 124
	check(resized.width == 900, "desktop width") -- 125
	local climb = emptyLane() -- 127
	climb:setTarget(500) -- 128
	do -- 128
		local tick = 0 -- 129
		while tick < 240 do -- 129
			local speed = climb.vy -- 130
			climb:update(STEP) -- 131
			check( -- 132
				math.abs(climb.vy) <= 330.01, -- 132
				"vertical speed capped" -- 132
			) -- 132
			check( -- 133
				math.abs(climb.vy - speed) <= 1800 / 120 + 0.001, -- 133
				"acceleration capped" -- 133
			) -- 133
			tick = tick + 1 -- 129
		end -- 129
	end -- 129
	local flight = startFlight() -- 136
	local gate = flight.gates[1] -- 137
	local initialHeight = gate.center -- 138
	advance(flight, 0.5) -- 139
	check( -- 140
		math.abs(gate.center - initialHeight) > 1, -- 140
		"opening moves vertically from first gate" -- 140
	) -- 140
	flight:pause() -- 141
	local pausedHeight = gate.center -- 142
	advance(flight, 1) -- 143
	check(gate.center == pausedHeight, "pause freezes moving opening") -- 144
end -- 105
local function testDifficultyCurve() -- 147
	local previous = difficulty(0) -- 148
	do -- 148
		local score = 1 -- 149
		while score <= 80 do -- 149
			local level = difficulty(score) -- 150
			check(level.speed >= previous.speed and level.speed <= 225, "progressive capped forward speed") -- 151
			check(level.amplitude >= previous.amplitude and level.amplitude <= 84, "progressive capped movement") -- 152
			check(level.gap <= previous.gap and level.gap >= 92, "progressive safe opening") -- 153
			check(level.amplitude * level.omega <= 100.81, "obstacles slower than plane") -- 154
			check(level.omega >= previous.omega and level.omega <= 1.2, "progressive capped oscillation frequency") -- 155
			check(level.spacing == 320, "dense gate spacing stays capped at every stage") -- 156
			previous = level -- 157
			score = score + 1 -- 149
		end -- 149
	end -- 149
end -- 147
--- A pilot can anticipate an off-screen gate's altitude band, but only tracks motion once it is visible.
local function testReachableRoutes() -- 162
	do -- 162
		local seed = 1 -- 163
		while seed <= 128 do -- 163
			local model = __TS__New( -- 164
				FlightModel, -- 164
				seed % 2 == 0 and 360 or 910, -- 164
				seededRandom(seed) -- 164
			) -- 164
			model:start() -- 165
			if seed > 96 then -- 165
				model.score = 30 -- 167
				model.gates = {} -- 168
				model:spawnGate() -- 169
			end -- 169
			local elapsed = 0 -- 171
			while model.state == "playing" and model.score < 60 and elapsed < 180 do -- 171
				local nearest -- 173
				for ____, gate in ipairs(model.gates) do -- 174
					if gate.x > model.x - 48 and (nearest == nil or gate.x < nearest.x) then -- 174
						nearest = gate -- 175
					end -- 175
					assert(gate.center - gate.gap / 2 >= 99.9 and gate.center + gate.gap / 2 <= 532.1, "opening within flight lane") -- 176
				end -- 176
				if nearest ~= nil and math.floor(elapsed * 120) % 12 == 0 then -- 176
					local gate = moving(nearest) -- 179
					local bandHeight = gate.base > 320 and 390 or 242 -- 180
					local hiddenTarget = model.score == 0 and 320 or bandHeight -- 181
					model:setTarget(gate.x > model.width + 29 and hiddenTarget or gate.center + gate.vy * 0.22) -- 182
				end -- 182
				model:update(STEP) -- 184
				elapsed = elapsed + STEP -- 185
			end -- 185
			local context = "" -- 187
			for ____, gate in ipairs(model.gates) do -- 188
				if math.abs(gate.x - model.x) < 50 then -- 188
					context = string.format( -- 190
						" y=%.1f target=%.1f vy=%.1f gate=%.1f gap=%.1f", -- 190
						model.y, -- 190
						model.target, -- 190
						model.vy, -- 190
						gate.center, -- 190
						gate.gap -- 190
					) -- 190
				end -- 190
			end -- 190
			check( -- 193
				model.score >= 60, -- 193
				((("all stages reachable, seed " .. tostring(seed)) .. ", score ") .. tostring(model.score)) .. context -- 193
			) -- 193
			seed = seed + 1 -- 163
		end -- 163
	end -- 163
end -- 162
local function testGateMotion() -- 197
	local sweep = emptyLane() -- 198
	sweep.score = 30 -- 199
	sweep:spawnGate(10000) -- 200
	local minHeight = 999 -- 201
	local maxHeight = -999 -- 202
	do -- 202
		local tick = 0 -- 203
		while tick < 840 do -- 203
			sweep:update(STEP) -- 204
			minHeight = math.min(minHeight, sweep.gates[1].center) -- 205
			maxHeight = math.max(maxHeight, sweep.gates[1].center) -- 206
			tick = tick + 1 -- 203
		end -- 203
	end -- 203
	check(maxHeight - minHeight > 167, "full wide obstacle sweep is observable") -- 208
	local generation = __TS__New(FlightModel, 360) -- 211
	generation:start() -- 212
	generation.score = 30 -- 213
	do -- 213
		local i = 0 -- 214
		while i < 300 do -- 214
			local previous = moving(generation.gates[#generation.gates]) -- 215
			generation:spawnGate() -- 216
			local gate = moving(generation.gates[#generation.gates]) -- 217
			local separation = math.abs(previous.base - gate.base) -- 218
			check(separation >= 140 and separation <= 156, "adjacent altitude bands are separated") -- 219
			check( -- 220
				math.abs(previous.omega - gate.omega) >= 0.035, -- 220
				"adjacent gates have different oscillation frequencies" -- 220
			) -- 220
			i = i + 1 -- 214
		end -- 214
	end -- 214
	do -- 214
		local seed = 1 -- 222
		while seed <= 32 do -- 222
			local idle = __TS__New( -- 223
				FlightModel, -- 223
				360, -- 223
				seededRandom(seed) -- 223
			) -- 223
			idle:start() -- 224
			advance(idle, 30) -- 225
			check(idle.state == "over", "independent motion has no permanently safe idle lane") -- 226
			seed = seed + 1 -- 222
		end -- 222
	end -- 222
	local pair = emptyLane() -- 229
	pair.score = 30 -- 230
	pair:spawnGate(10000) -- 231
	pair:spawnGate(10320) -- 232
	local first = moving(pair.gates[1]) -- 233
	local second = moving(pair.gates[2]) -- 234
	local opposing = 0 -- 235
	do -- 235
		local tick = 0 -- 236
		while tick < 960 do -- 236
			pair:update(STEP) -- 237
			if first.vy * second.vy < 0 then -- 237
				opposing = opposing + 1 -- 238
			end -- 238
			tick = tick + 1 -- 236
		end -- 236
	end -- 236
	check(opposing > 120, "neighboring gates visibly move in opposing directions") -- 240
	pair:pause() -- 241
	local firstHeight = first.center -- 242
	local secondHeight = second.center -- 243
	advance(pair, 1) -- 244
	check(first.center == firstHeight and second.center == secondHeight, "pause freezes each independent motion") -- 245
end -- 197
testFlightControls() -- 248
testPassesAndCollisions() -- 249
testSimulationLimits() -- 250
testDifficultyCurve() -- 251
testReachableRoutes() -- 252
testGateMotion() -- 253
print("FLIGHT_TESTS_PASS " .. tostring(checks)) -- 254
____exports.default = checks -- 255
return ____exports -- 255