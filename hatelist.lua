--[[
GearInfo hate list estimate (for Conspirator).

Conspirator's bonus scales with the number of entities on the enemy's hate
list, including pets and trusts. The client can't see a hate list, so
GearInfo builds one from actions it sees:
  * a party/alliance member, trust or pet acts on a mob -> on that mob's list
  * they heal or buff someone already on a mob's list   -> on that mob's list too
  * a mob acts on a party/alliance member                -> that member is on its list
A mob's list is dropped when it dies, despawns or after 3 minutes with no
actions involving it, and every list is cleared when you zone.
Only finished actions count (not "begins casting" and the like).
]]

local Hate = {lists = {}, seen = {}}

local IDLE = 180
-- action categories that finish something (and so can build enmity)
local DONE = {[1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true,
              [11] = true, [13] = true, [14] = true, [15] = true}

-- ids of you, your party and alliance (players and trusts) and their pets
local function friends()
    local ids = {}
    local party = windower.ffxi.get_party()
    if not party then return ids end
    for k, m in pairs(party) do
        if type(m) == 'table' and m.mob and (k:match('^p%d$') or k:match('^a%d%d$')) then
            ids[m.mob.id] = true
            if m.mob.pet_index then
                local pet = windower.ffxi.get_mob_by_index(m.mob.pet_index)
                if pet then ids[pet.id] = true end
            end
        end
    end
    return ids
end

local function is_enemy(id, friend)
    if friend[id] then return false end
    local m = windower.ffxi.get_mob_by_id(id)
    if not m then return false end
    if m.spawn_type then return m.spawn_type == 16 end
    return m.is_npc and not m.in_party and not m.in_alliance
end

-- drop lists for mobs nothing has happened to for a while
local function sweep()
    local now = os.clock()
    for id, t in pairs(Hate.seen) do
        if now - t > IDLE then Hate.lists[id], Hate.seen[id] = nil, nil end
    end
end

local function add(mob_id, who)
    local list = Hate.lists[mob_id]
    if not list then list = {}; Hate.lists[mob_id] = list end
    list[who] = true
    Hate.seen[mob_id] = os.clock()
end

function Hate.action(act)
    if not act or not act.targets then return end
    sweep()
    local friend = friends()
    local actor = act.actor_id
    if friend[actor] then
        if not DONE[act.category] then return end
        for _, t in ipairs(act.targets) do
            if is_enemy(t.id, friend) then
                add(t.id, actor)
            elseif friend[t.id] then
                -- healing or buffing someone a mob hates puts you on its list
                for mob_id, list in pairs(Hate.lists) do
                    if list[t.id] then add(mob_id, actor) end
                end
            end
        end
    elseif is_enemy(actor, friend) then
        for _, t in ipairs(act.targets) do
            if friend[t.id] then add(actor, t.id) end
        end
    end
end

-- Number of entities GearInfo thinks are on this mob's hate list.
function Hate.count(mob_id)
    if not mob_id then return 0 end
    local list = Hate.lists[mob_id]
    if not list then return 0 end
    local m = windower.ffxi.get_mob_by_id(mob_id)
    if not m or m.hpp == 0 or (os.clock() - (Hate.seen[mob_id] or 0)) > IDLE then
        Hate.lists[mob_id], Hate.seen[mob_id] = nil, nil
        return 0
    end
    local n = 0
    for _ in pairs(list) do n = n + 1 end
    return n
end

function Hate.clear()
    Hate.lists, Hate.seen = {}, {}
end

windower.register_event('action', function(act)
    local ok = pcall(Hate.action, act)
end)
windower.register_event('zone change', Hate.clear)

return Hate
