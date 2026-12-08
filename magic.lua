--[[
    Magic accuracy snapshot.

    When one of your spells completes, the server has already confirmed the
    midcast gear it used, and the aftercast swap hasn't been sent yet. So the
    equipment Windower reports at that moment is exactly what the spell used,
    whatever sent the swap (plain GearSwap, Mote, Selindrile, or by hand).

    Snapshot = magic skill (base + gear) + gear/augment/set MAcc
             + main-hand "Magic Accuracy skill" + buffs + job gifts / BLU trait
             + manual (//gi macc)
    dINT / dMND against the target is not included (target stats are unknown).
]]

local res = require('resources')

local Magic = {}
Magic.last = nil          -- last snapshot
Magic.base = {}           -- base magic skill per skill key (server value minus gear)

-- ---------------------------------------------------------------------------
-- Skill names
-- ---------------------------------------------------------------------------
local MAGIC_KEYS = {
    'divine_magic', 'healing_magic', 'enhancing_magic', 'enfeebling_magic', 'elemental_magic',
    'dark_magic', 'summoning_magic', 'ninjutsu', 'singing', 'stringed_instrument',
    'wind_instrument', 'blue_magic', 'geomancy', 'handbell',
}

local SHORT = {
    divine_magic = 'Divine', healing_magic = 'Healing', enhancing_magic = 'Enhancing',
    enfeebling_magic = 'Enfeebling', elemental_magic = 'Elemental', dark_magic = 'Dark',
    summoning_magic = 'Summoning', ninjutsu = 'Ninjutsu', singing = 'Singing',
    stringed_instrument = 'String', wind_instrument = 'Wind', blue_magic = 'Blue',
    geomancy = 'Geomancy', handbell = 'Handbell',
}
Magic.SHORT = SHORT

-- Map the text before " skill" (descriptions and augments, which abbreviate:
-- "Enfb.mag.", "Elem. magic", "String instrument") to a skill key.
local function skill_key(text)
    local t = text:lower()
    if t:find('weapon') or t:find('accuracy') or t:find('evasion') or t:find('parry')
        or t:find('guard') or t:find('shield') then return nil end
    if t:find('elem') then return 'elemental_magic' end
    if t:find('enfb') or t:find('enfeeb') then return 'enfeebling_magic' end
    if t:find('enha') then return 'enhancing_magic' end
    if t:find('dark') then return 'dark_magic' end
    if t:find('heal') then return 'healing_magic' end
    if t:find('divine') then return 'divine_magic' end
    if t:find('summon') then return 'summoning_magic' end
    if t:find('ninjutsu') then return 'ninjutsu' end
    if t:find('sing') then return 'singing' end
    if t:find('string') then return 'stringed_instrument' end
    if t:find('wind') then return 'wind_instrument' end
    if t:find('blue') then return 'blue_magic' end
    if t:find('geomancy') then return 'geomancy' end
    if t:find('handbell') then return 'handbell' end
    return nil
end

-- Drop pet / avatar / set / latent text so only the wearer's own stats remain.
local function own_text(desc)
    desc = (desc or ''):gsub('\n', ' ')
    for _, cut in ipairs({'Pet:', 'Avatar:', 'Wyvern:', 'Automaton:', 'Luopan:', 'Set:', 'Latent effect:', 'Unity Ranking:'}) do
        local i = desc:find(cut, 1, true)
        if i then desc = desc:sub(1, i - 1) end
    end
    return desc
end

-- Add the magic skill and "Magic Accuracy skill" found in one piece of text.
local function scan(text, out)
    text = own_text(text)
    local lower = text:lower()
    for n in lower:gmatch('magic skills%s?%+(%d+)') do       -- "All magic skills +N" / "Magic skills +N"
        out.all = (out.all or 0) + tonumber(n)
    end
    for name, n in text:gmatch('([%a][%a%.%- ]-)%s?[Ss]kill%s?%+(%d+)') do
        if name:lower():find('magic accuracy') then
            out.macc_skill = (out.macc_skill or 0) + tonumber(n)
        else
            local key = skill_key(name)
            if key then out[key] = (out[key] or 0) + tonumber(n) end
        end
    end
end

local desc_cache = {}
local function item_description(id)
    if desc_cache[id] == nil then
        local d = res.item_descriptions[id]
        desc_cache[id] = d and d.en or ''
    end
    return desc_cache[id]
end

local WEAPON_SLOTS = {main = true, sub = true, range = true, ammo = true}

-- Item level weapons' own skill bonuses are applied by the game but never
-- shown in your skill totals (so they can't unlock weapon skills early).
function Magic.hidden_weapon_skill(slot, item)
    if not WEAPON_SLOTS[slot] then return false end
    local r = res.items[item.id]
    return r and r.item_level ~= nil and r.item_level > 99
end

-- Magic skill (and main-hand Magic Accuracy skill) from equipped gear,
-- read from item descriptions and augments. With visible_only, skips the
-- hidden item level weapon bonuses (used to work out base skill).
function Magic.gear_skills(equip, visible_only)
    local out = {}
    for slot, item in pairs(equip or {}) do
        if type(item) == 'table' and item.id and item.id ~= 0 then
            local s = {}
            if not (visible_only and Magic.hidden_weapon_skill(slot, item)) then
                scan(item_description(item.id), s)
            end
            if type(item.augments) == 'table' then
                for _, aug in pairs(item.augments) do
                    if type(aug) == 'string' then scan(aug, s) end
                end
            end
            for k, v in pairs(s) do
                if k == 'macc_skill' then
                    if slot == 'main' then out.macc_skill = (out.macc_skill or 0) + v end
                else
                    out[k] = (out[k] or 0) + v
                end
            end
        end
    end
    if out.all then
        for _, k in ipairs(MAGIC_KEYS) do out[k] = (out[k] or 0) + out.all end
        out.all = nil
    end
    return out
end

-- The game reports skill including gear, except item level weapons' own
-- bonuses. Called whenever a skill update arrives (and at load) with the
-- gear worn at that moment.
function Magic.refresh_base(equip)
    if not (player and player.skills) then return end
    local gear = Magic.gear_skills(equip, true)
    for _, k in ipairs(MAGIC_KEYS) do
        if player.skills[k] then
            Magic.base[k] = math.max(0, player.skills[k] - (gear[k] or 0))
        end
    end
end

-- ---------------------------------------------------------------------------
-- Job contributions
-- ---------------------------------------------------------------------------
function Magic.from_job()
    local total = 0
    local job = player.main_job
    local jp = 0
    if player.job_points and job and player.job_points[job:lower()] then
        jp = player.job_points[job:lower()].jp_spent or 0
    end
    -- Job point gifts (cumulative)
    if Gifts[job] and Gifts[job]['Gifts'] then
        for threshold, gift in pairs(Gifts[job]['Gifts']) do
            if threshold <= jp then
                for name, value in pairs(gift) do
                    if name:find('^Magic Accuracy') then total = total + value end
                end
            end
        end
    end
    -- BLU: Magic Acc. Bonus trait from set spells (8 trait points per tier,
    -- +1 tier from the 100 and 1200 JP gifts). Tier I = 10, II = 22 total.
    -- Tier III exists but its value isn't published, so it counts as II.
    if job == 'BLU' then
        local points = 0
        local ok, data = pcall(windower.ffxi.get_mjob_data)
        if ok and data and data.spells then
            for _, id in pairs(data.spells) do
                local s = Blu_spells[id]
                if s and s.trait == 'Magic Accuracy' then points = points + (s.points or 0) end
            end
        end
        if points >= 8 then
            local tier = math.floor(points / 8) + (jp >= 1200 and 2 or jp >= 100 and 1 or 0)
            total = total + (tier >= 2 and 22 or 10)
        end
    end
    return total
end

-- ---------------------------------------------------------------------------
-- Snapshot
-- ---------------------------------------------------------------------------
-- Which skills a spell uses for accuracy
local function spell_skills(spell, equip)
    local skill = spell.skill and res.skills[spell.skill]
    if not skill then return {} end
    local key = to_windower_api(skill.en)
    local list = {key}
    -- Songs use Singing + the equipped instrument's skill; Geomancy adds Handbell.
    local range = equip and equip.range
    local rid = range and range.id
    local ritem = rid and rid ~= 0 and res.items[rid]
    local rskill = ritem and ritem.skill and res.skills[ritem.skill]
    if key == 'singing' and rskill and (rskill.en == 'Stringed Instrument' or rskill.en == 'Wind Instrument') then
        list[#list + 1] = to_windower_api(rskill.en)
    elseif key == 'geomancy' and rskill and rskill.en == 'Handbell' then
        list[#list + 1] = 'handbell'
    end
    return list
end

function Magic.snapshot(spell_id, unconfirmed)
    local spell = res.spells[spell_id]
    if not spell or spell.type == 'Trust' then return end
    local equip = check_equipped()
    local gear = Magic.gear_skills(equip)
    local stats = get_equip_stats(equip)

    local snap = {
        spell = spell.en,
        job = player.main_job,
        unconfirmed = unconfirmed,
        skills = {},
        gear_macc = stats['Magic Accuracy'] or 0,
        weapon = gear.macc_skill or 0,
        buffs = (Buffs_inform and Buffs_inform['Magic Accuracy']) or 0,
        job_bonus = Magic.from_job(),
        manual = manual_macc or 0,
    }
    local total = 0
    for _, key in ipairs(spell_skills(spell, equip)) do
        local base = Magic.base[key] or (player.skills and player.skills[key]) or 0
        local g = gear[key] or 0
        snap.skills[#snap.skills + 1] = {name = SHORT[key] or key, base = base, gear = g, total = base + g}
        total = total + base + g
    end
    snap.total = total + snap.gear_macc + snap.weapon + snap.buffs + snap.job_bonus + snap.manual
    Magic.last = snap
end

-- ---------------------------------------------------------------------------
-- Midcast swap confirmation
-- Counts equip requests sent (0x050 / 0x051) and equip confirmations received
-- (0x050). The server answers in order, so if anything was sent after the cast
-- started and confirmations haven't caught up when it completes, the midcast
-- set wasn't on yet and the snapshot is marked.
-- ---------------------------------------------------------------------------
local sent, confirmed, sent_at_cast, last_sent_time = 0, 0, 0, 0

windower.register_event('outgoing chunk', function(id, data)
    if id == 0x01A then
        -- Action: category 3 = cast a spell
        if data:byte(0x0A + 1) == 3 then
            -- Counts that never matched up (merged or dropped confirmations) are reset.
            if confirmed < sent and os.time() - last_sent_time > 3 then confirmed = sent end
            sent_at_cast = sent
        end
    elseif id == 0x050 then
        sent = sent + 1
        last_sent_time = os.time()
    elseif id == 0x051 then
        sent = sent + math.max(1, data:byte(0x04 + 1) or 1)
        last_sent_time = os.time()
    end
end)

windower.register_event('incoming chunk', function(id)
    if id == 0x050 and confirmed < sent then confirmed = confirmed + 1 end
end)

windower.register_event('action', function(act)
    if act.category ~= 4 then return end
    local me = windower.ffxi.get_player()
    if not me or act.actor_id ~= me.id then return end
    local unconfirmed = sent > sent_at_cast and confirmed < sent
    Magic.snapshot(act.param, unconfirmed)
end)

return Magic
