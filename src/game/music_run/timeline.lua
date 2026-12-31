-- Optional layers are keyed by recording, independent of the stem chart.
local json = require("vendor.json")
local T = {}
local function read(name, path)
    if not path then
        return love.filesystem.read(name)
    end
    local f = io.open((path:match("^(.*/)") or "") .. name, "rb")
    if not f then
        return
    end
    local bytes = f:read("*a")
    f:close()
    return bytes
end
local function times(list, duration)
    assert(type(list) == "table")
    local last = -1
    for _, t in ipairs(list) do
        assert(t >= 0 and t > last and t <= duration + 0.1)
        last = t
    end
end
local labels = {
    intro = "Intro",
    verse = "Verse",
    chorus = "Chorus",
    bridge = "Bridge",
    outro = "Outro",
    prechorus = "PreChorus",
    silence = "Break",
    breakdown = "Break",
    solo = "Build",
}
function T.attach(c, path)
    local id = c.audioId
    if type(id) ~= "string" or #id ~= 64 or not id:match("^%x+$") then
        return
    end
    local function layer(key)
        local data = json.decode(read("v3-" .. key .. "-" .. id .. ".json", path))
        assert(data.timelineVersion == 3 and data.audioId == id)
        return data
    end
    pcall(function()
        -- Bundled songs carry their beats in the same file.
        local b = c.beatMap or layer("beat")
        times(b.beats, c.duration)
        times(b.downbeats, c.duration)
        assert(
            b.preferStem ~= true
                and #b.beats >= 4
                and b.regularity >= 0.7
                and b.regularity <= 1
                and b.bpm >= 40
                and b.bpm <= 240
        )
        -- A sparse grid can be correct during silence. Reject gaps over active drums.
        local last = 0
        for i = 1, #b.beats + 1 do
            local stop = b.beats[i] or c.duration
            if stop - last > 3 then
                local active = 0
                for j = math.floor(last * c.fps) + 1, math.floor(stop * c.fps) do
                    if (c.features.drums[j] or 0) > 0.12 then
                        active = active + 1
                    end
                end
                assert(active < c.fps)
            end
            last = stop
        end
        c.beats, c.downbeats, c.bpm = b.beats, b.downbeats, b.bpm
        c.beatModel, c.regularity = "Beat This!", b.regularity
    end)
    -- When the melody instruments play their notes. Loudness stands in where nobody listened.
    local heard, n = pcall(function()
        local n = c.notes or layer("notes")
        times(n.times, c.duration)
        assert(#n.sure == #n.times)
        return n
    end)
    c.notes = heard and n or nil
    pcall(function()
        local s = layer("structure")
        local sections, last = {}, 0
        for i, b in ipairs(s.segments) do
            assert(math.abs(b.start - last) < 0.2 and b["end"] > b.start and type(b.label) == "string")
            local label = labels[b.label:lower():gsub("[^a-z]", "")]

            sections[i] = { time = b.start, label = label, phrase = label == "Chorus" and 10000 or i }
            last = b["end"]
        end
        assert(#sections >= 2 and math.abs(last - c.duration) < 2)
        c.structureModel, c.songSections = "All-In-One", sections
    end)
end
return T
