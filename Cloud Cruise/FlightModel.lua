-- [ts]: FlightModel.ts
local ____lualib = require("lualib_bundle") -- 1
local __TS__Class = ____lualib.__TS__Class -- 1
local __TS__ArraySplice = ____lualib.__TS__ArraySplice -- 1
local __TS__New = ____lualib.__TS__New -- 1
local ____exports = {} -- 1
--- Distance between the top and bottom of the first gate, in game units.
____exports.STARTING_GATE_GAP = 124 -- 2
local CRUISE_ALTITUDE = 320 -- 4
local MIN_ALTITUDE = 96 -- 5
local MAX_ALTITUDE = 532 -- 6
local STARTING_SPEED = 165 -- 7
local MAX_CLIMB_SPEED = 330 -- 8
local STEP = 1 / 120 -- 9
local FULL_TURN = 2 * math.pi -- 10
local GATE_HALF_WIDTH = 29 -- 11
local PLANE_HALF_WIDTH = 18 -- 12
local PLANE_HALF_HEIGHT = 9 -- 13
local CROSSING_DISTANCE = GATE_HALF_WIDTH + PLANE_HALF_WIDTH -- 14
local function isMoving(gate) -- 51
	return gate ~= nil and gate.phase ~= nil -- 52
end -- 51
local function clamp(value, low, high) -- 55
	return math.max( -- 56
		low, -- 56
		math.min(high, value) -- 56
	) -- 56
end -- 55
--- Shortest distance around a circle, even when the previous phase has grown past a full turn.
local function phaseDifference(a, b) -- 60
	local remainder = (a - b + math.pi) % FULL_TURN -- 61
	local wrapped = remainder < 0 and remainder + FULL_TURN or remainder -- 62
	return math.abs(wrapped - math.pi) -- 63
end -- 60
--- Successful passes raise the difficulty until the player reaches the fourth stage.
function ____exports.difficulty(score) -- 67
	local progress = clamp(score / 30, 0, 1) -- 68
	local stage = "初入云层" -- 69
	if score >= 30 then -- 69
		stage = "王牌巡航" -- 70
	elseif score >= 15 then -- 70
		stage = "疾风航道" -- 71
	elseif score >= 5 then -- 71
		stage = "穿云进阶" -- 72
	end -- 72
	return { -- 73
		speed = STARTING_SPEED + 60 * progress, -- 74
		gap = ____exports.STARTING_GATE_GAP - 32 * progress, -- 75
		amplitude = 60 + 24 * progress, -- 76
		omega = 0.85 + 0.35 * progress, -- 77
		spacing = 320, -- 78
		stage = stage -- 79
	} -- 79
end -- 67
--- The plane holds its target altitude. All movement and scoring happen on a fixed time step.
____exports.FlightModel = __TS__Class() -- 84
local FlightModel = ____exports.FlightModel -- 84
FlightModel.name = "FlightModel" -- 84
function FlightModel.prototype.____constructor(self, width, random) -- 103
	if width == nil then -- 103
		width = 360 -- 103
	end -- 103
	if random == nil then -- 103
		random = function() return math.random() end -- 103
	end -- 103
	self.width = width -- 103
	self.random = random -- 103
	self.state = "menu" -- 85
	self.gates = {} -- 86
	self.events = {} -- 87
	self.score = 0 -- 88
	self.y = CRUISE_ALTITUDE -- 90
	self.vy = 0 -- 91
	self.target = CRUISE_ALTITUDE -- 92
	self.input = 0 -- 93
	self.speed = STARTING_SPEED -- 94
	self.distance = 0 -- 95
	self.acc = 0 -- 96
	self.spawningEnabled = true -- 97
	self.time = 0 -- 98
	self.bank = 0 -- 99
	self.lastCenter = CRUISE_ALTITUDE -- 100
	self.x = math.min(185, width * 0.28) -- 104
