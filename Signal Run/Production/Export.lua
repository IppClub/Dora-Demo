-- Run this entry to export the complete film as a numbered PNG sequence.
-- An optional SignalRun-export.json in the project or writable directory can select
-- individual zero-based frames, times in seconds, or an inclusive first/last range.
local Dora = require("Dora")
local json = require("json")
local Content, Path = Dora.Content, Dora.Path
local moduleName = ...
local filmPath = Content:getFullPath("Film.lua")
local project
if type(moduleName) == "string" and Content:isAbsolutePath(moduleName) then
    project = Path:getPath(Path:getPath(moduleName))
else
    project = Path:getPath(filmPath)
end
if project ~= "" and Content:exist(Path(project, "Film.lua")) then
    Content:insertSearchPath(1, project)
end

local function readOptions()
    local file = "SignalRun-export.json"
    local locations = {Path(project, file), Path(Content.writablePath, file)}
    for _, location in ipairs(locations) do
        if Content:exist(location) then
            local options, err = json.decode(Content:load(location))
            assert(type(options) == "table", err or ("Invalid JSON in " .. location))
            return options
        end
    end
    return {}
end

local function integer(value, default, name, minimum)
    if value == nil then value = default end
    assert(type(value) == "number" and value % 1 == 0 and value >= minimum,
        name .. " must be an integer >= " .. minimum)
    return value
end

local function selectFrames(options, fps)
    local duration = require("Timeline").duration
    local lastFrame = duration * fps - 1
    local frames, seen = {}, {}
    local function add(value)
        local frame = integer(value, nil, "frame", 0)
        assert(frame <= lastFrame, "Frame out of range: " .. tostring(value))
        if not seen[frame] then
            frames[#frames + 1] = frame
            seen[frame] = true
        end
    end
    if options.frames or options.times then
        for _, frame in ipairs(options.frames or {}) do add(frame) end
        for _, t in ipairs(options.times or {}) do
            assert(type(t) == "number" and t >= 0 and t < duration, "Sample time outside the film")
            add(math.min(lastFrame, math.floor(t * fps + 0.5)))
        end
        table.sort(frames)
    else
        local first = integer(options.first, 0, "first", 0)
        local last = integer(options.last, lastFrame, "last", 0)
        local step = integer(options.step, 1, "step", 1)
        assert(first <= last and last <= lastFrame, "Invalid first/last range")
        for frame = first, last, step do add(frame) end
    end
    assert(#frames > 0, "No frames selected")
    return frames
end

-- A nested 3D target and its containing 2D target submit at the front of the
-- bgfx view list. Separate their submissions by a graphics frame so the outer
-- sprite samples the correct inner image even on cuts and sparse seeks.
local function nextGraphicsFrame()
    -- On desktop the embedded editor may cover the game. Ask Dora to process
    -- offscreen submissions even while presentation behind the editor sleeps.
    if Dora.App.platform == "macOS" or Dora.App.platform == "Windows" then
        Dora.emit("AppWebView", "/ide/prepare-game-frames", true)
    end
    local current = Dora.App.frame
    Dora.wait(function() return Dora.App.frame ~= current end)
end

local function capture(output, options)
    local fps = integer(options.fps, 60, "fps", 1)
    local width = integer(options.width, 1920, "width", 1)
    local height = integer(options.height, 1080, "height", 1)
    local frames = selectFrames(options, fps)
    local poolSize = math.min(#frames, integer(options.pool, 4, "pool", 1))
    local slots = {}
    for i = 1, poolSize do
        slots[i] = {target = assert(Dora.RenderTarget(width, height), "Cannot allocate render target")}
    end

    local root = Dora.Node()
    root.position = Dora.Vec2(width / 2, height / 2)
    root.scaleX = math.min(width / 1280, height / 720)
    root.scaleY = root.scaleX
    local clear = Dora.Color(0xff101925)
    -- A first offscreen visit claims the root before Director adopts new nodes.
    slots[1].target:renderWithClear(root, clear)
    local film = require("Film").new(root)
    local saved, pending, problem = 0, 0, nil
    local function freeSlot()
        for _, slot in ipairs(slots) do
            if not slot.busy then return slot end
        end
    end
    print(string.format("[SIGNAL RUN] Exporting %d frames at %dx%d to %s", #frames, width, height, output))
    for _, frame in ipairs(frames) do
        local slot = freeSlot()
        if not slot then
            Dora.wait(function() return problem or freeSlot() ~= nil end)
            slot = freeSlot()
        end
        if problem then break end
        slot.busy = true
        local filename = Path(output, string.format("frame-%06d.png", frame))
        film.update(frame / fps)
        nextGraphicsFrame()
        slot.target:renderWithClear(root, clear)
        pending = pending + 1
        local recordingSlot = slot
        Dora.thread(function()
            local ok, result = pcall(function() return recordingSlot.target:saveAsync(filename) end)
            if ok and result then
                saved = saved + 1
                if saved % 120 == 0 then
                    print(string.format("[SIGNAL RUN] Wrote %d/%d frames", saved, #frames))
                end
            else
                problem = "Could not save " .. filename .. (ok and "" or (" (" .. tostring(result) .. ")"))
            end
            pending = pending - 1
            recordingSlot.busy = false
        end)
        nextGraphicsFrame()
    end
    if pending > 0 then Dora.wait(function() return pending == 0 end) end
    root:cleanup()
    assert(not problem, problem)
    assert(saved == #frames, "Incomplete frame sequence")
    local report = {width = width, height = height, fps = fps, count = saved, first = frames[1], last = frames[#frames]}
    assert(Content:save(Path(output, "complete.json"), json.encode(report)), "Failed to write completion marker")
    print(string.format("[SIGNAL RUN] Export complete: %d frames in %s", saved, output))
end

Dora.thread(function()
    local options = readOptions()
    local destination = options.output or "SignalRun-frames"
    assert(type(destination) == "string" and destination ~= "", "Invalid output directory")
    local output = Content:isAbsolutePath(destination) and destination or Path(Content.writablePath, destination)
    assert(Content:isdir(output) or Content:mkdir(output), "Could not create " .. output)
    for _, marker in ipairs({"complete.json", "failed.json"}) do
        local path = Path(output, marker)
        if Content:exist(path) then assert(Content:remove(path), "Could not clear previous export marker") end
    end
    local ok, err = xpcall(function() capture(output, options) end, debug.traceback)
    if not ok then
        Content:save(Path(output, "failed.json"), json.encode({error = tostring(err)}))
        error(err, 0)
    end
end)
