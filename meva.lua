--[[
GearInfo Magic Evasion and "Magic Def. Bonus".

Magic Evasion = base + gear + traits + job point gifts + buffs + food
  base     Players have rank G magic evasion, which works like a combat
           skill: the G cap at your level (228 at 99). Source: BG Wiki
           (Resist, Magic Evasion) and LandSandBoat (charutils.cpp: "Player
           MEVA is Rank G"; data/skills.yaml for the caps). Whether Master
           Levels raise it isn't documented, so they aren't added.
  traits   Magic Evasion Bonus (BLU set spells; tiers add up).
  gifts    Magic Evasion Bonus job point gifts.

"Magic Def. Bonus" = traits + gifts + gear + buffs + food (no base)
  traits   Magic Def. Bonus (WHM, RDM, RUN main or support; BLU set spells).
           The highest one counts.
  gifts    Magic Defense Bonus job point gifts.

Neither is reported by /checkparam, so these can't be checked against the
game the way Accuracy and Evasion are. Barspells and elemental resistance
raise magic evasion against one element only and aren't included.
]]

local MEva = {}

-- rank G cap by level, 1-99 (LandSandBoat data/skills.yaml)
local G = {3,5,7,9,11,13,15,17,19,21,23,25,27,29,31,33,35,37,39,41,43,45,47,49,51,53,55,57,59,61,
    63,65,67,69,71,73,75,77,79,81,83,85,87,89,91,93,95,97,99,101,105,109,113,117,121,125,129,133,137,141,
    143,145,147,149,151,153,155,157,159,161,163,165,167,169,171,173,175,177,179,181,183,185,187,189,191,
    193,195,197,199,201,204,207,210,213,216,219,222,225,228}

function MEva.base(level)
    level = tonumber(level) or 99
    return G[math.max(1, math.min(99, level))] or 0
end

local function safe(f, ...)
    local ok, v = pcall(f, ...)
    return (ok and tonumber(v)) or 0
end

local function trait(name, spell_trait)
    local main = safe(job_trait_value, name, player.main_job, player.main_job_level)
    local sub = player.sub_job and safe(job_trait_value, name, player.sub_job, player.sub_job_level) or 0
    local blu = safe(blu_trait_value, name, spell_trait)
    return math.max(main, sub, blu)
end

-- gear: Gear_info (the summed equipment stats)
function MEva.compute(gear)
    gear = gear or {}
    local buffs = Buffs_inform or {}
    local meva = {
        base   = MEva.base(player.main_job_level),
        gear   = tonumber(gear['Magic Evasion']) or 0,
        traits = trait('magic_evasion_bonus', 'Magic Evasion'),
        jp     = safe(job_gift_value, 'Magic Evasion Bonus'),
        buffs  = tonumber(buffs['Magic Evasion']) or 0,
    }
    local before = meva.base + meva.gear + meva.traits + meva.jp + meva.buffs
    meva.food = Food and Food.apply('Magic Evasion', before, 'MEva') or 0
    meva.total = before + meva.food

    local mdb = {
        gear   = tonumber(gear['Magic Def. Bonus']) or 0,
        traits = trait('magic_defense_bonus', 'Magic Def. Bonus'),
        jp     = safe(job_gift_value, 'Magic Defense Bonus'),
        buffs  = tonumber(buffs['Magic Def. Bonus']) or 0,
    }
    local mdb_before = mdb.gear + mdb.traits + mdb.jp + mdb.buffs
    mdb.food = Food and Food.apply('Magic Def. Bonus', mdb_before, 'MDB') or 0
    mdb.total = mdb_before + mdb.food
    return {meva = meva, mdb = mdb}
end

return MEva
