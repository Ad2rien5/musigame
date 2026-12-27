-- Print the campaign cards of the bundled songs, read from their real levels.
-- lua scripts/cards.lua > src/game/assets/campaign17.json
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local assets = "src/game/assets/"
local function read(name)
    local f = assert(io.open(assets .. name, "rb"))
    local bytes = f:read("*a")
    f:close()
    return bytes
end
local rows = {}
for _, song in ipairs(J.decode(read("catalog.json"))) do
    local plan = M.compile(J.decode(read("mr-" .. song.audioId .. "-htdemucs-1.json"))).plan
    rows[#rows + 1] = string.format(
        '    %s: { "boss": %s, "difficulty": %d, "id": %s, "length": %.2f }',
        J.encode(song.id),
        J.encode(plan.profile.boss),
        plan.profile.difficulty,
        J.encode(song.audioId),
        plan.finish - plan.start
    )
end
table.sort(rows)
print("{\n" .. table.concat(rows, ",\n") .. "\n}")
