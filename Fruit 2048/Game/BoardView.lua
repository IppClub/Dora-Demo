-- [ts]: BoardView.ts
local ____lualib = require("lualib_bundle") -- 1
local __TS__Class = ____lualib.__TS__Class -- 1
local __TS__New = ____lualib.__TS__New -- 1
local __TS__ArraySplice = ____lualib.__TS__ArraySplice -- 1
local ____exports = {} -- 1
local ____FreshArt = require("Game.FreshArt") -- 1
local roundedRect = ____FreshArt.roundedRect -- 1
local ____Dora = require("Dora") -- 9
local Color = ____Dora.Color -- 9
local DrawNode = ____Dora.DrawNode -- 9
local Ease = ____Dora.Ease -- 9
local Label = ____Dora.Label -- 9
local Move = ____Dora.Move -- 9
local Node = ____Dora.Node -- 9
local Scale = ____Dora.Scale -- 9
local Sequence = ____Dora.Sequence -- 9
local Size = ____Dora.Size -- 9
local Vec2 = ____Dora.Vec2 -- 9
local ____Effects = require("Game.Effects") -- 10
local EffectsLayer = ____Effects.EffectsLayer -- 10
local ____FruitBoard = require("Game.FruitBoard") -- 11
local DIR_DOWN = ____FruitBoard.DIR_DOWN -- 11
local DIR_LEFT = ____FruitBoard.DIR_LEFT -- 11
local DIR_RIGHT = ____FruitBoard.DIR_RIGHT -- 11
local DIR_UP = ____FruitBoard.DIR_UP -- 11
local ____FruitArt = require("Game.FruitArt") -- 12
local drawFruit = ____FruitArt.drawFruit -- 12
local fruitOfTier = ____FruitArt.fruitOfTier -- 12
local tierOfValue = ____FruitArt.tierOfValue -- 12
local ____Theme = require("Game.Theme") -- 13
local CELL_GAP = ____Theme.CELL_GAP -- 14
local COLOR_ACCENT = ____Theme.COLOR_ACCENT -- 15
local COLOR_PANEL = ____Theme.COLOR_PANEL -- 16
local COLOR_SLOT = ____Theme.COLOR_SLOT -- 17
local FONT_NAME = ____Theme.FONT_NAME -- 18
local HUD_HEIGHT = ____Theme.HUD_HEIGHT -- 19
local SCREEN_MARGIN = ____Theme.SCREEN_MARGIN -- 20
local Z_PANEL = ____Theme.Z_PANEL -- 21
local Z_TILE = ____Theme.Z_TILE -- 23
--- 位移动画时长（秒）。
____exports.MOVE_DURATION = 0.12 -- 27
--- 小于该格子尺寸时隐藏果名文本，避免挤压。
local NAME_MIN_CELL = 56 -- 29
--- 果实上的数值字号。
local function numberFontSize(cell) -- 32
	local size = math.floor(cell * 0.24 + 0.5) -- 33
	if size < 12 then -- 33
		size = 12 -- 35
	end -- 35
	if size > 72 then -- 35
		size = 72 -- 38
	end -- 38
	return size -- 40
end -- 32
--- 果实下方的果名字号。
local function nameFontSize(cell) -- 44
	local size = math.floor(cell * 0.15 + 0.5) -- 45
	if size < 10 then -- 45
		size = 10 -- 47
	end -- 47
	if size > 40 then -- 47
		size = 40 -- 50
	end -- 50
	return size -- 52
end -- 44
--- 无方向时的待处理值。
____exports.NO_DIRECTION = -1 -- 55
--- 单个水果瓦片的视图。
____exports.TileView = __TS__Class() -- 58
local TileView = ____exports.TileView -- 58
TileView.name = "TileView" -- 58
function TileView.prototype.____constructor(self, node, canvas, value, row, col) -- 75
	self.node = node -- 76
	self.canvas = canvas -- 77
	self.numberLabel = nil -- 78
	self.numberSize = 0 -- 79
	self.nameLabel = nil -- 80
	self.nameSize = 0 -- 81
	self.value = value -- 82
	self.row = row -- 83
	self.col = col -- 84
	self.dying = false -- 85