end -- 103
function FlightModel.prototype.spawnGate(self, spawnX) -- 107
	local level = ____exports.difficulty(self.score) -- 108
	if self.nextHigh == nil then -- 108
		self.nextHigh = self.random() >= 0.5 -- 109
	end -- 109
	local base = (self.nextHigh and 390 or 242) + (self.random() - 0.5) * 8 -- 110
	self.nextHigh = not self.nextHigh -- 111
	self.lastCenter = base -- 112
	local phase = self.random() * math.pi * 2 -- 114
	local omega = level.omega * (0.9 + 0.2 * self.random()) -- 115
	local previous = self.gates[#self.gates] -- 116
	if isMoving(previous) then -- 116
		if phaseDifference(phase, previous.phase) < 0.6 then -- 116
			phase = phase + 1.2 -- 118
		end -- 118
		if math.abs(omega - previous.omega) < 0.035 then -- 118
			omega = level.omega * (previous.omega >= level.omega and 0.9 or 1.1) -- 120
		end -- 120
		if spawnX ~= nil then -- 120
			local exitTime = math.max(0, (previous.x - self.x + CROSSING_DISTANCE) / self.speed) -- 124
			local enterTime = math.max(0, (spawnX - self.x - CROSSING_DISTANCE) / self.speed) -- 125
			local exitHeight = previous.base + math.sin(previous.phase + previous.omega * exitTime) * previous.amplitude -- 126
			local function reachable(candidate) -- 127
				local entryHeight = base + math.sin(candidate + omega * enterTime) * level.amplitude -- 128
				return math.abs(entryHeight - exitHeight) <= 425 - self.speed -- 129
			end -- 127
			do -- 127
				local attempt = 0 -- 131
				while attempt < 24 and not reachable(phase) do -- 131
					phase = self.random() * math.pi * 2 -- 132
					attempt = attempt + 1 -- 131
				end -- 131
			end -- 131
			if not reachable(phase) then -- 131
				phase = math.asin(clamp((exitHeight - base) / level.amplitude, -1, 1)) - omega * enterTime -- 135
			end -- 135
		end -- 135
	end -- 135
	local ____self_gates_0 = self.gates -- 135
	____self_gates_0[#____self_gates_0 + 1] = { -- 139
		x = spawnX or self.width + 60, -- 140
		center = base + math.sin(phase) * level.amplitude, -- 141
		base = base, -- 142
		phase = phase, -- 142
		omega = omega, -- 142
		amplitude = level.amplitude, -- 143
		vy = math.cos(phase) * level.amplitude * omega, -- 144
		gap = level.gap, -- 145
		scored = false -- 146
	} -- 146
end -- 107
function FlightModel.prototype.start(self) -- 150
	self.state = "playing" -- 151
	self.score = 0 -- 152
	self.y = CRUISE_ALTITUDE -- 153
	self.vy = 0 -- 154
	self.target = CRUISE_ALTITUDE -- 155
	self.input = 0 -- 156
	self.speed = STARTING_SPEED -- 157
	self.distance = 0 -- 158
	self.time = 0 -- 159
	self.acc = 0 -- 160
	self.spawningEnabled = true -- 161
	self.lastCenter = CRUISE_ALTITUDE -- 162
	self.nextHigh = nil -- 163
	self.gates = {} -- 164
	self.events = {} -- 165
	self:spawnGate() -- 166
end -- 150
function FlightModel.prototype.setTarget(self, y) -- 169
	self.target = clamp(y, MIN_ALTITUDE, MAX_ALTITUDE) -- 170
end -- 169
function FlightModel.prototype.release(self) -- 173
	self.input = 0 -- 174
	self:setTarget(self.y + self.vy * 0.13) -- 175
end -- 173
function FlightModel.prototype.axis(self, value) -- 178
	if value == 0 and self.input ~= 0 then -- 178
		self:release() -- 179
	else -- 179
		self.input = value -- 180
	end -- 180
end -- 178
function FlightModel.prototype.pause(self) -- 183
	if self.state == "playing" then -- 183
		self:release() -- 185
		self.state = "paused" -- 186
	elseif self.state == "paused" then -- 186
		self.state = "playing" -- 188
	end -- 188
end -- 183
function FlightModel.prototype.resize(self, width) -- 192
	local oldX = self.x -- 193
	self.width = width -- 194
	self.x = math.min(185, width * 0.28) -- 195
	for ____, gate in ipairs(self.gates) do -- 196
		gate.x = gate.x + self.x - oldX -- 196
	end -- 196
end -- 192
function FlightModel.prototype.crash(self) -- 199
	if self.state == "playing" then -- 199
		self.state = "over" -- 201
		local ____self_events_1 = self.events -- 201
		____self_events_1[#____self_events_1 + 1] = {kind = "crash", x = self.x, y = self.y} -- 202
	end -- 202
end -- 199
function FlightModel.prototype.step(self, dt) -- 206
	self.time = self.time + dt -- 207
	local level = ____exports.difficulty(self.score) -- 208
	self.speed = level.speed -- 209
	if self.input ~= 0 then -- 209
		self:setTarget(self.target + self.input * MAX_CLIMB_SPEED * dt) -- 210
	end -- 210
	local acceleration = clamp((self.target - self.y) * 65 - self.vy * 14, -1800, 1800) -- 213
	self.vy = clamp(self.vy + acceleration * dt, -MAX_CLIMB_SPEED, MAX_CLIMB_SPEED) -- 214
	self.y = self.y + self.vy * dt -- 215
	if self.y < MIN_ALTITUDE then -- 215
		self.y = MIN_ALTITUDE -- 217
		self.vy = math.max(0, self.vy) -- 218
	elseif self.y > MAX_ALTITUDE then -- 218
		self.y = MAX_ALTITUDE -- 220
		self.vy = math.min(0, self.vy) -- 221
	end -- 221
	self.bank = self.vy * 0.08 -- 223
	self.distance = self.distance + self.speed * dt -- 224
	local last = self.gates[#self.gates] -- 226
	if self.spawningEnabled and (last == nil or last.x <= self.width + 60) then -- 226
		local ____self_spawnGate_3 = self.spawnGate -- 228
		local ____temp_2 -- 228
		if last == nil then -- 228
			____temp_2 = nil -- 228
		else -- 228
			____temp_2 = last.x + level.spacing -- 228
		end -- 228
		____self_spawnGate_3(self, ____temp_2) -- 228
	end -- 228
	do -- 228
		local i = #self.gates - 1 -- 230
		while i >= 0 do -- 230
			local gate = self.gates[i + 1] -- 231
			gate.x = gate.x - self.speed * dt -- 232
			if isMoving(gate) then -- 232
				gate.phase = gate.phase + gate.omega * dt -- 234
				gate.center = gate.base + math.sin(gate.phase) * gate.amplitude -- 235
				gate.vy = math.cos(gate.phase) * gate.amplitude * gate.omega -- 236
			end -- 236
			if math.abs(gate.x - self.x) < CROSSING_DISTANCE then -- 236
				local bottom = gate.center - gate.gap / 2 -- 239
				local top = gate.center + gate.gap / 2 -- 240
				if self.y - PLANE_HALF_HEIGHT < bottom or self.y + PLANE_HALF_HEIGHT > top then -- 240
					self:crash() -- 242
					return -- 243
				end -- 243
			end -- 243
			if not gate.scored and gate.x + GATE_HALF_WIDTH < self.x - PLANE_HALF_WIDTH then -- 243
				gate.scored = true -- 247
				self.score = self.score + 1 -- 248
				local ____self_events_4 = self.events -- 248
				____self_events_4[#____self_events_4 + 1] = {kind = "pass", x = self.x, y = self.y} -- 249
			end -- 249
			if gate.x < -65 then -- 249
				__TS__ArraySplice(self.gates, i, 1) -- 251
			end -- 251
			i = i - 1 -- 230
		end -- 230
	end -- 230
end -- 206
function FlightModel.prototype.update(self, dt) -- 255
	if self.state ~= "playing" then -- 255
		return -- 256
	end -- 256
	self.acc = self.acc + math.min(dt, 0.1) -- 257
	while self.acc >= STEP and self.state == "playing" do -- 257
		self.acc = self.acc - STEP -- 259
		self:step(STEP) -- 260
	end -- 260
end -- 255
--- Retain the Lua entry point used by existing projects: require('FlightModel').new(width, random).
local function createFlightModel(width, random) -- 266
	return __TS__New(____exports.FlightModel, width, random) -- 267
end -- 266
____exports.new = createFlightModel -- 269
return ____exports -- 269