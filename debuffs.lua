--[[
GearInfo debuffs.

The game doesn't tell the client how strong a debuff on you is, only that you
have it, and a monster's Accuracy Down or Bio can take off any amount. So
GearInfo gets the real effect where the game does report it:

  Attack, Defense   The server sends your main-hand Attack and Defense
                    (0x061), and GearInfo lines its numbers up with them, so
                    Attack Down, Bio, Defense Down and Dia are counted
                    exactly. The off hand is scaled by the same amount.
  STR/DEX/VIT/AGI   Stat downs (and Drown, Rasp, Choke, Frost) lower the
                    stats the server sends, which GearInfo already uses.
  Accuracy, Evasion Not sent. /checkparam on yourself while the debuff is on
                    measures it; GearInfo keeps that until the debuffs change.
                    Corrections aren't saved while a debuff is on.
  Magic Acc / MAB   Not sent and not shown by /checkparam: listed as not
                    counted.
]]

local Debuffs = {list = {}, sig = '', measured = {}}

-- kind of effect: acc / eva (measured with /checkparam), att / def (from the
-- server), stat (through your stats), macc / mab (can't be measured)
local INFO = {
    [5]   = {name = 'Blindness',      acc = true},
    [156] = {name = 'Flash',          acc = true},
    [146] = {name = 'Accuracy Down',  acc = true},
    [561] = {name = 'Accuracy Down',  acc = true},
    [148] = {name = 'Evasion Down',   eva = true},
    [562] = {name = 'Evasion Down',   eva = true},
    [147] = {name = 'Attack Down',    att = true},
    [557] = {name = 'Attack Down',    att = true},
    [135] = {name = 'Bio',            att = true},
    [149] = {name = 'Defense Down',   def = true},
    [558] = {name = 'Defense Down',   def = true},
    [134] = {name = 'Dia',            def = true},
    [136] = {name = 'STR Down',       stat = true, att = true},
    [137] = {name = 'DEX Down',       stat = true, acc = true},
    [138] = {name = 'VIT Down',       stat = true, def = true},
    [139] = {name = 'AGI Down',       stat = true, eva = true},
    [133] = {name = 'Drown',          stat = true, att = true},
    [131] = {name = 'Rasp',           stat = true, acc = true},
    [130] = {name = 'Choke',          stat = true, def = true},
    [129] = {name = 'Frost',          stat = true, eva = true},
    [174] = {name = 'Magic Acc. Down', macc = true},
    [563] = {name = 'Magic Acc. Down', macc = true},
    [21]  = {name = 'Addle',          macc = true},
    [175] = {name = 'Magic Atk. Down', mab = true},
    [559] = {name = 'Magic Atk. Down', mab = true},
    [167] = {name = 'Magic Def. Down', mdb = true},
    [560] = {name = 'Magic Def. Down', mdb = true},
    [404] = {name = 'Magic Evasion Down', meva = true},
    [564] = {name = 'Magic Evasion Down', meva = true},
}
Debuffs.INFO = INFO

-- stat -> the measurements it owns
local MEASURED = {acc = {'acc', 'acc_sub'}, eva = {'eva'}, att = {'att_sub'}}

-- Called from check_buffs with GearInfo's buff list.
function Debuffs.update(buff_details)
    local list, ids, seen = {}, {}, {}
    for _, b in pairs(buff_details or {}) do
        local info = b.id and INFO[b.id]
        if info then
            ids[#ids + 1] = b.id
            if not seen[info.name] then
                seen[info.name] = true
                list[#list + 1] = info
            end
        end
    end
    table.sort(ids)
    Debuffs.sig = table.concat(ids, ',')
    -- A measurement belongs to the debuffs it was taken with: when the ones
    -- touching a stat change, that stat's measurement goes (Magic Acc. Down
    -- wearing off doesn't throw away a measured Accuracy Down).
    Debuffs.stat_sig = Debuffs.stat_sig or {}
    for stat, keys in pairs(MEASURED) do
        local s = {}
        for _, id in ipairs(ids) do
            if INFO[id][stat] then s[#s + 1] = id end
        end
        s = table.concat(s, ',')
        if s ~= Debuffs.stat_sig[stat] then
            Debuffs.stat_sig[stat] = s
            for _, k in ipairs(keys) do Debuffs.measured[k] = nil end
        end
    end
    Debuffs.list = list
end

function Debuffs.any()
    return #Debuffs.list > 0
end

-- Does a debuff GearInfo knows of affect this stat ('acc', 'att', ...)?
function Debuffs.affects(stat)
    for _, info in ipairs(Debuffs.list) do
        if info[stat] then return true end
    end
    return false
end

-- Same, from the client's live buff list. The stats packet can arrive before
-- GearInfo's own list has caught up, and this decides whether an Attack or
-- Defense reading is clean.
function Debuffs.live_affects(stat)
    if Debuffs.affects(stat) then return true end
    local me = windower.ffxi.get_player()
    for _, id in ipairs((me and me.buffs) or {}) do
        local info = INFO[id]
        if info and info[stat] then return true end
    end
    return false
end

-- /checkparam while debuffed: keep what the debuffs take off Acc / Eva (and the
-- off-hand Attack), relative to what GearInfo shows without them. Returns true
-- when it handled the message, so no correction is saved.
function Debuffs.measure(message_id, param_1, param_2, c, cal)
    if not Debuffs.any() then return false end
    local m = Debuffs.measured
    if message_id == 712 then
        m.acc = param_1 - (c.acc_main + (cal.acc or 0))
    elseif message_id == 713 and c.acc_sub > 0 then
        m.acc_sub = param_1 - (c.acc_sub + (cal.acc_sub or cal.acc or 0))
        m.att_sub = param_2 - (c.att_sub + (cal.att_sub or player.attack_offset or 0))
    elseif message_id == 715 then
        m.eva = param_1 - (c.eva + (cal.eva or 0))
        local parts = {}
        if Debuffs.affects('acc') and m.acc then parts[#parts + 1] = ('Acc %+d'):format(m.acc) end
        if Debuffs.affects('eva') then parts[#parts + 1] = ('Eva %+d'):format(m.eva) end
        log(('Debuffs measured%s. Kept until your debuffs change; no correction saved.'):format(
            #parts > 0 and (': ' .. table.concat(parts, ', ')) or ''))
    end
    return true
end

-- What the display shows for the debuffs, and the amounts added to the rows.
-- c: combat values, cal: saved corrections.
function Debuffs.view(c)
    if not Debuffs.any() then return nil end
    local names = {}
    for _, info in ipairs(Debuffs.list) do names[#names + 1] = info.name end
    local m = Debuffs.measured
    local v = {names = names, parts = {}, missing = {}, uncounted = {}}
    local function part(label, n, how)
        v.parts[#v.parts + 1] = {label = label, value = n, how = how}
    end
    if Debuffs.affects('acc') then
        if m.acc then part('Acc', m.acc, 'measured') else v.missing[#v.missing + 1] = 'Acc' end
    end
    if Debuffs.affects('att') and player.clean_attack_offset then
        part('Att', (player.attack_offset or 0) - player.clean_attack_offset, 'server')
    end
    if Debuffs.affects('eva') then
        if m.eva then part('Eva', m.eva, 'measured') else v.missing[#v.missing + 1] = 'Eva' end
    end
    if Debuffs.affects('def') and player.clean_defense_offset then
        part('Def', (player.defense_offset or 0) - player.clean_defense_offset, 'server')
    end
    if Debuffs.affects('macc') then v.uncounted[#v.uncounted + 1] = 'MAcc' end
    if Debuffs.affects('mab') then v.uncounted[#v.uncounted + 1] = 'MAB' end
    if Debuffs.affects('meva') then v.uncounted[#v.uncounted + 1] = 'MEva' end
    if Debuffs.affects('mdb') then v.uncounted[#v.uncounted + 1] = 'MDB' end
    return v
end

-- Off-hand Attack while debuffed. Main hand comes from the server; the off
-- hand is scaled by the same ratio (Attack Down and Bio are percentages)
-- unless /checkparam measured it.
function Debuffs.off_hand_attack(base_sub, att_main_clean, att_main_now)
    local m = Debuffs.measured
    if not Debuffs.affects('att') then return base_sub end
    if m.att_sub then return base_sub + m.att_sub end
    if att_main_clean and att_main_clean > 0 then
        return math.floor(base_sub * att_main_now / att_main_clean + 0.5)
    end
    return base_sub
end

return Debuffs
