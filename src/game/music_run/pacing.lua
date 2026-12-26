-- Some macOS displays throttle presentation to 30 Hz. Only switch the game
-- window after sustained slow presentation, and restore its previous setting
-- on leaving play. The audio source remains the simulation clock.
local P = {}
function P.frame(active)
    if not love.window.getVSync or love.system.getOS() ~= "OS X" then
        return
    end
    if not active then
        if P.original then
            love.window.setVSync(P.original)
        end
        P.original, P.last, P.slow, P.next = nil, nil, 0, nil
        return
    end
    local now = love.timer.getTime()
    if P.original then
        if now < P.next then
            love.timer.sleep(P.next - now)
        end
        P.next = math.max(P.next + 1 / 60, love.timer.getTime())
    elseif P.last then
        local dt = now - P.last
        P.slow = dt > 0.024 and dt < 0.05 and (P.slow or 0) + 1 or 0
        if P.slow >= 20 and love.window.getVSync() ~= 0 then
            P.original = love.window.getVSync()
            love.window.setVSync(0)
            P.next = now + 1 / 60
        end
    end
    P.last = now
end
return P
