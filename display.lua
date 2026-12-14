--[[
    GearInfo display, styled after EnemyBar2 / SkillchainsPlus.

    One movable panel:
      header  - "GearInfo", your job, and whether GearSwap updates are on
      bar     - total haste toward the 80% cap (EnemyBar2 bar textures)
      rows    - two aligned columns: section labels and their values

    Text is bold with a dark stroke and no background box.
    //gi move toggles drag mode; //gi font / size / width restyle it.
]]

local texts  = require('texts')
local images = require('images')

local Display = {}

-- ---------------------------------------------------------------------------
-- Palette (matches SkillchainsPlus)
-- ---------------------------------------------------------------------------
local STROKE = {width = 2, alpha = 180, red = 50, green = 50, blue = 50}

local COL = {
    header = {200, 220, 255},
    text   = {235, 235, 235},
    dim    = {150, 150, 160},
    good   = {80, 255, 128},   -- at cap / nothing needed
    warn   = {255, 215, 0},    -- below cap / still needed
    bad    = {255, 90, 90},    -- over cap (wasted)
    ranged = {140, 220, 140},
}

-- Section label colours
local SEC = {
    Haste   = {255, 120, 120},
    TP      = {255, 215, 0},
    Ranged  = {140, 220, 140},
    DW      = {120, 170, 255},
    MA      = {250, 156, 247},
    STP     = {255, 170, 80},
    DT      = {190, 140, 255},
    ['Damage Taken'] = {190, 140, 255},
    Acc     = {255, 235, 150},
    Att     = {255, 235, 150},
    Defense = {255, 235, 150},
    SIRD    = {190, 140, 255},
    Food    = {255, 200, 120},
    Debuffs = {255, 110, 110},
    Magic   = {150, 200, 255},
    MAcc    = {150, 200, 255},
    MAB     = {150, 200, 255},
    MEva    = {255, 235, 150},
    ['Last Cast'] = {150, 200, 255},
    Cast    = {150, 200, 255},
}

local function cs(rgb, s)
    return ('\\cs(%d,%d,%d)%s\\cr'):format(rgb[1], rgb[2], rgb[3], tostring(s))
end
Display.cs = cs
Display.COL = COL

local SEP = cs(COL.dim, '  ·  ')
local INDENT = '   '

-- ---------------------------------------------------------------------------
-- Construction
-- ---------------------------------------------------------------------------
local function new_text(style, scale)
    return texts.new('', {
        pos   = {x = 0, y = 0},
        text  = {size = math.floor(style.font_size * (scale or 1) + 0.5), font = style.font,
                 red = 235, green = 235, blue = 235, stroke = STROKE},
        flags = {bold = true, draggable = false, italic = false},
        bg    = {visible = false},
    })
end

local function new_image(file, w, h, rgb, alpha)
    return images.new({
        pos        = {x = 0, y = 0},
        visible    = false,
        color      = {alpha = alpha or 255, red = rgb[1], green = rgb[2], blue = rgb[3]},
        size       = {width = w, height = h},
        texture    = {path = windower.addon_path .. 'images/' .. file, fit = true},
        repeatable = {x = 1, y = 1},
        draggable  = false,
    })
end

function Display:destroy()
    for _, e in ipairs(self.elements or {}) do
        if e.destroy then e:destroy() end
    end
    self.elements = {}
    self.header = nil
end

function Display:init(settings)
    self:destroy()
    self.settings = settings
    self:clamp()
    local st = settings.style
    self.style  = st
    self.bar_w  = st.bar_width
    self.bar_h  = st.font_size + 6
    self.line_h = st.font_size + 8

    self.header   = new_text(st, 1)
    self.bar_bg   = new_image('bg_body.png', self.bar_w, self.bar_h, {0, 0, 0}, 170)
    self.bar_fg   = new_image('fg_body.png', self.bar_w, self.bar_h, COL.warn, 220)
    self.bar_text = new_text(st, 0.9)
    self.labels   = new_text(st, 0.95)
    self.values   = new_text(st, 0.95)

    self.elements = {self.header, self.bar_bg, self.bar_fg, self.bar_text, self.labels, self.values}
