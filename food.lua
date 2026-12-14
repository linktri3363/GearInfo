--[[
GearInfo food.

Which food you ate: when you finish using an item (action category 5, the
item id in act.param) and the Food status (buff 251) appears within a few
seconds, that item was your food. It's saved with the buff's end time, so a
reload restores it. If you ate before GearInfo was loaded, set it with
//gi food <name>.

Effects come from the item's description (always-on part, so "Pet:" lines are
left out): flat ("Magic Accuracy+10") or a percentage with a cap
("Accuracy+15% (Max. 72)"). Percentages apply last, to your total without
food, and stop at the cap. For Magic Accuracy, only the Magic Accuracy stat and
the main-hand weapon's Magic Accuracy skill count toward the percentage
(BG Wiki), not magic skill.
Food STR/DEX/AGI and the like are already in the stats the server sends, and
Attack/Defense are lined up with the server's, so those aren't added here.
]]

local Food = {id = nil, unknown = false, pending = nil, cache = {}}

local FOOD_BUFF = 251

-- description wording -> stat; checked as a suffix, first match wins, so the
-- longer names come first
local NAMES = {
    {'ranged accuracy', 'Ranged Accuracy'}, {'rng. acc.', 'Ranged Accuracy'}, {'r. accuracy', 'Ranged Accuracy'},
    {'ranged attack', 'Ranged Attack'}, {'rng. atk.', 'Ranged Attack'}, {'r. attack', 'Ranged Attack'},
    {'magic accuracy', 'Magic Accuracy'}, {'m. accuracy', 'Magic Accuracy'}, {'mag. acc.', 'Magic Accuracy'},
    {'"magic atk. bonus"', 'Magic Atk. Bonus'}, {'magic atk. bonus', 'Magic Atk. Bonus'},
    {'"m. atk. bonus"', 'Magic Atk. Bonus'}, {'magic attack bonus', 'Magic Atk. Bonus'},
    {'magic evasion', 'Magic Evasion'}, {'m. evasion', 'Magic Evasion'},
    {'"magic def. bonus"', 'Magic Def. Bonus'}, {'magic def. bonus', 'Magic Def. Bonus'},
    {'"mag. def. bns."', 'Magic Def. Bonus'}, {'"m. def. b."', 'Magic Def. Bonus'},
    {'"store tp"', 'Store TP'}, {'store tp', 'Store TP'},
    {'accuracy', 'Accuracy'}, {'acc.', 'Accuracy'},
    {'attack', 'Attack'}, {'atk.', 'Attack'},
    {'evasion', 'Evasion'},
}

