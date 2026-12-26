local callbacks = require("../runtime/callbacks")
local animations = require("../runtime/animations")
local zowling = require("../runtime/zowling")

zowling.laser_top_left = vec2(127 * 32, 10 * 32)
zowling.class = "undead"
zowling.min_interval = 95
zowling.max_interval = 95
zowling.min_velocity = 7
zowling.max_velocity = 7
zowling.base_x = -10 * 32
zowling.mines_max_x = 107 * 32
zowling.first_mines_delay = 0
zowling.autostart = true

local laser_1to2_p1 = vec2(9.5 * 32, 5.5 * 32)
local laser_1to2_p2 = vec2(15.5 * 32, 5.5 * 32)
local laser_1to2_velocity_y = 1.25
local laser_1to2_max_y = 930
local lvl2_mines_counter = 0
local turret_velocity = 11
local laser_instance1: CPlacedObject? = nil
local laser_instance2: CPlacedObject? = nil
local finish_boundary = vec2(116 * 32, 18 * 32)
local global_score = 0
local default_armor = 20
local freeze_tele_delay_ticks = 5
local entities: { CIcEntity } = {}

local function spawn_high_lvl2(): CScientistMine
    local ball = zowling.spawn_ball()
    ball.Position = vec2(zowling.base_x, 21 * 32)
    return ball
end

local function spawn_mid_lvl2(): CScientistMine
    local ball = zowling.spawn_ball()
    ball.Position = vec2(zowling.base_x, 24 * 32)
    return ball
end

local function spawn_low_lvl2(): CScientistMine
    local ball = zowling.spawn_ball()
    ball.Position = vec2(zowling.base_x, 27 * 32)
    return ball
end

local function spawn_one_lvl2()
    local ind = math.random(1, 3)
    if ind == 1 then
        spawn_high_lvl2()
    elseif ind == 2 then
        spawn_mid_lvl2()
    else
        spawn_low_lvl2()
    end
end

local function spawn_two_lvl2()
    local ind = math.random(1, 3)
    if ind == 1 then
        spawn_mid_lvl2()
        spawn_high_lvl2()
    elseif ind == 2 then
        spawn_mid_lvl2()
        spawn_low_lvl2()
    else
        spawn_high_lvl2()
        spawn_low_lvl2()
    end
end

local function reset_entities()
    if entities ~= nil then
        for _, entity in entities do
            entity:Destroy()
        end
    end

    entities = {}

    laser_instance1 = nil
    laser_instance2 = nil
end

local function add_looper_wall(from: Vec2, to: Vec2): CPlacedObject
    local wall = Game.Controller:AddLooperWall()
    wall.Position = from
    wall.SecondPosition = to
    table.insert(entities, wall)
    return wall
end

local function add_laser_wall(from: Vec2, to: Vec2): CPlacedObject
    local wall = Game.Controller:AddLaserWall()
    wall.MaxLength = 32 * 32
    wall.Position = from
    wall.SecondPosition = to
    table.insert(entities, wall)
    return wall
end

local function add_sci_mine(at: Vec2): CScientistMine
    local mine = Game.Controller:AddSciMine()
    mine.Position = at
    -- Do not store pointers to destructable objects
    -- table.insert(entities, mine)
    return mine
end

local function add_turret(at: Vec2): CTurret
    local turret = Game.Controller:AddTurret()
    turret.Position = at
    turret.ReloadDuration = 0.2
    turret.Destructable = false
    table.insert(entities, turret)
    return turret
end

