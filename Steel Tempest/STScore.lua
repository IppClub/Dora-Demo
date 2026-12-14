-- The weather uses Audio's stream. Keep the score on its own stereo voice.
local timing=require("STTiming")
local Score={}
Score.__index=Score

local function cue(b)
    local phase=b.phase
    if phase=="lost" or phase=="won" then return nil end
    if phase=="story" then return "answer",.29 end
    if phase~="play" and phase~="draft" and phase~="paused" then return "signal",.38 end
    local id=b.mission and b.mission.id
    if b.bossWave then
        if id==7 then return "gatekeeper",.48 end
        return "titan",.43
    end
    if b.endless or (id and id>=4) then return "overdrive",.40 end
    return "breakwater",.40
end

function Score.new(audioSource)
    return setmetatable({source=audioSource,level=0,duck=0},Score)
end

function Score:stop(fade)
    if self.voice then self.voice:stop(fade) end
    self.voice,self.track,self.level,self.duck=nil,nil,0,0
end

function Score:update(dt,b,muted,knock)
    local name,target=cue(b)
    if muted or not name then
        if self.voice then self:stop(muted and .04 or .32) end
        return
    end
    if self.retry then
        self.retry=self.retry-dt
        if self.retry>0 then return end
        self.retry=nil
    end
    if self.track~=name then
        if b.phase=="paused" then return end
        local boss=b.bossWave and b.phase=="play"
        self:stop(boss and .15 or .38)
        local voice=self.source("Audio/"..name..".ogg",false)
        voice.looping=true
        -- Play the exposed piano intro only once, then loop on the downbeat.
        if name=="signal" then voice:setLoopPoint(12.695) end
        self.level=boss and target or .04
        voice.volume=self.level
        -- A player without an audio device must not reload the file each frame.
        if not voice:playBackground() then
            self.retry=1
            return
        end
        self.voice,self.track=voice,name
    end

    -- Leave the same voice running under the overlays, without retriggering it.
    self.duck=knock and .78 or math.max(0,self.duck-dt)
    if b.phase=="paused" then target=0
    elseif b.victoryTime then target=target*(b.victoryTime<timing.breakEnd and .19 or .64)
    elseif b.phase=="draft" then target=target*.48
    elseif self.duck>0 then target=target*.32 end
    if self.level<target then self.level=math.min(target,self.level+dt*.9)
    elseif self.level>target then self.level=math.max(target,self.level-dt*5)
    else return end
    self.voice.volume=self.level
end
return Score
