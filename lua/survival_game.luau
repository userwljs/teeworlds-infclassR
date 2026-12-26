local base = require("./runtime/base")
local callbacks = require("./runtime/callbacks")
local Host = require("./library/Host")

local DebugLevel1 = 1

local SurvivalGame = {
    difficulty_level = 0,
    players = 0,
    current_wave = 0,
    hp_multiplier = 1,
    max_drop_level = 2,
    witch_id = nil,
    witch_spawned_waves = 0,
    witch_next_check_time = nil,
    default_tweaks = nil,
    tag_witch = "witch",
    old_config = {},
    spawn_zones = nil,
    witch_prev_spawn_time = nil,
    witch_hp_rate = nil,
}

local function dbg_msg(_level: number, text: string)
    local target = debug_messages_target
    if target ~= nil then
        Game.Context:SendChatTarget(target, `Lua: {text}`)
    end
end

local function add_tweak(bot_conf: SurvivalBotConfiguration, tweak: string)
    local tweaks = bot_conf:GetTweaks()
    tweaks:Add(tweak)
end

local function get_seen_enemy_seconds_ago(player_id: number): number
    local bot_player = Game.Controller:GetBot(player_id)
    if bot_player == nil then
        return 1000
    end
    local tick = bot_player.LastSeenTargetAtTick
    if tick == nil then
        return 1000
    end
    local current_tick = Game.Server.Tick
    return (current_tick - tick) / 50
end

base.active_submod = base.Submod.SurvivalGame

local function add_bot_with_tweaks(wave: number, player_class: string): SurvivalBotConfiguration
    local bot_conf = Game.Controller:SurvivalAddBot(wave, player_class)
    if SurvivalGame.default_tweaks ~= nil then
        local tweaks = bot_conf:GetTweaks()
        for _, default_tweak in SurvivalGame.default_tweaks do
            tweaks:Add(default_tweak)
        end
    end

    return bot_conf
end

local function add_normal_infected(wave: number, player_class: string): SurvivalBotConfiguration
    local bot_conf = add_bot_with_tweaks(wave, player_class)
    bot_conf.HP = 10 * SurvivalGame.hp_multiplier
    return bot_conf
end

local function add_boss_infected(wave: number, player_class: string): SurvivalBotConfiguration
    local bot_conf = Game.Controller:SurvivalAddBot(wave, player_class)
    bot_conf.Tag = "boss"
    bot_conf.Lives = 1
    return bot_conf
end

local function add_witch_infected(wave: number, player_class: string, witch_id: number): SurvivalBotConfiguration
    local bot_conf = add_bot_with_tweaks(wave, player_class)
    bot_conf.HP = 10 * SurvivalGame.hp_multiplier
    bot_conf.SpawnWitchId = witch_id
    bot_conf.Lives = 1
    return bot_conf
end

local function setup_wave1()
    print("Setup wave1 with difficulty", SurvivalGame.difficulty_level)
    local wave = 1
    local bot_conf = nil
    local next_spawn_second
    local next_spawn_lives = Config.inf_bot_lives

    for _ = 1, 4 do
        bot_conf = add_normal_infected(wave, "bat")
    end

    if SurvivalGame.difficulty_level >= 4 then
        for _ = 1, 2 do
            bot_conf = add_normal_infected(wave, "bat")
            bot_conf.SpawnSecond = 5
        end
        if SurvivalGame.difficulty_level >= 5 then
            for _ = 1, 2 do
                bot_conf = add_normal_infected(wave, "bat")
                bot_conf.SpawnSecond = 7
                -- Limit the number of the late boring bats by 4
                bot_conf.Lives = 4
            end
        end
    else
        -- 1-3 players
        for _ = 1, 2 do
            bot_conf = add_normal_infected(wave, "bat")
            bot_conf.SpawnSecond = 10
        end
    end

    if SurvivalGame.difficulty_level >= 5 then
        -- Spawn extra strong bats
        local bat_hp = 60 + 20 * (SurvivalGame.difficulty_level - 4)
        -- lvl5 - 80hp
        -- lvl6 - 100hp

        for _ = 1, 2 do
            bot_conf = add_normal_infected(wave, "bat")
            bot_conf.SpawnSecond = 10
            bot_conf.Lives = 1
            bot_conf.HP = bat_hp * SurvivalGame.hp_multiplier
        end

        -- Reduce the number of the late boring bats:
        next_spawn_lives = 2
    end

    if SurvivalGame.difficulty_level <= 2 then
        next_spawn_second = 20
    else
        next_spawn_second = 12
    end

    for _ = 1, 4 do
        bot_conf = add_normal_infected(wave, "bat")
        bot_conf.SpawnSecond = next_spawn_second
        bot_conf.Lives = next_spawn_lives
    end
