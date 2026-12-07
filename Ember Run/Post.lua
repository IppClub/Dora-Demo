local D = require("Dora")
local Route = require("Route")
local Post = {}

local function mix(a,b,t)
	return a+(b-a)*t
end

local function loadEffect(name)
	local ok,effect,pass = pcall(function()
		local shader = D.SpriteEffect("builtin:vs_sprite","Shader/fs_ember_"..name..".sc")
		return shader,shader:get(1)
	end)
	if ok and pass then return {effect=effect,pass=pass} end
	print("[EMBER RUN] Post shader unavailable: "..name)
end

local function targetAt(w,h,format,depth)
	local ok,target,texture = pcall(function()
		local rt
		if format then rt = D.RenderTarget(w,h,format,depth == true)
		else rt = D.RenderTarget(w,h) end
		return rt,rt and rt.texture
	end)
	if ok and texture then return target end
end

function Post.install(parent, camera, options)
	-- The Web Player draws the 3D scene directly to its canvas.
	if D.App.platform == "Web" then return function() end end
	options = options or {}
	local grade = loadEffect("grade")
	local extract = grade and loadEffect("bloom")
	local blur = extract and loadEffect("blur")
	local entry = D.Director.entry
	local wasVisible = entry.visible
	local hdrSupported,oldHdr = pcall(function() return entry.hdrOutput end)
	hdrSupported = hdrSupported and type(oldHdr) == "boolean"
	local exposure = options.exposure or 1.025
	local bloom = options.bloom or .29
	local vignette = options.vignette or .17
	local aa = options.antialias or .34
	local warm,pulse,aperture = .28,0,1
	local width,height = 0,0
	local target,display,tight,wide,hdr
	local offscreen = D.Node()
	offscreen.visible = false
	parent:addChild(offscreen)
	local black = D.Color(0xff000000)
	if grade then
		grade.pass:set("u_look",exposure,bloom,vignette,warm)
		grade.pass:set("u_fx",0,0,0,0)
	end
	local function setHDR(value)
		if not hdrSupported then return false end
		return pcall(function() entry.hdrOutput = value end)
	end
	local function surface(texture, effect, w,h)
		local sprite = D.Sprite(texture)
		sprite.effect = effect
		sprite.position = D.Vec2(w*.5,h*.5)
		sprite.scaleX,sprite.scaleY = w/texture.width,h/texture.height
		offscreen:addChild(sprite)
		return sprite
	end
	local function bloomLevel(texture, stage, divisor, rw,rh)
		if not stage then return end
		local w,h = math.max(1,math.floor(rw/divisor)),math.max(1,math.floor(rh/divisor))
		local rt
		if hdr then rt = targetAt(w,h,"RGBA16F") else rt = targetAt(w,h) end
		if not rt then return end
		stage.pass:set("u_filter",1/texture.width,1/texture.height,hdr and 1 or 0,0)
		return {target=rt,sprite=surface(texture,stage.effect,w,h)}
	end
	local function rebuild(w,h)
		if display then display:removeFromParent() end
		offscreen:removeAllChildren()
		width,height = w,h
		local renderScale = w > 1440 and math.max(0.68, math.min(0.80, 1520 / w)) or 1
		local rw = math.max(2, math.floor(w * renderScale + 0.5))
		local rh = math.max(2, math.floor(h * renderScale + 0.5))
		target,display,tight,wide,hdr = nil,nil,nil,nil,false
		if hdrSupported then
			local rt = targetAt(rw,rh,"RGBA16F",false)
			if rt and setHDR(true) then target,hdr = rt,true end
		end
		if not target then
			setHDR(false)
			target = targetAt(rw,rh)
		end
		if not target then
			entry.visible = wasVisible
			print(("[EMBER RUN] Scene grading target unavailable at %dx%d"):format(rw,rh))
			return
		end
		target.camera = camera
		local sceneTexture = target.texture
		tight = bloomLevel(sceneTexture,extract,4,rw,rh)
		if tight then wide = bloomLevel(tight.target.texture,blur,8,rw,rh) end
		local pass = grade.pass
		pass:set("s_bloomTight",tight and tight.target.texture or sceneTexture,1)
		pass:set("s_bloomWide",wide and wide.target.texture or sceneTexture,2)
		pass:set("u_frame",1/rw,1/rh,hdr and 1 or 0,aa)
		pass:set("u_levels",tight and 1 or 0,wide and 1 or 0,0,0)
		display = D.Sprite(sceneTexture)
		display.effect = grade.effect
		display.scaleX,display.scaleY = w/sceneTexture.width,h/sceneTexture.height
		parent:addChild(display,-1000)
		print(("[EMBER RUN] Post %s viewport=%dx%d render=%dx%d, bloom=%d"):format(hdr and "HDR" or "LDR",w,h,rw,rh,
			(tight and 1 or 0)+(wide and 1 or 0)))
	end

	local hook = D.Node()
	D.Director.postNode:addChild(hook)
	if grade then entry.visible = false end
	hook:onRender(function()
		local size = D.App.bufferSize
		local w,h = math.floor(size.width),math.floor(size.height)
		if w < 2 or h < 2 then return false end
		if grade and (w ~= width or h ~= height) then rebuild(w,h) end
		if target then
			-- RenderTarget prepends views. GPU order:
			-- mirror -> wet deck -> scene -> tight -> wide -> grade.
			if wide then wide.target:renderWithClear(wide.sprite,black) end
			if tight then tight.target:renderWithClear(tight.sprite,black) end
			entry.visible = true
			target:renderWithClear(entry,D.Director.clearColor)
			entry.visible = false
		end
		if options.renderWetDeck then options.renderWetDeck() end
		return false
	end)
	parent:slot("Cleanup",function()
		entry.visible = wasVisible
		if hdrSupported then setHDR(oldHdr) end
		hook:removeFromParent()
	end)

	return function(dt, state)
		if not grade then return end
		local hall,spill = Route.atmosphere(state.distance)
		local warmTarget = mix(mix(.28,.07,hall),.73,spill)
		local moving = not state.calm and state.mode ~= "pause"
		local follow = 1-math.exp(-dt*5)
		warm,pulse,aperture = mix(warm,warmTarget,follow),
			mix(pulse,moving and state.mode == "run" and state.boosting and 1 or 0,follow),
			mix(aperture,mix(1.02,.98,hall),follow)
		grade.pass:set("u_look",exposure*aperture,bloom+.085*pulse,vignette,warm)
		grade.pass:set("u_fx",moving and state.boosting and pulse or 0,0,0,state.calm and 0 or state.damageFlash)
	end
end

return Post