end

function Display:hide()
    for _, e in ipairs(self.elements or {}) do e:hide() end
end

-- ---------------------------------------------------------------------------
-- Formatting helpers
-- ---------------------------------------------------------------------------
-- Haste is tracked in 1/1024ths.
local function pct(v) return ('%.1f%%'):format((v or 0) / 1024 * 100) end

-- Colour a haste value against its cap: over = red, at = green, under = white.
local function haste_cs(v, cap)
    if v > cap then return cs(COL.bad, pct(v)) end
    if v == cap then return cs(COL.good, pct(v)) end
    return cs(COL.text, pct(v))
end

-- Damage taken: value is negative (e.g. -50). cap is the most negative allowed.
local function dt_cs(v, cap)
    -- Shown as a reduction: gear's "Damage taken -5%" reads as 5%. Green at or
    -- past the cap (going over is often deliberate), red only when the total
    -- is negative, i.e. your gear makes you take more damage.
    local reduction, cap_r = -v, -cap
    local rgb = COL.text
    if reduction < 0 then rgb = COL.bad elseif reduction >= cap_r then rgb = COL.good end
    return cs(rgb, ('%d%%'):format(reduction))
end

-- "need 11" / "capped" / "over 4" for DW and MA
local function need_cs(need)
    if need > 0 then return cs(COL.warn, 'need ' .. need) end
    if need == 0 then return cs(COL.good, 'capped') end
    return cs(COL.bad, 'over ' .. -need)
end

local function hits(n) return ('%.1f'):format(n) end