end

local function setup_wave2()
    print("Setup wave2 with difficulty", SurvivalGame.difficulty_level)
    local wave = 2
    local bot_conf = nil

    bot_conf = add_normal_infected(wave, "smoker")
    bot_conf = add_normal_infected(wave, "voodoo")

    if SurvivalGame.difficulty_level > 1 then
        for i = 1, 2 do
            bot_conf = add_normal_infected(wave, "spider")
            bot_conf.SpawnSecond = 2 + i * 0.2
        end

        bot_conf = add_normal_infected(wave, "boomer")
        bot_conf.SpawnSecond = 5
    end

    for i = 1, 2 do
        bot_conf = add_normal_infected(wave, "hunter")
        bot_conf.SpawnSecond = 5 + i * 0.3
    end

    local lvl1_slugs = { 10, 20 }
    local lvl2_slugs = { 7, 15, 25 }
    local lvl3_slugs = { 7, 15, 20 }
    local lvl4_slugs = { 7, 10, 15, 20 }
    local lvl5_slugs = { 7, 10, 15, 20 }
    local lvl6_slugs = { 7, 10, 12, 15, 17, 20 }
    local slugs_spawns = { lvl1_slugs, lvl2_slugs, lvl3_slugs, lvl4_slugs, lvl5_slugs, lvl6_slugs }

    for _, slug_spawn_time in slugs_spawns[SurvivalGame.difficulty_level] do
        bot_conf = add_normal_infected(wave, "slug")
        bot_conf.SpawnSecond = slug_spawn_time
    end

    bot_conf = add_boss_infected(wave, "spider")
    bot_conf.SpawnSecond = 25 - SurvivalGame.difficulty_level

    local boss_hp = { 60, 80, 120, 180, 240, 240 }

    bot_conf.HP = boss_hp[SurvivalGame.difficulty_level] * SurvivalGame.hp_multiplier
    bot_conf.DropLevel = 1
    add_tweak(bot_conf, "threat-aware")
    add_tweak(bot_conf, "strong-hook")
    add_tweak(bot_conf, "can-flee")
end

local function setup_wave3()
    print("Setup wave3 with difficulty", SurvivalGame.difficulty_level)
    local wave = 3
    local bot_conf = nil

    bot_conf = add_normal_infected(wave, "smoker")
    bot_conf = add_normal_infected(wave, "hunter")
    bot_conf = add_normal_infected(wave, "bat")
    bot_conf = add_normal_infected(wave, "slug")

    bot_conf = add_normal_infected(wave, "boomer")
    bot_conf.SpawnSecond = 5

    bot_conf = add_normal_infected(wave, "voodoo")
    bot_conf.SpawnSecond = 5

    local ghost_lives = 2
    if SurvivalGame.difficulty_level > 1 then
        ghost_lives = 3
    end

    for i = 1, 2 do
        bot_conf = add_normal_infected(wave, "ghost")
        bot_conf.SpawnSecond = 12 + i * 0.3
        bot_conf.RespawnInterval = 2.5
        bot_conf.Lives = ghost_lives
        bot_conf.HP = 2
    end

    for i = 1, 2 do
        bot_conf = add_normal_infected(wave, "ghost")
        bot_conf.SpawnSecond = 15 + i * 0.3
        bot_conf.RespawnInterval = 2.5
        bot_conf.Lives = ghost_lives
        bot_conf.HP = 2
    end

    local boss_hp = { 80, 120, 180, 220, 240, 240 }
    local spawns = 1
    if SurvivalGame.difficulty_level >= 6 then
        spawns = 2
    end

    for _ = 1, spawns do
        bot_conf = add_boss_infected(wave, "ghost")
        bot_conf.SpawnSecond = 20
        bot_conf.HP = boss_hp[SurvivalGame.difficulty_level] * SurvivalGame.hp_multiplier
        bot_conf.DropLevel = 1
        add_tweak(bot_conf, "threat-aware")
    end

    for i = 1, 3 do
        bot_conf = add_normal_infected(wave, "ghost")
        bot_conf.SpawnSecond = 22 + i * 0.3
        bot_conf.RespawnInterval = 0.5
        bot_conf.Lives = ghost_lives
        bot_conf.HP = 2
    end
