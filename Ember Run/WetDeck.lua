local D = require("Dora")
local MirrorCapture = require("MirrorCapture")

local WetDeck = {}

local function samePoint(a,b)
	return a and a.x == b.x and a.y == b.y and a.z == b.z
end

function WetDeck.new(paving,view,camera,hidden,sun,terrain,reflectionTerrain)
	-- Use the runway model's baked material in the Web Player.
	if D.App.platform == "Web" then return end
	local loaded, effect, pass = pcall(function()
		local shader = D.SpriteEffect("builtin:vs_sprite","Shader/fs_wet_deck.sc")
		return shader,shader:get(1)
	end)
	if not loaded or not pass then
		print("[EMBER RUN] Wet deck shader unavailable")
		return
	end
	local wetness = D.Texture2D("Art/Facility/Runway-Macro.png")
	local spill = D.Texture2D("Art/Facility/Runway-LampPools.png")
	if not wetness or not spill then return end
	local w,h = wetness.width,wetness.height
	local allocated, target = pcall(D.RenderTarget,w,h)
	if not allocated or not target then return end
	local surface = D.Sprite(wetness)
	local offscreen = D.Node()
	offscreen.visible = false
	D.Director.ui:addChild(offscreen)
	offscreen:addChild(surface)
	local eye,station,clock,rain,boost,craftX,hover,glow,title
	local nextFrame,previousTitle,previousWidth,previousHeight
	local previous,previousAim,previousUp,previousLens,previousAspect,previousClock
	local prevStation,prevRain,prevBoost,prevX,prevHover,prevGlow
	local clear = D.Color(0xff000000)
	surface.effect = effect
	surface.position = D.Vec2(w*.5,h*.5)
	pass:set("s_lampSpill",spill,1)
	pass:set("s_sceneMirror",spill,2)
	pass:set("u_mirrorEye",0,0,0,0)
	local capture = MirrorCapture.new(view,camera,pass,hidden,sun,terrain,reflectionTerrain)

	return {
		setFrame = function(position,distance,time,outdoor,afterburn,x,height,energy,atTitle)
			eye,station,clock,rain,boost,craftX,hover,glow,title = position,distance,time,outdoor,afterburn,x,height,energy,atTitle
		end,
		render = function()
			if not eye then return end
			local aspect = D.View.aspectRatio
			local size = D.App.bufferSize
			local resized = previousAspect ~= aspect or previousWidth ~= size.width or previousHeight ~= size.height
			local immediate = not nextFrame or resized or previousTitle ~= title
			-- Keep the mirror and its projection in lockstep with the atlas.
			if not immediate and clock < nextFrame-.0001 then return end
			local aim,up,lens = camera.target,camera.up,D.View.fieldOfView
			local mirrorChanged = immediate or not samePoint(previous,eye) or not samePoint(previousAim,aim)
				or not samePoint(previousUp,up) or previousLens ~= lens or prevStation ~= station
			local inputsChanged = rain ~= prevRain or boost ~= prevBoost or craftX ~= prevX or hover ~= prevHover or glow ~= prevGlow
			local rippling = rain > .01 and clock ~= previousClock
			if not mirrorChanged and not inputsChanged and not rippling then return end
			pass:set("u_eye",eye.x,eye.y,eye.z,1)
			pass:set("u_wetTime",clock,rain,boost,0)
			pass:set("u_craft",station,craftX,hover,glow)
			-- RenderTarget schedules the latest submission first on the GPU.
			-- Prepare the mirror projection before submitting the atlas below.
			local mirrorReady = mirrorChanged and capture.prepare(station)
			target:renderWithClear(surface,clear)
			if mirrorReady then capture.render() end
			if not previous then
				-- Dora creates a material slot for each 180 m pavement primitive.
				for slot = 0, paving.materialCount-1 do
					paving:getMaterial(slot):setEmissiveTexture(target.texture)
				end
			end
			previous,previousAim,previousUp,previousLens,previousAspect,previousClock = eye,aim,up,lens,aspect,clock
			prevStation,prevRain,prevBoost,prevX,prevHover,prevGlow = station,rain,boost,craftX,hover,glow
			previousTitle,previousWidth,previousHeight = title,size.width,size.height
			local interval = title and 1/20 or 1/30
			-- Carry sub-frame overshoot at odd refresh rates and drop missed deadlines.
			local deadline = not immediate and nextFrame+interval or 0
			nextFrame = deadline > clock and deadline or clock+interval
		end,
	}
end

return WetDeck
