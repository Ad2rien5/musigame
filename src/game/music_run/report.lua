-- What the AI saw in one run, told in one sentence. It only reads the arena.
local R = {}
local names = {
    turntable = "the Spiral",
    drumkit = "the Shockwave",
    equalizer = "the Curtain",
    strings = "the Weave",
    lasers = "the Crosslight",
    cover = "the Speaker Wall",
    spot = "the Spotlight",
    rush = "the Drop gates",
    own = "the machine of this song",
    ["the trap"] = "a good guess",
}
R.names = names

--- Remember when something happened, for the map on the result screen.
function R.mark(a, kind, source)
    local m = a.memory
    m.marks = m.marks or {}
    m.marks[#m.marks + 1] = { time = a.time, kind = kind, source = source, side = a.side }
end

function R.comment(a)
    local m = a.memory
    local count, worst, late, hits = {}, nil, 0, 0
    local middle = (a.chart.plan.start + a.finish) / 2
    for _, x in ipairs(m.marks or {}) do
        if x.kind == "hit" then
            hits = hits + 1
            late = late + (x.time > middle and 1 or 0)
            count[x.source] = (count[x.source] or 0) + 1
            if not worst or count[x.source] > count[worst] then
                worst = x.source
            end
        end
    end
    if hits == 0 then
        return a.broken and "Nothing touched you, and the machine is scrap."
            or "Nothing touched you. Fly closer to the shots and the machine will break too."
    end
    if worst == "the trap" and count[worst] > 1 then
        return "It guessed your way and hit " .. count[worst] .. " times. Watch its eye, then go another way."
    end
    local name = names[worst] or worst
    if count[worst] == 1 and hits > 2 then
        return "No single attack beats you. The hits came from everywhere."
    elseif hits >= 3 and late / hits >= 0.75 then
        return "You hold the first half. Then " .. name .. " catches you when the song heats up."
    elseif hits >= 3 and late / hits <= 0.25 then
        return "You start cold: " .. name .. " hits you early, then you find the rhythm."
    elseif a.broken and hits <= 2 then
        return "Only " .. name .. " reached you, and the machine still fell apart."
    end
    return name:sub(1, 1):upper()
        .. name:sub(2)
        .. " hit you "
        .. (count[worst] > 1 and count[worst] .. " times" or "once")
        .. ". Practice its opening."
end
return R
