-- Signal Run, Act I. The landscape is printed once in separate moving plates.
-- update() takes absolute film time so the same scene also works for frame export.
local Dora = require("Dora")
local Draw, V, Color = Dora.DrawNode, Dora.Vec2, Dora.Color
local sin, cos, pi = math.sin, math.cos, math.pi
local floor, max, min, abs, sqrt = math.floor, math.max, math.min, math.abs, math.sqrt

local P = {
	paper = 0xfff5e5c1, sunlit = 0xffffeecb, peach = 0xffe7b697,
	haze = 0xffb7ad95, hazeShade = 0xffa7a68d, far = 0xff879b91,
	farDark = 0xff748d84, blue = 0xff597f7d, mid = 0xff40696c,
	deep = 0xff294d52, ink = 0xff162f36, black = 0xff102932,
	ruby = 0xffb94532, red = 0xfff05a39, signal = 0xffff7952,
	lamp = 0xffffc77e, ice = 0xffd4e4cd, teal = 0xff79a59b,
}
local colors = {}
local function col(v)
	if not colors[v] then colors[v] = Color(v) end
	return colors[v]
end
local function alpha(rgb, a)
	return rgb % 0x1000000 + max(0,min(255,floor(a + 0.5))) * 0x1000000
end
local function draw(parent)
	local n = Draw()
	parent:addChild(n)
	return n
end
local function poly(n, c, ...)
	local coords, verts = {...}, {}
	for i = 1, #coords, 2 do verts[#verts + 1] = V(coords[i], coords[i + 1]) end
	n:drawPolygon(verts, col(c), 0, col(0))
end
local function rect(n,c,x,y,w,h)
	if w == 0 or h == 0 then return end
	poly(n,c,x,y,x+w,y,x+w,y+h,x,y+h)
end
local function dot(n,c,x,y,r)
	n:drawDot(V(x,y),r,col(c))
end
local function line(n,c,x1,y1,x2,y2,width)
	local dx, dy = x2-x1,y2-y1
	local len = sqrt(dx*dx+dy*dy)
	if len < 0.001 then return end
	local nx, ny = -dy*width/(2*len), dx*width/(2*len)
	poly(n,c,x1+nx,y1+ny,x2+nx,y2+ny,x2-nx,y2-ny,x1-nx,y1-ny)
end
-- A moving hairline needs a little coverage on either side of its centre.
-- Keep its integrated ink close to the printed width as the camera scales.
local function fineLine(n,c,x1,y1,x2,y2,width)
	local dx,dy=x2-x1,y2-y1
	local length=sqrt(dx*dx+dy*dy)
	if length<.001 then return end
	local half=width*.5+2
	local nx,ny=-dy*half/length,dx*half/length
	local edge=col(alpha(c,0))
	local core=col(alpha(c,floor(c/0x1000000)*min(1,width/half)))
	n:drawVertices({{V(x1-nx,y1-ny),edge},{V(x2-nx,y2-ny),edge},
		{V(x2,y2),core},{V(x1,y1),core}})
	n:drawVertices({{V(x1,y1),core},{V(x2,y2),core},
		{V(x2+nx,y2+ny),edge},{V(x1+nx,y1+ny),edge}})
end
local function band(n,x1,x2,y1,y2,c1,c2)
	n:drawVertices({{V(x1,y1),col(c1)},{V(x2,y1),col(c1)},
		{V(x2,y2),col(c2)},{V(x1,y2),col(c2)}})
end
local function arc(n,c,x,y,rx,ry,start,finish,w,count)
	count = count or max(3,math.ceil((finish-start)*max(rx,ry)/10))
	local x1, y1 = x + rx*cos(start), y + ry*sin(start)
	for i=1,count do
		local a = start + (finish-start)*i/count
		local x2,y2 = x+rx*cos(a),y+ry*sin(a)
		line(n,c,x1,y1,x2,y2,w)
		x1,y1=x2,y2
	end
end
local function unit(seed)
	local hashed = sin(seed * 12.9898 + 19.19) * 43758.5453
	return hashed - floor(hashed)
end

local function sky(n)
	band(n,-750,750,-400,380,P.peach,P.paper)
	-- High-altitude contrails and small airborne dust bleached into the paper.
	for i=1,28 do
		local x,y = -710+1410*unit(18+i*63), 55+330*unit(11+i*39)
		local w=22+165*unit(i*17)
		poly(n,alpha(P.sunlit,70), x,y, x+w,y+1, x+w+32,y+5, x+14,y+3)
	end
	for i=1,350 do
		local x,y = -660+1320*unit(i*73+151), -30+410*unit(i*191+931)
		rect(n,alpha(i%3==0 and P.ink or P.sunlit, i%3==0 and 22 or 105),x,y,0.6+2.2*unit(i*43),0.65)
	end
