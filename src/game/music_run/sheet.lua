local Voice = require("music_run.voice")
-- The sheet of a song: before anything is composed it says what kind of music this is and
-- who leads in which scene. There are no genres in here, only five things that can be
-- heard, so a song may be a little of everything.
local S = {}
local max, min, abs = math.max, math.min, math.abs
-- Low and high end of every trait over 46 varied recordings.
S.range = {
    hard = { 0, 0.8 },
    voice = { 0.2, 0.75 },
    quick = { 2.8, 4.8 },
    sway = { 0.1, 0.5 },
    contrast = { 0.35, 0.8 },
}
-- From this part of a scene on that is sung, the voice may lead.
S.sung = 0.42
-- Without a singer the instruments lead: from so many notes a second on, as loud as this.
S.play = { 0.7, 0.3 }

local function strength(c, t, v)
    local most = 0
    for _, key in ipairs({ "kick", "snare" }) do
        for k = -1, 1 do
            local x = v(c, key, t + 0.04 * k)
            most = x - v(c, key, t + 0.04 * k - 0.1) > 0.05 and max(most, x) or most
        end
    end
    return most
end

--- What was measured, before it is put on the scale from 0 to 1.
function S.measure(c, plan, v)
    local hits, n, turns, steps = 0, 0, 0, 0
    for _, t in ipairs(plan.beats) do
        if t >= plan.start and t < plan.finish then
            hits, n = hits + strength(c, t, v), n + 1
        end
    end
    for t = plan.start, plan.finish - 0.2, 0.2 do
        turns, steps = turns + abs(v(c, "tune", t + 0.2) - v(c, "tune", t)), steps + 1
    end
    local low, high = 1, 0
    for _, s in ipairs(plan.scenes) do
        low, high = min(low, s.heat), max(high, s.heat)
    end
    local share, rate = Voice.share(c, plan.start, plan.finish)
    return {
        hard = hits / max(1, n),
        voice = share,
        quick = rate,
        sway = turns / max(1, steps) / 0.2,
        contrast = max(0, high - low),
    }
end

--- Read the song once, and say who leads in each of these scenes.
function S.read(c, plan, scenes, v)
    if not plan.sheet then
        local raw, sheet = S.measure(c, plan, v), {}
        for key, r in pairs(S.range) do
            sheet[key] = max(0, min(1, (raw[key] - r[1]) / (r[2] - r[1])))
        end
        plan.sheet = sheet
    end
    for _, scene in ipairs(scenes) do
        local share = Voice.share(c, scene.time, scene.stop)
        scene.sung, scene.tune = nil, nil
        if scene.theme and share >= S.sung then
            -- In a verse the voice tells the story. The chorus belongs to the figure of the
            -- song, and only the long notes ring out above it.
            scene.sung = scene.style.name == "chorus" and "held" or "all"
        elseif scene.theme and c.notes then
            -- Nobody sings, so the melody instruments have the line, if they play one.
            local rate, loud = Voice.playing(c, scene.time, scene.stop)
            if rate >= S.play[1] and loud >= S.play[2] then
                scene.sung, scene.tune = scene.style.name == "chorus" and "held" or "all", true
            end
        end
    end
    return plan.sheet
end

return S