local function stat_name(raw)
    local n = raw:lower():gsub('^%s+', ''):gsub('%s+$', '')
    for _, pair in ipairs(NAMES) do
        local p = pair[1]
        if n == p or (n:sub(-#p) == p and n:sub(-#p - 1, -#p - 1):match('[%s"]')) then
            -- "magic accuracy" must not be read as plain "accuracy" and so on:
            -- the list is ordered so the specific names are tried first
            return pair[2]
        end
    end
    return nil
end

-- Effects of one item: {stat = {flat = n, pct = n, max = n or nil}}
function Food.effects(id)
    if not id then return {} end
    if Food.cache[id] then return Food.cache[id] end
    local d = res.item_descriptions[id]
    local text = always_on_text(d and d.en or '')
    local out = {}
    local pos = 1
    while true do
        local s, e, name, val, pct = text:find('([%a%."\'/%- ]-)%s?([+-]%d+)(%%?)', pos)
        if not s then break end
        local stat = stat_name(name)
        if stat then
            local t = out[stat] or {flat = 0, pct = 0}
            if pct == '%' then
                t.pct = t.pct + tonumber(val)
                local cap = text:sub(e + 1):match('^%s?%(%s*[MmCc]a[xp]%.?:?%s*(%d+)')
                if cap then t.max = tonumber(cap) end
            else
                t.flat = t.flat + tonumber(val)
            end
            out[stat] = t
        end
        pos = e + 1
    end
    Food.cache[id] = out
    return out
end

-- Bonus food gives to one stat, given your total for it without food.
function Food.bonus(stat, base)
    if not Food.id then return 0 end
    local e = Food.effects(Food.id)[stat]
    if not e then return 0 end
    local v = e.flat
    if e.pct ~= 0 then
        local p = math.floor((tonumber(base) or 0) * e.pct / 100)
        if e.max then p = math.max(-e.max, math.min(e.max, p)) end
        v = v + p
    end
    return v
end

-- Same, and remember it under a label for the display ("Acc", "RAcc" ...).
Food.applied = {}
function Food.apply(stat, base, label)
    local v = Food.bonus(stat, base)
    if v ~= 0 and label then Food.applied[label] = v end
    return v
end

function Food.name()
    if not Food.id then return nil end
    local r = res.items[Food.id]
    return r and r.en or ('item ' .. Food.id)
end

local function save()
    if not settings then return end
    settings.food = Food.id and {id = Food.id, ends = Food.ends or 0} or {}
    settings:save('all')
end

-- Called from check_buffs with your current buffs.
function Food.update(buff_details)
    -- Whether the Food status is on comes from Windower's live list of your
    -- buffs. No list at all means no information yet (just loaded): keep
    -- what was saved. An empty list means no buffs, so no food.
    local p = windower.ffxi.get_player()
    if not (p and type(p.buffs) == 'table') then return end
    local has_food = false
    for _, id in pairs(p.buffs) do
        if id == FOOD_BUFF then has_food = true break end
    end
    -- its end time, if the buff packets gave one
    local food_buff
    if has_food then
        food_buff = {time = 0}
        for _, b in pairs(buff_details or {}) do
            if b.id == FOOD_BUFF then food_buff = b break end
        end
    end
    if not food_buff then
        if Food.id or Food.unknown then
            Food.id, Food.unknown, Food.ends = nil, false, nil
            save()
        end
        return
    end
    if Food.id then return end
    local ends = tonumber(food_buff.time) or 0
    if Food.pending and os.clock() - Food.pending.t < 10 then
        Food.id, Food.unknown, Food.ends = Food.pending.id, false, ends
        Food.pending = nil
        save()
    elseif settings and settings.food and tonumber(settings.food.id) and (
        -- same Food status as when it was saved (end times agree), or, with no
        -- end time known (buffs read from Windower's list after a reload), a
        -- saved food that hasn't run out yet
        (ends > 0 and math.abs((tonumber(settings.food.ends) or 0) - ends) < 10)
        or (ends == 0 and (tonumber(settings.food.ends) or 0) > os.time())
        -- set with //gi food without a known end time: trust it while the
        -- Food status lasts (it's cleared when the status wears off)
        or (tonumber(settings.food.ends) or 0) == 0) then
        Food.id, Food.unknown, Food.ends = tonumber(settings.food.id), false, ends > 0 and ends or tonumber(settings.food.ends)
    else
        Food.unknown = true
    end
end

-- //gi food <name> | //gi food clear | //gi food
function Food.command(args)
    local say = function(s) windower.add_to_chat(207, 'GearInfo food: ' .. s) end
    local q = table.concat(args or {}, ' '):lower()
    if q == '' then
        if Food.id then
            local parts = {}
            for stat, e in pairs(Food.effects(Food.id)) do
                local p = {}
                if e.flat ~= 0 then p[#p + 1] = ('%+d'):format(e.flat) end
                if e.pct ~= 0 then p[#p + 1] = ('%+d%%%s'):format(e.pct, e.max and (' (max ' .. e.max .. ')') or '') end
                parts[#parts + 1] = stat .. ' ' .. table.concat(p, ' ')
            end
            table.sort(parts)
            say(Food.name() .. ': ' .. (#parts > 0 and table.concat(parts, ', ') or 'nothing GearInfo shows'))
        elseif Food.unknown then
            say('you have food on, but GearInfo didn\'t see which. //gi food <name> to set it.')
        else
            say('no food.')
        end
        return
    end
    if q == 'clear' or q == 'none' then
        Food.id, Food.unknown = nil, false
        recalibrate_pending = true
        save()
        say('cleared.')
        return
    end
    local best
    for id, item in pairs(res.items) do
        if item.category == 'Usable' then
            local en, enl = (item.en or ''):lower(), (item.enl or ''):lower()
            if en == q or enl == q then best = id break end
            if not best and (en:find(q, 1, true) == 1 or enl:find(q, 1, true)) then best = id end
        end
    end
    if not best then say('no usable item matches "' .. q .. '".') return end
    Food.id, Food.unknown = best, false
    -- remember the Food status's end time so a reload matches it again
    Food.ends = 0
    for _, b in pairs((_ExtraData and _ExtraData.player and _ExtraData.player.buff_details) or {}) do
        if b.id == FOOD_BUFF then Food.ends = tonumber(b.time) or 0 break end
    end
    recalibrate_pending = true
    save()
    say('set to ' .. Food.name() .. '.')
end

windower.register_event('action', function(act)
    local p = windower.ffxi.get_player()
    if p and act and act.actor_id == p.id and act.category == 5 and act.param and act.param > 0 then
        Food.pending = {id = act.param, t = os.clock()}
    end
end)

return Food
