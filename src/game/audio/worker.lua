require("love.sound")
require("love.data")
require("love.filesystem")
local path,out,genre,demo=...
local ok,result=pcall(function()
    return require("audio.tracks").decode(path,function(fraction) out:push(fraction) end,genre,demo)
end)
if ok then out:push(result) else out:push(tostring(result)) end
