local base = require("./base")
local callbacks = require("./callbacks")
local Host = require("../../library/Host")

local zowling = {
    base_x = 16 * 32,
    mines_max_x = 54 * 32,
    laser_top_left = vec2(61 * 32, 10 * 32),
    first_mines_delay = 3,
    min_interval = 30,
    max_interval = 0,
    interval = 0,
    velocity = 0,
    min_velocity = 0,
    max_velocity = 0,
    next_spawn_tick = 0,
    next = false,
    class = "smoker",
    autostart = false,
    give_scores_fn = nil,
    on_world_reset_override = nil,
    old_config = {},
}

function zowling.for_each_infected_character(callback: (character: CIcCharacter) -> ())
    local function acceptable(ch: CIcCharacter?): boolean
        if ch == nil then
            return false
        end
        if not ch:IsInfected() or not ch:IsAlive() then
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

function zowling.preset_normal()
    zowling.max_interval = 75
    zowling.min_velocity = 6
    zowling.max_velocity = 10
end

function zowling.preset_fast()
    zowling.max_interval = 50
    zowling.min_velocity = 8
    zowling.max_velocity = 12
end

function zowling.start()
    zowling.next = true
    Game.Controller:StartRound()
end

function zowling.spawn_ball(): CScientistMine
    local ball = Game.Controller:AddSciMine()
    ball.Lifespan = (zowling.mines_max_x - zowling.base_x) / zowling.velocity / 50.0
    ball.Velocity = vec2(zowling.velocity, 0)
    return ball
end

function zowling.spawn_high(): CScientistMine
    local ball = zowling.spawn_ball()
    ball.Position = vec2(zowling.base_x, 10 * 32)
    return ball
end

function zowling.spawn_mid(): CScientistMine
    local ball = zowling.spawn_ball()
    ball.Position = vec2(zowling.base_x, 13 * 32)
    return ball
end

function zowling.spawn_low(): CScientistMine
    local ball = zowling.spawn_ball()
    ball.Position = vec2(zowling.base_x, 17 * 32)
    return ball
end

function zowling.spawn_one()
    local index = math.random(1, 3)
    if index == 1 then
        zowling.spawn_low()
    elseif index == 2 then
        zowling.spawn_mid()
    else
        zowling.spawn_high()
    end
end

function zowling.spawn_two()
    local index = math.random(1, 3)
    if index == 1 then
        zowling.spawn_mid()
        zowling.spawn_high()
    elseif index == 2 then
        zowling.spawn_mid()
        zowling.spawn_low()
    else
        zowling.spawn_high()
        zowling.spawn_low()
    end
end

function zowling.give_scores()
    local tick = Game.Controller.InfectionTick
    local bonus = if tick > 2000 then 5 else 3
    local function give_bonus(character: CIcCharacter)
        if not character:IsAlive() or character:IsFrozen() then
            return
        end
        local player = Game.Controller:GetPlayer(character.CID)
        if player ~= nil then
            player.Score += bonus
        end
    end
    zowling.for_each_infected_character(give_bonus)
end

function zowling.on_tick()
    local tick = Game.Controller.InfectionTick
    Game.Controller.VotesEnabled = tick < (50 * 20)
    if tick < 50 then
        return
    end
    Game.Controller.RoundMinimumInfected = 0
    if tick % 750 == 0 then
        if zowling.interval > 30 then
            zowling.interval -= 3
        else
            zowling.interval -= 1
        end

        if zowling.interval < zowling.min_interval then
            zowling.interval = zowling.min_interval
        end
    end
    if tick % 1000 == 0 then
        if zowling.velocity < zowling.max_velocity then
            zowling.velocity += 0.25
        end
    end
    if tick < 2000 and tick % 400 == 0 then
        zowling.spawn_low()
    end
    if tick >= zowling.next_spawn_tick then
        zowling.next_spawn_tick += zowling.interval
        if tick > 2000 then
            zowling.spawn_two()
        else
            zowling.spawn_one()
        end
        zowling.give_scores_fn()
    end
    if tick == 3000 then
        local laser = Game.Controller:AddLaserWall()
        laser.Position = zowling.laser_top_left
        laser.SecondPosition = vec2(zowling.laser_top_left.x - 8 * 32, zowling.laser_top_left.y)
        laser.Velocity = vec2(0, 0.3)
        laser.Lifespan = 18
    end
    if tick == 4000 then
        local laser = Game.Controller:AddLaserWall()
        laser.Position = zowling.laser_top_left
        laser.SecondPosition = vec2(zowling.laser_top_left.x, zowling.laser_top_left.y + 7 * 32)
        laser.Velocity = vec2(-0.3, 0)
        laser.Lifespan = 45
    end

    if Game.Controller.RoundTick >= Game.Controller.TimeLimitSeconds * 50 then
        Game.Controller:FinishRound()
    end