local function respawn_entities()
    reset_entities()
    animations.on_reset()

    -- Level1
    add_looper_wall(vec2(107 * 32, 10 * 32), vec2(107 * 32, 17 * 32))
    add_laser_wall(vec2(109 * 32, 10 * 32), vec2(109 * 32, 16 * 32))

    -- top way blocker
    add_sci_mine(vec2(38 * 32, 9.5 * 32))

    add_sci_mine(vec2(24 * 32, 13 * 32))

    add_laser_wall(vec2(15.5 * 32, 11.5 * 32), vec2(15.5 * 32, 18.5 * 32))

    -- Level2
    laser_instance1 = add_laser_wall(laser_1to2_p1, laser_1to2_p2)
    laser_instance1.Velocity = vec2(0, laser_1to2_velocity_y)

    local yHalfDistance = (laser_1to2_max_y - laser_1to2_p1.y) / 2
    laser_instance2 = add_laser_wall(laser_1to2_p1, laser_1to2_p2)
    laser_instance2.Position = vec2(laser_1to2_p1.x, laser_1to2_p1.y + yHalfDistance)
    laser_instance2.SecondPosition = vec2(laser_1to2_p2.x, laser_1to2_p2.y + yHalfDistance)
    laser_instance2.Velocity = vec2(0, laser_1to2_velocity_y)

    add_sci_mine(vec2(24 * 32, 21 * 32))
    add_sci_mine(vec2(24 * 32, 27 * 32))

    add_laser_wall(vec2(24.5 * 32, 24.5 * 32), vec2(38.5 * 32, 24.5 * 32))

    add_looper_wall(vec2(64 * 32, 20 * 32), vec2(64 * 32, 22 * 32))
    add_looper_wall(vec2(67 * 32, 20 * 32), vec2(67 * 32, 22 * 32))

    add_looper_wall(vec2(74 * 32, 27 * 32), vec2(82 * 32, 27 * 32))

    add_sci_mine(vec2(78 * 32, 27 * 32))

    add_laser_wall(vec2(94.5 * 32, 18.5 * 32), vec2(103.5 * 32, 18.5 * 32))

    local laser2_3 = add_laser_wall(vec2(89 * 32, 23 * 32), vec2(105.5 * 32, 23 * 32))

    local laser2_3_animation = animations.make_context(laser2_3, vec2(89 * 32, 23 * 32), vec2(0, 0))
    animations.add_move(laser2_3_animation, vec2(89 * 32, 23 * 32), laser_1to2_velocity_y)
    animations.add_move(laser2_3_animation, vec2(89 * 32, 25 * 32), laser_1to2_velocity_y)
    animations.submit(laser2_3_animation)

    -- Level 3
    add_laser_wall(vec2(104.5 * 32, 33 * 32), vec2(118.5 * 32, 33 * 32))

    add_laser_wall(vec2(104 * 32, 41 * 32), vec2(108 * 32, 41 * 32))

    local turret_3_1 = add_turret(vec2(106 * 32, 31 * 32))
    local animation_context = animations.make_context(turret_3_1)
    animations.add_wait(animation_context, 1)
    animations.add_move(animation_context, vec2(106 * 32, 31 * 32), turret_velocity)
    animations.add_wait(animation_context, 1)
    animations.add_move(animation_context, vec2(117 * 32, 31 * 32), turret_velocity)
    animations.submit(animation_context)

    add_laser_wall(vec2(100 * 32, 37 * 32), vec2(104 * 32, 37 * 32))

    add_laser_wall(vec2(84 * 32, 32.5 * 32), vec2(100 * 32, 32.5 * 32))

    local turret_3_2 = add_turret(vec2(102 * 32, 31 * 32))
    local animation_context3_2 = animations.make_context(turret_3_2)
    animations.add_wait(animation_context3_2, 0.75)
    animations.add_move(animation_context3_2, vec2(86 * 32, 31 * 32), turret_velocity)
    animations.add_wait(animation_context3_2, 0.5)
    animations.add_move(animation_context3_2, vec2(86 * 32, 43 * 32), turret_velocity)
    animations.add_wait(animation_context3_2, 0.5)
    animations.add_move(animation_context3_2, vec2(102 * 32, 43 * 32), turret_velocity)
    animations.add_wait(animation_context3_2, 0.5)
    animations.add_move(animation_context3_2, vec2(102 * 32, 35 * 32), turret_velocity)
    animations.add_wait(animation_context3_2, 1.5)
    animations.add_move(animation_context3_2, vec2(102 * 32, 31 * 32), turret_velocity)
    animations.submit(animation_context3_2)

    -- Mirrored room
    local turret_3_3 = add_turret(vec2(82 * 32, 43 * 32))
    turret_3_3.Damage = 50
    local animation_context3_3 = animations.make_context(turret_3_3)
    animations.add_move(animation_context3_3, vec2(82 * 32, 39 * 32), turret_velocity)
    animations.add_wait(animation_context3_3, 0.5)
    animations.add_move(animation_context3_3, vec2(82 * 32, 43 * 32), turret_velocity)
    animations.add_move(animation_context3_3, vec2(76 * 32, 43 * 32), turret_velocity)
    animations.add_wait(animation_context3_3, 0.5)
    animations.add_move(animation_context3_3, vec2(82 * 32, 43 * 32), turret_velocity)
    animations.submit(animation_context3_3)

    local turret_3_4 = add_turret(vec2(28 * 32, 43 * 32))
    turret_3_4.Damage = 50
    local animation_context3_4 = animations.make_context(turret_3_4)
    animations.add_move(animation_context3_4, vec2(28 * 32, 39 * 32), turret_velocity)
    animations.add_wait(animation_context3_4, 0.5)
    animations.add_move(animation_context3_4, vec2(28 * 32, 43 * 32), turret_velocity)
    animations.add_move(animation_context3_4, vec2(34 * 32, 43 * 32), turret_velocity)
    animations.add_wait(animation_context3_4, 0.5)
    animations.add_move(animation_context3_4, vec2(28 * 32, 43 * 32), turret_velocity)
    animations.submit(animation_context3_4)

    -- Last room on the Level3
    add_looper_wall(vec2(24 * 32, 32.5 * 32), vec2(24 * 32, 41.5 * 32))

    local turret_3_5 = add_turret(vec2(24 * 32, 43 * 32))
    local animation_context3_5 = animations.make_context(turret_3_5)
    animations.add_move(animation_context3_5, vec2(24 * 32, 31 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(20 * 32, 31 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(20 * 32, 33 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(15 * 32, 33 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(15 * 32, 31 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(11 * 32, 31 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(11 * 32, 35 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(09 * 32, 35 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(09 * 32, 39 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(11 * 32, 39 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(11 * 32, 43 * 32), turret_velocity)
    animations.add_move(animation_context3_5, vec2(24 * 32, 43 * 32), turret_velocity)
    animations.submit(animation_context3_5)

    local turret_3_6 = add_turret(vec2(11 * 32, 31 * 32))
    local animation_context3_6 = animations.make_context(turret_3_6)
    animations.add_move(animation_context3_6, vec2(11 * 32, 35 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(09 * 32, 35 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(09 * 32, 39 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(11 * 32, 39 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(11 * 32, 43 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(24 * 32, 43 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(24 * 32, 31 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(20 * 32, 31 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(20 * 32, 33 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(15 * 32, 33 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(15 * 32, 31 * 32), turret_velocity)
    animations.add_move(animation_context3_6, vec2(11 * 32, 31 * 32), turret_velocity)
    animations.submit(animation_context3_6)
end

local function on_world_reset_override()
    -- The entities are destroyed by the game server.
    -- Cleanup dangling pointers
    entities = {}
    animations.on_reset()

    lvl2_mines_counter = 0
    respawn_entities()
end

local function on_tick2()
    animations.on_tick()

    local tick = Game.Controller.InfectionTick
    if tick < 50 then
        global_score = 0
        return
    end

    if laser_instance1.Position.y > laser_1to2_max_y then
        laser_instance1.Position = laser_1to2_p1
        laser_instance1.SecondPosition = laser_1to2_p2
    end
    if laser_instance2.Position.y > laser_1to2_max_y then
        laser_instance2.Position = laser_1to2_p1
        laser_instance2.SecondPosition = laser_1to2_p2
    end

    if tick + 1 == zowling.next_spawn_tick then
        lvl2_mines_counter += 1
        if (lvl2_mines_counter % 6) == 0 then
            -- Spawn only one mine each 6 spawns
            spawn_one_lvl2()
        elseif (lvl2_mines_counter % 7) ~= 0 then
            -- Skip each 7 spawn
            spawn_two_lvl2()
        end
    end

    local function grant_safe_unfreeze(character: CIcCharacter)
        if character:IsFrozen() then
            local cid = character.CID
            local player = Game.Controller:GetPlayer(cid)
            player.MaxHP = 30
            player:ApplyMaxHP()
            character:GiveArmor(default_armor)

            if Game.Server.Tick == (character.FreezeStartTick + freeze_tele_delay_ticks) then
                local teleId = character.TeleCheckpoint
                if teleId ~= 0 then
                    character:TeleportToTeleId(teleId, 30)
                    character:Unfreeze()
                end
            end
        end
    end
    zowling.for_each_infected_character(grant_safe_unfreeze)
end

local function give_scores2()
    local Zowling_chars_on_2nd_floor = 0
    local Zowling_chars_on_finish = 0
    local function collect_progress(character: CIcCharacter)
        if not character:IsAlive() or character:IsFrozen() then
            return
        end
        if character.Position.y > finish_boundary.y then
            Zowling_chars_on_2nd_floor = Zowling_chars_on_2nd_floor + 1

            if character.Position.x > finish_boundary.x then
                Zowling_chars_on_finish = Zowling_chars_on_finish + 1
            end
        end
    end
    zowling.for_each_infected_character(collect_progress)

    local players_number = Game.Controller:GetPlayersNumber()
    if players_number.Infected == 0 then
        return
    end
    global_score += (Zowling_chars_on_2nd_floor * 3 + Zowling_chars_on_finish * 10) / players_number.Infected

    local function give_bonus(character: CIcCharacter)
        if not character:IsAlive() or character:IsFrozen() then
            return
        end
        local cid = character.CID
        local player = Game.Controller:GetPlayer(cid)
        player.Score = math.floor(global_score)
    end
    zowling.for_each_infected_character(give_bonus)
end

zowling.on_world_reset_override = on_world_reset_override
callbacks.on_event("on_tick", on_tick2)
zowling.give_scores_fn = give_scores2
Config.sv_timelimit = 5
Game.Context:RemoveVote([[lua start_zowling("normal")]])
Game.Context:RemoveVote([[lua start_zowling("fast")]])
Game.Controller.RaceEnabled = true

respawn_entities()
