local D = require("Dora")
local Route = require("Route")
local Vec3 = D.Vec3
local mirrorReach = 195

-- A full half-width bounds the route's lateral offset along world Z,
-- including the dry portal margins in the wet-deck atlas.
local entryLimit = -Route.tunnelIn-15.4
local exitLimit = -Route.tunnelOut+15.4

local function dot(a,b)
	return a.x*b.x+a.y*b.y+a.z*b.z
end

local function cross(a,b)
	return Vec3(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x)
end

local function subtract(a,b)
	return Vec3(a.x-b.x,a.y-b.y,a.z-b.z)
end

local function scale(v,factor)
	return Vec3(v.x*factor,v.y*factor,v.z*factor)
end

local function unit(v)
	return scale(v,1/math.sqrt(dot(v,v)))
end

local function mirrored(point,plane,normal)
	return subtract(point,scale(normal,2*dot(subtract(point,plane),normal)))
end

local MirrorCapture = {}

function MirrorCapture.new(view,camera,pass,hidden,sun,terrain,reflectionTerrain)
	local mirror = D.Camera3D()
	local clear = D.Color(0xff263640)
	local target, width, height
	local visibility = {}
	local hdrSupported,hdr = pcall(function() return view.hdrOutput end)
	hdrSupported = hdrSupported and type(hdr) == "boolean"
	local failed = false
	local function prepare(station)
		if failed then return end
		local aspect = D.View.aspectRatio
		if aspect <= 0 then return end

		local lens = D.View.fieldOfView
		local eye, aim = camera.position,camera.target
		-- Use the grade just ahead of the craft as the local water plane.
		local s = station + 17
		local plane = Route.point(s,0,0)
		local along = subtract(Route.point(s+1,0,0),Route.point(s-1,0,0))
		local across = subtract(Route.point(s,1,0),plane)
		local normal = unit(cross(across,along))
		local mirroredEye = mirrored(eye,plane,normal)
		local mirroredAim = mirrored(aim,plane,normal)
		local cameraUp = camera.up
		local mirrorUp = subtract(scale(normal,2*dot(cameraUp,normal)),cameraUp)
		local forward = unit(subtract(mirroredAim,mirroredEye))
		local right = unit(cross(forward,mirrorUp))
		local up = cross(right,forward)
		local halfY = math.tan(math.rad(lens)*.5)
		local zSpread = halfY*(aspect*math.abs(right.z)+math.abs(up.z))
		local entryUnseen = eye.z < entryLimit-mirrorReach
			or (mirroredEye.z < entryLimit and forward.z+zSpread < 0)
		local exitUnseen = eye.z > exitLimit+mirrorReach
			or (mirroredEye.z > exitLimit and forward.z-zSpread > 0)
		if entryUnseen and exitUnseen then
			pass:set("u_mirrorEye",0,0,0,0)
			return
		end

		local w,h = 384,math.floor(384/aspect)
		if h < 2 then return end
		if not target or width ~= w or height ~= h then
			local ok, nextTarget = pcall(D.RenderTarget,w,h)
			if not ok or not nextTarget then
				pass:set("u_mirrorEye",0,0,0,0)
				return
			end
			target,width,height = nextTarget,w,h
			target.camera = mirror
			pass:set("s_sceneMirror",target.texture,2)
		end
		local halfScale = .5/halfY
		mirror:lookAt(mirroredEye,mirroredAim,up)
		pass:set("u_mirrorEye",mirroredEye.x,mirroredEye.y,mirroredEye.z,1)
		pass:set("u_mirrorRight",right.x,right.y,right.z,halfScale/aspect)
		pass:set("u_mirrorUp",up.x,up.y,up.z,halfScale)
		pass:set("u_mirrorForward",forward.x,forward.y,forward.z,mirrorReach)
		pass:set("u_mirrorPlane",normal.x,normal.y,normal.z,dot(plane,normal))
		pass:set("u_mirrorTexel",1/w,1/h,0,0)
		return true
	end

	local function render()
		for i,node in ipairs(hidden) do
			visibility[i] = node.visible
			if visibility[i] then node.visible = false end
		end
		-- Swap the terrain groups for this capture, with the same per-section visibility.
		terrain.visible,reflectionTerrain.visible = false,true
		local shadows, visible = sun.castShadow, view.visible
		sun.castShadow, view.visible = false, true
		local wasHdr = hdrSupported and view.hdrOutput
		if wasHdr then view.hdrOutput = false end
		D.Director:pushCamera(mirror)
		local ok, reason = pcall(function() target:renderWithClear(view,clear) end)
		D.Director:popCamera()
		if wasHdr then view.hdrOutput = true end
		sun.castShadow, view.visible = shadows, visible
		for i,node in ipairs(hidden) do
			if visibility[i] then node.visible = true end
		end
		terrain.visible,reflectionTerrain.visible = true,false
		if not ok then
			failed = true
			pass:set("u_mirrorEye",0,0,0,0)
			print("[EMBER RUN] Scene reflection unavailable "..tostring(reason))
		end
	end
	return {prepare=prepare,render=render}
end

return MirrorCapture