end

function zowling.on_round_started()
    Game.Controller.WinCheckEnabled = false
    if not zowling.autostart then
        if not zowling.next then
            print("no zowling yet")
            Game.Controller.RoundMinimumPlayers = 60
            return
        end
        zowling.next = false
    end
    print("Zowling_on_round_started")
    zowling.next_spawn_tick = zowling.first_mines_delay * 50
    zowling.velocity = zowling.min_velocity
    zowling.interval = zowling.max_interval
    local players_number = Game.Controller:GetPlayersNumber()
    local total = players_number.Humans + players_number.Infected

    Game.Controller.RoundMinimumPlayers = 1
    Game.Controller.RoundMinimumInfected = total
    Game.Controller.InfectionDelaySeconds = 0

    local function reset_score(player: CIcPlayer)
        player.Score = 0
    end
    base.for_each_player(reset_score)
end

function zowling.on_world_reset()
    if zowling.on_world_reset_override ~= nil then
        zowling.on_world_reset_override()
        return
    end

    local wall = Game.Controller:AddLaserWall()
    wall.Position = vec2(17.5 * 32, 10 * 32)
    wall.SecondPosition = vec2(17.5 * 32, 16 * 32)
end

function zowling.on_character_spawned(player_id: number, _spawn_type: string)
    local player = Game.Controller:GetPlayer(player_id)
    if player ~= nil then
        player.Class = zowling.class
    end
end

function zowling.on_character_death(victim_int: number, _killer_int: number, _weapon_str: string)
    local tick = Game.Controller.InfectionTick
    if tick < 50 then
        return
    end
    local player = Game.Controller:GetPlayer(victim_int)
    if player == nil then
        return
    end
    player.Score -= 20
end

function zowling.setup_votes()
    Game.Context:InsertVote(0, "Start zowling (normal)", [[lua start_zowling("normal")]])
    Game.Context:InsertVote(1, "Start zowling (fast and furious)", [[lua start_zowling("fast")]])
end

function zowling.init()
    zowling.old_config.inf_class_chooser = Config.inf_class_chooser
    zowling.old_config.inf_undead_freeze_duration = Config.inf_undead_freeze_duration
    zowling.old_config.inf_turret_dmg_health_laser = Config.inf_turret_dmg_health_laser
    zowling.old_config.inf_inactive_humans_kick_time = Config.inf_inactive_humans_kick_time
    zowling.old_config.inf_inactive_infected_kick_time = Config.inf_inactive_infected_kick_time

    Config.inf_class_chooser = 0
    Config.inf_undead_freeze_duration = 4
    Config.inf_turret_dmg_health_laser = 16

    Config.inf_inactive_humans_kick_time = 180
    Config.inf_inactive_infected_kick_time = 180

    zowling.setup_votes()
end

function zowling.on_shutdown()
    for key, value in zowling.old_config do
        Config[key] = value
    end

    Game.Context:RemoveVote([[lua start_zowling("normal")]])
    Game.Context:RemoveVote([[lua start_zowling("fast")]])
end

function zowling.choose_infected_class(_player: CIcPlayer): string
    return zowling.class
end

local function start_zowling(speed_str: string)
    if speed_str == "fast" then
        zowling.preset_fast()
    elseif speed_str == "normal" then
        zowling.preset_normal()
    end
    zowling.start()
end

Host.export("start_zowling", start_zowling)
Host.export("choose_infected_class", zowling.choose_infected_class)

base.active_submod = base.Submod.Zowling

zowling.give_scores_fn = zowling.give_scores

callbacks.on_event("on_tick", zowling.on_tick)
callbacks.on_event("on_round_started", zowling.on_round_started)
callbacks.on_event("on_world_reset", zowling.on_world_reset)
callbacks.on_event("on_character_death", zowling.on_character_death)
callbacks.on_event("on_character_spawned", zowling.on_character_spawned)
callbacks.on_event("on_shutdown", zowling.on_shutdown)

Game.Controller.RoundMinimumPlayers = 60
Game.Controller.AmmoHudEnabled = false
Config.sv_timelimit = 2

zowling.init()

print("Zowling Game runtime loaded")

return zowling
