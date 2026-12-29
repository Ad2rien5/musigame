-- Whoever downloads the game gets every bundled song with its full map, its own
-- scenes and a campaign card that tells the truth.
package.path = "./src/game/?.lua;" .. package.path
local M = require("music_run.runtime")
local J = require("vendor.json")
local function read(name)
    local f = assert(io.open("src/game/assets/" .. name, "rb"), name .. " is missing")
    local bytes = f:read("*a")
    f:close()
    return bytes
end
local own = J.decode(read("themes.json"))
local songs, cards = J.decode(read("catalog.json")), J.decode(read("campaign17.json"))
local credits, patterns, stars = read("../CREDITS.md"), {}, {}
assert(#songs == 14)
for _, song in ipairs(songs) do
    local c = M.compile(J.decode(read("mr-" .. song.audioId .. "-htdemucs-1.json")))
    local plan, card = c.plan, cards[song.id]
    assert(c.audioId == song.audioId and not c.basic and #plan.scenes > 0, song.id)
    assert(math.abs(c.duration - song.duration) < 0.3, song.id .. " has the map of another song")
    assert(
        card.id == song.audioId
            and card.difficulty == plan.profile.difficulty
            and card.boss == plan.profile.boss,
        song.id .. " card"
    )
    assert(own[song.audioId], song.id .. " has no attacks of its own")
    assert(math.abs(card.length - plan.finish + plan.start) < 0.02, song.id .. " length")
    assert(
        song.artist == "Musigame" or credits:find(song.name, 1, true) or credits:find(song.artist, 1, true),
        song.id .. " has no credit"
    )
    for _, scene in ipairs(plan.scenes) do
        patterns[scene.machine] = true
    end
    stars[plan.profile.difficulty] = true
end
local n, levels = 0, 0
for _ in pairs(patterns) do
    n = n + 1
end
for _ in pairs(stars) do
    levels = levels + 1
end
assert(n >= 6 and levels >= 3, "the campaign shows too little of the game: " .. n .. " " .. levels)
print("PASS: every bundled song has a full map, a credit and an honest card")
