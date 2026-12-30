local S = {}
local floor = math.floor
function S.distance(h, b, x, y)
    return (x - b.x - b.dx * h.distance) ^ 2 + (y - b.y - b.dy * h.distance) ^ 2
end
--- Bent shots are stored in parts. Only the part flying right now is real.
function S.live(h, b)
    return not b.out or h.clock < b.out and h.clock >= (b.from or 0)
end
function S.danger(h, x, y, pad)
    -- This runs for every shot of every forecast, so its arithmetic is inline.
    local shots, d, clock, r = h.shots, h.distance, h.clock, (h.core or 7) + pad
    local reach = r * r
    -- Build a cell index only for frames queried repeatedly by the planner.
    if #shots >= 12 and pad <= 40 then
        h.queries = (h.queries or 0) + 1
        if h.queries >= 3 then
            local grid = h.grid
            if not grid then
                grid = {}
                for k = 1, #shots do
                    local b = shots[k]
                    if not b.out or clock < b.out and clock >= (b.from or 0) then
                        local u, v = b.x + b.dx * d, b.y + b.dy * d
                        -- Nobody can meet a shot far outside the arena.
                        if u > -16 and u < 1296 and v > -8 and v < 728 then
                            local at = floor(u / 64) + 64 * floor(v / 64)
                            local cell = grid[at]
                            if cell then
                                local n = #cell
                                cell[n + 1], cell[n + 2] = u, v
                            else
                                grid[at] = { u, v }
                            end
                        end
                    end
                end
                h.grid = grid
            end
            local left, right = floor((x - r) / 64), floor((x + r) / 64)
            for row = floor((y - r) / 64), floor((y + r) / 64) do
                for column = left, right do
                    local cell = grid[column + row * 64]
                    if cell then
                        for k = 1, #cell, 2 do
                            local u, v = x - cell[k], y - cell[k + 1]
                            if u * u + v * v < reach then
                                return true
                            end
                        end
                    end
                end
            end
            return false
        end
    end
    for k = 1, #shots do
        local b = shots[k]
        local u, v = x - b.x - b.dx * d, y - b.y - b.dy * d
        if u * u + v * v < reach and (not b.out or clock < b.out and clock >= (b.from or 0)) then
            return true
        end
    end
    return false
end
--- One pass over a group: awards near misses and tells whether a shot touched
-- the ship. Every shot is looked at once per step, however many there are.
function S.graze(a, e, h)
    local s, grazed, own, list = a.score, e.grazed, e.shots, h.shots
    local px, py, d, clock = a.player.x, a.player.y, h.distance, h.clock
    local core, touched = ((h.core or 7) + (e.show and 11 or 4)) ^ 2, false
    -- The ring around the ship is as wide as it is drawn.
    local zone = e.show and require("music_run.balance").duel.reach or 32
    local wide = zone + 1
    zone = zone * zone
    for i = 1, #list do
        local state = grazed[i]
        -- A shot that touched the player or already paid is finished.
        if state ~= true then
            local b = list[i]
            local u = px - b.x - b.dx * d
            local v = u < wide and u > -wide and py - b.y - b.dy * d or 999
            local r = v < wide
                    and v > -wide
                    and (not b.out or clock < b.out and clock >= (b.from or 0))
                    and u * u + v * v
                or math.huge
            -- Wait for the shot to leave the near zone. Direct hits never award a graze.
            if r < core then
                grazed[i], touched = true, true
                a.touch = { x = b.x + b.dx * d, y = b.y + b.dy * d, time = a.time }
            elseif r <= zone then
                grazed[i] = "near"
            elseif state then
                local heir = own[i].heir
                if own[i].gone then
                    grazed[i] = true
                elseif heir and clock >= own[i].out then
                    -- The same shot after its bend. It is judged when it leaves.
                    grazed[i], grazed[heir.order] = true, grazed[heir.order] or "near"
                elseif a.time >= a.immune then
                    grazed[i] = true
                    s.grazes = s.grazes + 1
                    require("music_run.score").graze(a)
                    a.spark = a.time
                end
            end
        end
    end
    return touched
end
return S
