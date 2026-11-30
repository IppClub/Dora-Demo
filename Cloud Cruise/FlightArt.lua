-- [ts]: FlightArt.ts
local ____exports = {} -- 1
local ____Dora = require("Dora") -- 1
local Color = ____Dora.Color -- 1
local Vec2 = ____Dora.Vec2 -- 1
____exports.ink = 4280303442 -- 3
____exports.muted = 4285632413 -- 4
____exports.orange = 4293357384 -- 5
function ____exports.poly(node, points, color) -- 9
	local vertices = {} -- 10
	for ____, ____value in ipairs(points) do -- 11
		local x = ____value[1] -- 11
		local y = ____value[2] -- 11
		vertices[#vertices + 1] = Vec2(x, y) -- 11
	end -- 11
	node:drawPolygon( -- 12
		vertices, -- 12
		Color(color) -- 12
	) -- 12
end -- 9
function ____exports.box(node, x, y, width, height, color) -- 15
	node:drawPolygon( -- 16
		{ -- 16
			Vec2(x, y), -- 17
			Vec2(x + width, y), -- 17
			Vec2(x + width, y + height), -- 18
			Vec2(x, y + height) -- 18
		}, -- 18
		Color(color) -- 19
	) -- 19
end -- 15
function ____exports.dot(node, x, y, radius, color) -- 22
	node:drawDot( -- 23
		Vec2(x, y), -- 23
		radius, -- 23
		Color(color) -- 23
	) -- 23
end -- 22
function ____exports.line(node, x1, y1, x2, y2, radius, color) -- 26
	node:drawSegment( -- 27
		Vec2(x1, y1), -- 27
		Vec2(x2, y2), -- 27
		radius, -- 27
		Color(color) -- 27
	) -- 27
end -- 26
function ____exports.pill(node, x, y, width, height, color) -- 30
	local radius = height / 2 -- 31
	local vertices = {} -- 32
	do -- 32
		local step = 0 -- 33
		while step <= 12 do -- 33
			local angle = math.pi / 2 + step * math.pi / 12 -- 34
			vertices[#vertices + 1] = Vec2( -- 35
				x + radius + math.cos(angle) * radius, -- 35
				y + radius + math.sin(angle) * radius -- 35
			) -- 35
			step = step + 1 -- 33
		end -- 33
	end -- 33
	do -- 33
		local step = 0 -- 37
		while step <= 12 do -- 37
			local angle = -math.pi / 2 + step * math.pi / 12 -- 38
			vertices[#vertices + 1] = Vec2( -- 39
				x + width - radius + math.cos(angle) * radius, -- 39
				y + radius + math.sin(angle) * radius -- 39
			) -- 39
			step = step + 1 -- 37
		end -- 37
	end -- 37
	node:drawPolygon( -- 41
		vertices, -- 41
		Color(color) -- 41
	) -- 41
end -- 30
function ____exports.cloud(node, x, y, scale, color) -- 44
	if color == nil then -- 44
		color = 1728053247 -- 44
	end -- 44
	____exports.dot( -- 45
		node, -- 45
		x, -- 45
		y, -- 45
		17 * scale, -- 45
		color -- 45
	) -- 45
	____exports.dot( -- 46
		node, -- 46
		x + 19 * scale, -- 46
		y + 8 * scale, -- 46
		23 * scale, -- 46
		color -- 46
	) -- 46
	____exports.dot( -- 47
		node, -- 47
		x + 45 * scale, -- 47
		y, -- 47
		17 * scale, -- 47
		color -- 47
	) -- 47
	____exports.box( -- 48
		node, -- 48
		x, -- 48
		y - 16 * scale, -- 48
		45 * scale, -- 48
		23 * scale, -- 48
		color -- 48
	) -- 48
end -- 44
local function wrap(position, period) -- 52
	return position - math.floor(position / period) * period -- 53
end -- 52
function ____exports.sky(node, width, _time, distance) -- 56
	local horizon = Color(4294960835) -- 57
	local zenith = Color(4287743702) -- 58
	node:drawVertices({ -- 59
		{ -- 60
			Vec2(0, 0), -- 60
			horizon -- 60
		}, -- 60
		{ -- 60
			Vec2(width, 0), -- 60
			horizon -- 60
		}, -- 60
		{ -- 60
			Vec2(width, 640), -- 60
			zenith -- 60
		}, -- 60
		{ -- 61
			Vec2(0, 0), -- 61
			horizon -- 61
		}, -- 61
		{ -- 61
			Vec2(width, 640), -- 61
			zenith -- 61
		}, -- 61
		{ -- 61
			Vec2(0, 640), -- 61
			zenith -- 61
		} -- 61
	}) -- 61
	local sunX = width * 0.78 -- 64
	____exports.dot( -- 65
		node, -- 65
		sunX, -- 65
		461, -- 65
		49, -- 65
		419430399 -- 65
	) -- 65
	____exports.dot( -- 66
		node, -- 66
		sunX, -- 66
		461, -- 66
		34, -- 66
		1124071386 -- 66
	) -- 66
	____exports.dot( -- 67
		node, -- 67
		sunX, -- 67
		461, -- 67
		23, -- 67
		4294964695 -- 67
	) -- 67
	do -- 67
		local index = 0 -- 69
		while index < 8 do -- 69
			local x = wrap(index * 173 - distance * 0.14, width + 220) - 110 -- 70
			local y = 330 + index * 61 % 185 -- 71
			____exports.cloud( -- 72
				node, -- 72
				x, -- 72
				y, -- 72
				0.65 + index % 3 * 0.22, -- 72
				4292143077 -- 72
			) -- 72
			index = index + 1 -- 69
		end -- 69
	end -- 69
	local distantRidge = {{0, 0}} -- 75
	do -- 75
		local x = -40 -- 76
		while x <= width + 45 do -- 76
			local y = 116 + math.sin((x + distance * 0.08) * 0.013) * 22 + math.sin(x * 0.033) * 14 -- 77
			distantRidge[#distantRidge + 1] = {x, y} -- 78
			x = x + 40 -- 76
		end -- 76
	end -- 76
	distantRidge[#distantRidge + 1] = {width, 0} -- 80
	____exports.poly(node, distantRidge, 4289250241) -- 81
	local nearRidge = {{0, 0}} -- 83
	do -- 83
		local x = -35 -- 84
		while x <= width + 45 do -- 84
			nearRidge[#nearRidge + 1] = { -- 85
				x, -- 85
				67 + math.sin((x + distance * 0.16) * 0.021) * 15 -- 85
			} -- 85
			x = x + 35 -- 84
		end -- 84
	end -- 84
	nearRidge[#nearRidge + 1] = {width, 0} -- 87
	____exports.poly(node, nearRidge, 4286029727) -- 88
	do -- 88
		local index = 0 -- 90
		while index < 5 do -- 90
			local x = wrap(index * 210 - distance * 0.3, width + 240) - 120 -- 91
			____exports.cloud( -- 92
				node, -- 92
				x, -- 92
				37 + index % 2 * 21, -- 92
				1.9, -- 92
				4292010455 -- 92
			) -- 92
			index = index + 1 -- 90
		end -- 90
	end -- 90
end -- 56
function ____exports.gate(node, opening, time) -- 103
	local x = opening.x -- 104
	local lowerEdge = opening.center - opening.gap / 2 -- 105
	local upperEdge = opening.center + opening.gap / 2 -- 106
	local upperHeight = 554 - upperEdge -- 107
	____exports.box( -- 109
		node, -- 109
		x - 25, -- 109
		0, -- 109
		50, -- 109
		lowerEdge, -- 109
		4283464582 -- 109
	) -- 109
	____exports.box( -- 110
		node, -- 110
		x - 25, -- 110
		upperEdge, -- 110
		50, -- 110
		upperHeight, -- 110
		4283464582 -- 110
	) -- 110
	____exports.box( -- 111
		node, -- 111
		x - 18, -- 111
		0, -- 111
		8, -- 111
		lowerEdge, -- 111
		4285109148 -- 111
	) -- 111
	____exports.box( -- 112
		node, -- 112
		x - 18, -- 112
		upperEdge, -- 112
		8, -- 112
		upperHeight, -- 112
		4285109148 -- 112
	) -- 112
	____exports.box( -- 113
		node, -- 113
		x + 17, -- 113
		0, -- 113
		8, -- 113
		lowerEdge, -- 113
		4282345073 -- 113
	) -- 113
	____exports.box( -- 114
		node, -- 114
		x + 17, -- 114
		upperEdge, -- 114
		8, -- 114
		upperHeight, -- 114
		4282345073 -- 114
	) -- 114
	for ____, edge in ipairs({lowerEdge - 9, upperEdge}) do -- 117
		____exports.box( -- 118
			node, -- 118
			x - 29, -- 118
			edge, -- 118
			58, -- 118
			9, -- 118
			4294106304 -- 118
		) -- 118
		do -- 118
			local stripe = -2 -- 119
			while stripe <= 2 do -- 119
				local stripeX = x + stripe * 12 -- 120
				____exports.poly(node, {{stripeX - 5, edge}, {stripeX + 1, edge}, {stripeX + 7, edge + 9}, {stripeX + 1, edge + 9}}, 4292772441) -- 121
				stripe = stripe + 1 -- 119
			end -- 119
		end -- 119
	end -- 119
	____exports.box( -- 127
		node, -- 127
		x - 29, -- 127
		lowerEdge - 13, -- 127
		58, -- 127
		4, -- 127
		4281621350 -- 127
	) -- 127
	____exports.box( -- 128
		node, -- 128
		x - 29, -- 128
		upperEdge + 9, -- 128
		58, -- 128
		4, -- 128
		4281621350 -- 128
	) -- 128
	do -- 128
		local y = 20 -- 129
		while y <= 540 do -- 129
			if y < lowerEdge - 20 or y > upperEdge + 20 then -- 129
				____exports.line( -- 130
					node, -- 130
					x - 9, -- 130
					y, -- 130
					x + 10, -- 130
					y, -- 130
					1, -- 130
					4282476919 -- 130
				) -- 130
			end -- 130
			y = y + 30 -- 129
		end -- 129
	end -- 129
	do -- 129
		local y = lowerEdge + 18 -- 133
		while y <= upperEdge - 18 do -- 133
			____exports.line( -- 134
				node, -- 134
				x, -- 134
				y, -- 134
				x, -- 134
				y + 5, -- 134
				0.8, -- 134
				1157627903 -- 134
			) -- 134
			y = y + 18 -- 133
		end -- 133
	end -- 133
	local direction = (opening.vy or 1) >= 0 and 1 or -1 -- 136
	for ____, offset in ipairs({-7, 7}) do -- 137
		local y = opening.center + offset -- 138
		____exports.line( -- 139
			node, -- 139
			x - 5, -- 139
			y - direction * 3, -- 139
			x, -- 139
			y + direction * 2, -- 139
			1.1, -- 139
			2868901080 -- 139
		) -- 139
		____exports.line( -- 140
			node, -- 140
			x, -- 140
			y + direction * 2, -- 140
			x + 5, -- 140
			y - direction * 3, -- 140
			1.1, -- 140
			2868901080 -- 140
		) -- 140
	end -- 140
	local pulse = 0.5 + 0.5 * math.sin(time * 3) -- 142
	for ____, y in ipairs({lowerEdge + 4, upperEdge - 4}) do -- 143
		____exports.dot( -- 144
			node, -- 144
			x, -- 144
			y, -- 144
			4 + pulse * 2, -- 144
			872408232 -- 144
		) -- 144
		____exports.dot( -- 145
			node, -- 145
			x, -- 145
			y, -- 145
			2.4, -- 145
			4294954106 -- 145
		) -- 145
	end -- 145
end -- 103
function ____exports.plane(node, x, y, angle, time, scale) -- 149
	if scale == nil then -- 149
		scale = 1 -- 149
	end -- 149
	local radians = angle * math.pi / 180 -- 150
	local cosine = math.cos(radians) -- 151
	local sine = math.sin(radians) -- 152
	local function toWorld(localX, localY) -- 154
		return Vec2(x + (localX * cosine - localY * sine) * scale, y + (localX * sine + localY * cosine) * scale) -- 155
	end -- 154
	local function shape(points, color) -- 157
		local vertices = {} -- 158
		for ____, ____value in ipairs(points) do -- 159
			local localX = ____value[1] -- 159
			local localY = ____value[2] -- 159
			vertices[#vertices + 1] = toWorld(localX, localY) -- 159
		end -- 159
		node:drawPolygon( -- 160
			vertices, -- 160
			Color(color) -- 160
		) -- 160
	end -- 157
	shape({{-11, 3}, {-21, 21}, {-11, 21}, {8, 4}}, 4291781446) -- 164
	shape({{-13, 4}, {-32, 13}, {-33, 5}, {-26, -2}}, 4293291335) -- 165
	shape({ -- 166
		{-31, 2}, -- 166
		{-16, 8}, -- 166
		{13, 7}, -- 166
		{26, 1}, -- 166
		{21, -5}, -- 166
		{-18, -6} -- 166
	}, 4281752683) -- 166
	shape({ -- 167
		{-32, 4}, -- 167
		{-14, 11}, -- 167
		{12, 10}, -- 167
		{26, 4}, -- 167
		{21, -2}, -- 167
		{-18, -3} -- 167
	}, 4294964959) -- 167
	shape({{-10, 1}, {-21, -21}, {-9, -21}, {12, 1}}, 4293820497) -- 168
	shape({{-18, -17}, {-11, -17}, {-10, -20}, {-20, -20}}, 4294964959) -- 169
	shape({{-1, 10}, {4, 16}, {13, 14}, {16, 9}}, 4281753200) -- 170
	shape({{4, 13}, {7, 15}, {12, 13}, {13, 11}}, 4288600546) -- 171
	shape({{-25, 6}, {-31, 15}, {-25, 15}, {-18, 8}}, 4293360467) -- 172
	node:drawDot( -- 173
		toWorld(22, 4), -- 173
		3.2 * scale, -- 173
		Color(4293754961) -- 173
	) -- 173
	local bladeHeight = 10 + math.sin(time * 65) * 6 -- 175
	node:drawSegment( -- 176
		toWorld(27, -bladeHeight), -- 176
		toWorld(27, bladeHeight), -- 176
		1.6 * scale, -- 176
		Color(4282607481) -- 176
	) -- 176
	node:drawDot( -- 177
		toWorld(27, 3), -- 177
		2 * scale, -- 177
		Color(4294960056) -- 177
	) -- 177
end -- 149
return ____exports -- 149