end

local function setup_wave4()
    local wave = 4
    local bot_conf = nil

    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "smoker")
        bot_conf = add_normal_infected(wave, "hunter")
    end

    for _ = 1, 2 do
        bot_conf = Game.Controller:SurvivalAddBot(wave, "spider")
    end
    bot_conf = add_normal_infected(wave, "slug")

    for _ = 1, 2 do
        bot_conf = Game.Controller:SurvivalAddBot(wave, "bat")
        bot_conf.SpawnSecond = 15
        add_tweak(bot_conf, "strong-hook")
    end

    bot_conf = add_boss_infected(wave, "witch")
    bot_conf.SpawnSecond = 20
    local boss_hp = { 80, 120, 180, 240, 300, 360 }
    bot_conf.HP = boss_hp[SurvivalGame.difficulty_level] * SurvivalGame.hp_multiplier
    bot_conf.DropLevel = 2
    bot_conf.Tag = SurvivalGame.tag_witch
    add_tweak(bot_conf, "threat-aware")

    if SurvivalGame.difficulty_level > 1 then
        local n = SurvivalGame.difficulty_level - 1
        for i = 1, n do
            bot_conf = Game.Controller:SurvivalAddBot(wave, "bat")
            bot_conf.SpawnSecond = 20 + i * 0.2
            bot_conf.RespawnInterval = 2
            add_tweak(bot_conf, "strong-hook")
        end
    end
end

local function setup_wave5()
    local wave = 5
    local bot_conf = nil

    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "smoker")
        bot_conf = add_normal_infected(wave, "hunter")
        bot_conf = add_normal_infected(wave, "spider")
    end

    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "slug")
    end
    bot_conf.RespawnInterval = 4

    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "boomer")
    end
    bot_conf.RespawnInterval = 4

    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "voodoo")
    end
    bot_conf.RespawnInterval = 4

    local ghouls_hp = { 40, 40, 60, 60, 80, 80 }

    local lvl1_ghouls = { 10 }
    local lvl2_ghouls = { 10, 20 }
    local lvl3_ghouls = { 10, 15 }
    local lvl4_ghouls = { 7, 15, 20 }
    local lvl5_ghouls = { 7, 10, 15, 20 }
    local lvl6_ghouls = { 7, 10, 15, 20 }
    local lvl7_ghouls = { 7, 10, 12, 15, 17, 20 }
    local ghoul_spawns = { lvl1_ghouls, lvl2_ghouls, lvl3_ghouls, lvl4_ghouls, lvl5_ghouls, lvl6_ghouls, lvl7_ghouls }

    for _, ghoul_spawn_time in ghoul_spawns[SurvivalGame.difficulty_level] do
        bot_conf = Game.Controller:SurvivalAddBot(wave, "ghoul")
        bot_conf.SpawnSecond = ghoul_spawn_time
        bot_conf.HP = ghouls_hp[SurvivalGame.difficulty_level] * SurvivalGame.hp_multiplier
        bot_conf.Lives = 1
    end
    -- Give a drop to the last ghoul
    bot_conf.DropLevel = 2

    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "ghost")
        bot_conf.SpawnSecond = 20
    end

    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "bat")
        bot_conf.SpawnSecond = 35
        bot_conf.HP = 4
    end

    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "bat")
        bot_conf.SpawnSecond = 40
        bot_conf.HP = 4
    end
end