end

local function sundisc(n)
	local r=113
	-- Nine screenprinted cuts open gradually toward the horizon. Each edge
	-- feathers over one design unit, while a darker ink band separates cuts.
	local levels={{-r,180}}
	local feather=1.05
	for i=8,0,-1 do
		local depth=i/8
		local center=-7.8-12.1*i
		local halfCore=(2.65+3.0*depth-feather)/2
		local ink=255-66*depth*depth
		local cut=169-135*depth
		levels[#levels+1]={center-halfCore-feather,ink}
		levels[#levels+1]={center-halfCore,cut}
		levels[#levels+1]={center+halfCore,cut}
		levels[#levels+1]={center+halfCore+feather,ink}
	end
	levels[#levels+1]={0,255}
	levels[#levels+1]={r,255}
	for i=2,#levels do
		local lo,hi=levels[i-1],levels[i]
		local a0,a1=math.asin(lo[1]/r),math.asin(hi[1]/r)
		local count=math.ceil((a1-a0)/.09)
		local y=lo[1]
		local w=sqrt(max(0,r*r-y*y))
		local tint=col(alpha(P.red,lo[2]))
		for j=1,count do
			local angle=a0+(a1-a0)*j/count
			local top=j==count and hi[1] or r*sin(angle)
			local width=sqrt(max(0,r*r-top*top))
			local opacity=lo[2]+(hi[2]-lo[2])*(top-lo[1])/(hi[1]-lo[1])
			local upperTint=col(alpha(P.red,opacity))
			n:drawVertices({{V(-w,y),tint},{V(w,y),tint},
				{V(width,top),upperTint},{V(-width,top),upperTint}})
			y,w,tint=top,width,upperTint
		end
	end
	arc(n,alpha(P.ruby,100),0,0,119,119,0.28,1.5,0.9,31)
	arc(n,alpha(P.ruby,95),0,0,128,128,2.1,2.86,1,19)
	for i=14,26 do
		local y = (i-14)*4.8
		local lim = sqrt(r*r-y*y)
		local x = -lim + 8 + unit(i*121) * (lim*1.15)
		rect(n,alpha(P.sunlit,75),x,y,2+unit(i*12)*15,0.8)
	end
end

-- Each ridge uses a periodic profile, so the two printed strips fit at their seam.
local function ridge(n,width,base,amp,step,c,phase)
	local function height(x)
		local a=2*pi*x/width
		return base+amp*(0.36*sin(a*3+phase)+0.21*sin(a*7+1.8)+0.14*sin(a*13+phase*2))
	end
	local x1,y1=0,height(0)
	local count=math.ceil(width/step)
	for i=1,count do
		local x2=width*i/count
		local y2=height(x2)
		poly(n,c,x1,-390,x2,-390,x2,y2,x1,y1)
		x1,y1=x2,y2
	end
end

local function mountains(n,w)
	ridge(n,w,35,76,22,P.haze,1)
	ridge(n,w,15,69,20,P.hazeShade,2)
	for i=0,56 do
		local x=w*unit(333+i*219)
		local y=-5+unit(i*155+89)*19
		local len=7+unit(i*15)*48
		fineLine(n,alpha(P.sunlit,59),x,y,x+min(len,w-x),y,1.4)
	end
	ridge(n,w,-14,55,24,P.far,3)
end

local function antenna(n,x,y,h,c)
	fineLine(n,c,x,y,x,y+h,1.6)
	fineLine(n,c,x-9,y,x,y+h*0.58,1.1)
	fineLine(n,c,x+10,y,x,y+h*0.58,1.1)
	rect(n,c,x-5,y+h*0.70,10,1.9)
	dot(n,P.red,x,y+h,1.6)
end
local function crane(n,x,y,s)
	local function l(ax,ay,bx,by,w,c)
		fineLine(n,c or P.mid,x+ax*s,y+ay*s,x+bx*s,y+by*s,w*s)
	end
	l(0,0,0,68,4); l(11,0,0,68,2); l(-2,61,64,80,3)
	l(-23,71,15,61,3); l(-23,71,64,80,2); l(0,98,-22,71,1.3)
	l(0,98,64,80,1.3); l(0,67,0,98,2); l(48,78,48,52,1.2)
	rect(n,P.mid,x+44*s,y+49*s,9*s,4*s)
end
local function distantCity(n,w)
	-- The coast is punctuated by a shipyard, apartment stacks and cooling towers.
	for i=0,44 do
		local x=i*w/45 + unit(15+i*9)*13
		local y=-44; local ww=12+unit(191+i*61)*51
		local h=14 + unit(99+i*121)*44
		rect(n,P.farDark,x,y,ww,h)
		if i%4==0 then
			rect(n,P.farDark,x+ww*0.3,y+h,ww*0.48,8)
			fineLine(n,P.farDark,x+2,y+h,x+2,y+h+15,1.7)
		end
		if i%3==0 then
			for j=1,4 do fineLine(n,P.far,x+3,y+3+j*5,x+3+ww*.8,y+3+j*5,1.3) end
		end
	end
	crane(n,148,0,0.72); crane(n,210,-5,.60); crane(n,1135,-4,.61)
	-- Two listening stations bookend the harbor. The nearer dish has a curved
	-- wire backing, a suspended receiver, and a massive forked pivot.
	local cx,cy=782,79
	poly(n,P.farDark,cx-64,-40,cx-36,-40,cx+10,cy+4,cx,cy+10)
	poly(n,P.blue,cx-20,-38,cx-2,-38,cx+13,cy+5,cx+4,cy+8)
	local function rim(u)
		return cx-117+224*u, cy+86-81*u
	end
	local function belly(u)
		local x,y=rim(u)
		return x+5*sin(u*pi),y-49*sin(u*pi)
	end
	for j=0,15 do
		local u,v=j/16,(j+1)/16
		local ax,ay=rim(u); local bx,by=rim(v)
		local dx,dy=belly(u); local ex,ey=belly(v)
		poly(n,j%4==0 and P.far or P.farDark,ax,ay,bx,by,ex,ey,dx,dy)
		fineLine(n,P.blue,dx,dy,ex,ey,2.7)
		if j%2==1 then fineLine(n,P.blue,ax,ay,dx,dy,1.2) end
	end
	local ax,ay=rim(0); local bx,by=rim(1)
	fineLine(n,P.blue,ax,ay,bx,by,2)
	fineLine(n,P.farDark,cx+1,cy+39,cx+28,cy+91,2.5)
	fineLine(n,P.farDark,cx-83,cy+73,cx+28,cy+91,1.2)
	fineLine(n,P.farDark,cx+81,cy+14,cx+28,cy+91,1.3)
	poly(n,P.mid,cx+21,cy+89,cx+33,cy+85,cx+36,cy+92,cx+24,cy+98)
	dot(n,P.red,cx+29,cy+97,2)
	-- Egg-shaped radomes and a lattice transmission mast.
	for j=0,2 do
		local x=1168+j*37
		dot(n,P.farDark,x,20,11+j*2)
		rect(n,P.farDark,x-4,-28,8,46)
		fineLine(n,P.far,x-7,22,x+8,18,1.4)
	end
	for j=0,7 do
		local a=1-j/11; local b=1-(j+1)/11
		local x,y=1101,-19+j*14
		fineLine(n,P.farDark,x-14*a,y,x-14*b,y+14,1.9)
		fineLine(n,P.farDark,x+14*a,y,x+14*b,y+14,1.9)
		fineLine(n,P.farDark,x-14*a,y,x+14*b,y+14,1.3)
		fineLine(n,P.farDark,x+14*a,y,x-14*b,y+14,1.3)
	end
	antenna(n,1101,91,26,P.farDark)
	rect(n,P.farDark,0,-130,w,100)
end

local function building(n,x,y,w,h,kind)
	local top=y+h
	if kind==1 then
		-- Long deck with an exposed braced undercarriage and a signal tower.
		rect(n,P.mid,x+18,y,12,h*0.7); rect(n,P.deep,x+w-28,y,11,h*.7)
		for i=0,4 do
			local ax=x+18+i*(w-41)/5
			fineLine(n,P.mid,ax,y+3,ax+(w-41)/5,top-15,3)
		end
		poly(n,P.deep,x-9,top-8,x+w*0.77,top-8,x+w,top+5,x+2,top+5)
		poly(n,P.blue,x+2,top+5,x+w,top+5,x+w-14,top+11,x+12,top+11)
		rect(n,P.mid,x+22,top+10,w*.30,7)
		antenna(n,x+w*.46,top+12,27,P.deep)
		for j=1,7 do rect(n,P.teal,x+7+j*8,top-3,3,2) end
	elseif kind==2 then
		-- Poured concrete acoustic shell, broad in silhouette with offset fins.
		poly(n,P.mid,x,y,x+w,y,x+w-10,top-13,x+w*.65,top+18,x+13,top)
		poly(n,P.blue,x+13,top,x+w*.65,top+18,x+w*.60,top+24,x+8,top+7)
		poly(n,P.deep,x+w*.66,top+17,x+w-10,top-13,x+w,y,x+w*.77,y)
		for j=0,6 do
			fineLine(n,P.blue,x+9+j*6,y+3,x+13+j*6,top-5+j*1.6,1.3)
		end
	else
		rect(n,P.mid,x,y,w,h)
		poly(n,P.blue,x,top,x+w,top,x+w-8,top+5,x+7,top+5)
		rect(n,P.deep,x+w*.73,y,w*.27,h)
		for j=0,4 do rect(n,P.blue,x+3,y+5+j*5,w*.55,1.8) end
		rect(n,P.mid,x+6,top+5,w*0.45,4)
	end
end
local function pier(n,w)
	local y=-84
	-- Wide intervals preserve the surface-run silhouette behind the runner.
	building(n,26,y,121,45,1); building(n,202,y,61,34,3)
	building(n,271,y,88,61,2); building(n,376,y,100,31,1)
	building(n,590,y,152,58,1); building(n,760,y,65,40,3)
	building(n,902,y,140,76,2); building(n,1054,y,77,31,3)
	building(n,1194,y,100,45,1)
	poly(n,P.mid,0,y-9,w,y-9,w,y-1,0,y-1)
	for i=0,87 do
		local x=w*unit(99+i*84)
		local yy=-87-75*unit(i*55+117)
		fineLine(n,alpha(i%3==0 and P.ice or P.deep,72),x,yy,min(w,x+3+unit(i*63+111)*35),yy,1.3)
	end
end

local function seawall(n,w)
	-- A jagged dark breakwater, orange registration lights, and close-passing rails.
	ridge(n,w,-275,48,25,P.deep,0.7)
	ridge(n,w,-294,30,30,P.ink,2)
	for i=0,36 do
		local x=i*w/37 + 12*unit(i*63)
		local y=-287 - 11*sin(i*.54) - 8*unit(i*97)
		local width=13+28*unit(i*89+17)
		poly(n,P.deep,x,y-19,x+width*.91,y-21,x+width,y-6,x+width*.43,y+3)
		fineLine(n,alpha(P.teal,113),x+width*.43,y+3,x+width,y-5,1.4)
	end
	for i=0,13 do
		local x=18+i*w/14
		rect(n,P.ink,x,-331,4,37); fineLine(n,alpha(P.lamp,173),x-1,-292,x+5,-292,2)
	end
	rect(n,P.black,0,-336,w,8)
	rect(n,P.teal,0,-328,w,1.6)
	for i=0,23 do
		local x=i*w/24+2
		poly(n,P.deep,x,-361,x+9,-361,x+33,-336,x+24,-336)
	end
end

local function tiled(parent,width,fn)
	local result={}
	for i=1,2 do
		local tile=draw(parent)
		fn(tile,width)
		result[i]=tile
	end
	return function(scroll)
		local x=-640-(scroll%width)
		result[1].x=x
		result[2].x=x+width
	end
end

local function reflection(n)
	-- Sun glare breaks up into printed flecks, broadening toward the viewer.
	for j=1,152 do
		local u=unit(j*91+513)
		local y=-60-211*u
		local x=(unit(593+j*11)-.5)*(72+178*u)
		local width=(1+12*u)*(0.2+1.3*unit(j*519))
		fineLine(n,alpha(j%4==0 and P.signal or P.lamp,28+62*(1-u)),x,y,x+width,y,0.8+u)
	end
end

local function gliders(n)
	-- Distant gull silhouettes move independently of the printing plates.
	local marks={{-198,66,.8},{-158,76,.52},{-178,84,.61},{97,130,.41}}
	for _,m in ipairs(marks) do
		local x,y,k=m[1],m[2],m[3]
		poly(n,P.farDark,x-11*k,y+5*k,x-4*k,y+4*k,x,y,x+9*k,y+2*k,x+14*k,y+1*k,x,y-1.8*k)
	end
end

local function routes(n)
	for lane=-1,1 do
		local y=-97+lane*82
		fineLine(n,alpha(P.sunlit,75),-720,y,720,y,1.3)
		for i=0,46 do
			local x=-665+i*29
			fineLine(n,alpha(P.sunlit,142),x,y,x+5,y,1.5)
		end
	end
end

-- The gate is an extruded fourteen-sided collar. Split it on the vertical
-- plane through its centre so a crossing craft passes between the two walls.
local rimPoints={{0,1},{.48,.92},{.85,.61},{1,.22},{1,-.22},{.85,-.61},{.48,-.92},
	{0,-1},{-.48,-.92},{-.85,-.61},{-1,-.22},{-1,.22},{-.85,.61},{-.48,.92}}
local function rimBand(n,first,last,rx,ry,ix,iy,dx,dy,idx,idy,paint)
	for k=first,last do
		local a,b=rimPoints[k],rimPoints[k%#rimPoints+1]
		poly(n,type(paint)=="function" and paint(k) or paint,
			dx+a[1]*rx,dy+a[2]*ry,dx+b[1]*rx,dy+b[2]*ry,
			idx+b[1]*ix,idy+b[2]*iy,idx+a[1]*ix,idy+a[2]*iy)
	end
end
local function gateWall(n,index,front)
	local first,last=front and 1 or 8,front and 7 or 14
	-- The continuous dark undercoat and light inner lip keep the opening
	-- recognizable over sky, architecture, and dark water alike.
	rimBand(n,first,last,52,76,39,57,10,-3,10,-3,P.black)
	rimBand(n,first,last,52,76,52,76,0,0,10,-3,function(k)
		return (k<4 or k>11) and P.deep or P.ink
	end)
	rimBand(n,first,last,52,76,36.5,56,0,0,0,0,P.black)
	rimBand(n,first,last,50,73,40,60,0,0,0,0,function(k)
		if k<=3 or k>=12 then return P.paper end
		if k<=7 then return P.red end
		return P.ruby
	end)
	rimBand(n,first,last,42,63,38.5,58,0,0,0,0,P.signal)
	rimBand(n,first,last,38.5,58,37.5,57,0,0,0,0,P.sunlit)
	for k=first,last do
		local a=rimPoints[k]
		line(n,P.ink,a[1]*43,a[2]*64,a[1]*50,a[2]*73,1.3)
	end
	-- Cartridge on the near rim. Its one, two, or three lamp windows
	-- distinguish the three transmissions in silhouette as well as by lane.
	if front then
		poly(n,P.black,44,-18,56,-16,62,-9,61,12,55,18,44,15,40,8,40,-10)
		poly(n,P.deep,45,-13,55,-12,58,-7,57,10,49,14,44,10)
		for k=1,index do
			local y=(k-(index+1)/2)*7
			rect(n,P.lamp,46,y-1.6,7,3.2)
			rect(n,P.sunlit,46,y+.1,4,1.5)
		end
	else
		for k=1,3 do
			local x=-72-16*k
			line(n,P.deep,x-1,-5,x+5,0,3.7)
			line(n,P.deep,x+5,0,x-1,5,3.7)
			line(n,P.sunlit,x-1,-5,x+5,0,1.6)
			line(n,P.sunlit,x+5,0,x-1,5,1.6)
		end
	end
end

local function gateLamp(n)
	-- The sealed signal packet has a bright paper core and a dark keyline.
	poly(n,P.black,-12,0,0,16,13,0,0,-16)
	poly(n,P.signal,-9,0,0,12,10,0,0,-12)
	poly(n,P.sunlit,-7,0,0,10,3,1,0,-5)
end

local function aperture(parent,front)
	local n=draw(parent)
	local start=front and -pi/2 or pi/2
	local finish=start+pi
	for j=0,31 do
		local a,b=start+pi*j/32,start+pi*(j+1)/32
		poly(n,front and P.black or P.deep,
			75*cos(a),194*sin(a),75*cos(b),194*sin(b),
			57*cos(b),163*sin(b),57*cos(a),163*sin(a))
	end
	arc(n,P.red,-4,0,63,177,start,finish,4.5,48)
	arc(n,P.sunlit,-9,0,57,164,start,finish,2.5,48)
	for i=0,17 do
		local a=start+pi*i/18
		line(n,i%3==0 and P.lamp or P.teal,64*cos(a),179*sin(a),70*cos(a),188*sin(a),i%3==0 and 3 or 1.8)
	end
	if front then
		for _,y in ipairs({-187,187}) do
			poly(n,P.deep,-23,y-8,22,y-8,32,y+1,17,y+9,-22,y+9)
			rect(n,P.red,-16,y-4,27,8)
			rect(n,P.sunlit,1,y+1,7,2)
		end
	end
	return n
end

local function courier(n)
	-- Three separate lifting surfaces and a glazed cockpit keep the silhouette legible.
	-- Back stabilizer / far wing.
	poly(n,P.ink,-67,9,-83,49,-64,46,-19,16)
	poly(n,P.red,-66,13,-78,43,-65,40,-28,16)
	poly(n,P.paper,-69,36,-73,43,-64,40,-48,28)
	poly(n,P.ink,-32,13,-47,49,-28,46,12,16)
	poly(n,P.red,-30,15,-40,43,-29,41,-1,18)
	poly(n,P.ruby,-70,4,-95,-4,-80,-15,-30,-10)
	-- Main monocoque. Top is ivory, underside a dark warm red.
	poly(n,P.ink,-78,9,-57,17,-5,20,90,3,65,-7,-20,-15,-69,-11,-82,-4)
	poly(n,P.red,-74,6,-56,13,-3,17,83,3,63,-4,-21,-11,-66,-8)
	poly(n,P.sunlit,-56,13,-3,17,83,3,56,4,-23,11,-58,9)
	poly(n,P.ruby,-67,-5,-24,-3,67,1,43,-6,-20,-11,-66,-8)
	-- Cockpit & chrome spine.
	poly(n,P.black,-29,16,-17,27,2,28,28,17,43,11,6,14)
	poly(n,P.blue,-22,18,-14,24,0,25,17,18,2,18)
	poly(n,P.ice,-13,25,0,26,13,20,2,21)
	line(n,P.sunlit,5,24,27,15,1.3)
	-- Near delta wing is the identifiable paper-arrow motif.
	poly(n,P.ink,19,8,56,4,-30,-36,-72,-42,-50,-21,-55,-14)
	poly(n,P.paper,17,6,47,4,-32,-32,-63,-37,-43,-18)
	poly(n,P.red,8,3,24,4,-32,-23,-59,-34,-44,-19)
	poly(n,P.signal,8,3,-23,-12,-44,-19,-51,-24,-20,-15)
	poly(n,P.deep,12,3,28,4,-30,-22,-37,-23)
	for j=0,2 do
		line(n,P.ink,-43+j*5,-16+j*2,-38+j*5,-20+j*2,1.4)
	end
	-- A paired motor pod, then two aperture lights.
	poly(n,P.black,-87,0,-82,6,-55,9,-46,5,-55,0,-81,-4)
	poly(n,P.teal,-80,4,-57,7,-53,5,-74,3)
	rect(n,P.lamp,-84,-1,3,6)
	poly(n,P.ink,-65,-19,-58,-14,-36,-9,-29,-12,-48,-21)
	poly(n,P.red,-58,-17,-52,-15,-38,-12,-35,-13,-50,-18)
	for j=0,3 do rect(n,P.ink,-50+j*5,9.1,2.7,1.8) end
	line(n,P.paper,53,4,95,4,1)
	dot(n,P.red,91,4,1.4)
end

local function wake(n,t,lane,boost,angle)
	n:clear()
	local length=308+23*boost+3*sin(t*2.1)
	local c,s=cos(angle),sin(angle)
	local slope=s/c
	local function flamePoint(x,y) return V(c*x-s*y,s*x+c*y) end
	local function centre(u)
		-- The plume leaves on the motor axis and straightens downstream.
		return -length*slope*u*(1-u)^3-14*u*u + (6+6*u)*sin(u*5.4-t*2.4)*u + 2*sin(u*11+t*1.7)*u
			- lane*35*u*u
	end
	for i=0,17 do
		local u=i/18; local v=(i+1)/18
		local x1,x2=-length*u,-length*v
		local y1,y2=centre(u),centre(v)
		local h1,h2=(6+boost*2)*(1-u)^0.78,(6+boost*2)*(1-v)^0.78
		poly(n,alpha(P.red,205*(1-u)), x1,y1-h1,x2,y2-h2,x2,y2+h2,x1,y1+h1)
		line(n,alpha(P.sunlit,252*(1-u)),x1,y1+1,x2,y2+1,(3.7+boost*2.0)*(1-u)+0.4)
		if i<12 then
			line(n,alpha(P.sunlit,155*(1-u)),x1+7,y1-20+(i*.38),x2+7,y2-20+(i*.38),(1-u)*1.4+.4)
		end
	end
	local flame=3*sin(t*3.2)
	n:drawPolygon({flamePoint(1,4),flamePoint(-45-flame-boost*7,0),flamePoint(0,-3)},col(P.signal),0,col(0))
	n:drawPolygon({flamePoint(1,3),flamePoint(-25-flame*.55,0),flamePoint(1,-1)},col(P.sunlit),0,col(0))
	for i=1,17 do
		local u=(t*(.42+unit(i*137)*.45)+unit(i*41+91))%1
		local x=-1-u*length
		local y=centre(u)+u*(2*unit(i*173+51)-1)*34
		local w=3+u*(5+boost*3)
		rect(n,alpha(i%4==0 and P.signal or P.sunlit,min(1,u*10)*(1-u)*162),x,y,w,1.2+1.3*unit(i*45))
	end
end

local gateTimes={4,8,12}
local gateLanes={1,-1,0}
local function burst(n,x,y,p)
	if p<=0 or p>=1 then return end
	local u=1-(1-p)^2
	for i=0,19 do
		local a=2*pi*i/20+unit(i*19)*.13
		local r=13+u*(28+70*unit(i*139+93))
		local length=3+16*(1-p)
		line(n,alpha(i%3==0 and P.red or P.sunlit,(1-p)*240),x+cos(a)*r,y+sin(a)*r,
			x+cos(a)*(r+length),y+sin(a)*(r+length),1.2+(1-p)*2)
	end
end

local function gateEcho(n,x,y,age,hit,index)
	local duration=hit and .82 or .75
	if age<0 or age>=duration then return end
	local p=age/duration
	local u=1-(1-p)^2
	if hit then
		-- Two thin expanding sweeps plus directional sparks: the collected
		-- packet appears to release its energy into the courier's slipstream.
		for j=1,2 do
			local k=max(0,min(1,(p-(j-1)*.12)*1.45))
			if k>0 and k<1 then
				local strength=(1-k)*205
				local rx,ry=23+k*(138+j*12),29+k*(153+j*15)
				local c=alpha(j==1 and P.sunlit or P.signal,strength)
				arc(n,c,x,y,rx,ry,.13,pi-.10,2.8*(1-k)+.8,17)
				arc(n,c,x,y,rx,ry,pi+.13,2*pi-.10,2.8*(1-k)+.8,17)
			end
		end
		for j=1,29 do
			local a=2*pi*unit(index*503+j*89)
			local speed=84+131*unit(index*29+j*15)
			local dx=cos(a)*speed+31; local dy=sin(a)*speed*.83
			local px=x+cos(a)*18+u*dx; local py=y+sin(a)*22+u*dy-15*p*p
			local c=alpha(j%3==0 and P.signal or P.sunlit,243*(1-p))
			local trail=.03+.09*(1-p)
			line(n,c,px,py,px+dx*trail,py+dy*trail,1.4+3*(1-p))
			if j%4==0 then
				local r=1.4+2.9*(1-p)
				poly(n,c,px-r,py,px+1,py+r,px+r,py,px-1,py-r)
			end
		end
		if p<.30 then
			local power=1-p/.30
			poly(n,alpha(P.sunlit,215*power),x-39*power,y,x,y+15*power,x+57*power,y,x,y-14*power)
		end
	else
		-- A missed carrier loses lock: a red cross stays inside the gate
		-- while its broken packet drops into the water.
		local fade=min(1,p*11)*(1-p)
		for _,dir in ipairs({-1,1}) do
			line(n,alpha(P.black,240*fade),x-10,y-10*dir,x+10,y+10*dir,5.8)
			line(n,alpha(P.signal,255*fade),x-10,y-10*dir,x+10,y+10*dir,2.7)
		end
		for j=1,12 do
			local dx=(unit(j*149+index*19)-.5)*72
			local dy=10+24*unit(j*51)
			local px=x+dx*u; local py=y+dy*u-p*p*(38+36*unit(j*13))
			line(n,alpha(j%3==0 and P.lamp or P.red,220*(1-p)),px,py,px+dx*.05,py+3+4*p,1.3)
		end
	end
end

local M={}
function M.new(parent)
	local back=draw(parent)
	sky(back)
	local sun=draw(parent)
	sundisc(sun)
	local hills=tiled(parent,1400,mountains)
	local city=tiled(parent,1440,distantCity)
	local sea=draw(parent)
	band(sea,-740,740,-370,-59,P.deep,P.blue)
	rect(sea,alpha(P.ice,129),-740,-60,1480,1.5)
	local glare=draw(parent)
	reflection(glare)
	local birds=draw(parent)
	gliders(birds)
	local harbor=tiled(parent,1360,pier)
	local route=draw(parent)
	routes(route)
	local gates={}
	for i=1,3 do
		local back,signal=draw(parent),draw(parent)
		gateWall(back,i,false)
		gateLamp(signal)
		gates[i]={back=back,signal=signal}
	end
	local portal=aperture(parent,false)
	local exhaust=draw(parent)
	local ship=draw(parent)
	courier(ship)
	for i,g in ipairs(gates) do
		g.front=draw(parent)
		gateWall(g.front,i,true)
	end
	local portalNear=aperture(parent,true)
	local spray=draw(parent)
	local wall=tiled(parent,1360,seawall)

	local function update(t,lane,boost,lastHit,pitch)
		t=max(0,min(16,t))
		lane=max(-1,min(1,lane or 0)); boost=max(0,min(1,boost or 0))
		sun.x=345-t*2.8
		sun.y=137+sin(t*.13)*3
		glare.x=sun.x
		glare.opacity=.84
		birds.x=-t*9
		birds.y=9*sin(t*.61)
		hills(131+t*22); city(85+t*52); harbor(118+t*111)
		wall(127+t*320)
		for i,g in ipairs(gates) do
			local age=t-gateTimes[i]
			local x,y=-280-age*286,-97+82*gateLanes[i]
			local visible=x>-780 and x<800
			g.back.x,g.back.y,g.back.visible=x,y,visible
			g.front.x,g.front.y,g.front.visible=x,y,visible
			g.signal.x,g.signal.y=x,y
			g.signal.visible=visible and age<0
			if visible then
				local hit=lastHit
				if hit==nil then hit=abs(lane-gateLanes[i])<.48 end
				-- A 90 BPM pickup and its swung offbeat lead into the impact.
				local beat=max(0,1-abs(age+2/3)/.17)*.08+max(0,1-abs(age+(1-.585)*2/3)/.13)*.13
				local impact=(age>0 and age<.36) and sin(pi*age/.36)^2 or 0
				local pulse=1+beat*.25+(hit and .025 or -.018)*impact
				g.back.scaleX=pulse;g.back.scaleY=pulse;g.front.scaleX=pulse;g.front.scaleY=pulse
				local dim=(age>0 and not hit) and .64 or 1
				g.back.opacity=dim;g.front.opacity=dim
				g.signal.scaleX=1+beat*2+.09*sin(t*8.4)
				g.signal.scaleY=g.signal.scaleX
			end
		end
		portal.x=-280+(15.5-t)*286
		portal.y=-93
		portal.visible=portal.x<780 and portal.x>-800
		portalNear.x,portalNear.y,portalNear.visible=portal.x,portal.y,portal.visible
		local phase=max(0,min(1,(t-15.04)/.48))
		local shrink=1-phase*phase
		local sx=-280
		local sy=-97+lane*82+1.2*sin(t*1.4)
		ship.x=sx; ship.y=sy
		ship.scaleX=shrink; ship.scaleY=shrink
		pitch=pitch or 0
		ship.angle=-pitch
		ship.visible=phase<1
		exhaust.visible=phase<1
		exhaust.opacity=shrink
		if phase<1 then
			local a=math.rad(pitch)
			-- The motor outlet is (-82,2) in hull coordinates.
			exhaust.x=sx+(-82*cos(a)-2*sin(a))*shrink
			exhaust.y=sy+(-82*sin(a)+2*cos(a))*shrink
			exhaust.scaleX=shrink; exhaust.scaleY=shrink
			wake(exhaust,t,lane,boost,a)
		end
		spray:clear()
		for i,g in ipairs(gates) do
			local age=t-gateTimes[i]
			if age>=0 and age<.82 then
				local hit=lastHit
				if hit==nil then hit=abs(lane-gateLanes[i])<.48 end
				gateEcho(spray,g.front.x,g.front.y,age,hit,i)
			end
		end
		burst(spray,portal.x,portal.y,(t-15.42)/.75)
		-- Near-camera salt streaks, strongest when the player boosts.
		for i=1,10 do
			local x=690-((t*(225+23*i)+unit(i*115)*1440)%1440)
			local y=-294+unit(i*131+311)*270
			local len=8+unit(i*157)*(13+15*boost)
			rect(spray,alpha(P.sunlit,23+boost*22),x,y,len,1.8)
		end
	end
	update(0,0,0)
	return {update=update}
end
return M
