local D=require("Dora")
local WebAssets={}
local filesInFlight={}

function WebAssets.model(name)
    return "Models/"..name..".glb"
end

-- This is called from a Dora coroutine. Content:loadAsync asks the Web
-- player to mount a missing file from the game manifest before reading it.
function WebAssets.fetch(path)
    if D.Content:exist(path) then return true end
    local active=filesInFlight[path]
    if active then
        D.wait(function() return active.done end)
        return active.ok
    end
    active={}
    filesInFlight[path]=active
    local ok=pcall(D.Content.loadAsync,D.Content,path)
    active.ok=ok and D.Content:exist(path)
    active.done=true
    filesInFlight[path]=nil
    return active.ok
end

-- Native installs and Studio snapshots already have the full project.
-- Preserve their synchronous transitions, and only show progress when
-- some of the required files really need a network request.
function WebAssets.missing(paths)
    local result,seen={},{}
    if D.App.platform=="Web" then
        for _,path in ipairs(paths) do
            if not seen[path] and not D.Content:exist(path) then
                seen[path]=true
                result[#result+1]=path
            end
        end
    end
    return result
end

function WebAssets.load(paths,progress,complete)
    if #paths==0 then
        if complete then complete(true) end
        return
    end
    local nextIndex,remaining,failed=1,#paths,false
    for _=1,math.min(4,#paths) do
        D.thread(function()
            while nextIndex<=#paths do
                local path=paths[nextIndex]
                nextIndex=nextIndex+1
                if not WebAssets.fetch(path) then failed=true end
                remaining=remaining-1
                if progress then progress(#paths-remaining,#paths) end
                if remaining==0 and complete then complete(not failed) end
            end
        end)
    end
end

return WebAssets