local function setup_wave6()
    local wave = 6
    local bot_conf = nil

    local set_zone = base.do_nothing

    if SurvivalGame.spawn_zones ~= nil then
        local zones_count = #SurvivalGame.spawn_zones

        local zone = SurvivalGame.spawn_zones[math.random(1, zones_count)]
        local spawns_count = #zone

        set_zone = function(conf)
            local spawn_point_id = zone[math.random(1, spawns_count)]
            conf.SpawnPointId = spawn_point_id
        end
    end

    local spawn_second = 1
    local ghosts_count = 3 + SurvivalGame.difficulty_level
    for _ = 1, ghosts_count do
        bot_conf = add_normal_infected(wave, "ghost")
        bot_conf.Lives = 2
        bot_conf.SpawnSecond = spawn_second
        bot_conf.RespawnInterval = 1
        set_zone(bot_conf)
        spawn_second = spawn_second + 0.1
    end

    if SurvivalGame.difficulty_level >= 4 then
        for _ = 1, 2 do
            bot_conf = add_normal_infected(wave, "smoker")
            bot_conf.SpawnSecond = 5
            bot_conf.Lives = 2
        end
        for _ = 1, 2 do
            bot_conf = add_normal_infected(wave, "spider")
            bot_conf.SpawnSecond = 5
            bot_conf.Lives = 2
        end
        for _ = 1, 2 do
            bot_conf = add_normal_infected(wave, "hunter")
            bot_conf.SpawnSecond = 5
            bot_conf.Lives = 2
        end
    end

    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "slug")
        bot_conf.SpawnSecond = 10
        bot_conf.Lives = 2
    end
    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "boomer")
        bot_conf.SpawnSecond = 10
        bot_conf.Lives = 2
    end
    for _ = 1, 2 do
        bot_conf = add_normal_infected(wave, "voodoo")
        bot_conf.SpawnSecond = 10
        bot_conf.Lives = 2
    end

    local max_drop_level = SurvivalGame.max_drop_level

    local boss_hp = { 180, 240, 320, 520, 640, 720 }
    bot_conf = add_boss_infected(wave, "tank")
    bot_conf.SpawnSecond = 25
    bot_conf.HP = boss_hp[SurvivalGame.difficulty_level] * SurvivalGame.hp_multiplier
    bot_conf.DropLevel = max_drop_level

    local after_tank_sec = 50

    if SurvivalGame.spawn_zones ~= nil then
        local zones_count = #SurvivalGame.spawn_zones

        local zone = SurvivalGame.spawn_zones[math.random(1, zones_count)]
        local spawns_count = #zone

        set_zone = function(conf)
            local spawn_point_id = zone[math.random(1, spawns_count)]
            conf.SpawnPointId = spawn_point_id
        end
    end

    local pre_witch_sec = after_tank_sec

    local infected_n = 2

    for i = 1, infected_n do
        bot_conf = add_normal_infected(wave, "slug")
        bot_conf.SpawnSecond = pre_witch_sec + i * 0.2
        set_zone(bot_conf)
    end
    for i = 1, infected_n do
        bot_conf = add_normal_infected(wave, "spider")
        bot_conf.SpawnSecond = pre_witch_sec + 1 + i * 0.2
        set_zone(bot_conf)
    end
    for i = 1, infected_n do
        bot_conf = add_normal_infected(wave, "boomer")
        bot_conf.SpawnSecond = pre_witch_sec + 2 + i * 0.2
        set_zone(bot_conf)
    end
    for i = 1, infected_n do
        bot_conf = add_normal_infected(wave, "hunter")
        bot_conf.SpawnSecond = pre_witch_sec + 2 + i * 0.2
        set_zone(bot_conf)
    end
    for i = 1, infected_n do
        bot_conf = add_normal_infected(wave, "bat")
        bot_conf.SpawnSecond = pre_witch_sec + 2 + i * 0.1
        set_zone(bot_conf)
    end

    if SurvivalGame.difficulty_level >= 3 then
        local n = SurvivalGame.difficulty_level - 2
        for i = 1, n do
            bot_conf = add_normal_infected(wave, "smoker")
            bot_conf.SpawnSecond = pre_witch_sec + 5 + i * 0.4
            set_zone(bot_conf)
        end
        for i = 1, n do
            bot_conf = add_normal_infected(wave, "voodoo")
            bot_conf.SpawnSecond = pre_witch_sec + 5 + i * 0.5
            set_zone(bot_conf)
        end

        local witch_hp = { 0, 0, 80, 120, 180, 240 }
        bot_conf = Game.Controller:SurvivalAddBot(wave, "witch")
        bot_conf.SpawnSecond = after_tank_sec + 2
        bot_conf.Lives = 1
        bot_conf.HP = witch_hp[SurvivalGame.difficulty_level] * SurvivalGame.hp_multiplier
        bot_conf.Tag = SurvivalGame.tag_witch
        add_tweak(bot_conf, "threat-aware")
        add_tweak(bot_conf, "can-flee")
        set_zone(bot_conf)
    end
