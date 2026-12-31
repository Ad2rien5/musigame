local Score = require("music_run.score")
-- The tour through the bundled songs. Every city is about one idea of the game. Its last
-- song is the boss: whoever finishes it and does the task of the city has understood the
-- idea. Nothing is locked, the map only shows where to go next.
local T = {}

--- The longest stretch of a run without a hit, in seconds.
local function untouched(a)
    local from, long = a.from, 0
    for _, x in ipairs(a.memory.marks or {}) do
        if x.kind == "hit" and x.time >= a.from then
            long, from = math.max(long, x.time - from), x.time
        end
    end
    return math.max(long, a.time - from)
end

T.cities = {
    {
        name = "Old Town",
        idea = "Learn the pattern",
        text = "Every phrase comes back. Dodge it once and you know it",
        songs = { "monkeys", "rag", "king", "can" },
        task = { text = "Stay untouched for 30 seconds", goal = 30, count = untouched },
    },
    {
        name = "Harbour",
        idea = "Strike on the beat",
        text = "The music fills your ring. Spend it when the two rings meet",
        songs = { "orbit", "latin", "turca" },
        task = {
            text = "Strike on the beat 3 times",
            goal = 3,
            count = function(a)
                return a.perfects or 0
            end,
        },
    },
    {
        name = "Old Theatre",
        idea = "Fool the machine",
        text = "It bets on the way you flee. Go where it does not expect you",
        songs = { "pompeii", "cipher", "nova", "rap" },
        task = {
            text = "Fool the machine 4 times",
            goal = 4,
            count = function(a)
                local mind = a.coach and a.coach.mind
                return mind and mind.total - mind.right or 0
            end,
        },
    },
    {
        name = "Neon City",
        idea = "Save it for the drop",
        text = "A full ring you kept hits twice as hard when the song opens up",
        songs = { "demo", "cloud", "complex" },
        task = {
            text = "Meet 2 drops with a full ring",
            goal = 2,
            count = function(a)
                return a.full or 0
            end,
        },
    },
}

local places
--- Where a song is played: the city, its place there and whether it is the boss.
function T.place(id)
    if not places then
        places = {}
        for c, city in ipairs(T.cities) do
            for i, song in ipairs(city.songs) do
                places[song] = { city = c, index = i, boss = i == #city.songs }
            end
        end
    end
    return places[id]
end

--- Every song of the tour in its order.
function T.order()
    local list = {}
    for _, city in ipairs(T.cities) do
        for _, id in ipairs(city.songs) do
            list[#list + 1] = id
        end
    end
    return list
end

function T.passed(ranks, city)
    return ranks["tour18:" .. city] == true
end

--- The next stop: the first song nobody finished yet, or a boss whose task is still open.
-- `audio` gives the digest a song is remembered by.
function T.next(ranks, audio)
    for c, city in ipairs(T.cities) do
        for i, id in ipairs(city.songs) do
            local done = Score.total(ranks, audio(id)).done
            if not done or i == #city.songs and not T.passed(ranks, c) then
                return id
            end
        end
    end
end

--- How far a run is with the task of its city. Only the boss asks for it.
function T.task(id, a)
    local place = T.place(id)
    if not place or not place.boss then
        return
    end
    local task = T.cities[place.city].task
    return math.min(task.goal, math.floor(task.count(a))), task.goal, task.text, place.city
end

--- After a run. Returns the task, and whether the city was passed just now.
function T.finish(ranks, id, a, won)
    local n, goal, text, city = T.task(id, a)
    if not n then
        return
    end
    local before = T.passed(ranks, city)
    if won and n >= goal then
        ranks["tour18:" .. city] = true
    end
    return {
        n = n,
        goal = goal,
        text = text,
        city = city,
        passed = T.passed(ranks, city),
        fresh = not before and T.passed(ranks, city),
    }
end

return T
