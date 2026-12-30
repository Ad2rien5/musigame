package.path = "./src/game/?.lua;./?.lua;" .. package.path
local json = require("vendor.json")
local sim = require("music_run.runtime")
local Composer = require("music_run.composer")
local Themes = require("music_run.themes")
local balance = require("music_run.balance")
local function read(name)
    local f = assert(io.open(name, "rb"))
    local bytes = f:read("*a")
    f:close()
    return bytes
end
local function song(id, mode)
    local c = json.decode(read("src/game/assets/mr-" .. id .. "-htdemucs-1.json"))
    c.mode = mode or "normal"
    return sim.compile(c)
end

-- The five known machines are the ruler for how far two attacks have to be apart.
local limit = Composer.limit()
assert(limit > 0.2 and limit < 0.6)

local looks, count = {}, 0
for id, x in pairs(json.decode(read("src/game/assets/themes.json"))) do
    count = count + 1
    local places, flights = {}, {}
    for _, role in ipairs(Themes.roles) do
        assert(Themes.valid(x[role]), "a broken theme")
        assert(not places[x[role].from] and not flights[x[role].flight], "two themes of a song are alike")
        places[x[role].from], flights[x[role].flight] = true, true
    end
    assert(x.main.ways ~= "comb" or x.chorus.ways ~= "comb", "no way out that follows the melody")
    local up, moves = 0, 0
    for _, mode in ipairs({ "easy", "normal", "hell" }) do
        local c = song(id, mode)
        assert(c.themes, "the themes of a bundled song were not found")
        if mode == "normal" then
            looks[#looks + 1] = {}
            for k, role in ipairs(Themes.roles) do
                looks[#looks][k] = Composer.look(x[role], c.plan.signature)
            end
        end
        for _, role in ipairs(Themes.roles) do
            assert(Composer.clear(x[role], c.plan.signature) > 0.6, "a theme is hard to read")
        end
        local rule = balance.fit
        assert(
            x.tune[mode] >= rule.least and x.tune[mode] <= rule.most,
            "the song was not fitted to its mode"
        )
        local own, all, before = 0, 0, nil
        local a = sim.new(c, c.plan.start, c.duration)
        for _, scene in ipairs(c.plan.scenes) do
            if not scene.special then
                all, own = all + 1, own + (scene.theme and 1 or 0)
            end
            assert((scene.machine == "own") == (scene.theme ~= nil))
            local last
            for _, q in ipairs(scene.theme and scene.shapes or {}) do
                local e = require("music_run.show").make(a, q, sim.value)
                local count = 0
                for _, b in ipairs(e.shots) do
                    count = count + (b.bent and 0 or 1)
                    if b.heir then
                        -- A bend goes on exactly where the last stretch ended.
                        local n, u = b.heir, b.out - e.origin
                        assert(b.out == n.from and n.bent, "a shot disappears at its bend")
                        local x1, y1 = b.x + b.dx * b.speed * u, b.y + b.dy * b.speed * u
                        local x2, y2 = n.x + n.dx * n.speed * u, n.y + n.dy * n.speed * u
                        assert((x1 - x2) ^ 2 + (y1 - y2) ^ 2 < 0.01, "a shot jumps at its bend")
                    end
                    local bx, by = b.px or b.x, b.py or b.y
                    assert(bx >= 60 and bx <= 1220 and by >= 68 and by <= 652, "a shot starts outside")
                end
                assert(count > 1 and count < 130, "a wave is empty or a flood: " .. count)
                if q.theme.ways ~= "comb" then
                    assert(q.door >= 0 and q.door <= 1)
                    if last and last.theme == q.theme and q.theme.from ~= "center" then
                        -- The way out goes where the melody goes.
                        local tune = sim.value(c, "tune", q.time)
                        local step = q.door - last.door
                        if math.abs(step) > 0.02 then
                            moves = moves + 1
                            up = up + ((tune - last.door) * step > 0 and 1 or 0)
                        end
                        -- And the ship can follow it.
                        local long = ({
                            top = 1152,
                            bottom = 1152,
                            ends = 1152,
                            left = 576,
                            right = 576,
                            sides = 576,
                        })[q.theme.from]
                        assert(
                            not long
                                or math.abs(step) * (long - Themes.open(q.theme, q.gap))
                                    <= 0.81 * 430 * balance.show[mode].steer * (q.time - last.time)
                        )
                    end
                    last = q
                end
            end
            before = scene
        end
        assert(before and own / all >= 0.5, "the song hardly plays its own attacks")
    end
    local round = x.main.ways ~= "comb" and x.main.from == "center"
        or x.chorus.ways ~= "comb" and x.chorus.from == "center"
    assert(round or moves > 5, "the way out never moves")
    assert(up >= 0.8 * moves, "the way out ignores the melody")
end
assert(
    count == #json.decode(read("src/game/assets/catalog.json")),
    "a bundled song has no attacks of its own"
)
-- The search may shrink the distance when no place is left, but never to nothing.
local full, pairs_ = 0, 0
for i, a in ipairs(looks) do
    for k = 1, i - 1 do
        for role = 1, #Themes.roles do
            local away = Composer.apart(a[role], looks[k][role])
            assert(away >= 0.45 * limit, "two songs share a theme")
            pairs_, full = pairs_ + 1, full + (away >= limit - 1e-3 and 1 or 0)
        end
    end
end
assert(full / pairs_ > 0.9, "too many themes are alike")

-- Broken files are ignored.
assert(not Themes.valid(nil) and not Themes.valid({}) and not Themes.valid({ from = "moon" }))

-- The search is repeatable. A small one is enough to see that.
local id = "94cfd23eb13868440b8be4ed0e089ac744cd54be7eb19fa352edf7daf4a7b440"
local cache = {}
local function fresh(mode)
    if not cache[mode] then
        local c = json.decode(read("src/game/assets/mr-" .. id .. "-htdemucs-1.json"))
        c.mode, c.themes = mode, false
        cache[mode] = sim.compile(c)
        assert(cache[mode].plan.scenes[1].theme == nil)
        assert(cache[mode].plan.last and cache[mode].plan.finale, "a new song has no finale")
    end
    return cache[mode]
end
Composer.crowd, Composer.rounds, balance.fit.tries = 3, 1, 1
local one, two = Composer.design(fresh, id), Composer.design(fresh, id)
assert(one and one.main.from == two.main.from and one.tried == two.tried)
assert(Themes.name(one.main) == Themes.name(two.main) and Themes.name(one.chorus) == Themes.name(two.chorus))
print("PASS themes: every song has attacks of its own, and they follow its melody")
