package.path = "./src/game/?.lua;" .. package.path
-- Every mix must give a whole machine. The canvas only checks its numbers.
local drawn = 0
local function check(...)
    for _, x in ipairs({ ... }) do
        for _, n in ipairs(type(x) == "table" and x or { x }) do
            if type(n) == "number" then
                assert(n == n and math.abs(n) < 1e5, "a part of a machine has no place")
            end
        end
    end
    drawn = drawn + 1
end
love = {
    graphics = setmetatable({}, {
        __index = function()
            return check
        end,
    }),
}
local Frame = require("music_run.machine_frame")
local Signature = require("music_run.signature")
local z = { drums = 0.2, bass = 0.3, vocals = 0.3, other = 0.3, hat = 0.05 }
local families = Signature.families(z)
assert(#families == 5)
local contour = {}
for i = 1, 16 do
    contour[i] = i / 16
end
for _, first in ipairs(families) do
    for _, second in ipairs(families) do
        for _, ring in ipairs({ 0, 1 }) do
            local before = drawn
            Frame.draw({
                x = 640,
                y = 360,
                angle = 1,
                lean = 0.1,
                blow = ring,
                mark = { family = first.name, second = second.name, arms = 8, contour = contour },
                color = { 0.3, 0.5, 1 },
                other = { 0.5, 0.3, 1 },
                size = 1,
                scale = 1,
                open = ring,
                ring = ring,
                step = 3,
                pulse = ring,
                bass = ring,
                voice = ring,
                turn = 0,
                time = 10,
                left = 4,
                lost = { [5] = 9.5 },
            })
            assert(drawn > before + 20, first.name .. " with " .. second.name .. " is not drawn")
        end
    end
end

-- A blow takes plates, nothing brings them back by itself, and the last blow takes all.
local a = { time = 1 }
assert(Frame.armour(a, 0, 5).left == 9)
a.time = 2
local worn = Frame.armour(a, 2, 5)
assert(worn.left == 6 and worn.lost[7] == 2 and worn.lost[9] == 2 and not worn.lost[6])
a.time = 3
assert(Frame.armour(a, 5, 5).left == 0 and a.armour.lost[7] == 2 and a.armour.lost[1] == 3)
assert(Frame.armour({ time = 1 }, 9, 5).left == 0)
print("PASS: every mix builds a machine, and blows tear its armour off")
