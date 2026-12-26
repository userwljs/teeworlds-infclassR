local base = require("../runtime/base")
local callbacks = require("../runtime/callbacks")

local function hq_spawn_cp()
    Game.Controller:AddControlPoint(vec2(220 * 32, 48 * 32))
end

callbacks.on_event("on_tick", function()
    local tick = Game.Server.Tick
    if (tick + 1) == Game.Controller.InfectionStartTick and Game.Controller.RoundType == "survival" then
        hq_spawn_cp()
    end
end)

callbacks.on_event("on_control_point_effect", function(control_point: CControlPoint)
    if control_point:IsInfected() then
        return
    end
    local function give_bonus(character: CIcCharacter)
        character:GiveArmor(2, -1)
    end
    base.for_each_human_character(give_bonus)
end)

print("HQ runtime loaded")
