"""Limbus (119) armor and weapon rank tables for make_rank_augments.py.

Source: BG-Wiki (Category:Limbus and each item's page), read Dec 2026.

How Limbus reinforcement works (BG-Wiki):
  * NQ and HQ1 pieces are SU4, HQ2 is SU5. NQ, HQ1 and HQ2 share the same
    augments, so one table covers all three names of a slot.
  * 30 ranks, one path (A). Each rank costs one Jewel (armor) or Auge
    Scintistone (weapons) plus Temenos/Apollyon Units.

Armor augment lines (from every full table on BG-Wiki):
  [1] Accuracy-type stats = rank (1..30)
  [2] starts at rank 15, [3] starts at rank 20; both climb to their Rank 30
      value on a fixed curve that depends only on that value (see CURVE2/3).
  [4] Pet: Accuracy/Mag. Acc = rank (pet stats aren't counted by GearInfo).

Where a slot has a complete BG-Wiki table, the curve matches it. Where the
curve for a Rank 30 value has never been seen in a complete table, only the
Rank 30 value is used for that line (lower ranks get nothing for it) rather
than guessing; the same goes for weapons, whose tables BG-Wiki doesn't have
except for the grip. Those gaps are listed in UNKNOWN below.
"""

# Value of line [2] at ranks 15..30, keyed by its Rank 30 value.
CURVE2 = {
    6: [1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 4, 5, 5, 5, 6],
    7: [1, 1, 2, 2, 3, 3, 4, 4, 4, 5, 5, 5, 6, 6, 6, 7],
    8: [1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 7, 8],
    9: [1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9],
}
# Clemency Somen's Enmity-8 table differs from the Store TP/Triple Attack 8 curve at ranks 29-30.
CURVE2_ENMITY8 = [1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8]

# Value of line [3] at ranks 20..30, keyed by its Rank 30 value.
CURVE3 = {
    4: [1, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4],
    5: [1, 1, 2, 2, 3, 3, 3, 4, 4, 4, 5],
    6: [1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6],
}

ACC2 = ['Accuracy', 'Magic Accuracy']
ACC3 = ['Accuracy', 'Ranged Accuracy', 'Magic Accuracy']

# set: (names of the three tiers, line-1 stats, [(slot, line2 stat, line2 R30, line3 stat, line3 R30), ...])
ARMOR = {
    'Justice': (['Justice', 'Magnificent', 'Duty'], ACC2, [
        ('Crown', 'Store TP', 7, 'Triple Attack', 4),
        ('Cyclas', 'Store TP', 8, 'Triple Attack', 5),
        ('Gauntlets', 'Store TP', 6, 'Triple Attack', 3),
        ('Flanchard', 'Store TP', 7, 'Triple Attack', 4),
        ('Sollerets', 'Store TP', 6, 'Triple Attack', 3),
    ]),
    'Hope': (['Hope', 'Perfection', 'Revelation'], ACC3, [
        ('Masque', 'Double Attack', 7, 'Physical damage limit', 6),
        ('Platemail', 'Double Attack', 8, 'Physical damage limit', 7),
        ('Gauntlets', 'Double Attack', 6, 'Physical damage limit', 5),
        ('Brais', 'Double Attack', 7, 'Physical damage limit', 6),
        ('Sabatons', 'Double Attack', 6, 'Physical damage limit', 5),
    ]),
    'Trust': (['Trust', 'Prestige', 'Sworn'], ACC2, [
        ('Crown', 'Triple Attack', 6, 'Phalanx received', 4),
        ('Platemail', 'Triple Attack', 8, 'Phalanx received', 6),
        ('Gauntlets', 'Triple Attack', 7, 'Phalanx received', 5),
        ('Brais', 'Triple Attack', 6, 'Phalanx received', 4),
        ('Sabatons', 'Triple Attack', 7, 'Phalanx received', 5),
    ]),
    'Bravery': (['Bravery', 'Intrepid', 'Indomitable'], ['Magic Accuracy'], [
        ('Petasos', 'Magic Atk. Bonus', 28, 'Blood Pact damage', 10),
        ('Coat', 'Magic Atk. Bonus', 32, 'Blood Pact damage', 12),
        ('Gloves', 'Magic Atk. Bonus', 30, 'Blood Pact damage', 11),
        ('Tonban', 'Magic Atk. Bonus', 28, 'Blood Pact damage', 10),
        ('Sabots', 'Magic Atk. Bonus', 30, 'Blood Pact damage', 11),
    ]),
    'Mercy': (['Mercy', 'Grace', 'Clemency'], ACC3, [
        ('Somen', 'Enmity', -8, 'Quadruple Attack', 4),
        ('Haramaki', 'Enmity', -10, 'Quadruple Attack', 6),
        ('Kote', 'Enmity', -9, 'Quadruple Attack', 5),
        ('Haidate', 'Enmity', -8, 'Quadruple Attack', 4),
        ('Sune-Ate', 'Enmity', -9, 'Quadruple Attack', 5),
    ]),
}

