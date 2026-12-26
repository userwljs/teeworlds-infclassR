local Host = require("../../library/Host")

type EventHandler = (...any) -> ()

local event_listeners: { [string]: { EventHandler } } = {
    on_tick = {},
    on_loaded = {},
    on_round_started = {},
    on_round_end = {},
    on_world_reset = {},
    on_character_spawned = {},
    on_character_death = {},
    on_chat_message = {},
    on_shutdown = {},
    on_control_point_effect = {},
    on_control_point_captured = {},
}

local callbacks = {}

local function dispatch(event: string, ...: any)
    local listeners = event_listeners[event]
    if listeners == nil then
        return
    end

    for _, handler in listeners do
        handler(...)
    end
end

function callbacks.on_event(event: string, handler: EventHandler)
    local listeners = event_listeners[event]
    if listeners == nil then
        error(`Unknown event '{event}'`)
    end

    table.insert(listeners, handler)
end

Host.export("on_tick", function()
    dispatch("on_tick")
end)
Host.export("on_round_started", function(round_type: string)
    dispatch("on_round_started", round_type)
end)
Host.export("on_round_end", function(reason: string)
    dispatch("on_round_end", reason)
end)
Host.export("on_world_reset", function()
    dispatch("on_world_reset")
end)
Host.export("on_character_spawned", function(player_id: number, spawn_type: string)
    dispatch("on_character_spawned", player_id, spawn_type)
end)
Host.export("on_character_death", function(victim_id: number, killer_id: number, weapon_str: string)
    dispatch("on_character_death", victim_id, killer_id, weapon_str)
end)
Host.export("on_chat_message", function(from: number, message_str: string)
    dispatch("on_chat_message", from, message_str)
end)
Host.export("on_loaded", function()
    dispatch("on_loaded")
end)
Host.export("on_shutdown", function()
    dispatch("on_shutdown")
end)
Host.export("on_control_point_effect", function(control_point: any)
    dispatch("on_control_point_effect", control_point)
end)
Host.export("on_control_point_captured", function(control_point: any)
    dispatch("on_control_point_captured", control_point)
end)

return callbacks