end

local function get_witch_horde_interval(): number
    if SurvivalGame.current_wave < 5 then
        local intervals = { 10, 8, 7, 7, 6, 6, 5 }
        return intervals[SurvivalGame.difficulty_level]
    end

    local intervals = { 6, 5, 4, 3, 2, 1, 1 }
    return intervals[SurvivalGame.difficulty_level]
end

local function spawn_initial_witch_wave(start_second: number, witch_id)
    dbg_msg(DebugLevel1, "spawn_initial_witch_wave")
    local wave = SurvivalGame.current_wave

    local spawned_count = 0

    local function add_infected(infected_class)
        local bot_conf = add_witch_infected(wave, infected_class, witch_id)
        bot_conf.SpawnSecond = start_second
        spawned_count = spawned_count + 1
        return bot_conf
    end

    local classes = {
        "smoker",
        "smoker",
        "bat",
        "bat",
        "hunter",
        "hunter",
        "voodoo",
        "voodoo",
        "hunter",
        "smoker",
        "bat",
        "voodoo",
        "spider",
        "spider",
        "smoker",
        "smoker",
        "voodoo",
        "voodoo",
        "boomer",
        "boomer",
        "slug",
        "slug",
        "bat",
        "bat",
    }
    local wanted_count = SurvivalGame.difficulty_level * 4
    for _, infected_class in classes do
        add_infected(infected_class)
        if spawned_count >= wanted_count then
            return
        end
    end
end

local function spawn_hit_witch_wave(start_second: number, witch_id)
    dbg_msg(DebugLevel1, "spawn_hit_witch_wave")
    local wave = SurvivalGame.current_wave

    local spawned_count = 0

    local function add_infected(infected_class)
        local bot_conf = add_witch_infected(wave, infected_class, witch_id)
        bot_conf.SpawnSecond = start_second
        spawned_count = spawned_count + 1
        return bot_conf
    end

    local classes = {
        "smoker",
        "smoker",
        "bat",
        "bat",
        "hunter",
        "hunter",
        "voodoo",
        "voodoo",
        "hunter",
        "smoker",
        "bat",
        "voodoo",
        "spider",
        "spider",
        "smoker",
        "smoker",
        "voodoo",
        "voodoo",
        "boomer",
        "boomer",
        "slug",
        "slug",
        "bat",
        "bat",
    }
    local wanted_count = SurvivalGame.difficulty_level * 2
    for _, infected_class in classes do
        add_infected(infected_class)
        if spawned_count >= wanted_count then
            return
        end
    end
end

local function spawn_severely_hit_witch_wave(start_second: number, witch_id)
    dbg_msg(DebugLevel1, "spawn_severely_hit_witch_wave")
    local wave = SurvivalGame.current_wave

    local spawned_count = 0

    local function add_infected(infected_class)
        local bot_conf = add_witch_infected(wave, infected_class, witch_id)
        bot_conf.SpawnSecond = start_second
        spawned_count = spawned_count + 1
        return bot_conf
    end

    local classes = {
        "smoker",
        "smoker",
        "bat",
        "bat",
        "hunter",
        "hunter",
        "voodoo",
        "voodoo",
        "hunter",
        "smoker",
        "bat",
        "voodoo",
        "spider",
        "spider",
        "smoker",
        "smoker",
        "voodoo",
        "voodoo",
        "boomer",
        "boomer",
        "slug",
        "slug",
        "bat",
        "bat",
    }
    local wanted_count = SurvivalGame.difficulty_level * 3
    for _, infected_class in classes do
        add_infected(infected_class)
        if spawned_count >= wanted_count then
            return
        end
    end
