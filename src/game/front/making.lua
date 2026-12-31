local Menu = require("front.menu")
local Face = require("front.face")
-- What the game does with a new song while somebody waits: four steps, one after the other.
local g = love.graphics
local label = Menu.label
local M = {}
M.steps = {
    { "Find the voice", "Who sings or plays the melody, and when" },
    { "Follow the beat", "Drums, bass, loud and quiet parts" },
    { "Design attacks", "Simulated players try them out" },
    { "Fit the modes", "Relaxed, Normal and Hell" },
}

--- `step` is running and `share` of it is done.
function M.draw(title, step, share, text, keys)
    label(36, "Writing the level", 0, 150, Face.mint, 1280)
    label(24, Menu.fit(24, title or "", 900), 0, 202, nil, 1280)
    local wide = 250
    for i, x in ipairs(M.steps) do
        local left = 640 + (i - 3) * (wide + 16) + 8
        local done = i < step and 1 or i == step and math.max(0, math.min(1, share)) or 0
        Face.card(left, 280, wide, 118)
        g.setColor(0.2, 0.2, 0.36)
        g.rectangle("fill", left + 18, 376, wide - 36, 6, 3)
        g.setColor(Face.mint)
        if done > 0.02 then
            g.rectangle("fill", left + 18, 376, (wide - 36) * done, 6, 3)
        end
        label(19, x[1], left + 18, 296, done == 0 and i ~= step and Face.dim or nil)
        label(14, x[2], left + 18, 326, Face.dim, wide - 60, "left")
        if done >= 1 then
            Menu.tick(left + wide - 26, 306, Face.mint)
        end
    end
    label(16, text or "", 0, 432, Face.gold, 1280)
    label(16, keys, 0, 480, Face.dim, 1280)
end

--- A song from the disk on its first way through the quick analysis.
function M.reading(s)
    Face.clear()
    local job = s.job
    if job.demo then
        label(36, job.demo.name, 0, 290, nil, 1280)
        label(16, job.demo.artist, 0, 342, Face.dim, 1280)
        g.setColor(Face.mint)
        g.rectangle("fill", 540, 384, 200 * math.min(1, job.progress), 4, 2)
        return
    end
    -- The light ear runs first and fills a tenth of the bar.
    local p, name = job.progress, (job.path or ""):match("[^/\\]+$")
    if p < 0.1 then
        M.draw(name, 1, p / 0.1, "", "Esc   Cancel")
    else
        M.draw(name, 2, (p - 0.1) / 0.8, "", "Esc   Cancel")
    end
end

return M
