local json = require("vendor.json")
local Score = require("music_run.score")
local Tour = require("music_run.tour")
local C = {}
local bundled, localCards
local function read(name)
    local ok, rows = pcall(json.decode, love.filesystem.read(name) or "{}")
    return ok and type(rows) == "table" and rows or {}
end
--- What the menu shows of a song: its machine, how hard it is and how long.
function C.describe(plan)
    local mark, colors = plan.signature, require("music_run.palette").of(plan)
    local function short(list)
        local new = {}
        for i, x in ipairs(list) do
            new[i] = math.floor(100 * x + 0.5) / 100
        end
        return new
    end
    return {
        difficulty = plan.profile.difficulty,
        boss = plan.profile.boss,
        length = plan.finish - plan.start,
        face = {
            family = mark.family,
            second = mark.second,
            arms = mark.arms,
            contour = short(mark.contour),
            line = short(colors.line),
            beam = short(colors.beam),
        },
    }
end
function C.card(s, entry)
    if not bundled then
        bundled = read("assets/campaign17.json")
    end
    if not localCards then
        localCards = read("levels17.json")
    end
    local ranks = s.ranks or {}
    local digest = entry.audioId or entry.path and ranks["file17:" .. entry.path]
    local card = entry.card
        or bundled[entry.id]
        or digest and (ranks["card17:" .. digest] or localCards[digest])
    return card, Score.earned(ranks, s.mode, digest or card and card.id or "")
end
local tried = {}
--- Meet the machine of an analysed song in the background, once per start of the game.
function C.cast(entry)
    local id = entry.audioId
    if entry.card and entry.card.face or not id or tried[id] or entry.status ~= "FOUR STEMS" then
        return
    end
    tried[id] = true
    local new = { entry = entry, channel = love.thread.newChannel() }
    new.thread = love.thread.newThread("music_run/caster.lua")
    new.thread:start(id, new.channel)
    return new
end
function C.keep(s, entry, bytes)
    local ok, card = pcall(json.decode, bytes)
    if ok and type(card) == "table" then
        entry.card = card
        s.ranks["card17:" .. entry.audioId] = card
    end
end
function C.order(s, entries)
    for _, e in ipairs(entries) do
        e.card, e.clear = C.card(s, e)
    end
    if s.popular then
        return
    end
    local place = {}
    for i, id in ipairs(Tour.order()) do
        place[id] = i
    end
    table.sort(entries, function(a, b)
        return place[a.id] < place[b.id]
    end)
    for i, e in ipairs(entries) do
        local at = Tour.place(e.id)
        e.number, e.chapter, e.bossStage = i, at.city, at.boss
    end
end
return C
