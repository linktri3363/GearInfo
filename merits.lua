--[[
GearInfo merits.

Windower keeps your merit levels in windower.ffxi.get_player().merits (from
the merit packet the server sends at login and on zoning), so nothing is sent.
Attribute and skill merits are already in the stats and skills the server
reports, so only merits that change something else are handled here.

Values are the game's own merit descriptions (Windower resources):
  Others  Spell Interruption Rate       SIRD 2% per level (any job)
  RDM     Accuracy                      Accuracy +5
          Magic Accuracy                Magic Accuracy +5
          <Element> Magic Accuracy      Magic Accuracy +3 for spells of that element
  BLM     <Element> Magic Potency       Magic Atk. Bonus +2 for spells of that element
          Elemental Mag. Acc.           Magic Accuracy +5 for elemental magic
          Ancient Magic MAB             Magic Atk. Bonus +3 for ancient magic
  NIN     Ninjutsu Magic Accuracy       Magic Accuracy +5 for ninjutsu
          Ninjutsu Mag. Atk. Bonus      Magic Atk. Bonus +4 for ninjutsu
  SCH     Helix Magic Acc./Atk.         Magic Accuracy +3, Magic Atk. Bonus +2 for helixes
  BLU     Magical Accuracy              Magic Accuracy +2 for magical blue magic
  SAM     Store TP Effect               Store TP +2
  DNC     Haste Samba Effect            Haste Samba +1% (5% base)
  BRD     Minuet / Madrigal / Minne Effect   +1 / +1 / +2 per level on your own songs
Job merits only count on that main job.
]]

local Merits = {}

