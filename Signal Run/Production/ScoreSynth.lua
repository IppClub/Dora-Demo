-- Offline sample synthesis for the film's original 90 BPM cue sheet.
local Timeline=require("Timeline")
local M={}
local sin,cos,exp,min,max=math.sin,math.cos,math.exp,math.min,math.max
local pi=math.pi
local tau=2*pi
local rate=48000
local function envelope(t,attack,hold,release)
	return min(1,t/attack)*exp(-max(0,t-hold)/release)
end
local function saturate(value)
	local x=exp(-2*value)
	return (1-x)/(1+x)
end
local function frequency(note)
	return 440*2^((note-69)/12)
end
local seed=0x45564f
local function random()
	seed=(1664525*seed+1013904223)&0xffffffff
	return seed/2147483648-1
end
local function noise(lo,hi)
	local slow,fast=0,0
	local lowStep=1-exp(-tau*lo/rate)
	local highStep=1-exp(-tau*hi/rate)
	return function()
		local x=random()
		slow=slow+lowStep*(x-slow)
		fast=fast+highStep*(x-fast)
		return (fast-slow)*1.65
	end
end

local voice={}
function voice.kick(strength)
	local cloth=noise(490,3700)
	return .45,.82*strength,-.02,function(t)
		local p=tau*(49*t+2.912*(1-exp(-t/.032)))
		local skin=(sin(p)+.19*sin(2*p+.23))*exp(-t/.109)
		return saturate(1.75*skin+.53*cloth()*exp(-t/.012))*min(1,t/.0015)
	end
end
function voice.snare(strength,ghost,rim)
	local wires=noise(1050,6200)
	local stick=noise(1100,4100)
	return .43,.62*strength,ghost and -.12 or -.06,function(t)
		local p=tau*(173*t+3.6*(1-exp(-t/.032)))
		local body=(.59*sin(p)+.18*sin(p*1.61))*exp(-t/(ghost and .056 or .088))
		local wire=wires()*(.80*exp(-t/.068)+.31*exp(-t/.123))
		local shell=sin(tau*768*t)*exp(-t/.017)*(rim and .39 or .13)
		return saturate(1.7*(.60*body+wire*(ghost and .64 or 1.05)+shell+.27*stick()*exp(-t/.008)))*min(1,t/.001)
	end
end
function voice.brush(strength,duration,pan)
	local rustle=noise(1250,6500)
	return duration,.19*strength,pan,function(t)
		return rustle()*sin(pi*t/duration)^1.6*(1+.25*sin(tau*(36*t+16*t*t/duration)))
	end
end
function voice.hat(strength,length,pan,old)
	local wash=noise(5600,old and 10700 or 14300)
	return length*6,.35*strength,pan,function(t)
		local alloy=sin(tau*4330*t+1.5*sin(tau*2973*t))*sin(tau*639*t)
		return (.83*wash()+.20*alloy)*min(1,t/.0017)*exp(-t/length)
	end
end
local cymbalPartials={612,933,1799,2567,3463,4921,6023}
function voice.ride(strength,bell)
	local dust=noise(3900,10000)
	return bell and 1.15 or .72,.28*strength,.39,function(t)
		local dry=0
		for i,f in ipairs(cymbalPartials) do
			local p=tau*f*t
			dry=dry+sin(p+.48*sin(p*1.37))/(1+(i-1)*.20)
		end
		return (dry*.25*exp(-t/(bell and .265 or .14))+.60*dust()*exp(-t/.105))*min(1,t/.002)
	end
end
function voice.cymbal_roll(duration,level)
	local left,right=noise(2300,9500),noise(2200,9000)
	return duration,.16*level,0,function(t)
		local env=(t/duration)^2
		return left()*env,right()*env
	end
end

function voice.bass(note,held,velocity,slide)
	local f=frequency(note)
	local pick=.153+.022*random()
	local amount,decay={},{}
	for h=1,13 do
		amount[h]=sin(h*pi*pick)/h^1.42
		decay[h]=(.79/(1+.145*(h-1)^1.32))
	end
	local finger=noise(340,2750)
	return held+.42,.72*velocity,-.11,function(t)
		local p=f*t+.035*(1-exp(-t/.017))
		if slide then p=p-f*.0065*(1-exp(-t/.035)) end
		local value=0
		for h=1,13 do value=value+amount[h]*exp(-t/decay[h])*sin(tau*p*h+h*.08) end
		value=2.18*value+.14*finger()*exp(-t/.022)+.085*sin(tau*106*t)*exp(-t/.085)
		return saturate(value)*envelope(t,.009,held,.06)
	end
