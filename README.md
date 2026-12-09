# GearInfo

**Gear, haste and TP information for Windower 4, with GearSwap integration.**
Originally by Sebyg666 (no longer supported upstream); maintained by Linktri @ Asura.

GearInfo reads your equipped gear and active buffs (including party BRD songs, COR rolls and GEO bubbles) and shows haste, Dual Wield / Martial Arts needed, TP per hit, damage taken, accuracy, attack, evasion and defense. It can also send that information to GearSwap so your job file can pick the right DW or MA set.

---

## Installation

1. Clone or copy this repo to `Windower/addons/GearInfo/`, so that `GearInfo.lua` is directly inside that folder.
2. `//lua load gearinfo`
3. On first load it scans all your bags and writes `data/<YourCharacter>_data.lua`. Run `//gi parse` again after picking up new gear or changing your Unity rank.

**After updating GearInfo** (`git pull`), run `//lua r gearinfo` and then `//gi parse` once. Item stats are stored in your gear file when they're first read, so fixes to how gear is read only apply after a re-parse.

---

## The display

The display uses the same look as EnemyBar2 and SkillchainsPlus: bold stroked text, no background box, and a coloured bar.

```
GearInfo  WAR/SAM   GS
[■■■■■■■■■■■■■■■■■■□□□□□□]  Haste  55.0% / 80%
   Gear     25.0%
   Magic    30.0%
   JA       0.0%
TP       76/hit  ·  13.2 hits
DW       Gear 7 / 11  ·  Traits 25
Damage Taken
   DT       38%
   PDT      50%
   MDT      38%
   BDT      38%
Acc      1320 / 1290
```

