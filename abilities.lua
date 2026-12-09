--[[
GearInfo job abilities, job point categories and positional bonuses.

check_buffs() calls Abilities.apply(buff, this_buff) for every buff you have;
it sets the effects of the abilities below on that buff. Abilities.character()
adds bonuses that aren't tied to a buff (always-on job point categories).

Job point category ranks come from windower.ffxi.get_player().job_points
(Windower reads them from the job point packet the server sends when you zone).

Values (BG Wiki / the game's own job point descriptions):
  Focus (MNK)          Accuracy = MNK level + 1, + Focus Effect JP (+1/rank)
  Dodge (MNK)          Evasion = MNK level + 1, + Dodge Effect JP (+2/rank)
  Mighty Strikes (WAR) Accuracy + Mighty Strikes Effect JP (+2/rank)
  Hundred Fists (MNK)  Accuracy + Hundred Fists Effect JP (+2/rank)
  Aggressor (WAR)      + Aggressor Effect JP (+1 Accuracy/rank)
  Composure (RDM)      + Composure Effect JP (+1 Accuracy/rank)
  Conspirator (THF)    Accuracy 13 + 2 per entity on the target's hate list (+15 at 1,
                       +25 at 6, +49 at 18 and up), + Conspirator Effect JP (+1/rank).
                       The hate list is estimated from actions (hatelist.lua). Another
                       THF's job points can't be seen, so they're assumed capped (20).
  Swordplay (RUN)      Accuracy/Evasion +3 on use and +3 per tick (3 s), up to
                       60 + Swordplay Effect JP (+1/rank to the cap)
  Saboteur (RDM)       Magic Accuracy + Saboteur Effect JP (+2/rank)
  Sharpshot (RNG)      Ranged Accuracy +40, + Sharpshot Effect JP (+2 Ranged Attack/rank)
  Velocity Shot (RNG)  Ranged Attack +15%, melee Attack -15%,
                       + Velocity Shot Effect JP (+2 Ranged Attack/rank)
  Innin (NIN)          Evasion -30 at the start, decaying 1 per 15 s to -10.
                       From behind: Innin Effect JP (+1 Accuracy/rank)
  Yonin (NIN)          Accuracy -30 at the start, decaying 1 per 15 s to -10.
                       In front: Yonin Effect JP (+2 Evasion/rank)
  Ambush (THF merit)   From behind: Accuracy and Ranged Accuracy +3 per merit level
  Shell / Shellra      Magic damage taken -27/256 (I), -42/256 (II), -56/256 (III),
                       -67/256 (IV), -75/256 (V)
  COR                  Ranged Accuracy Bonus JP (+1 Ranged Accuracy/rank), always on
Innin's and Yonin's own positional bonuses were never measured, so only their
job point parts are counted for position.
]]

local Abilities = {}

-- Positional bonuses for the display: {label = ..., value = ..., active = bool}
Abilities.positional = {}

local function me()
    return windower.ffxi.get_player()
end

-- Job point category rank (only on that main job).
function Abilities.jp(job, key)
    local p = me()
    if not p or p.main_job ~= job then return 0 end
    local t = p.job_points and p.job_points[job:lower()]
    return tonumber(t and t[key]) or 0
end

-- Level of a job if it's your main or support job, else nil.
local function job_level(job)
    local p = me()
    if not p then return nil end
    if p.main_job == job then return p.main_job_level end
    if p.sub_job == job then return p.sub_job_level end
    return nil
end

-- Seconds since a buff started, from its end time and base duration.
local function elapsed(buff, duration)
    if not buff.time then return 0 end
    local remaining = buff.time - os.time()
    return math.max(0, duration - remaining)
end

-- Where you stand relative to your battle target: 'front', 'behind', 'side',
-- or nil with no target. Same math as Windower's MobCompass addon: the mob's
-- facing as a heading, against the direction from the mob to you.
-- 'front' and 'behind' are the 90-degree cones straight ahead and straight
-- behind the mob.
function Abilities.position()
    local mob = windower.ffxi.get_mob_by_target('bt') or windower.ffxi.get_mob_by_target('t')
    local p = windower.ffxi.get_mob_by_target('me')
    if not mob or not p or mob.id == p.id or not mob.facing then return nil, mob end
    local angle = math.atan2(p.y - mob.y, p.x - mob.x)
    local heading = -mob.facing
    local diff = (heading - angle) % (2 * math.pi)
    if diff > math.pi then diff = diff - 2 * math.pi end
    diff = math.abs(diff)
    if diff <= math.pi / 4 then return 'front', mob end
    if diff >= 3 * math.pi / 4 then return 'behind', mob end
    return 'side', mob
end

-- Mob is attacking you (then it faces you): good evidence you're in front.
local function targeting_me(mob)
    local p = me()
    return mob and p and mob.target_index and mob.target_index == p.index
end

local SHELL = {[1] = 27, [2] = 42, [3] = 56, [4] = 67, [5] = 75}
local ROMAN = {I = 1, II = 2, III = 3, IV = 4, V = 5}

