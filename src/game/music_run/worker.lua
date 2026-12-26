require("love.filesystem")
require("love.data")
local id, path, demo, out = ...
local input = "mr-" .. id .. ".audio"
local output = "mr-" .. id .. "-htdemucs-1.json"
local function work()
    assert(#id == 64 and id:match("^%x+$"))
    local raw
    if demo then
        raw = assert(love.filesystem.read(path))
    else
        local file = assert(io.open(path, "rb"))
        raw = file:read(64 * 1024 * 1024 + 1)
        file:close()
    end
    assert(
        raw and love.data.encode("string", "hex", love.data.hash("sha256", raw)) == id,
        "Recording changed"
    )
    assert(love.filesystem.write(input, raw))
    -- No user path enters the shell. Only validated hex IDs reach the helper.
    local cmd = [[root="$HOME/Library/Application Support/MusigameAnalyzer"; cd "$HOME/Library/Application Support/LOVE/musigame" && "$root/venv/bin/python" "$root/analyze.py" ]]
        .. input
        .. " "
        .. output
    local pipe = assert(io.popen(cmd, "r"))
    for line in pipe:lines() do
        local n = tonumber(line)
        if n then
            out:push(n)
        end
    end
    pipe:close()
    if love.filesystem.getInfo(output) then
        local optional = [[root="$HOME/Library/Application Support/MusigameAnalyzer"; cd "$HOME/Library/Application Support/LOVE/musigame" && test -f "$root/timeline.py" && "$root/beat17/bin/python" "$root/timeline.py" beat --file ]]
            .. input
        os.execute(optional)
    end
    return assert(love.filesystem.read(output), "Local model unavailable")
end
local ok, value = pcall(work)
love.filesystem.remove(input)
out:push({ ok = ok, data = tostring(value) })
