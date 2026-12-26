local base = require("./base")
local callbacks = require("./callbacks")
local Host = require("../../library/Host")

local mini_map = {
    layout = false,
    right_border = 0,
    max_players = 8,
    timelimit = 90,
    infection_delay = 5,
}

local function is_position_within_borders(position: Vec2): boolean
    return position.x <= mini_map.right_border
end

local function mini_layout_set_spawns()
    local human_spawns = Game.Controller:GetHumanSpawns()
    for i = 1, human_spawns:Size() do
        Game.Controller:SetHumanSpawnEnabled(i, is_position_within_borders(human_spawns:At(i)))
    end
end

local function mini_layout_spawn_doors()
    local door = base.add_piercing_door_at(mini_map.right_border)
    door:SetOpen(false)
end

local function mini_layout_validate()
    local players_number = Game.Controller:GetPlayersNumber()
    local total = players_number.Humans + players_number.Infected
    if total <= mini_map.max_players then
        return
    end

    Game.Context:SendChatTarget(-1, `Too many players for this map layout ({total} / {mini_map.max_players}).`)
    Game.Context:SendChatTarget(-1, "The doors have been removed from the map.")
    base.remove_all_doors()
    mini_map.layout = false
end

local function is_flag_position_suitable(position: Vec2): boolean
    return is_position_within_borders(position)
end

local function get_hero_flag_position(_player: CIcPlayer?): Vec2?
    local flag_positions = Game.Controller:GetHeroFlagPositions()

    local suitable_positions = {}
    for i = 1, flag_positions:Size() do
        local position = flag_positions:At(i)
        if is_flag_position_suitable(position) then
            table.insert(suitable_positions, position)
        end
    end

    if #suitable_positions == 0 then
        return nil
    end

    return suitable_positions[math.random(1, #suitable_positions)]
end

Host.export("Get_hero_flag_position", get_hero_flag_position)

callbacks.on_event("on_tick", function()
    if mini_map.layout and Game.Server.Tick % 50 == 0 then
        mini_layout_validate()
    end
end)

callbacks.on_event("on_world_reset", function()
    if mini_map.layout then
        mini_layout_spawn_doors()
    end
end)

callbacks.on_event("on_round_started", function(_round_type_str: string)
    mini_map.layout = false

    local players_number = Game.Controller:GetPlayersNumber()
    if players_number.Humans + players_number.Infected < mini_map.max_players then
        Game.Controller.TimeLimitSeconds = mini_map.timelimit
        Game.Controller.InfectionDelaySeconds = mini_map.infection_delay
        mini_layout_set_spawns()
        mini_map.layout = true
    end
end)

print("mini_map runtime loaded")

return mini_map
