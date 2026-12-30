> [!CAUTION]
> # 🛑 DO NOT CONTACT ME IN GAME ABOUT THIRD-PARTY CONTENT OR ADD-ONS 🛑
> **This means no tells, no party chat, no linkshell chat. Do not bring it up in game at all.**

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
| **Damage Taken** | DT, PDT, MDT and BDT as reductions (59% = takes 59% less), one per line. Green at or past the cap, red only if gear makes you take more damage. MDT includes Shell (it counts toward the same cap as gear), with a **+ Shell** line under it so you can still read your gear's share |
| **Acc / Att / Defense** | Accuracy and attack (main / off-hand, ranged), evasion and defense. See [Accuracy, Attack, Evasion and Defense](#accuracy-attack-evasion-and-defense) |
| **SIRD** | Spell Interruption Rate Down from gear (rank augments included) and merits, with **+ Gear** / **+ Merits** under it when you have the merit. Green at 102% or more, where physical hits can no longer interrupt you |
| **STP** | Total Store TP, with the parts under it: gear (and `//gi stp`), job traits (SAM, BLU spells), SAM merits, job point gifts, buffs, food |
| **MEva** | Magic Evasion (base, gear, traits, JP, buffs, food) and "Magic Def. Bonus" (gear, traits, JP, buffs, food) |
| **Debuffs** | Debuffs on you that lower the rows above, and what they take off (already included). **Acc ? / Eva ?** means `/checkparam` yourself to measure them; MAcc and MAB debuffs are listed as not counted |
| **Food** | The food you ate and what it adds right now (Acc, Att, RAcc, RAtt, Eva, MAcc, MAB). Shows **unknown** if you ate before GearInfo loaded: set it with `//gi food <name>` |
| **MAcc / MAB** | Your total Magic Accuracy and Magic Atk. Bonus in the gear you have on, with the bonuses that make them up indented below (+ Gear, + Weapon, + Buffs, + Job, + JP, + Manual; zero lines are hidden). MAcc uses the skill of your last spell on this job, or your highest magic skill until you cast |
| **Last Cast** | Magic accuracy of the last spell you cast, measured in the gear it was actually cast in (see below) |

### Display commands

| Command | Effect |
|---|---|
| `//gi move` | Toggles move mode. Drag the display, then run `//gi move` again to save |
| `//gi reset pos` · `//gi pos x y` | Puts the display back at its default spot (300, 300), or at an exact position. The display is always kept on screen |
| `//gi font <name>` | Font (default `Arial`) |
| `//gi size <n>` | Font size (default `10`) |
| `//gi width <n>` | Haste bar width (default `260`) |
| `//gi show <part>` | Toggles a part: `logo` (header), `haste`, `tp`, `stp`, `dw`, `ma`, `dt`, `acc`, `att`, `eva`, `def`, `sird`, `food`, `debuffs`, `meva` (Magic Evasion and MDB), `magic`, `cast`, `detail` (Last Cast breakdown), or `all` |
| `//gi hide` | Hides everything |

DW and MA rows only appear when you're dual wielding or using hand-to-hand.

---

## Accuracy, Attack, Evasion and Defense

GearInfo works these out from your gear, attributes, skill, traits and buffs, then lines them up with the game's own numbers wherever the game provides them:

- **Attributes, main-hand Attack and Defense** come from the stats update the server sends whenever they change (gear swaps, buffs, zoning). Nothing to do.
- **Accuracy, off-hand Attack and Evasion** aren't in that update. Run **`/checkparam <me>`** once on each job/subjob combination; GearInfo reads the result, saves the difference from its own numbers, and applies it from then on. Run it again after anything that changes them outside gear (merits, Master Levels, job points).

**Rank-augmented gear** (Odyssey armor and weapons, Nyame on all four paths, and some Limbus and Unity pieces) only tells Windower its rank and path, not the stats that rank gives. GearInfo looks those up in `res/Rank_Augments.lua` and adds them to the piece. That covers all Odyssey gear (from the datamine at [Chiaia/Odyssey-Augments](https://github.com/Chiaia/Odyssey-Augments)), plus Alabaster Earring, Murky Ring, Loricate Torque +1, and the Limbus (119) armor and weapons: the Justice, Hope, Trust, Bravery and Mercy sets in all three tiers (for example Duty, Revelation, Sworn, Indomitable, Clemency) and the Auge/Daduchos/Telopanos weapons, grip and shield (from BG-Wiki, see `tools/limbus_rank_data.py`). A few Limbus lines have no per-rank table on BG-Wiki (the Bravery set, the Hope-set body's Physical damage limit, the Mercy-set body's Enmity, and the weapons other than the grip). For those, only the Rank 30 value is counted, so a lower-rank piece shows a little less than it really has, never more. `//gi gear` shows each ranked piece with its rank and whether its stats are counted. A ranked piece with no table yet is still missing those stats, and a `/checkparam` correction covers the gap until it's added; `tools/make_rank_augments.py` rebuilds the table.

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
   Merit: Magic Accuracy +25
   Merit: Ice Magic Acc. +15
   Total      1392
```

Elemental magic, ninjutsu and magical blue magic also get a **MAB** line: your general MAB plus the merits for that spell (BLM element potency and Ancient Magic MAB, NIN Ninjutsu MAB, SCH Helix).

When one of your spells completes, the server has already confirmed your midcast gear, and your aftercast swap hasn't gone out yet. GearInfo reads your equipment at that moment, so the snapshot shows the exact set the spell used. It works with plain GearSwap, Mote's and Selindrile's includes, or swapping by hand, and nothing in your job files needs to change.

| Breakdown line | Source |
|---|---|
| **Skill** | The spell's magic skill: your base skill plus skill from gear, weapons and augments. Songs also show your instrument skill; Geomancy shows Handbell if one is equipped |
| **Gear MAcc** | Magic Accuracy from gear, augments and set bonuses |
| **Weapon** | Main-hand "Magic Accuracy skill" (1:1 with Magic Accuracy; off-hand doesn't count) |
| **Buffs** | Indi/Geo-Focus, songs, rolls, etc. |
| **Job** | Job point gifts, and BLU's Magic Acc. Bonus trait from set spells |
| **JP** | Job point category ranks (see below) |
| **Merit: …** | Merits for this spell: RDM Magic Accuracy and the spell's element, BLM Elemental Mag. Acc., NIN Ninjutsu Magic Accuracy, SCH Helix, BLU Magical Accuracy (see [Merits](#merits)) |
| **Manual** | `//gi macc #` for anything else GearInfo can't see |

If the cast finished before your midcast swap was confirmed (Quick Magic, very fast casts), the line is marked **midcast gear not on yet**, and the numbers are for the gear the spell really used.

Not included: dINT / dMND against the target (enemy stats aren't known).

**MAB** counts gear, buffs, the Magic Atk. Bonus job trait (BLM, RDM, BLU spells, or a BLM/RDM sub job), job point gifts and job point categories. The **MAcc** row adds RDM's Magic Accuracy merit (**+ Merits**); merits tied to one element or spell type only show up in Last Cast.

### Job point categories

Job point gifts come from total job points spent, which Windower reports. Category ranks (what you choose in the Job Points menu) aren't reported, so GearInfo reads them from the job point details the server sends whenever you zone (packet 0x08D). Ranks for every job arrive together and are saved per character. Job points can only be spent in the Mog House, so leaving it always brings the new ranks. GearInfo never sends anything to the server.

Categories counted (+1 per rank, shown as **+ JP**):

| Job | Categories |
|---|---|
| RDM | Magic Accuracy Bonus, Magic Atk. Bonus |
| GEO | Magic Accuracy Bonus, Magic Atk. Bonus |
| WHM, BLM, BLU | Magic Accuracy Bonus |
| BRD | Minuet Effect (Attack +1), Minne Effect (Defense +1), on your own songs |

`//gi jp` lists the ranks GearInfo has saved.

### Job abilities

Job point category ranks come from Windower (it reads them from the job point packet sent when you zone). `//gi traits` lists what each active buff adds.

| Ability | Adds |
|---|---|
| Focus (MNK, or MNK support) | Accuracy = MNK level + 1, + Focus Effect JP (+1/rank) |
| Dodge (MNK, or MNK support) | Evasion = MNK level + 1, + Dodge Effect JP (+2/rank) |
| Mighty Strikes / Hundred Fists | Accuracy +2 per Effect JP rank |
| Aggressor | Accuracy +25, Evasion −25, + Aggressor Effect JP (+1 Accuracy/rank) |
| Composure | Accuracy by level, + Composure Effect JP (+1/rank) |
| Conspirator | Accuracy 13 + 2 per entity on your target's hate list (+15 at 1, +25 at 6, +49 at 18 and up), + Conspirator Effect JP. Shown as **+ Conspirator (N on hate)** under Acc. Another THF's job points can't be seen, so they're assumed capped (20) |
| Swordplay | Accuracy/Evasion +3 on use and +3 per tick, up to 60 + Swordplay Effect JP |
| Saboteur | Magic Accuracy +2 per Saboteur Effect JP rank |
| Sharpshot | Ranged Accuracy +40, + Sharpshot Effect JP (+2 Ranged Attack/rank) |
| Velocity Shot | Ranged Attack +15%, melee Attack −15%, + Velocity Shot Effect JP (+2 Ranged Attack/rank) |
| Innin | Evasion −30 decaying to −10 (1 per 15 s). From behind: Innin Effect JP (+1 Accuracy/rank) |
| Yonin | Accuracy −30 decaying to −10. In front: Yonin Effect JP (+2 Evasion/rank) |
| Ambush (THF merit) | From behind: Accuracy and Ranged Accuracy +3 per merit level |
| COR | Ranged Accuracy Bonus JP (+1/rank), always on |
| PUP | Martial Arts Effect JP (−2 delay/rank) |
| NIN / BRD | Ninjutsu Accuracy Bonus / Song Accuracy Bonus JP (+1 MAcc/rank) in Last Cast |
| Shell, Shellra | Magic damage taken −11% (I), −16% (II), −22% (III), −26% (IV), −29% (V); tier from the spell name, V if GearInfo didn't see the cast |

**Hate list estimate** (for Conspirator). The game doesn't show hate lists, so GearInfo builds one from the actions it sees: a party or alliance member, trust or pet who finishes an action on a mob goes on its list; so does anyone who heals or buffs someone already on it; and anyone a mob acts on is on its list. A list is dropped when the mob dies or despawns, after 3 minutes with no actions involving it, or when you zone. It can miss enmity from people outside your party or alliance, and doesn't know when someone's enmity is wiped.

**Positional bonuses** (Innin, Yonin, Ambush) show as their own line under Acc or Defense. GearInfo works out whether you're in front of or behind your target from its facing (the same math as Windower's MobCompass): a 90° cone straight ahead counts as front, a 90° cone straight behind as behind. Yonin also counts as front whenever the mob is attacking you. When GearInfo thinks the condition isn't met, the line is dim with "(not counted)". Mob facing only updates when the server sends the mob's position, so it can lag a turning mob briefly. Innin's and Yonin's own positional amounts were never measured, so only their job point parts are counted.

### Merits

Windower reports your merit levels from the merit data the server sends at login and on zoning, so GearInfo reads them directly and nothing is sent. Attribute and skill merits are already in the stats and skills the server reports. These are the ones GearInfo adds, using the game's own merit descriptions (job merits only count on that main job):

| Job | Merit | Adds (per level) | Where |
|---|---|---|---|
| Any | Spell Interruption Rate | SIRD 2% | SIRD |
| RDM | Accuracy | Accuracy +5 (melee) | Acc |
| RDM | Magic Accuracy | Magic Accuracy +5 | MAcc, Last Cast |
| RDM | Fire / Ice / Wind / Earth / Lightning / Water Magic Accuracy | Magic Accuracy +3 for spells of that element | Last Cast |
| BLM | Elemental Mag. Acc. | Magic Accuracy +5 for elemental magic | Last Cast |
| BLM | Fire … Water Magic Potency | MAB +2 for elemental magic of that element | Last Cast MAB |
| BLM | Ancient Magic MAB | MAB +3 for ancient magic | Last Cast MAB |
| NIN | Ninjutsu Magic Accuracy / Mag. Atk. Bonus | Magic Accuracy +5 / MAB +4 for ninjutsu | Last Cast |
| SCH | Helix Magic Acc./Atk. | Magic Accuracy +3, MAB +2 for helixes | Last Cast |
| BLU | Magical Accuracy | Magic Accuracy +2 for magical blue magic | Last Cast |
| SAM | Store TP Effect | Store TP +2 | STP, TP per hit |
| DNC | Haste Samba Effect | Haste Samba +1% on your own samba (5% base) | Haste (JA) |
| BRD | Minuet / Madrigal / Minne Effect | Attack +1 / Accuracy +1 / Defense +2 on your own songs | Buffs |
| WAR | Aggressive Aim | Ranged Accuracy +4 under Aggressor | Buffs |
| DRK | Desperate Blows | Last Resort haste +2% | Haste (JA) |

`//gi merits` lists the levels GearInfo reads for your current job.

### Food

GearInfo sees which food you ate: when you finish using an item and the Food status appears within a few seconds, that item was your food. It's saved with the status's end time, so reloading GearInfo keeps it; if you ate before GearInfo was loaded, the Food row says **unknown** and `//gi food <name>` sets it (part of the name is enough).

Effects are read from the food's own description, leaving out pet effects and conditional text. Flat bonuses ("Magic Accuracy+10") are added as they are. Percentage bonuses ("Accuracy+15% (Max. 72)") are worked out last, from your total without food, and stop at the cap; for Magic Accuracy, only the Magic Accuracy stat and the main-hand weapon's Magic Accuracy skill count toward the percentage, not magic skill. Food STR, DEX, AGI and the like are already in the stats the server sends, and main-hand Attack and Defense come from the server, so those aren't added again.

### Magic Evasion and "Magic Def. Bonus"

**Magic Evasion** = base + gear + traits + job point gifts + buffs + food. Players have rank G magic evasion, which works like a combat skill: the base is the G cap at your level, 228 at 99 (BG Wiki; LandSandBoat). Whether Master Levels raise it isn't documented, so they aren't added. The Magic Evasion Bonus trait comes from BLU set spells.

**"Magic Def. Bonus"** = gear + traits + job point gifts + buffs + food, with no base. The Magic Def. Bonus trait comes from WHM, RDM or RUN (main or support) or BLU set spells; the highest counts.

/checkparam doesn't report either, so they can't be checked against the game the way Accuracy and Evasion are. Barspells and elemental resistance work against one element only and aren't included. Magic Def. Down and Magic Evasion Down show on the Debuffs row as not counted.

### Debuffs

The game tells the client that you have a debuff, not how strong it is, and a monster's Accuracy Down or Bio can take off any amount. GearInfo gets the real effect where the game reports it:

- **Attack and Defense** (Attack Down, Bio, Defense Down, Dia): main-hand Attack and Defense come from the server, so they're exact. The off hand is scaled by the same ratio.
- **STR, DEX, VIT, AGI Down** (and Drown, Rasp, Choke, Frost): these lower the stats the server sends, which GearInfo already uses.
- **Accuracy and Evasion** (Accuracy Down, Blindness, Flash, Evasion Down): the server doesn't send these. `/checkparam` yourself while the debuff is on and GearInfo measures it, keeps the measurement until the debuffs on that stat change, and saves no correction.
- **Magic Accuracy and MAB** (Magic Acc. Down, Addle, Magic Atk. Down): not sent and not shown by `/checkparam`, so they're listed as not counted.

### How gear is read

GearInfo reads each piece's stats from its description and augments, and only counts the part that always applies. Text after a condition is left out: set bonuses (`Set:`), pets (`Pet:`, `Avatar:`, `Wyvern:`, `Automaton:`, `Luopan:`), `Latent effect:`, `Enchantment:`, `Aftermath:`, area and event conditions (`Campaign:`, `Besieged:`, `Reives:`, `Domain Invasion:`, `In Dynamis:` ...), time, day and weather (`Nighttime:`, `On Firesdays:`, `Sunny weather:` ...), `Vs. <monster>:` and ability or status conditions. `Additional effect:` and a few others only cover their own line. Colons inside quoted names ("Tachi: Kaiten") aren't conditions.

Bonuses for one slot count only in that slot: the JSE earrings' **Right ear:** bonuses (Store TP, MAB, Attack, DEF, skills) count when the earring is in your right ear.

The parser was checked against all 15,476 equipment descriptions in Windower's resources and every augment wording in Windower's extdata library. Abbreviations are understood ("Eva.", "M. Acc.", "R. Accuracy", "Crit.hit rate", "Magic Attack Bonus" ...), stats listed twice are added up, and wordings for other stats aren't mistaken for the ones GearInfo shows (Magic Critical hit rate, Weapon Skill Accuracy, element-only Magic Accuracy / MAB, "Quadruple Attack", "Annuls damage taken", "Enemy crit. hit rate" ...). When the parser changes, saved gear is re-parsed automatically.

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

## Gear database export

GearInfo writes every piece of gear your character owns to one JSON file, so GearSwap sets can be checked and built by calculation.

- **What's in it:** every bag the game loads (Inventory, Mog Safe and Safe 2, Storage, Locker, Satchel, Sack, Case, all 8 Wardrobes) plus every item on your storage slips. Each item lists its jobs, level, item level, slots, races, Rare/Ex and other flags, weapon type, damage and delay, the full description, its augments, augment path and rank, and which bag (or slip) it's in.
- **Where it goes:** `<Windower>/addons/GearSwap/data/gear_db/<YourCharacter>.json`. That's inside the GearSwap folder, so you can push it with GitHub Desktop.
- **When it updates:** automatically, about 30 seconds after you log in, 20 seconds after you zone, and a few seconds after your bags change. The file is only rewritten when something in it changed.
- **Speed:** the work is spread over several frames so the game doesn't stutter. Nothing is sent to the server.

| Command | Effect |
|---|---|
| `//gi export` | Exports now |
| `//gi export auto [on\|off]` | Turns automatic export on or off (on by default) |
| `//gi export path` | Shows where the file is written |

To write the file somewhere else, set `export_folder` in your `data/<YourCharacter>_settings.xml`.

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
| `//gi traits` | Shows Accuracy / Attack / Evasion / Defense from main job traits, support job traits, BLU set spells (each spell and its points) and job point gifts, then what each active buff adds and where you stand relative to your target |
| `//gi gear` | Lists the Accuracy / Attack / Evasion / DEF, STR / DEX / VIT / AGI and Spell Interruption Rate Down GearInfo reads from each equipped piece, with the rank of rank-augmented gear and whether its rank stats are counted |
| `//gi haste` · `//gi songs` | Lists every haste buff and song on you, what GearInfo counts from each, and whether magic haste is over its cap |
| `//gi jp` | Lists the saved job point category ranks |
| `//gi merits` | Lists the merits GearInfo counts for your current job |
| `//gi food` · `//gi food <name>` · `//gi food clear` | Lists your food's effects, sets it (if you ate before GearInfo loaded), or clears it |
| `//gi debug magic` | Toggles magic debug output (skill updates, job point packets, cast breakdowns) |
| `//gi reload` | Reloads the addon, keeping buffs and party |
| `//gi help` | Lists commands in game |
