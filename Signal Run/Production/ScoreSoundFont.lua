-- Render the sampled instruments with Dora's SoundFont music renderer.
local Dora=require("Dora")
local Content,Path=Dora.Content,Dora.Path
local json=require("json")
local M={}

-- General MIDI programs are zero-based. Chip and drum voices keep their synthesis.
local programs={{"rhodes_note",4},{"bass",32},{"vibes",11},{"horn",56}}
local function readPCM(path)
	local bytes=assert(Content:load(path),"Cannot read the SoundFont stem")
	assert(bytes:sub(1,4)=="RIFF" and bytes:sub(9,12)=="WAVE","Expected a RIFF WAV stem")
	local position=13
	while position+7<=#bytes do
		local kind,size,start=string.unpack("<c4I4",bytes,position)
		assert(start+size-1<=#bytes,"Truncated SoundFont stem")
		if kind=="fmt " then
			local format,channels,rate,_,_,bits=string.unpack("<I2I2I4I4I2I2",bytes,start)
			assert(format==1 and channels==2 and rate==48000 and bits==16,"Unexpected SoundFont PCM format")
		elseif kind=="data" then
			assert(size%4==0,"Incomplete stereo sample")
			return {bytes=bytes,start=start,frames=size//4}
		end
		position=start+size+size%2
	end
	error("Missing SoundFont PCM samples")
end

function M.render(events,timeline)
	local root=Content.writablePath
	local bpm=60/timeline.beat
	local stems={}
	for _,instrument in ipairs(programs) do
		local voice,program=instrument[1],instrument[2]
		local notes={}
		for _,event in ipairs(events) do
			if event[1]==voice then
				local velocity=event[5]
				if voice=="rhodes_note" then
					local solo=event[6]
					local sea=event[2]>=timeline.strait and event[2]<timeline.ending
					velocity=velocity*(solo and 1 or .63)*(sea and (solo and .78 or .88) or 1)
				elseif voice=="horn" then
					-- Preserve the dynamics of the longer connected notes at a
					-- useful sample velocity for the GeneralUser trumpet.
					velocity=math.min(1,.35+velocity*1.15)
				end
				notes[#notes+1]={pitch=event[3],start=event[2]/timeline.beat,
					duration=event[4]/timeline.beat,velocity=velocity}
			end
		end
		local output="SignalRun-SF-"..voice..".wav"
		local request=assert(json.encode({projectDir=root,definition={
			output=output,synth={file="Audio/GeneralUserGS.sf3",sampleRate=48000},
			score={bpm=bpm,beatsPerBar=4,bars=math.ceil(timeline.duration/(4*timeline.beat)),
				tracks={{preset={bank=0,program=program},notes=notes,pan=0}}},
			effects={stereo=true,reverb=0,delay=0,chorus=0}
		}}))
		local response=assert(json.decode(Dora.Audio:renderMusicAsync(request,function() end)))
		assert(response.success,response.message)
		local path=Path(root,output)
		stems[voice]=readPCM(path)
		Content:remove(path)
		print("[SIGNAL RUN] SoundFont program "..program..": "..#notes.." notes")
	end
	return stems
end

return M
