-- The only file that knows which computer the game runs on: how to read a song
-- the player picked and where the optional analyzer lives. Nothing here fails on
-- a computer without it.
local S = {}
local windows = package.config:sub(1, 1) == "\\"
-- Part of LÖVE. Plain Lua, which runs the tests, does not have it.
local native, ffi = pcall(require, "ffi")

-- Windows opens files by their name in an old code page, so a song called
-- "Şarkı.mp3" would never be found. This reads it by its real name.
local wide
local function open(path)
    if not wide then
        ffi.cdef([[
            int MultiByteToWideChar(unsigned int, unsigned long, const char *, int, wchar_t *, int);
            void *_wfopen(const wchar_t *, const wchar_t *);
            size_t fread(void *, size_t, size_t, void *);
            int fclose(void *);
        ]])
        wide = function(text)
            local n = ffi.C.MultiByteToWideChar(65001, 0, text, -1, nil, 0)
            local buffer = ffi.new("wchar_t[?]", math.max(1, n))
            ffi.C.MultiByteToWideChar(65001, 0, text, -1, buffer, n)
            return buffer
        end
    end
    local handle = ffi.C._wfopen(wide(path), wide("rb"))
    return handle ~= nil and handle or nil
end

--- All bytes of a file, at most `limit`, or nil when it cannot be opened.
function S.read(path, limit)
    if not (windows and native) then
        local f = io.open(path, "rb")
        local bytes = f and f:read(limit)
        if f then
            f:close()
        end
        return bytes
    end
    local handle = open(path)
    if not handle then
        return nil
    end
    local parts, size, left = {}, 262144, limit
    local buffer = ffi.new("char[?]", size)
    while left > 0 do
        local n = tonumber(ffi.C.fread(buffer, 1, math.min(size, left), handle))
        if n == 0 then
            break
        end
        parts[#parts + 1], left = ffi.string(buffer, n), left - n
    end
    ffi.C.fclose(handle)
    return #parts > 0 and table.concat(parts) or nil
end

function S.exists(path)
    return type(path) == "string" and S.read(path, 1) ~= nil
end

-- The shell fills in the personal part of every path, so none of it is ever
-- part of a command that the game writes.
local homes = {
    ["OS X"] = {
        tools = { "HOME", "/Library/Application Support/MusigameAnalyzer" },
        shell = [["$HOME/Library/Application Support/MusigameAnalyzer"]],
        save = [["$HOME/Library/Application Support/%s"]],
    },
    Linux = {
        tools = { "HOME", "/.local/share/MusigameAnalyzer" },
        shell = [["${XDG_DATA_HOME:-$HOME/.local/share}/MusigameAnalyzer"]],
        save = [["${XDG_DATA_HOME:-$HOME/.local/share}/%s"]],
    },
    Windows = {
        tools = { "LOCALAPPDATA", "\\MusigameAnalyzer" },
        shell = [["%LOCALAPPDATA%\MusigameAnalyzer"]],
        save = [["%%APPDATA%%\%s"]],
    },
}

local function tool(name)
    local home = homes[love.system.getOS()]
    local root = home and os.getenv(home.tools[1])
    if not root then
        return false
    end
    root = root .. home.tools[2]
    if love.system.getOS() == "Linux" and (os.getenv("XDG_DATA_HOME") or "") ~= "" then
        root = os.getenv("XDG_DATA_HOME") .. "/MusigameAnalyzer"
    end
    local f = io.open(root .. "/" .. name, "rb")
    if f then
        f:close()
    end
    return f ~= nil
end

local function python(env)
    return env .. (windows and "/Scripts/python.exe" or "/bin/python")
end

--- Is the optional full analysis installed? `kind` is "stems" or "beats".
function S.analyzer(kind)
    if kind == "beats" then
        return tool("timeline.py") and tool(python("beat17"))
    end
    return tool("analyze.py") and tool(python("venv"))
end

--- A command that runs one analyzer script inside the save folder. `words` are
-- fixed options and validated file names, never something a person typed. It gives way to
-- the game, because the player may already be in a run.
function S.command(env, script, words)
    local name = love.system.getOS()
    local home = homes[name]
    local slash = windows and "\\" or "/"
    local folder = love.filesystem.getIdentity()
    if not love.filesystem.isFused() then
        folder = (name == "Linux" and "love" or "LOVE") .. slash .. folder
    end
    local root = home.shell:sub(1, -2) .. slash
    return table.concat({
        windows and "cd /d" or "cd",
        home.save:format(folder),
        "&&",
        windows and 'start "" /b /wait /belownormal' or "nice -n 15",
        root .. python(env):gsub("/", slash) .. '"',
        root .. script .. '"',
        words,
    }, " ")
end

return S
