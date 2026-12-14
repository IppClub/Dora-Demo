-- Campaign profiles are small UTF-8 strings. Keep the latest profile in memory
-- even if the operating system or the browser refuses a write.
local D = require("Dora")
local content, path = D.Content, D.Path
local web = D.App.platform == "Web"
local folder = path(content.writablePath,web and "saves" or "SteelTempest")
local file = path(folder,"SteelTempest-v1.txt")
local marker = file..".storage"
local state, current = "new", nil
local save = {}

local function persistent()
    -- The single-file Web player updates this flag synchronously on close.
    -- Other Dora players manage their writable storage themselves.
    return not web or not content:exist(marker) or content:load(marker) == "1"
end

local function restore()
    if content:exist(file) then
        local text = content:load(file)
        if text and #text > 0 then
            current, state = text, "saved"
        end
    end
    if not persistent() then state = "session" end
end
if not pcall(restore) then state = "session" end

local function commit(text)
    if web then return content:save(file,text) and persistent() end
    if not content:exist(folder) and not content:mkdir(folder) then return false end
    -- A failed write must leave the previous campaign intact.
    local temp = file..".tmp"
    return content:save(temp,text) and content:load(temp) == text and content:move(temp,file)
end

function save.read()
    return current
end

function save.write(text)
    if type(text) ~= "string" or #text == 0 then return false end
    current = text
    local ok, written = pcall(commit,text)
    state = (ok and written) and "saved" or "session"
    return state == "saved"
end

function save.status()
    return state
end

return save
