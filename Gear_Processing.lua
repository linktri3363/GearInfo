
function find_all_values(item)
	-- notice(item.id)
	local temp = check_for_augments(item)
	local augs = Extdata.decode(item).augments
	
	local item = res.items:with('id', item.id)
	
	if item.flags:contains('Equippable') then
	
		-- parse with the line breaks kept: they mark where conditional text ends
		local raw_description = 'none'
		if res.item_descriptions[item.id] then
			raw_description = res.item_descriptions:with('id', item.id ).en
			item.discription = string.gsub(raw_description, '\n', ' ') 
		else
			item.discription = 'none'
		end
		
		descript_table = T{}
		descript_table = desypher_description(raw_description, item)
		-- JSE earrings: bonus only when worn in the right ear
		local right_ear = slot_bonus_text(raw_description, 'Right ear')
		
		item.defined_job = T{}
		
		for k, v in pairs(item.jobs) do
			item.defined_job[k] = res.jobs:with('id', k ).ens	
		end
		
		item.defined_slots = T{}
		for k, v in pairs(item.slots) do
			item.defined_slots[k] = res.slots:with('id', k ).en	
		end
	
		local edited_item = T{en=item.en, id=item.id, category=item.category , discription = item.discription, jobs = item.defined_job, slots = item.defined_slots}
		
			--item_level
		if item.item_level then
			edited_item.item_level = item.item_level
		end
		
		if augs then edited_item.augments = augs end
		
		for k, v in pairs(descript_table) do
			edited_item[k] = v
		end
		if right_ear ~= '' then edited_item.right_ear_bonus = desypher_description(right_ear, item) end
		
		-- Check "Enhances \"Dual Wield\" effect" Gear for value
		for k, v in pairs(DW_Gear) do
			if item.id == k then
				if  edited_item['Dual Wield'] then
					edited_item['Dual Wield'] = edited_item['Dual Wield'] + v["Dual Wield"]
				else
					edited_item['Dual Wield'] = v["Dual Wield"]
				end
			end
		end
		
		-- Check Unity gear for stat and value.
		for k, v in pairs(Unity_rank) do
			if item.id == k then
				value = math.floor(((v['rank']['max'] - v['rank']['min'])/ 11) * (11 - (settings.player.rank -1))) + v['rank']['min']
				if edited_item[v['Unity Ranking']] then
					-- edited_item[v['Unity Ranking']] = edited_item[v['Unity Ranking']] + v.rank[settings.rank]
					edited_item[v['Unity Ranking']] = edited_item[v['Unity Ranking']] + value
					edited_item['Unity Ranking Bonus Applied'] = v['Unity Ranking'] .. ' + ' ..tostring(value)
				else
					-- edited_item[v['Unity Ranking']] = v['rank'][settings.rank]
					edited_item[v['Unity Ranking']] = value
					edited_item['Unity Ranking Bonus Applied'] = v['Unity Ranking'] .. ' + ' ..tostring(value)
				end 
			end
		end
		
		for k, v in pairs(Set_bonus_by_item_id) do
			if item.id == k then
				edited_item['Set Bonus'] = {["set id"] = v["set id"], ["bonus"] = v["bonus"] }
			end		
		end
		
		if item.category == 'Weapon' then
			for k,v in pairs(item) do
				-- if k == 'delay' then	
					-- edited_item[k] = tonumber(v)
				-- end
				if k == 'skill' then
					local skill = res.skills:with('id', v ).en
					edited_item[k] = skill
				end
			end
		end
		
		if temp then
			local temp_augments = T{}
			for k, v in pairs(temp) do
				temp_augments[k] = v
			end
			
			for k, v in pairs(temp_augments) do
				if edited_item[k] then
					edited_item[k] = edited_item[k] + v
				else
					edited_item[k] = v
				end
			end
		end

		return edited_item
	end
		
end

function check_for_augments(item)
	
	local augs = Extdata.decode(item).augments
	local item_t = res.items:with('id', item.id)
	local temp = T{}
	if augs then
		for k,v in pairs(augs) do
			
			if v:contains('Pet:') or v:contains('Wyvern:') or v:contains('Avatar:') then
			
			else
				for i, j in pairs(desypher_description(v, item_t)) do
					if temp[i] then
						temp[i] = temp[i] + j
					else
						temp[i] = j
					end
				end
			end
		end
		return temp
	else
		return nil
	end
	
end

-- Text after a condition label ("Set:", "Pet:", "Latent effect:", "Nighttime:",
-- "Campaign:", "Automaton:" ...) only applies some of the time, so it's left out.
-- Most labels cover everything after them; these cover only their own line.
local LINE_ONLY_LABELS = {'Additional effect', 'Dispense', 'Experience point bonus', 'Capacity point bonus',
	'Maximum duration', 'Maximum bonus', 'Trust'}

