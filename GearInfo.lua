_addon.name = 'GearInfo'
_addon.author = 'Sebyg666'
_addon.version = '1.7.2.10'
_addon.commands = {'gi','gearinfo'}


require('tables')
require('lists')
require('strings')
require('logger')
require('pack')

DW_Gear = require('res/DW_Gear')
Unity_rank = require('res/Unity_Gear')
Martial_Arts_Gear = require('res/Martial_Arts_Gear')
Set_bonus_by_Set_ID= require('res/Set_bonus_by_Set_ID')
Set_bonus_by_item_id = require('res/Set_bonus_by_item_id')
Blu_spells = require('res/Blue_Mage_Spells')
Gifts = require('res/Gifts')
Job_Traits = require('res/Job_Traits')
Rank_Augments = require('res/Rank_Augments')
Cor_Rolls = require('res/Cor_Rolls')
Bard_Songs = require('res/Bard_Songs')
Geo_Spells = require('res/Geo_Spells')

res = require('resources')
skills_from_resources = res.skills
Extdata = require("extdata")
config = require('config')
files = require('files')
blu_spells = res.spells:type('BlueMagic')
timer = require('timeit')
packets = require('packets')
bit = require('bit')
chat = require('chat')
chars = require('chat.chars')

require 'Statics'
require 'Gear_Processing'
require 'Calculator'
require 'Action_Processing'
require 'Buff_Processing'
require 'Packet_parsing'
Display = require('display')
Merits = require('merits')
Abilities = require('abilities')
Hate = require('hatelist')
Food = require('food')
Debuffs = require('debuffs')
MEva = require('meva')
Magic = require('magic')
Export = require('Export')  -- Linktri: gear database export (//gi export)

windower.register_event('load', function()
	if windower.ffxi.get_player() then
		options_load()
		--text_box:show()
		
		if files.exists('data\\'..player.name..'_temp_party.lua') then
			local f = io.open(windower.addon_path..'data/'..player.name..'_temp_party.lua','r')
			local t = f:read("*all")
			t = assert(loadstring(t))()
			f:close()
			member_table = t
			local f = io.open(windower.addon_path..'data/'..player.name..'_temp_party.lua','w')
			f:write('return {}')
			f:close()
		end
		if files.exists('data\\'..player.name..'_temp_buffs.lua') then
			local f = io.open(windower.addon_path..'data/'..player.name..'_temp_buffs.lua','r')
			local t = f:read("*all")
			t = assert(loadstring(t))()
			f:close()
			_ExtraData.player.buff_details = t
			local f = io.open(windower.addon_path..'data/'..player.name..'_temp_buffs.lua','w')
			f:write('return {}')
			f:close()
		end
		restore_buffs()
	end
end)

-- After "//lua r gearinfo" the buff list starts empty and would stay that way
-- until the next buff change. Fill it from the last full buff packet Windower
-- kept (it has end times), or else from Windower's own buff list (no times).
-- Both are local reads: nothing is sent to the server.
function restore_buffs()
	if next(_ExtraData.player.buff_details or {}) then return end
	local last = windower.packets.last_incoming(0x063)
	if last and last:byte(0x05) == 0x09 then
		local ok = pcall(parse.i[0x063], last)
		if ok and next(_ExtraData.player.buff_details or {}) then return end
	end
	local p = windower.ffxi.get_player()
	local list = {}
	for _, id in ipairs((p and p.buffs) or {}) do
		if id ~= 255 and id ~= 0 and res.buffs[id] then
			list[#list + 1] = {id = id, name = res.buffs[id].name, buff = res.buffs[id]}
		end
	end
	_ExtraData.player.buff_details = list
end

windower.register_event('logout', function()
	Display:hide()
	
	player = {}
	player.equipment = T{}
	buff = 0
	full_gear_table_from_file = T{}
	gear_index = {}
	last_gs_command = nil
	
	manual_stp = 0
	manual_dw = 0
	manual_ghaste = 0
	manual_macc = 0
	Magic.last = nil
	WSTP = 0
	
end)

windower.register_event('login',function ()
	windower.send_command('lua r gearinfo;')
end)

function options_load()
	
	if windower.ffxi.get_player() then
	
		settings = config.load('data\\'..windower.ffxi.get_player().name..'_settings.xml',defaults)
		-- /checkparam corrections saved before rank augments were counted
		-- would now count those stats twice, so drop them once.
		-- (2: RDM's Accuracy merit is counted now too.)
		-- (3: food is counted now; a correction saved with food on would
		-- count it twice.)
		-- (4: a correction could also hold food that had been removed but
		-- was still counted.)
		if (tonumber(settings.rank_augments) or 0) < 4 then
			settings.checkparam = {}
			settings.rank_augments = 4
		end
		-- the description parser changed since the gear file was made: re-parse
		-- once the inventory has loaded (see the prerender loop)
		pending_reparse = (tonumber(settings.parser_version) or 0) < PARSER_VERSION
		settings:save('all')
		Display:init(settings)
		player = windower.ffxi.get_player()
		update_party()
		local this_file = files.new('data\\'..player.name..'_data.lua',true)
		
		if not files.exists('data\\'..player.name..'_data.lua') then
			this_file:create()
			local f = io.open(windower.addon_path..'data/'..player.name..'_data.lua','w')
			f:write('return {\n}')
			f:close()
			print(player.name..'_data.lua created by GearInfo')
			parse_inventory()
		else
			full_gear_table_from_file = get_equipment_from_file()
			rebuild_gear_index()
		end
		
		manual_stp = 0
		manual_dw = 0
		manual_ghaste = 0
		manual_macc = 0
		local worn = check_equipped()
		get_player_skill_in_gear(worn)
		Magic.refresh_base(worn)
		initialize_packet_parsing()
		Export.schedule('login', 30)  -- Linktri: gear database export once the bags have loaded
	end
	
end

windower.register_event('addon command', function(command, ...)
	local args = {...}
    command = command and command:lower()
	local sub = args[1] and tostring(args[1]):lower() or ''
    if command then
        if command:lower() == 'parse' then
			log('Parsing all inventories to file')
			parse_inventory()
		elseif command:lower() == 'export' then
			Export.command(args)
		elseif command:lower() == 'rank' then
			--table.vprint(args)
			if type(tonumber(args[1])) == 'number'  then
				settings.player.rank = tonumber(args[1])
				log('Changed \'Unity Rank\' to '..tonumber(args[1])..'. Don\'t forget to \"//gi parse\" to apply new values to your gear.')
				settings:save('all')
			else
				log('Your current \'Unity Rank\' setting is: '..settings.player.rank..'.')
			end
			settings:save('all')
		elseif command:lower() == 'stp' and type(tonumber(args[1])) == 'number' then
			manual_stp = tonumber(args[1])
			log('Set maunal Store TP to ' .. tostring(manual_stp))
		elseif command:lower() == 'macc' and type(tonumber(args[1])) == 'number' then
			manual_macc = tonumber(args[1])
			log('Set manual Magic Accuracy to ' .. tostring(manual_macc))
		elseif command:lower() == 'dw' and type(tonumber(args[1])) == 'number' then
			manual_dw = tonumber(args[1])
			log('Set maunal Dual Wield to ' .. tostring(manual_dw))
		elseif command:lower() == 'ghaste' and type(tonumber(args[1])) == 'number' then
			manual_ghaste = tonumber(args[1])
			log('Set maunal Gear Haste to ' .. tostring(manual_ghaste))
		elseif command:lower() == 'mhaste' and type(tonumber(args[1])) == 'number' then
			manual_mhaste = tonumber(args[1])
			log('Set maunal Magic Haste to ' .. tostring(manual_mhaste))
		elseif command:lower() == 'jahaste' and type(tonumber(args[1])) == 'number' then
			manual_jahaste = tonumber(args[1])
			log('Set maunal Job Ability Haste to ' .. tostring(manual_jahaste))
		elseif command:lower() == 'dwn' and type(tonumber(args[1])) == 'number' then	
			manual_dw_needed = tonumber(args[1])
			log('Set maunal DW needed to ' .. tostring(manual_dw_needed))
		elseif command:lower() == 'r' or command:lower() == 'reload' then
			
			local new_item = member_table
			local f = io.open(windower.addon_path..'data/'..player.name..'_temp_party.lua','w')
			f:write('return ' .. T(new_item):tovstring())
			f:close()
			
			local new_item = _ExtraData.player.buff_details
			local f = io.open(windower.addon_path..'data/'..player.name..'_temp_buffs.lua','w')
			f:write('return ' .. T(new_item):tovstring())
			f:close()
			notice('Buffs and party saved to temp file. Reloading GI.')

			windower.send_command('lua r gearinfo;')
		elseif command:lower() == 'save' or command:lower() == 's' then
			if sub == 'wstp' then
				WSTP = get_tp_per_hit(player.equipment).tp_per_hit_melee
			else
				log('Misstype: use //gi save wstp')
			end
		elseif command:lower() == 'delete' or command:lower() == 'd' then
			if sub == 'wstp' then
				WSTP = 0
			else
				log('Misstype: use //gi delete wstp')
			end	
		elseif command:lower() == 'hide' then
			settings.player.show_logo = false
			settings.player.show_total_haste = false
			settings.player.show_tp_Stuff = false
			settings.player.show_acc_Stuff = false
			settings.player.show_dt_Stuff = false
			settings.player.show_att_Stuff = false
			settings.player.show_Evasion = false
			settings.player.show_Defence = false
			settings.player.show_SIRD = false
			settings.player.show_food = false
			settings.player.show_debuffs = false
			settings.player.show_meva = false
			settings.player.show_magic = false
			settings.player.show_cast = false
			settings.player.show_STP = false
			settings.player.show_DW_Stuff = false
			settings.player.show_MA_Stuff = false
			log('Hiding every row. //gi show all brings them back.')
			settings:save('all')
		elseif command:lower() == 'update' then
			last_gs_command = nil
			update_gs(DW, (DW_needed + manual_dw_needed), get_total_haste())
		elseif command:lower() == 'updategs' or command:lower() == 'ugs' then
			if args[1] == nil then
				if settings.player.update_gs == false then
					settings.player.update_gs = true
				elseif settings.player.update_gs then
					settings.player.update_gs = false
				end
			elseif sub == 'true' then
				settings.player.update_gs = true
			elseif sub == 'false' then
				settings.player.update_gs = false
			end
			log('Auto update Gearswap = '..tostring(settings.player.update_gs))
			settings:save('all')
		elseif command:lower() == 'brd' then
			if type(tonumber(args[1])) == 'number' then
				manual_bard_duration_bonus = tonumber(args[1])
				log('Set Brd song+ bonus to ' .. tostring(manual_bard_duration_bonus) .. '.')
			elseif sub == 'add' and args[2] and tonumber(args[3]) then
				-- a copy: assigning the shared default made every saved bard one table
				settings.Bards[args[2]:lower()] = table.copy(default_bard_settings, true)
				settings.Bards[args[2]:lower()]['song_bonus']['all_songs'] = tonumber(args[3])
				settings:save('all')
				log('Added ' .. tostring(args[2]:lower()) .. ' as a known bard with +'.. tonumber(args[3]) .. ' to all songs.')
				notice('For advanced users: You may go into the settings file for your character and edit the bards in a more detailed manner.')
			elseif sub == 'delete' and args[2] then
				settings.Bards[tostring(args[2]):lower()] = nil
				settings:save('all')
				log('Removed ' .. tostring(args[2]:lower()) .. ' as a known bard!')
			end
		elseif command:lower() == 'cor' then
			if type(tonumber(args[1])) == 'number' then
				manual_COR_bonus = tonumber(args[1])
				log('Set Phantom Roll bonus to ' .. tostring(manual_COR_bonus) .. '.')
			elseif sub == 'add' and args[2] and tonumber(args[3]) then
				settings.Cors[args[2]:lower()] = tonumber(args[3])
				settings:save('all')
				log('Added ' .. tostring(args[2]:lower()) .. ' as a known COR with +' .. tonumber(args[3]) .. ' Phantom Roll !')
			elseif sub == 'delete' and args[2] then
				settings.Cors[tostring(args[2]):lower()] = nil
				settings:save('all')
				log('Removed ' .. tostring(args[2]:lower()) .. ' as a known COR!')
			end
		elseif command:lower() == 'geo' then
			if type(tonumber(args[1])) == 'number' then
				manual_GEO_bonus = tonumber(args[1])
				log('Set Geomancy bonus to ' .. tostring(manual_GEO_bonus) .. '.')
			elseif sub == 'add' and args[2] and tonumber(args[3]) then
				settings.Geos[args[2]:lower()] = tonumber(args[3])
				settings:save('all')
				log('Added ' .. tostring(args[2]:lower()) .. ' as a known GEO with +' .. tonumber(args[3]) .. ' Geomancy!')
			elseif sub == 'delete' and args[2] then
				settings.Geos[tostring(args[2]):lower()] = nil
				settings:save('all')
				log('Removed ' .. tostring(args[2]:lower()) .. ' as a known GEO!')
			end
		elseif command:lower() == 'dnc' then
			if dancer_main then
				dancer_main = false
			else
				dancer_main = true
			end
			log('toggled DNC buff from main job to -> ' .. tostring(dancer_main) .. '.')
		elseif command:lower() == 'show' then
			
			if sub == 'haste' then
				if settings.player.show_total_haste == false then
					settings.player.show_total_haste = true
				elseif settings.player.show_total_haste then
					settings.player.show_total_haste = false
				end
				log('Show Haste = '..tostring(settings.player.show_total_haste))
			elseif sub == 'logo' then
				if settings.player.show_logo == false then
					settings.player.show_logo = true
				elseif settings.player.show_logo then
					settings.player.show_logo = false
				end
				log('Show Logo = '..tostring(settings.player.show_logo))
			elseif sub == 'eva' then
				if settings.player.show_Evasion == false then
					settings.player.show_Evasion = true
				elseif settings.player.show_Evasion then
					settings.player.show_Evasion = false
				end
				log('Show Evasion calculations = '..tostring(settings.player.show_Evasion))	
			elseif sub == 'def' then
				if settings.player.show_Defence == false then
					settings.player.show_Defence = true
				elseif settings.player.show_Defence then
					settings.player.show_Defence = false
				end
				log('Show Defence calculations = '..tostring(settings.player.show_Defence))		
			elseif sub == 'food' then
				settings.player.show_food = not settings.player.show_food
				log('Show Food = '..tostring(settings.player.show_food))
			elseif sub == 'meva' or sub == 'mdb' then
				settings.player.show_meva = not settings.player.show_meva
				log('Show Magic Evasion / Magic Def. Bonus = '..tostring(settings.player.show_meva))
			elseif sub == 'debuffs' or sub == 'debuff' then
				settings.player.show_debuffs = not settings.player.show_debuffs
				log('Show Debuffs = '..tostring(settings.player.show_debuffs))
			elseif sub == 'sird' then
				settings.player.show_SIRD = not settings.player.show_SIRD
				log('Show Spell Interruption Rate Down = '..tostring(settings.player.show_SIRD))
			elseif sub == 'detail' then
				settings.player.cast_detail = not settings.player.cast_detail
				log('Show Last Cast breakdown = '..tostring(settings.player.cast_detail))
			elseif sub == 'cast' then
				settings.player.show_cast = not settings.player.show_cast
				log('Show last cast magic accuracy = '..tostring(settings.player.show_cast))
			elseif sub == 'magic' or sub == 'macc' or sub == 'mab' then
				settings.player.show_magic = not settings.player.show_magic
				log('Show Magic Accuracy / MAB = '..tostring(settings.player.show_magic))
			elseif sub == 'att' then
				if settings.player.show_att_Stuff == false then
					settings.player.show_att_Stuff = true
				elseif settings.player.show_att_Stuff then
					settings.player.show_att_Stuff = false
				end
				log('Show Attack calculations = '..tostring(settings.player.show_att_Stuff))	
			elseif sub == 'tp' then
				if settings.player.show_tp_Stuff == false then
					settings.player.show_tp_Stuff = true
				elseif settings.player.show_tp_Stuff then
					settings.player.show_tp_Stuff = false
				end
				log('Show Tp calculations = '..tostring(settings.player.show_tp_Stuff))
			elseif sub == 'stp' then
				if settings.player.show_STP== false then
					settings.player.show_STP = true
				elseif settings.player.show_STP then
					settings.player.show_STP = false
				end
				log('Show Store TP = '..tostring(settings.player.show_STP))
			elseif sub == 'dw' then
				if settings.player.show_DW_Stuff == false then
					settings.player.show_DW_Stuff = true
				elseif settings.player.show_DW_Stuff then
					settings.player.show_DW_Stuff = false
				end
				log('Show Duel Wield calculations = '..tostring(settings.player.show_DW_Stuff))
			elseif sub == 'ma' then
				if settings.player.show_MA_Stuff == false then
					settings.player.show_MA_Stuff = true
				elseif settings.player.show_MA_Stuff then
					settings.player.show_MA_Stuff = false
				end
				log('Show Martial Arts calculations = '..tostring(settings.player.show_MA_Stuff))
			elseif sub == 'acc' then
				if settings.player.show_acc_Stuff == false then
					settings.player.show_acc_Stuff = true
				elseif settings.player.show_acc_Stuff then
					settings.player.show_acc_Stuff = false
				end
				-- log('Currently dissabled, in testing.')
				log('Show Total Acc = '..tostring(settings.player.show_acc_Stuff))
			elseif sub == 'dt' then
				if settings.player.show_dt_Stuff == false then
					settings.player.show_dt_Stuff = true
				elseif settings.player.show_dt_Stuff then
					settings.player.show_dt_Stuff = false
				end
				-- log('Currently dissabled, in testing.')
				log('Show Defence = '..tostring(settings.player.show_dt_Stuff))
			elseif sub == 'cor' then
				if settings.player.show_COR_messages == false then
					settings.player.show_COR_messages = true
				elseif settings.player.show_COR_messages then
					settings.player.show_COR_messages = false
				end
				log('Cor Chat log messages set to '..tostring(settings.player.show_COR_messages))
			elseif sub == 'all' then
				settings.player.show_logo = true
				settings.player.show_total_haste = true
				settings.player.show_tp_Stuff = true
				settings.player.show_acc_Stuff = true
				settings.player.show_dt_Stuff = true
				settings.player.show_att_Stuff = true
				settings.player.show_Evasion = true
				settings.player.show_Defence = true
				settings.player.show_SIRD = true
				settings.player.show_food = true
				settings.player.show_debuffs = true
				settings.player.show_meva = true
				settings.player.show_magic = true
				settings.player.show_cast = true
				settings.player.show_STP = true
				settings.player.show_DW_Stuff = true
				settings.player.show_MA_Stuff = true
				log('Showing every row.')
			end
			settings:save('all')
		elseif command:lower() == 'move' then
			set_moving(not moving)
		elseif (command:lower() == 'reset' and args[1] and args[1]:lower() == 'pos') or (command:lower() == 'pos' and args[1] and args[1]:lower() == 'reset') then
			settings.display.pos.x, settings.display.pos.y = defaults.display.pos.x, defaults.display.pos.y
			drag = nil
			settings:save('all')
			Display:init(settings)
			if moving then Display:demo() end
			log(('Display moved back to %d, %d.'):format(settings.display.pos.x, settings.display.pos.y))
		elseif command:lower() == 'pos' and tonumber(args[1]) and tonumber(args[2]) then
			settings.display.pos.x, settings.display.pos.y = tonumber(args[1]), tonumber(args[2])
			drag = nil
			Display:init(settings)
			settings:save('all')
			if moving then Display:demo() end
			log(('Display moved to %d, %d.'):format(settings.display.pos.x, settings.display.pos.y))
		elseif command:lower() == 'font' and args[1] then
			settings.style.font = table.concat(args, ' ')
			settings:save('all')
			Display:init(settings)
			log('Font set to ' .. settings.style.font .. '.')
		elseif command:lower() == 'size' and tonumber(args[1]) then
			settings.style.font_size = tonumber(args[1])
			settings:save('all')
			Display:init(settings)
			log('Font size set to ' .. settings.style.font_size .. '.')
		elseif command:lower() == 'width' and tonumber(args[1]) then
			settings.style.bar_width = tonumber(args[1])
			settings:save('all')
			Display:init(settings)
			log('Haste bar width set to ' .. settings.style.bar_width .. '.')
		elseif command:lower() == 'test' then
			
			-- table.vprint(player['merits']['aggressive_aim'])
			-- for skill_name, value in pairs(player_base_skills) do
				-- if skill_name:contains('eva') then
					-- print(skill_name, value)
				-- end
			-- end
			-- if player_base_skills['evasion'] then print(player_base_skills['evasion']) end
			-- local current_equip = check_equipped()
			 
			 
			 -- for k,v in pairs(current_equip) do
			 -- --25613
				-- if v.id == 25613 then
					-- local ext = Extdata.decode(k)
					-- print(ext.type)
				-- end
				-- if v.id == 25449 then
					-- local ext = Extdata.decode(k)
					-- print(ext.type)
				-- end
			 -- end
			 
			 
			-- local Gear_info = get_equip_stats(current_equip)
			-- print(Gear_info['Evasion skill'])
			--settings.Cors['ewellina'] = nil
			-- table.vprint(_ExtraData.player.buff_details)
			--table.vprint(windower.ffxi.get_mob_by_target('t'))
			--table.vprint(member_table)
			--table.vprint(player_base_skills)
			-- local stat_table = get_equip_stats(check_equipped())
			-- local player_Acc = get_player_acc(stat_table)
			-- table.vprint(stat_table.range)
			-- log(player_Acc.agi.. '  '..stat_table["Throwing skill"] .. '  '..stat_table['Ranged Accuracy'])
			-- table.vprint( player_Acc )
			-- log(player_base_skills['hand_to_hand'])
			-- player_base_skills = player.skills
			-- get_player_skill_in_gear(check_equipped())
			--player.stats = get_packet_data_base_stats()
			-- get_packet_data()
			-- Total_acc = get_player_acc(check_equipped())
			-- log(player.stats.DEX .. ' '.. Total_acc.dex .. ' '.. Total_acc.main.. ' '.. Total_acc.sub)
			-- log(player.stats.AGI .. ' '.. Total_acc.agi .. ' '.. Total_acc.range.. ' '.. Total_acc.ammo)
		elseif command:lower() == 'debug' and sub == 'magic' then
			Magic.debug = not Magic.debug
			log('Magic debug = '..tostring(Magic.debug)..(Magic.debug and ' (skill updates, job point packets and each cast are printed in chat)' or ''))
		elseif command:lower() == 'dt' then
			-- Per-piece damage taken, to find items that are parsed wrong
			local order = {'main','sub','range','ammo','head','neck','left_ear','right_ear','body','hands','left_ring','right_ring','back','waist','legs','feet'}
			local equip = check_equipped()
			local t = {DT = 0, PDT = 0, PDT2 = 0, MDT = 0, MDT2 = 0, BDT = 0}
			for _, slot in ipairs(order) do
				local item = equip[slot]
				if type(item) == 'table' and item.en and item.en ~= '' then
					local parts = {}
					for _, k in ipairs({'DT','PDT','PDT2','MDT','MDT2','BDT'}) do
						if tonumber(item[k]) and item[k] ~= 0 then
							parts[#parts + 1] = k .. ' ' .. item[k]
							t[k] = t[k] + item[k]
						end
					end
					if #parts > 0 then
						windower.add_to_chat(207, ('GearInfo DT: %s  %s  [%s]'):format(slot, item.en, table.concat(parts, ', ')))
					end
				end
			end
			windower.add_to_chat(207, ('GearInfo DT total (items only): DT %d  PDT %d  PDT2 %d  MDT %d  MDT2 %d  BDT %d'):format(t.DT, t.PDT, t.PDT2, t.MDT, t.MDT2, t.BDT))
			windower.add_to_chat(207, 'Items are read from the gear file; after a parsing fix, run //gi parse to rebuild it.')
		elseif command:lower() == 'checkparam' then
			local key = ((player.main_job or '') .. '_' .. (player.sub_job or '')):lower()
			if sub == 'clear' then
				if settings.checkparam then settings.checkparam[key] = nil end
				settings:save('all')
				log('Cleared /checkparam corrections for ' .. key:upper() .. '.')
			else
				local c = checkparam_offsets()
				log(('%s corrections from /checkparam: Acc %s, off-hand Acc %s, off-hand Att %s, Eva %s. Main Attack %+d and Defense %+d come from the stats packet.'):format(
					key:upper(), tostring(c.acc or '-'), tostring(c.acc_sub or '-'), tostring(c.att_sub or '-'), tostring(c.eva or '-'),
					player.attack_offset or 0, player.defense_offset or 0))
			end
		elseif command:lower() == 'acc' then
			print_acc_att()
		elseif command:lower() == 'traits' then
			print_traits()
		elseif command:lower() == 'gear' then
			list_gear_stats()
		elseif command:lower() == 'jp' then
			Magic.print_jp()
		elseif command:lower() == 'songs' or command:lower() == 'haste' then
			-- every buff that gives haste (and every song), what GearInfo counts from it
			local any = false
			local function pct(n) return ('%d/1024 (%.1f%%)'):format(n, n / 1024 * 100) end
			for _, b in pairs(_ExtraData.player.buff_details or {}) do
				local name = b.full_name or b.name or (res.buffs[b.id] and res.buffs[b.id].en) or tostring(b.id)
				local parts = {}
				if tonumber(b.ma_haste) and b.ma_haste ~= 0 then parts[#parts + 1] = 'magic haste ' .. pct(b.ma_haste) end
				if tonumber(b.ja_haste) and b.ja_haste ~= 0 then parts[#parts + 1] = 'JA haste ' .. pct(b.ja_haste) end
				if tonumber(b.g_haste) and b.g_haste ~= 0 then parts[#parts + 1] = 'gear haste ' .. pct(b.g_haste) end
				local is_song = b.All_songs ~= nil or b.id == 214
				if is_song then
					for _, k in ipairs({'Accuracy', 'Attack', 'Ranged Accuracy', 'Ranged Attack', 'Evasion', 'DEF', 'Magic Evasion'}) do
						if tonumber(b[k]) and b[k] ~= 0 then parts[#parts + 1] = k .. ' ' .. b[k] end
					end
				end
				if #parts > 0 or is_song then
					any = true
					local extra = ''
					if is_song then
						extra = (' from %s%s%s%s, song +%s'):format(tostring(b.Caster or '?'),
							b.guessed and ' (not seen cast: guessed)' or '', b.SV and ', Soul Voice' or '',
							b.Marcato and ', Marcato' or '', tostring(b.All_songs or 0))
					end
					log(('%s%s: %s'):format(name, extra, #parts > 0 and table.concat(parts, ', ') or 'nothing counted'))
				end
			end
			if not any then log('No haste buffs on you.') end
			local mh = Buffs_inform and Buffs_inform.ma_haste or 0
			log(('Magic haste from buffs: %s%s.'):format(pct(mh), mh > 448 and ', over the 448/1024 (43.75%) cap: anything more adds nothing' or ''))
		elseif command:lower() == 'merits' then
			Merits.print()
		elseif command:lower() == 'food' then
			Food.command(args)
		elseif command:lower() == 'debug' then
			log('Use //gi debug magic for debug output.')
		elseif command:lower() == 'help' then
			
			local chat_purple = string.char(0x1F, 200)
			local chat_grey = string.char(0x1F, 160)
			local chat_red = string.char(0x1F, 167)
			local chat_white = string.char(0x1F, 001)
			local chat_green = string.char(0x1F, 214)
			local chat_yellow = string.char(0x1F, 036)
			local chat_d_blue = string.char(0x1F, 207)
			local chat_pink = string.char(0x1E, 5)
			local chat_l_blue = string.char(0x1E, 6)
			
			windower.add_to_chat(6, ' ')
			windower.add_to_chat(6, chat_white.. 	'                         --------------------------' )
			windower.add_to_chat(6, chat_d_blue.. 	'                         Welcome to GearInfo help!' )
			windower.add_to_chat(6, chat_white.. 	'                         --------------------------' )
			windower.add_to_chat(6, ' ')
			windower.add_to_chat(6, chat_d_blue.. 	'Commands available:' )
			windower.add_to_chat(6, ' ')
			windower.add_to_chat(6, chat_l_blue.. 	'\'\/\/gi parse\'' .. chat_white .. '  --  Will reload your inventory to file (eg. after changing unity rank).')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi rank\'' .. chat_white .. '   --  Shows current unity rank setting.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi rank #\'' .. chat_white .. '  --  Change # to your unity rank, anything under 5 is set to 5.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi stp #\'' .. chat_white .. '  --  Change # to + or - \'Store TP\' manually. eg. ' .. chat_yellow .. ' \/\/gi stp +10'.. chat_white ..' or ' .. chat_yellow  .. '\/\/gi stp 10')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi dt\'' .. chat_white .. '  --  List the damage taken GearInfo reads from each equipped piece.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi checkparam [clear]\'' .. chat_white .. '  --  Show (or clear) the Acc / Eva corrections saved from your last /checkparam on this job.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi acc\'' .. chat_white .. '  --  Show every term of main-hand Accuracy and Attack (skill, DEX, STR, gear, traits, buffs).')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi traits\'' .. chat_white .. '  --  Show the Accuracy / Attack / Evasion / Defense from job traits, BLU spells and job point gifts.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi gear\'' .. chat_white .. '  --  List the accuracy, attack, evasion, defense and stats GearInfo reads from each equipped piece.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi jp\'' .. chat_white .. '  --  List the job point category ranks GearInfo has read (updated each time you zone).')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi merits\'' .. chat_white .. '  --  List the merits GearInfo counts for your current job.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi food [name|clear]\'' .. chat_white .. '  --  Show your food\'s effects, or set it if you ate before GearInfo loaded.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi debug magic\'' .. chat_white .. '  --  Toggle magic debug output: skill updates, job point packets, and each cast\'s breakdown.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi macc #\'' .. chat_white .. '  --  Add # Magic Accuracy to the cast snapshot for things GearInfo can\'t see (job point categories, etc).')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi dw #\'' .. chat_white .. '  --  Change # to + or - \'Dual Wield\' manually. eg. ' .. chat_yellow .. ' \/\/gi dw +10'.. chat_white ..' or ' .. chat_yellow  .. '\/\/gi dw 10')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi ghaste #\'' .. chat_white .. '  --  Change # to + or - \'Haste\' manually. eg. ' .. chat_yellow .. ' \/\/gi ghaste +10'.. chat_white ..' or ' .. chat_yellow  .. '\/\/gi ghaste 10')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi mhaste #\'' .. chat_white .. '  --  Change # to + or - \'Haste\' manually. eg. ' .. chat_yellow .. ' \/\/gi mhaste +10'.. chat_white ..' or ' .. chat_yellow  .. '\/\/gi mhaste 10')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi jahaste #\'' .. chat_white .. '  --  Change # to + or - \'Haste\' manually. eg. ' .. chat_yellow .. ' \/\/gi jahaste +10'.. chat_white ..' or ' .. chat_yellow  .. '\/\/gi jahaste 10')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi dwn #\'' .. chat_white .. '  --  Change # to + or - \'DW needed\'. eg. ' .. chat_yellow .. ' \/\/gi dwn +10'.. chat_white ..' or ' .. chat_yellow  .. '\/\/gi dwn 10')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi save/s wstp\'' .. chat_white .. '  --  saves current tp/hit into new line.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi delete/d wstp\'' .. chat_white .. '  --  deletes previously created line.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi brd #\'' .. chat_white .. '  --  Change # to equal your parties BRD max March Bonus.')
			windower.add_to_chat(6, chat_l_blue..	'          add \'name\' \'bonus\'' .. chat_white .. '  --  Save the bard with name and Bonus for future use.')
			windower.add_to_chat(6, chat_yellow..	'eg. \/\/gi brd add bob 7' .. chat_white .. '  --  This will add bob to the list with +7 March Bonus.')
			windower.add_to_chat(6, chat_l_blue..	'          delete \'name\'' .. chat_white .. '  --  Delete a bard from the list.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi cor #\'' .. chat_white .. '  --  Change # to equal your parties COR "Phantom Roll +#" bonus.')
			windower.add_to_chat(6, chat_l_blue..	'          add \'name\' \'bonus\'' .. chat_white .. '  --  Save the COR with name and Bonus for future use.')
			windower.add_to_chat(6, chat_yellow..	'eg. \/\/gi cor add bob 3' .. chat_white .. '  --  This will add bob to the list with Phantom Roll +3. eg "Merirosvo Ring"')
			windower.add_to_chat(6, chat_l_blue..	'          delete \'name\'' .. chat_white .. '  --  Delete a COR from the list.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi geo #\'' .. chat_white .. '  --  Change # to equal your parties GEO "Geomancy +#" bonus.')
			windower.add_to_chat(6, chat_l_blue..	'          add \'name\' \'bonus\'' .. chat_white .. '  --  Save the GEO with name and Bonus for future use.')
			windower.add_to_chat(6, chat_yellow..	'eg. \/\/gi geo add bob 5' .. chat_white .. '  --  This will add bob to the list with Geomancy +5. eg "Duna"')
			windower.add_to_chat(6, chat_l_blue..	'          delete \'name\'' .. chat_white .. '  --  Delete a GEO from the list.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi dnc\'' .. chat_white .. '  --  Toggle if your party is getting Haste Samba from a main DNC or not.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi move\'' .. chat_white .. '  --  Toggle move mode: drag the display, then //gi move again to save.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi reset pos\' / \'pos x y\'' .. chat_white .. '  --  Put the display back at its default spot, or at x, y.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi font <name>\' / \'size #\' / \'width #\'' .. chat_white .. '  --  Font, font size, haste bar width.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi hide\'' .. chat_white .. '  --  Hide all display (not a toggle).')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi show\'' .. chat_white .. '  --  add subcommand.')
			windower.add_to_chat(6, chat_l_blue..	'              \'haste\'' .. chat_white .. '  --  Toggle hide Total haste.')
			windower.add_to_chat(6, chat_l_blue..	'              \'tp\'' .. chat_white .. '  --  Toggle hide TP Calculator.')
			windower.add_to_chat(6, chat_l_blue..	'              \'acc\'' .. chat_white .. '  --  Toggle hide Accuracy Calculations.')
			windower.add_to_chat(6, chat_l_blue..	'              \'eva\'' .. chat_white .. '  --  Toggle hide Evasion Calculations.')
			windower.add_to_chat(6, chat_l_blue..	'              \'def\'' .. chat_white .. '  --  Toggle hide Defence Calculations.')
			windower.add_to_chat(6, chat_l_blue..	'              \'sird\'' .. chat_white .. '  --  Toggle Spell Interruption Rate Down from gear.')
			windower.add_to_chat(6, chat_l_blue..	'              \'magic\'' .. chat_white .. '  --  Toggle Magic Accuracy and Magic Atk. Bonus.')
			windower.add_to_chat(6, chat_l_blue..	'              \'cast\'' .. chat_white .. '  --  Toggle the last-cast magic accuracy snapshot.')
			windower.add_to_chat(6, chat_l_blue..	'              \'detail\'' .. chat_white .. '  --  Toggle the Last Cast breakdown (gear, weapon, job...).')
			windower.add_to_chat(6, chat_l_blue..	'              \'att\'' .. chat_white .. '  --  Toggle hide Attack Calculations.')
			windower.add_to_chat(6, chat_l_blue..	'              \'stp\'' .. chat_white .. '  --  Toggle hide Store TP.')
			windower.add_to_chat(6, chat_l_blue..	'              \'dw\'' .. chat_white .. '  --  Toggle hide DW Calculations.')
			windower.add_to_chat(6, chat_l_blue..	'              \'ma\'' .. chat_white .. '  --  Toggle hide MA Calculations.')
			windower.add_to_chat(6, chat_l_blue..	'              \'dt\'' .. chat_white .. '  --  Toggle hide DT Calculations.')
			windower.add_to_chat(6, chat_l_blue..	'              \'logo\'' .. chat_white .. '  --  Toggle the header line.')
			windower.add_to_chat(6, chat_l_blue..	'              \'all\'' .. chat_white .. '  --  Toggle all display options on.')
			windower.add_to_chat(6, chat_l_blue..	'              \'cor\'' .. chat_white .. '  --  Toggle rollTracker chat display.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi help\'' .. chat_white .. '  --  This command or any mistakes will show this menu.')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi updategs'.. chat_white ..' or ' .. chat_l_blue .. 'ugs\'' .. chat_white .. '  --  toggle Send info to GearSwap for use, Can add true / false')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi update\'' .. chat_white .. '  --  forces 1 update to gearswap')
			windower.add_to_chat(6, chat_l_blue..	'\'\/\/gi r'.. chat_white ..' or ' .. chat_l_blue .. 'reload\'' .. chat_white .. '  --  Reload addon GearInfo.')
			windower.add_to_chat(6, ' ')

		-- elseif command:lower() == 'test' then	
			-- check_none_existant_ids()
		else
			windower.send_command('gi help')
		end
	else
		windower.send_command('gi help')
	end
end)

function save_table_to_file(item_table)

	local new_item = item_table
	
	local f = io.open(windower.addon_path..'data/'..player.name..'_data.lua','w')
	f:write('return ' .. T(new_item):tovstring())
    f:close()
	notice('File Saved')
end

function get_equipment_from_file()

	local f = io.open(windower.addon_path..'data/'..player.name..'_data.lua','r')
	local t = f:read("*all")
	t = assert(loadstring(t))()
	f:close()
	
	return t
end

function parse_inventory()
	
	local items_in_bag = T{}
	local full_gear_table_rw = T{}
	for k,v in pairs(res.bags) do
		for i,n in pairs(windower.ffxi.get_items(v.id)) do
			items_in_bag[#items_in_bag +1] = n
		end
	end
	for k,v in pairs(items_in_bag) do
		if v ~= nil and type(v) == 'table' then
			if v.id ~= 0 then
				local this_item = find_all_values(v)
				if this_item ~= nil then
					full_gear_table_rw[#full_gear_table_rw +1] = this_item
				end
			end
		end	
	end
	
	full_gear_table_from_file = full_gear_table_rw
	rebuild_gear_index()
	save_table_to_file(full_gear_table_from_file)
end

function parse_new_single_item(item)

	if item ~= nil and type(item) == 'table' then
		if item.id ~= 0 then
			local this_item = find_all_values(item)
			if this_item ~= nil then
				full_gear_table_from_file[#full_gear_table_from_file +1] = this_item
				index_gear_item(this_item)
			end
			
			save_table_to_file(full_gear_table_from_file)
			
			return this_item
		end
	end
end

gear_index = {}

function index_gear_item(item)
	if type(item) == 'table' and item.id then
		gear_index[item.id] = gear_index[item.id] or {}
		table.insert(gear_index[item.id], item)
	end
end

-- GearInfo's own combat numbers for a gear stat table (no corrections).
-- get_player_acc adds base skills, attributes and BLU spell stats into the
-- table it's given, so attack, evasion and defense are built on one copy.
function combat_values(stats)
	local full = deep_copy(stats)
	local acc = get_player_acc(full)
	local att = get_player_att(full)
	return {
		acc_main = acc.main, acc_sub = acc.sub, acc_range = acc.range > 0 and acc.range or acc.ammo,
		att_main = att.main, att_sub = att.sub, att_range = att.range > 0 and att.range or att.ammo,
		eva = get_player_evasion(full), def = get_player_defence(full),
	}
end

-- /checkparam corrections, saved per main/sub job (keys lowercase: Windower's
-- settings library lowercases keys when it loads the file).
local function job_key()
	return ((player.main_job or '') .. '_' .. (player.sub_job or '')):lower()
end

function checkparam_offsets()
	local all = settings and settings.checkparam
	return (all and all[job_key()]) or {}
end

-- When you /checkparam yourself, the game sends messages 712 (main Acc / Att),
-- 713 (off-hand Acc / Att) and 715 (Evasion / Defense). GearInfo compares them
-- with its own values in the same gear and keeps the differences.
windower.register_event('action message', function(actor_id, target_id, actor_index, target_index, message_id, param_1, param_2)
	if message_id < 712 or message_id > 715 or message_id == 714 then return end
	local me = windower.ffxi.get_player()
	if not (me and target_id == me.id and settings and Buffs_inform and player.stats) then return end
	-- With food on that GearInfo can't identify, the difference would just be
	-- that food; saving it would count the food twice later.
	if Food and Food.unknown then
		if message_id == 712 then log('Food unknown: /checkparam correction not saved. Set it with //gi food <name> first.') end
		return
	end
	local ok, err = pcall(function()
		settings.checkparam = settings.checkparam or {}
		local key = job_key()
		local cal = settings.checkparam[key] or {}
		local c = combat_values(get_equip_stats(check_equipped()))
		-- With a debuff on, the difference is the debuff: keep it as a
		-- measurement until the debuffs change, and save nothing.
		if Debuffs.measure(message_id, param_1, param_2, c, cal) then return end
		if message_id == 712 then
			cal.acc = param_1 - c.acc_main
			if Magic and Magic.debug then Magic.dbg('checkparam main: Acc %d vs GearInfo %d (%+d), Att %d vs GearInfo %d', param_1, c.acc_main, cal.acc, param_2, c.att_main + (player.attack_offset or 0)) end
		elseif message_id == 713 and c.acc_sub > 0 then
			cal.acc_sub = param_1 - c.acc_sub
			cal.att_sub = param_2 - c.att_sub
			if Magic and Magic.debug then Magic.dbg('checkparam off-hand: Acc %d vs %d (%+d), Att %d vs %d (%+d)', param_1, c.acc_sub, cal.acc_sub, param_2, c.att_sub, cal.att_sub) end
		elseif message_id == 715 then
			cal.eva = param_1 - c.eva
			if Magic and Magic.debug then Magic.dbg('checkparam: Eva %d vs GearInfo %d (%+d), Def %d vs GearInfo %d', param_1, c.eva, cal.eva, param_2, c.def + (player.defense_offset or 0)) end
			settings:save('all')
		end
		settings.checkparam[key] = cal
	end)
	if not ok and Magic and Magic.debug then Magic.dbg('checkparam: %s', tostring(err)) end
end)

-- The server sends your exact main-hand Attack and Defense with each stats
-- update (0x061). GearInfo works both out for the gear it sees, keeps the
-- difference, and adds it, so the display matches the server when the
-- packet arrives and follows gear swaps from there. Called from 0x061.
function calibrate_attack_defense(server_attack, server_defense)
	if not (Gear_info and Buffs_inform and player.stats) then return end
	local c = combat_values(get_equip_stats(check_equipped()))
	local att, def = c.att_main, c.def
	player.attack_offset = server_attack - att
	player.defense_offset = server_defense - def
	-- Offsets taken with no debuff on: what Attack Down / Defense Down take
	-- off is the difference from these.
	if not Debuffs.live_affects('att') then player.clean_attack_offset = player.attack_offset end
	if not Debuffs.live_affects('def') then player.clean_defense_offset = player.defense_offset end
	if Magic and Magic.debug then
		Magic.dbg('Attack: GearInfo %d, server %d, offset %+d | Defense: GearInfo %d, server %d, offset %+d',
			att, server_attack, player.attack_offset, def, server_defense, player.defense_offset)
	end
end

-- Decoded extdata of the item in an equipment slot (rank, path, augments).
-- Rank-augmented gear (Limbus, Odyssey, JSE necks...) only carries its rank
-- here, not the stats the rank gives.
function equipped_extdata(slot)
	local eq = windower.ffxi.get_items().equipment
	local index, bag = eq[slot], eq[slot .. '_bag']
	if not index or index == 0 then return nil end
	local item = windower.ffxi.get_items(bag, index)
	if not item or not item.extdata then return nil end
	local ok, ext = pcall(Extdata.decode, item)
	ext = ok and type(ext) == 'table' and ext or {}
	local hex = {}
	for i = 1, math.min(#item.extdata, 12) do hex[#hex + 1] = ('%02X'):format(item.extdata:byte(i)) end
	ext.raw = table.concat(hex, ' ')
	return ext
end

-- Per-piece accuracy, attack, evasion and defense, to find misread gear
function list_gear_stats()
	local order = {'main','sub','range','ammo','head','neck','left_ear','right_ear','body','hands','left_ring','right_ring','back','waist','legs','feet'}
	local keys = {'Accuracy','Attack','Evasion','DEF','STR','DEX','VIT','AGI','Spell interruption rate down'}
	local equip = check_equipped()
	local t = {}
	for _, slot in ipairs(order) do
		local item = equip[slot]
		if type(item) == 'table' and item.en and item.en ~= '' then
			local parts = {}
			for _, k in ipairs(keys) do
				local v = tonumber(item[k])
				if v and v ~= 0 then
					parts[#parts + 1] = (k == 'Spell interruption rate down' and 'SIRD' or k) .. ' ' .. v
					t[k] = (t[k] or 0) + v
				end
			end
			local ext = equipped_extdata(slot)
			local rank = ''
			if ext and ext.rank then
				local known = item.rank_applied and 'stats included' or 'no table yet, stats not counted'
				rank = ('  (Rank %d%s: %s)'):format(ext.rank, ext.path and (', path ' .. ext.path) or '', known)
			end
			windower.add_to_chat(207, ('GearInfo gear: %s  %s  [%s]%s'):format(slot, item.en, table.concat(parts, ', '), rank))
			if Magic and Magic.debug and ext then
				Magic.dbg('  extdata: system %s, rank %s, path %s, raw %s', tostring(ext.augment_system), tostring(ext.rank), tostring(ext.path), ext.raw or '')
			end
		end
	end
	local tot = {}
	for _, k in ipairs(keys) do tot[#tot + 1] = (k == 'Spell interruption rate down' and 'SIRD' or k) .. ' ' .. (t[k] or 0) .. (k == 'Spell interruption rate down' and '%' or '') end
	windower.add_to_chat(207, 'GearInfo gear total (items only, no set bonuses): ' .. table.concat(tot, '  '))
end

-- Stats a rank-augmented item gets from its rank (res/Rank_Augments.lua),
-- or nil when GearInfo has no table for the item.
function rank_stats(item_id, ext)
	if type(ext) ~= 'table' or not ext.rank or ext.rank < 1 then return nil end
	local r = res.items[item_id]
	if not r then return nil end
	local t = Rank_Augments[(r.enl or r.en or ''):lower()] or Rank_Augments[(r.en or ''):lower()]
	if not t then return nil end
	local path = t[ext.path or 'A'] or t.A
	return path and path[ext.rank]
end

-- Right-ear bonuses (JSE earrings) only count in the right ear.
function with_slot_bonus(match, slot)
	if not match or slot ~= 'right_ear' or type(match.right_ear_bonus) ~= 'table' then return match end
	local copy = deep_copy(match)
	for k, v in pairs(match.right_ear_bonus) do
		if type(v) == 'number' then copy[k] = (tonumber(copy[k]) or 0) + v end
	end
	return copy
end

-- A copy of the matched gear entry with its rank stats added on top.
function with_rank_stats(match, item, ext)
	if not match then return nil end
	local stats = rank_stats(item.id, ext)
	if not stats then return match end
	local copy = deep_copy(match)
	for k, v in pairs(stats) do
		copy[k] = (tonumber(copy[k]) or 0) + v
	end
	copy.rank_applied = ext.rank
	return copy
end

function deep_copy(t)
	if type(t) ~= 'table' then return t end
	local c = {}
	for k, v in pairs(t) do c[k] = deep_copy(v) end
	return setmetatable(c, getmetatable(t))
end

function rebuild_gear_index()
	gear_index = {}
	for _, item in pairs(full_gear_table_from_file) do
		index_gear_item(item)
	end
end

function check_equipped()

	local new_gear_table = T{}
	local local_gear_table = T{}
	local items_equipped = windower.ffxi.get_items().equipment
	
	local default_slot = T{'sub','range','ammo','head','body','hands','legs','feet','neck','waist', 'left_ear', 'right_ear', 'left_ring', 'right_ring','back'}
	default_slot[0]= 'main'	
	
	if items_equipped then
		for id,name in pairs(default_slot) do
			items_equipped[name] = {
                    slot = items_equipped[name],
                    bag = items_equipped[name..'_bag']
                    }
                    items_equipped[name..'_bag'] = nil
			
		end
	end
	
	for k,v in pairs(items_equipped) do
		if v.slot == 0 then
			new_gear_table[k] = {count = 0 ,status = 0,id = 0,slot = 0,bazaar = 0,extdata = ''}
		else
			new_gear_table[k] = windower.ffxi.get_items(v.bag, v.slot)
		end
	end

	local sloted_items = new_gear_table
	local blank_item = function()
		return {id = 0, en = '', category = '', delay = 0, haste = 0, dual_wield = 0, stp = 0, augments = '' }
	end
	for k,v in pairs(new_gear_table) do
		if v.count > 0 then
			local item_has_augment = Extdata.decode(v)
			local augs = item_has_augment.augments
			local has_augs = type(augs) == 'table' and table.length(augs) > 0
			local match = nil
			
			for _, y in ipairs(gear_index[v.id] or {}) do
				if has_augs then
					local j = y.augments
					if type(j) == 'table' then
						local int = 0
						for a,b in pairs(augs) do
							if type(j[a]) == 'string' and j[a]:contains(b) then
								int = int +1
							end
						end
						if int == table.length(augs) then
							y.augments = augs
							match = y
							break
						end
					end
				else
					match = y
					break
				end
			end
			
			if match == nil then
				match = parse_new_single_item(v)
			end
			sloted_items[k] = with_slot_bonus(with_rank_stats(match, v, item_has_augment), k) or blank_item()
		else
			sloted_items[k] = blank_item()
		end
	end
	
	--log(table.length(local_gear_table) .. ' ' .. table.length(sloted_items))
	
	player.equipment = sloted_items
	
	return sloted_items
end

--options_load()
			
-- windower.register_event('job change',function()
	-- player = windower.ffxi.get_player()
	-- -- get_player_skill_in_gear(check_equipped())
	-- -- player.stats = get_packet_data_base_stats()
    -- --initialize(text_box,settings)
-- end)

function incoming_chunk(id,data,modified,injected,blocked)
        
    if not injected and parse.i[id] then
        parse.i[id](data,blocked)
    end
end

function outgoing_chunk(id,original,data,injected,blocked)
    
    if not blocked and parse.o[id] then
        parse.o[id](data,injected)
    end
end

--table.vprint(windower.get_windower_settings())

function update()
	if windower.ffxi.get_info().logged_in == false then
		return
	end

	local current_equip = check_equipped()
	Gear_info = get_equip_stats(current_equip)
	Food.applied = {}
	if recalibrate_pending and player.server_attack then
		recalibrate_pending = false
		calibrate_attack_defense(player.server_attack, player.server_defense)
	end
	Total_haste = get_total_haste()
	DW_needed = dual_wield_needed()

	-- Dual wielding is worked out whether or not the DW row is shown, because GearSwap needs it.
	DW = (player.equipment.sub.category == 'Weapon' and player.equipment.sub.damage) and true or false
	local MA = (player.equipment.main.skill == "Hand-to-Hand" or player.equipment.main.en == '')
	local total_ma, MA_needed = martial_arts_needed()

	if not moving then
		local p = settings.player
		local view = {
			job = (player.main_job or '') .. (player.sub_job and ('/' .. player.sub_job) or ''),
			update_gs = p.update_gs,
			show = {
				header = p.show_logo, haste = p.show_total_haste, tp = p.show_tp_Stuff,
				dw = p.show_DW_Stuff and DW, ma = p.show_MA_Stuff and MA, stp = p.show_STP,
				dt = p.show_dt_Stuff, acc = p.show_acc_Stuff, att = p.show_att_Stuff,
				eva = p.show_Evasion, def = p.show_Defence, magic = p.show_magic, cast = p.show_cast,
				sird = p.show_SIRD, food = p.show_food, debuffs = p.show_debuffs ~= false, meva = p.show_meva ~= false,
			},
		}

		if p.show_total_haste then
			view.haste = {
				gear  = Gear_info['Haste'] + Buffs_inform['g_haste'] + manual_ghaste,
				magic = Buffs_inform['ma_haste'] + manual_mhaste,
				ja    = Buffs_inform['ja_haste'] + manual_jahaste,
				total = Total_haste,
			}
		end

		if p.show_tp_Stuff then
			Gear_TP = get_tp_per_hit()
			view.tp = {melee = Gear_TP.tp_per_hit_melee, range = Gear_TP.tp_per_hit_range, wstp = WSTP}
		end

		if p.show_DW_Stuff and DW then
			view.dw = {gear = Gear_info['Dual Wield'], needed = DW_needed + manual_dw_needed, traits = determine_DW()}
		end

		if p.show_MA_Stuff and MA then
			view.ma = {value = total_ma, need = MA_needed}
		end

		if p.show_STP then
			view.stp = store_tp_parts()
		end

		if p.show_dt_Stuff then
			local function cap2(extra)
				return math.max(-87.6, -50 + extra)
			end
			view.dt = {
				dt  = Gear_info['DT'],
				pdt = Gear_info['PDT'] + Gear_info['DT'] + Gear_info['PDT2'],
				pdt_cap = Gear_info['PDT2'] < 0 and cap2(Gear_info['PDT2']) or -50,
				-- Shell counts in the same magic damage taken term as gear
				shell = Buffs_inform['Shell'] or 0,
				mdt = Gear_info['MDT'] + Gear_info['DT'] + Gear_info['MDT2'] - (Buffs_inform['Shell'] or 0),
				mdt_cap = Gear_info['MDT2'] < 0 and cap2(Gear_info['MDT2']) or -50,
				bdt = Gear_info['BDT'] + Gear_info['DT'],
			}
		end

		if p.show_acc_Stuff or p.show_att_Stuff or p.show_Evasion or p.show_Defence then
			-- get_player_acc adds base skills, base stats and BLU spell stats into the table
			-- it's given; attack, evasion and defense need those, so build them on one copy.
			local c = combat_values(Gear_info)
			local cal = checkparam_offsets()
			local dm = Debuffs.measured or {}
			if p.show_acc_Stuff then
				view.acc = {
					main = c.acc_main + (cal.acc or 0) + (dm.acc or 0),
					sub = c.acc_sub > 0 and c.acc_sub + (cal.acc_sub or cal.acc or 0) + (dm.acc_sub or dm.acc or 0) or 0,
					range = c.acc_range,
				}
			end
			if p.show_att_Stuff then
				-- Main hand lined up with the server's Attack (stats packet); off hand
				-- with /checkparam if it's been run on this job, else the same offset.
				local off = player.attack_offset or 0
				local sub = 0
				if c.att_sub > 0 then
					if cal.att_sub then
						-- saved correction is from a clean /checkparam: scale it by
						-- what the debuffs take off the main hand
						local clean = player.clean_attack_offset or off
						sub = Debuffs.off_hand_attack(c.att_sub + cal.att_sub, c.att_main + clean, c.att_main + off)
					else
						sub = c.att_sub + off + (dm.att_sub or 0)
					end
				end
				view.att = {
					main = c.att_main + off,
					sub = sub,
					range = c.att_range,
				}
			end
			if p.show_Evasion then view.eva = c.eva + (cal.eva or 0) + (dm.eva or 0) end
			-- positional bonuses (Innin, Yonin, Ambush): shown dim when not counted
			view.positional = Abilities.positional
			if p.show_Defence then view.def = c.def + (player.defense_offset or 0) end
		end
		if p.show_meva ~= false then
			view.meva = MEva.compute(Gear_info)
		end
		if p.show_debuffs ~= false then
			view.debuffs = Debuffs.view()
		end
		if p.show_food then
			view.food = {name = Food.name(), unknown = Food.unknown, applied = Food.applied}
		end
		if p.show_SIRD then
			local gear_sird = Gear_info['Spell interruption rate down'] or 0
			local merit_sird = Merits.sird()
			view.sird = {gear = gear_sird, merits = merit_sird, total = gear_sird + merit_sird}
		end
		if p.show_magic then
			view.magic = Magic.live(current_equip, Gear_info)
		end

		if p.show_cast and Magic.last and Magic.last.job == player.main_job then
			view.cast = Magic.last
			view.cast_detail = p.cast_detail
		end

		Display:render(view)
	end

	if settings.player.update_gs == true then
		local new_dw = DW_needed + manual_dw_needed
		update_gs(DW, new_dw, Total_haste, MA, MA_needed)
		old_DW_needed = new_dw
	end
end

-- ---------------------------------------------------------------------------
-- Move mode (drag the display), same as SkillchainsPlus
-- ---------------------------------------------------------------------------
moving, drag = false, nil

function set_moving(on)
	moving = on
	if moving then
		Display:demo()
		log('Move mode on: drag the display. //gi move again to finish.')
	else
		drag = nil
		settings:save('all')
		log('Position saved.')
	end
end

windower.register_event('mouse', function(type, x, y, delta, blocked)
	if blocked or not moving then return end
	if type == 1 then
		if Display:hit(x, y) then
			drag = {x = x, y = y}
			return true
		end
	elseif type == 0 and drag then
		Display:move(x - drag.x, y - drag.y)
		drag.x, drag.y = x, y
		return true
	elseif type == 2 and drag then
		drag = nil
		return true
	end
end)

loop_count = 0
frame_count = 0
-- Bump when desypher_description changes so saved gear is re-parsed.
PARSER_VERSION = 4
pending_reparse = false
PLAYER_KEEP = {'equipment', 'stats', 'position', 'stats_added', 'stats_other',
	'server_attack', 'server_defense', 'attack_offset', 'defense_offset',
	'clean_attack_offset', 'clean_defense_offset'}
windower.register_event('prerender',function()
    if frame_count%15 == 0 and windower.ffxi.get_info().logged_in then
        -- Windower's player table is fetched fresh; keep what GearInfo learned
        -- from packets (stats update 0x061 and the rest) across the refresh.
        local keep = {}
        for _, k in ipairs(PLAYER_KEEP) do keep[k] = player[k] end
        player = windower.ffxi.get_player()
        for _, k in ipairs(PLAYER_KEEP) do player[k] = keep[k] end
        if pending_reparse then
            local inv = windower.ffxi.get_items(0)
            if inv and (tonumber(inv.max) or 0) > 0 then
                pending_reparse = false
                parse_inventory()
                settings.parser_version = PARSER_VERSION
                settings:save('all')
                log('Gear re-parsed for this version of GearInfo.')
            end
        end
		player.is_moving = check_player_movement(player)
		check_buffs()
		update_party()
		calculate_total_haste()
        update()
		loop_count = loop_count + 1
    end
    frame_count = frame_count + 1
end)

windower.register_event('incoming chunk',incoming_chunk)
windower.register_event('outgoing chunk',outgoing_chunk)

windower.register_event('incoming text', function(old, new, color)
    --Hides Battlemod
	if settings.player.show_COR_messages then
		if old:match("Roll.* The total.*") or old:match('.*Roll.*' .. string.char(0x81, 0xA8)) or old:match('.*uses Double.*The total') and color ~= 123 then
			return true
		end

		--Hides normal
		if old:match('.* receives the effect of .* Roll.') ~= nil then
			return true
		end

		--Hides Older Battlemod versions --Antiquated
		if old:match('%('..'%w+'..'%).* Roll ') then
			new = old
		end

		return new, color
	-- else
		-- return old, color
	end
end)

last_gs_command = nil

function update_gs(DW, Total_DW_needed, haste, MA, MA_needed)
	local cmd
	if DW == true then
		cmd = 'gs c gearinfo '..Total_DW_needed .. ' ' .. haste ..' '.. tostring(player.is_moving)..' '..tostring(MA)
	elseif DW == false then
		if MA then
			cmd = 'gs c gearinfo '.. tostring(DW).. ' ' .. haste ..' '.. tostring(player.is_moving)..' '..MA_needed
		else
			cmd = 'gs c gearinfo '..Total_DW_needed .. ' ' .. haste ..' '.. tostring(player.is_moving)..' '..tostring(MA)
		end
	end
	-- Only send when something changed; //gi update clears last_gs_command to force a send.
	if cmd and cmd ~= last_gs_command then
		windower.send_command(cmd)
		last_gs_command = cmd
	end
end

windower.register_event('unload', function()

end)