| Part | What it shows |
|---|---|
| **Header** | Your job, and **GS** in green when GearSwap updates are on (**GS off** in red when they're off) |
| **Haste bar** | Total haste toward the 80% cap: gold while under, green when capped |
| **Gear / Magic / JA** | The haste parts, listed under the bar. Green at cap, red when over cap (wasted) |
| **TP / Ranged** | TP per hit and hits to 1000 TP (and hits after a weapon skill if you saved one with `//gi save wstp`) |
| **DW** | Dual Wield from gear against the gear DW you need after traits (the gear number is gold while short, green when met, red when over), plus your trait DW from job / subjob / BLU spells |
| **MA** | Martial Arts from gear, and how much more you need: gold **need**, green **capped**, red **over** |
| **Damage Taken** | DT, PDT, MDT and BDT as reductions (59% = takes 59% less), one per line. Green at or past the cap, red only if gear makes you take more damage |
| **Acc / Att / Defense** | Accuracy and attack (main / off-hand, ranged), evasion and defense. See [Accuracy, Attack, Evasion and Defense](#accuracy-attack-evasion-and-defense) |
| **SIRD** | Spell Interruption Rate Down from gear, rank augments included (merits aren't visible to GearInfo). Green at 102% or more, where physical hits can no longer interrupt you |
| **MAcc / MAB** | Your total Magic Accuracy and Magic Atk. Bonus in the gear you have on, with the bonuses that make them up indented below (+ Gear, + Weapon, + Buffs, + Job, + JP, + Manual; zero lines are hidden). MAcc uses the skill of your last spell on this job, or your highest magic skill until you cast |
| **Last Cast** | Magic accuracy of the last spell you cast, measured in the gear it was actually cast in (see below) |

### Display commands

| Command | Effect |
|---|---|
| `//gi move` | Toggles move mode. Drag the display, then run `//gi move` again to save |
| `//gi font <name>` | Font (default `Arial`) |
| `//gi size <n>` | Font size (default `10`) |
| `//gi width <n>` | Haste bar width (default `260`) |
| `//gi show <part>` | Toggles a part: `logo` (header), `haste`, `tp`, `stp`, `dw`, `ma`, `dt`, `acc`, `att`, `eva`, `def`, `sird`, `magic`, `cast`, `detail` (Last Cast breakdown), or `all` |
| `//gi hide` | Hides everything |

DW and MA rows only appear when you're dual wielding or using hand-to-hand.

---

## Accuracy, Attack, Evasion and Defense

GearInfo works these out from your gear, attributes, skill, traits and buffs, then lines them up with the game's own numbers wherever the game provides them:

- **Attributes, main-hand Attack and Defense** come from the stats update the server sends whenever they change (gear swaps, buffs, zoning). Nothing to do.
- **Accuracy, off-hand Attack and Evasion** aren't in that update. Run **`/checkparam <me>`** once on each job/subjob combination; GearInfo reads the result, saves the difference from its own numbers, and applies it from then on. Run it again after anything that changes them outside gear (merits, Master Levels, job points).

**Rank-augmented gear** (Odyssey armor and weapons, Nyame on all four paths, and some Limbus and Unity pieces) only tells Windower its rank and path, not the stats that rank gives. GearInfo looks those up in `res/Rank_Augments.lua` and adds them to the piece. That covers all Odyssey gear (from the datamine at [Chiaia/Odyssey-Augments](https://github.com/Chiaia/Odyssey-Augments)), plus Alabaster Earring, Murky Ring and Loricate Torque +1. `//gi gear` shows each ranked piece with its rank and whether its stats are counted. A ranked piece with no table yet is still missing those stats, and a `/checkparam` correction covers the gap until it's added; `tools/make_rank_augments.py` rebuilds the table.

**Job traits** (Accuracy, Attack, Evasion, Defense and Magic Atk. Bonus) cover every job, main and support, from `res/Job_Traits.lua`, generated from LandSandBoat's trait data. Support jobs get each tier at their own level, so Master Levels that raise your support job past 49 unlock higher tiers. The same trait from your main job, support job and BLU spells doesn't stack; the highest counts, then job point gifts add on top.

Between updates, gear swaps move each number by the gear's difference. `//gi checkparam` shows the saved corrections; `//gi checkparam clear` removes them for the current job. GearInfo never sends `/checkparam` itself.

---

## Last Cast (magic accuracy snapshot)

```
Last Cast     Frazzle III
   Enfeebling 762
   MAcc       1392
```

`//gi show detail` adds the breakdown:

```
Last Cast     Frazzle III
   Enfeebling 762 (500 + 262 gear)
   Gear MAcc  +312
   Weapon     +228
   Job        +70
   JP         +20
   Total      1392
```

When one of your spells completes, the server has already confirmed your midcast gear, and your aftercast swap hasn't gone out yet. GearInfo reads your equipment at that moment, so the snapshot shows the exact set the spell used. It works with plain GearSwap, Mote's and Selindrile's includes, or swapping by hand, and nothing in your job files needs to change.

| Breakdown line | Source |
|---|---|
| **Skill** | The spell's magic skill: your base skill plus skill from gear, weapons and augments. Songs also show your instrument skill; Geomancy shows Handbell if one is equipped |
| **Gear MAcc** | Magic Accuracy from gear, augments and set bonuses |
| **Weapon** | Main-hand "Magic Accuracy skill" (1:1 with Magic Accuracy; off-hand doesn't count) |
| **Buffs** | Indi/Geo-Focus, songs, rolls, etc. |
| **Job** | Job point gifts, and BLU's Magic Acc. Bonus trait from set spells |
| **JP** | Job point category ranks (see below) |
| **Manual** | `//gi macc #` for anything else GearInfo can't see |

If the cast finished before your midcast swap was confirmed (Quick Magic, very fast casts), the line is marked **midcast gear not on yet**, and the numbers are for the gear the spell really used.

Not included: dINT / dMND against the target (enemy stats aren't known).

**MAB** counts gear, buffs, the Magic Atk. Bonus job trait (BLM, RDM, BLU spells, or a BLM/RDM sub job), job point gifts and job point categories.

### Job point categories

Job point gifts come from total job points spent, which Windower reports. Category ranks (what you choose in the Job Points menu) aren't reported, so GearInfo reads them from the job point details the server sends whenever you zone (packet 0x08D). Ranks for every job arrive together and are saved per character. Job points can only be spent in the Mog House, so leaving it always brings the new ranks. GearInfo never sends anything to the server.

Categories counted (+1 per rank, shown as **+ JP**):

| Job | Categories |
|---|---|
| RDM | Magic Accuracy Bonus, Magic Atk. Bonus |
| GEO | Magic Accuracy Bonus, Magic Atk. Bonus |
| WHM, BLM, BLU | Magic Accuracy Bonus |

`//gi jp` lists the ranks GearInfo has saved.

### Troubleshooting

`//gi debug magic` prints, in chat:
- each skill update: reported skill, gear skill, and the base skill worked out from them
- each job point update (on zoning): every category rank for your current job, and what was saved
- each cast: the full breakdown, the gear in every slot, and the equip request / confirmation counts

Run it again to turn it off.

`//gi dt` lists the damage taken read from each equipped piece, to spot gear that's read wrong.

---

## GearSwap

With `//gi updategs` on (the default), GearInfo sends this to GearSwap whenever a value changes:

```
gs c gearinfo <DW needed | false> <total haste> <is moving> <MA needed | false>
```

`//gi update` forces one send.

---

## Other commands

| Command | Effect |
|---|---|
| `//gi parse` | Rescans all bags to the gear file |
| `//gi rank [#]` | Shows or sets your Unity rank |
| `//gi stp` · `dw` · `ghaste` · `mhaste` · `jahaste` · `dwn` `#` | Manual adjustments to Store TP, Dual Wield, gear / magic / JA haste, and DW needed |
| `//gi macc #` | Extra Magic Accuracy added to the MAcc and Last Cast totals |
| `//gi save wstp` · `//gi delete wstp` | Saves or clears the current TP per hit for the "after WS" line |
| `//gi brd #` · `brd add <name> <#>` · `brd delete <name>` | Party bard song bonus, or saved bards |
| `//gi cor #` · `cor add <name> <#>` · `cor delete <name>` | Party Phantom Roll bonus, or saved CORs |
| `//gi geo #` · `geo add <name> <#>` · `geo delete <name>` | Party Geomancy bonus, or saved GEOs |
| `//gi dnc` | Toggles whether Haste Samba comes from a main-job DNC |
| `//gi show cor` | Toggles hiding COR roll messages in chat |
| `//gi updategs [true/false]` | Toggles sending info to GearSwap |
| `//gi dt` | Lists the DT / PDT / MDT / BDT GearInfo reads from each equipped piece |
| `//gi checkparam [clear]` | Shows (or clears) the Acc / Eva corrections saved from /checkparam for the current job |
| `//gi acc` | Shows every term of main-hand Accuracy and Attack: weapon skill (server value, base, gear), DEX, STR, gear, traits, buffs |
| `//gi traits` | Shows Accuracy / Attack / Evasion / Defense from main job traits, support job traits, BLU set spells (each spell and its points) and job point gifts |
| `//gi gear` | Lists the Accuracy / Attack / Evasion / DEF, STR / DEX / VIT / AGI and Spell Interruption Rate Down GearInfo reads from each equipped piece, with the rank of rank-augmented gear and whether its rank stats are counted |
| `//gi jp` | Lists the saved Magic Accuracy / MAB job point category ranks |
| `//gi debug magic` | Toggles magic debug output (skill updates, job point packets, cast breakdowns) |
| `//gi reload` | Reloads the addon, keeping buffs and party |
| `//gi help` | Lists commands in game |