# Weapons: Rank 30 values only (BG-Wiki has no per-rank tables for them).
WEAPON_TIERS = ['Auge', 'Daduchos', 'Telopanos']
WEAPONS = {
    'Knuckles': {'damage': 19, 'Attack': 100, 'HP': 300},
    'Knife': {'damage': 14, 'Attack': 50, 'HP': 150},
    'Sword': {'damage': 19, 'Attack': 50, 'HP': 150},
    'Saber': {'damage': 18, 'Magic Damage': 25, 'HP': 150},
    'Claymore': {'damage': 35, 'Attack': 70, 'HP': 200},
    'Axe': {'damage': 20, 'Attack': 50, 'HP': 150},
    'Chopper': {'damage': 37, 'Attack': 70, 'HP': 200},
    'Scythe': {'damage': 39, 'Attack': 70, 'HP': 200},
    'Halberd': {'damage': 29, 'Attack': 70, 'HP': 200},
    'Shinobi-gatana': {'damage': 17, 'Attack': 50, 'Ranged Attack': 50, 'HP': 150},
    'Katana': {'damage': 33, 'Attack': 70, 'HP': 200},
    'Maul': {'damage': 25, 'Magic Damage': 25, 'HP': 150},
    'Staff': {'damage': 27, 'Magic Damage': 30, 'HP': 200, 'Blood Pact damage': 10},
    'Bow': {'damage': 35, 'Ranged Attack': 100, 'HP': 300},
    'Shield': {'Attack': 50, 'HP': 150, 'VIT': 30},
}

UNKNOWN = [
    'Hope/Perfection/Revelation body: Physical damage limit (R30 +7) curve not on BG-Wiki; R30 only',
    'Bravery/Intrepid/Indomitable: no per-rank tables on BG-Wiki for MAB and Blood Pact damage; R30 only',
    'Mercy/Grace/Clemency body: Enmity-10 curve not on BG-Wiki; R30 only for that line',
    'All Limbus weapons except the grip: Rank 30 values only',
]


def _line2(stat, r30, rank):
    if rank < 15:
        return 0
    mag = abs(r30)
    if stat == 'Enmity' and mag == 8:
        curve = CURVE2_ENMITY8
    else:
        curve = CURVE2.get(mag)
    if curve is None:
        return r30 if rank == 30 else 0
    v = curve[rank - 15]
    return -v if r30 < 0 else v


def _line3(r30, rank):
    if rank < 20:
        return 0
    curve = CURVE3.get(r30)
    if curve is None:
        return r30 if rank == 30 else 0
    return curve[rank - 20]


def armor_tables():
    items = {}
    for _set, (tiers, acc_stats, slots) in ARMOR.items():
        for slot, s2, v2, s3, v3 in slots:
            ranks = {}
            for r in range(1, 31):
                stats = {k: r for k in acc_stats}
                a = _line2(s2, v2, r)
                if a:
                    stats[s2] = a
                b = _line3(v3, r)
                if b:
                    stats[s3] = b
                ranks[r] = stats
            for tier in tiers:
                items['%s %s' % (tier, slot)] = {'A': ranks}
    return items


def weapon_tables(grip_rows):
    items = {}
    for kind, r30 in WEAPONS.items():
        for tier in WEAPON_TIERS:
            items['%s %s' % (tier, kind)] = {'A': {30: dict(r30)}}
    for tier in WEAPON_TIERS:
        items['%s Grip' % tier] = {'A': grip_rows}
    return items


# Telopanos Grip, complete BG-Wiki table: [1] Attack, [2] Magic Damage, [3] HP by rank.
GRIP_TABLE = {
    1: (1, 1, 4), 2: (2, 2, 8), 3: (3, 3, 12), 4: (4, 4, 16), 5: (5, 5, 20),
    6: (6, 6, 24), 7: (7, 7, 28), 8: (8, 8, 32), 9: (9, 9, 36), 10: (10, 10, 40),
    11: (11, 11, 44), 12: (12, 11, 48), 13: (13, 12, 52), 14: (14, 12, 56), 15: (15, 13, 60),
    16: (16, 13, 63), 17: (17, 14, 66), 18: (18, 14, 69), 19: (19, 15, 72), 20: (20, 15, 75),
    21: (21, 16, 78), 22: (22, 16, 81), 23: (23, 17, 84), 24: (24, 17, 87), 25: (25, 18, 90),
    26: (26, 18, 92), 27: (27, 19, 94), 28: (28, 19, 96), 29: (29, 20, 98), 30: (30, 20, 100),
}


def grip_rows():
    return {r: {'Attack': a, 'Magic Damage': m, 'HP': h} for r, (a, m, h) in GRIP_TABLE.items()}


def all_tables():
    items = armor_tables()
    items.update(weapon_tables(grip_rows()))
    return items
