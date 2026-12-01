-- Run with Dora cli run -p /path/to/SignalRun --entry Production/Score.lua.
local Dora=require("Dora")
local Content,Path=Dora.Content,Dora.Path
local moduleName=...
if type(moduleName)=="string" and Content:isAbsolutePath(moduleName) then
	Content:insertSearchPath(1,Path:getPath(Path:getPath(moduleName)))
end
local events=require("Production.ScoreEvents")
local synth=require("Production.ScoreSynth")
local timeline=require("Timeline")
local soundfont=require("Production.ScoreSoundFont")
local folder=Content.writablePath
local temp=Path(folder,"SignalRun-Dora-PCM.wav")
local encodedTemp=Path(folder,"SignalRun-Dora-temp.ogg")
local path=Path(folder,"SignalRun-Dora.ogg")
Dora.thread(function()
	assert(Dora.Audio.encodeOgg,"This Dora build does not expose the native Ogg encoder")
	local stems=soundfont.render(events,timeline)
	local audio=synth.render(events,timeline.duration,function() Dora.sleep(0) end,stems)
	assert(Content:saveAsync(temp,audio),"Unable to stage PCM for the Ogg encoder")
	local encoded,message=Dora.Audio:encodeOgg(temp,encodedTemp,.8)
	Content:remove(temp)
	if not encoded then
		Content:remove(encodedTemp)
		error(message)
	end
	assert(Content:move(encodedTemp,path),"Unable to install the generated Ogg track")
	print("[SIGNAL RUN] Dora synthesized and encoded "..#events.." events to "..path)
end)
