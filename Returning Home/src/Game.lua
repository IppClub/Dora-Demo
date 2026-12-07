-- [ts]: Game.ts
local ____lualib = require("lualib_bundle") -- 1
local __TS__Class = ____lualib.__TS__Class -- 1
local Error = ____lualib.Error -- 1
local RangeError = ____lualib.RangeError -- 1
local ReferenceError = ____lualib.ReferenceError -- 1
local SyntaxError = ____lualib.SyntaxError -- 1
local TypeError = ____lualib.TypeError -- 1
local URIError = ____lualib.URIError -- 1
local __TS__New = ____lualib.__TS__New -- 1
local __TS__ArraySplice = ____lualib.__TS__ArraySplice -- 1
local ____exports = {} -- 1
local ____Dora = require("Dora") -- 1
local App = ____Dora.App -- 2
local Audio = ____Dora.Audio -- 3
local Camera3D = ____Dora.Camera3D -- 7
local Color = ____Dora.Color -- 8
local Color3 = ____Dora.Color3 -- 9
local Content = ____Dora.Content -- 10
local Controller = ____Dora.Controller -- 11
local DirectionalLight3D = ____Dora.DirectionalLight3D -- 12
local Director = ____Dora.Director -- 13
local DrawNode = ____Dora.DrawNode -- 14
local json = ____Dora.json -- 15
local Keyboard = ____Dora.Keyboard -- 16
local Label = ____Dora.Label -- 18
local Model3D = ____Dora.Model3D -- 19
local Node = ____Dora.Node -- 20
local Node3D = ____Dora.Node3D -- 21
local PointLight3D = ____Dora.PointLight3D -- 22
local Size = ____Dora.Size -- 23
local Sprite = ____Dora.Sprite -- 24
local Surface3D = ____Dora.Surface3D -- 25
local Vec2 = ____Dora.Vec2 -- 27
local Vec3 = ____Dora.Vec3 -- 28
local View = ____Dora.View -- 29
local ____Data = require("src.Data") -- 31
local chapters = ____Data.chapters -- 31
local TILE_SIZE = ____Data.TILE_SIZE -- 31
local MODEL = "Assets/Model/" -- 39
local UNITY = "Assets/Unity/Assets/ReturningHome30/" -- 40
local AUDIO = UNITY .. "Audio/" -- 41
local FONT = UNITY .. "Resources/ReturningHome30Chinese.ttf" -- 42
local FULL_FONT = FONT -- 43
local SAVE_FILE = Content.writablePath .. "/returning-home-30-save.json" -- 44
local PLAYER_RADIUS = 0.4 -- 45
local SCREEN_HALF_WIDTH = 0.22 * 0.8 * 0.5 -- 48
local SCREEN_HALF_LENGTH = 1.6 * 0.8 * 0.5 -- 49
local FAST_FOOTSTEP_INTERVAL = 0.5 -- 50
local FAST_HEARING_RADIUS = 5 -- 51
local QUIET_HEARING_RADIUS = 1.3 -- 52
local BELL_HEARING_RADIUS = 9.5 -- 53
local BELL_COOLDOWN = 10 -- 54
local function clamp(value, minimum, maximum) -- 56
	return math.max( -- 56
		minimum, -- 56
		math.min(maximum, value) -- 56
	) -- 56
end -- 56
local function distance(a, b) -- 57
	local x = a.x - b.x -- 58
	local z = a.z - b.z -- 59
	return math.sqrt(x * x + z * z) -- 60
end -- 57
local function normalize(x, z) -- 62
	local length = math.sqrt(x * x + z * z) -- 63
	return length > 0.0001 and ({x = x / length, z = z / length}) or ({x = 0, z = 0}) -- 64
end -- 62
local function drawRing(draw, radius, width, color) -- 66
	local segments = 28 -- 67
	do -- 67
		local index = 0 -- 68
		while index < segments do -- 68
			local first = index * math.pi * 2 / segments -- 69
			local second = (index + 1) * math.pi * 2 / segments -- 70
			draw:drawSegment( -- 71
				Vec2( -- 71
					math.cos(first) * radius, -- 71
					math.sin(first) * radius -- 71
				), -- 71
				Vec2( -- 71
					math.cos(second) * radius, -- 71
					math.sin(second) * radius -- 71
				), -- 71
				width, -- 71
				color -- 71
			) -- 71
			index = index + 1 -- 68
		end -- 68
	end -- 68
end -- 66
local function tileAt(chapter, x, z) -- 74
	local row = math.floor(z / TILE_SIZE + 0.5) -- 75
	local column = math.floor(x / TILE_SIZE + 0.5) -- 76
	if row < 0 or row >= #chapter.map then -- 76
		return "#" -- 77
	end -- 77
	if column < 0 or column >= #chapter.map[row + 1] then -- 77
		return "#" -- 78
	end -- 78
	return string.sub(chapter.map[row + 1], column + 1, column + 1) -- 79
end -- 74
local function blocked(chapter, x, z, padding) -- 81
	if padding == nil then -- 81
		padding = 0 -- 81
	end -- 81
	if tileAt(chapter, x, z) == "#" then -- 81
		return true -- 82
	end -- 82
	local centerRow = math.floor(z / TILE_SIZE + 0.5) -- 83
	local centerColumn = math.floor(x / TILE_SIZE + 0.5) -- 84
	do -- 84
		local row = centerRow - 1 -- 87
		while row <= centerRow + 1 do -- 87
			do -- 87
				if row < 0 or row >= #chapter.map then -- 87
					goto __continue14 -- 88
				end -- 88
				do -- 88
					local column = centerColumn - 1 -- 89
					while column <= centerColumn + 1 do -- 89
						do -- 89
							if column < 0 or column >= #chapter.map[row + 1] then -- 89
								goto __continue17 -- 90
							end -- 90
							if string.sub(chapter.map[row + 1], column + 1, column + 1) ~= "T" then -- 90
								goto __continue17 -- 91
							end -- 91
							if math.abs(x - column * TILE_SIZE) <= SCREEN_HALF_WIDTH + padding and math.abs(z - row * TILE_SIZE) <= SCREEN_HALF_LENGTH + padding then -- 91
								return true -- 95
							end -- 95
						end -- 95
						::__continue17:: -- 95
						column = column + 1 -- 89
					end -- 89
				end -- 89
			end -- 89
			::__continue14:: -- 89
			row = row + 1 -- 87
		end -- 87
	end -- 87
	return false -- 98
end -- 81
____exports.Patrol = __TS__Class() -- 101
local Patrol = ____exports.Patrol -- 101
Patrol.name = "Patrol" -- 101
function Patrol.prototype.____constructor(self, data) -- 124
	self.data = data -- 124
	self.suspicion = 0 -- 102
	self.yaw = 0 -- 104
	self.state = "patrol" -- 105
	self.waypoint = 1 -- 106
	self.challengeSpeed = 1 -- 107
	self.sealAlert = 0 -- 108
	self.pause = 0 -- 109
	self.investigatePoint = {x = 0, z = 0} -- 110
	self.investigateDeadline = 0 -- 111
	self.investigateSearchDuration = 3.2 -- 112
	self.pursuitUntil = 0 -- 114
	self.searchUntil = 0 -- 115
	self.searchTurnTimer = 0 -- 116
	self.searchDirection = 1 -- 117
	self.coneDraw = DrawNode() -- 122
	self.position = {x = data.route[1].x, z = data.route[1].z} -- 125
	self.lastSeen = {x = self.position.x, z = self.position.z} -- 126
	self.root = Node3D() -- 127
	self.root.position = Vec3(self.position.x, 0, self.position.z) -- 128
	local model = Model3D(MODEL .. "guardian.glb") -- 129
	if model ~= nil then -- 129
		model.scale = Vec3(0.82, 0.82, 0.82) -- 131
		self.root:addChild(model) -- 132
	end -- 132
	local width = data.range * math.tan(data.halfAngle * math.pi / 180) * 2 -- 135
	self.cone = Surface3D( -- 136
		self.coneDraw, -- 136
		Size(width, data.range), -- 136
		Size(256, 256) -- 136
	) -- 136
	if self.cone ~= nil then -- 136
		self.cone.position = Vec3(0, 0.035, data.range * 0.5) -- 138
		self.cone.angleX = -90 -- 139
		self.root:addChild(self.cone) -- 140
	end -- 140
	local alert = Label(FONT, 54, true) -- 143
	if alert then -- 143
		alert.text = "!" -- 145
		alert.color3 = Color3(16764740) -- 146
		self.markLabel = alert -- 147
		self.mark = Surface3D( -- 148
			alert, -- 148
			Size(0.5, 0.7), -- 148
			Size(96, 128) -- 148
		) -- 148
		if self.mark then -- 148
			self.mark.position = Vec3(0, 2.1, 0) -- 150
			self.mark.billboard = "YAxis" -- 151
			self.mark.visible = false -- 152
			self.root:addChild(self.mark) -- 153
		end -- 153
	end -- 153
	Director.entry.scene:addChild(self.root) -- 156
end -- 124
function Patrol.prototype.hearFootstep(self, point, elapsed) -- 159
	if self.state == "chase" then -- 159
		return false -- 160
	end -- 160
	self:beginInvestigation(point, elapsed, 2.4, 2.2) -- 161
	self.suspicion = math.max(self.suspicion, 0.08) -- 162
	return true -- 163
end -- 159
function Patrol.prototype.hearBell(self, point, elapsed) -- 166
	if self.state == "chase" or self.suspicion >= 0.6 then -- 166
		return false -- 170
	end -- 170
	self:beginInvestigation(point, elapsed, 5.5, 3.6) -- 171
	self.suspicion = math.max(self.suspicion, 0.12) -- 172
	return true -- 173
end -- 166
function Patrol.prototype.hearDoor(self, point, elapsed) -- 176
	if self.state == "chase" then -- 176
		return false -- 177
	end -- 177
	self:beginInvestigation(point, elapsed, 7, 4.1) -- 178
	self.suspicion = math.max(self.suspicion, 0.18) -- 179
	return true -- 180
end -- 176
function Patrol.prototype.beginInvestigation(self, point, elapsed, travelTime, searchDuration) -- 183
	self.state = "investigate" -- 184
	self.investigatePoint = {x = point.x, z = point.z} -- 185
	self.investigateDeadline = elapsed + travelTime -- 186
	self.investigateSearchDuration = searchDuration -- 187
	self.pause = 0 -- 188
end -- 183
function Patrol.prototype.beginSearch(self, elapsed, duration) -- 191
	self.state = "search" -- 192
	self.searchUntil = elapsed + duration + self.sealAlert * 0.5 -- 193
	self.searchTurnTimer = 0.65 -- 194
	self.searchDirection = -self.searchDirection -- 195
end -- 191
function Patrol.prototype.reset(self) -- 198
	self.suspicion = 0 -- 199
	self.state = "patrol" -- 200
	self.investigateDeadline = 0 -- 201
	self.pursuitUntil = 0 -- 202
	self.searchUntil = 0 -- 203
	self.pause = 0 -- 204
