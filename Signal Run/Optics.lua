-- The title object is an exploded transmission lens. Every face has an
-- authored material; the collar teeth and the indexing marks rotate separately.
local D = require("Dora")
local sin, cos, pi = math.sin, math.cos, math.pi
local max, min, floor = math.max, math.min, math.floor
local M = {}

local function profile(radius, bore, z, depth)
	return {{radius-4,z}, {radius,z+4}, {radius,z+depth-4}, {radius-4,z+depth},
		{bore+3,z+depth}, {bore,z+depth-3}, {bore,z+3}, {bore+3,z}}
end

function M.new(parent)
	local draw = D.DrawNode()
	parent:addChild(draw)
	local parts = {}
	local function collar(radius,bore,z,depth,count,palette,rate,teeth)
		local section = profile(radius,bore,z,depth)
		local faces = {}
		for i=0,count-1 do
			local a,b = i/count*2*pi,(i+1)/count*2*pi
			local notch = teeth and (i%12<2 and 9 or 0) or 0
			for j,p in ipairs(section) do
				local q=section[j%#section+1]
				local r1=p[1]-(j<=4 and notch or 0)
				local r2=q[1]-(j+1<=4 and notch or 0)
				local color=palette[j]
				if j==4 and i%12==0 then color={253,222,154} end
				if j==4 and teeth and i%12==1 then color={252,109,52} end
				faces[#faces+1]={{r1*cos(a),r1*sin(a),p[2]}, {r1*cos(b),r1*sin(b),p[2]},
					{r2*cos(b),r2*sin(b),q[2]}, {r2*cos(a),r2*sin(a),q[2]}, color, j}
			end
		end
		parts[#parts+1]={faces=faces,rate=rate}
	end
	local iron={{57,90,91},{24,46,53},{34,67,72},{108,147,140},{220,227,193},{38,69,71},{29,48,52},{25,44,48}}
	local rust={{244,122,63},{136,49,35},{223,77,39},{245,107,56},{246,152,79},{118,42,35},{175,60,40},{132,52,42}}
	local bone={{191,195,164},{84,109,111},{201,190,146},{249,227,174},{244,222,163},{97,109,96},{72,80,70},{89,103,90}}
	collar(194,155,-77,25,72,iron,.22,true)
	collar(173,123,-31,36,72,rust,-.31,true)
	collar(146,114,32,10,66,bone,.19,false)
	collar(113,75,64,27,60,iron,-.46,true)
	collar(87,69,112,13,48,rust,.46,false)
	local function update(t, zoom)
		draw:clear()
		local az= -.80 + .20*sin(t*.80)
		local tilt= -.56+.20*cos(t*.58)
		local bank= -.46+.12*sin(t*.63)
		local ca,sa,ct,st,cb,sb=cos(az),sin(az),cos(tilt),sin(tilt),cos(bank),sin(bank)
		local list={}
		for _,part in ipairs(parts) do
			local spin=t*part.rate
			local cp,sp=cos(spin),sin(spin)
			-- Project the same local point through an object-space spin and a
			-- shared lens tilt. Positive z points towards the viewer.
			local function project(p)
				local xx,yy=p[1]*cp-p[2]*sp,p[1]*sp+p[2]*cp
				local x2,z2=xx*ca+p[3]*sa,-xx*sa+p[3]*ca
				local y3,z3=yy*ct-z2*st,yy*st+z2*ct
				local fx,fy=x2*cb-y3*sb,x2*sb+y3*cb
				local k=zoom*760/(760-z3)
				return {fx*k,fy*k,z3}
			end
			for _,f in ipairs(part.faces) do
				local a,b,c,e=project(f[1]),project(f[2]),project(f[3]),project(f[4])
				local cross=(b[1]-a[1])*(c[2]-a[2])-(b[2]-a[2])*(c[1]-a[1])
				if cross < 0 then
					local light=min(1.21,max(.56,.91+(-a[1]*.35+a[2]*.7)/550))
					local m=f[5]
					local color=0xff000000+min(255,floor(m[1]*light))*65536+min(255,floor(m[2]*light))*256+min(255,floor(m[3]*light))
					list[#list+1]={z=(a[3]+b[3]+c[3]+e[3])*.25,p={D.Vec2(a[1],a[2]),D.Vec2(b[1],b[2]),D.Vec2(c[1],c[2]),D.Vec2(e[1],e[2])},color=D.Color(color)}
				end
			end
		end
		table.sort(list,function(a,b) return a.z<b.z end)
		for _,f in ipairs(list) do
			local p,k=f.p,f.color
			draw:drawVertices({{p[1],k},{p[2],k},{p[3],k},{p[4],k}})
		end
	end
	return update
end
return M
