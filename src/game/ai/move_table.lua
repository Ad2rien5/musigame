local ai = {
    ["seek"] = require("ai.seek").seek,
    ["flee"] = require("ai.flee").flee,
    ["arrive"] = require("ai.arrive").arrive,
    ["straight"] = require("ai.straight").straight,
}

return ai