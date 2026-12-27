--[[
GearInfo gear database export (added by Linktri, Dec 2026).

Writes every piece of gear the character owns to one JSON file, so GearSwap
sets can be built and checked by calculation:
  * every bag the client knows about (Inventory, Mog Safe/Safe 2, Storage,
    Locker, Satchel, Sack, Case, Wardrobes 1-8, ...)
  * every item stored on a storage slip (stored items carry no augments)
  * per item: name, jobs, level / item level / superior level, slots, races,
    Rare/Ex and the other flags, weapon type/skill/damage/delay, the full
    description text, decoded augments, augment path and rank, and the stats
    GearInfo itself parses (base, augments, rank) for convenience

Default file: <Windower>/addons/GearSwap/data/gear_db/<Character>.json
(the GearSwap repo, so the file can be pushed with GitHub Desktop).

Runs automatically (on by default) after login/load, after zoning, and a few
seconds after the bags change, and only rewrites the file when something in
it actually changed. Work is spread over several frames so the game doesn't
hitch. Read only: nothing is sent to the server.

Commands:
  //gi export          export now
  //gi export auto     toggle automatic export (on/off also accepted)
  //gi export path     show where the file goes
]]

local Export = {}

local EXPORT_VERSION = 1
local DEBOUNCE_SECONDS = 8      -- wait after the last bag change before exporting
local ZONE_DELAY_SECONDS = 20   -- bags reload after zoning; give them time

local slips_ok, slips = pcall(require, 'slips')
if not slips_ok then slips = nil end

local generation = 0
local running = false
local pending_reason = nil