end -- 198
function Patrol.prototype.boostSpeed(self, multiplier) -- 207
	self.challengeSpeed = multiplier -- 208
end -- 207
function Patrol.prototype.setSealAlert(self, sealCount) -- 211
	self.sealAlert = math.max(0, sealCount - 1) -- 212
end -- 211
function Patrol.prototype.update(self, dt, elapsed, player, moving, quiet, protectedPlayer, chapter) -- 215
	local visible = not protectedPlayer and self:canSee(player, chapter) -- 216
	if visible then -- 216
		self.state = "chase" -- 218
		self.lastSeen = {x = player.x, z = player.z} -- 219
		self.pursuitUntil = elapsed + 3 + self.sealAlert * 0.5 -- 220
	elseif self.state == "chase" and elapsed >= self.pursuitUntil then -- 220
		self:beginSearch(elapsed, 3.2) -- 222
	elseif self.state == "investigate" and elapsed >= self.investigateDeadline then -- 222
		self:beginSearch(elapsed, self.investigateSearchDuration) -- 224
	elseif self.state == "search" and elapsed >= self.searchUntil then -- 224
		self.state = "patrol" -- 226
		self.pause = 0.35 -- 227
	end -- 227
	local target -- 230
	local turnRate = 105 -- 231
	local moveScale = 1 -- 232
	if self.state == "chase" then -- 232
		target = self.lastSeen -- 234
		turnRate = 145 -- 235
		moveScale = 1.28 -- 236
	elseif self.state == "investigate" then -- 236
		target = self.investigatePoint -- 238
		turnRate = 125 -- 239
		moveScale = 1.12 -- 240
	elseif self.state == "search" then -- 240
		self.searchTurnTimer = self.searchTurnTimer - dt -- 242
		if self.searchTurnTimer <= 0 then -- 242
			self.searchTurnTimer = self.searchTurnTimer + 0.75 -- 244
			self.searchDirection = -self.searchDirection -- 245
		end -- 245
		self.yaw = self.yaw + self.searchDirection * 62 * dt -- 247
	elseif self.pause > 0 then -- 247
		self.pause = self.pause - dt -- 249
	else -- 249
		target = self.data.route[self.waypoint + 1] -- 251
	end -- 251
	if target then -- 251
		local direction = normalize(target.x - self.position.x, target.z - self.position.z) -- 255
		local desired = math.atan(direction.x, direction.z) * 180 / math.pi -- 256
		local difference = (desired - self.yaw + 540) % 360 - 180 -- 257
		difference = clamp(difference, -turnRate * dt, turnRate * dt) -- 258
		self.yaw = self.yaw + difference -- 259
		if self.pause <= 0 and math.abs(difference) < 32 then -- 259
			local remaining = distance(self.position, target) -- 261
			local speed = self.data.speed * self.challengeSpeed * (1 + self.sealAlert * 0.06) * moveScale -- 262
			local step = math.min(speed * dt, remaining) -- 263
			local nextX = self.position.x + direction.x * step -- 264
			local nextZ = self.position.z + direction.z * step -- 265
			if not blocked(chapter, nextX, self.position.z, 0.28) then -- 265
				self.position.x = nextX -- 266
			end -- 266
			if not blocked(chapter, self.position.x, nextZ, 0.28) then -- 266
				self.position.z = nextZ -- 267
			end -- 267
			if distance(self.position, target) < 0.2 then -- 267
				if self.state == "investigate" then -- 267
					self:beginSearch(elapsed, self.investigateSearchDuration) -- 269
				elseif self.state == "chase" and not visible then -- 269
					self:beginSearch(elapsed, 3.2) -- 270
				elseif self.state == "patrol" then -- 270
					self.waypoint = (self.waypoint + 1) % #self.data.route -- 272
					self.pause = 0.65 -- 273
				end -- 273
			end -- 273
		end -- 273
	end -- 273
	local exposure = quiet and 0.75 or (moving and 1.25 or 1) -- 279
	self.suspicion = clamp(self.suspicion + dt * (visible and exposure / self.data.noticeSeconds or -0.35), 0, 1) -- 280
	self.root.position = Vec3(self.position.x, 0, self.position.z) -- 281
	self.root.angleY = self.yaw -- 282
	self:updateCone(chapter) -- 283
	if self.mark then -- 283
		self.mark.visible = self.state ~= "patrol" or self.suspicion > 0.05 -- 285
		self.mark.scale = Vec3(1 + self.suspicion * 0.35, 1 + self.suspicion * 0.35, 1) -- 286
	end -- 286
	if self.markLabel then -- 286
		self.markLabel.text = self.state == "chase" and "!" or "?" -- 289
		self.markLabel.color3 = self.state == "chase" and Color3(16730429) or Color3(16764740) -- 290
	end -- 290
	return self.suspicion >= 1 -- 292
