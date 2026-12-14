-- Seconds on the simulation clock. Shot positions are functions of these
-- clocks, so pausing and resuming never restarts a camera move.
local T={entry=2.8, touchdown=.62, close=1.04, exit=1.99,
    portrait=.72, strike=1.26, impact=.35}

T.ultimate=T.portrait+T.strike
-- Both clips are authored at 24 source frames per second.
T.breakHit,T.breakBurst=5/24,23/24
T.breakEnd=36/24
T.salute=T.breakEnd+30/24
T.victory=T.breakEnd+54/24

-- The chapter provides the set, the deployed pilot provides the action.
-- Land/ignite mark the two strongest beats, including Rola’s fist clash.
local arrivals={
    [1]={clip="Arrival",entry=3.45,touchdown=19/24,close=41.6/24,exit=72/24},
    [2]={clip="Debut",entry=2.95,touchdown=13/24,close=34/24,exit=60/24},
    [3]={clip="Debut",entry=2.95,touchdown=12/24,close=36/24,exit=60/24},
    [4]={clip="Debut",entry=2.95,touchdown=13/24,close=40/24,exit=60/24},
    [5]={clip="Debut",entry=2.95,touchdown=19/24,close=37/24,exit=60/24},
    [6]={clip="Finale",entry=2.42,touchdown=19.6/24,close=36.2/24,exit=44/24},
    [7]={clip="Finale",entry=2.42,touchdown=17.45/24,close=26.9/24,exit=44/24},
}
function T.entrance(b)
    return b.mission and arrivals[b.slot] or T
end

-- During the cut-in no combat action exists. The strike gets its own clock
-- starting at zero when the camera returns to the battlefield.
function T.inPortrait(b) return b.ultimate>T.strike end
function T.progress(b) return math.max(0,1-b.ultimate/T.strike) end
return T