end -- 75
--- 棋盘视图。
____exports.BoardView = __TS__Class() -- 90
local BoardView = ____exports.BoardView -- 90
BoardView.name = "BoardView" -- 90
function BoardView.prototype.____constructor(self, parent, rows, cols) -- 115
	self.rows = rows -- 116
	self.cols = cols -- 117
	self.cellSize = 60 -- 118
	self.boardSize = self.cellSize * cols -- 119
	self.tiles = {} -- 120
	self.pendingDir = ____exports.NO_DIRECTION -- 121
	self.pendingTap = false -- 122
	self.animating = false -- 123
	self.animTime = 0 -- 124
	self.touchActive = false -- 125
	self.touchStartX = 0 -- 126
	self.touchStartY = 0 -- 127
	self.swipeConsumed = false -- 128
	self.root = Node() -- 130
	self.root.size = Size(self.boardSize, self.boardSize) -- 131
	self.root:addTo(parent) -- 132
	self.panelCanvas = DrawNode() -- 134
	self.panelCanvas.order = Z_PANEL -- 135
	self.panelCanvas:addTo(self.root) -- 136
	self.tileLayer = Node() -- 138
	self.tileLayer.order = Z_TILE -- 139
	self.tileLayer:addTo(self.root) -- 140
	self.effects = __TS__New(EffectsLayer, self.root, parent) -- 142
	self:bindTouch() -- 143
end -- 115
function BoardView.prototype.bindTouch(self) -- 147
	self.root:onTapBegan(function(touch) -- 148
		self.touchActive = true -- 149
		self.touchStartX = touch.location.x -- 150
		self.touchStartY = touch.location.y -- 151
		self.swipeConsumed = false -- 152
		self.pendingTap = true -- 153
	end) -- 148
	self.root:onTapMoved(function(touch) -- 155
		if not self.touchActive or self.swipeConsumed then -- 155
			return -- 157
		end -- 157
		self:checkSwipe(touch.location.x - self.touchStartX, touch.location.y - self.touchStartY) -- 159
	end) -- 155
	self.root:onTapEnded(function(touch) -- 161
		if self.touchActive and not self.swipeConsumed then -- 161
			self:checkSwipe(touch.location.x - self.touchStartX, touch.location.y - self.touchStartY) -- 163
		end -- 163
		self.touchActive = false -- 165
		self.swipeConsumed = false -- 166
	end) -- 161
end -- 147
function BoardView.prototype.checkSwipe(self, dx, dy) -- 171
	local threshold = math.max(20, self.cellSize * 0.4) -- 172
	local absX = dx < 0 and -dx or dx -- 173
	local absY = dy < 0 and -dy or dy -- 174
	if absX < threshold and absY < threshold then -- 174
		return -- 176
	end -- 176
	if absX >= absY then -- 176
		self.pendingDir = dx > 0 and DIR_RIGHT or DIR_LEFT -- 179
	else -- 179
		self.pendingDir = dy > 0 and DIR_UP or DIR_DOWN -- 181
	end -- 181
	self.swipeConsumed = true -- 183
end -- 171
function BoardView.prototype.cellCenter(self, row, col) -- 187
	return Vec2(self.cellSize * (col + 0.5), self.cellSize * (row + 0.5)) -- 188
end -- 187
function BoardView.prototype.layout(self, viewWidth, viewHeight) -- 192
	local margin = SCREEN_MARGIN -- 193
	local availWidth = viewWidth - margin * 2 -- 194
	local availHeight = viewHeight - HUD_HEIGHT - margin * 2 -- 195
	local cell = math.floor(math.min(availWidth, availHeight) / self.cols) -- 196
	local defaultCenterY = (margin - HUD_HEIGHT) / 2 + 40 -- 197
	local defaultBoardSize = cell * self.cols -- 198
	local boardTopY = math.min(defaultCenterY + defaultBoardSize / 2, viewHeight / 2 - margin - 144) -- 199
	local footerTopY = -viewHeight / 2 + 88 -- 203
	cell = math.min( -- 204
		cell, -- 204
		math.floor((boardTopY - footerTopY) / self.cols) -- 204
	) -- 204
	if cell < 24 then -- 204
		cell = 24 -- 206
	end -- 206
	self.cellSize = cell -- 208
	self.boardSize = cell * self.cols -- 209
	self.root.size = Size(self.boardSize, self.boardSize) -- 210
	self.root.position = Vec2(0, boardTopY - self.boardSize / 2) -- 211
	self:redrawPanel() -- 212
	self.effects:layout(viewWidth, viewHeight) -- 213
	do -- 213
		local i = 0 -- 214
		while i < #self.tiles do -- 214
			self:refreshTile(self.tiles[i + 1]) -- 215
			self.tiles[i + 1].node.position = self:cellCenter(self.tiles[i + 1].row, self.tiles[i + 1].col) -- 216
			i = i + 1 -- 214
		end -- 214
	end -- 214
end -- 192
function BoardView.prototype.boardBottomY(self) -- 221
	return self.root.position.y - self.boardSize / 2 -- 222
