-- [ts]: SceneTests.ts
local ____lualib = require("lualib_bundle") -- 1
local __TS__New = ____lualib.__TS__New -- 1
local ____exports = {} -- 1
local ____Dora = require("Dora") -- 7
local Content = ____Dora.Content -- 7
local Director = ____Dora.Director -- 7
local Node = ____Dora.Node -- 7
local ____Save = require("Game.Save") -- 8
local joinPath = ____Save.joinPath -- 8
local ____FruitBoard = require("Game.FruitBoard") -- 9
local DIR_LEFT = ____FruitBoard.DIR_LEFT -- 9
local DIR_UP = ____FruitBoard.DIR_UP -- 9
local ____FruitGame = require("Game.FruitGame") -- 10
local COLS = ____FruitGame.COLS -- 10
local FruitGame = ____FruitGame.FruitGame -- 10
local ROWS = ____FruitGame.ROWS -- 10
local ____Theme = require("Game.Theme") -- 11
local SCREEN_MARGIN = ____Theme.SCREEN_MARGIN -- 11
--- 生成全空棋盘数值表。
local function emptyValues() -- 14
	local values = {} -- 15
	do -- 15
		local i = 0 -- 16
		while i < ROWS * COLS do -- 16
			values[#values + 1] = 0 -- 17
			i = i + 1 -- 16
		end -- 16
	end -- 16
	return values -- 19
end -- 14
function ____exports.runTests() -- 22
	local failures = {} -- 23
	local checks = 0 -- 24
	local function check(condition, message) -- 26
		checks = checks + 1 -- 27
		if not condition and #failures < 12 then -- 27
			failures[#failures + 1] = message -- 29
		end -- 29
	end -- 26
	local host = Node() -- 33
	host:addTo(Director.entry) -- 34
	local scoreFileName = "fruit2048_scene_test.txt" -- 35
	local scorePath = joinPath(Content.writablePath, scoreFileName) -- 36
	if Content:exist(scorePath) then -- 36
		Content:remove(scorePath) -- 37
	end -- 37
	local game = __TS__New(FruitGame, host, scoreFileName) -- 38
	game:layout(360, 640) -- 39
	check(game.hud.hintLabel ~= nil and #game.hud.hintLabel.text > 0, "场景：操作提示应可见") -- 40
	check(game.hud.restartButton.width == 168, "场景：重开按钮应可点击") -- 41
	game:layout(783, 639) -- 42
	check(game.hud.hintLabel ~= nil and game.hud.restartButton.position.x == 0 and game.hud.hintLabel.position.x == 0 and game.hud.restartButton.position.y > game.hud.hintLabel.position.y, "场景：短横屏下重开按钮应居中且提示位于下方") -- 43
	check( -- 50
		game.boardView:boardBottomY() >= game.hud.restartButton.position.y + 22, -- 50
		"场景：重开按钮不应遮挡棋盘" -- 50
	) -- 50
	local scoreCardsBottomY = 639 / 2 - SCREEN_MARGIN - 132 -- 51
	check(game.boardView.root.position.y + game.boardView.boardSize / 2 <= scoreCardsBottomY - 12, "场景：评分卡片不应遮挡棋盘") -- 52
	game:layout(360, 640) -- 53
	check(ROWS == 4 and COLS == 4, "场景：棋盘规格应为 4×4") -- 54
	check(game.board.rows == 4 and game.board.cols == 4, "场景：逻辑棋盘应为 4×4") -- 55
	check(#game.boardView.tiles == 2, "场景：开局应有 2 个水果瓦片") -- 56
	check(game.boardView.cellSize > 24, "场景：布局应给出可用格子尺寸") -- 57
	local mergeValues = emptyValues() -- 60
	mergeValues[1] = 2 -- 61
	mergeValues[2] = 2 -- 62
	game:setBoard(mergeValues) -- 63
	check(#game.boardView.tiles == 2, "场景：布置后应有两个瓦片") -- 64
	game:requestMove(DIR_LEFT) -- 66
	check(game.boardView.animating, "场景：请求移动后应进入位移动画") -- 67
	check( -- 68
		game.board:get(0, 0) == 4, -- 68
		"场景：向左合成后 (0,0) 应为 4" -- 68
	) -- 68
	check(game.board.score == 4, "场景：合成后得分应为 4") -- 69
	game:advance(0.3) -- 71
	check(not game.boardView.animating, "场景：推进时间后位移动画应结束") -- 72
	check(#game.boardView.tiles == 2, "场景：合成后应有目标瓦片与新水果共 2 个") -- 73
	local hasFour = false -- 74
	do -- 74
		local i = 0 -- 75
		while i < #game.boardView.tiles do -- 75
			if game.boardView.tiles[i + 1].value == 4 then -- 75
				hasFour = true -- 77
			end -- 77
			i = i + 1 -- 75
		end -- 75
	end -- 75
	check(hasFour, "场景：合成后应存在数值为 4 的瓦片") -- 80
	local numbersOk = true -- 83
	do -- 83
		local i = 0 -- 84
		while i < #game.boardView.tiles do -- 84
			local tile = game.boardView.tiles[i + 1] -- 85
			if not tile.numberLabel or tile.numberLabel.text ~= "" .. tostring(tile.value) then -- 85
				numbersOk = false -- 87
			end -- 87
			i = i + 1 -- 84
		end -- 84
	end -- 84
	check(numbersOk, "场景：每个瓦片应显示与其数值一致的文本") -- 90
	check(game.hud ~= nil, "场景：HUD 应已创建") -- 91
	local singleValues = emptyValues() -- 94
	singleValues[3 * COLS + 1] = 8 -- 95
	game:setBoard(singleValues) -- 96
	game:requestMove(DIR_LEFT) -- 97
	check(not game.boardView.animating, "场景：已贴边的瓦片不应触发动画") -- 98
	check( -- 99
		game.board:tileCount() == 1, -- 99
		"场景：无效方向不应生成新水果" -- 99
	) -- 99
	check(#game.boardView.tiles == 1, "场景：无效方向后瓦片数不变") -- 100
	local fullValues = emptyValues() -- 103
	do -- 103
		local row = 0 -- 104
		while row < ROWS do -- 104
			do -- 104
				local col = 0 -- 105
				while col < COLS do -- 105
					fullValues[row * COLS + col + 1] = (row + col) % 2 == 0 and 2 or 4 -- 106
					col = col + 1 -- 105
				end -- 105
			end -- 105
			row = row + 1 -- 104
		end -- 104
	end -- 104
	game:setBoard(fullValues) -- 109
	game:requestMove(DIR_LEFT) -- 110
	check(game.gameOver, "场景：无路可走时应进入终局状态") -- 111
	check(game.gameOverTitle ~= nil and game.gameOverTitle.visible, "场景：终局文本应可见") -- 112
	check(game.boardView.effects.scrim.visible, "场景：终局遮罩应可见") -- 113
	game:requestMove(DIR_UP) -- 116
	check(not game.gameOver, "场景：终局后请求移动应重开新局") -- 117
	check( -- 118
		game.board:tileCount() == 2, -- 118
		"场景：重开后应有 2 个水果" -- 118
	) -- 118
	check(not game.boardView.effects.scrim.visible, "场景：重开后遮罩应隐藏") -- 119
	game:setBoard(mergeValues) -- 121
	if game.hud.onRestart then -- 121
		game.hud.onRestart() -- 122
	end -- 122
	check( -- 123
		game.board:tileCount() == 2 and game.board.score == 0, -- 123
		"场景：HUD 重开应恢复初始棋盘" -- 123
	) -- 123
	host:removeFromParent() -- 124
	if Content:exist(scorePath) then -- 124
		Content:remove(scorePath) -- 125
	end -- 125
	local lines = {} -- 127
	lines[#lines + 1] = #failures == 0 and "passed" or "failed" -- 128
	lines[#lines + 1] = (("checks=" .. tostring(checks)) .. " failures=") .. tostring(#failures) -- 129
	do -- 129
		local i = 0 -- 130
		while i < #failures do -- 130
			lines[#lines + 1] = "FAIL " .. failures[i + 1] -- 131
			i = i + 1 -- 130
		end -- 130
	end -- 130
	return table.concat(lines, "\n") -- 133
end -- 22
return ____exports -- 22