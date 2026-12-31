require("love.filesystem")
-- The thread that meets the machine of an analysed song without playing it, for the menu.
local id, channel = ...
local json = require("vendor.json")
local ok, card = pcall(function()
    local c = json.decode(assert(love.filesystem.read("mr-" .. id .. "-htdemucs-1.json")))
    c.audioId = id
    return json.encode(require("music_run.campaign").describe(require("music_run.runtime").compile(c).plan))
end)
channel:push(ok and card or false)
