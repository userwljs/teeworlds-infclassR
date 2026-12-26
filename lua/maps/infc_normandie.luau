local base = require("../runtime/base")
local callbacks = require("../runtime/callbacks")

local normandie_cp1: CControlPoint? = nil

local function normandie_spawn_cp()
    normandie_cp1 = Game.Controller:AddControlPoint(vec2(75.5 * 32, 52 * 32))
    Game.Controller:AddControlPoint(vec2(292 * 32, 35 * 32))
end

callbacks.on_event("on_tick", function()
    local tick = Game.Server.Tick
    if (tick + 1) == Game.Controller.InfectionStartTick and Game.Controller.RoundType == "survival" then
        normandie_spawn_cp()
    end
end)

callbacks.on_event("on_control_point_effect", function(control_point: CControlPoint)
    if control_point:IsInfected() then
        return
    end

    local give_bonus: (CIcCharacter) -> ()
    if control_point == normandie_cp1 then
        give_bonus = function(character: CIcCharacter)
            character:GiveHealth(2, -1)
        end
    else
        give_bonus = function(character: CIcCharacter)
            character:GiveArmor(2, -1)
        end
    end
    base.for_each_human_character(give_bonus)
end)

print("Normandie runtime loaded")

return true
