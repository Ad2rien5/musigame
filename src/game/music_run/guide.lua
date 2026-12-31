local balance = require("music_run.balance")
local json = require("vendor.json")
local Coach = require("music_run.coach")
local Level = require("music_run.level")
local Runtime = require("music_run.runtime")
local Tracks = require("audio.tracks")
-- The tutorial is a real fight against a bundled song, cut into lessons. Every lesson
-- repeats a few bars of it until the player has done the one thing it is about. Then
-- it ends on a bar line, so the music never stumbles. Nobody loses here.
local Guide = { song = "nova" }

-- The direction the machine bets on, while its claw is on the way.
local function bet(a)
    for _, e in ipairs(a.active) do
        if e.guess and a.time >= e.warningTime and a.time < e.stop then
            return e.guess.move
        end
    end
end

-- `from` and `to` are bar lines of the song, `shots` what may come, `flow` the
-- gauge at the start and `count` how far the player is.
Guide.lessons = {
    {
        title = "MOVE",
        text = "WASD or arrows. Dodge the pink bullets. They only hurt your white core",
        from = 0,
        to = 18,
        shots = { shape = true },
        goal = 3,
        count = function(a)
            return a.dodged or 0
        end,
    },
    {
        title = "POWER",
        text = "Just dodge. Every beat fills the ring around your ship, a hit only pauses it",
        from = 36,
        to = 50,
        shots = { shape = true },
        flow = 45,
        goal = 16,
        count = function(a)
            return a.fills or 0
        end,
    },
    {
        title = "STRIKE BACK",
        text = "Your ring is full. Press SPACE when the outer ring closes on it: that is the beat",
        from = 40,
        to = 54,
        shots = { shape = true },
        flow = 100,
        refill = true,
        goal = 1,
        live = function(a)
            local b = a.blow
            if b and a.time < b.time + 2.5 then
                return b.perfect and "On the beat! It hits twice as hard"
                    or "That works, but on the beat it hits twice as hard. Once more"
            end
        end,
        count = function(a)
            return a.blow and a.blow.done and a.perfects or 0
        end,
    },
    {
        title = "FOOL THE MACHINE",
        text = "It learns where you flee, leans that way and closes a claw there",
        from = 40,
        to = 48,
        shots = { shape = true, guess = true },
        goal = 1,
        live = function(a)
            local move = bet(a)
            return move and "It bets that you go " .. move:upper() .. ". Go another way"
        end,
        count = function(a)
            -- Only a flight to another place counts, standing still does not.
            return a.coach.mind.total - a.coach.mind.right
        end,
    },
    {
        title = "THE DROP",
        text = "The song opens up soon. A full ring you saved hits twice as hard there",
        from = 58,
        to = 74,
        flow = 100,
        goal = 1,
        live = function(a)
            return a.blast and "Amber shows where a big strike lands. Leave it before the beat"
        end,
        count = function(a)
            return a.blast and a.time > a.blast.time + 8 and 1 or 0
        end,
    },
}