-- Where the first condition label on a line starts, and whether it only
-- covers that line. Colons inside quoted names ("Tachi: Kaiten") don't count.
local function condition_label(line)
	local pos = 1
	while true do
		local c = line:find(':', pos, true)
		if not c then return nil end
		local s = c - 1
		while s >= 1 and line:sub(s, s):match('[%a \'%.%(%)/%-"&]') do s = s - 1 end
		local raw = line:sub(s + 1, c - 1)
		local lead = raw:match('^%s*')
		local label = raw:match('^%s*(.-)%s*$')
		local _, quotes = label:gsub('"', '')
		if label ~= '' and quotes % 2 == 0 then
			for _, name in ipairs(LINE_ONLY_LABELS) do
				if label:sub(-#name) == name then return c - #name, true end
			end
			return s + 1 + #lead, false
		end
		pos = c + 1
	end
end

-- The part of a description (or augment) that always applies, on one line.
function always_on_text(text)
	text = text:gsub('DEF:%s*', 'DEF '):gsub('DMG:%s*', 'DMG '):gsub('Delay:%s*', 'Delay ')
	local out = {}
	for line in (text .. '\n'):gmatch('(.-)\r?\n') do
		local p, line_only = condition_label(line)
		if p then
			out[#out + 1] = line:sub(1, p - 1)
			if not line_only then break end
		else
			out[#out + 1] = line
		end
	end
	return table.concat(out, ' ')
end

-- Text of a bonus that only applies in one slot ("Right ear: ..." on the JSE
-- earrings), up to the next condition label. '' when there's none.
function slot_bonus_text(text, label)
	local i = text:find(label .. ':', 1, true)
	if not i then return '' end
	return always_on_text(text:sub(i + #label + 1))
end

function desypher_description(discription_string, item_t)
	
	discription_string = always_on_text(discription_string)

	-- Wordings for other stats that end in a word GearInfo looks for: turn
	-- them into tokens nothing matches, before the general replacements.
	discription_string = string.gsub(discription_string, '%a+ [Ee]lemental [Mm]agic [Aa]ccuracy', 'ELEM_MACC_')
	discription_string = string.gsub(discription_string, '%a+ [Ee]lemental "?Magic Atk%. Bonus"?', 'ELEM_MAB_')
	discription_string = string.gsub(discription_string, '[Ee]lemental [Mm]agic [Aa]ttack', 'ELEM_MATK_')
	discription_string = string.gsub(discription_string, '[Ww]eapon [Ss]kill [Aa]ccuracy', 'WS_ACC_')
	discription_string = string.gsub(discription_string, '[Ww]eapon [Ss]kill [Aa]cc%.', 'WS_ACC_')
	discription_string = string.gsub(discription_string, '[Mm]agic [Cc]ritical [Hh]it [Rr]ate', 'MAGIC_CRIT_')
	discription_string = string.gsub(discription_string, '[Mm]agic [Cc]rit%.%s?[Hh]it [Rr]ate', 'MAGIC_CRIT_')
	discription_string = string.gsub(discription_string, '[Ee]nemy [Cc]rit', 'ENEMY_CRIT_')
	discription_string = string.gsub(discription_string, '[Oo]cc%. maximizes [Mm]agic [Aa]ccuracy', 'OCC_MAX_MACC_')
	discription_string = string.gsub(discription_string, 'Double Attack', 'DOUBLE_ATTACK_')
	discription_string = string.gsub(discription_string, 'Triple Attack', 'TRIPLE_ATTACK_')
	discription_string = string.gsub(discription_string, 'Quadruple Attack', 'QUADRUPLE_ATTACK_')
	discription_string = string.gsub(discription_string, '[Ss]ynergy [Dd]amage [Tt]aken', 'SYNERGY_DT_')
	discription_string = string.gsub(discription_string, '[Aa]nnuls [Mm]agic [Dd]amage [Tt]aken', 'ANNUL_MDT_')
	discription_string = string.gsub(discription_string, '[Aa]nnuls [Dd]amage [Tt]aken', 'ANNUL_DT_')
	discription_string = string.gsub(discription_string, '[Aa]bsorbs [Mm]agic [Dd]amage [Tt]aken', 'ABSORB_MDT_')
	discription_string = string.gsub(discription_string, '[Cc]onverts [Dd]amage [Tt]aken', 'CONVERT_DT_')
	-- '"Spirit Jump" Attack+20', '"Barrage" Accuracy+10', '"Counter" Critical hit rate+5%'
	discription_string = string.gsub(discription_string, '(%b"") [Aa]ttack', '%1 ABILITY_ATK_')
	discription_string = string.gsub(discription_string, '(%b"") [Aa]ccuracy', '%1 ABILITY_ACC_')
	discription_string = string.gsub(discription_string, '(%b"") [Cc]ritical', '%1 ABILITY_CRIT_')

	-- string that need modifying to stop clashing
	discription_string = string.gsub(discription_string, 'Ranged Accuracy%s?', 'Ranged_accuracy') 
	discription_string = string.gsub(discription_string, 'Rng.%s?Acc.%s?', 'Ranged_accuracy')  
	discription_string = string.gsub(discription_string, 'R%. Accuracy%s?', 'Ranged_accuracy')
	discription_string = string.gsub(discription_string, 'Ranged Acc%.%s?', 'Ranged_accuracy')
	discription_string = string.gsub(discription_string, 'Ranged Atk%.%s?', 'Ranged_attack')
	discription_string = string.gsub(discription_string, 'Ranged Attack%s?', 'Ranged_attack') 
	discription_string = string.gsub(discription_string, 'Rng.%s?Atk.%s?', 'Ranged_attack') 
	
	discription_string = string.gsub(discription_string, 'Magic Attack Bonus', 'Magic Atk. Bonus')
	discription_string = string.gsub(discription_string, '[Mm]agic [Aa]ccuracy%s?', 'Magic_accuracy')
	discription_string = string.gsub(discription_string, 'Mag.%s?Acc.%s?', 'Magic_accuracy') 	
	discription_string = string.gsub(discription_string, 'Magic Acc.%s?', 'Magic_accuracy') 
	discription_string = string.gsub(discription_string, 'M%. Accuracy%s?', 'Magic_accuracy')
	discription_string = string.gsub(discription_string, 'M%. Acc%.%s?', 'Magic_accuracy')
	
	discription_string = string.gsub(discription_string, '\"Magic Atk. Bonus\"', 'Magic Atk. Bonus' )
	discription_string = string.gsub(discription_string, 'Magic Atk%. Bonus"', 'Magic Atk. Bonus' )
	discription_string = string.gsub(discription_string, '\"Mag.%s?Atk.%s?Bns.\"', 'Magic Atk. Bonus' ) 
	discription_string = string.gsub(discription_string, '\"Mag%.%s?Atk%.%s?Bonus\"', 'Magic Atk. Bonus' )
	discription_string = string.gsub(discription_string, '\"M%.%s?Atk%.%s?B%.\"', 'Magic Atk. Bonus' )
	discription_string = string.gsub(discription_string, 'Magic Attack', 'MAGIC_ATTACK_')
	
	discription_string = string.gsub(discription_string, 'Magic Evasion', 'Magic_evasion' )
	discription_string = string.gsub(discription_string, 'Magic Evastion', 'Magic_evasion' )
	discription_string = string.gsub(discription_string, 'Mag%.%s?Evasion', 'Magic_evasion' )
	discription_string = string.gsub(discription_string, 'Mag%.%s?Eva%.', 'Magic_evasion' )
	discription_string = string.gsub(discription_string, 'Magic Eva%.', 'Magic_evasion' )
	discription_string = string.gsub(discription_string, 'Eva%.', 'Evasion' )  -- augments: "Eva.+15"
	-- "Magic Def. Bonus" and its other wordings (augments: "Mag.Def.Bns.")
	discription_string = string.gsub(discription_string, '"Magic%.? Def%.? Bonus"', 'Magic_def_bonus' )
	discription_string = string.gsub(discription_string, '"Mag%.%s?Def%.%s?Bo?n?u?s%.?"', 'Magic_def_bonus' )
	discription_string = string.gsub(discription_string, '"Mag%.%s?Def%.%s?Bns%."', 'Magic_def_bonus' )
	discription_string = string.gsub(discription_string, '"M%.%s?Def%.%s?B%."', 'Magic_def_bonus' )
	discription_string = string.gsub(discription_string, 'Magic Defense%s?([+-]%d)', 'Magic_def_bonus%1' )

	discription_string = string.gsub(discription_string, '"?Store TP"?', 'Store_TP')
	
	-- Spell interruption rate: worded "Spell interruption rate -11%",
	-- "Spell interruption rate down 10%" or "down -10%", sometimes in quotes.
	discription_string = string.gsub(discription_string, '"?[Ss]pell [Ii]nterruption [Rr]ate [Dd]own"?', 'SIRD_')
	discription_string = string.gsub(discription_string, '"?[Ss]pell [Ii]nterruption [Rr]ate"?', 'SIRD_')
	discription_string = string.gsub(discription_string, 'SIRD_', 'Spell interruption rate down')

	discription_string = string.gsub(discription_string, '[Cc]rit%.%s?[Hh]it [Dd]amage', 'Critical hit damage' )
	discription_string = string.gsub(discription_string, '[Cc]rit%.%s?[Hh]it [Rr]ate', 'Critical hit rate' )
	discription_string = string.gsub(discription_string, '[Cc]ritical [Hh]it [Dd]amage', 'Critical hit damage' )
	discription_string = string.gsub(discription_string, '[Cc]ritical [Hh]it [Rr]ate', 'Critical hit rate' )

	-- Damage taken. Descriptions and augments aren't consistent about capitals
	-- ("Magic Damage taken-2%"), so match either case; the specific kinds must
	-- be replaced before plain "Damage taken" or they'd be counted as general DT.
	discription_string = string.gsub(discription_string, '[Pp]hysical [Dd]amage [Tt]aken II', 'PDT_2' )
	discription_string = string.gsub(discription_string, '[Pp]hysical [Dd]amage [Tt]aken', 'PDT' )
	discription_string = string.gsub(discription_string, '[Pp]hys%.%s?[Dd]mg%.%s?[Tt]aken', 'PDT' )
	discription_string = string.gsub(discription_string, '[Bb]reath [Dd]amage [Tt]aken', 'BDT' )
	discription_string = string.gsub(discription_string, '[Bb]reath [Dd]mg%.%s?[Tt]aken', 'BDT' )
	discription_string = string.gsub(discription_string, '[Mm]agic [Dd]amage [Tt]aken II', 'MDT_2' )
	discription_string = string.gsub(discription_string, '[Mm]agic [Dd]amage [Tt]aken', 'MDT' )
	discription_string = string.gsub(discription_string, '[Mm]agic [Dd]mg%.%s?[Tt]aken', 'MDT' )
	discription_string = string.gsub(discription_string, '[Dd]amage [Tt]aken II', 'DT_II_' )
	discription_string = string.gsub(discription_string, '[Dd]amage [Tt]aken', 'D_T' )
	
	discription_string = string.gsub(discription_string, 'Weapon skill DEX', 'WS_dex' )
	
	discription_string = string.gsub(discription_string,  "Hand%-to%-hand skill",  "Hand-to-Hand skill")
	discription_string = string.gsub(discription_string,  "Great Axe skill",  "Great axe skill")
	discription_string = string.gsub(discription_string,  "Great Katana skill",  "Great katana skill")
	discription_string = string.gsub(discription_string,  "Great Sword skill",  "Great sword skill")

	local valid_strings = L{'Delay','DEF','HP','MP','STR','DEX','VIT','AGI','INT','MND','CHR',
								'Accuracy','Acc.','Attack','Atk.',
								'Ranged_accuracy', 'Ranged_attack',
								'Magic_accuracy', 'Magic Atk. Bonus', 'Magic_evasion', 'Magic_def_bonus',
								'Haste','\"Slow\"','Store_TP','\"Dual Wield\"','\"Fast Cast\"','\"Martial Arts\"',
								'DMG','PDT','MDT','BDT','D_T','MDT_2','PDT_2',
								'Evasion',
								'Critical hit damage' ,'Critical hit rate', 
								"Hand%-to%-Hand skill", "Dagger skill", "Sword skill", "Great sword skill", "Axe skill", "Great axe skill",  "Scythe skill", "Polearm skill", 
								"Katana skill", "Great katana skill", "Club skill",  "Staff skill", "Archery skill", "Marksmanship skill" , "Throwing skill","Guarding skill","Evasion skill","Shield skill","Parrying skill",
								"Divine Magic skill","Healing Magic skill","Enhancing Magic skill","Enfeebling Magic skill","Elemental Magic skill","Dark Magic skill","Summoning Magic skill","Ninjutsu skill","Singing skill",
								"Stringed Instrument skill","Wind Instrument skill","Blue Magic skill","Geomancy skill","Handbell skill",
								"Phalanx",'Spell interruption rate down','All magic skills','All skills','Combat skills','Magic skills',
								}
	
	local temp_table = T{}
	local temp_key = { 
		['Delay'] = 'delay',
		["Acc."] = "Accuracy",
		["Atk."] = 'Attack',
		['\"Slow\"'] = 'Slow',
		['Store_TP'] = 'Store TP', 
		['\"Dual Wield\"'] = 'Dual Wield' ,
		['\"Fast Cast\"'] = 'Fast Cast' ,
		['Magic_accuracy'] = 'Magic Accuracy' , 
		['Ranged_accuracy'] =  'Ranged Accuracy' ,
		['Ranged_attack'] =  'Ranged Attack' ,
		['Magic_evasion'] = 'Magic Evasion',
		['Magic_def_bonus'] = 'Magic Def. Bonus',
		["Great axe skill"] = "Great Axe skill" ,
		["Great katana skill"] = "Great Katana skill",
		["Great sword skill"] = "Great Sword skill",
		['DMG'] = 'damage',
		['D_T'] = 'DT',
		['MDT_2'] = 'MDT2',
		['PDT_2'] = 'PDT2',
		['\"Martial Arts\"'] = 'Martial Arts',
		['WS_dex'] = 'Weapon skill DEX',
		['\"Quadruple Attack\"'] = 'Quadruple Attack',
		['\"Triple Attack\"'] = 'Triple Attack',
		['\"Double Attack\"'] = 'Double Attack',
	}
	
	for k, v in pairs(valid_strings) do
		-- v = DEF etc
		pattern = "("..v.."):?%s?([+-]?%d+)"
		for key , val in discription_string:gmatch(pattern) do
			
			if key == 'Spell interruption rate down' then
				-- written both as "down 10%" and "down -10%"
				temp_table[key] = (temp_table[key] or 0) + math.abs(tonumber(val))
			elseif temp_key[key] then
				-- add up: the same stat can appear twice ("Accuracy+10 ... Acc.+5")
				temp_table[temp_key[key]] = (temp_table[temp_key[key]] or 0) + tonumber(val)
			else
				temp_table[key] = (temp_table[key] or 0) + tonumber(val)
			end
			-- if item_t then
				-- if item_t.id == 20540 then
					-- notice('('..discription_string .. ') '..key .. ' ' ..val)
				-- end
			-- end
		end
	end
	return temp_table
end

function get_equip_stats(equipment_table)

	local stat_table = { ['Haste'] = 0, ['Slow'] = 0, ['Dual Wield'] = 0, ['Store TP'] = 0, ['Accuracy'] = 0, ['Attack'] = 0, ['Ranged Accuracy'] = 0, ['Ranged Attack'] = 0,
									['Evasion'] = 0,
									['Magic Accuracy'] = 0, ['Magic Atk. Bonus'] = 0, ['Magic Evasion'] = 0, ['Magic Def. Bonus'] = 0,

									['DT'] = 0, ['PDT'] = 0, ['PDT2'] = 0, ['MDT'] = 0, ['MDT2'] = 0, ['BDT'] = 0,
									['DEF'] = 0, ['Spell interruption rate down'] = 0,
							 
									["MND"]=0, ["AGI"]=0, ["DEX"]=0, ["VIT"]=0, ["STR"]=0, ["INT"]=0,  ["CHR"]=0, 
							 
									["Hand-to-Hand skill"]=0, ["Dagger skill"]=0, ["Sword skill"]=0, ["Great Sword skill"]=0, ["Axe skill"]=0, ["Great Axe skill"]=0, ["Scythe skill"]=0, ["Polearm skill"]=0, 
									["Katana skill"]=0, ["Great Katana skill"]=0,["Club skill"]=0,["Staff skill"]=0,["Archery skill"]=0,["Marksmanship skill"]=0,["Throwing skill"]=0,['Combat skills']=0,
									
									['Evasion skill'] = 0,
									
									['main'] = {['skill'] = '', value = 0}, ['sub'] = {['skill'] = '', value = 0}, ['range'] = {['skill'] = '', value = 0}, ['ammo'] = {['skill'] = '', value = 0},
								}
								
	local melee_skills = L{"Hand-to-Hand skill", "Dagger skill", "Sword skill", "Great Sword skill", "Axe skill", "Great Axe skill", "Scythe skill", "Polearm skill", "Katana skill", "Great Katana skill", "Club skill", "Staff skill"}
	local ranged_skills = L{"Archery skill", "Marksmanship skill", "Throwing skill"}
							
	local set_bonus = {}
	
	if type(equipment_table) ~= 'table' or equipment_table == nil then
		error('get_equip_stats() function went wrong')
		return stat_table
	else	
		for equip_slot, equipped_item in pairs(equipment_table) do
			--log(equip_slot)
			for key, value in pairs(equipped_item) do
				--if equip_slot == 'main' then log(key) end
				if stat_table[key] or (key == 'skill' and stat_table[value..' skill']) then
					if equipped_item["category"]=="Weapon" then
						if equipped_item['skill'] then
							stat_table[equip_slot]['skill'] =  equipped_item['skill']
							if 	equipped_item[equipped_item['skill'] ..' skill'] then
								stat_table[equip_slot].value =  equipped_item[equipped_item['skill'] ..' skill']
							end
						end
						if not melee_skills:contains(key) and not ranged_skills:contains(key) and not (key == 'skill' and stat_table[value..' skill']) then
							if key == 'Haste' then
								stat_table['Haste'] = stat_table['Haste'] + math.floor(value / 100 * 1024)
							elseif key == 'Slow' then
								stat_table['Haste'] = stat_table['Haste'] - math.floor(value / 100 * 1024)
							elseif key == 'Combat skills' then
								stat_table['main'].value = stat_table['main'].value + value
								stat_table['sub'].value = stat_table['sub'].value + value
								stat_table['range'].value = stat_table['range'].value + value
								stat_table['ammo'].value = stat_table['ammo'].value + value
							else
								stat_table[key] = stat_table[key] + value
							end
						end
					else
						if key == 'Haste' then
							stat_table['Haste'] = stat_table['Haste'] + math.floor(value / 100 * 1024)
						elseif key == 'Slow' then
							stat_table['Haste'] = stat_table['Haste'] - math.floor(value / 100 * 1024)
						elseif key == 'Combat skills' then
							stat_table['main'].value = stat_table['main'].value + value
							stat_table['sub'].value = stat_table['sub'].value + value
							stat_table['range'].value = stat_table['range'].value + value
							stat_table['ammo'].value = stat_table['ammo'].value + value
						else
							stat_table[key] = stat_table[key] + value
						end
					end
				elseif equip_slot == 'main' and equipped_item.en == '' then
					stat_table['main']['skill'] = 'Hand-to-Hand'
				end
				if key == "Set Bonus" then
					if type(value["set id"]) == 'table' then
						for i, j  in pairs(value["set id"]) do
							if set_bonus[j]  then
								set_bonus[j] = set_bonus[j] + 1
							else
								set_bonus[j]  = 1
							end
						end
					else
						if set_bonus[value["set id"]] then
							set_bonus[value["set id"]] = set_bonus[value["set id"]] + 1
						else
							set_bonus[value["set id"]]  = 1
						end
					end
				end
			end
		end

		for k, v in pairs(set_bonus) do
			if v > 1 then
				if v >= Set_bonus_by_Set_ID[k]["minimum peices"] then
					if Set_bonus_by_Set_ID[k]["bonus"][v] then
						for key, value in pairs(Set_bonus_by_Set_ID[k]["bonus"][v]) do
							if stat_table[key] then
								stat_table[key] = stat_table[key] + value
							end
						end
					end
				end
			end
		end
	end
	-- table.vprint(stat_table['main'])
	stat_table['Haste'] = stat_table['Haste'] + manual_ghaste
	stat_table['Dual Wield'] = stat_table['Dual Wield'] + manual_dw
	stat_table['Store TP'] = stat_table['Store TP'] + manual_stp
	
	return stat_table
	
end

function get_player_acc(stat_table)
	
	local stat_table = stat_table
	
	for skill_name, value in pairs(player_base_skills) do
		--log(stat_table['range'].skill:lower())
		--notice(main_hand.skill)
		--log(skill_name  .. ' | ' .. string.gsub(stat_table['main'].skill:lower(), ' ', '_'))
		if skill_name == string.gsub(stat_table['main'].skill:lower(), ' ', '_') then
			--log(stat_table['main'].value..'  ' ..value.. '  '..stat_table[stat_table['main'].skill .. ' skill'])
			
			stat_table['main'].value = stat_table['main'].value + value  + stat_table[stat_table['main'].skill .. ' skill']
		end
		if skill_name == string.gsub(stat_table['sub'].skill:lower(), ' ', '_') then
			stat_table['sub'].value = stat_table['sub'].value + value + stat_table[stat_table['sub'].skill .. ' skill']
		end
		if skill_name == string.gsub(stat_table['range'].skill:lower(), ' ', '_') and player.equipment.range['damage'] then
			stat_table['range'].value = stat_table['range'].value + value + stat_table[stat_table['range'].skill .. ' skill']
		end
		if skill_name == string.gsub(stat_table['ammo'].skill:lower(), ' ', '_') and player.equipment.ammo['damage'] then
			stat_table['ammo'].value = stat_table['ammo'].value + value + stat_table[stat_table['ammo'].skill .. ' skill']
		end
	end
	
	if player.stats then
		for stat, value in pairs(player.stats) do
			if stat_table[stat] then 
				stat_table[stat] = stat_table[stat] + value 
			end	
		end
	end
	-- Stat bonuses the server applies that GearInfo doesn't model (see 0x061)
	if player.stats_other then
		for stat, value in pairs(player.stats_other) do
			if stat_table[stat] then
				stat_table[stat] = stat_table[stat] + value
			end
		end
	end

	
	stat_table = get_blue_mage_stats_from_equipped_spells(stat_table)
	
	local Total_acc = {main = 0, sub = 0, range = 0, ammo = 0, dex = 0, agi = 0}
	local main_acc_skill = acc_from_skill(stat_table['main'].value)
	local sub_acc_skill = acc_from_skill(stat_table['sub'].value )
	local ranged_acc_skill = racc_from_skill(stat_table['range'].value )
	local ammo_acc_skill = racc_from_skill(stat_table['ammo'].value )
	Total_acc.dex = math.floor(stat_table['DEX'] * 0.75)
	Total_acc.agi = math.floor(stat_table['AGI'] * 0.75)
	
	local merit_acc = Merits and Merits.accuracy() or 0
	Total_acc.main = main_acc_skill + math.floor((stat_table['DEX']+ Buffs_inform['DEX']) * 0.75) + stat_table['Accuracy'] + get_player_acc_from_job() + Buffs_inform['Accuracy'] + merit_acc
	Total_acc.main = Total_acc.main + Food.apply('Accuracy', Total_acc.main, 'Acc')

	if player.equipment.sub.id ~= 0 and player.equipment.sub.category == 'Weapon' and player.equipment.sub.damage then
		Total_acc.sub = sub_acc_skill + math.floor((stat_table['DEX']+ Buffs_inform['DEX']) * 0.75) + stat_table['Accuracy'] + get_player_acc_from_job() + Buffs_inform['Accuracy'] + merit_acc
		Total_acc.sub = Total_acc.sub + Food.apply('Accuracy', Total_acc.sub)
	else
		Total_acc.sub = 0
	end
	if player.equipment.range.id ~= 0 and player.equipment.range.category == 'Weapon' and player.equipment.range['damage'] then
		Total_acc.range = ranged_acc_skill + math.floor((stat_table['AGI']+ Buffs_inform['AGI']) * 0.75) + stat_table['Ranged Accuracy'] + get_player_acc_from_job() + Buffs_inform['Ranged Accuracy']
		Total_acc.range = Total_acc.range + Food.apply('Ranged Accuracy', Total_acc.range, 'RAcc')
	else
		Total_acc.range = 0
	end
	if player.equipment.ammo.id ~= 0 and player.equipment.ammo.category == 'Weapon' and player.equipment.ammo['damage'] then
		Total_acc.ammo = ammo_acc_skill + math.floor((stat_table['AGI']+ Buffs_inform['AGI']) * 0.75) + stat_table['Ranged Accuracy'] + get_player_acc_from_job() + Buffs_inform['Ranged Accuracy']
		Total_acc.ammo = Total_acc.ammo + Food.apply('Ranged Accuracy', Total_acc.ammo, 'RAcc')
	else
		Total_acc.ammo = 0
	end
	
	--notice('Main Acc = '.. Total_acc.main .. ' | Off hand Acc = '.. Total_acc.sub .. ' | Ranged Acc = '.. Total_acc.range .. ' | ammo Acc = '.. Total_acc.ammo)
	--log('Dex = '.. stat_table['DEX'] .. ' | Main skill  = '.. stat_table['main'].value .. ' | Sub skill = '.. stat_table['sub'].value .. ' | job acc = ' ..get_player_acc_from_job() .. ' | gear acc = ' .. stat_table['Accuracy'])
	--log('Agi = '.. stat_table['AGI'] .. ' | Range skill  = '.. stat_table['range'].value .. ' | Ammo skill = '.. stat_table['ammo'].value .. ' | job acc = ' ..get_player_acc_from_job().. ' | gear r.acc = ' .. stat_table['Ranged Accuracy'])
	
	--log(main_acc_skill.. ' ' .. item_acc .. ' ' .. get_player_acc_from_job() .. ' ' .. main_hand.value .. ' ' .. skill_from_gear_main .. ' ' ..item_dex .. ' ' .. player_dex )
	--log(ammo_acc_skill.. ' ' .. item_racc .. ' ' .. get_player_acc_from_job() .. ' ' .. ammo.value .. ' ' .. skill_from_gear_ammo .. ' ' ..item_agi .. ' ' .. player_agi )	
	return Total_acc
end

function get_player_att(stat_table)
	
	local stat_table = stat_table
	
	local two_handers ={ ["Great Sword"]=0, ["Great Axe"]=0, ["Scythe"]=0, ["Polearm"]=0, ["Great Katana"]=0,["Staff"]=0}
								
	--stat_table = get_blue_mage_stats_from_equipped_spells(stat_table)
	
	local Total_att = {main = 0, sub = 0, range = 0, ammo = 0, str = 0}
	
	
	-- Attack (2H) 
	if table.containskey(two_handers, stat_table['main']['skill']) then
		local base_attack = 8 + stat_table['main'].value + stat_table['STR'] + Buffs_inform['STR'] + stat_table['Attack'] + get_player_att_from_job() + Buffs_inform['Attack']
		local multi = (Buffs_inform['Attack perc'] + Buffs_inform['Melee Attack perc']) / 1024
		local BA_multi = math.floor(base_attack * (1 + get_smite() + multi))
		Total_att.main = BA_multi + Food.apply('Attack', BA_multi, 'Att')
		--print(base_attack, get_smite(), multi, Buffs_inform['Attack perc'])
	-- Attack (H2H)
	elseif stat_table['main']['skill'] == 'Hand-to-Hand' then
		local base_attack = 8 + stat_table['main'].value + stat_table['STR'] + Buffs_inform['STR'] + stat_table['Attack'] + get_player_att_from_job() + Buffs_inform['Attack']
		local multi = (Buffs_inform['Attack perc'] + Buffs_inform['Melee Attack perc']) / 1024
		local BA_multi = math.floor(base_attack * (1 + get_smite() + multi))
		Total_att.main = BA_multi + Food.apply('Attack', BA_multi, 'Att')
	-- Attack (1H main)
	else
		local base_attack = 8 + stat_table['main'].value + stat_table['STR'] + Buffs_inform['STR'] + stat_table['Attack'] + get_player_att_from_job() + Buffs_inform['Attack']
		local multi = (Buffs_inform['Attack perc'] + Buffs_inform['Melee Attack perc']) / 1024
		local BA_multi = math.floor(base_attack * (1 + multi))
		Total_att.main = BA_multi + Food.apply('Attack', BA_multi, 'Att')
	end
	
	-- Attack (1H sub)
	if player.equipment.sub.id ~= 0 and player.equipment.sub.category == 'Weapon' and player.equipment.sub.damage then
		local base_attack = 8 + stat_table['sub'].value + math.floor( (stat_table['STR'] + Buffs_inform['STR']) / 2) + stat_table['Attack'] + get_player_att_from_job() + Buffs_inform['Attack']
		local multi = (Buffs_inform['Attack perc'] + Buffs_inform['Melee Attack perc']) / 1024
		local BA_multi = math.floor(base_attack * (1 + multi))
		Total_att.sub = BA_multi + Food.apply('Attack', BA_multi)
	end
	-- Ranged Attack
	if player.equipment.range.id ~= 0 and player.equipment.range.category == 'Weapon' and player.equipment.range['damage'] then
		local base_attack = 8 + stat_table['range'].value + stat_table['STR'] + Buffs_inform['STR'] + stat_table['Ranged Attack'] + get_player_att_from_job() + Buffs_inform['Attack'] + Buffs_inform['Ranged Attack']
		local multi = (Buffs_inform['Attack perc'] + Buffs_inform['Ranged Attack perc']) / 1024
		local BA_multi = math.floor(base_attack * (1 + multi))
		Total_att.range = BA_multi + Food.apply('Ranged Attack', BA_multi, 'RAtt')
	end
	
	if player.equipment.range.id == 0 and player.equipment.ammo.id ~= 0 and player.equipment.ammo.category == 'Weapon' and player.equipment.ammo['damage'] then
		local base_attack = 8 + stat_table['ammo'].value + stat_table['STR'] + Buffs_inform['STR'] + stat_table['Ranged Attack'] + get_player_att_from_job() + Buffs_inform['Attack'] + Buffs_inform['Ranged Attack']
		local multi = (Buffs_inform['Attack perc'] + Buffs_inform['Ranged Attack perc']) / 1024
		local BA_multi = math.floor(base_attack * (1 + multi))
		Total_att.ammo = BA_multi + Food.apply('Ranged Attack', BA_multi, 'RAtt')
	end
	
	return Total_att
end

function get_smite()
	
	local main_job_smite = 0
	local sub_job_smite = 0
	
	if player.sub_job then
		if player.sub_job:upper() == 'DRK' then
			if player.sub_job_level < 35 and  player.sub_job_level > 14 then sub_job_smite = 0.097
			elseif player.sub_job_level > 34 then sub_job_smite = 0.15
			end
		elseif player.sub_job:upper() == 'WAR' then
			if player.sub_job_level > 34 then sub_job_smite = 0.097
			end
		elseif player.sub_job:upper() == 'MNK' then
			if player.sub_job_level > 39 then sub_job_smite = 0.097
			end
		elseif player.sub_job:upper() == 'DRG' then
			if player.sub_job_level > 39 then sub_job_smite = 0.097
			end
		end
	end
	
	if player.main_job:upper() == 'DRK' then
		if player.main_job_level < 35 and  player.main_job_level > 14 then main_job_smite = 0.097
		elseif player.main_job_level < 55 and  player.main_job_level > 34 then main_job_smite = 0.15
		elseif player.main_job_level < 75 and  player.main_job_level > 54 then main_job_smite = 0.199
		elseif player.main_job_level < 95 and  player.main_job_level > 74 then main_job_smite = 0.25
		elseif player.main_job_level > 94 then main_job_smite = 0.296
		end
	elseif player.main_job:upper() == 'WAR' then
		if player.main_job_level < 65 and  player.main_job_level > 34 then main_job_smite = 0.097
		elseif player.main_job_level < 95 and  player.main_job_level > 64 then main_job_smite = 0.15
		elseif player.main_job_level > 94 then main_job_smite = 0.199
		end
	elseif player.main_job:upper() == 'MNK' then
		if player.main_job_level < 80 and  player.main_job_level > 39 then main_job_smite = 0.097
		elseif player.main_job_level > 79 then main_job_smite = 0.15
		end
	elseif player.main_job:upper() == 'DRG' then
		if player.main_job_level < 80 and  player.main_job_level > 39 then main_job_smite = 0.097
		elseif player.main_job_level > 79 then main_job_smite = 0.15
		end
	elseif player.main_job:upper() == 'PUP' then
		if player.main_job_level > 59 then main_job_smite = 0.097
		end
	end
	
	if sub_job_smite > main_job_smite then
		return sub_job_smite
	else
		return main_job_smite
	end

end

function get_player_evasion(stat_table)
	
	local stat_table = stat_table
	
	if player_base_skills['evasion'] then 
		--notice('in')
		stat_table['Evasion skill'] = stat_table['Evasion skill'] + player_base_skills['evasion']
		--notice(stat_table['Evasion skill']..' '..player_base_skills['evasion'])
	end
	
	--stat_table = get_blue_mage_stats_from_equipped_spells(stat_table)
	
	--notice(stat_table['AGI'] .. ' | ' .. stat_table['Evasion skill'] .. ' | ' .. eva_from_skill(stat_table['Evasion skill'] ) .. ' | ' .. get_player_eva_from_job().. ' | ' .. stat_table['Evasion'])
	local evasion = math.floor( (stat_table['AGI'] + Buffs_inform['AGI'])/2 ) + ( eva_from_skill(stat_table['Evasion skill'] ) ) + ( get_player_eva_from_job() + stat_table['Evasion']) + Buffs_inform['Evasion']
	evasion = evasion + Food.apply('Evasion', evasion, 'Eva')
	return evasion
end

function get_player_defence(stat_table)
	
	local stat_table = stat_table
	local defence = 0
	--notice(stat_table['AGI'] .. ' | ' .. stat_table['Evasion skill'] .. ' | ' .. eva_from_skill(stat_table['Evasion skill'] ) .. ' | ' .. get_player_eva_from_job().. ' | ' .. stat_table['Evasion'])
	if player.main_job_level < 51 then
		defence = math.floor(3*(stat_table['VIT'] + Buffs_inform['VIT']) /2) + player.main_job_level + 8
	elseif player.main_job_level > 50 and player.main_job_level < 61 then
		defence = math.floor(3*(stat_table['VIT'] + Buffs_inform['VIT'])/2) + (2 * player.main_job_level ) - 42
	elseif player.main_job_level > 60 and player.main_job_level < 90 then
		defence = math.floor(3*(stat_table['VIT'] + Buffs_inform['VIT'])/2) + ( player.main_job_level ) + 18
	else
		defence = math.floor(3*(stat_table['VIT'] + Buffs_inform['VIT'])/2) + ( player.main_job_level ) + 18 + math.floor( (player.main_job_level - 89) / 2 )
	end
	defence = defence + stat_table['DEF'] + get_player_def_from_job() + Buffs_inform['DEF']
	local multi = Buffs_inform['Defence perc'] / 1024
	defence = math.floor(defence * (1 + multi))
	return defence
end

function get_blue_mage_stats_from_equipped_spells(stat_table)

	local spells_set = T(windower.ffxi.get_mjob_data().spells):filter(function(id) return id ~= 512 end):map(function(id) return id end)
	
	for key, spell_id in pairs(spells_set) do
		for stat, value in pairs(Blu_spells[spell_id]) do
			if stat_table[stat] then 
				stat_table[stat] = stat_table[stat] + value 
			end
		end
	end

	return stat_table
end

function get_player_skill_in_gear(equip)
	
	player_base_skills = table.copy(player.skills or {})
	
	-- string.gsub(sub_hand.skill, ' ', '_')
	local combat_skills = L{"hand_to_hand", "dagger", "sword", "great_sword", "axe", "great_axe",  "scythe", "polearm", 
										"katana", "great_katana", "club",  "staff", "archery", "marksmanship" , "throwing","guard","evasion","shield","parrying",}
	local magic_skills = L{"divine_magic","healing_magic","enhancing_magic","enfeebling_magic","elemental_magic","dark_magic","summoning_magic",
									"ninjutsu","singing","stringed_instrument","wind_instrument","blue_magic","geomancy","handbell"}
	local skills = L{"Hand-to-Hand skill", "Dagger skill", "Sword skill", "Great sword skill", "Axe skill", "Great axe skill",  "Scythe skill", "Polearm skill", 
							"Katana skill", "Great katana skill", "Club skill",  "Staff skill", "Archery skill", "Marksmanship skill" , "Throwing skill","Guard skill","Evasion skill","Shield skill","Parrying skill",
							"Divine Magic skill","Healing Magic skill","Enhancing Magic skill","Enfeebling Magic skill","Elemental Magic skill","Dark Magic skill","Summoning Magic skill","Ninjutsu skill","Singing skill",
							"Stringed Instrument skill","Wind Instrument skill","Blue Magic skill","Geomancy skill","Handbell skill",'All magic skills','Combat skills','Magic skills',
							}
	
	if equip then
		for slot ,item in pairs(equip) do
			if slot == 'main' or slot == 'sub' or slot == 'range' or slot == 'ammo' then
				if item.category == 'Weapon' then
					-- Item level weapons' own skill bonuses aren't in the reported skill (the game
					-- hides them), so only other weapons' bonuses are taken out.
					do
						if item.item_level == nil or item.item_level < 100 then
							for stat_key, value in pairs(item) do
								if skills:contains(stat_key) then
									str = string.gsub(stat_key, ' skill', '')
									if player_base_skills[string.gsub(str, ' ', '_'):lower()] then
										player_base_skills[string.gsub(str, ' ', '_'):lower()] = player_base_skills[string.gsub(str, ' ', '_'):lower()] - value
										-- notice('value 1 = ' .. value)
										-- break
									elseif player_base_skills['hand_to_hand'] and stat_key == "Hand-to-Hand skill" then
										player_base_skills['hand_to_hand'] = player_base_skills['hand_to_hand'] - value
									elseif stat_key == "Combat skills" then
										for k, player_skill in pairs(player_base_skills) do
											if combat_skills:contains(k) then
												player_base_skills[k] = player_base_skills[k] - value
											end
										end
									elseif stat_key == 'All magic skills' or stat_key == 'Magic skills' then
										for k, player_skill in pairs(player_base_skills) do
											if magic_skills:contains(k) then
												player_base_skills[k] = player_base_skills[k] - value
											end
										end
									end
								end
							end
						end
					end
				end
			else
				for stat_key, value in pairs(item) do
					if skills:contains(stat_key) then
						str = string.gsub(stat_key, ' skill', '')
						if player_base_skills[string.gsub(str, ' ', '_'):lower()] then
							player_base_skills[string.gsub(str, ' ', '_'):lower()] = player_base_skills[string.gsub(str, ' ', '_'):lower()] - value
							-- notice('value 2 = ' .. value .. ' for item: ' .. item.en)
							-- break
						elseif player_base_skills['hand_to_hand'] and stat_key == "Hand-to-Hand skill" then
							player_base_skills['hand_to_hand'] = player_base_skills['hand_to_hand'] - value
						elseif stat_key == "Combat skills" then
							for k, player_skill in pairs(player_base_skills) do
								if combat_skills:contains(k) then
									player_base_skills[k] = player_base_skills[k] - value
								end
							end
						elseif stat_key == 'All magic skills' or stat_key == 'Magic skills' then
							for k, player_skill in pairs(player_base_skills) do
								if magic_skills:contains(k) then
									player_base_skills[k] = player_base_skills[k] - value
								end
							end
						end
					end
				end
			end
		end
	end
	-- notice(player_base_skills.sword)
end
	
function acc_from_skill(skill)
	
	if skill < 200 then return skill end
	if skill < 400 and skill > 199 then return (math.floor((skill -200) * 0.9) + 200) end
	if skill < 600 and skill > 399 then return (math.floor((skill -400) * 0.8) + 380) end
	if skill > 599 then return (math.floor((skill -600) * 0.9) + 540) end

end

function racc_from_skill(skill)
	
	if skill < 200 then return skill end
	if skill < 400 and skill > 199 then return (math.floor((skill -200) * 0.9) + 200) end
	if skill < 600 and skill > 399 then return (math.floor((skill -400) * 0.8) + 380) end
	if skill > 599 then return (math.floor((skill -600) * 0.9) + 540) end

end

function eva_from_skill(skill)
	
	if skill < 200 then return skill end
	if skill < 400 and skill > 199 then return (math.floor((skill -200) * 0.9) + 200) end
	if skill < 600 and skill > 399 then return (math.floor((skill -400) * 0.8) + 380) end
	if skill > 599 then return (math.floor((skill -600) * 0.9) + 540) end

end

-- ---------------------------------------------------------------------------
-- Job traits and job point gifts for Accuracy, Evasion, Attack and Defense.
-- Trait tiers come from res/Job_Traits.lua (all jobs, main and support).
-- The same trait from main job, support job and BLU spells doesn't stack:
-- the highest tier counts. Job point gifts add on top.
-- ---------------------------------------------------------------------------

-- Highest tier value of a trait for a job at a level
function job_trait_value(trait, job, level)
	local t = Job_Traits[trait]
	local levels = t and job and t.jobs[job:upper()]
	if not levels or not level then return 0 end
	local tier = 0
	for i, lv in ipairs(levels) do
		if level >= lv then tier = i end
	end
	return tier > 0 and t.ranks[tier] or 0
end

-- BLU: 8 trait points per tier from set spells, +1 tier each from the 100 and
-- 1200 job point gifts (BG Wiki: BLU Traits, Attack Bonus).
function blu_trait_value(trait, spell_trait)
	if player.main_job ~= 'BLU' then return 0 end
	local ok, data = pcall(windower.ffxi.get_mjob_data)
	if not (ok and data and data.spells) then return 0 end
	local points = 0
	for _, id in pairs(data.spells) do
		local s = Blu_spells[id]
		if s and s.trait == spell_trait then points = points + (s.points or 0) end
	end
	-- Spells give at most tier IV; the gifts only apply to a trait that already
	-- has a full tier (8 points) since a hotfix; BLU tops out at tier VI.
	local tier = math.min(math.floor(points / 8), 4)
	if tier == 0 then return 0 end
	local jp = player.job_points[player.main_job:lower()]['jp_spent']
	tier = tier + (jp >= 1200 and 2 or jp >= 100 and 1 or 0)
	local ranks = Job_Traits[trait].ranks
	return ranks[math.min(tier, 6, #ranks)]
end

function job_gift_value(gift_name)
	local total = 0
	local jp = player.job_points[player.main_job:lower()]['jp_spent']
	for threshold, gift in pairs(Gifts[player.main_job]['Gifts']) do
		if threshold <= jp then
			for name, value in pairs(gift) do
				if name == gift_name then total = total + value end
			end
		end
	end
	return total
end

local function from_job(trait, spell_trait, gift_name)
	local main = job_trait_value(trait, player.main_job, player.main_job_level)
	local sub = player.sub_job and job_trait_value(trait, player.sub_job, player.sub_job_level) or 0
	local blu = blu_trait_value(trait, spell_trait)
	return math.max(main, sub, blu) + job_gift_value(gift_name)
end

-- //gi acc: every term of main-hand Accuracy and Attack, to compare with
-- /checkparam and the in-game Combat Skills menu
function print_acc_att()
	local chat = function(s) windower.add_to_chat(207, 'GearInfo acc: ' .. s) end
	local stats = get_equip_stats(check_equipped())
	local full = deep_copy(stats)
	local weapon_skill = full['main'].skill
	local gear_skill = (weapon_skill ~= '' and tonumber(full[weapon_skill .. ' skill'])) or 0
	local weapon_value = full['main'].value
	local key = weapon_skill:lower():gsub(' ', '_')
	local acc = get_player_acc(full)
	local skill = full['main'].value
	local dex = full['DEX'] + Buffs_inform['DEX']
	local str = full['STR'] + Buffs_inform['STR']
	chat(('weapon skill %s: reported by server %s, base used %s, + gear %d, + weapon %d = %d'):format(
		weapon_skill ~= '' and weapon_skill or '(none)', tostring(player.skills and player.skills[key]),
		tostring(player_base_skills and player_base_skills[key]), gear_skill, weapon_value, skill))
	chat(('Accuracy: skill %d -> %d, DEX %d x0.75 -> %d, gear %d, job %d, merits %d, buffs %d = %d'):format(
		skill, acc_from_skill(skill), dex, math.floor(dex * 0.75), full['Accuracy'], get_player_acc_from_job(),
		Merits.accuracy(), Buffs_inform['Accuracy'], acc.main))
	local att = get_player_att(full)
	chat(('Attack: 8 + skill %d + STR %d + gear %d + job %d + buffs %d -> %d (with %%-bonuses), server correction %+d = %d'):format(
		skill, str, full['Attack'], get_player_att_from_job(), Buffs_inform['Attack'], att.main,
		player.attack_offset or 0, att.main + (player.attack_offset or 0)))
	chat('Compare the skill with Status > Combat Skills in game, and the totals with /checkparam.')
end

-- //gi traits: where each trait value comes from
function print_traits()
	local rows = {
		{'Accuracy', 'accuracy_bonus', 'Accuracy', 'Physical Accuracy Bonus'},
		{'Attack', 'attack_bonus', 'Attack', 'Physical Attack Bonus'},
		{'Evasion', 'evasion_bonus', 'Evasion', 'Physical Evasion Bonus'},
		{'Defense', 'defense_bonus', 'Defense Bonus', 'Physical Defense Bonus'},
	}
	local chat = function(s) windower.add_to_chat(207, 'GearInfo traits: ' .. s) end
	local jp = player.job_points[player.main_job:lower()]['jp_spent']
	chat(('%s %d / %s %d, %d job points spent'):format(player.main_job, player.main_job_level or 0,
		player.sub_job or '-', player.sub_job_level or 0, jp))
	local spells = {}
	if player.main_job == 'BLU' then
		local ok, data = pcall(windower.ffxi.get_mjob_data)
		if ok and data and data.spells then
			for _, id in pairs(data.spells) do
				if id ~= 512 then
					local s = Blu_spells[id]
					if s then spells[#spells + 1] = s
					else chat(('set spell id %d is not in Blue_Mage_Spells.lua'):format(id)) end
				end
			end
		end
	end
	for _, r in ipairs(rows) do
		local label, trait, spell_trait, gift = r[1], r[2], r[3], r[4]
		local parts = {}
		local points = 0
		for _, s in ipairs(spells) do
			if s.trait == spell_trait then
				points = points + (s.points or 0)
				parts[#parts + 1] = ('%s %d'):format(s.en, s.points or 0)
			end
		end
		local main = job_trait_value(trait, player.main_job, player.main_job_level)
		local sub = player.sub_job and job_trait_value(trait, player.sub_job, player.sub_job_level) or 0
		local blu = blu_trait_value(trait, spell_trait)
		local g = job_gift_value(gift)
		local line = ('%s: main %d, sub %d'):format(label, main, sub)
		if player.main_job == 'BLU' then
			line = line .. (', BLU %d (%d pts%s)'):format(blu, points, #parts > 0 and (': ' .. table.concat(parts, ', ')) or '')
		end
		chat(line .. (', gifts %d = %d'):format(g, math.max(main, sub, blu) + g))
	end
	-- what each active buff adds (abilities, songs, rolls, Geomancy, Shell)
	local keys = {'Accuracy', 'Ranged Accuracy', 'Attack', 'Ranged Attack', 'Attack perc', 'Ranged Attack perc',
		'Melee Attack perc', 'Evasion', 'Magic Accuracy', 'Magic Atk. Bonus', 'Shell', 'ja_haste', 'ma_haste', 'Store TP'}
	local any = false
	for _, buff in pairs((_ExtraData and _ExtraData.player and _ExtraData.player.buff_details) or {}) do
		local parts = {}
		for _, k in ipairs(keys) do
			local v = tonumber(buff[k])
			if v and v ~= 0 then
				if k:find('perc') or k:find('haste') then
					parts[#parts + 1] = ('%s %+.1f%%'):format(k, v / 1024 * 100)
				elseif k == 'Shell' then
					parts[#parts + 1] = ('MDT %.1f%%'):format(v)
				else
					parts[#parts + 1] = ('%s %+d'):format(k, v)
				end
			end
		end
		if #parts > 0 then
			any = true
			chat(('buff %s: %s'):format(buff.full_name or buff.name or buff.id, table.concat(parts, ', ')))
		end
	end
	if not any then chat('no active buffs change Accuracy, Attack, Evasion, MAcc, MAB, MDT, haste or STP') end
	local pos = Abilities.position()
	chat(('position vs target: %s'):format(pos or 'no target'))
	for _, b in pairs(Abilities.positional or {}) do
		chat(('%s %+d: %s'):format(b.label, b.value, b.active and 'counted' or 'not counted'))
	end
end

function get_player_acc_from_job() return from_job('accuracy_bonus', 'Accuracy', 'Physical Accuracy Bonus') end
function get_player_eva_from_job() return from_job('evasion_bonus', 'Evasion', 'Physical Evasion Bonus') end
function get_player_att_from_job() return from_job('attack_bonus', 'Attack', 'Physical Attack Bonus') end
function get_player_def_from_job() return from_job('defense_bonus', 'Defense Bonus', 'Physical Defense Bonus') end


	
			