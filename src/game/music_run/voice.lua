-- Hears how a song is sung: where a syllable sets in, which notes are held, and where
-- the singer breathes. It reads the voice layer of the analysis and needs no words, so
-- it works in every language. Quick estimates cannot hear a voice apart and stay empty.
local V = {}
local max, min = math.max, math.min
-- A syllable rises by `rise`, starts above `loud`, ends below `soft` or at a third of
-- its peak, and is at least `apart` seconds away from the last one. Notes from `held`
-- seconds on are long. A breath of `breath` seconds ends a line, and so does `line`.
V.rise, V.loud, V.soft, V.apart = 0.1, 0.18, 0.1, 0.13
V.held, V.breath, V.line = 0.62, 0.38, 4.2
-- An instrument never needs to breathe, but its lines do: at most `phrase` seconds, then
-- `rest` seconds without any. Notes closer than `space` are one stroke, the surest wins.
V.space, V.phrase, V.rest, V.play = 0.24, 3.2, 1.3, 0.2

local function listen(c)
    local x, high, fps = c.features.vocals, c.features.pitch or {}, c.fps
    local notes, note, last = {}, nil, -9
    local function close(i)
        if note then
            note.stop = (i - 1) / fps
            if note.stop - note.time >= 0.06 then
                notes[#notes + 1] = note
            end
            note = nil
        end
    end
    for i = 4, #x do
        local now = x[i]
        local low = min(x[i - 1], x[i - 2], x[i - 3])
        local t = (i - 1) / fps
        local sets = now > V.loud and now - low > V.rise and now > x[i - 1] and t - last >= V.apart
        if sets then
            close(i)
            note, last = { time = t, peak = now, sum = 0, n = 0 }, t
        elseif note then
            note.peak = max(note.peak, now)
            if now < V.soft or now < 0.33 * note.peak then
                close(i)
            end
        end
        if note then
            note.sum, note.n = note.sum + (high[i] or 0.5), note.n + 1
            note.pitch = note.sum / note.n
        end
    end
    close(#x + 1)
    return notes
end

--- Notes that belong together, between two breaths.
local function group(notes)
    local lines, line = {}, nil
    for _, n in ipairs(notes) do
        if not line or n.time - line.stop >= V.breath or n.stop - line.time > V.line then
            line = { time = n.time, notes = {} }
            lines[#lines + 1] = line
        end
        line.notes[#line.notes + 1], line.stop = n, n.stop
    end
    return lines
end

--- Everything that is sung, once per song.
function V.read(c)
    if not c.sung then
        local notes = (c.basic or not c.features or not c.features.vocals) and {} or listen(c)
        c.sung = { notes = notes, lines = group(notes) }
    end
    return c.sung
end

--- What the melody instruments play, in lines like those of a singer. Only for songs whose
-- notes were heard one by one, see analysis/notes.py.
function V.tune(c)
    if c.tuned then
        return c.tuned
    end
    local x, high, fps, notes = c.features.other, c.features.pitch or {}, c.fps, {}
    for k, t in ipairs(c.notes and c.notes.times or {}) do
        local i = 2 + math.floor(t * fps + 0.5)
        local last, sure = notes[#notes], c.notes.sure[k]
        if (x[i] or 0) >= V.play then
            local note = { time = t, pitch = high[i] or 0.5, sure = sure }
            if not last or t - last.time >= V.space then
                notes[#notes + 1] = note
            elseif
                sure > last.sure + 0.1 and (not notes[#notes - 1] or t - notes[#notes - 1].time >= V.space)
            then
                notes[#notes] = note
            end
        end
    end
    for k, n in ipairs(notes) do
        -- A note lasts until the next one or until it has faded.
        local stop, i =
            notes[k + 1] and notes[k + 1].time or c.duration or n.time + 1, 2 + math.floor(n.time * fps + 0.5)
        local loud = x[i]
        while x[i] and x[i] > max(V.soft, 0.45 * loud) and i / fps < min(stop, n.time + 2) do
            i = i + 1
        end
        n.stop = max(n.time + 0.08, min(stop, (i - 1) / fps))
    end
    local lines, line, free = {}, nil, -9
    for _, n in ipairs(notes) do
        if line and (n.time - line.stop >= V.breath or n.stop - line.time > V.phrase) then
            free = n.time - line.stop >= V.breath and line.stop or line.stop + V.rest
            line = nil
        end
        if line or n.time >= free then
            if not line then
                line = { time = n.time, notes = {} }
                lines[#lines + 1] = line
            end
            line.notes[#line.notes + 1], line.stop = n, n.stop
        end
    end
    c.tuned = { notes = notes, lines = lines }
    return c.tuned
end

--- How many notes per second the instruments play in a stretch, and how loud they are.
function V.playing(c, from, to)
    local n, loud = 0, 0
    for _, x in ipairs(V.tune(c).notes) do
        if x.time >= from and x.time < to then
            n, loud = n + 1, loud + (c.features.other[2 + math.floor(x.time * c.fps + 0.5)] or 0)
        end
    end
    return n / max(0.5, to - from), loud / max(1, n)
end

--- The part of a stretch that is sung, and the syllables per second while it is.
function V.share(c, from, to)
    local long, n = 0, 0
    for _, x in ipairs(V.read(c).notes) do
        local part = min(to, x.stop) - max(from, x.time)
        if part > 0 then
            long, n = long + part, n + 1
        end
    end
    return long / max(0.1, to - from), n / max(0.5, long)
end

return V