end

local function spawn_critical_hp_witch_wave(start_second: number, witch_id)
    dbg_msg(DebugLevel1, "spawn_critical_hp_witch_wave")
    local wave = SurvivalGame.current_wave

    local spawned_count = 0

    local function add_infected(infected_class)
        local bot_conf = add_witch_infected(wave, infected_class, witch_id)
        bot_conf.SpawnSecond = start_second
        spawned_count = spawned_count + 1
        return bot_conf
    end

    local classes = {
        "bat",
        "bat",
        "bat",
        "bat",
        "boomer",
        "boomer",
        "boomer",
        "boomer",
        "ghoul",
        "ghoul",
        "slug",
        "slug",
        "ghost",
        "ghost",
        "ghost",
        "ghost",
        "slug",
        "ghost",
        "ghost",
        "ghost",
        "ghost",
        "ghost",
        "ghost",
        "ghost",
    }
    local wanted_count = SurvivalGame.difficulty_level * 4
    for i, infected_class in classes do
        local bot_conf = add_infected(infected_class)
        if i > 4 then
            bot_conf.SpawnSecond = start_second + i * 0.1
        end
        if bot_conf.Class == "ghoul" then
            bot_conf.HP = SurvivalGame.difficulty_level * 10
            bot_conf.SpawnSecond = start_second + 3 + i * 0.1
        end
        if spawned_count >= wanted_count then
            return
        end
    end
end

-- Check the witch status and maybe spawn a wave
local function check_the_witch(witch_id: number)
    dbg_msg(DebugLevel1, "Checking the witch")
    local start_second = Game.Controller:GetSecondsAfterInfection() + 0.125
    if SurvivalGame.witch_prev_spawn_time == nil then
        spawn_initial_witch_wave(start_second, witch_id)
        SurvivalGame.witch_prev_spawn_time = start_second
        return
    end

    local witch_hp_rate = base.get_character_hp_rate(witch_id)
    if SurvivalGame.current_wave < 5 then
        if SurvivalGame.witch_hp_rate > 0.4 and witch_hp_rate <= 0.4 then
            spawn_severely_hit_witch_wave(start_second, witch_id)
            SurvivalGame.witch_prev_spawn_time = start_second
            SurvivalGame.witch_hp_rate = witch_hp_rate
            return
        end
    else
        if SurvivalGame.witch_hp_rate > 0.6 and witch_hp_rate <= 0.6 then
            spawn_severely_hit_witch_wave(start_second, witch_id)
            SurvivalGame.witch_prev_spawn_time = start_second
            SurvivalGame.witch_hp_rate = witch_hp_rate
            return
        end
        if SurvivalGame.witch_hp_rate > 0.25 and witch_hp_rate <= 0.25 then
            spawn_critical_hp_witch_wave(start_second, witch_id)
            SurvivalGame.witch_prev_spawn_time = start_second
            SurvivalGame.witch_hp_rate = witch_hp_rate
            return
        end
    end

    local interval = get_witch_horde_interval()
    if start_second > SurvivalGame.witch_prev_spawn_time + interval then
        local damaged = witch_hp_rate < SurvivalGame.witch_hp_rate
        local seen_enemy = get_seen_enemy_seconds_ago(witch_id) < 1.0
        if damaged or seen_enemy then
            spawn_hit_witch_wave(start_second, witch_id)
            SurvivalGame.witch_prev_spawn_time = start_second
            SurvivalGame.witch_hp_rate = witch_hp_rate
        end
    end
end

local function schedule_next_witch_check()
    SurvivalGame.witch_next_check_time = Game.Controller:GetSecondsAfterInfection() + 0.5
end

local function on_control_point_effect(control_point: CControlPoint)
    if control_point:IsInfected() then
        return
    end
    local function give_bonus(character: CIcCharacter)
        character:GiveArmor(2, -1)
    end
    base.for_each_human_character(give_bonus)
end