end
function voice.rhodes_note(note,held,velocity,solo)
	held=math.floor(held*100+.5)/100
	local f=frequency(note)
	local hard=velocity>.77 and 1 or 0
	local function tine(t,side,detune,brightness,bark,edge)
		local p=tau*f*detune*t+.022*sin(tau*3.3*t+side*.49)
		return (sin(p+brightness*sin(2*p+.27))+bark*sin(2*p+.08)+edge*sin(6.993*p+.48))
			*(.94+.06*sin(tau*4.15*t+side*1.55))
	end
	return held+.9,(solo and .36 or .21)*velocity,0,function(t)
		local brightness=(.69+hard*.77)*exp(-t/.065)+.21*exp(-t/.38)
		local bark=(.32+.12*hard)*exp(-t/.25)
		local edge=.15*exp(-t/.073)
		local amp=envelope(t,.004,held,.155)*(.51*exp(-t/.51)+.49*exp(-t/2.9))
		return tine(t,0,.99956,brightness,bark,edge)*amp,tine(t,1,1.00056,brightness,bark,edge)*amp*.83
	end
end
function voice.vibes(note,held,velocity,pan)
	local f=frequency(note)
	return held+1.08,.36*velocity,pan,function(t)
		local p=tau*f*t
		local wave=sin(p)+.39*sin(3.991*p)*exp(-t/.15)+.105*sin(9.72*p)*exp(-t/.032)
		local motor=1-.14*(1-cos(tau*4.62*t))*min(1,t/.16)
		return wave*envelope(t,.0035,held,.205)*exp(-t/1.06)*motor
	end
end
local hornPartials={.32,.19,.118,.078,0,.031,.017}
function voice.horn(note,held,velocity,scoop,fall)
	local f=frequency(note)
	local breath=noise(900,5300)
	return held+.33,.354*velocity,.14,function(t)
		local p=f*t
		if scoop then p=p-f*.010*(1-exp(-t/.075)) end
		p=p+f*.00026*max(0,min(1,(t-.115)/.28))*sin(tau*5.05*t)
		if fall then p=p-f*.16*max(0,t-held+.08)^2 end
		p=tau*p
		local high=.63+.37*min(1,t/(scoop and .087 or .061))
		local wave=.82*sin(p)+.52*high*sin(2*p+.32)
		for i,amp in ipairs(hornPartials) do
			local h=i+2
			wave=wave+amp*high^(h/2)*sin(h*p+.19*h)
		end
		wave=wave+breath()*(.049+.096*exp(-t/.08))
		return wave*envelope(t,scoop and .032 or .018,held,.082)*(.94+.06*sin(pi*min(t/max(held,.02),1)))
	end
end
function voice.chip(note,held,velocity,pan)
	local f=frequency(note)
	local partial={}
	for h=1,min(22,math.floor(9000/f))-1 do partial[h]=sin(pi*h*.29)/h end
	return held+.145,.28*velocity,pan,function(t)
		local phase=tau*f*t
		local wave=0
		for h,amount in ipairs(partial) do wave=wave+amount*cos(h*phase) end
		return math.floor(wave*20+.5)/20*envelope(t,.004,held,.023)*(.74+.26*exp(-t/.065))
	end
end
function voice.chip_percussion(velocity)
	local filtered=noise(1800,6800)
	return .13,.16*velocity,-.29,function(t) return filtered()*exp(-t/.021) end
end

local gains={kick=.86,snare=.86,brush=.86,hat=.86,ride=.86,
	bass=1.09,rhodes_note=1.10,vibes=1.10,horn=1.43,
	chip=.86,chip_percussion=.86,cymbal_roll=.86}
-- Match the bass and melodic bus sidechain depth in the original Python mix.
local duckDepth={bass=.50,rhodes_note=.22,vibes=.22,horn=.22}

local stemOrder={"rhodes_note","bass","vibes","horn"}
local stemTrim={rhodes_note=.96,bass=.98,vibes=.93,horn=1.06}

local function mixStem(stem,voiceName,energy,left,right,duck,total,checkpoint)
	local frames=min(stem.frames,total)
	local unpack=string.unpack
	local sum=0
	local pos=stem.start
	for i=1,frames do
		local a,b
		a,b,pos=unpack("<i2i2",stem.bytes,pos)
		sum=sum+a*a+b*b
		if i%65536==0 then checkpoint() end
	end
	local gain=stemTrim[voiceName]*math.sqrt(energy/max(sum,1))
	local depth=duckDepth[voiceName]
	local horn=voiceName=="horn"
	local harborStart=Timeline.relay*rate
	local harborEnd=Timeline.strait*rate
	local fade=math.floor(.15*rate)
	pos=stem.start
	for i=1,frames do
		local a,b
		a,b,pos=unpack("<i2i2",stem.bytes,pos)
		local volume=gain*(1-depth*(duck[i] or 0))
		if horn and i>harborStart and i<harborEnd then
			local blend=min(1,(i-harborStart)/fade,(harborEnd-i)/fade)
			volume=volume*(1-.55*blend)
		end
		a,b=a*volume,b*volume
		left[i]=(left[i] or 0)+a
		right[i]=(right[i] or 0)+b
		if horn then
			local early,late=i+2160,i+4048
			if early<=total then left[early]=(left[early] or 0)+b*.12 end
			if late<=total then right[late]=(right[late] or 0)+a*.14 end
		end
		if i%65536==0 then checkpoint() end
	end
