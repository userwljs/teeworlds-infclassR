local callbacks = require("./callbacks")

local base = {
    Submod = {
        Classic = "classic",
        HideAndSeek = "hide-and-seek",
        SurvivalGame = "survival",
        Zowling = "zowling",
    },
    active_submod = "classic",
    runtime_context = { doors = {} },
}

local function reset_context()
    base.runtime_context = { doors = {} }
end

local function init()
    math.randomseed(os.time())
    reset_context()
    callbacks.on_event("on_world_reset", reset_context)
end

function base.do_nothing() end

function base.round_to_tile_center(value: number): number
    return math.floor(value / 32) * 32 + 16
end

function base.find_ceiling_tile_center(pos: Vec2): Vec2
    local collision = Game.Context.Collision
    local rounded = vec2(base.round_to_tile_center(pos.x), base.round_to_tile_center(pos.y))
    while not collision:CheckPoint(rounded) do
        rounded.y -= 32
        if rounded.y <= 0 then
            return vec2(rounded.x, 0)
        end
    end
    return rounded
end

function base.find_ground_tile_center(pos: Vec2): Vec2
    local collision = Game.Context.Collision
    local map_height = collision.Height * 32
    local rounded = vec2(base.round_to_tile_center(pos.x), base.round_to_tile_center(pos.y))
    while not collision:CheckPoint(rounded) do
        rounded.y += 32
        if rounded.y > map_height then
            return vec2(rounded.x, map_height + 1)
        end
    end
    return rounded
end

function base.add_door_at(pos: Vec2): CDoor
    local door = Game.Controller:AddDoor(base.find_ceiling_tile_center(pos), base.find_ground_tile_center(pos))
    table.insert(base.runtime_context.doors, door)
    return door
end

function base.add_door(player_id: number): CDoor?
    local character = Game.Controller:GetCharacter(player_id)
    if character == nil then
        print("No character with CID ", player_id)
        return nil
    end
    local door = base.add_door_at(character.Position)
    door:SetOpen(true)
    return door
end

function base.add_piercing_door_at(pos_x: number): CDoor
    local center_x = base.round_to_tile_center(pos_x)
    local map_height = Game.Context.Collision.Height * 32
    local door = Game.Controller:AddDoor(vec2(center_x, map_height + 1), vec2(center_x, 0))
    table.insert(base.runtime_context.doors, door)
    return door
end

function base.add_piercing_door(player_id: number): CDoor?
    local character = Game.Controller:GetCharacter(player_id)
    if character == nil then
        print("No character with CID ", player_id)
        return nil
    end
    local door = base.add_piercing_door_at(character.Position.x)
    door:SetOpen(true)
    return door
end

function base.open_all_doors()
    for _, door in base.runtime_context.doors do
        door:SetOpen(true)
    end
end

function base.close_all_doors()
    for _, door in base.runtime_context.doors do
        door:SetOpen(false)
    end
end

function base.remove_this_door(player_id: number)
    Game.Context:SendChatTarget(player_id, "Not implemented yet")
end

function base.remove_all_doors()
    for _, door in base.runtime_context.doors do
        door:Destroy()
    end
    base.runtime_context.doors = {}
end

function base.for_each_player(callback: (player: CIcPlayer) -> ())
    for i = 0, 63 do
        local player = Game.Controller:GetPlayer(i)
        if player ~= nil then
            callback(player)
        end
    end
end

function base.for_each_human_character(callback: (character: CIcCharacter) -> ())
    local function acceptable(ch: CIcCharacter?): boolean
        if ch == nil then
            return false
        end
        if ch:IsInfected() or not ch:IsAlive() then
            return false
        end
        return true
    end

    for i = 0, 63 do
        local character = Game.Controller:GetCharacter(i)
        if character ~= nil and acceptable(character) then
            callback(character)
        end
    end
end

function base.is_in_range(value: number, from: number, to: number): boolean
    return value >= from and value <= to
end

function base.get_character_hp_rate(player_id: number): number
    local character = Game.Controller:GetCharacter(player_id)
    if character == nil then
        return 0
    end
    local max_hp = 10 + character.MaxArmor
    return character:GetHealthArmorSum() / max_hp
end

init()

print("Runtime v1.0 loaded")

return base
