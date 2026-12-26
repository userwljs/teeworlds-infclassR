type AnimationContext = {
    entity: CIcEntity,
    current_state_id: number,
    states: { AnimationState },
    state: AnimationState?,
}

type AnimationState = {
    seconds: number?,
    position: Vec2?,
    speed: number?,
    wait_till_tick: number?,
    init: (AnimationContext) -> (),
    tick: (AnimationContext) -> (),
    finalize: ((AnimationContext) -> ())?,
}

local context_list: { AnimationContext } = {}

local animations = {}

function animations.make_context(entity: CIcEntity, initial_pos: Vec2?, initial_velocity: Vec2?): AnimationContext
    local context: AnimationContext = {
        entity = entity,
        current_state_id = 0,
        states = {},
    }
    if initial_pos ~= nil and initial_velocity ~= nil then
        entity:MoveTo(initial_pos)
        entity.Velocity = initial_velocity
    end
    return context
end

function animations.switch_state(context: AnimationContext)
    local previous_state = context.state
    if previous_state ~= nil and previous_state.finalize ~= nil then
        previous_state.finalize(context)
    end

    context.current_state_id += 1
    if context.current_state_id > #context.states then
        context.current_state_id = 1
    end

    local state = context.states[context.current_state_id]
    if state == nil then
        context.state = nil
        return
    end

    context.state = state
    state.init(context)
end

local function wait_init(context: AnimationContext)
    local state = context.state
    if state == nil then
        return
    end
    state.wait_till_tick = Game.Controller.RoundTick + math.floor((state.seconds or 0) * 50)
end

local function wait_tick(context: AnimationContext)
    local state = context.state
    if state == nil or state.wait_till_tick == nil then
        return
    end
    if Game.Controller.RoundTick >= state.wait_till_tick then
        animations.switch_state(context)
    end
end

function animations.add_wait(context: AnimationContext, seconds: number)
    table.insert(context.states, {
        seconds = seconds,
        init = wait_init,
        tick = wait_tick,
    })
end

local function move_init(context: AnimationContext)
    local state = context.state
    if state == nil then
        return
    end
    local position = state.position
    local speed = state.speed
    if position == nil or speed == nil then
        return
    end

    local diff = position - context.entity.Position
    context.entity.Velocity = diff:Normalized() * speed
    state.wait_till_tick = Game.Controller.RoundTick + diff:Length() / speed
end

local function move_tick(context: AnimationContext)
    local state = context.state
    if state == nil or state.wait_till_tick == nil then
        return
    end
    if Game.Controller.RoundTick >= state.wait_till_tick then
        animations.switch_state(context)
    end
end

local function move_finalize(context: AnimationContext)
    local state = context.state
    if state == nil or state.position == nil then
        return
    end
    context.entity.Velocity = vec2(0, 0)
    context.entity:MoveTo(state.position)
end

function animations.add_move(context: AnimationContext, position: Vec2, speed: number)
    table.insert(context.states, {
        position = position,
        speed = speed,
        init = move_init,
        tick = move_tick,
        finalize = move_finalize,
    })
end

function animations.submit(context: AnimationContext)
    table.insert(context_list, context)
    animations.switch_state(context)
end

function animations.on_tick()
    for _, animation_context in context_list do
        local state = animation_context.state
        if state ~= nil then
            state.tick(animation_context)
        end
    end
end

function animations.on_reset()
    table.clear(context_list)
end

print("Animations v1.0 loaded")

return animations