end -- 221
function BoardView.prototype.redrawPanel(self) -- 226
	self.panelCanvas:clear() -- 227
	local size = self.boardSize -- 228
	roundedRect( -- 229
		self.panelCanvas, -- 229
		size / 2, -- 229
		size / 2 - 3, -- 229
		size + 8, -- 229
		size + 8, -- 229
		17, -- 229
		Color(183, 202, 173, 110) -- 229
	) -- 229
	roundedRect( -- 230
		self.panelCanvas, -- 230
		size / 2, -- 230
		size / 2, -- 230
		size + 8, -- 230
		size + 8, -- 230
		17, -- 230
		COLOR_PANEL -- 230
	) -- 230
	local half = self.cellSize / 2 - CELL_GAP -- 231
	do -- 231
		local row = 0 -- 232
		while row < self.rows do -- 232
			do -- 232
				local col = 0 -- 233
				while col < self.cols do -- 233
					local p = self:cellCenter(row, col) -- 234
					roundedRect( -- 235
						self.panelCanvas, -- 235
						p.x, -- 235
						p.y, -- 235
						half * 2, -- 235
						half * 2, -- 235
						10, -- 235
						COLOR_SLOT -- 235
					) -- 235
					col = col + 1 -- 233
				end -- 233
			end -- 233
			row = row + 1 -- 232
		end -- 232
	end -- 232
end -- 226
function BoardView.prototype.createTile(self, row, col, value) -- 240
	local node = Node() -- 241
	node.order = Z_TILE -- 242
	node.position = self:cellCenter(row, col) -- 243
	node:addTo(self.tileLayer) -- 244
	local canvas = DrawNode() -- 246
	canvas.order = Z_TILE -- 247
	canvas:addTo(node) -- 248
	local tile = __TS__New( -- 250
		____exports.TileView, -- 250
		node, -- 250
		canvas, -- 250
		value, -- 250
		row, -- 250
		col -- 250
	) -- 250
	self:refreshTile(tile) -- 251
	return tile -- 252
end -- 240
function BoardView.prototype.refreshTile(self, tile) -- 256
	local tier = tierOfValue(tile.value) -- 257
	if tier < 0 then -- 257
		tier = 10 -- 259
	end -- 259
	local def = fruitOfTier(tier) -- 261
	tile.canvas.position = Vec2(0, self.cellSize * 0.1) -- 262
	drawFruit(tile.canvas, tier, self.cellSize * 0.29) -- 263
	self:refreshNumber(tile, def) -- 264
end -- 256
function BoardView.prototype.refreshNumber(self, tile, def) -- 269
	local size = numberFontSize(self.cellSize) -- 270
	if tile.numberLabel and tile.numberSize ~= size then -- 270
		tile.numberLabel:removeFromParent() -- 272
		tile.numberLabel = nil -- 273
	end -- 273
	if not tile.numberLabel then -- 273
		local created = Label(FONT_NAME, size * 3, false) -- 276
		if not created then -- 276
			return -- 278
		end -- 278
		local ____temp_0 = 1 / 3 -- 280
		created.scaleY = ____temp_0 -- 280
		created.scaleX = ____temp_0 -- 280
		created.order = Z_TILE + 1 -- 281
		created:addTo(tile.node) -- 282
		tile.numberLabel = created -- 283
		tile.numberSize = size -- 284
	end -- 284
	tile.numberLabel.text = "" .. tostring(tile.value) -- 286
	tile.numberLabel.color = Color(67, 91, 66, 255) -- 287
	tile.numberLabel.position = Vec2(0, -self.cellSize * 0.29) -- 288
end -- 269
function BoardView.prototype.refreshName(self, tile, def) -- 292
	if self.cellSize < NAME_MIN_CELL then -- 292
		if tile.nameLabel then -- 292
			tile.nameLabel:removeFromParent() -- 295
			tile.nameLabel = nil -- 296
			tile.nameSize = 0 -- 297
		end -- 297
		return -- 299
	end -- 299
	local size = nameFontSize(self.cellSize) -- 301
	if tile.nameLabel and tile.nameSize ~= size then -- 301
		tile.nameLabel:removeFromParent() -- 303
		tile.nameLabel = nil -- 304
	end -- 304
	if not tile.nameLabel then -- 304
		local created = Label(FONT_NAME, size) -- 307
		if not created then -- 307
			return -- 309
		end -- 309
		local ____temp_1 = 1 / 3 -- 311
		created.scaleY = ____temp_1 -- 311
		created.scaleX = ____temp_1 -- 311
		created.order = Z_TILE + 1 -- 312
		created:addTo(tile.node) -- 313
		tile.nameLabel = created -- 314
		tile.nameSize = size -- 315
	end -- 315
	tile.nameLabel.text = def.name -- 317
	tile.nameLabel.color = def.text -- 318
	tile.nameLabel.position = Vec2(0, -self.cellSize * 0.38) -- 319
