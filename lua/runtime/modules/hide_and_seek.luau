local base = require("./base")
local Host = require("../../library/Host")

local hide_and_seek = {}

base.active_submod = base.Submod.HideAndSeek

function hide_and_seek.choose_human_class(_player: CIcPlayer): string
    return "medic"
end

function hide_and_seek.choose_infected_class(_player: CIcPlayer): string
    return "ghost"
end

Host.export("choose_human_class", hide_and_seek.choose_human_class)
Host.export("choose_infected_class", hide_and_seek.choose_infected_class)

Config.sv_timelimit_in_seconds = 100
Config.sv_rounds_per_map = 8
Config.hs_medics_limit = 2
Config.inf_default_round_type = "hide-and-seek"

Game.Controller:QueueRound("hide-and-seek")
Game.Controller:DoWarmup(3)

print("Hide and Seek runtime loaded")

return hide_and_seek
