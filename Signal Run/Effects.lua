local D=require("Dora")
local M={}
function M.attach(screen,mode)
	local shader="Shader/fs_signal.sc"
	if D.App.platform=="Web" then shader="Shader/fs_signal_web.bin"
	elseif D.App.platform=="macOS" then shader="Shader/fs_signal_metal.bin" end
	local fx=assert(D.SpriteEffect("builtin:vs_sprite",shader))
	local pass=assert(fx:get(1))
	local rect,tex=screen.textureRect,screen.texture
	pass:set("u_crop",rect.x/tex.width,rect.y/tex.height,rect.width/tex.width,rect.height/tex.height)
	screen.effect=fx
	local style=mode=="crt" and 1 or mode=="print" and 2 or 0
	local function update(t,strength,solar)
		pass:set("u_signal",t,strength or 0,style,0)
		if solar then
			pass:set("u_solar",solar.x,solar.y,solar.horizon,solar.tilt)
			pass:set("u_cameraEye",solar.ex,solar.ey,solar.ez,solar.heading)
			pass:set("u_cameraLens",solar.pitch,solar.roll,solar.azimuth,solar.elevation)
		end
	end
	update(0,0)
	return update
end
return M
