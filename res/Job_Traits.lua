-- Job traits that add flat Accuracy, Attack, Evasion, Defense or Magic Atk. Bonus.
-- Generated from LandSandBoat data/traits.yaml (mirrors retail).
-- ranks: value of each tier (tiers replace each other, they don't add up).
-- jobs: level at which each job gets each tier. A support job gets a tier when
-- its own level reaches it (Master Levels raise the support job level).
return {
	accuracy_bonus = {
		ranks = {10, 22, 35, 48, 60, 73},
		jobs = {
			RNG = {10, 30, 50, 70, 86, 96},
			DRG = {30, 60, 76},
			DNC = {30, 60, 76},
			RUN = {50, 70, 90},
		},
	},
	attack_bonus = {
		ranks = {10, 22, 35, 48, 60, 72, 84, 96},
		jobs = {
			WAR = {30, 65, 90},
			DRK = {10, 30, 50, 70, 76, 83, 91, 99},
			DRG = {10, 91},
		},
	},
	evasion_bonus = {
		ranks = {10, 22, 35, 48, 60, 72},
		jobs = {
			THF = {10, 30, 50, 70, 76, 88},
			PUP = {20, 40, 60, 76},
			DNC = {15, 45, 75, 86},
		},
	},
	defense_bonus = {
		ranks = {10, 22, 35, 48, 60, 72},
		jobs = {
			WAR = {10, 45, 86},
			PLD = {10, 30, 50, 70, 76, 91},
		},
	},
	magic_attack_bonus = {
		ranks = {20, 24, 28, 32, 36, 40},
		jobs = {
			BLM = {10, 30, 50, 70, 81, 91},
			RDM = {20, 40, 86},
		},
	},
	-- LandSandBoat data/traits.yaml (magic_defense_bonus)
	magic_defense_bonus = {
		ranks = {10, 12, 14, 16, 18, 20, 22},
		jobs = {
			WHM = {10, 30, 50, 70, 81, 91},
			RDM = {25, 45, 96},
			RUN = {10, 30, 50, 70, 76, 91, 99},
		},
	},
	-- BLU only, from set spells (BG Wiki: Magic Evasion Bonus). The tiers add
	-- up: tier I 10, tier II 10 + 12 = 22. Tier III's value isn't known yet.
	magic_evasion_bonus = {
		ranks = {10, 22},
		jobs = {},
	},
}
