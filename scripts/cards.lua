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
    local c = M.compile(J.decode(read("mr-" .. song.audioId .. "-htdemucs-1.json")))
    local card = require("music_run.campaign").describe(c.plan)
    local face, parts = card.face, {}
    for _, key in ipairs({ "contour", "line", "beam" }) do
        local list = {}
        for i, x in ipairs(face[key]) do
            list[i] = string.format("%.2f", x)
        end
        parts[#parts + 1] = string.format('"%s": [%s]', key, table.concat(list, ", "))
    end
    rows[#rows + 1] = string.format(
        '    %s: { "boss": %s, "difficulty": %d, "id": %s, "length": %.2f,\n'
            .. '        "face": { "family": %s, "second": %s, "arms": %d, %s } }',
        J.encode(song.id),
        J.encode(card.boss),
        card.difficulty,
        J.encode(song.audioId),
        card.length,
        J.encode(face.family),
        J.encode(face.second),
        face.arms,
        table.concat(parts, ", ")
    )
end
table.sort(rows)
print("{\n" .. table.concat(rows, ",\n") .. "\n}")