-- ---------------------------------------------------------------------------
-- Render
-- ---------------------------------------------------------------------------
--[[ view = {
    job, update_gs,
    haste = {gear, magic, ja, total},           -- 1/1024ths
    tp = {melee, range, wstp},
    dw = {value, need}, ma = {value, need},
    stp, dt = {dt, pdt, pdt_cap, mdt, mdt_cap, bdt},
    acc = {main, sub, range}, att = {main, sub, range},
    eva, def,
    show = {header, haste, tp, dw, ma, stp, dt, acc, att, eva, def},
} ]]
function Display:render(view)
    if not self.header then return end
    local pos = self.settings.display.pos
    local x, y = pos.x, pos.y
    local show = view.show or {}
    local any = false

    -- Header
    if show.header then
        local gs = view.update_gs and cs(COL.good, 'GS') or cs(COL.bad, 'GS off')
        self.header:text(('%s  %s   %s'):format(cs(COL.header, 'GearInfo'), cs(COL.dim, view.job or ''), gs))
        self.header:pos(x, y)
        self.header:show()
        y = y + self.line_h
        any = true
    else
        self.header:hide()
    end

    -- Total haste bar
    if show.haste and view.haste then
        local cap = 820
        local total = view.haste.total
        local frac = math.max(0, math.min(1, total / cap))
        local rgb = total >= cap and COL.good or COL.warn
        self.bar_bg:pos(x, y)
        self.bar_fg:pos(x, y)
        self.bar_fg:color(rgb[1], rgb[2], rgb[3])
        self.bar_fg:width(math.max(1, math.floor(frac * self.bar_w)))
        self.bar_bg:show()
        if frac > 0 then self.bar_fg:show() else self.bar_fg:hide() end
        if total >= cap then
            self.bar_text:text('Haste  capped')
        else
            self.bar_text:text(('Haste  %s / 80%%'):format(pct(total)))
        end
        self.bar_text:color(255, 255, 255)
        self.bar_text:pos(x + 4, y + math.floor((self.bar_h - self.style.font_size * 1.3) / 2))
        self.bar_text:show()
        y = y + self.bar_h + 4
        any = true
    else
        self.bar_bg:hide(); self.bar_fg:hide(); self.bar_text:hide()
    end

    -- Rows: label column + value column
    local L, V = {}, {}
    local function row(section, value)
        L[#L + 1] = cs(SEC[section] or COL.header, section)
        V[#V + 1] = value
    end
    -- Indented sub-row under the section above it
    local function sub(section, name, value)
        L[#L + 1] = cs(SEC[section] or COL.header, INDENT .. name)
        V[#V + 1] = value
    end

    if show.haste and view.haste then
        local h = view.haste
        sub('Haste', 'Gear', haste_cs(h.gear, 256))
        sub('Haste', 'Magic', haste_cs(h.magic, 448))
        sub('Haste', 'JA', haste_cs(h.ja, 256))
    end

    if show.tp and view.tp then
        local t = view.tp
        if t.melee > 0 then
            local v = cs(COL.text, t.melee) .. cs(COL.dim, '/hit') .. SEP
                   .. cs(COL.text, hits(math.ceil(10000 / t.melee) / 10)) .. cs(COL.dim, ' hits')
            if t.wstp > 0 then
                v = v .. SEP .. cs(COL.text, hits(math.ceil((10000 - t.wstp * 10) / t.melee) / 10)) .. cs(COL.dim, ' after WS')
            end
            row('TP', v)
        end
        if t.range > 0 then
            row('Ranged', cs(COL.text, t.range) .. cs(COL.dim, '/shot') .. SEP
                .. cs(COL.text, hits(math.ceil(10000 / t.range) / 10)) .. cs(COL.dim, ' shots'))
        end
    end

    if show.stp and view.stp then
        local s = view.stp
        if type(s) == 'table' then
            row('STP', cs(COL.good, s.total))
            local function part(name, n)
                n = tonumber(n) or 0
                if n ~= 0 then sub('STP', '+ ' .. name, cs(COL.text, ('%+d'):format(n))) end
            end
            part('Gear', s.gear)
            part('Traits', s.traits)
            part('Merits', s.merits)
            part('JP', s.jp)
            part('Buffs', s.buffs)
            part('Food', s.food or 0)
        else
            row('STP', cs(COL.text, s))
        end
    end

    if show.dw and view.dw then
        -- needed = gear DW required after traits (what GearSwap receives)
        local d = view.dw
        local short = math.max(0, d.needed) - d.gear
        local rgb = short > 0 and COL.warn or short == 0 and COL.good or COL.bad
        local v = cs(COL.dim, 'Gear ') .. cs(rgb, d.gear) .. cs(COL.dim, ' / ') .. cs(COL.text, math.max(0, d.needed))
        row('DW', v .. SEP .. cs(COL.dim, 'Traits ') .. cs(COL.text, d.traits))
    end

    if show.ma and view.ma then
        row('MA', cs(COL.text, view.ma.value) .. SEP .. need_cs(view.ma.need))
    end

    if show.dt and view.dt then
        local d = view.dt
        row('Damage Taken', '')
        sub('DT', 'DT', dt_cs(d.dt, -50))
        sub('DT', 'PDT', dt_cs(d.pdt, d.pdt_cap))
        sub('DT', 'MDT', dt_cs(d.mdt, d.mdt_cap))
        if (d.shell or 0) > 0 then
            sub('DT', '   + Shell', cs(COL.text, ('%d%%'):format(math.floor(d.shell + 0.5))))
        end
        sub('DT', 'BDT', dt_cs(d.bdt, -50))
    end

    if show.acc and view.acc then
        local a = view.acc
        local v = cs(COL.text, a.main)
        if a.sub > 0 then v = v .. cs(COL.dim, ' / ') .. cs(COL.text, a.sub) end
        if a.range > 0 then v = v .. SEP .. cs(COL.dim, 'Ranged ') .. cs(COL.ranged, a.range) end
        row('Acc', v)
        local pz = view.positional or {}
        for _, key in ipairs({'consp', 'acc', 'ambush'}) do
            local b = pz[key]
            if b then
                sub('Acc', '+ ' .. b.label, cs(b.active and COL.good or COL.dim, ('%+d'):format(b.value) .. (b.active and '' or '  (not counted)')))
            end
        end
    end

    if show.att and view.att then
        local a = view.att
        local v = cs(COL.text, a.main)
        if a.sub > 0 then v = v .. cs(COL.dim, ' / ') .. cs(COL.text, a.sub) end
        if a.range > 0 then v = v .. SEP .. cs(COL.dim, 'Ranged ') .. cs(COL.ranged, a.range) end
        row('Att', v)
    end

    if show.magic and view.magic then
        local function plus(section, name, n)
            n = tonumber(n) or 0
            if n ~= 0 then sub(section, '+ ' .. name, cs(COL.text, ('%+d'):format(n))) end
        end
        local m = view.magic.macc
        local skill = {}
        for _, sk in ipairs(m.skills) do skill[#skill + 1] = cs(COL.dim, sk.name .. ' ') .. cs(COL.text, sk.total) end
        local v = cs(COL.good, m.total)
        if #skill > 0 then v = v .. SEP .. table.concat(skill, SEP) end
        row('MAcc', v)
        plus('MAcc', 'Gear', m.gear_macc)
        plus('MAcc', 'Weapon', m.weapon)
        plus('MAcc', 'Buffs', m.buffs)
        plus('MAcc', 'Job', m.job_bonus)
        plus('MAcc', 'JP', m.jp)
        plus('MAcc', 'Merits', m.merits or 0)
        plus('MAcc', 'Food', m.food or 0)
        plus('MAcc', 'Manual', m.manual)

        local b = view.magic.mab
        row('MAB', cs(COL.good, b.total))
        plus('MAB', 'Gear', b.gear)
        plus('MAB', 'Buffs', b.buffs)
        plus('MAB', 'Job', b.job_bonus)
        plus('MAB', 'JP', b.jp)
        plus('MAB', 'Food', b.food or 0)
    end

    if show.cast and view.cast then
        local c = view.cast
        local title = cs(COL.text, c.spell)
        if c.unconfirmed then title = title .. SEP .. cs(COL.warn, 'midcast gear not on yet') end
        row('Last Cast', title)
        local detail = view.cast_detail
        for _, sk in ipairs(c.skills) do
            local v = cs(COL.text, sk.total)
            if detail and sk.gear ~= 0 then
                v = v .. cs(COL.dim, (' (%d + %d gear)'):format(sk.base, sk.gear))
            end
            sub('Cast', sk.name, v)
        end
        local function plus(name, n)
            n = tonumber(n) or 0
            if detail and n ~= 0 then sub('Cast', name, cs(COL.text, ('%+d'):format(n))) end
        end
        plus('Gear MAcc', c.gear_macc)
        plus('Weapon', c.weapon)
        plus('Buffs', c.buffs)
        plus('Job', c.job_bonus)
        plus('JP', c.jp or 0)
        plus('Food', c.food or 0)
        for _, mp in ipairs(c.merit_parts or {}) do plus('Merit: ' .. mp.name, mp.value) end
        plus('Manual', c.manual)
        sub('Cast', detail and 'Total' or 'MAcc', cs(COL.good, c.total))
        if c.mab then
            local v = cs(COL.good, c.mab)
            if detail and (c.mab_merits or 0) ~= 0 then v = v .. cs(COL.dim, (' (%+d merits)'):format(c.mab_merits)) end
            sub('Cast', 'MAB', v)
        end
    end

    if (show.eva and view.eva) or (show.def and view.def) then
        local parts = {}
        if show.eva and view.eva then parts[#parts + 1] = cs(COL.dim, 'Eva ') .. cs(COL.text, view.eva) end
        if show.def and view.def then parts[#parts + 1] = cs(COL.dim, 'Def ') .. cs(COL.text, view.def) end
        row('Defense', table.concat(parts, SEP))
        local b = (view.positional or {}).eva
        if b and show.eva then
            sub('Defense', '+ ' .. b.label, cs(b.active and COL.good or COL.dim, ('%+d Eva'):format(b.value) .. (b.active and '' or '  (not counted)')))
        end
    end

    -- Magic Evasion and "Magic Def. Bonus" (not reported by /checkparam)
    if show.meva and view.meva then
        local function plus(section, name, n)
            n = tonumber(n) or 0
            if n ~= 0 then sub(section, '+ ' .. name, cs(COL.text, ('%+d'):format(n))) end
        end
        local e, d = view.meva.meva, view.meva.mdb
        row('MEva', cs(COL.text, e.total) .. SEP .. cs(COL.dim, 'MDB ') .. cs(COL.text, d.total))
        sub('MEva', 'Base', cs(COL.text, e.base))
        plus('MEva', 'Gear', e.gear)
        plus('MEva', 'Traits', e.traits)
        plus('MEva', 'JP', e.jp)
        plus('MEva', 'Buffs', e.buffs)
        plus('MEva', 'Food', e.food)
        local parts = {}
        for _, pr in ipairs({{'Gear', d.gear}, {'Traits', d.traits}, {'JP', d.jp}, {'Buffs', d.buffs}, {'Food', d.food}}) do
            if (tonumber(pr[2]) or 0) ~= 0 then parts[#parts + 1] = cs(COL.dim, pr[1] .. ' ') .. cs(COL.text, ('%+d'):format(pr[2])) end
        end
        if #parts > 0 then sub('MEva', 'MDB', table.concat(parts, SEP)) end
    end

    -- Debuffs on you and what they take off the rows above (already
    -- included). Acc / Eva need a /checkparam to measure; MAcc / MAB can't be.
    if show.debuffs and view.debuffs then
        local d = view.debuffs
        row('Debuffs', cs(COL.bad, table.concat(d.names, ', ')))
        local parts = {}
        for _, pt in ipairs(d.parts) do
            parts[#parts + 1] = cs(COL.dim, pt.label .. ' ') .. cs(COL.text, ('%+d'):format(pt.value))
        end
        if #parts > 0 then sub('Debuffs', '', table.concat(parts, SEP)) end
        if #d.missing > 0 then
            sub('Debuffs', '', cs(COL.warn, table.concat(d.missing, ', ') .. ' ?') .. cs(COL.dim, '  /checkparam to measure'))
        end
        if #d.uncounted > 0 then
            sub('Debuffs', '', cs(COL.dim, table.concat(d.uncounted, ', ') .. ' not counted'))
        end
    end

    -- Food: what you ate and what it adds to the rows above (Accuracy etc.
    -- already include it).
    if show.food and view.food and (view.food.name or view.food.unknown) then
        local f = view.food
        if f.name then
            row('Food', cs(COL.text, f.name))
            local parts = {}
            for _, k in ipairs({'Acc', 'Att', 'RAcc', 'RAtt', 'Eva', 'MAcc', 'MAB', 'MEva', 'MDB'}) do
                local v = f.applied and f.applied[k]
                if v and v ~= 0 then parts[#parts + 1] = cs(COL.dim, k .. ' ') .. cs(COL.text, ('%+d'):format(v)) end
            end
            if #parts > 0 then sub('Food', '', table.concat(parts, SEP)) end
        else
            row('Food', cs(COL.warn, 'unknown') .. cs(COL.dim, '  //gi food <name>'))
        end
    end

    -- Spell Interruption Rate Down from gear and merits. 102% or more means
    -- physical hits can't interrupt you.
    if show.sird and view.sird then
        local s = view.sird
        if type(s) ~= 'table' then s = {total = s, gear = s, merits = 0} end
        row('SIRD', cs(s.total >= 102 and COL.good or (s.total < 0 and COL.bad or COL.text), s.total .. '%'))
        if s.merits ~= 0 then
            sub('SIRD', '+ Gear', cs(COL.text, s.gear .. '%'))
            sub('SIRD', '+ Merits', cs(COL.text, s.merits .. '%'))
        end
    end

    if #L > 0 then
        -- Value column sits past the longest label (labels that are headings
        -- with no value, like "Damage Taken", don't count).
        local widest = 7
        for i = 1, #L do
            if V[i] ~= '' then
                local plain = L[i]:gsub('\\cs%(%d+,%d+,%d+%)', ''):gsub('\\cr', '')
                widest = math.max(widest, #plain)
            end
        end
        self.label_chars = widest
        self.labels:text(table.concat(L, '\n'))
        self.values:text(table.concat(V, '\n'))
        self.labels:pos(x, y)
        self.values:pos(x + math.floor(self.style.font_size * (self.label_chars * 0.62 + 1.6)), y)
        self.labels:show()
        self.values:show()
        any = true
    else
        self.labels:hide()
        self.values:hide()
    end

    self.empty = not any
end

-- ---------------------------------------------------------------------------
-- Move mode
-- ---------------------------------------------------------------------------
function Display:demo()
    self:render({
        job = 'WAR/SAM', update_gs = true,
        haste = {gear = 256, magic = 307, ja = 0, total = 563},
        tp = {melee = 76, range = 0, wstp = 0},
        dw = {gear = 11, needed = 11, traits = 25}, ma = {value = 0, need = 0},
        stp = {total = 45, gear = 30, traits = 15, merits = 0, jp = 0, buffs = 0},
        dt = {dt = -38, pdt = -50, pdt_cap = -50, mdt = -38, mdt_cap = -50, bdt = -38},
        acc = {main = 1320, sub = 1290, range = 0}, att = {main = 1450, sub = 1400, range = 0},
        eva = 1100, def = 1350, sird = {total = 25, gear = 15, merits = 10},
        magic = {macc = {total = 1180, skills = {{name = 'Enfeebling', total = 572}}, gear_macc = 312, weapon = 228, buffs = 0, job_bonus = 70, jp = 20, merits = 25, manual = 0},
                 mab = {total = 192, gear = 164, buffs = 0, job_bonus = 28, jp = 0}},
        cast = {spell = 'Frazzle III', skills = {{name = 'Enfeebling', base = 500, gear = 72, total = 572}},
                gear_macc = 312, weapon = 228, buffs = 0, job_bonus = 70, jp = 20, merits = 25, manual = 0, total = 1182},
        show = {header = true, haste = true, tp = true, dw = true, stp = true, dt = true,
                acc = true, att = true, eva = true, def = true, sird = true, magic = true, cast = true},
    })
end

function Display:hit(x, y)
    for _, e in ipairs(self.elements or {}) do
        if e:visible() and e:hover(x, y) then return true end
    end
    return false
end

-- Keep the display's corner on screen (at least 40 px of it visible).
function Display:clamp()
    local pos = self.settings.display.pos
    local ok, ws = pcall(windower.get_windower_settings)
    local w = ok and ws and (ws.ui_x_res or ws.x_res) or 1920
    local h = ok and ws and (ws.ui_y_res or ws.y_res) or 1080
    pos.x = math.max(0, math.min(tonumber(pos.x) or 300, w - 40))
    pos.y = math.max(0, math.min(tonumber(pos.y) or 300, h - 40))
end

function Display:move(dx, dy)
    local pos = self.settings.display.pos
    pos.x, pos.y = pos.x + dx, pos.y + dy
    self:clamp()
    self:demo()
end

return Display