end -- 292
function BoardView.prototype.findTile(self, row, col) -- 323
	do -- 323
		local i = 0 -- 324
		while i < #self.tiles do -- 324
			local tile = self.tiles[i + 1] -- 325
			if not tile.dying and tile.row == row and tile.col == col then -- 325
				return tile -- 327
			end -- 327
			i = i + 1 -- 324
		end -- 324
	end -- 324
	return nil -- 330
end -- 323
function BoardView.prototype.clearTiles(self) -- 334
	do -- 334
		local i = 0 -- 335
		while i < #self.tiles do -- 335
			self.tiles[i + 1].node:removeFromParent() -- 336
			i = i + 1 -- 335
		end -- 335
	end -- 335
	self.tiles = {} -- 338
end -- 334
function BoardView.prototype.buildFromBoard(self, board) -- 342
	self:clearTiles() -- 343
	do -- 343
		local row = 0 -- 344
		while row < self.rows do -- 344
			do -- 344
				local col = 0 -- 345
				while col < self.cols do -- 345
					local value = board:get(row, col) -- 346
					if value > 0 then -- 346
						local ____self_tiles_2 = self.tiles -- 346
						____self_tiles_2[#____self_tiles_2 + 1] = self:createTile(row, col, value) -- 348
					end -- 348
					col = col + 1 -- 345
				end -- 345
			end -- 345
			row = row + 1 -- 344
		end -- 344
	end -- 344
end -- 342
function BoardView.prototype.playMove(self, result) -- 355
	do -- 355
		local i = 0 -- 356
		while i < #result.moves do -- 356
			do -- 356
				local move = result.moves[i + 1] -- 357
				local tile = self:findTile(move.fromRow, move.fromCol) -- 358
				if not tile then -- 358
					goto __continue59 -- 360
				end -- 360
				local target = self:cellCenter(move.toRow, move.toCol) -- 362
				tile.node:runAction(Move(____exports.MOVE_DURATION, tile.node.position, target, Ease.OutQuad)) -- 363
				if move.merged then -- 363
					tile.dying = true -- 365
				else -- 365
					tile.row = move.toRow -- 367
					tile.col = move.toCol -- 368
				end -- 368
			end -- 368
			::__continue59:: -- 368
			i = i + 1 -- 356
		end -- 356
	end -- 356
	self.animating = true -- 371
	self.animTime = ____exports.MOVE_DURATION -- 372
end -- 355
function BoardView.prototype.finishMove(self, board, result) -- 376
	do -- 376
		local i = #self.tiles - 1 -- 377
		while i >= 0 do -- 377
			if self.tiles[i + 1].dying then -- 377
				self.tiles[i + 1].node:removeFromParent() -- 379
				__TS__ArraySplice(self.tiles, i, 1) -- 380
			end -- 380
			i = i - 1 -- 377
		end -- 377
	end -- 377
	do -- 377
		local i = 0 -- 383
		while i < #result.mergedCells do -- 383
			local pos = result.mergedCells[i + 1] -- 384
			local tile = self:createTile( -- 385
				pos.row, -- 385
				pos.col, -- 385
				board:get(pos.row, pos.col) -- 385
			) -- 385
			local ____self_tiles_3 = self.tiles -- 385
			____self_tiles_3[#____self_tiles_3 + 1] = tile -- 386
			tile.node:runAction(Sequence( -- 387
				Scale(0.08, 1, 1.18, Ease.OutQuad), -- 388
				Scale(0.09, 1.18, 1, Ease.InQuad) -- 389
			)) -- 389
			self.effects:burst( -- 391
				self:cellCenter(pos.row, pos.col), -- 391
				COLOR_ACCENT, -- 391
				8 -- 391
			) -- 391
			i = i + 1 -- 383
		end -- 383
	end -- 383
	if result.spawnedRow >= 0 then -- 383
		local spawned = self:createTile( -- 394
			result.spawnedRow, -- 394
			result.spawnedCol, -- 394
			board:get(result.spawnedRow, result.spawnedCol) -- 394
		) -- 394
		local ____self_tiles_4 = self.tiles -- 394
		____self_tiles_4[#____self_tiles_4 + 1] = spawned -- 395
		spawned.node.scaleX = 0 -- 396
		spawned.node.scaleY = 0 -- 397
		spawned.node:runAction(Scale(0.16, 0, 1, Ease.OutBack)) -- 398
	end -- 398
	self.animating = false -- 400
	self.animTime = 0 -- 401
end -- 376
function BoardView.prototype.updateAnimation(self, dt) -- 405
	if not self.animating then -- 405
		return false -- 407
	end -- 407
	self.animTime = self.animTime - dt -- 409
	if self.animTime <= 0 then -- 409
		return true -- 411
	end -- 411
	return false -- 413
end -- 405
return ____exports -- 405