-- Optional binding to the TIC-80 core embedded in the offline browser edition.
local D=require("Dora")
local control="/tmp/signal-run-tic/controls"
local framePath="/tmp/signal-run-tic/screen.dds"
local M={}
function M.new()
	if not D.Content:exist(control) then return nil end
	local texture=D.Texture2D(framePath)
	if not texture then return nil end
	local sprite=D.Sprite(texture)
	sprite.filter="Point"
	local previous=-1
	local function update(frame,mask)
		frame=math.max(0,math.min(479,math.floor(frame)))
		if frame==previous then return end
		if not D.Content:save(control,string.format("%03d%d",frame,mask or 0)) then
			error("Unable to step the Groove Rider cartridge")
		end
		previous=frame
	end
	local function reset()
		previous=-1
		update(0,0)
	end
	return {sprite=sprite,update=update,reset=reset,stop=reset}
end
return M