local function update_difficulty()
    SurvivalGame.default_tweaks = nil
    if SurvivalGame.difficulty_level <= 4 then
        SurvivalGame.default_tweaks = { "weak-hook" }
    end

    if SurvivalGame.difficulty_level <= 2 then
        Config.inf_bot_lives = 2
        Config.inf_survival_infected_spawning_delay = 5
        Config.inf_stunning_hammer_duration = 0.5
    elseif SurvivalGame.difficulty_level == 3 then
        Config.inf_bot_lives = 3
        Config.inf_survival_infected_spawning_delay = 4
        Config.inf_stunning_hammer_duration = 0.75
    elseif SurvivalGame.difficulty_level == 4 then
        Config.inf_bot_lives = 4
        Config.inf_survival_infected_spawning_delay = 4
        Config.inf_stunning_hammer_duration = 0.85
    else
        Config.inf_bot_lives = 5
        Config.inf_survival_infected_spawning_delay = 3
        Config.inf_stunning_hammer_duration = 1.0
    end

    if SurvivalGame.difficulty_level <= 3 then
        Config.inf_hive_hooks = 2
    else
        Config.inf_hive_hooks = 3
    end

    local game_conf = Game.Controller:SurvivalGetGameConfiguration()
    game_conf.Hardmode = false

    if SurvivalGame.difficulty_level >= 6 then
        SurvivalGame.max_drop_level = 3
    else
        SurvivalGame.max_drop_level = 2
    end
end

local function setup_wave(wave_number: number)
    if wave_number == 1 then
        setup_wave1()
    elseif wave_number == 2 then
        setup_wave2()
    elseif wave_number == 3 then
        setup_wave3()
    elseif wave_number == 4 then
        setup_wave4()
    elseif wave_number == 5 then
        setup_wave5()
    elseif wave_number == 6 then
        setup_wave6()
    end
end

local function setup_this_wave()
    setup_wave(SurvivalGame.current_wave)
end

local function on_tick()
    local tick = Game.Server.Tick
    if (tick + 1) == Game.Controller.InfectionStartTick then
        SurvivalGame.current_wave = SurvivalGame.current_wave + 1
        setup_this_wave()
    end

    local current_second = Game.Controller:GetSecondsAfterInfection()
    if SurvivalGame.witch_next_check_time ~= nil then
        if current_second >= SurvivalGame.witch_next_check_time then
            check_the_witch(SurvivalGame.witch_id)
            schedule_next_witch_check()
        end
    end
end

local function on_character_spawned(player_id: number, _spawn_type: string)
    local spawned_character = Game.Controller:GetCharacter(player_id)
    if spawned_character == nil then
        return
    end

    if spawned_character:IsInfected() == false then
        return
    end

    local spawned_player = Game.Controller:GetPlayer(player_id)
    if spawned_player.Tag == SurvivalGame.tag_witch then
        SurvivalGame.witch_id = player_id
        SurvivalGame.witch_prev_spawn_time = nil
        SurvivalGame.witch_hp_rate = 1
        check_the_witch(SurvivalGame.witch_id)
        schedule_next_witch_check()
    end
end

local function on_character_death(victim_id: number, _killer_id: number, _weapon_str: string)
    if victim_id == SurvivalGame.witch_id then
        SurvivalGame.witch_next_check_time = nil
    end
end

local function set_difficulty(base_difficulty: number, hp_multiplier: number)
    SurvivalGame.difficulty_level = base_difficulty
    SurvivalGame.hp_multiplier = hp_multiplier

    update_difficulty()
end

local function start_game(base_difficulty: number, hp_multiplier: number)
    local game_conf = Game.Controller:SurvivalGetGameConfiguration()
    game_conf:Reset()

    set_difficulty(base_difficulty, hp_multiplier)

    Game.Controller:SurvivalAddWave(1, "The Meeting")
    Game.Controller:SurvivalAddWave(2, "The Green Smoke")
    Game.Controller:SurvivalAddWave(3, "Who's there?")
    Game.Controller:SurvivalAddWave(4, "The Gathering")
    Game.Controller:SurvivalAddWave(5, "The Tomato")
    Game.Controller:SurvivalAddWave(6, "The Goodbye")

    SurvivalGame.current_wave = 0

    Game.Controller:PrepareSurvival()
    Game.Controller:QueueRound("survival")
    Game.Controller:DoWarmup(3)
    Game.Context:SendChatTarget(-1, `Starting survival game (difficulty {SurvivalGame.difficulty_level})`)
