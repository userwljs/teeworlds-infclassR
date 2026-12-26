local survivalGame = require("../survival_game")

local infected_spawns = Game.Controller:GetInfectedSpawns()
local left_mid_spawn = {}
local top_right_spawn = {}

for i = 1, infected_spawns:Size() do
    local position = infected_spawns:At(i)
    if position.y > 60 * 32 then
        continue
    end
    if position.x < 9.5 * 32 then
        table.insert(left_mid_spawn, i)
    elseif position.x < 18.5 * 32 then
        table.insert(top_right_spawn, i)
    end
end

survivalGame.spawn_zones = { top_right_spawn, left_mid_spawn }