-- Windower's key for a merit, with fallbacks built from the resource name in
-- case a key is spelled differently.
local function key_variants(key, name)
    local list = {key}
    if name then
        local k = name:lower():gsub('%.', ''):gsub('[/%s%-]+', '_'):gsub('_+$', '')
        list[#list + 1] = k
    end
    return list
end

function Merits.level(key, name)
    local p = windower.ffxi.get_player()
    local m = p and p.merits
    if type(m) ~= 'table' then return 0 end
    for _, k in ipairs(key_variants(key, name)) do
        local v = tonumber(m[k])
        if v then return v end
    end
    return 0
end

local function main_job()
    local p = windower.ffxi.get_player()
    return p and p.main_job or (player and player.main_job)
end

local ELEMENTS = {[0] = 'fire', [1] = 'ice', [2] = 'wind', [3] = 'earth', [4] = 'lightning', [5] = 'water'}
local SKILL_ELEMENTAL, SKILL_NINJUTSU, SKILL_BLUE = 36, 39, 43
local ANCIENT = {
    ['Flare'] = true, ['Freeze'] = true, ['Tornado'] = true, ['Quake'] = true, ['Burst'] = true, ['Flood'] = true,
    ['Flare II'] = true, ['Freeze II'] = true, ['Tornado II'] = true, ['Quake II'] = true, ['Burst II'] = true, ['Flood II'] = true,
}

-- Magical blue magic: Windower's resources flag each spell physical or not.
-- If an older resource file has no flag, an element means magical.
function Merits.is_magical_blu(spell)
    if not spell or spell.skill ~= SKILL_BLUE then return false end
    if spell.physical ~= nil then return spell.physical == false end
    return spell.element ~= nil and spell.element ~= 15
end

local function is_helix(spell)
    return spell.en:find('helix') ~= nil
end

-- Spell Interruption Rate Down (%), any job.
function Merits.sird()
    return Merits.level('spell_interruption_rate', 'Spell Interruption Rate') * 2
end

-- Melee accuracy (RDM).
function Merits.accuracy()
    if main_job() ~= 'RDM' then return 0 end
    return Merits.level('accuracy', 'Accuracy') * 5
end

-- Magic accuracy that applies to every spell (RDM).
function Merits.macc()
    if main_job() ~= 'RDM' then return 0 end
    return Merits.level('magic_accuracy', 'Magic Accuracy') * 5
end

-- Magic accuracy from merits for one spell: the general merit plus any that
-- only apply to this spell's element or type. Returns total, list of parts.
function Merits.macc_for_spell(spell)
    local job, parts, total = main_job(), {}, 0
    local function add(name, v)
        if v ~= 0 then total = total + v; parts[#parts + 1] = {name = name, value = v} end
    end
    add('Magic Accuracy', Merits.macc())
    if not spell then return total, parts end
    local element = ELEMENTS[spell.element]
    if job == 'RDM' and element then
        add(element:gsub('^%l', string.upper) .. ' Magic Acc.',
            Merits.level(element .. '_magic_accuracy', element .. ' Magic Accuracy') * 3)
    elseif job == 'BLM' and spell.skill == SKILL_ELEMENTAL then
        add('Elemental Mag. Acc.', Merits.level('elemental_magic_magic_accuracy', 'Elemental Mag. Acc.') * 5)
    elseif job == 'NIN' and spell.skill == SKILL_NINJUTSU then
        add('Ninjutsu Mag. Acc.', Merits.level('ninjutsu_magic_accuracy', 'Ninjutsu Magic Accuracy') * 5)
    elseif job == 'SCH' and is_helix(spell) then
        add('Helix', Merits.level('helix_magic_attack', 'Helix Magic Acc./Atk.') * 3)
    elseif job == 'BLU' and Merits.is_magical_blu(spell) then
        add('Magical Accuracy', Merits.level('magical_accuracy', 'Magical Accuracy') * 2)
    end
    return total, parts
end

-- Magic Atk. Bonus from merits for one spell.
function Merits.mab_for_spell(spell)
    local job, total = main_job(), 0
    if not spell then return 0 end
    local element = ELEMENTS[spell.element]
    if job == 'BLM' then
        if element and spell.skill == SKILL_ELEMENTAL then
            total = total + Merits.level(element .. '_magic_potency', element .. ' Magic Potency') * 2
        end
        if ANCIENT[spell.en] then
            total = total + Merits.level('ancient_magic_magic_attack_bonus', 'Ancient Magic MAB') * 3
        end
    elseif job == 'NIN' and spell.skill == SKILL_NINJUTSU then
        total = total + Merits.level('ninjutsu_magic_attack_bonus', 'Ninjutsu Mag. Atk. Bonus') * 4
    elseif job == 'SCH' and is_helix(spell) then
        total = total + Merits.level('helix_magic_attack', 'Helix Magic Acc./Atk.') * 2
    end
    return total
end

-- Store TP (SAM).
function Merits.store_tp()
    if main_job() ~= 'SAM' then return 0 end
    return Merits.level('store_tp_effect', 'Store TP Effect') * 2
end

-- Your own Haste Samba, in 1/1024ths: 5% + 1% per merit level (main DNC).
function Merits.haste_samba_self()
    return math.floor((5 + Merits.level('haste_samba_effect', 'Haste Samba Effect')) / 100 * 1024)
end

-- Bonus your own songs get from your merits (BRD main).
function Merits.song(name)
    if main_job() ~= 'BRD' then return 0 end
    local n = name:lower()
    if n:find('minuet') then return Merits.level('minuet_effect', 'Minuet Effect') end
    if n:find('madrigal') then return Merits.level('madrigal_effect', 'Madrigal Effect') end
    if n:find('minne') then return Merits.level('minne_effect', 'Minne Effect') * 2 end
    return 0
end

-- //gi merits
function Merits.print()
    local job = main_job() or '?'
    local function say(s) windower.add_to_chat(207, 'GearInfo merits: ' .. s) end
    local p = windower.ffxi.get_player()
    if not (p and type(p.merits) == 'table') then
        say('Windower has no merit data yet. Zone once and try again.')
        return
    end
    say(('Spell Interruption Rate: level %d -> SIRD %d%%'):format(Merits.level('spell_interruption_rate', 'Spell Interruption Rate'), Merits.sird()))
    local lines = {
        RDM = {{'accuracy', 'Accuracy', 'Accuracy +5'}, {'magic_accuracy', 'Magic Accuracy', 'Magic Acc. +5'},
               {'fire_magic_accuracy', 'Fire Magic Accuracy', 'Fire MAcc +3'}, {'ice_magic_accuracy', 'Ice Magic Accuracy', 'Ice MAcc +3'},
               {'wind_magic_accuracy', 'Wind Magic Accuracy', 'Wind MAcc +3'}, {'earth_magic_accuracy', 'Earth Magic Accuracy', 'Earth MAcc +3'},
               {'lightning_magic_accuracy', 'Lightning Magic Accuracy', 'Lightning MAcc +3'}, {'water_magic_accuracy', 'Water Magic Accuracy', 'Water MAcc +3'}},
        BLM = {{'elemental_magic_magic_accuracy', 'Elemental Mag. Acc.', 'Elemental MAcc +5'}, {'ancient_magic_magic_attack_bonus', 'Ancient Magic MAB', 'Ancient Magic MAB +3'},
               {'fire_magic_potency', 'Fire Magic Potency', 'Fire MAB +2'}, {'ice_magic_potency', 'Ice Magic Potency', 'Ice MAB +2'},
               {'wind_magic_potency', 'Wind Magic Potency', 'Wind MAB +2'}, {'earth_magic_potency', 'Earth Magic Potency', 'Earth MAB +2'},
               {'lightning_magic_potency', 'Lightning Magic Potency', 'Lightning MAB +2'}, {'water_magic_potency', 'Water Magic Potency', 'Water MAB +2'}},
        NIN = {{'ninjutsu_magic_accuracy', 'Ninjutsu Magic Accuracy', 'Ninjutsu MAcc +5'}, {'ninjutsu_magic_attack_bonus', 'Ninjutsu Mag. Atk. Bonus', 'Ninjutsu MAB +4'}},
        SCH = {{'helix_magic_attack', 'Helix Magic Acc./Atk.', 'Helix MAcc +3 / MAB +2'}},
        BLU = {{'magical_accuracy', 'Magical Accuracy', 'Magical BLU MAcc +2'}},
        SAM = {{'store_tp_effect', 'Store TP Effect', 'Store TP +2'}},
        DNC = {{'haste_samba_effect', 'Haste Samba Effect', 'Haste Samba +1%'}},
        BRD = {{'minuet_effect', 'Minuet Effect', 'Attack +1'}, {'madrigal_effect', 'Madrigal Effect', 'Accuracy +1'}, {'minne_effect', 'Minne Effect', 'Defense +2'}},
    }
    if not lines[job] then
        say(job .. ' has no job merits that change what GearInfo shows.')
        return
    end
    for _, l in ipairs(lines[job]) do
        local lv = Merits.level(l[1], l[2])
        say(('%s %s: level %d (%s each)'):format(job, l[2], lv, l[3]))
    end
end

return Merits
