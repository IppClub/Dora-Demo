-- SIGNAL RUN / The strait. All distances are in world units.
-- Each strip contains independent faceted polygons connected by degenerate vertices.
-- Dora's Grid submits actual XYZ vertices with perspective clipping and depth testing.
local Dora = require("Dora")
local Node, Grid, Vec2, Vec3 = Dora.Node, Dora.Grid, Dora.Vec2, Dora.Vec3
local Color = Dora.Color
local M = {}
local pi, sin, cos, abs = math.pi, math.sin, math.cos, math.abs

local function point(x,y,z) return {x,y,z} end
local function noise(i)
	local n = sin(i * 127.1 + 311.7) * 43758.5453
	return n - math.floor(n)
end
local function clamp(n) return math.max(0,math.min(1,n)) end
local function blend(a,b,t) return a+(b-a)*t end
local function smooth(t) t=clamp(t); return t*t*(3-2*t) end
local function lane(z) return 4.1*sin(z*.033-0.45) + 2.5*sin(z*.066+0.6) end
local function quad(f,a,b,c,d,col,cb,cc,cd)
	f[#f+1] = {a,b,c,d,col,cb or col,cc or col,cd or col}
end
local function tri(f,a,b,c,col,cb,cc)
	quad(f,a,b,c,c,col,cb,cc,cc)
end
-- Clip the faceted solid itself against the water. Flattening its submerged
-- vertices would create extra faces on the surface and duplicate front panels.
local function aboveWater(faces)
	local clipped={}
	local function waterEdge(a,b)
		local t=a[2]/(a[2]-b[2])
		return point(blend(a[1],b[1],t),0,blend(a[3],b[3],t))
	end
	for _,face in ipairs(faces) do
		local count=face[3]==face[4] and 3 or 4
		local submerged=false
		for i=1,count do
			if face[i][2]<0 then submerged=true; break end
		end
		if not submerged then
			local visible=false
			for i=1,count do if face[i][2]>0 then visible=true; break end end
			if visible then clipped[#clipped+1]=face end
		else
			local polygon={}
			local prev=face[count]
			for i=1,count do
				local next=face[i]
				if (prev[2]<0 and next[2]>0) or (prev[2]>0 and next[2]<0) then
					polygon[#polygon+1]=waterEdge(prev,next)
				end
				if next[2]>=0 then polygon[#polygon+1]=next end
				prev=next
			end
			for i=2,#polygon-1 do tri(clipped,polygon[1],polygon[i],polygon[i+1],face[5]) end
		end
	end
	return clipped
end
local function bankGeometry(faces,degrees)
	local a=math.rad(degrees)
	local co,si=cos(a),sin(a)
	local seen={}
	for _,face in ipairs(faces) do
		for i=1,4 do
			local p=face[i]
			if not seen[p] then
				seen[p]=true
				p[1],p[2]=p[1]*co-p[2]*si,p[1]*si+p[2]*co
			end
		end
	end
end
local function box(f,x,y,z,w,h,l,front,side,top)
	local a,b,c,d = point(x-w/2,y,z-l/2),point(x+w/2,y,z-l/2),point(x+w/2,y+h,z-l/2),point(x-w/2,y+h,z-l/2)
	local e,g,i,j = point(x-w/2,y,z+l/2),point(x+w/2,y,z+l/2),point(x+w/2,y+h,z+l/2),point(x-w/2,y+h,z+l/2)
	quad(f,a,b,c,d,front); quad(f,e,g,i,j,side)
	quad(f,a,e,j,d,side); quad(f,b,g,i,c,side); quad(f,d,c,i,j,top)
end
local colors={}
local function color(n,material)
	local value=(material or 255)*0x1000000+n
	if not colors[value] then colors[value]=Color(value) end
	return colors[value]
end
-- Preserve each pixel's visible material in the offscreen color attachment.
-- The final optical pass consumes alpha and returns an opaque film frame.
local skyMaterial,sunMaterial,waterMaterial,mirrorMaterial=32,80,128,176
local replace=Dora.BlendFunc("One","Zero")
local reflectionColors = {}
local function reflected(c)
	if not reflectionColors[c] then
		local r=math.floor(c/65536)%256
		local g=math.floor(c/256)%256
		local b=c%256
		-- The petroleum surface absorbs red, leaving a short blue-grey echo.
		reflectionColors[c]=math.floor(20+.21*r)*65536+math.floor(47+.22*g)*256+math.floor(58+.23*b)
	end
	return reflectionColors[c]
end
local function mesh(parent,faces,white,reflection,material)
	local g = Grid(white, #faces*4+1, 1)
	g.depthWrite=true
	if reflection then material=mirrorMaterial end
	if material then g.blendFunc=replace end
	parent:addChild(g)
	local function vertex(x,y,p,c)
		g:setPos(x+1,y+1,Vec2(p[1],p[2]),p[3])
		g:setColor(x+1,y+1,color(reflection and reflected(c) or c,material))
	end
	for i,s in ipairs(faces) do
		local x=(i-1)*4
		vertex(x,0,s[1],s[5]); vertex(x,1,s[1],s[5])
		vertex(x+1,0,s[1],s[5]); vertex(x+1,1,s[4],s[8])
		vertex(x+2,0,s[2],s[6]); vertex(x+2,1,s[3],s[7])
		vertex(x+3,0,s[2],s[6]); vertex(x+3,1,s[2],s[6])
	end
	-- Grid's generic sprite bounds consider XY only. A zero-area tail expands
	-- those bounds for the long perspective strips crossing the camera plane.
	local x=#faces*4
	for k=0,1 do
		local p=point(k==0 and -6000 or 6000,k==0 and -6000 or 6000,0)
		vertex(x+k,0,p,0); vertex(x+k,1,p,0)
	end
	return g
end

local function horizon()
	local f={}
	local r=1700
	local bands={{-65,0xf2b284},{0,0xf4b989},{80,0xef9b78},{235,0xbe777e},{520,0x565779},{1050,0x222c50},{2300,0x19253f}}
	for i=0,47 do
		local a,b=i*pi/24,(i+1)*pi/24
		for j=1,#bands-1 do
			local lo,hi=bands[j],bands[j+1]
			quad(f,point(r*sin(a),lo[1],r*cos(a)),point(r*sin(b),lo[1],r*cos(b)),
				point(r*sin(b),hi[1],r*cos(b)),point(r*sin(a),hi[1],r*cos(a)),lo[2],lo[2],hi[2],hi[2])
		end
	end
	return f
end

local solarDistance=1350
local solarRadius=solarDistance*math.tan(math.rad(5.15))
local function solarDisc()
	-- A disc normal to the astronomical sightline keeps its angular radius
	-- constant as the camera flies. The lower atmosphere absorbs its blue light.
	local f={}
	local function tint(y,x)
		local h=clamp((y+1)*.58)
		local limb=math.min(1,(x*x+y*y)^3)
		local r=255
		local g=math.floor(182+61*h-15*limb)
		local b=math.floor(109+85*h-22*limb)
		return r*65536+g*256+b
	end
	for i=0,67 do
		local a,b=-1+2*i/68,-1+2*(i+1)/68
		local ax=math.sqrt(math.max(0,1-a*a))
		local bx=math.sqrt(math.max(0,1-b*b))
		for j=0,5 do
			local lo,hi=-1+j/3,-1+(j+1)/3
			quad(f,point(lo*ax*solarRadius,a*solarRadius,0),point(hi*ax*solarRadius,a*solarRadius,0),
				point(hi*bx*solarRadius,b*solarRadius,0),point(lo*bx*solarRadius,b*solarRadius,0),
				tint(a,lo*ax),tint(a,hi*ax),tint(b,hi*bx),tint(b,lo*bx))
		end
	end
	return f
end

local function ridgeSilhouettes()
	local f={}
	for band=0,1 do
		local distance=band==0 and 810 or 485
		local col=band==0 and 0xc78b83 or 0xab7e80
		local base=-9
		local function peak(i)
			local a=i%150*pi/75
			local h=(3+11*noise(i%150+band*190)+8*sin(5*a+.8)^2+10*cos(11*a)^6)*(band==0 and 1.5 or .47)
			return point(distance*sin(a),h,distance*cos(a)),point(distance*sin(a),base,distance*cos(a))
		end
		for i=0,149 do
			local a,lowA=peak(i); local b,lowB=peak(i+1)
			quad(f,lowA,lowB,b,a,col)
		end
	end
	return f
end

local function clouds()
	local f={}
	-- Suspended sheets of haze sit between the player and the celestial body.
	-- As the route advances, they cross different parts of the luminous disc.
	for i=1,28 do
		local angle=(noise(i+45)-.5)*3.2
		local x,z=790*sin(angle),790*cos(angle)
		local y=72+noise(i+77)*182
		local w=7+noise(i+22)*67; local h=.5+1.4*noise(i+64)
		quad(f,point(x-w,y,z),point(x+w*.7,y+h*.2,z),point(x+w,y+h,z),point(x-w*.5,y+h*1.4,z),0xebac94)
	end
	for i=0,3 do
		local x,y,z=113+6*i,31+5.6*i,602+19*i
		local length=42-5.8*i
		local c=({0xe99d7e,0xf0ae86,0xedaa87,0xf4bd98})[i+1]
		quad(f,point(x-length,y,z),point(x+length*.58,y-.25,z),
			point(x+length,y+.42,z),point(x-length*.38,y+.94,z),c)
	end
	return f
end

local function water()
	local f={}
	-- Wide continuous water, lighter close to the atmospheric horizon.
	local rings={{0,0x153b4b},{60,0x24515c},{185,0x477478},{415,0x76918c},{950,0xb5a297},{1650,0xe1ac92}}
	for j=1,#rings-1 do
		local r,c=rings[j][1],rings[j][2]
		local s,d=rings[j+1][1],rings[j+1][2]
		for i=0,47 do
			local a,b=i*pi/24,(i+1)*pi/24
			quad(f,point(r*sin(a),0,r*cos(a)),point(r*sin(b),0,r*cos(b)),
				point(s*sin(b),0,s*cos(b)),point(s*sin(a),0,s*cos(a)),c,c,d,d)
		end
	end
	return f
end

local function rippleStrip()
	local f={}
	for i=1,1100 do
		local x=(noise(i+12)-.5)*250
		if i>580 then x=(noise(i+12)-.5)*70 end
		local z=(noise(i*3+10)-.5)*186
		local span=.18+noise(i*4+77)^3*3.8
		local w=.045+noise(i+98)^3*.28
		local c=({0x305d67,0x3f6a72,0x50777b,0x2a5563,0x6a8582})[1+i%5]
		quad(f,point(x-span,.026,z),point(x+span*.6,.026,z+w*.1),point(x+span,.026,z+w),point(x-span*.4,.026,z+w*1.15),c)
	end
	return f
end
local function rockCoast()
	local f={}
	for side=-1,1,2 do
		for i=1,28 do
			local z=(i-1)*25+noise(i)*10-90
			local x=side*(26+noise(i+75)*99)
			local w,h,l=4+noise(i+23)*16,1+noise(i+8)^2*10,3+noise(i+99)*12
			local a,b,c,d=point(x-w,0,z-l),point(x+w*.7,0,z-l*.7),point(x+w,0,z+l),point(x-w*.7,0,z+l*.9)
			local peak, ridge=point(x-w*.25,h,z+l*.1),point(x+w*.4,h*.73,z+l*.5)
			tri(f,a,b,peak,0x495964); tri(f,b,c,ridge,0x3b505c); tri(f,b,ridge,peak,0x627078)
			tri(f,c,d,ridge,0x455964);quad(f,d,a,peak,ridge,0x6f797a)
			quad(f,point(x-w-1,.04,z-l-.5),point(x+w*.7,.04,z-l*.7-.6),b,a,0x738d8b)
			if i%4==1 then
				box(f,x,h*.74,z,.48,h*.9+4,.52,0x6c6968,0x444f5b,0xc7aa92)
				box(f,x,h*1.64+3.5,z,.7,.6,.7,0xf67753,0xc05d4d,0xffc18e)
			end
		end
	end
	return f
end

-- Tapered cast-concrete modules. The circular gaps catch sky between the segments.
local function arch(variant,scale,bank)
	local f,lamps={},{}
	local rx=8.6*scale
	local ry=10.2*scale
	local cy=2.9*scale
	local depth=1.12*scale
	local count=22
	local function arc(a,r,z)
		return point(sin(a)*rx*r,cy+cos(a)*ry*r,z)
	end
	for i=-8,7 do
		local a=(i+.035)*2*pi/count
		local b=(i+.965)*2*pi/count
		local rib=(i+32)%4==0
		local out=rib and 1.25 or 1.19
		local front=-depth*(rib and 1.19 or 1)
		local rear=depth
		local A,B,C,D = arc(a,1,front),arc(b,1,front),arc(b,out,front),arc(a,out,front)
		local E,F,G,H = arc(a,1,rear),arc(b,1,rear),arc(b,out,rear),arc(a,out,rear)
		local light=cos((a+b)/2+.7)
		local frontColor=variant==2 and (light>.1 and 0xc7745c or 0x975a59) or (light>.12 and 0xe8c297 or 0xb89a88)
		local edge=light>.4 and 0xd1ab8a or 0x6c6b73
		local inner=light>.1 and 0x485866 or 0x778083
		quad(f,A,B,C,D,frontColor);quad(f,E,F,G,H,0x807b78)
		quad(f,A,B,F,E,inner);quad(f,D,C,G,H,edge)
		quad(f,A,D,H,E,0x696570);quad(f,B,C,G,F,0x9d8b83)
		local z=front-.055
		quad(f,arc(a,1.018,z),arc(b,1.018,z),arc(b,1.042,z),arc(a,1.042,z),i%4==0 and 0xffdd9a or 0xeb6d4e)
		if i>=-5 and i<=4 then
			-- Each emitter hangs clear of the concrete and runs along the inner lip.
			local m=(a+b)*.5
			local faceZ=front-.16
			quad(lamps,arc(m-.071,.975,faceZ),arc(m+.045,.975,faceZ),
				arc(m+.07,.994,faceZ),arc(m-.048,.994,faceZ),0xffad65,0xffe9ac,0xfff1c6,0xffb978)
		end
		if variant==2 and (i==-5 or i==-4 or i==3 or i==4 or i==0) then
			-- Long dorsal collector fins differentiate the relay gates from the stone bridges.
			local m=(a+b)/2
			local tip=arc(m+.05,1.53,rear+1.8)
			local heel=arc(a,out,front+.16)
			local toe=arc(b,out,front+.16)
			tri(f,heel,toe,tip,0xbb795f);tri(f,heel,tip,H,0x8b6969);tri(f,toe,G,tip,0x675f64)
		elseif variant==1 and i==0 then
			local m=(a+b)/2
			box(f,sin(m)*rx*out,cy+cos(m)*ry*out,rear*.25,.14*scale,1.5*scale,.19*scale,0x77636a,0x6a6170,0xe9a372)
		end
		if rib then
			local m=(a+b)/2
			quad(f,arc(m-.016,1.08,z),arc(m+.016,1.08,z),arc(m+.016,1.18,z),arc(m-.016,1.18,z),0x685d61)
		end
	end
	-- Cant the arch before clipping it. The piers stay plumb on the sea bed.
	bankGeometry(f,bank)
	bankGeometry(lamps,bank)
	for s=-1,1,2 do
		local x=s*rx
		box(f,x,-.3,-.05,2.7*scale,2.1*scale,5.2*scale,0xb3947d,0x52616a,0xc1a58a)
		box(f,x,1.8*scale,-.05,2.1*scale,.35,4.6*scale,0x687079,0x52616a,0xc4a58b)
		box(f,x,2.06*scale,-1.9*scale,.52,.18,.7,0xfd935f,0xbe6555,0xffcc89)
	end
	return aboveWater(f),lamps
end

local function pylon()
	local f={}
	box(f,0,-.2,0,4.6,.9,7.2,0x778183,0x4d6770,0x9c9b8b)
	box(f,0,.7,0,3.7,1.4,5.5,0xa59384,0x53626c,0xb2a48f)
	local function face(w,y,offset,z) return point(w+offset,y,z) end
	local a,b,c,d=face(-1.35,2,0,-1.4),face(1.35,2,0,-1.4),face(1.35,2,0,1.4),face(-1.35,2,0,1.4)
	local e,g,h,k=face(-.65,13,1.4,-.8),face(.65,13,1.4,-.8),face(.65,13,1.4,.8),face(-.65,13,1.4,.8)
	quad(f,a,b,g,e,0xc7a487);quad(f,b,c,h,g,0x5d6870);quad(f,d,c,h,k,0x7c7b78);quad(f,a,d,k,e,0x888983)
	quad(f,e,g,h,k,0xe5bd93)
	for i=0,3 do
		local y=3+i*1.75; local x=(y-2)*1.4/11
		box(f,x,y,-1.43+(y-2)*.6/11,1.44,.165,.11,0x6e7271,0x616a6d,0x9c9082)
	end
	box(f,1.4,12.8,0,1.9,.51,2.1,0xf17c54,0x9c625a,0xffb47c)
	box(f,1.4,13.28,0,.19,3.9,.2,0x60646d,0x495466,0x9a887d)
	box(f,1.4,17.09,0,.24,.36,.25,0xffb77d,0xca7964,0xffda8b)
	return f
end

local function courier()
	local f={}
	local nose=point(0,.09,3.6)
	local spine=point(0,.53,1.15)
	local aft=point(0,.46,-1.76)
	local endTip=point(0,-.26,-2.37)
	for s=-1,1,2 do
		local function p(x,y,z) return point(s*x,y,z) end
		local shoulder=p(.74,.04,.5)
		local hip=p(.71,.04,-2.10)
		local lowN=p(.45,-.27,.77)
		local lowA=p(.50,-.30,-2.08)
		tri(f,nose,shoulder,spine,s<0 and 0xf9eaca or 0xd9b99a)
		quad(f,spine,shoulder,hip,aft,s<0 and 0xe7d6b7 or 0xc6ad98)
		tri(f,aft,hip,endTip,0x9a8f86);quad(f,shoulder,lowN,lowA,hip,0xa66056)
		tri(f,nose,lowN,shoulder,0xc65c51);tri(f,nose,lowN,p(0,-.30,.1),0x694f57)
		quad(f,lowN,lowA,endTip,p(0,-.30,.1),0x4e5059)
		-- Broad broken-arrow wing silhouette, folded down at the tips.
		local root=p(.47,.035,.92)
		local tip=p(2.48,-.24,-1.68)
		local tipTail=p(2.19,-.20,-2.02)
		local elbow=p(1.06,.01,-1.70)
		quad(f,root,tip,tipTail,elbow,s<0 and 0xf06443 or 0xf4daba)
		tri(f,root,elbow,hip,0xbfae9c)
		tri(f,root,p(1.20,.035,-.53),elbow,s<0 and 0xffbc86 or 0xf9eed0)
		quad(f,tip,tipTail,p(2.16,-.30,-2.02),p(2.49,-.33,-1.68),0x603f48)
		quad(f,p(.91,.046,.28),p(1.48,-.036,-.48),p(1.52,-.042,-.61),p(.95,.045,.13),s<0 and 0xffca91 or 0xe07555)
		for j=0,2 do
			local x=1.57+j*.16
			quad(f,p(x,-.071-j*.021,-1.34),p(x+.065,-.077-j*.021,-1.34),p(x+.21,-.081-j*.021,-1.52),p(x+.14,-.074-j*.021,-1.52),s<0 and 0x623f46 or 0x656673)
		end
		-- Twin turbine shoulders, high stabilisers and inset exhausts.
		quad(f,p(.61,.08,-.5),p(.98,-.005,-.94),p(.92,.01,-2.42),p(.57,.09,-2.23),0x9b6057)
		quad(f,p(.60,.08,-.48),p(.79,.29,-.94),p(.76,.24,-2.29),p(.57,.09,-2.22),0xe7be9a)
		quad(f,p(.79,.29,-.94),p(.98,-.005,-.94),p(.92,.01,-2.42),p(.76,.24,-2.29),0xb48672)
		quad(f,p(.57,.09,-2.22),p(.76,.24,-2.29),p(.92,.01,-2.42),p(.70,-.16,-2.40),0x363d4a)
		quad(f,p(.63,.067,-2.30),p(.755,.15,-2.35),p(.846,.025,-2.425),p(.715,-.065,-2.42),0xffbb74)
		tri(f,p(.76,.20,-1.03),p(1.01,.90,-2.21),p(.79,.19,-2.08),s<0 and 0xee6b4e or 0xe0c2a3)
		tri(f,p(1.01,.90,-2.21),p(1.06,.85,-2.28),p(.79,.19,-2.08),0x61535a)
		tri(f,p(.968,.77,-2.01),p(1.006,.88,-2.19),p(.961,.72,-2.05),0xffba79)
		-- Canopy planes follow the fuselage ridge.
		local wind=p(0,.245,2.48)
		local crest=p(0,.73,.46)
		local sill=p(.48,.254,.30)
		local rear=p(.38,.32,-.64)
		local back=p(0,.52,-.91)
		tri(f,wind,sill,crest,s<0 and 0x5c9a96 or 0x345765)
		quad(f,crest,sill,rear,back,s<0 and 0x2c565f or 0x1d3546)
		quad(f,p(.095,.566,1.09),p(.28,.36,1.05),p(.285,.368,.99),p(.10,.577,1.02),0xe1c59f)
		quad(f,p(.22,.49,-.92),p(.37,.392,-.94),p(.43,.335,-1.63),p(.29,.427,-1.72),0xbd5a48)
		for j=0,3 do
			local q=-1.11-j*.13
			quad(f,p(.09,.485,q),p(.23,.452,q),p(.225,.45,q-.043),p(.09,.484,q-.043),0x60585d)
		end
	end
	-- Recessed vent at the stern, surrounded by a warm-metal frame.
	local function vent(x,y,z) return point(x,y,z) end
	quad(f,vent(-.46,-.18,-2.28),vent(.46,-.18,-2.28),vent(.35,.16,-2.22),vent(-.35,.16,-2.22),0x927d73)
	quad(f,vent(-.35,-.13,-2.33),vent(.35,-.13,-2.33),vent(.28,.11,-2.29),vent(-.28,.11,-2.29),0x37444d)
	for j=0,2 do
		local y=-.095+j*.07
		quad(f,vent(-.27,y,-2.34),vent(.27,y,-2.34),vent(.26,y+.018,-2.33),vent(-.26,y+.018,-2.33),0xd98358)
	end
	return f
end
local function exhaust()
	local f={}
	for s=-1,1,2 do
		local x=s*.74
		local tail=point(x,-.015,-4.44)
		tri(f,point(x-.14,.04,-2.30),point(x+.14,.04,-2.30),tail,0xffcf83,0xfff0ae,0xe06545)
		tri(f,point(x+.14,.04,-2.30),point(x,-.09,-2.32),tail,0xf48e55,0xffce76,0xce554c)
	end
	return f
end
local function spark()
	local faces={}
	local nose=point(0,0,.46)
	local tail=point(0,0,-.55)
	local l,r=point(-.065,0,.07),point(.065,0,.07)
	local crest=point(0,.07,.07)
	tri(faces,nose,l,crest,0xffe6a0,0xffad65,0xffffca)
	tri(faces,nose,crest,r,0xffe6a0,0xffffca,0xffb175)
	tri(faces,tail,l,crest,0xcb6956,0xffad65,0xffec99)
	tri(faces,tail,crest,r,0xcb6956,0xffec99,0xf2a36a)
	return faces
end
local function wake()
	local f={}
	for s=-1,1,2 do
		for i=0,14 do
			local a=i/15; local b=(i+.8)/15
			local x=1.0+a*2.1;local y=1.0+b*2.1
			local c=i<4 and 0xa3b8a5 or (i<9 and 0x698e8c or 0x487178)
			quad(f,point(s*x,.073,-1-a*10),point(s*(x+.09),.073,-1-a*10),point(s*(y+.27),.073,-1-b*10),point(s*y,.073,-1-b*10),c)
		end
	end
	return f
end

local function distance(t)
	return 12.4*t+.145*t*t
end

-- Side offset, camera height above sea and trailing distance. The carriage
-- glides within each shot. Distance and viewpoint change on musical accents.
local cameraRail={
	{0,-5.0,6.3,12.3}, {6.4,-1.2,6.0,13.0}, {8.8,-.45,5.85,12.9},
	{13.85,5.3,6.45,11.35}, {18.8,-1.05,6.65,13.0}, {21.6,.25,5.95,12.5},
	{24,.8,7.05,14.2}
}
local function followRail(rail,t)
	for i=2,#rail do
		local b=rail[i]
		if t<=b[1] then
			local a=rail[i-1]
			local f=clamp((t-a[1])/(b[1]-a[1]))
			-- Zero velocity and acceleration at either end of a dolly move.
			f=f*f*f*(10+f*(-15+6*f))
			return blend(a[2],b[2],f),blend(a[3],b[3],f),blend(a[4],b[4],f)
		end
	end
	local b=rail[#rail]
	return b[2],b[3],b[4]
end
-- Each shot adds a dolly path to the underlying channel carriage.
-- Columns are time, lateral offset, elevation and trailing distance.
local openingDolly={{0,-1.2,1.0,4.5},{3,-2.4,-.35,.9},{8,.4,.8,3.2}}
local chaseDolly={{8,.3,-.55,-2.7},{11.5,-1.8,-1.1,-1.1},{16,1.5,.05,-2.2}}
local revealDolly={{16,1.15,1.2,4.8},{19.9,-1.6,3.5,7.0}}
local finishDolly={{20,-.3,-.25,-1.5},{22.2,1.15,-.9,-3.0},{24,.4,1.35,.9}}

local function cameraShot(t)
	if t<8 then return followRail(openingDolly,t) end
	if t<16 then return followRail(chaseDolly,t) end
	if t<20 then return followRail(revealDolly,t) end
	return followRail(finishDolly,t)
end

local function cameraLane(z)
	-- Follow the long sweep of the channel. The courier can move inside
	-- the frame without causing the entire horizon to follow its controls.
	return 3.75*sin(z*.033-.45)+1.30*sin(z*.066+.6)
end
local tanHalfFov=math.tan(math.rad(24))
local aspect=16/9

local function new(parent)
	local white = Dora.Texture2D("Model/White.png")
	assert(white, "SIGNAL RUN requires Model/White.png")
	local target = Dora.RenderTarget(1920,1080)
	local camera = Dora.Camera3D("Signal Run / strait")
	camera:lookAt(Vec3(0,0,0),Vec3(0,0,1),Vec3(0,1,0))
	target.camera = camera
	local screen = Dora.Sprite(target.texture)
	screen.blendFunc=replace
	screen.scaleX,screen.scaleY=2/3,2/3
	parent:addChild(screen)
	-- The hidden holder owns an offscreen-only tree during the two preceding acts.
	local holder = Node()
	holder.visible=false
	parent:addChild(holder)
	local function child(p)
		local n=Node()
		p:addChild(n)
		return n
	end
	local frame=child(holder)
	local bank=child(frame)
	local pitch=child(bank)
	local yaw=child(pitch)
	local world=child(yaw)
	local skyMesh=mesh(world,horizon(),white,false,skyMaterial)
	local sun=mesh(world,solarDisc(),white,false,sunMaterial)
	local ridges=mesh(world,ridgeSilhouettes(),white)
	ridges.z=135
	local vapor=mesh(world,clouds(),white,false,skyMaterial)
	local seaMesh=mesh(world,water(),white,false,waterMaterial)
	seaMesh.depthWrite=false
	local reflection=child(world)
	reflection.scaleY=-.72
	reflection.y=-.004
	-- All shore geometry ends exactly at the water plane. The single color
	-- pass can now sit behind both the clipped solids and their mirrored meshes.
	local coastFaces=aboveWater(rockCoast())
	mesh(world,coastFaces,white)
	mesh(reflection,coastFaces,white,true)
	local ripples={}
	local rippleFaces=rippleStrip()
	for i=1,3 do ripples[i]=mesh(world,rippleFaces,white,false,waterMaterial) end
	local function place(m,x,y,z)
		m.x,m.y,m.z=x,y,z
		return m
	end
	local gates={{2.95,1,1.16,-14},{5.9,1,.92,13},{8.2,2,.88,-9},{10.4,1,1.04,8},{13.25,2,1.55,-31},{16.9,1,.96,14},{18.8,2,.92,-14}}
	local lights,landmarks={},{}
	local function registerLandmark(node,z)
		landmarks[#landmarks+1]={node=node,z=z}
	end
	local function placeGate(z,crossing,variant,scale,turn,tilt)
		local shape,lamps=arch(variant,scale,tilt)
		for _,p in ipairs({world,reflection}) do
			local node=place(mesh(p,shape,white,p==reflection),lane(z),0,z)
			node.angleY=turn
			registerLandmark(node,z)
		end
		local lamp=place(mesh(world,lamps,white),lane(z),0,z)
		lamp.angleY=turn
		lights[#lights+1]={lamp=lamp,crossing=crossing}
	end
	for i,g in ipairs(gates) do
		placeGate(distance(g[1]),g[1],g[2],g[3],g[4],(i%2==0 and -1 or 1)*4.5)
	end
	local finishZ=distance(22)
	for i=0,3 do
		local z=finishZ+i*3.2
		placeGate(z,22+i*.17,i%2+1,1.22-i*.11,2*i,0)
	end
	local towerFaces=aboveWater(pylon())
	for i=0,15 do
		local z=13+i*25
		local s=i%2==0 and -1 or 1
		local scale=.55+noise(i+8)*.72
		for _,p in ipairs({world,reflection}) do
			local node=place(mesh(p,towerFaces,white,p==reflection),lane(z)+s*(10+noise(i)*10),0,z)
			node.scaleX,node.scaleY,node.scaleZ=scale,scale,scale
			node.angleY=s*(12+i%4*13)
			registerLandmark(node,z)
		end
	end
	local ship=child(world)
	local craftFaces=courier()
	mesh(ship,craftFaces,white)
	local hullReflection=mesh(reflection,craftFaces,white,true)
	local nozzle=child(ship)
	nozzle.z=-2.39
	local plume=mesh(nozzle,exhaust(),white)
	plume.z=2.39
	local spray=mesh(world,wake(),white,false,waterMaterial)
	local exhaustSparks={}
	local sparkFaces=spark()
	for side=-1,1,2 do
		for i=0,5 do
			local particle=mesh(ship,sparkFaces,white)
			local offbeat=i%2==1
			exhaustSparks[#exhaustSparks+1]={node=particle,side=side,
				delay=(math.floor(i/2)+(offbeat and .585 or 0))*(2/3),
				life=offbeat and .49 or .66, drift=noise(i+side*7)*.8+.3}
		end
	end

	local solar={x=.5,y=.5,horizon=.5,tilt=0,ex=0,ey=6,ez=0,heading=0,pitch=0,roll=0,azimuth=0,elevation=0}
	local function update(t,steer,boost,look)
		steer=math.max(-1,math.min(1,steer or 0)); boost=clamp(boost or 0)
		look=math.max(-1,math.min(1,look or 0))
		local z=distance(t)
		local speed=12.4+.29*t
		local phase1,phase2=z*.033-.45,z*.066+.6
		local laneSlope=4.1*.033*cos(phase1)+2.5*.066*cos(phase2)
		local curvature=-4.1*.033^2*sin(phase1)-2.5*.066^2*sin(phase2)
		local x=lane(z)+.23*sin(t*.70-.25)+steer*2.6
		local y=3.06+.29*sin(t*.53-.20)+.15*sin(t*.87+.25)
		place(ship,x,y,z)
		ship.angleY=math.deg(math.atan(laneSlope))*.86+steer*2.4
		ship.angleX=math.deg(math.atan((.29*.53*cos(t*.53-.20)+.15*.87*cos(t*.87+.25))/speed))+.75*sin(t*.52)
		ship.angle=-math.deg(math.atan(curvature*speed*speed/17.5))-steer*17
		place(hullReflection,x,y,z)
		hullReflection.angle,hullReflection.angleX,hullReflection.angleY=ship.angle,ship.angleX,ship.angleY
		-- Two staggered pulses per 90 BPM beat, matching the record's swung eighths.
		local beat=2/3
		local tick=t/beat
		local kick=(.5+.5*cos(2*pi*(tick-.04)))^5
		nozzle.scaleZ=.98+.21*boost+.12*kick
		for _,spark in ipairs(exhaustSparks) do
			local age=(t-spark.delay)%(3*beat)
			local node=spark.node
			node.visible=age<spark.life
			if node.visible then
				local u=age/spark.life
				local fade=smooth(u/.13)*(1-smooth((u-.60)/.40))
				local size=(.88+.15*boost)*fade
				node.x=spark.side*(.74+.43*u*u*spark.drift)
				node.y=-.03+u*u*.40*spark.drift
				node.z=-2.65-(4.7+boost*1.6)*u
				node.scaleX,node.scaleY,node.scaleZ=size,size,fade*(.51+u*.73+boost*.08)
			end
		end
		for _,s in ipairs(lights) do
			local envelope=smooth(1-abs(t-s.crossing)/1.55)
			s.lamp.visible=envelope>0
			if s.lamp.visible then s.lamp.opacity=envelope*(.64+.27*kick) end
		end
		place(spray,x,0,z)
		spray.angleY=ship.angleY

		local side,ey,trail=followRail(cameraRail,t)
		local offset,lift,pullback=cameraShot(t)
		side,ey,trail=side+offset,ey+lift,trail+pullback
		local ex=cameraLane(z-2)+side
		local ez=z-trail
		local tx,ty,tz=cameraLane(z+5)+side*.055,3.83+.10*sin(t*.38),z+4.6
		local roll=-64*curvature+.085*side
		local dx,dy,dz=tx-ex,ty-ey,tz-ez
		local horizontal=math.sqrt(dx*dx+dz*dz)
		local heading,tilt=math.atan(dx,dz),math.atan(dy,horizontal)
		-- Manual look slides the eye along its level right vector and pans
		-- about world up. The authored pitch, horizon roll and flight stay steady.
		local lateral=.95*look
		ex,ez=ex+lateral*cos(heading),ez-lateral*sin(heading)
		heading=heading+math.rad(3.95)*look
		-- Factor the view transform so even a portrait game window records
		-- the exact authored 16:9 camera projection into the film texture.
		local fovScale=math.tan(math.rad(Dora.View.fieldOfView)/2)/tanHalfFov
		frame.scaleX=Dora.View.aspectRatio/aspect*fovScale
		frame.scaleY=fovScale
		-- A nonzero Z selects the same XYZ transform convention on the roll node.
		bank.z=.0001; bank.angle=roll
		pitch.angleX=math.deg(tilt)
		yaw.angleY=-math.deg(heading)
		place(world,-ex,-ey,-ez)
		-- Center only the atmosphere and the distance-fog gradient on the eye.
		-- Real ridges and water texture remain fixed in world space.
		skyMesh.x,skyMesh.z=ex,ez
		seaMesh.x,seaMesh.z=ex,ez
		vapor.x=.68*t; vapor.z=35
		local cycle=math.floor((ez+93)/186)
		for tile=cycle-1,cycle+1 do ripples[1+tile%3].z=tile*186 end
		for _,landmark in ipairs(landmarks) do
			-- Every structure stays within 30 units of the channel. At this
			-- distance behind the carriage it cannot intersect the view cone.
			landmark.node.visible=landmark.z>ez-45
		end
		-- Project the same world-space sun and infinite sea horizon as the
		-- geometry. Effects consumes normalized top-left screen coordinates.
		local day=clamp(t/24)
		local azimuth=math.rad(blend(12.55,14.25,day))
		local elevation=math.rad(blend(6.1,4.4,day))
		local radiusXZ=solarDistance*cos(elevation)
		local sx,sy,sz=radiusXZ*sin(azimuth),solarDistance*sin(elevation),radiusXZ*cos(azimuth)
		place(sun,ex+sx,ey+sy,ez+sz)
		sun.angleY=math.deg(azimuth); sun.angleX=-math.deg(elevation)
		local cx=sx*cos(heading)-sz*sin(heading)
		local forward=sx*sin(heading)+sz*cos(heading)
		local cy=sy*cos(tilt)-forward*sin(tilt)
		local cz=sy*sin(tilt)+forward*cos(tilt)
		local r=math.rad(roll)
		solar.x=.5+(cx*cos(r)-cy*sin(r))/(2*cz*tanHalfFov*aspect)
		solar.y=.5-(cx*sin(r)+cy*cos(r))/(2*cz*tanHalfFov)
		solar.horizon=.5+math.tan(tilt)/(2*tanHalfFov*cos(r))
		solar.tilt=-math.tan(r)*aspect
		solar.ex,solar.ey,solar.ez=ex,ey,ez
		solar.heading,solar.pitch,solar.roll=heading,tilt,r
		solar.azimuth,solar.elevation=azimuth,elevation
		-- The desktop editor can cover the game while logic keeps ticking.
		-- Process this offscreen pass in the same render cycle.
		if Dora.App.platform=="macOS" or Dora.App.platform=="Windows" then
			Dora.emit("AppWebView","/ide/prepare-game-frames",true)
		end
		target:renderWithClear(frame,color(0xefaf88,skyMaterial))
	end
	return {update=update,screen=screen,solar=solar}
end

M.new=new
return M
