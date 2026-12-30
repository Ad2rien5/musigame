local json = require("vendor.json")
local Score = require("music_run.score")
local C = {}
local bundled, localCards
local function read(name)
    local ok, rows = pcall(json.decode, love.filesystem.read(name) or "{}")
    return ok and type(rows) == "table" and rows or {}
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
function C.order(s, entries)
    for _, e in ipairs(entries) do
        e.card, e.clear = C.card(s, e)
    end
    if s.popular then
        return
    end
    table.sort(entries, function(a, b)
        local left, right = a.card or {}, b.card or {}
        if left.difficulty ~= right.difficulty then
            return (left.difficulty or 6) < (right.difficulty or 6)
        end
        if left.length ~= right.length then
            return (left.length or 0) < (right.length or 0)
        end
        return a.id < b.id
    end)
    for i, e in ipairs(entries) do
        e.number = i
        e.chapter = math.ceil(i / 4)
        e.bossStage = i % 4 == 0 or i == #entries
        if e.card then
            e.clear = Score.earned(s.ranks or {}, s.mode, e.card.id)
        end
    end
end
return C