end -- 215
function Patrol.prototype.updateCone(self, chapter) -- 295
	local range = self.data.range -- 296
	local fullWidth = self.data.range * math.tan(self.data.halfAngle * math.pi / 180) * 2 -- 297
	local points = {Vec2(0, 128)} -- 298
	local rayCount = 32 -- 299
	do -- 299
		local index = 0 -- 300
		while index <= rayCount do -- 300
			local relative = -self.data.halfAngle + self.data.halfAngle * 2 * index / rayCount -- 301
			local relativeRadians = relative * math.pi / 180 -- 302
			local worldRadians = (self.yaw + relative) * math.pi / 180 -- 303
			local rayX = math.sin(worldRadians) -- 304
			local rayZ = math.cos(worldRadians) -- 305
			local clear = 0 -- 306
			local blockedAt = range -- 307
			local step = TILE_SIZE / 16 -- 308
			do -- 308
				local distanceAlongRay = step -- 309
				while distanceAlongRay <= range do -- 309
					if blocked(chapter, self.position.x + rayX * distanceAlongRay, self.position.z + rayZ * distanceAlongRay) then -- 309
						blockedAt = distanceAlongRay -- 311
						break -- 312
					end -- 312
					clear = distanceAlongRay -- 314
					distanceAlongRay = distanceAlongRay + step -- 309
				end -- 309
			end -- 309
			if blockedAt < range then -- 309
				do -- 309
					local refine = 0 -- 317
					while refine < 5 do -- 317
						local middle = (clear + blockedAt) * 0.5 -- 318
						if blocked(chapter, self.position.x + rayX * middle, self.position.z + rayZ * middle) then -- 318
							blockedAt = middle -- 319
						else -- 319
							clear = middle -- 320
						end -- 320
						refine = refine + 1 -- 317
					end -- 317
				end -- 317
			else -- 317
				clear = range -- 322
			end -- 322
			local localX = math.sin(relativeRadians) * clear -- 323
			local localZ = math.cos(relativeRadians) * clear -- 324
			points[#points + 1] = Vec2(-localX / fullWidth * 256, 128 - localZ / self.data.range * 256) -- 325
			index = index + 1 -- 300
		end -- 300
	end -- 300
	self.coneDraw:clear() -- 327
	self.coneDraw:drawPolygon( -- 328
		points, -- 328
		Color(1224192824) -- 328
	) -- 328
end -- 295
function Patrol.prototype.canSee(self, player, chapter) -- 331
	local dx = player.x - self.position.x -- 332
	local dz = player.z - self.position.z -- 333
	local range = self.data.range -- 334
	local length = math.sqrt(dx * dx + dz * dz) -- 335
	if length > range or length < 0.001 then -- 335
		return false -- 336
	end -- 336
	local forwardX = math.sin(self.yaw * math.pi / 180) -- 337
	local forwardZ = math.cos(self.yaw * math.pi / 180) -- 338
	local cosine = (forwardX * dx + forwardZ * dz) / length -- 339
	if cosine < math.cos(self.data.halfAngle * math.pi / 180) then -- 339
		return false -- 340
	end -- 340
	local samples = math.max( -- 341
		2, -- 341
		math.ceil(length / 0.25) -- 341
	) -- 341
	do -- 341
		local i = 1 -- 342
		while i < samples do -- 342
			local t = i / samples -- 343
			if blocked(chapter, self.position.x + dx * t, self.position.z + dz * t) then -- 343
				return false -- 344
			end -- 344
			i = i + 1 -- 342
		end -- 342
	end -- 342
	return true -- 346
end -- 331
____exports.ReturningHomeGame = __TS__Class() -- 350
local ReturningHomeGame = ____exports.ReturningHomeGame -- 350
ReturningHomeGame.name = "ReturningHomeGame" -- 350
function ReturningHomeGame.prototype.____constructor(self, previewChapter) -- 415
	self.phase = "menu" -- 351
	self.mode = "story" -- 352
	self.chapterIndex = 0 -- 353
	self.chapter = chapters[1] -- 354
	self.elapsed = 0 -- 355
	self.bellCooldown = 0 -- 356
	self.footstepCooldown = 0 -- 357
	self.safeUntil = 0 -- 358
	self.lives = 3 -- 359
	self.mistakes = 0 -- 360
	self.sealCount = 0 -- 361
	self.coinCount = 0 -- 362
	self.alert = 0 -- 363
	self.quiet = false -- 364
	self.sound = true -- 365
	self.player = {x = 2, z = 2} -- 366
	self.checkpoint = {x = 2, z = 2} -- 367
	self.inSanctuary = false -- 368
	self.guards = {} -- 372
	self.pickups = {} -- 373
	self.exit = {x = 0, z = 0} -- 374
	self.camera = Camera3D() -- 375
	self.ui = Node() -- 376
	self.hud = Node() -- 377
	self.overlay = Node() -- 378
	self.minimap = DrawNode() -- 379
	self.minimapOpen = false -- 380
	self.chrome = DrawNode() -- 381
	self.alertMeter = DrawNode() -- 382
	self.status = self:text("", 21) -- 383
	self.objective = self:text("", 18) -- 384
	self.hint = self:plainText("", 19) -- 385
	self.alertText = self:text("", 18) -- 386
	self.modeText = self:plainText("", 18) -- 387
	self.hintText = "WASD / 方向移动 · Shift轻步 · Space响铃 · Esc暂停" -- 388
	self.hintUntil = 0 -- 389
	self.touchMove = {x = 0, z = 0} -- 390
	self.joystickKnob = DrawNode() -- 391
	self.joystickCenter = Vec2.zero -- 392
	self.joystickActive = false -- 393
	self.playerYaw = 0 -- 394
	self.lastWalking = false -- 397
	self.playerMoving = false -- 398
	self.footstepWaveDraw = DrawNode() -- 399
	self.footstepWaveUntil = 0 -- 401
	self.bellMarkerDraw = DrawNode() -- 403
	self.bellMarkerUntil = 0 -- 405
	self.save = {unlocked = 0, stars = {0, 0, 0}, best = {0, 0, 0}, sound = true} -- 406
	self.ambience = 0 -- 407
	self.challengeSeed = 0 -- 408
	self.uiWidth = 1280 -- 409
	self.uiHeight = 720 -- 410
	self.uiCompact = false -- 411
	self.resultTitle = "" -- 412
	self.resultBody = "" -- 413
	self:loadSave() -- 416
	self.sound = self.save.sound -- 417
	Director:clearCamera() -- 418
	Director.entry.scene:removeAllChildren() -- 419
	Director.ui:removeAllChildren() -- 420
	Director.clearColor = Color(4278653199) -- 421
	View.fieldOfView = 48 -- 422
	View.nearPlaneDistance = 0.1 -- 423
	View.farPlaneDistance = 150 -- 424
	Director.entry.shadowMapSize = 2048 -- 425
	Director:pushCamera(self.camera) -- 426
	Director.ui:addChild(self.ui) -- 427
	self.ui:addChild(self.hud) -- 428
	self.ui:addChild(self.overlay) -- 429
	self:rebuildHud() -- 430
	self:installInput() -- 431
	self.ui:onAppChange(function(setting) -- 432
		if setting ~= "Size" then -- 432
			return -- 433
		end -- 433
		self:rebuildHud() -- 434
		if self.phase == "menu" then -- 434
			self:renderMenu() -- 435
		elseif self.phase ~= "playing" then -- 435
			self:renderResult() -- 436
		end -- 436
	end) -- 432
	if self.sound then -- 432
		self.ambience = Audio:play(AUDIO .. "ambience.wav", true) -- 438
	end -- 438
	self:showMenu() -- 439
	if previewChapter ~= nil then -- 439
		self:startChapter(previewChapter, "story") -- 441
	end -- 441
	self.ui:schedule(function(dt) -- 443
		self:update(dt) -- 444
		return false -- 445
	end) -- 443
end -- 415
function ReturningHomeGame.prototype.text(self, value, size) -- 449
	local label = Label(FONT, size, true) -- 450
	if not label then -- 450
		error( -- 451
			__TS__New(Error, "归灯中文字体错误"), -- 451
			0 -- 451
		) -- 451
	end -- 451
	label.text = value -- 452
	label.color3 = Color3(16774876) -- 453
	label.outlineColor = Color(3491045400) -- 454
	label.outlineWidth = 0.18 -- 455
	return label -- 456
end -- 449
function ReturningHomeGame.prototype.plainText(self, value, size) -- 459
	local label = Label(FULL_FONT, size, true) -- 460
	if not label then -- 460
		error( -- 461
			__TS__New(Error, "中文字体错误"), -- 461
			0 -- 461
		) -- 461
	end -- 461
	label.text = value -- 462
	label.color3 = Color3(16774876) -- 463
	label.outlineColor = Color(3222609944) -- 464
	label.outlineWidth = 0.12 -- 465
	return label -- 466
end -- 459
function ReturningHomeGame.prototype.makeHud(self) -- 469
	local width = self.uiWidth -- 470
	local height = self.uiHeight -- 471
	local compact = self.uiCompact -- 472
	local edge = compact and 16 or 24 -- 473
	local contentInset = compact and 12 or 16 -- 474
	local rightWidth = compact and 218 or 248 -- 475
	local leftWidth = width - rightWidth - edge * 2 - contentInset -- 476
	local ink = Color(3993971492) -- 477
	local gold = Color(4291998308) -- 478
	self.chrome:drawPolygon( -- 479
		{ -- 479
			Vec2(-width * 0.5 + edge, height * 0.5 - 138), -- 479
			Vec2(-width * 0.5 + edge, height * 0.5 - edge), -- 479
			Vec2(width * 0.5 - edge, height * 0.5 - edge), -- 479
			Vec2(width * 0.5 - edge, height * 0.5 - 138) -- 479
		}, -- 479
		ink, -- 479
		2, -- 479
		gold -- 479
	) -- 479
	self.chrome:drawPolygon( -- 480
		{ -- 480
			Vec2(-width * 0.5 + edge, height * 0.5 - 184), -- 480
			Vec2(-width * 0.5 + edge, height * 0.5 - 148), -- 480
			Vec2(width * 0.5 - edge, height * 0.5 - 148), -- 480
			Vec2(width * 0.5 - edge, height * 0.5 - 184) -- 480
		}, -- 480
		ink, -- 480
		1, -- 480
		Color(2856610653) -- 480
	) -- 480
	self.hud:addChild(self.chrome) -- 481
	self.status.textWidth = math.max( -- 482
		220, -- 482
		math.min(310, leftWidth - 30) -- 482
	) -- 482
	self.status.alignment = "Left" -- 483
	self.status.lineGap = 4 -- 484
	self.status.position = Vec2(-width * 0.5 + edge + contentInset + self.status.textWidth * 0.5, height * 0.5 - 58) -- 485
	self.objective.textWidth = math.max( -- 486
		240, -- 486
		math.min(430, leftWidth - 30) -- 486
	) -- 486
	self.objective.alignment = "Left" -- 487
	self.objective.position = Vec2(-width * 0.5 + edge + contentInset + self.objective.textWidth * 0.5, height * 0.5 - 112) -- 488
	self.hint.position = Vec2(0, height * 0.5 - 210) -- 489
	self.alertText.position = Vec2(0, height * 0.5 - 168) -- 490
	self.modeText.position = Vec2(compact and -20 or 70, height * 0.5 - 72) -- 493
	self.alertMeter.position = Vec2(0, height * 0.5 - 168) -- 494
	self.hud:addChild(self.alertMeter) -- 495
	self.hud:addChild(self.status) -- 496
	self.hud:addChild(self.objective) -- 497
	self.hud:addChild(self.hint) -- 498
	self.hud:addChild(self.alertText) -- 499
	self.hud:addChild(self.modeText) -- 500
	self.minimap.position = Vec2(width * 0.5 - edge - 56, height * 0.5 - 230) -- 503
	self.minimap.scaleX = compact and 0.62 or 0.72 -- 504
	self.minimap.scaleY = compact and 0.62 or 0.72 -- 505
	self.minimap.visible = self.minimapOpen -- 506
	self.hud:addChild(self.minimap) -- 507
end -- 469
function ReturningHomeGame.prototype.makeTouchControls(self) -- 510
	local width = self.uiWidth -- 511
	local height = self.uiHeight -- 512
	local compact = self.uiCompact -- 513
	local edge = compact and 16 or 24 -- 514
	local contentInset = compact and 12 or 16 -- 515
	local pad = Node() -- 516
	pad.size = Size( -- 520
		math.min(512, width * 0.55), -- 520
		math.min(512, height * 0.55) -- 520
	) -- 520
	pad.anchor = Vec2.zero -- 521
	pad.position = Vec2(-width * 0.5, -height * 0.5) -- 524
	pad.swallowTouches = true -- 525
	local padCenter = Vec2(compact and 96 or 108, compact and 92 or 80) -- 526
	self.joystickCenter = padCenter -- 527
	local base = DrawNode() -- 528
	base:drawPolygon( -- 529
		{ -- 529
			Vec2(0, 76), -- 529
			Vec2(76, 0), -- 529
			Vec2(0, -76), -- 529
			Vec2(-76, 0) -- 529
		}, -- 529
		Color(3492236353), -- 529
		2, -- 529
		Color(4291998308) -- 529
	) -- 529
	base.position = padCenter -- 530
	pad:addChild(base) -- 531
	self.joystickKnob:drawPolygon( -- 532
		{ -- 532
			Vec2(-28, -28), -- 532
			Vec2(-28, 28), -- 532
			Vec2(28, 28), -- 532
			Vec2(28, -28) -- 532
		}, -- 532
		Color(4293846727) -- 532
	) -- 532
	local moveLabel = self:text("移", 24) -- 533
	moveLabel.color3 = Color3(4215627) -- 534
	moveLabel.outlineWidth = 0 -- 535
	self.joystickKnob:addChild(moveLabel) -- 536
	self.joystickKnob.position = padCenter -- 537
	pad:addChild(self.joystickKnob) -- 538
	pad:onTapFilter(function(touch) -- 539
		local offset = touch.location:sub(padCenter) -- 540
		if offset.length > 88 then -- 540
			touch.enabled = false -- 541
		else -- 541
			self.joystickActive = true -- 542
		end -- 542
	end) -- 539
	pad:onTapBegan(function(touch) -- 544
		if self.joystickActive then -- 544
			self:updatePad( -- 545
				touch.location:sub(padCenter), -- 545
				padCenter -- 545
			) -- 545
		end -- 545
	end) -- 544
	pad:onTapMoved(function(touch) -- 547
		if self.joystickActive then -- 547
			self:updatePad( -- 548
				touch.location:sub(padCenter), -- 548
				padCenter -- 548
			) -- 548
		end -- 548
	end) -- 547
	pad:onTapEnded(function() -- 550
		self.joystickActive = false -- 551
		self:releasePad() -- 552
	end) -- 550
	pad:onExit(function() -- 554
		self.joystickActive = false -- 555
		self:releasePad() -- 556
	end) -- 554
	self.hud:addChild(pad) -- 558
	local actionWidth = compact and 156 or 180 -- 559
	local actionX = width * 0.5 - edge - actionWidth * 0.5 -- 560
	self.quietButtonLabel = self:button( -- 561
		"轻步：未开\n点击放轻", -- 561
		actionX, -- 561
		-height * 0.5 + 200, -- 561
		function() return self:toggleQuiet() end, -- 561
		actionWidth, -- 561
		76, -- 561
		Color(3995159616) -- 561
	) -- 561
	self.bellButtonLabel = self:button( -- 562
		"响铃\n引开纸人", -- 562
		actionX, -- 562
		-height * 0.5 + 116, -- 562
		function() return self:ringBell() end, -- 562
		actionWidth, -- 562
		76, -- 562
		Color(4003867682) -- 562
	) -- 562
	self:button( -- 563
		"舆图", -- 563
		width * 0.5 - edge - contentInset - 164, -- 563
		height * 0.5 - 76, -- 563
		function() -- 563
			self.minimapOpen = not self.minimapOpen -- 564
			self.minimap.visible = self.minimapOpen -- 565
		end, -- 563
		104, -- 566
		72, -- 566
		Color(3709287475) -- 566
	) -- 566
	self:button( -- 567
		"暂停", -- 567
		width * 0.5 - edge - contentInset - 52, -- 567
		height * 0.5 - 76, -- 567
		function() return self:pause() end, -- 567
		104, -- 567
		72, -- 567
		Color(3709287475) -- 567
	) -- 567
	self.quietButtonLabel.text = self.quiet and "轻步：已开\n点击恢复" or "轻步：未开\n点击放轻" -- 568
	self.bellButtonLabel.text = self.bellCooldown <= 0 and "响铃\n引开纸人" or ("响铃\n" .. tostring(math.ceil(self.bellCooldown))) .. " 秒" -- 569
end -- 510
function ReturningHomeGame.prototype.rebuildHud(self) -- 572
	self.joystickActive = false -- 576
	self.touchMove = {x = 0, z = 0} -- 577
	local viewport = App.visualSize -- 578
	local pixelWidth = viewport.width * App.devicePixelRatio -- 579
	local pixelHeight = viewport.height * App.devicePixelRatio -- 580
	local scale = clamp( -- 581
		math.min(pixelWidth / 1280, pixelHeight / 720), -- 581
		0.6, -- 581
		1 -- 581
	) -- 581
	self.uiWidth = math.max(1, pixelWidth / scale) -- 582
	self.uiHeight = math.max(1, pixelHeight / scale) -- 583
	self.uiCompact = self.uiHeight > self.uiWidth * 1.05 -- 584
	self.hud.scaleX = scale -- 585
	self.hud.scaleY = scale -- 586
	self.overlay.scaleX = scale -- 587
	self.overlay.scaleY = scale -- 588
	self.hud:removeAllChildren() -- 589
	self.chrome = DrawNode() -- 590
	self.alertMeter = DrawNode() -- 591
	self.minimap = DrawNode() -- 592
	self.joystickKnob = DrawNode() -- 593
	self.status = self:text("", self.uiCompact and 18 or 21) -- 594
	self.objective = self:text("", self.uiCompact and 16 or 18) -- 595
	self.hint = self:plainText("", self.uiCompact and 16 or 19) -- 596
	self.alertText = self:text("", self.uiCompact and 16 or 18) -- 597
	self.modeText = self:plainText("", self.uiCompact and 15 or 18) -- 598
	self:makeHud() -- 599
	self:makeTouchControls() -- 600
	self.hud.visible = self.phase == "playing" -- 601
	if self.phase == "playing" then -- 601
		self:refreshHud() -- 602
	end -- 602
end -- 572
function ReturningHomeGame.prototype.updatePad(self, location, center) -- 605
	if center == nil then -- 605
		center = Vec2.zero -- 605
	end -- 605
	local length = math.sqrt(location.x * location.x + location.y * location.y) -- 606
	local scale = length > 64 and 64 / length or 1 -- 607
	local x = location.x * scale -- 608
	local y = location.y * scale -- 609
	self.touchMove = length < 8 and ({x = 0, z = 0}) or ({x = x / 64, z = y / 64}) -- 610
	self.joystickKnob.position = Vec2(center.x + x, center.y + y) -- 611
end -- 605
function ReturningHomeGame.prototype.releasePad(self) -- 614
	self.touchMove = {x = 0, z = 0} -- 615
	self.joystickKnob.position = self.joystickCenter -- 616
end -- 614
function ReturningHomeGame.prototype.forcePlayerIdle(self) -- 619
	self.joystickActive = false -- 620
	self:releasePad() -- 621
	self.lastWalking = false -- 622
	self.playerMoving = false -- 623
	if self.idleModel then -- 623
		self.idleModel.visible = true -- 624
	end -- 624
	if self.walkModel then -- 624
		self.walkModel.visible = false -- 625
	end -- 625
end -- 619
function ReturningHomeGame.prototype.button(self, title, x, y, action, width, height, fill) -- 628
	if width == nil then -- 628
		width = 92 -- 628
	end -- 628
	if height == nil then -- 628
		height = 58 -- 628
	end -- 628
	if fill == nil then -- 628
		fill = Color(2955564102) -- 628
	end -- 628
	local node = Node() -- 629
	node.size = Size(width, height) -- 630
	node.anchor = Vec2.zero -- 631
	node.position = Vec2(x - width * 0.5, y - height * 0.5) -- 632
	node.touchEnabled = true -- 633
	node.swallowTouches = true -- 634
	local center = Vec2(width * 0.5, height * 0.5) -- 635
	local shape = DrawNode() -- 636
	shape:drawPolygon( -- 637
		{ -- 637
			Vec2(-width * 0.5, -height * 0.5), -- 637
			Vec2(-width * 0.5, height * 0.5), -- 637
			Vec2(width * 0.5, height * 0.5), -- 637
			Vec2(width * 0.5, -height * 0.5) -- 637
		}, -- 637
		fill, -- 637
		2, -- 637
		Color(4291998308) -- 637
	) -- 637
	shape.position = center -- 638
	node:addChild(shape) -- 639
	local label = self:text(title, 19) -- 640
	label.position = center -- 641
	node:addChild(label) -- 642
	node:onTapped(action) -- 643
	self.hud:addChild(node) -- 644
	return label -- 645
end -- 628
function ReturningHomeGame.prototype.overlayButton(self, title, x, y, action, width, height, fill) -- 648
	if width == nil then -- 648
		width = 210 -- 648
	end -- 648
	if height == nil then -- 648
		height = 56 -- 648
	end -- 648
	if fill == nil then -- 648
		fill = Color(3709287475) -- 648
	end -- 648
	local node = Node() -- 649
	node.size = Size(width, height) -- 650
	node.anchor = Vec2.zero -- 651
	node.position = Vec2(x - width * 0.5, y - height * 0.5) -- 652
	node.touchEnabled = true -- 653
	node.swallowTouches = true -- 654
	local center = Vec2(width * 0.5, height * 0.5) -- 655
	local shape = DrawNode() -- 656
	shape:drawPolygon( -- 657
		{ -- 657
			Vec2(-width * 0.5, -height * 0.5), -- 657
			Vec2(-width * 0.5, height * 0.5), -- 657
			Vec2(width * 0.5, height * 0.5), -- 657
			Vec2(width * 0.5, -height * 0.5) -- 657
		}, -- 657
		fill, -- 657
		2, -- 657
		Color(4291998308) -- 657
	) -- 657
	shape.position = center -- 658
	node:addChild(shape) -- 659
	local label = self:text(title, self.uiCompact and 17 or 19) -- 660
	label.position = center -- 661
	node:addChild(label) -- 662
	node:onTapped(action) -- 663
	self.overlay:addChild(node) -- 664
end -- 648
function ReturningHomeGame.prototype.installInput(self) -- 667
	self.ui:onKeyDown(function(key) -- 668
		if key == "Escape" then -- 668
			if self.phase == "playing" then -- 668
				self:pause() -- 670
			elseif self.phase == "paused" then -- 670
				self:resume() -- 671
			elseif self.phase ~= "menu" then -- 671
				self:showMenu() -- 672
			end -- 672
			return -- 673
		end -- 673
		if self.phase == "menu" then -- 673
			if key == "1" then -- 673
				self:startChapter(0, "story") -- 676
			elseif key == "2" then -- 676
				self:startChapter(1, "story") -- 677
			elseif key == "3" then -- 677
				self:startChapter(2, "story") -- 678
			elseif key == "C" then -- 678
				self:startChapter(self.save.unlocked, "story") -- 679
			elseif key == "D" then -- 679
				self:startDaily() -- 680
			elseif key == "4" then -- 680
				self:startChapter(self.save.unlocked, "endurance") -- 681
			elseif key == "5" then -- 681
				self:startChapter(self.save.unlocked, "collector") -- 682
			end -- 682
			return -- 683
		end -- 683
		if self.phase == "playing" then -- 683
			if key == "LShift" or key == "RShift" then -- 683
				self:toggleQuiet() -- 686
			elseif key == "Space" then -- 686
				self:ringBell() -- 687
			elseif key == "M" then -- 687
				self:tell("右下角舆图：金=灯印/铜钱，青=安全灯，朱=出口", 4) -- 688
			elseif key == "O" then -- 688
				self:toggleSound() -- 689
			end -- 689
		elseif self.phase == "victory" then -- 689
			if key == "Return" or key == "Space" then -- 689
				self:nextChapter() -- 691
			end -- 691
		elseif self.phase == "defeat" then -- 691
			if key == "Return" or key == "Space" then -- 691
				self:startChapter(self.chapterIndex, self.mode) -- 693
			end -- 693
		elseif self.phase == "ending" then -- 693
			if key == "Return" or key == "Space" then -- 693
				self:showMenu() -- 695
			end -- 695
		end -- 695
	end) -- 668
	self.ui:onButtonDown(function(_controllerId, button) -- 698
		if button == "leftshoulder" then -- 698
			self:toggleQuiet() -- 699
		elseif button == "a" then -- 699
			self:ringBell() -- 700
		elseif button == "start" then -- 700
			if self.phase == "playing" then -- 700
				self:pause() -- 702
			elseif self.phase == "paused" then -- 702
				self:resume() -- 703
			end -- 703
		end -- 703
	end) -- 698
end -- 667
function ReturningHomeGame.prototype.loadSave(self) -- 708
	if not Content:exist(SAVE_FILE) then -- 708
		return -- 709
	end -- 709
	local raw = Content:load(SAVE_FILE) -- 710
	local value = json.decode(raw) -- 711
	if value == nil or type(value) ~= "table" then -- 711
		return -- 712
	end -- 712
	local data = value -- 713
	self.save.unlocked = clamp(data.unlocked ~= nil and data.unlocked or 0, 0, 2) -- 714
	self.save.stars = data.stars ~= nil and data.stars or ({0, 0, 0}) -- 715
	self.save.best = data.best ~= nil and data.best or ({0, 0, 0}) -- 716
	self.save.sound = data.sound ~= false -- 717
end -- 708
function ReturningHomeGame.prototype.saveProgress(self) -- 720
	local raw = json.encode(self.save, true) -- 721
	if raw ~= nil then -- 721
		Content:save(SAVE_FILE, raw) -- 722
	end -- 722
end -- 720
function ReturningHomeGame.prototype.showMenu(self) -- 725
	self.phase = "menu" -- 726
	self.resultTitle = "" -- 727
	self.resultBody = "" -- 728
	self.hud.visible = false -- 729
	self.overlay.visible = true -- 730
	self:renderMenu() -- 731
	Director.entry.scene:removeAllChildren() -- 732
	self.camera:lookAt( -- 733
		Vec3(0, 4, 8), -- 733
		Vec3(0, 0, 0) -- 733
	) -- 733
end -- 725
function ReturningHomeGame.prototype.renderMenu(self) -- 736
	self.overlay:removeAllChildren() -- 737
	local width = self.uiWidth -- 738
	local height = self.uiHeight -- 739
	local compact = self.uiCompact -- 740
	local cover = Sprite(UNITY .. "Resources/ReturningHome30Cover.png") -- 741
	if cover ~= nil then -- 741
		local coverScale = math.max(width / cover.width, height / cover.height) -- 743
		cover.scaleX = coverScale -- 744
		cover.scaleY = coverScale -- 745
		cover.opacity = 0.36 -- 746
		cover.color3 = Color3(8763554) -- 747
		self.overlay:addChild(cover) -- 748
	end -- 748
	local titleSize = compact and 40 or 50 -- 750
	local subtitleSize = compact and 18 or 22 -- 751
	local progressSize = compact and 16 or 18 -- 752
	local infoSize = compact and 14 or 17 -- 753
	local authorSize = compact and 16 or 18 -- 754
	local columns = compact and 2 or 4 -- 755
	local gap = compact and 12 or 16 -- 756
	local buttonWidth = math.min(compact and 250 or 230, (width - gap * (columns + 1)) / columns) -- 757
	local buttonHeight = compact and 52 or 58 -- 758
	local rows = math.ceil(8 / columns) -- 759
	local baseTitleY = height * 0.5 - 72 -- 760
	local baseFirstY = height * 0.5 - 222 -- 761
	local baseInfoY = baseFirstY - rows * (buttonHeight + gap) - 8 -- 762
	local baseAuthorY = baseInfoY - (compact and 34 or 30) -- 763
	local groupTop = baseTitleY + titleSize * 0.6 -- 764
	local groupBottom = baseAuthorY - authorSize * (compact and 1.2 or 0.6) -- 765
	local centerOffsetY = -(groupTop + groupBottom) * 0.5 -- 766
	local title = self:text("古宅惊魂 · 归灯", titleSize) -- 768
	title.position = Vec2(0, baseTitleY + centerOffsetY) -- 769
	self.overlay:addChild(title) -- 770
	local subtitle = self:plainText("一位归家人，三枚灯印，九位巡夜纸人", subtitleSize) -- 771
	subtitle.position = Vec2(0, height * 0.5 - 118 + centerOffsetY) -- 772
	self.overlay:addChild(subtitle) -- 773
	local unlock = self:plainText( -- 774
		((("章节进度 " .. tostring(self.save.unlocked + 1)) .. "/3 · 已得星 ") .. tostring(self.save.stars[1] + self.save.stars[2] + self.save.stars[3])) .. "/9", -- 774
		progressSize -- 774
	) -- 774
	unlock.position = Vec2(0, height * 0.5 - 154 + centerOffsetY) -- 775
	self.overlay:addChild(unlock) -- 776
	local entries = { -- 778
		{ -- 779
			title = "第一章 · 门庭夜雨", -- 779
			action = function() return self:startChapter(0, "story") end -- 779
		}, -- 779
		{ -- 780
			title = self.save.unlocked >= 1 and "第二章 · 回廊迷灯" or "第二章 · 尚未解锁", -- 780
			action = function() -- 780
				if self.save.unlocked >= 1 then -- 780
					self:startChapter(1, "story") -- 780
				end -- 780
			end -- 780
		}, -- 780
		{ -- 781
			title = self.save.unlocked >= 2 and "第三章 · 归灯祠堂" or "第三章 · 尚未解锁", -- 781
			action = function() -- 781
				if self.save.unlocked >= 2 then -- 781
					self:startChapter(2, "story") -- 781
				end -- 781
			end -- 781
		}, -- 781
		{ -- 782
			title = "继续章节", -- 782
			action = function() return self:startChapter(self.save.unlocked, "story") end, -- 782
			fill = Color(3995159616) -- 782
		}, -- 782
		{ -- 783
			title = "每日迷局", -- 783
			action = function() return self:startDaily() end -- 783
		}, -- 783
		{ -- 784
			title = "长夜守灯", -- 784
			action = function() return self:startChapter(self.save.unlocked, "endurance") end -- 784
		}, -- 784
		{ -- 785
			title = "搜寻旧物", -- 785
			action = function() return self:startChapter(self.save.unlocked, "collector") end -- 785
		}, -- 785
		{ -- 786
			title = self.sound and "声音：开" or "声音：关", -- 786
			action = function() -- 786
				self:toggleSound() -- 786
				self:renderMenu() -- 786
			end -- 786
		} -- 786
	} -- 786
	local firstY = baseFirstY + centerOffsetY -- 788
	do -- 788
		local index = 0 -- 789
		while index < #entries do -- 789
			local row = math.floor(index / columns) -- 790
			local column = index % columns -- 791
			local count = math.min(columns, #entries - row * columns) -- 792
			local rowWidth = count * buttonWidth + (count - 1) * gap -- 793
			local x = -rowWidth * 0.5 + buttonWidth * 0.5 + column * (buttonWidth + gap) -- 794
			local y = firstY - row * (buttonHeight + gap) -- 795
			local entry = entries[index + 1] -- 796
			self:overlayButton( -- 797
				entry.title, -- 797
				x, -- 797
				y, -- 797
				entry.action, -- 797
				buttonWidth, -- 797
				buttonHeight, -- 797
				entry.fill -- 797
			) -- 797
			index = index + 1 -- 789
		end -- 789
	end -- 789
	local info = self:plainText("点击按钮进入 · 游戏内左边摇杆移动，右边轻步与响铃", infoSize) -- 799
	info.position = Vec2(0, baseInfoY + centerOffsetY) -- 800
	self.overlay:addChild(info) -- 801
	local author = Label("sarasa-mono-sc-regular", authorSize, true) -- 802
	if author == nil then -- 802
		author = self:plainText(compact and "制作 dfer · https://www.dfer.site/\ndf_business[at]qq.com" or "制作 dfer · https://www.dfer.site/ · df_business[at]qq.com", authorSize) -- 804
	else -- 804
		author.text = compact and "作者 dfer · https://www.dfer.site/\ndf_business@qq.com" or "作者 dfer · https://www.dfer.site/ · df_business@qq.com" -- 806
		author.color3 = Color3(16774876) -- 807
		author.outlineColor = Color(3222609944) -- 808
		author.outlineWidth = 0.12 -- 809
	end -- 809
	author.lineGap = 4 -- 811
	author.position = Vec2(0, baseAuthorY + centerOffsetY) -- 812
	self.overlay:addChild(author) -- 813
	local authorLink = Node() -- 814
	local authorWidth = math.min(width - 32, compact and 430 or 620) -- 815
	local authorHeight = compact and 48 or 34 -- 816
	authorLink.size = Size(authorWidth, authorHeight) -- 817
	authorLink.anchor = Vec2.zero -- 818
	authorLink.position = Vec2(-authorWidth * 0.5, baseAuthorY + centerOffsetY - authorHeight * 0.5) -- 819
	authorLink.touchEnabled = true -- 820
	authorLink.swallowTouches = true -- 821
	authorLink:onTapped(function() return App:openURL("https://www.dfer.site/") end) -- 822
	self.overlay:addChild(authorLink) -- 823
end -- 736
function ReturningHomeGame.prototype.startDaily(self) -- 826
	local day = tonumber(os.date("%Y%m%d")) or 1 -- 827
	self.challengeSeed = day -- 828
	self:startChapter(day % #chapters, "daily") -- 829
end -- 826
function ReturningHomeGame.prototype.startChapter(self, index, mode) -- 832
	if mode == "story" and index > self.save.unlocked then -- 832
		self:tell("本章节尚未解锁，先完成前一章。", 3) -- 834
		return -- 835
	end -- 835
	self.chapterIndex = clamp(index, 0, #chapters - 1) -- 837
	self.chapter = chapters[self.chapterIndex + 1] -- 838
	self.mode = mode -- 839
	self.phase = "playing" -- 840
	self.elapsed = 0 -- 841
	self.bellCooldown = 0 -- 842
	self.footstepCooldown = 0 -- 843
	self.footstepWaveUntil = 0 -- 844
	self.bellMarkerUntil = 0 -- 845
	self.safeUntil = 2 -- 846
	self.lives = mode == "story" and 3 or 2 -- 847
	self.mistakes = 0 -- 848
	self.sealCount = 0 -- 849
	self.coinCount = 0 -- 850
	self.alert = 0 -- 851
	self.quiet = false -- 852
	self.minimapOpen = false -- 853
	self.minimap.visible = false -- 854
	if self.quietButtonLabel then -- 854
		self.quietButtonLabel.text = "轻步：未开\n点击放轻" -- 855
	end -- 855
	if self.bellButtonLabel then -- 855
		self.bellButtonLabel.text = "响铃\n引开纸人" -- 856
	end -- 856
	self.inSanctuary = false -- 857
	self.player = {x = self.chapter.spawn.x, z = self.chapter.spawn.z} -- 858
	self.playerYaw = 0 -- 859
	self.checkpoint = {x = self.player.x, z = self.player.z} -- 860
	self.guards = {} -- 861
	self.pickups = {} -- 862
	self.overlay.visible = false -- 863
	self.hud.visible = true -- 864
	self:buildChapter() -- 865
	self:tell(self.chapter.introduction, 7) -- 866
	if mode == "endurance" then -- 866
		self:tell("长夜守灯：青灯暂歇，收齐灯印并坚持九十秒后逃离。", 9) -- 867
	end -- 867
	if mode == "collector" then -- 867
		self:tell("搜寻旧物：铜钱和灯印全部寻回，才能打开朱门。", 9) -- 868
	end -- 868
end -- 832
function ReturningHomeGame.prototype.buildBackdrop(self) -- 871
	Director.entry.scene:removeAllChildren() -- 872
	local light = DirectionalLight3D() -- 873
	light.color = Color3(16767400) -- 874
	light.intensity = 2.3 -- 875
	light.angleX = -55 -- 876
	light.angleY = 25 -- 877
	light.castShadow = true -- 878
	light.shadowSoftness = 2.4 -- 879
	Director.entry.scene:addChild(light) -- 880
	local floor = Model3D(MODEL .. "floor.glb") -- 881
	if floor ~= nil then -- 881
		floor.scale = Vec3(7, 1, 7) -- 883
		Director.entry.scene:addChild(floor) -- 884
	end -- 884
	local lantern = Model3D(MODEL .. "lantern.glb") -- 886
	if lantern ~= nil then -- 886
		lantern.position = Vec3(0, 0, 0) -- 888
		Director.entry.scene:addChild(lantern) -- 889
	end -- 889
	self.camera:lookAt( -- 891
		Vec3(8.5, 8.5, 10.5), -- 891
		Vec3(0, 0.8, 0) -- 891
	) -- 891
end -- 871
function ReturningHomeGame.prototype.buildChapter(self) -- 894
	Director.entry.scene:removeAllChildren() -- 895
	local light = DirectionalLight3D() -- 896
	light.color = Color3(16769197) -- 897
	light.intensity = 0.72 -- 898
	light.angleX = -52 -- 899
	light.angleY = 28 -- 900
	light.castShadow = true -- 901
	light.shadowBias = 0.0015 -- 902
	light.shadowNormalBias = 0.025 -- 903
	light.shadowSoftness = 2.2 -- 904
	Director.entry.scene:addChild(light) -- 905
	local architecture = Model3D(((MODEL .. "chapter-") .. tostring(self.chapterIndex)) .. ".glb") -- 906
	if architecture ~= nil then -- 906
		Director.entry.scene:addChild(architecture) -- 907
	end -- 907
	do -- 907
		local z = 0 -- 909
		while z < #self.chapter.map do -- 909
			local row = self.chapter.map[z + 1] -- 910
			do -- 910
				local x = 0 -- 911
				while x < #row do -- 911
					local tile = string.sub(row, x + 1, x + 1) -- 912
					local worldX = x * TILE_SIZE -- 913
					local worldZ = z * TILE_SIZE -- 914
					if tile == "K" or tile == "C" then -- 914
						local kind = tile == "K" and "seal" or "coin" -- 916
						local model = Model3D((MODEL .. kind) .. ".glb") -- 917
						if model ~= nil then -- 917
							model.position = Vec3(worldX, 0.68, worldZ) -- 919
							Director.entry.scene:addChild(model) -- 920
							local ____self_pickups_0 = self.pickups -- 920
							____self_pickups_0[#____self_pickups_0 + 1] = { -- 921
								kind = kind, -- 921
								x = worldX, -- 921
								z = worldZ, -- 921
								node = model, -- 921
								collected = false -- 921
							} -- 921
						end -- 921
					end -- 921
					if tile == "H" then -- 921
						self:addSanctuary(worldX, worldZ) -- 924
					end -- 924
					if tile == "E" then -- 924
						self.exit = {x = worldX, z = worldZ} -- 926
						local gate = Model3D(MODEL .. "gate.glb") -- 927
						if gate ~= nil then -- 927
							gate.position = Vec3(worldX, 0, worldZ) -- 929
							Director.entry.scene:addChild(gate) -- 930
						end -- 930
					end -- 930
					x = x + 1 -- 911
				end -- 911
			end -- 911
			z = z + 1 -- 909
		end -- 909
	end -- 909
	self.playerRoot = Node3D() -- 936
	self.idleModel = Model3D(MODEL .. "cat-idle.glb") -- 937
	self.walkModel = Model3D(MODEL .. "cat-walk.glb") -- 938
	if self.idleModel ~= nil then -- 938
		self.idleModel.scale = Vec3(0.78, 0.78, 0.78) -- 940
		self.idleModel:play("idle", true) -- 941
		self.playerRoot:addChild(self.idleModel) -- 942
	end -- 942
	if self.walkModel ~= nil then -- 942
		self.walkModel.scale = Vec3(0.78, 0.78, 0.78) -- 945
		self.walkModel:play("walk", true) -- 946
		self.walkModel.visible = false -- 947
		self.playerRoot:addChild(self.walkModel) -- 948
	end -- 948
	self.footstepWaveDraw = DrawNode() -- 950
	self.footstepWave = Surface3D( -- 951
		self.footstepWaveDraw, -- 951
		Size(2.8, 2.8), -- 951
		Size(128, 128) -- 951
	) -- 951
	if self.footstepWave ~= nil then -- 951
		self.footstepWave.position = Vec3(0, 0.04, 0) -- 953
		self.footstepWave.angleX = -90 -- 954
		self.footstepWave.visible = false -- 955
		self.playerRoot:addChild(self.footstepWave) -- 956
	end -- 956
	self.playerRoot.position = Vec3(self.player.x, 0, self.player.z) -- 958
	Director.entry.scene:addChild(self.playerRoot) -- 959
	self.bellMarkerRoot = Node3D() -- 961
	self.bellMarkerDraw = DrawNode() -- 962
	self.bellMarker = Surface3D( -- 963
		self.bellMarkerDraw, -- 963
		Size(3.2, 3.2), -- 963
		Size(128, 128) -- 963
	) -- 963
	if self.bellMarker ~= nil then -- 963
		self.bellMarker.position = Vec3(0, 0.045, 0) -- 965
		self.bellMarker.angleX = -90 -- 966
		self.bellMarker.visible = false -- 967
		self.bellMarkerRoot:addChild(self.bellMarker) -- 968
	end -- 968
	Director.entry.scene:addChild(self.bellMarkerRoot) -- 970
	for ____, data in ipairs(self.chapter.guards) do -- 972
		local ____self_guards_1 = self.guards -- 972
		____self_guards_1[#____self_guards_1 + 1] = __TS__New(____exports.Patrol, data) -- 972
	end -- 972
	if self.mode ~= "story" then -- 972
		self:applyChallenge() -- 973
	end -- 973
	self:updateCamera() -- 974
end -- 894
function ReturningHomeGame.prototype.addSanctuary(self, x, z) -- 977
	if self.mode == "endurance" then -- 977
		return -- 978
	end -- 978
	local lantern = Model3D(MODEL .. "lantern.glb") -- 979
	if lantern ~= nil then -- 979
		lantern.position = Vec3(x + 0.6, 0.18, z + 0.6) -- 981
		lantern.scale = Vec3(0.55, 0.55, 0.55) -- 982
		Director.entry.scene:addChild(lantern) -- 983
	end -- 983
	local glow = PointLight3D() -- 985
	glow.position = Vec3(x + 0.6, 0.8, z + 0.6) -- 986
	glow.color = Color3(6750165) -- 987
	glow.intensity = 18 -- 988
	glow.range = 4.5 -- 989
	Director.entry.scene:addChild(glow) -- 990
end -- 977
function ReturningHomeGame.prototype.applyChallenge(self) -- 993
	local seed = self.challengeSeed ~= 0 and self.challengeSeed or math.floor(App.rand % 2147483647) -- 994
	local cells = {} -- 995
	do -- 995
		local z = 1 -- 996
		while z < #self.chapter.map - 1 do -- 996
			do -- 996
				local x = 1 -- 997
				while x < #self.chapter.map[z + 1] - 1 do -- 997
					local tile = string.sub(self.chapter.map[z + 1], x + 1, x + 1) -- 998
					if tile == "." and distance({x = x * TILE_SIZE, z = z * TILE_SIZE}, self.chapter.spawn) > 4 then -- 998
						cells[#cells + 1] = {x = x * TILE_SIZE, z = z * TILE_SIZE} -- 999
					end -- 999
					x = x + 1 -- 997
				end -- 997
			end -- 997
			z = z + 1 -- 996
		end -- 996
	end -- 996
	for ____, pickup in ipairs(self.pickups) do -- 1002
		seed = (seed * 1103515245 + 12345) % 2147483647 -- 1003
		local index = math.floor(seed % #cells) -- 1004
		local cell = cells[index + 1] -- 1005
		if cell ~= nil then -- 1005
			pickup.x = cell.x -- 1007
			pickup.z = cell.z -- 1008
			pickup.node.position = Vec3(cell.x, 0.05, cell.z) -- 1009
			__TS__ArraySplice(cells, index, 1) -- 1010
		end -- 1010
	end -- 1010
	for ____, guard in ipairs(self.guards) do -- 1013
		guard:boostSpeed(1.15) -- 1013
	end -- 1013
end -- 993
function ReturningHomeGame.prototype.update(self, dt) -- 1016
	if self.phase ~= "playing" then -- 1016
		self:forcePlayerIdle() -- 1018
		self:refreshHud() -- 1019
		return -- 1020
	end -- 1020
	self.elapsed = self.elapsed + dt -- 1022
	self.bellCooldown = math.max(0, self.bellCooldown - dt) -- 1023
	self.footstepCooldown = math.max(0, self.footstepCooldown - dt) -- 1024
	local x = -self.touchMove.x -- 1028
	local z = self.touchMove.z -- 1029
	if Keyboard:isKeyPressed("A") or Keyboard:isKeyPressed("Left") then -- 1029
		x = x + 1 -- 1030
	end -- 1030
	if Keyboard:isKeyPressed("D") or Keyboard:isKeyPressed("Right") then -- 1030
		x = x - 1 -- 1031
	end -- 1031
	if Keyboard:isKeyPressed("S") or Keyboard:isKeyPressed("Down") then -- 1031
		z = z - 1 -- 1032
	end -- 1032
	if Keyboard:isKeyPressed("W") or Keyboard:isKeyPressed("Up") then -- 1032
		z = z + 1 -- 1033
	end -- 1033
	x = x - Controller:getAxis(0, "leftx") -- 1034
	z = z - Controller:getAxis(0, "lefty") -- 1035
	local direction = normalize(x, z) -- 1036
	local moving = math.abs(direction.x) + math.abs(direction.z) > 0.05 -- 1037
	self.playerMoving = moving -- 1038
	if moving then -- 1038
		local speed = self.quiet and 1.55 or 2.8 -- 1040
		local nextX = self.player.x + direction.x * speed * dt -- 1041
		local nextZ = self.player.z + direction.z * speed * dt -- 1042
		if not blocked(self.chapter, nextX, self.player.z, PLAYER_RADIUS) then -- 1042
			self.player.x = nextX -- 1043
		end -- 1043
		if not blocked(self.chapter, self.player.x, nextZ, PLAYER_RADIUS) then -- 1043
			self.player.z = nextZ -- 1044
		end -- 1044
		if self.playerRoot then -- 1044
			local targetYaw = math.atan(direction.x, direction.z) * 180 / math.pi -- 1046
			local deltaYaw = targetYaw - self.playerYaw -- 1047
			while deltaYaw > 180 do -- 1047
				deltaYaw = deltaYaw - 360 -- 1050
			end -- 1050
			while deltaYaw < -180 do -- 1050
				deltaYaw = deltaYaw + 360 -- 1051
			end -- 1051
			self.playerYaw = self.playerYaw + deltaYaw -- 1052
			self.playerRoot.angleY = self.playerYaw -- 1053
		end -- 1053
	end -- 1053
	if self.idleModel then -- 1053
		self.idleModel.visible = not moving -- 1056
	end -- 1056
	if self.walkModel then -- 1056
		self.walkModel.visible = moving -- 1058
		self.walkModel.speed = self.quiet and 0.65 or 1 -- 1059
	end -- 1059
	local protectedPlayer = self.elapsed < self.safeUntil or self.inSanctuary -- 1061
	if moving and self.footstepCooldown <= 0 and not protectedPlayer then -- 1061
		self:emitFootstep() -- 1063
		self.footstepCooldown = self.quiet and 0.7 or FAST_FOOTSTEP_INTERVAL -- 1064
	end -- 1064
	self.lastWalking = moving -- 1066
	if self.playerRoot then -- 1066
		self.playerRoot.position = Vec3(self.player.x, 0, self.player.z) -- 1068
	end -- 1068
	self.alert = 0 -- 1071
	for ____, guard in ipairs(self.guards) do -- 1072
		if guard:update( -- 1072
			dt, -- 1073
			self.elapsed, -- 1073
			self.player, -- 1073
			moving, -- 1073
			self.quiet, -- 1073
			protectedPlayer, -- 1073
			self.chapter -- 1073
		) then -- 1073
			self:caught() -- 1074
			break -- 1075
		end -- 1075
		self.alert = math.max(self.alert, guard.suspicion) -- 1077
	end -- 1077
	for ____, pickup in ipairs(self.pickups) do -- 1080
		do -- 1080
			if pickup.collected then -- 1080
				goto __continue227 -- 1081
			end -- 1081
			local ____pickup_node_2, ____angleY_3 = pickup.node, "angleY" -- 1081
			____pickup_node_2[____angleY_3] = ____pickup_node_2[____angleY_3] + 55 * dt -- 1082
			pickup.node.y = 0.68 + math.sin(self.elapsed * 2.4 + pickup.x) * 0.075 -- 1083
			if distance(self.player, pickup) < 0.8 then -- 1083
				self:collect(pickup) -- 1084
			end -- 1084
		end -- 1084
		::__continue227:: -- 1084
	end -- 1084
	local onSanctuary = tileAt(self.chapter, self.player.x, self.player.z) == "H" and self.mode ~= "endurance" -- 1087
	if onSanctuary and not self.inSanctuary then -- 1087
		self.inSanctuary = true -- 1089
		self.checkpoint = {x = self.player.x, z = self.player.z} -- 1090
		for ____, guard in ipairs(self.guards) do -- 1091
			guard:reset() -- 1091
		end -- 1091
		self:tell("青灯记住了你的脚步 · 这里可以安心停留", 3) -- 1092
	elseif not onSanctuary then -- 1092
		self.inSanctuary = false -- 1093
	end -- 1093
	if distance(self.player, self.exit) < 1 then -- 1093
		self:tryExit() -- 1095
	end -- 1095
	self:updateNoiseFeedback() -- 1096
	self:updateCamera() -- 1097
	self:refreshHud() -- 1098
end -- 1016
function ReturningHomeGame.prototype.updateCamera(self) -- 1101
	local maxX = (#self.chapter.map[1] - 1) * TILE_SIZE -- 1102
	local maxZ = (#self.chapter.map - 1) * TILE_SIZE -- 1103
	local focusX = clamp(self.player.x, 4, maxX - 4) -- 1104
	local focusZ = clamp(self.player.z + 1.2, 4, maxZ - 4) -- 1105
	self.camera:lookAt( -- 1106
		Vec3(focusX, 10.5, focusZ - 8.8), -- 1106
		Vec3(focusX, 0, focusZ) -- 1106
	) -- 1106
end -- 1101
function ReturningHomeGame.prototype.collect(self, pickup) -- 1109
	pickup.collected = true -- 1110
	pickup.node.visible = false -- 1111
	if pickup.kind == "seal" then -- 1111
		self.sealCount = self.sealCount + 1 -- 1113
		for ____, guard in ipairs(self.guards) do -- 1114
			guard:setSealAlert(self.sealCount) -- 1114
		end -- 1114
		self:play("seal") -- 1115
		if self.sealCount == 3 then -- 1115
			for ____, guard in ipairs(self.guards) do -- 1117
				guard:hearDoor(self.exit, self.elapsed) -- 1117
			end -- 1117
			self:showBellMarker(self.exit, 4.8) -- 1118
			self:tell("三枚灯印已齐！朱门开启的声响惊动了全部纸人", 4) -- 1119
		elseif self.sealCount == 2 then -- 1119
			self:tell("第二枚灯印已得 · 纸人的巡查更快了", 3) -- 1120
		else -- 1120
			self:tell("寻回第一枚灯印 · 纸人的巡查仍很慢", 3) -- 1121
		end -- 1121
	else -- 1121
		self.coinCount = self.coinCount + 1 -- 1123
		self:play("bell") -- 1124
		self:tell( -- 1125
			("拾到铜钱 · " .. tostring(self.coinCount)) .. " / 3", -- 1125
			2 -- 1125
		) -- 1125
	end -- 1125
end -- 1109
function ReturningHomeGame.prototype.toggleQuiet(self) -- 1129
	if self.phase ~= "playing" then -- 1129
		return -- 1130
	end -- 1130
	self.quiet = not self.quiet -- 1131
	if self.quietButtonLabel ~= nil then -- 1131
		self.quietButtonLabel.text = self.quiet and "轻步：已开\n点击恢复" or "轻步：未开\n点击放轻" -- 1132
	end -- 1132
	self:play("seal") -- 1133
	self:tell(self.quiet and "轻步中 · 脚步很静，暴露速度更慢" or "恢复快走 · 速度更快，近处纸人能听见脚步", 2) -- 1134
end -- 1129
function ReturningHomeGame.prototype.ringBell(self) -- 1137
	if self.phase ~= "playing" or self.bellCooldown > 0 then -- 1137
		return -- 1138
	end -- 1138
	self.bellCooldown = BELL_COOLDOWN -- 1139
	self:play("bell") -- 1140
	local bellPoint = {x = self.player.x, z = self.player.z} -- 1141
	local listeners = 0 -- 1142
	for ____, guard in ipairs(self.guards) do -- 1143
		if distance(guard.position, bellPoint) <= BELL_HEARING_RADIUS and guard:hearBell(bellPoint, self.elapsed) then -- 1143
			listeners = listeners + 1 -- 1144
		end -- 1144
	end -- 1144
	self:showBellMarker(bellPoint, 4.2) -- 1146
	self:tell(listeners > 0 and "纸人正往铃声处移动 · 快走离开，再躲好切回轻步" or "铃声未引来纸人 · 等纸人走近后再试", 3.5) -- 1147
end -- 1137
function ReturningHomeGame.prototype.emitFootstep(self) -- 1150
	local hearingRadius = self.quiet and QUIET_HEARING_RADIUS or FAST_HEARING_RADIUS -- 1151
	for ____, guard in ipairs(self.guards) do -- 1152
		if distance(guard.position, self.player) <= hearingRadius then -- 1152
			guard:hearFootstep(self.player, self.elapsed) -- 1153
		end -- 1153
	end -- 1153
	if not self.quiet then -- 1153
		self:play("step") -- 1156
		self.footstepWaveUntil = self.elapsed + 0.42 -- 1157
	end -- 1157
end -- 1150
function ReturningHomeGame.prototype.showBellMarker(self, point, duration) -- 1161
	self.bellMarkerUntil = self.elapsed + duration -- 1162
	if self.bellMarkerRoot then -- 1162
		self.bellMarkerRoot.position = Vec3(point.x, 0, point.z) -- 1163
	end -- 1163
end -- 1161
function ReturningHomeGame.prototype.updateNoiseFeedback(self) -- 1166
	if self.footstepWave then -- 1166
		local remaining = self.footstepWaveUntil - self.elapsed -- 1168
		self.footstepWave.visible = remaining > 0 -- 1169
		if remaining > 0 then -- 1169
			local progress = 1 - remaining / 0.42 -- 1171
			self.footstepWaveDraw:clear() -- 1172
			drawRing( -- 1173
				self.footstepWaveDraw, -- 1173
				22 + progress * 28, -- 1173
				2.2, -- 1173
				Color(2431701366) -- 1173
			) -- 1173
		end -- 1173
	end -- 1173
	if self.bellMarker then -- 1173
		local remaining = self.bellMarkerUntil - self.elapsed -- 1177
		self.bellMarker.visible = remaining > 0 -- 1178
		if remaining > 0 then -- 1178
			local pulse = (math.sin(self.elapsed * 8) + 1) * 0.5 -- 1180
			self.bellMarkerDraw:clear() -- 1181
			drawRing( -- 1182
				self.bellMarkerDraw, -- 1182
				30 + pulse * 8, -- 1182
				2.6, -- 1182
				Color(3237990758) -- 1182
			) -- 1182
			drawRing( -- 1183
				self.bellMarkerDraw, -- 1183
				48 + pulse * 6, -- 1183
				1.5, -- 1183
				Color(1895813478) -- 1183
			) -- 1183
		end -- 1183
	end -- 1183
end -- 1166
function ReturningHomeGame.prototype.toggleSound(self) -- 1188
	self.sound = not self.sound -- 1189
	self.save.sound = self.sound -- 1190
	if self.sound then -- 1190
		self.ambience = Audio:play(AUDIO .. "ambience.wav", true) -- 1191
	else -- 1191
		Audio:stopAll(0.15) -- 1192
	end -- 1192
	self:saveProgress() -- 1193
	self:tell(self.sound and "声音已开启" or "声音已关闭", 2) -- 1194
end -- 1188
function ReturningHomeGame.prototype.caught(self) -- 1197
	if self.elapsed < self.safeUntil or self.inSanctuary or self.phase ~= "playing" then -- 1197
		return -- 1198
	end -- 1198
	self.lives = self.lives - 1 -- 1199
	self.mistakes = self.mistakes + 1 -- 1200
	self.alert = 0 -- 1201
	self:play("caught") -- 1202
	for ____, guard in ipairs(self.guards) do -- 1203
		guard:reset() -- 1203
	end -- 1203
	if self.lives <= 0 then -- 1203
		self.phase = "defeat" -- 1205
		self:showResult("灯火已熄", "纸人发现了你三次\n请重新挑战，或返回开场") -- 1206
		return -- 1207
	end -- 1207
	self.player = {x = self.checkpoint.x, z = self.checkpoint.z} -- 1209
	self.safeUntil = self.elapsed + 2.5 -- 1210
	self.inSanctuary = false -- 1211
	self:tell("青灯护住了你 · 灯印保留，换条路再试试", 4) -- 1212
end -- 1197
function ReturningHomeGame.prototype.tryExit(self) -- 1215
	if self.phase ~= "playing" then -- 1215
		return -- 1216
	end -- 1216
	if self.mode == "endurance" and self.elapsed < 90 then -- 1216
		self:tell( -- 1218
			("灯火尚未稳住，再坚持 " .. tostring(math.ceil(90 - self.elapsed))) .. " 秒", -- 1218
			2 -- 1218
		) -- 1218
		return -- 1219
	end -- 1219
	if self.mode == "collector" and self.coinCount < 3 then -- 1219
		self:tell( -- 1222
			("还有 " .. tostring(3 - self.coinCount)) .. " 枚旧铜钱遗落在宅中", -- 1222
			2 -- 1222
		) -- 1222
		return -- 1223
	end -- 1223
	if self.sealCount < 3 then -- 1223
		self:tell( -- 1226
			("还差 " .. tostring(3 - self.sealCount)) .. " 枚灯印，朱门尚未开启", -- 1226
			2 -- 1226
		) -- 1226
		return -- 1227
	end -- 1227
	self.phase = "victory" -- 1229
	self:play("win") -- 1230
	local stars = 1 + (self.coinCount >= 3 and 1 or 0) + (self.mistakes == 0 and 1 or 0) -- 1231
	local score = math.max( -- 1232
		0, -- 1232
		3000 + self.coinCount * 600 - self.mistakes * 700 - math.floor(self.elapsed * 8) -- 1232
	) -- 1232
	if self.mode == "story" then -- 1232
		self.save.unlocked = math.max( -- 1234
			self.save.unlocked, -- 1234
			math.min(2, self.chapterIndex + 1) -- 1234
		) -- 1234
		self.save.stars[self.chapterIndex + 1] = math.max(self.save.stars[self.chapterIndex + 1] ~= nil and self.save.stars[self.chapterIndex + 1] or 0, stars) -- 1235
		self.save.best[self.chapterIndex + 1] = math.max(self.save.best[self.chapterIndex + 1] ~= nil and self.save.best[self.chapterIndex + 1] or 0, score) -- 1236
		self:saveProgress() -- 1237
	end -- 1237
	self:showResult( -- 1239
		"归灯已明", -- 1239
		(((((("评分 " .. string.rep( -- 1239
			"★", -- 1239
			math.floor(stars) -- 1239
		)) .. string.rep( -- 1239
			"☆", -- 1239
			math.floor(3 - stars) -- 1239
		)) .. "\n得分 ") .. tostring(score)) .. " · 用时 ") .. tostring(math.floor(self.elapsed))) .. " 秒" -- 1239
	) -- 1239
end -- 1215
function ReturningHomeGame.prototype.nextChapter(self) -- 1242
	if self.mode ~= "story" then -- 1242
		self:showMenu() -- 1244
		return -- 1245
	end -- 1245
	if self.chapterIndex >= #chapters - 1 then -- 1245
		self.phase = "ending" -- 1248
		self:showResult("尾声 · 灯归家中", "雨声渐远，旧宅里的每一盏灯都记住了归家人的脚步。\n九枚星愿点亮新的归途。") -- 1249
	else -- 1249
		self:startChapter(self.chapterIndex + 1, "story") -- 1250
	end -- 1250
end -- 1242
function ReturningHomeGame.prototype.pause(self) -- 1253
	self.phase = "paused" -- 1254
	self:showResult("暂歇廊下", "灯印与青灯位置已保留") -- 1255
end -- 1253
function ReturningHomeGame.prototype.resume(self) -- 1258
	self.phase = "playing" -- 1259
	self.overlay.visible = false -- 1260
	self.hud.visible = true -- 1261
end -- 1258
function ReturningHomeGame.prototype.showResult(self, titleText, bodyText) -- 1264
	self:forcePlayerIdle() -- 1267
	self.hud.visible = false -- 1268
	self.overlay.visible = true -- 1269
	self.resultTitle = titleText -- 1270
	self.resultBody = bodyText -- 1271
	self:renderResult() -- 1272
end -- 1264
function ReturningHomeGame.prototype.renderResult(self) -- 1275
	self.overlay:removeAllChildren() -- 1276
	local compact = self.uiCompact -- 1277
	local title = self:text(self.resultTitle, compact and 38 or 46) -- 1278
	title.position = Vec2(0, 100) -- 1279
	self.overlay:addChild(title) -- 1280
	local body = self:text(self.resultBody, compact and 18 or 22) -- 1281
	body.lineGap = 10 -- 1282
	body.position = Vec2(0, 20) -- 1283
	self.overlay:addChild(body) -- 1284
	local gap = 18 -- 1285
	local buttonWidth = compact and 190 or 220 -- 1286
	local actions = {} -- 1287
	if self.phase == "paused" then -- 1287
		actions[#actions + 1] = { -- 1288
			title = "继续游戏", -- 1288
			action = function() return self:resume() end, -- 1288
			fill = Color(3995159616) -- 1288
		} -- 1288
	elseif self.phase == "defeat" then -- 1288
		actions[#actions + 1] = { -- 1289
			title = "重新挑战", -- 1289
			action = function() return self:startChapter(self.chapterIndex, self.mode) end, -- 1289
			fill = Color(4003867682) -- 1289
		} -- 1289
	elseif self.phase == "victory" then -- 1289
		actions[#actions + 1] = { -- 1290
			title = "继续", -- 1290
			action = function() return self:nextChapter() end, -- 1290
			fill = Color(3995159616) -- 1290
		} -- 1290
	end -- 1290
	if self.phase == "paused" or self.phase == "defeat" or self.phase == "victory" or self.phase == "ending" then -- 1290
		actions[#actions + 1] = { -- 1291
			title = "返回开场", -- 1291
			action = function() return self:showMenu() end -- 1291
		} -- 1291
	end -- 1291
	local totalWidth = #actions * buttonWidth + math.max(0, #actions - 1) * gap -- 1292
	do -- 1292
		local index = 0 -- 1293
		while index < #actions do -- 1293
			local action = actions[index + 1] -- 1294
			local x = -totalWidth * 0.5 + buttonWidth * 0.5 + index * (buttonWidth + gap) -- 1295
			self:overlayButton( -- 1296
				action.title, -- 1296
				x, -- 1296
				-105, -- 1296
				action.action, -- 1296
				buttonWidth, -- 1296
				58, -- 1296
				action.fill -- 1296
			) -- 1296
			index = index + 1 -- 1293
		end -- 1293
	end -- 1293
end -- 1275
function ReturningHomeGame.prototype.tell(self, message, seconds) -- 1300
	self.hintText = message -- 1301
	self.hintUntil = App.totalTime + seconds -- 1302
end -- 1300
function ReturningHomeGame.prototype.play(self, cue) -- 1305
	if not self.sound then -- 1305
		return -- 1306
	end -- 1306
	local file = cue -- 1307
	if cue == "coin" then -- 1307
		file = "bell" -- 1308
	end -- 1308
	Audio:play((AUDIO .. file) .. ".wav") -- 1309
end -- 1305
function ReturningHomeGame.prototype.refreshHud(self) -- 1312
	if self.phase ~= "playing" then -- 1312
		return -- 1313
	end -- 1313
	self.status.text = ((((("灯印 " .. tostring(self.sealCount)) .. " / 三    铜钱 ") .. tostring(self.coinCount)) .. " / 三\n生命 ") .. tostring(self.lives)) .. " 条" -- 1314
	local mission = self.sealCount >= 3 and "灯印已齐 · 前往朱门" or "寻回灯印，点亮回家的路" -- 1315
	if self.mode == "endurance" and self.elapsed < 90 then -- 1315
		mission = ("长夜守灯 · " .. tostring(math.ceil(90 - self.elapsed))) .. "秒" -- 1316
	elseif self.mode == "collector" and self.coinCount < 3 then -- 1316
		mission = ("搜寻旧物 · 铜钱 " .. tostring(self.coinCount)) .. "/3" -- 1317
	end -- 1317
	self.objective.text = (self.chapter.title .. "\n") .. mission -- 1318
	self.alertText.text = ("暴露  " .. tostring(math.floor(self.alert * 100))) .. "%" -- 1319
	self.alertText.color3 = self.alert > 0.66 and Color3(16730429) or (self.alert > 0.2 and Color3(16763477) or Color3(8644540)) -- 1320
	local footstepState = not self.playerMoving and "脚步：静止" or (self.quiet and "脚步：安静" or "脚步：有脚步声") -- 1321
	local bellState = self.bellCooldown <= 0 and "铃：可用" or ("铃：" .. tostring(math.ceil(self.bellCooldown))) .. "秒" -- 1322
	self.modeText.text = (footstepState .. "  ·  ") .. bellState -- 1323
	if self.bellButtonLabel then -- 1323
		self.bellButtonLabel.text = self.bellCooldown <= 0 and "响铃\n引开纸人" or ("响铃\n" .. tostring(math.ceil(self.bellCooldown))) .. " 秒" -- 1324
	end -- 1324
	self.alertMeter:clear() -- 1325
	local meterWidth = self.uiWidth - 52 -- 1326
	if self.alert > 0 then -- 1326
		self.alertMeter:drawPolygon( -- 1327
			{ -- 1327
				Vec2(-meterWidth * 0.5, -16), -- 1327
				Vec2(-meterWidth * 0.5, 16), -- 1327
				Vec2(-meterWidth * 0.5 + meterWidth * self.alert, 16), -- 1327
				Vec2(-meterWidth * 0.5 + meterWidth * self.alert, -16) -- 1327
			}, -- 1327
			Color(self.alert > 0.66 and 2863476774 or 2862250284) -- 1327
		) -- 1327
	end -- 1327
	self.hint.text = App.totalTime < self.hintUntil and self.hintText or (self.inSanctuary and "青灯下很安全，观察纸人的巡逻再出发" or (self.quiet and "轻步中 · 更安静，也更难被远处发现" or "灯光中会逐渐暴露，躲到墙或屏风后")) -- 1328
	self:drawMap() -- 1329
end -- 1312
function ReturningHomeGame.prototype.drawMap(self) -- 1332
	self.minimap:clear() -- 1333
	local scale = 7 -- 1334
	local mapWidth = #self.chapter.map[1] -- 1335
	local width = mapWidth * scale -- 1336
	local height = #self.chapter.map * scale -- 1337
	local function projectX(tileX) -- 1341
		return -(tileX - mapWidth / 2 + 0.5) * scale -- 1341
	end -- 1341
	self.minimap:drawPolygon( -- 1342
		{ -- 1342
			Vec2(-width / 2 - 5, -height / 2 - 5), -- 1342
			Vec2(-width / 2 - 5, height / 2 + 5), -- 1342
			Vec2(width / 2 + 5, height / 2 + 5), -- 1342
			Vec2(width / 2 + 5, -height / 2 - 5) -- 1342
		}, -- 1342
		Color(3222415650), -- 1342
		2, -- 1342
		Color(2966927210) -- 1342
	) -- 1342
	do -- 1342
		local z = 0 -- 1343
		while z < #self.chapter.map do -- 1343
			local row = self.chapter.map[z + 1] -- 1344
			do -- 1344
				local x = 0 -- 1345
				while x < #row do -- 1345
					local tile = string.sub(row, x + 1, x + 1) -- 1346
					if tile == "#" or tile == "T" then -- 1346
						local px = projectX(x) -- 1348
						local py = (z - #self.chapter.map / 2 + 0.5) * scale -- 1349
						self.minimap:drawPolygon( -- 1350
							{ -- 1350
								Vec2(px - 3, py - 3), -- 1350
								Vec2(px - 3, py + 3), -- 1350
								Vec2(px + 3, py + 3), -- 1350
								Vec2(px + 3, py - 3) -- 1350
							}, -- 1350
							Color(tile == "#" and 4284314466 or 4282224504) -- 1350
						) -- 1350
					end -- 1350
					x = x + 1 -- 1345
				end -- 1345
			end -- 1345
			z = z + 1 -- 1343
		end -- 1343
	end -- 1343
	local function project(point) -- 1354
		return Vec2( -- 1354
			projectX(point.x / TILE_SIZE), -- 1354
			(point.z / TILE_SIZE - #self.chapter.map / 2 + 0.5) * scale -- 1354
		) -- 1354
	end -- 1354
	for ____, pickup in ipairs(self.pickups) do -- 1355
		if not pickup.collected then -- 1355
			self.minimap:drawDot( -- 1355
				project(pickup), -- 1355
				2.5, -- 1355
				Color(4294954850) -- 1355
			) -- 1355
		end -- 1355
	end -- 1355
	for ____, guard in ipairs(self.guards) do -- 1356
		self.minimap:drawDot( -- 1356
			project(guard.position), -- 1356
			2.8, -- 1356
			Color(4294928722) -- 1356
		) -- 1356
	end -- 1356
	self.minimap:drawDot( -- 1357
		project(self.exit), -- 1357
		3.2, -- 1357
		Color(4293873474) -- 1357
	) -- 1357
	self.minimap:drawDot( -- 1358
		project(self.player), -- 1358
		3.5, -- 1358
		Color(4294967295) -- 1358
	) -- 1358
end -- 1332
return ____exports -- 1332