-------------------------------------------------------------------------------
-- small helpers
-------------------------------------------------------------------------------
local function sorted_keys(t)
	local keys = {}
	for k in pairs(t) do keys[#keys + 1] = k end
	table.sort(keys, function(a, b)
		local ta, tb = type(a), type(b)
		if ta == tb then return a < b end
		return ta == 'number'
	end)
	return keys
end

-- Windower sets (S{}) keep their members as keys.
local function set_members(s)
	local out = {}
	if type(s) ~= 'table' then return out end
	for k, v in pairs(s) do
		if v == true then out[#out + 1] = k elseif type(k) == 'number' and v ~= nil and type(v) ~= 'boolean' then out[#out + 1] = v end
	end
	table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
	return out
end

local function is_array(t)
	local n = 0
	for k in pairs(t) do
		if type(k) ~= 'number' or k < 1 or k % 1 ~= 0 then return false end
		n = n + 1
	end
	for i = 1, n do if t[i] == nil then return false end end
	return true, n
end

local escapes = { ['"'] = '\\"', ['\\'] = '\\\\', ['\b'] = '\\b', ['\f'] = '\\f', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t' }
local function json_string(s)
	s = tostring(s)
	return '"' .. s:gsub('[%c"\\]', function(c)
		return escapes[c] or string.format('\\u%04x', c:byte())
	end) .. '"'
end

local function to_json(v, indent, depth)
	indent = indent or ''
	depth = depth or 0
	local tv = type(v)
	if tv == 'nil' then return 'null'
	elseif tv == 'boolean' then return v and 'true' or 'false'
	elseif tv == 'number' then
		if v ~= v or v == math.huge or v == -math.huge then return 'null' end
		if v % 1 == 0 then return string.format('%d', v) end
		return string.format('%.6g', v)
	elseif tv == 'string' then return json_string(v)
	elseif tv == 'table' then
		if depth > 12 then return 'null' end
		local arr, n = is_array(v)
		local inner = indent .. '  '
		local parts = {}
		if arr then
			if n == 0 then return '[]' end
			local simple = true
			for i = 1, n do if type(v[i]) == 'table' then simple = false break end end
			for i = 1, n do parts[#parts + 1] = to_json(v[i], inner, depth + 1) end
			if simple then return '[' .. table.concat(parts, ', ') .. ']' end
			return '[\n' .. inner .. table.concat(parts, ',\n' .. inner) .. '\n' .. indent .. ']'
		end
		for _, k in ipairs(sorted_keys(v)) do
			local val = v[k]
			if type(val) ~= 'function' and type(val) ~= 'userdata' then
				parts[#parts + 1] = json_string(k) .. ': ' .. to_json(val, inner, depth + 1)
			end
		end
		if #parts == 0 then return '{}' end
		return '{\n' .. inner .. table.concat(parts, ',\n' .. inner) .. '\n' .. indent .. '}'
	end
	return 'null'
end

-- Only plain values from decoded extdata (no raw bytes or functions).
local function clean_ext(ext)
	if type(ext) ~= 'table' then return nil end
	local out = {}
	for k, v in pairs(ext) do
		local tv = type(v)
		if k ~= 'raw' and k ~= 'extdata' then
			if tv == 'number' or tv == 'boolean' then out[k] = v
			elseif tv == 'string' then
				if not v:find('[%z\1-\8\11\12\14-\31]') then out[k] = v end
			elseif tv == 'table' and k == 'augments' then
				local augs = {}
				for _, a in ipairs(v) do
					if type(a) == 'string' and a ~= 'none' and a ~= '' then augs[#augs + 1] = a end
				end
				if #augs > 0 then out.augments = augs end
			end
		end
	end
	return next(out) and out or nil
end

local function names(list_of_ids, resource, field)
	local out = {}
	for _, id in ipairs(list_of_ids) do
		local r = resource[id]
		out[#out + 1] = r and (r[field] or r.en or r.english) or tostring(id)
	end
	return out
end

-------------------------------------------------------------------------------
-- static item data (cached per item id: it never changes)
-------------------------------------------------------------------------------
local static_cache = {}

local function static_item(id)
	if static_cache[id] ~= nil then return static_cache[id] end
	local r = res.items[id]
	if not r or not (r.category == 'Weapon' or r.category == 'Armor') then
		static_cache[id] = false
		return false
	end
	local job_ids = set_members(r.jobs)
	local slot_ids = set_members(r.slots)
	local race_ids = set_members(r.races)
	local flags = set_members(r.flags)
	local flag_set = {}
	for _, f in ipairs(flags) do flag_set[f] = true end

	local desc = res.item_descriptions[id] and res.item_descriptions[id].en or ''
	local s = {
		id = id,
		name = r.en,
		long_name = r.enl,
		category = r.category,
		type = r.type,
		level = r.level,
		item_level = r.item_level,
		superior_level = r.superior_level,
		jobs = names(job_ids, res.jobs, 'ens'),
		slots = names(slot_ids, res.slots, 'en'),
		races = names(race_ids, res.races, 'en'),
		flags = flags,
		rare = flag_set['Rare'] or false,
		exclusive = flag_set['Exclusive'] or false,
		stack = r.stack,
		description = desc,
	}
	if r.category == 'Weapon' then
		s.skill = r.skill and res.skills[r.skill] and res.skills[r.skill].en or r.skill
		s.damage = r.damage
		s.delay = r.delay
	end
	if r.shield_size then s.shield_size = r.shield_size end
	-- GearInfo's own parse of the always-on part of the description
	local ok, parsed = pcall(desypher_description, desc, r)
	if ok and type(parsed) == 'table' and next(parsed) then s.gearinfo_stats = parsed end
	local rset = Set_bonus_by_item_id and Set_bonus_by_item_id[id]
	if rset then s.set_id = rset['set id'] end
	s.has_rank_table = Rank_Augments and (Rank_Augments[(r.enl or r.en or ''):lower()] or Rank_Augments[(r.en or ''):lower()]) and true or false
	static_cache[id] = s
	return s
end

-------------------------------------------------------------------------------
-- one owned item (static data + this copy's augments, rank, bag)
-------------------------------------------------------------------------------
local function owned_record(item, bag_name, slot_index)
	local s = static_item(item.id)
	if not s then return nil end
	-- per-copy fields only; the static data is merged in when it's written
	-- (copying it here kept a full description per owned item in memory)
	local rec = {static = s}
	rec.bag = bag_name
	rec.bag_slot = slot_index
	rec.count = item.count
	-- (equipped/not isn't kept: it changes with every gear swap and would rewrite the file each time)
	local ok, ext = pcall(Extdata.decode, item)
	if ok and type(ext) == 'table' then
		local c = clean_ext(ext)
		if c then
			rec.extdata = c
			if c.augments then rec.augments = c.augments end
			if c.path then rec.path = c.path end
			if c.rank then rec.rank = c.rank end
		end
		local ok2, aug_stats = pcall(check_for_augments, item)
		if ok2 and type(aug_stats) == 'table' and next(aug_stats) then rec.gearinfo_augment_stats = aug_stats end
		local ok3, rstats = pcall(rank_stats, item.id, ext)
		if ok3 and type(rstats) == 'table' then rec.gearinfo_rank_stats = rstats end
	end
	return rec
end

-------------------------------------------------------------------------------
-- file location and writing
-------------------------------------------------------------------------------
function Export.folder()
	local p = settings and settings.export_folder
	if type(p) == 'string' and p ~= '' then
		if not p:find('[/\\]$') then p = p .. '/' end
		return p
	end
	return windower.windower_path .. 'addons/GearSwap/data/gear_db/'
end

local function read_file(path) -- (unused now)
	local f = io.open(path, 'rb')
	if not f then return nil end
	local t = f:read('*a')
	f:close()
	return t
end

local function strip_stamp(text)
	return text and text:gsub('\n  "exported_at": "[^"]*",', '') or nil
end

-------------------------------------------------------------------------------
-- the export itself (runs inside a coroutine; yields between bags)
-------------------------------------------------------------------------------
local function do_export(reason, verbose)
	local p = windower.ffxi.get_player()
	if not p then return end
	local inv = windower.ffxi.get_items(0)
	if not inv or not inv.max or inv.max == 0 then
		if verbose then windower.add_to_chat(123, 'GearInfo export: bags are not loaded yet, try again in a moment.') end
		return
	end

	local items, bags_seen = {}, {}
	for _, bag in pairs(res.bags) do
		local contents = windower.ffxi.get_items(bag.id)
		if type(contents) == 'table' and contents.enabled ~= false and (contents.max or 0) > 0 then
			bags_seen[#bags_seen + 1] = bag.en
			for index, entry in ipairs(contents) do
				if type(entry) == 'table' and entry.id and entry.id ~= 0 then
					local rec = owned_record(entry, bag.en, index)
					if rec then items[#items + 1] = rec end
				end
			end
			coroutine.yield()  -- spread the work over frames (Export.run sleeps)
		end
	end

	local slip_count = 0
	if slips and slips.get_player_items then
		local ok, stored = pcall(slips.get_player_items)
		if ok and type(stored) == 'table' then
			for slip_id, ids in pairs(stored) do
				local number = slips.get_slip_number_by_id and slips.get_slip_number_by_id(slip_id)
				local slip_name = res.items[slip_id] and res.items[slip_id].en or ('Storage Slip ' .. tostring(number or slip_id))
				for _, item_id in ipairs(ids) do
					local s = static_item(item_id)
					if s then
						local rec = {static = s}
						rec.bag = slip_name
						rec.slip = number
						rec.count = 1
						items[#items + 1] = rec
						slip_count = slip_count + 1
					end
				end
			end
		end
		coroutine.yield()
	end

	table.sort(items, function(a, b)
		if a.static.name ~= b.static.name then return a.static.name < b.static.name end
		if a.bag ~= b.bag then return a.bag < b.bag end
		return (a.bag_slot or 0) < (b.bag_slot or 0)
	end)

	-- Written straight to the file one item at a time: building the whole
	-- JSON as one string (plus the old file and copies to compare) ran out of
	-- memory with a full set of bags and slips. Same layout as before.
	local folder = Export.folder()
	local path = folder .. p.name .. '.json'
	local tmp = path .. '.tmp'
	if windower.create_dir then pcall(windower.create_dir, folder) end
	local f = io.open(tmp, 'w')  -- text mode: Windows line endings (CRLF), as Git expects for this repo
	if not f then
		windower.add_to_chat(123, 'GearInfo export: could not write ' .. tmp)
		return
	end
	local head = {
		bags = bags_seen,
		character = p.name,
		export_version = EXPORT_VERSION,
		gearinfo_version = _addon.version,
		item_count = #items,
	}
	local tail = {
		main_job = p.main_job, main_job_level = p.main_job_level,
		slip_item_count = slip_count,
		slips_read = slips ~= nil,
		sub_job = p.sub_job, sub_job_level = p.sub_job_level,
	}
	local function write_fields(t, last)
		local keys = sorted_keys(t)
		for n, k in ipairs(keys) do
			f:write('  ', json_string(k), ': ', to_json(t[k], '  ', 1))
			if n < #keys or not last then f:write(',') end
			f:write('\n')
		end
	end
	f:write('{\n  "exported_at": "', os.date('!%Y-%m-%dT%H:%M:%SZ'), '",\n')
	write_fields(head, false)
	if #items == 0 then
		f:write('  "items": [],\n')
	else
		f:write('  "items": [\n')
		for n, rec in ipairs(items) do
			local merged = {}
			for k, v in pairs(rec.static) do merged[k] = v end
			for k, v in pairs(rec) do if k ~= 'static' then merged[k] = v end end
			f:write('    ', to_json(merged, '    ', 2), n < #items and ',\n' or '\n')
			if n % 100 == 0 then coroutine.yield() end
		end
		f:write('  ],\n')
	end
	write_fields(tail, true)
	f:write('}')
	f:close()
	items = nil
	collectgarbage()
	coroutine.yield()

	-- Same as the file already there, apart from the time stamp? Compare line
	-- by line so neither file is held in memory whole.
	local function same_file(a_path, b_path)
		local a, b = io.open(a_path, 'rb'), io.open(b_path, 'rb')
		if not (a and b) then
			if a then a:close() end
			if b then b:close() end
			return false, nil
		end
		local la, lb = a:lines(), b:lines()
		local same, line = true, 0
		while true do
			local x, y = la(), lb()
			line = line + 1
			if x and x:find('^  "exported_at"') then x = la() end
			if y and y:find('^  "exported_at"') then y = lb() end
			if x ~= y then
				-- the same lines apart from line endings (a file Git converted)
				if x and y and x:gsub('\r$', '') == y:gsub('\r$', '') then
					same = 'endings'
				else
					same = false
					break
				end
			end
			if x == nil then break end
		end
		a:close() b:close()
		if same == 'endings' then return false, 'line endings only' end
		return same, same == false and ('first change at line ' .. line) or nil
	end
	local same, where = same_file(tmp, path)
	if same then
		os.remove(tmp)
		if verbose then windower.add_to_chat(207, 'GearInfo export: no changes (' .. head.item_count .. ' items).') end
		return
	end
	os.remove(path)
	local ok, err = os.rename(tmp, path)
	if not ok then
		windower.add_to_chat(123, 'GearInfo export: could not replace ' .. path .. ' (' .. tostring(err) .. ')')
		return
	end
	windower.add_to_chat(207, ('GearInfo export: %d items (%d on slips) written to %s%s%s'):format(
		head.item_count, slip_count, path, reason and (' [' .. reason .. ']') or '',
		where and (' (' .. where .. ')') or ''))
end

function Export.run(reason, verbose)
	if running then
		pending_reason = reason or pending_reason or 'queued'
		return
	end
	running = true
	-- Lua 5.1 can't yield inside pcall, and do_export sleeps between bags.
	-- Run it in its own coroutine instead: it yields between bags, and this
	-- function (already in a scheduled coroutine) does the sleeping. An error
	-- inside comes back from resume, so it's still caught.
	local co = coroutine.create(function() do_export(reason, verbose) end)
	local ok, err
	while true do
		ok, err = coroutine.resume(co)
		if not ok or coroutine.status(co) == 'dead' then break end
		coroutine.sleep(0)
	end
	running = false
	if not ok then windower.add_to_chat(123, 'GearInfo export failed: ' .. tostring(err)) end
	if pending_reason then
		local r = pending_reason
		pending_reason = nil
		Export.schedule(r, 1)
	end
end

-- Debounced: only the last request in a burst runs.
function Export.schedule(reason, delay)
	if settings and settings.export_auto == false then return end
	generation = generation + 1
	local my_gen = generation
	coroutine.schedule(function()
		if my_gen == generation then Export.run(reason, false) end
	end, delay or DEBOUNCE_SECONDS)
end

function Export.command(args)
	local sub = args[1] and tostring(args[1]):lower() or ''
	if sub == '' or sub == 'now' then
		coroutine.schedule(function() Export.run('manual', true) end, 0)
	elseif sub == 'auto' or sub == 'on' or sub == 'off' then
		local v = args[2] and tostring(args[2]):lower() or sub
		if v == 'on' then settings.export_auto = true
		elseif v == 'off' then settings.export_auto = false
		else settings.export_auto = not (settings.export_auto ~= false) end
		settings:save('all')
		windower.add_to_chat(207, 'GearInfo export: automatic export ' .. (settings.export_auto ~= false and 'ON' or 'OFF'))
	elseif sub == 'path' then
		windower.add_to_chat(207, 'GearInfo export file: ' .. Export.folder() .. (windower.ffxi.get_player() and windower.ffxi.get_player().name or '<Character>') .. '.json')
	else
		windower.add_to_chat(207, 'GearInfo export: //gi export [now] | //gi export auto [on|off] | //gi export path')
	end
end

-------------------------------------------------------------------------------
-- automatic triggers
-------------------------------------------------------------------------------
windower.register_event('zone change', function() Export.schedule('zone', ZONE_DELAY_SECONDS) end)
windower.register_event('add item', function() Export.schedule('bags changed') end)
windower.register_event('remove item', function() Export.schedule('bags changed') end)

return Export
