local D = require("Dora")
local World = require("World")

-- Reveal the native game when the desktop CLI starts it behind the editor.
if D.App.devMode and D.App.webIDEEnabled and D.App.platform == "macOS" then
	D.emit("AppWebView","/ide/hide",true)
end

local loading = D.Node()
D.Director.ui:addChild(loading)
D.Director.clearColor = D.Color(0xff131e24)
local title = assert(D.Label("Art/BarlowCondensed-SemiBoldItalic.ttf",84))
local status = assert(D.Label("sarasa-mono-sc-regular",22))
title.text, title.y = "EMBER RUN", 31
title.color = D.Color(0xffe7e5dc)
status.text, status.y = "装载航道  0%", -44
status.color = D.Color(0xffe9b370)
loading:addChild(title)
loading:addChild(status)
local scale = math.min(D.App.bufferSize.width/1080,D.App.bufferSize.height/660)
loading.scaleX,loading.scaleY = scale,scale
loading:schedule(D.once(function()
	-- Dora's launcher releases unused assets on the frame after leaving the old
	-- project. Let that sweep finish before scheduling the new imports.
	D.sleep(.10)
	local files = World.preload()
	local function updateProgress(progress)
		status.text = ("装载航道  %d%%"):format(math.floor(progress*100))
	end
	local webPreload
	if D.Cache then
		local okay = D.Cache:loadAsync(files,updateProgress)
		if not okay then
			status.text = "航道资源读取失败"
			for _, file in ipairs(files) do
				local report = D.Cache:getLoadDiagnostics(file)
				if report and report ~= "" and D.Cache:getLoadState(file) ~= "ready" then
					print("[EMBER RUN] "..report)
				end
			end
			return
		end
	elseif D.App.platform == "Web" then
		-- Each constructor populates the engine's cache. Keep the models hidden
		-- until Flight creates its own instances and yield between imports.
		webPreload = D.Node3D()
		webPreload.visible = false
		D.Director.entry.scene:addChild(webPreload)
		for i,file in ipairs(files) do
			local isModel = file:sub(-4) == ".glb"
			local asset
			if isModel then
				asset = D.Model3D(file)
				if asset then webPreload:addChild(asset) end
			else
				asset = D.Texture2D(file)
			end
			if not asset then
				print("[EMBER RUN] Failed to preload "..file)
				status.text = "航道资源读取失败"
				webPreload:removeFromParent()
				return
			end
			updateProgress(i/#files)
			D.sleep()
		end
	end
	require("Flight")
	if webPreload then webPreload:removeFromParent() end
	loading:removeFromParent()
end))
