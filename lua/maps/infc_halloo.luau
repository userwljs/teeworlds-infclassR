local survivalGame = require("../survival_game")

local infected_spawns = Game.Controller:GetInfectedSpawns()
local left_spawn = {}
local right_spawn = {}

for i = 1, infected_spawns:Size() do
    local position = infected_spawns:At(i)
    if position.x > 50 * 32 then
        table.insert(right_spawn, i)
    else
        table.insert(left_spawn, i)
    end
end

survivalGame.spawn_zones = { right_spawn, left_spawn }