end

local function start_auto()
    local players_number = Game.Controller:GetPlayersNumber()
    local total = players_number.Humans + players_number.Infected

    SurvivalGame.players = total

    start_game(SurvivalGame.players, 1)
end

local function init_config()
    SurvivalGame.old_config.inf_enable_tranquilizer_rifle = Config.inf_enable_tranquilizer_rifle
    SurvivalGame.old_config.inf_tranquilizer_dose = Config.inf_tranquilizer_dose
    SurvivalGame.old_config.inf_proba_spawn_near_witch = Config.inf_proba_spawn_near_witch
    SurvivalGame.old_config.inf_stunning_hammer_duration = Config.inf_stunning_hammer_duration

    Config.inf_enable_tranquilizer_rifle = 1
    Config.inf_tranquilizer_dose = 7.5
    Config.inf_proba_spawn_near_witch = 0

    -- Kill-based survival
    Config.inf_survival_mode = 1
    Config.inf_white_hole_num_particles = 60
    Config.inf_white_hole_radius = 240

    Config.sv_vote_spectate = 1
end

local function on_round_end(reason: string)
    if reason ~= "finished" then
        return
    end

    if SurvivalGame.current_wave == 6 then
        return
    end

    local function give_bonus(character: CIcCharacter)
        local gain = { 10, 8, 6, 4, 2, 2 }
        character:IncreaseOverallHp(gain[SurvivalGame.difficulty_level])
    end
    base.for_each_human_character(give_bonus)
end

local remove_votes

local function on_shutdown()
    for key, value in SurvivalGame.old_config do
        Config[key] = value
    end

    Config.inf_survival_mode = 0
    Config.inf_survival_hardmode = 0
    Config.inf_white_hole_num_particles = 100
    Config.inf_white_hole_radius = 430

    Config.sv_vote_spectate = 0

    remove_votes()
end

local function init()
    init_config()

    callbacks.on_event("on_tick", on_tick)
    callbacks.on_event("on_round_end", on_round_end)
    callbacks.on_event("on_shutdown", on_shutdown)
    callbacks.on_event("on_character_spawned", on_character_spawned)
    callbacks.on_event("on_character_death", on_character_death)
    callbacks.on_event("on_control_point_effect", on_control_point_effect)
end

remove_votes = function()
    for i = 1, 6 do
        local vote_command = `lua start_survival_game({i}, 1)`
        Game.Context:RemoveVote(vote_command)
    end
    for i = 1, 6 do
        local vote_command = `lua start_survival_game({i}, 2)`
        Game.Context:RemoveVote(vote_command)
    end
end

local function get_vote_name(difficulty: number, multiplier: number): string
    if multiplier == 1 then
        return `Start survival (difficulty {difficulty})`
    else
        return `Start survival (difficulty {difficulty}, {multiplier}x HP)`
    end
end

local function setup_votes()
    local vote_index = 0
    local multiplier = 1
    for i = 1, 6 do
        local vote_name = get_vote_name(i, multiplier)
        local vote_command = `lua start_survival_game({i}, {multiplier})`
        Game.Context:RemoveVote(vote_command)
        Game.Context:InsertVote(vote_index, vote_name, vote_command)
        vote_index = vote_index + 1
    end
    multiplier = 2
    for i = 4, 6 do
        local vote_name = get_vote_name(i, multiplier)
        local vote_command = `lua start_survival_game({i}, {multiplier})`
        Game.Context:RemoveVote(vote_command)
        Game.Context:InsertVote(vote_index, vote_name, vote_command)
        vote_index = vote_index + 1
    end
end

Host.export("start_survival_game", start_game)
SurvivalGame.add_bot_with_tweaks = add_bot_with_tweaks
SurvivalGame.start_game = start_game
SurvivalGame.start_auto = start_auto

init()

print("Survival Game runtime loaded")

setup_votes()

return SurvivalGame
