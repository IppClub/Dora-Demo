-- title: GROOVE RIDER
-- author: SIGNAL RUN / Dora SSR
-- desc: Catch three radio notes on a road cut into a record.
-- script: lua
-- Use Left/Right to steer. An unattended cabinet runs its attract routine.
local function groove(g)
	local rect,tri,line,circ=g.rect,g.tri,g.line,g.circ
	local floor,sin,cos,abs,min,max=math.floor,math.sin,math.cos,math.abs,math.min,math.max
	local font={
		A="25277",B="65656",C="34443",D="65556",E="74747",F="74744",G="34553",
		H="55755",I="72227",J="11152",K="55655",L="44447",M="57755",N="57775",
		O="25552",P="65644",Q="25573",R="65655",S="34616",T="72222",U="55557",
		V="55552",W="55775",X="55255",Y="55222",Z="71247",["0"]="75557",["1"]="26227",
		["2"]="61647",["3"]="61616",["4"]="55711",["5"]="74616",["6"]="34753",
		["7"]="71122",["8"]="75757",["9"]="75716",["/"]="11244",["-"]="00700",
		["."]="00002",["+"]="02720",["<"]="12421",[">"]="42124"
	}
	local function text(s,x,y,k,c)
		for j=1,#s do
			local glyph=font[s:sub(j,j)]
			if glyph then
				for row=1,5 do
					local bits=tonumber(glyph:sub(row,row))
					for col=0,2 do
						if bits & (4 >> col) ~= 0 then rect(x+col*k,y+(row-1)*k,k,k,c) end
					end
				end
			end
			x=x+4*k
		end
	end
	local function diamond(x,y,r,c)
		tri(x-r,y,x,y-r,x+r,y,c);tri(x-r,y,x+r,y,x,y+r,c)
	end
	local function owl(x,y,s,t)
		local function fan(ax,ay,bx,by,cx,cy,c)
			tri(x+ax*s,y+ay*s,x+bx*s,y+by*s,x+cx*s,y+cy*s,c)
		end
		fan(-20,4,-7,-3,0,5,1); fan(20,4,7,-3,0,5,1)
		fan(-18,2,-6,-4,-2,1,12);fan(18,2,6,-4,2,1,14)
		fan(-18,2,-8,3,-3,0,8);fan(18,2,8,3,3,0,10)
		fan(-6,2,0,-9,6,2,15);fan(0,-9,6,2,0,0,9)
		fan(-3,-2,0,-6,3,-2,3);fan(-8,3,0,1,8,3,11)
		for i=-1,1,2 do
			fan(i*6-2,3,i*6+2,3,i*6,7+sin(t*1.8+i)*2,8)
			rect(x+i*6*s-1,y+2*s,3*s,s,13)
		end
	end
	local noteLane={-1,1,0}
	local noteFrame={120,240,360}
	local pickups={}
	local frame,lane,manual,score=0,0,false,0
	local function auto(f)
		local target=f<145 and -1 or f<271 and 1 or 0
		return f<34 and 0 or target
	end
	local function road(q,f)
		local bend=sin(f*.011+.2)*16+sin(f*.022+1)*6
		return 120+bend*(1-q)^2,10+142*q
	end
	local function step()
		local f=frame%480
		if f==0 then score=0; lane=0; manual=false; pickups={} end
		local l,r=g.btn(2),g.btn(3)
		if l or r then manual=true end
		if manual then lane=max(-1.36,min(1.36,lane+(r and .075 or 0)-(l and .075 or 0)))
		else lane=lane+(auto(f)-lane)*.075 end
		g.cls(1)
		rect(0,0,240,23,2); rect(0,23,240,16,3); rect(0,39,240,13,4);rect(0,52,240,13,5)
		for i=1,35 do
			local x=(i*83)%240; local y=(i*31)%42+2
			if (i+floor(f/10))%7~=0 then rect(x,y,i%9==0 and 2 or 1,1,i%5==0 and 14 or 7) end
		end
		-- A screened sun with a concentric record label above the violet surf.
		local sx,sy=174+floor(3*sin(f*.009)),43
		for v=-24,24 do
			local w=floor(math.sqrt(max(0,576-v*v)))
			if v<1 or ((v+2)%6)<(v<14 and 5 or 3) then
				rect(sx-w,sy+v,w*2+1,1,v< -7 and 13 or v<4 and 12 or 9)
			end
		end
		for i=0,13 do
			local x=i*24-((f*.09)%24)-10
			local peak=37+((i*13)%20)
			tri(x-16,65,x+11,peak,x+40,65,4)
			tri(x+11,peak,x+17,peak+7,x+9,peak+5,7)
		end
		for i=0,16 do
			local x=i*19-((f*.24)%19)
			local peak=50+((i*9)%10)
			tri(x-21,65,x+7,peak,x+29,65,2)
		end
		rect(0,64,240,72,2);rect(0,65,240,1,10)
		for i=0,56 do
			local y=67+(i*37)%67; local x=((i*101+floor(f*(y-62)*.03))%247)-4
			rect(x,y,2+(y-64)//10,1,i%4==0 and 7 or 3)
		end
		for y=66,135 do
			local q=(y-66)/69
			local center,width=road(q,f)
			local lo,hi=floor(center-width),floor(center+width)
			local stripe=(floor(12/(q+.13)-f*.10)%2)==0
			rect(lo,y,hi-lo+1,1,stripe and 1 or 2)
			local edge=max(1,floor(q*6))
			rect(lo,y,edge,1,stripe and 11 or 6); rect(hi-edge,y,edge,1,stripe and 9 or 4)
			if stripe then
				for j=-1,1,2 do rect(floor(center+j*width*.33),y,max(1,floor(q*2)),1,7) end
			end
		end
		-- Vinyl markers approach the player in perspective.
		for i=1,3 do
			local dt=(noteFrame[i]-f)/60
			if not pickups[i] and dt>-.22 and dt<2.5 then
				local q=.71/(1+dt*1.25)
				local cx,w=road(q,f); local x,y=cx+noteLane[i]*w*.52,66+q*69
				if f==noteFrame[i] and abs(lane-noteLane[i])<.56 then
					pickups[i]={x=x,y=y}
					score=score+1
				else
					local radius=2+floor(q*8)
					diamond(x,y,radius+2,9);diamond(x,y,radius,13);diamond(x,y,max(1,radius-2),2)
					rect(x-1,y-1,3,3,15)
				end
			end
			local pickup=pickups[i]
			local age=f-noteFrame[i]
			if pickup and age<22 then
				for k=0,13 do
					local a=k*2*math.pi/14
					local x,y=pickup.x+cos(a)*(4+age*1.6),pickup.y+sin(a)*(4+age*.9)
					rect(x,y,2,1,k%2==0 and 13 or 11)
				end
			end
		end
		local cx,w=road(.71,f); owl(floor(cx+lane*w*.52),114,1,f)
		if f<95 then
			local y=18-floor(max(0,f-72)*1.6)
			text("GROOVE",11,y+1,2,1); text("GROOVE",10,y,2,15)
			text("RIDER",11,y+13,2,1); text("RIDER",10,y+12,2,13)
		end
		rect(0,0,240,9,1); text("TIC-80 / SIDE A",4,2,1,11);text("NOTES "..score.."/3",201,2,1,15)
		rect(0,128,240,8,1);text(manual and "MANUAL" or "AUTO",4,130,1,10)
		text("DORA FM / 090",89,130,1,14)
		for i=0,8 do local h=1+floor((1+sin(f*.105-i*.84))*2);rect(211+i*3,135-h,2,h,i<5 and 11 or 9) end
		-- The pixel aperture grows until the title lens takes its place.
		if f>426 then
			local u=(f-426)/54
			local x,y=120+58*u,71
			local rad=floor(3+u*u*u*192)
			for k=0,3 do
				local rr=rad*(1-k*.18)
				if rr>1 then circ(x,y,rr,({11,1,9,1})[k+1]) end
			end
			if u<.64 then text("LINK",x-8,y-2,1,15) end
		end
		frame=frame+1
	end
	return step
end
if type(cls)=="function" then
	TIC=groove({rect=rect,line=line,tri=tri,circ=circ,cls=cls,btn=btn})
else
	return groove
end
