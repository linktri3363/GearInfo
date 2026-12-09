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
Magic.debug = false       -- //gi debug magic

local function dbg(fmt, ...)
    if Magic.debug then
        windower.add_to_chat(207, '[GI magic] ' .. (select('#', ...) > 0 and fmt:format(...) or fmt))
    end
end
Magic.dbg = dbg

-- ---------------------------------------------------------------------------
-- Job point categories
-- The game sends your category ranks in packet 0x08D: 4-byte entries of
-- [uint16 category id][uint16, rank in the top 6 bits]. Category id =
-- job id * 0x20 + category index (IDs from LandSandBoat's job_points.yaml).
-- Ranks are saved per character, so they're known even right after a reload.
-- ---------------------------------------------------------------------------
local JP_CATEGORIES = {
    [0x063] = {job = 'WHM', stat = 'macc'},   -- Magic Accuracy Bonus, +1 per rank
    [0x085] = {job = 'BLM', stat = 'macc'},
    [0x0A3] = {job = 'RDM', stat = 'macc'},
    [0x0A5] = {job = 'RDM', stat = 'mab'},    -- Magic Atk. Bonus, +1 per rank
    [0x209] = {job = 'BLU', stat = 'macc'},
    [0x2A4] = {job = 'GEO', stat = 'mab'},
    [0x2A5] = {job = 'GEO', stat = 'macc'},
    [0x141] = {job = 'BRD', stat = 'minne'},  -- Minne Effect, Defense +1 per rank (your own songs)
    [0x143] = {job = 'BRD', stat = 'minuet'}, -- Minuet Effect, Attack +1 per rank (your own songs)
}
local JP_LABELS = {macc = 'Magic Accuracy', mab = 'Magic Atk. Bonus', minne = 'Minne Effect', minuet = 'Minuet Effect'}

-- Windower's settings library lowercases keys when it loads the file, so
-- keys are stored lowercase ("rdm_macc") to be found again after a reload.
local function jp_key(job, stat)
    return job:lower() .. '_' .. stat
end

local function jp_store()
    if not settings then return nil end
    settings.jp = settings.jp or {}
    return settings.jp
end

-- Saved rank for the current main job, or 0.
function Magic.jp_rank(stat)
    local store = jp_store()
    local job = player and player.main_job
    return (store and job and tonumber(store[jp_key(job, stat)])) or 0
end

windower.register_event('incoming chunk', function(id, data)
    if id ~= 0x08D then return end
    local store = jp_store()
    local count = math.floor((#data - 4) / 4)
    dbg('0x08D received: %d bytes, %d entries', #data, count)
    local my_job = windower.ffxi.get_player() and windower.ffxi.get_player().main_job_id
    local changed = false
    for i = 0, count - 1 do
        local pos = 4 + i * 4 + 1
        local cat = data:byte(pos) + data:byte(pos + 1) * 256
        local word = data:byte(pos + 2) + data:byte(pos + 3) * 256
        local rank = math.floor(word / 1024) % 64
        -- In debug, list every category for your current job so new ones can be mapped.
        if my_job and math.floor(cat / 0x20) == my_job and cat ~= 0 then
            dbg('  id 0x%03X (category %d): rank %d', cat, cat % 0x20, rank)
        end
        local known = JP_CATEGORIES[cat]
        if known and store and rank <= 20 then
            local key = jp_key(known.job, known.stat)
            if tonumber(store[key]) ~= rank then
                store[key] = rank
                changed = true
                dbg('  saved %s %s = %d', known.job, known.stat == 'macc' and 'MAcc' or 'MAB', rank)
            end
        end
    end
    if changed then settings:save('all') end
end)

-- The client requests job point details itself when you zone, and job
-- points can only be spent in the Mog House, so every change arrives on the
-- next zone. GearInfo only listens; it never sends the request.
windower.register_event('outgoing chunk', function(id)
    if id == 0x0C0 then dbg('client requested job point details (0x0C0)') end
end)

function Magic.print_jp()
    local store = jp_store() or {}
    local any = false
    for _, c in pairs(JP_CATEGORIES) do
        local key = jp_key(c.job, c.stat)
        if store[key] then
            any = true
            windower.add_to_chat(207, ('GearInfo JP: %s %s rank %s'):format(c.job, JP_LABELS[c.stat] or c.stat, tostring(store[key])))
        end
    end
    if not any then
        windower.add_to_chat(207, 'GearInfo JP: no job point categories seen yet. They arrive the next time you zone.')
    end
end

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
    if t:match('^%s*magic%s*$') then return 'all' end   -- augment "Magic skill +N"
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
-- The always-on part of a description (Gear_Processing's always_on_text:
-- drops text after "Set:", "Pet:", "Latent effect:", "Nighttime:" and the like).
local function own_text(desc)
    return always_on_text(desc or '')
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

-- Magic skill (and main-hand Magic Accuracy skill) from equipped gear,
-- read from item descriptions and augments.
function Magic.gear_skills(equip)
    local out = {}
    for slot, item in pairs(equip or {}) do
        if type(item) == 'table' and item.id and item.id ~= 0 then
            local s = {}
            scan(item_description(item.id), s)
            if slot == 'right_ear' then
                -- JSE earrings: "Right ear: Blue magic skill +10" and the like
                local bonus = slot_bonus_text(item_description(item.id), 'Right ear')
                if bonus ~= '' then scan(bonus, s) end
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

-- The game reports magic skill including all gear, item level weapons
-- included (unlike combat skills, where those weapons' bonuses are hidden).
-- Called whenever a skill update arrives (and at load) with the gear worn
-- at that moment.
function Magic.refresh_base(equip)
    if not (player and player.skills) then return end
    local gear = Magic.gear_skills(equip)
    for _, k in ipairs(MAGIC_KEYS) do
        if player.skills[k] then
            local new = math.max(0, player.skills[k] - (gear[k] or 0))
            if Magic.base[k] ~= new and player.skills[k] > 0 then
                dbg('skill %s: reported %d - gear %d = base %d', SHORT[k], player.skills[k], gear[k] or 0, new)
            end
            Magic.base[k] = new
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

local function job_points(job)
    if player.job_points and job and player.job_points[job:lower()] then
        return player.job_points[job:lower()].jp_spent or 0
    end
    return 0
end

-- MAB from the Magic Atk. Bonus trait (main job, support job or BLU spells;
-- the same trait doesn't stack, so the highest counts; tiers in
-- res/Job_Traits.lua) and job point gifts.
function Magic.mab_from_job()
    local job = player.main_job
    local total = math.max(
        job_trait_value('magic_attack_bonus', job, player.main_job_level),
        player.sub_job and job_trait_value('magic_attack_bonus', player.sub_job, player.sub_job_level) or 0,
        blu_trait_value('magic_attack_bonus', "'Magic Atk. Bonus'"))
    local jp = job_points(job)
    if Gifts[job] and Gifts[job]['Gifts'] then
        for threshold, gift in pairs(Gifts[job]['Gifts']) do
            if threshold <= jp then
                for name, value in pairs(gift) do
                    if name == 'Magic Attack Bonus' then total = total + value end
                end
            end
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

-- Magic accuracy for the given skill keys in the given gear. With a spell,
-- merits that only apply to that spell's element or type count too.
function Magic.compute(keys, equip, stats, spell)
    local gear = Magic.gear_skills(equip)
    local r = {
        keys = keys,
        skills = {},
        gear_macc = stats['Magic Accuracy'] or 0,
        weapon = gear.macc_skill or 0,
        buffs = (Buffs_inform and Buffs_inform['Magic Accuracy']) or 0,
        job_bonus = Magic.from_job(),
        jp = Magic.jp_rank('macc'),
        manual = manual_macc or 0,
    }
    r.merits, r.merit_parts = Merits.macc_for_spell(spell)
    -- job point categories for one kind of spell
    if spell and spell.skill == 39 then r.jp = r.jp + Abilities.jp('NIN', 'ninjutsu_accuracy_bonus') end
    if spell and (spell.skill == 40 or spell.type == 'BardSong') then r.jp = r.jp + Abilities.jp('BRD', 'song_accuracy_bonus') end
    local total = 0
    for _, key in ipairs(keys) do
        local base = Magic.base[key] or (player.skills and player.skills[key]) or 0
        local g = gear[key] or 0
        r.skills[#r.skills + 1] = {name = SHORT[key] or key, base = base, gear = g, total = base + g}
        total = total + base + g
    end
    -- food %: only the Magic Accuracy stat and main-hand Magic Accuracy skill
    -- count (not magic skill)
    r.food = Food.apply('Magic Accuracy', r.gear_macc + r.weapon + r.buffs + r.job_bonus + r.jp + r.merits, 'MAcc')
    r.total = total + r.gear_macc + r.weapon + r.buffs + r.job_bonus + r.jp + r.merits + r.manual + r.food
    return r
end

function Magic.snapshot(spell_id, unconfirmed)
    local spell = res.spells[spell_id]
    if not spell or spell.type == 'Trust' then return end
    local equip = check_equipped()
    local stats = get_equip_stats(equip)
    local snap = Magic.compute(spell_skills(spell, equip), equip, stats, spell)
    -- MAB for spells that deal magic damage: the general total plus merits
    -- for this spell's element or type.
    -- (spells with no element, like cures and buffs, don't use MAB)
    if spell.element and spell.element ~= 15 and (spell.skill == 36 or spell.skill == 39 or Merits.is_magical_blu(spell)) then
        local m = Magic.mab(stats)
        snap.mab_merits = Merits.mab_for_spell(spell)
        snap.mab = m.total + snap.mab_merits
    end
    snap.spell = spell.en
    snap.job = player.main_job
    snap.unconfirmed = unconfirmed
    Magic.last = snap
    if Magic.debug then
        local parts = {}
        for _, sk in ipairs(snap.skills) do parts[#parts + 1] = ('%s %d (base %d + gear %d)'):format(sk.name, sk.total, sk.base, sk.gear) end
        dbg('%s: %s | gear %d, weapon %d, buffs %d, job %d, jp %d, merits %d, manual %d = %d%s',
            spell.en, table.concat(parts, ', '), snap.gear_macc, snap.weapon, snap.buffs, snap.job_bonus, snap.jp, snap.merits, snap.manual,
            snap.total, unconfirmed and ' (midcast not confirmed)' or '')
        for slot, item in pairs(equip) do
            if type(item) == 'table' and item.en and item.en ~= '' then dbg('  %s: %s', slot, item.en) end
        end
    end
end

-- Live totals for the gear you have on now. MAcc needs a magic skill: it uses
-- the skill of your last spell on this job, or else your highest magic skill.
function Magic.live(equip, stats)
    local keys
    if Magic.last and Magic.last.job == player.main_job and #Magic.last.keys > 0 then
        keys = Magic.last.keys
    else
        local best, best_v = nil, 0
        for _, k in ipairs(MAGIC_KEYS) do
            local v = Magic.base[k] or (player.skills and player.skills[k]) or 0
            if v > best_v then best, best_v = k, v end
        end
        keys = best and {best} or {}
    end
    local macc = Magic.compute(keys, equip, stats)
    return {macc = macc, mab = Magic.mab(stats)}
end

-- Magic Atk. Bonus that applies to every spell.
function Magic.mab(stats)
    local mab = {
        gear = stats['Magic Atk. Bonus'] or 0,
        buffs = (Buffs_inform and Buffs_inform['Magic Atk. Bonus']) or 0,
        job_bonus = Magic.mab_from_job(),
        jp = Magic.jp_rank('mab'),
    }
    mab.food = Food.apply('Magic Atk. Bonus', mab.gear + mab.buffs + mab.job_bonus + mab.jp, 'MAB')
    mab.total = mab.gear + mab.buffs + mab.job_bonus + mab.jp + mab.food
    return mab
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
    dbg('cast complete: equip requests %d (%d since cast), confirmed %d', sent, sent - sent_at_cast, confirmed)
    Magic.snapshot(act.param, unconfirmed)
end)

return Magic
