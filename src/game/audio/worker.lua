require("love.sound")
require("love.data")
require("love.filesystem")
local path,out,genre=...
local ok,result=pcall(function()
    return require("audio.tracks").decode(path,function(fraction) out:push(fraction) end,genre)
end)
if ok then out:push(result) else out:push(tostring(result)) end