--- Begin a lesson, or its next round. The player stays where they are.
local function begin(s, again)
    local r = s.run
    local l, plan, old = Guide.lessons[r.lesson], r.chart.plan, r.arena
    r.done = again and r.done + l.count(old) or 0
    r.passed = nil
    local memory = Level.memory(plan)
    memory.checkpoints, memory.events = {}, {}
    for _, q in ipairs(plan.events) do
        if q.time >= l.from and q.time < l.to and (not l.shots or l.shots[q.shot]) then
            memory.events[#memory.events + 1] = q
        end
    end
    -- What the machine learned about the player lasts for the whole tutorial, the
    -- score of its guesses is counted from here.
    local mind = r.coach.mind
    require("music_run.mind").rewind(mind)
    mind.total, mind.right = 0, 0
    local a = Runtime.new(r.chart, l.from, r.chart.duration, memory)
    a.coach, a.noAssist = r.coach, true
    if old then
        a.player = old.player
    end
    a.score.flow = l.flow or old and math.min(90, old.score.flow) or 0
    a.immune = l.from + 0.5
    r.arena, r.start = a, l.from
    -- Sounds and pictures of the round before belong to it.
    r.hit, r.rescues, r.blasts, r.broken, r.told, r.stun, r.blow, r.misread =
        nil, nil, nil, nil, nil, nil, nil, nil
    s.track.source:seek(l.from)
end

function Guide.open(s)
    local own = s.track
    own.source:stop()
    local track = own.id == Guide.song and own or Tracks.demo(Guide.song)
    local name = "assets/mr-" .. track.audioId .. "-htdemucs-1.json"
    local c = json.decode(assert(love.filesystem.read(name), "The tutorial song is missing"))
    c.mode = "easy"
    -- The lessons count on a few guesses and waves, so the machine only keeps the rhythm here.
    c.notes = nil
    Runtime.compile(c)
    -- Lessons are easier in a room that stays as it is.
    c.plan.chamber = nil
    s.track, s.state = track, "run"
    s.run = {
        mode = "play",
        chart = c,
        guide = true,
        own = own,
        lesson = 1,
        done = 0,
        best = 0,
        coach = Coach.new({ fixed = true }),
    }
    track.source:setVolume(s.volume / 100)
    begin(s)
    assert(track.source:play(), "Tutorial audio unavailable")
end

--- Give the player their own song back.
local function leave(s)
    s.track.source:stop()
    s.track = s.run.own
    s.run, s.state = nil, "menu"
end

local function advance(s)
    local r = s.run
    if r.lesson == #Guide.lessons then
        s.track.source:stop()
        r.mode = "won"
        return
    end
    r.lesson = r.lesson + 1
    begin(s)
end

--- How much of the lesson is done, up to its goal.
function Guide.progress(r)
    local l = Guide.lessons[r.lesson]
    return math.min(l.goal, r.done + l.count(r.arena)), l.goal
end

--- After every step of the game: nobody dies, and a finished lesson gives way to
-- the next one on a bar line.
function Guide.follow(s)
    local r = s.run
    local a, l = r.arena, Guide.lessons[r.lesson]
    if a.hp <= 1 then
        a.hp = balance.lives
    end
    if r.lesson < 3 then
        -- The strike has a lesson of its own.
        a.score.flow = math.min(90, a.score.flow)
    end
    if l.refill and (not a.blow or a.blow.done) and a.time > (a.rescued and a.rescued.time + 1 or 0) then
        a.score.flow = 100
    end
    local n, goal = Guide.progress(r)
    if n >= goal and not r.passed then
        -- One bar to enjoy it, then on with the first beat of another.
        local bar = 4 * r.chart.plan.beat
        r.passed = l.from + bar * math.ceil((a.time + 0.5 * bar - l.from) / bar)
    end
    if r.passed and a.time >= math.min(r.passed, l.to) then
        advance(s)
    elseif a.time >= l.to then
        begin(s, true)
    end
end

function Guide.key(s, key)
    local r = s.run
    if key == "escape" then
        leave(s)
    elseif key == "space" and r.mode == "play" then
        Runtime.strike(r.arena)
    elseif key == "r" then
        if r.mode == "won" then
            r.lesson, r.mode = 1, "play"
        elseif r.mode ~= "play" then
            return
        end
        begin(s)
        s.track.source:play()
    elseif key == "return" then
        if r.mode == "paused" then
            s.track.source:play()
            r.mode = "play"
        elseif r.mode == "won" then
            leave(s)
            require("music_run.controller").open(s)
        elseif r.mode == "play" then
            advance(s)
        else
            leave(s)
        end
    end
end

--- What the lesson says right now.
function Guide.text(r)
    local l = Guide.lessons[r.lesson]
    if r.passed then
        return "That is it!"
    end
    return l.live and l.live(r.arena) or l.text
end

return Guide
