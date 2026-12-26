local base = require("./base")
local callbacks = require("./callbacks")

type VoteDescriptor = {
    command: string,
    description: string,
    conditions: { (VoteDescriptor) -> boolean },
}

local Votes = {
    fun_round_allowed = true,
    survival_game_allowed = true,
    survival_game_max_active_players = 8,
    zowling_max_players = 4,
    zowling_allowed = true,
}

local scripted_votes: { VoteDescriptor } = {}

local function vote_not_the_same_map(vote_descriptor: VoteDescriptor): boolean
    local map = Config.sv_map
    if
        vote_descriptor.command == "sv_map " .. map
        or vote_descriptor.command == "change_map " .. map
        or vote_descriptor.command == "queue_map " .. map
    then
        return false
    end
    return true
end

local function fun_round_condition(): boolean
    if base.active_submod ~= base.Submod.Classic then
        return false
    end
    return Votes.fun_round_allowed
end

local function submod_is_custom(): boolean
    return base.active_submod ~= base.Submod.Classic
end

local function survival_game_condition(): boolean
    if base.active_submod == base.Submod.SurvivalGame then
        return false
    end

    local players_number = Game.Controller:GetPlayersNumber()
    local total = players_number.Humans + players_number.Infected
    return total <= Votes.survival_game_max_active_players and Votes.survival_game_allowed
end

local function zowling_condition(): boolean
    local players_number = Game.Controller:GetPlayersNumber()
    local total = players_number.Humans + players_number.Infected
    return total <= Votes.zowling_max_players and Votes.zowling_allowed
end

local function add_vote(description: string, command: string, conditions: { (VoteDescriptor) -> boolean })
    table.insert(scripted_votes, {
        command = command,
        description = description,
        conditions = conditions,
    })
end

local function update_votes()
    for _, vote_descriptor in scripted_votes do
        local allowed = true
        for _, condition_cb in vote_descriptor.conditions do
            if not condition_cb(vote_descriptor) then
                allowed = false
                break
            end
        end
        if allowed then
            Game.Context:AddVote(vote_descriptor.description, vote_descriptor.command)
        else
            Game.Context:RemoveVote(vote_descriptor.command)
        end
    end
end

local function setup_default_votes()
    add_vote("Queue fun round", "queue_fun_round", { fun_round_condition })
end

local function setup_zowling_votes()
    local function add_zowling_map_vote(map_name: string, map: string)
        add_vote(`Play 'Zowling' on a {map_name} map`, "sv_map " .. map, {
            vote_not_the_same_map,
            zowling_condition,
        })
    end

    add_zowling_map_vote("plain", "zowling_plain")
    add_zowling_map_vote("curve", "zowling_curve")
end

local function setup_submods_votes()
    add_vote("Go back to normal game", "exec normalize.cfg", { submod_is_custom })
    add_vote(
        `Play survival game (max {Votes.survival_game_max_active_players} players)`,
        "exec survivals/survival_game.cfg",
        { survival_game_condition }
    )
    setup_zowling_votes()
end

callbacks.on_event("on_loaded", update_votes)
callbacks.on_event("on_round_started", function(round_type_str: string)
    print("votes_on_round_started", round_type_str)
    if round_type_str == "fun" then
        Votes.fun_round_allowed = false
    end
    update_votes()
end)

table.clear(scripted_votes)
setup_default_votes()
setup_submods_votes()

print("Votes v1.0 loaded")

return Votes