end

function M.render(events,seconds,checkpoint,stems)
	stems=stems or {}
	local stemEnergy={}
	seed=0x45564f
	local total=math.floor(seconds*rate+.5)
	local left,right={},{}
	local straitStart=Timeline.strait
	local straitEnd=Timeline.ending
	local duck={}
	for _,event in ipairs(events) do
		if event[1]=="kick" then
			local start=math.floor(event[2]*rate+.5)
			for j=0,min(10079,total-start-1) do
				local t=j/rate
				local depth=.18*exp(-t/.070)*min(1,t/.004)
				local index=start+j+1
				duck[index]=max(duck[index] or 0,depth)
			end
		end
	end
	for number,event in ipairs(events) do
		local name,time=event[1],event[2]
		local duration,gain,pan,sample=assert(voice[name])(table.unpack(event,3))
		local strait=time>=straitStart and time<straitEnd
		gain=gain*gains[name]
		if strait and name=="rhodes_note" then
			gain=gain*(event[6] and .73 or .87)
		end
		local sidechain=duckDepth[name]
		local angle=(pan+1)*pi/4
		local leftGain,rightGain=gain*cos(angle),gain*sin(angle)
		if name=="cymbal_roll" then time=time-duration end
		local start=math.floor(time*rate+.5)
		local sampled=stems[name]
		if sampled then
			-- Match the authored gains without mixing the synthesized voice into the result.
			local energy=stemEnergy[name] or 0
			for i=max(0,-start),min(math.floor(duration*rate+.5)-1,total-start-1) do
				local a,b=sample(i/rate)
				if b then a,b=a*gain,b*gain else a,b=a*leftGain,a*rightGain end
				energy=energy+a*a+b*b
			end
			stemEnergy[name]=energy
		else
			for i=max(0,-start),min(math.floor(duration*rate+.5)-1,total-start-1) do
				local a,b=sample(i/rate)
				local index=start+i+1
				if b then a,b=a*gain,b*gain else a,b=a*leftGain,a*rightGain end
				local dry=sidechain and 1-sidechain*(duck[index] or 0) or 1
				left[index]=(left[index] or 0)+a*dry
				right[index]=(right[index] or 0)+b*dry
			end
		end
		if number%8==0 then checkpoint() end
	end
	for _,name in ipairs(stemOrder) do
		if stems[name] then mixStem(stems[name],name,stemEnergy[name],left,right,duck,total,checkpoint) end
	end
	-- Quiet stereo room taps and a DC-blocking filter; master fade is in samples.
	local peak,dcL,dcR=0,0,0
	local currentL,currentR=0,0
	local delayA,delayB={},{}
	for i=1,total do
		local a,b=left[i] or 0,right[i] or 0
		local tapA=(i-1)%2592+1
		local tapB=(i-1)%3696+1
		local wetL,wetR=delayA[tapA] or 0,delayB[tapB] or 0
		delayA[tapA],delayB[tapB]=b+.17*wetL,a+.14*wetR
		a,b=a+.087*wetL,b+.075*wetR
		dcL=a-currentL+.9966*dcL
		dcR=b-currentR+.9966*dcR
		currentL,currentR=a,b
		a,b=saturate(1.10*dcL),saturate(1.10*dcR)
		left[i],right[i]=a,b
		peak=max(peak,math.abs(a),math.abs(b))
		if i%65536==0 then checkpoint() end
	end
	local scale=.704/max(peak,.001)*32767
	local chunks={}
	local pack=string.pack
	for first=1,total,4096 do
		local block={}
		for i=first,min(first+4095,total) do
			local fade=min(1,(i-1)/192,(total-i)/40800)
			block[#block+1]=pack("<i2i2",math.floor(left[i]*scale*fade+.5),math.floor(right[i]*scale*fade+.5))
		end
		chunks[#chunks+1]=table.concat(block)
		if first%65536==1 then checkpoint() end
	end
	local bytes=total*4
	local header=pack("<c4I4c4c4I4I2I2I4I4I2I2c4I4",
		"RIFF",36+bytes,"WAVE","fmt ",16,1,2,rate,rate*4,4,16,"data",bytes)
	return header..table.concat(chunks)
end
return M
