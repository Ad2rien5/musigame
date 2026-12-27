require("love.filesystem")
require("love.data")
require("love.system")
local System = require("system")
local id, path, out = ...
local input = "mr-" .. id .. ".audio"
local output = "mr-" .. id .. "-htdemucs-1.json"
local function work()
    assert(#id == 64 and id:match("^%x+$"))
    local raw = System.read(path, 64 * 1024 * 1024 + 1)
    assert(
        raw and love.data.encode("string", "hex", love.data.hash("sha256", raw)) == id,
        "Recording changed"
    )
    assert(love.filesystem.write(input, raw))
    local pipe = assert(io.popen(System.command("venv", "analyze.py", input .. " " .. output), "r"))
    for line in pipe:lines() do
        local n = tonumber(line)
        if n then
            out:push(n)
        end
    end
    pipe:close()
    if love.filesystem.getInfo(output) and System.analyzer("beats") then
        os.execute(System.command("beat17", "timeline.py", "beat --file " .. input))
    end
    return assert(love.filesystem.read(output), "Local model unavailable")
end
local ok, value = pcall(work)
love.filesystem.remove(input)
out:push({ ok = ok, data = tostring(value) })