local function shell_tier(buff)
    local name = buff.full_name or buff.Last_Spell or ''
    local r = name:match('^Shellr?a? ?(%u+)$') or name:match('^Shell%a* (%u+)$')
    if r and ROMAN[r] then return ROMAN[r] end
    if name == 'Shell' or name == 'Shellra' then return 1 end
    return 5 -- cast before GearInfo saw it: assume the top tier
end

-- Called for every buff; sets this buff's effects. Values are set, not added,
-- so calling it every update is safe.
function Abilities.apply(buff, this_buff, pos, mob)
    local id = buff.id
    if id == 59 then -- Focus
        local lv = job_level('MNK')
        if lv then this_buff['Accuracy'] = lv + 1 + Abilities.jp('MNK', 'focus_effect') end
    elseif id == 60 then -- Dodge
        local lv = job_level('MNK')
        if lv then this_buff['Evasion'] = lv + 1 + Abilities.jp('MNK', 'dodge_effect') * 2 end
    elseif id == 44 then -- Mighty Strikes
        this_buff['Accuracy'] = Abilities.jp('WAR', 'mighty_strikes_effect') * 2
    elseif id == 46 then -- Hundred Fists
        this_buff['Accuracy'] = Abilities.jp('MNK', 'hundred_fists_effect') * 2
    elseif id == 58 then -- Aggressor: base set in check_buffs, add JP
        this_buff['Accuracy'] = 25 + Abilities.jp('WAR', 'aggressor_effect')
    elseif id == 419 then -- Composure
        local lv = (me() or {}).main_job_level or 99
        this_buff['Accuracy'] = math.floor(((24 * lv) + 74) / 49) + Abilities.jp('RDM', 'composure_effect')
    elseif id == 462 then -- Conspirator: scales with the target's hate list
        local n = mob and Hate and Hate.count(mob.id) or 0
        local p = me()
        local jp = (p and p.main_job == 'THF') and Abilities.jp('THF', 'conspirator_effect') or 20
        local v = n > 0 and (13 + 2 * math.min(n, 18) + jp) or 0
        this_buff['Accuracy'] = v
        Abilities.positional.consp = {label = ('Conspirator (%d on hate)'):format(n), value = v, active = n > 0}
    elseif id == 532 then -- Swordplay
        local cap = 60 + Abilities.jp('RUN', 'swordplay_effect')
        local v = math.min(cap, 3 + 3 * math.floor(elapsed(buff, 120) / 3))
        this_buff['Accuracy'] = v
        this_buff['Evasion'] = v
    elseif id == 454 then -- Saboteur
        this_buff['Magic Accuracy'] = Abilities.jp('RDM', 'saboteur_effect') * 2
    elseif id == 72 then -- Sharpshot
        this_buff['Ranged Accuracy'] = 40
        this_buff['Ranged Attack'] = Abilities.jp('RNG', 'sharpshot_effect') * 2
    elseif id == 371 then -- Velocity Shot
        this_buff['Ranged Attack perc'] = 154
        this_buff['Melee Attack perc'] = -154
        this_buff['Ranged Attack'] = Abilities.jp('RNG', 'velocity_shot_effect') * 2
    elseif id == 421 then -- Innin
        local decay = math.floor(elapsed(buff, 300) / 15)
        this_buff['Evasion'] = -math.max(10, 30 - decay)
        local bonus = Abilities.jp('NIN', 'innin_effect')
        local active = pos == 'behind'
        this_buff['Accuracy'] = active and bonus or 0
        if bonus > 0 then
            Abilities.positional.acc = {label = 'Innin (behind)', value = bonus, active = active}
        end
    elseif id == 420 then -- Yonin
        local decay = math.floor(elapsed(buff, 300) / 15)
        this_buff['Accuracy'] = -math.max(10, 30 - decay)
        local bonus = Abilities.jp('NIN', 'yonin_effect') * 2
        local active = pos == 'front' or (pos ~= 'behind' and targeting_me(mob))
        this_buff['Evasion'] = active and bonus or 0
        if bonus > 0 then
            Abilities.positional.eva = {label = 'Yonin (front)', value = bonus, active = active}
        end
    elseif id == 41 then -- Shell
        local v = SHELL[shell_tier(buff)] or 75
        this_buff['MDT'] = -(v * 100 / 256)
        this_buff['Shell'] = v * 100 / 256
    end
end

-- Bonuses that aren't tied to one of your buffs. Adds into Buffs_inform.
function Abilities.character(t, pos)
    local p = me()
    if not p then return end
    -- COR: Ranged Accuracy Bonus job points, always on
    t['Ranged Accuracy'] = t['Ranged Accuracy'] + Abilities.jp('COR', 'ranged_accuracy_bonus')
    -- THF: Ambush merit, from behind
    if p.main_job == 'THF' then
        local lv = Merits and Merits.level('ambush', 'Ambush') or 0
        if lv > 0 then
            local active = pos == 'behind'
            Abilities.positional.ambush = {label = 'Ambush (behind)', value = lv * 3, active = active}
            if active then
                t['Accuracy'] = t['Accuracy'] + lv * 3
                t['Ranged Accuracy'] = t['Ranged Accuracy'] + lv * 3
            end
        end
    end
end

return Abilities
