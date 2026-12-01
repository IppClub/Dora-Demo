local Film=require("Film")
local Timeline=require("Timeline")
local M={}
local function bound(x,a,b) return math.max(a,math.min(b,x)) end
local rules={{Timeline.relay+4,1},{Timeline.relay+8,-1},{Timeline.relay+12,0}}
function M.new()
	local s={live=true,manual=false,lane=0,pitch=0,steer=0,look=0,boost=0,hits=0,sent=false,time=0,retroDirection=0}
	local target,nextGate=0,1
	local laneVelocity,pitchRate,lookVelocity=0,0,0
	local function damp(value,velocity,goal,rate,dt)
		local offset=value-goal
		local drift=velocity+rate*offset
		local decay=math.exp(-rate*dt)
		return goal+(offset+dt*drift)*decay,(velocity-dt*rate*drift)*decay
	end
	function s.take()
		if not s.manual then target=bound(math.floor(s.lane+.5),-1,1); s.manual=true end
	end
	function s.switch(delta)
		s.take()
		target=bound(target+delta,-1,1)
	end
	function s.setLane(value)
		s.take()
		target=bound(value,-1,1)
	end
	function s.advance(dt,turn,throttle)
		local before=s.time
		s.time=math.min(Timeline.duration,before+dt)
		if s.manual then
			local blend=1-math.exp(-dt*11)
			-- Exact critically damped lane change. Retargeting mid-flight
			-- preserves velocity at keyboard and touch sampling rates.
			s.lane,laneVelocity=damp(s.lane,laneVelocity,target,14,dt)
			s.pitch,pitchRate=damp(s.pitch,pitchRate,Film.flightPitch(laneVelocity),20,dt)
			s.steer=s.steer+(turn-s.steer)*blend
			if s.time>Timeline.strait then
				local seaDt=math.min(dt,s.time-Timeline.strait)
				s.look,lookVelocity=damp(s.look,lookVelocity,turn,4.4,seaDt)
			end
			s.boost=s.boost+((throttle and 1 or 0)-s.boost)*blend
		else
			s.lane,laneVelocity=Film.autoLane(s.time-Timeline.relay)
			s.pitch=Film.flightPitch(laneVelocity)
			s.steer=math.sin((s.time-Timeline.strait)*.83)*.48
			s.boost=Film.autoBoost(s.time)
		end
		while nextGate<=#rules and rules[nextGate][1]<=s.time do
			local gate=rules[nextGate]
			s.lastHit=not s.manual or math.abs(s.lane-gate[2])<.48
			if s.lastHit then s.hits=s.hits+1 end
			s.lastGate=gate[1]
			nextGate=nextGate+1
		end
		if before<Timeline.transmit+.25 and s.time>=Timeline.transmit-.25 and (not s.manual or throttle) then s.sent=true end
	end
	return s
end
return M
