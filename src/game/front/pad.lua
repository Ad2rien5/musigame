-- A gamepad does what the keyboard does: every button stands for a key. The left stick
-- moves the ship, and walks through the menus.
local P = { dead = 0.25 }
local common = {
    dpup = "up",
    dpdown = "down",
    dpleft = "left",
    dpright = "right",
    a = "return",
    b = "escape",
    start = "escape",
}
local menu = { x = "m", y = "l", leftshoulder = "g", rightshoulder = "f", back = "o" }
local run = { a = "space", x = "space", back = "4" }
local over = { x = "p", y = "l", back = "r" }
local practice = { a = "space", x = "q", y = "e" }

--- The key a button stands for right now.
function P.key(s, button)
    local r = s.state == "run" and s.run
    local map = menu
    if r then
        map = r.mode == "play" and (r.practice and practice or run) or over
    end
    if s.state == "sync" and button == "a" then
        return "return"
    end
    return map[button] or common[button]
end

function P.pressed(s, _, button)
    s.pad = true
    local key = P.key(s, button)
    if key then
        love.keypressed(key)
    end
end

local function active()
    local pad = love.joystick and love.joystick.getJoysticks()[1]
    return pad and pad:isGamepad() and pad or nil
end

--- The direction of the stick, with its length, and whether the slow button is held.
function P.stick()
    local pad = active()
    if not pad then
        return 0, 0, false
    end
    local x, y = pad:getGamepadAxis("leftx"), pad:getGamepadAxis("lefty")
    local far = math.sqrt(x * x + y * y)
    if far < P.dead then
        x, y = 0, 0
    else
        -- Past the dead zone the speed grows from nothing to full.
        local k = math.min(1, (far - P.dead) / (0.95 - P.dead)) / far
        x, y = x * k, y * k
    end
    if pad:isGamepadDown("dpleft", "dpright", "dpup", "dpdown") then
        x = (pad:isGamepadDown("dpright") and 1 or 0) - (pad:isGamepadDown("dpleft") and 1 or 0)
        y = (pad:isGamepadDown("dpdown") and 1 or 0) - (pad:isGamepadDown("dpup") and 1 or 0)
    end
    return x, y, pad:isGamepadDown("leftshoulder", "rightshoulder")
end

--- In the menus the stick repeats like a held key, but slowly.
function P.update(s, dt)
    if s.state == "run" or s.state == "loading" then
        return
    end
    local pad = active()
    if not pad then
        return
    end
    local x, y = pad:getGamepadAxis("leftx"), pad:getGamepadAxis("lefty")
    local key = math.max(math.abs(x), math.abs(y)) > 0.6
            and (math.abs(x) > math.abs(y) and (x > 0 and "right" or "left") or (y > 0 and "down" or "up"))
        or nil
    P.wait = key == P.held and (P.wait or 0) - dt or 0
    P.held = key
    if key and P.wait <= 0 then
        P.wait = 0.28
        love.keypressed(key)
    end
end

return P
