# GearInfo

**Gear, haste and TP information for Windower 4, with GearSwap integration.**
Originally by Sebyg666 (no longer supported upstream); maintained by Linktri @ Asura.

GearInfo reads your equipped gear and active buffs (including party BRD songs, COR rolls and GEO bubbles) and shows haste, Dual Wield / Martial Arts needed, TP per hit, damage taken, accuracy, attack, evasion and defense. It can also send that information to GearSwap so your job file can pick the right DW or MA set.

---

## Installation

1. Clone or copy this repo to `Windower/addons/GearInfo/`, so that `GearInfo.lua` is directly inside that folder.
2. `//lua load gearinfo`
3. On first load it scans all your bags and writes `data/<YourCharacter>_data.lua`. Run `//gi parse` again after picking up new gear or changing your Unity rank.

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
   DT       -38%
   PDT      -50%
   MDT      -38%
   BDT      -38%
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
| **Damage Taken** | DT, PDT, MDT and BDT, one per line. Green at cap, red over cap |
| **Acc / Att / Defense** | Accuracy and attack (main / off-hand, ranged), evasion and defense |
| **Magic** | Magic Accuracy and Magic Atk. Bonus from gear and buffs (Indi/Geo-Focus, Acumen, etc.). Bonus totals, not your full magic accuracy |

### Display commands

| Command | Effect |
|---|---|
| `//gi move` | Toggles move mode. Drag the display, then run `//gi move` again to save |
| `//gi font <name>` | Font (default `Arial`) |
| `//gi size <n>` | Font size (default `10`) |
| `//gi width <n>` | Haste bar width (default `260`) |
| `//gi show <part>` | Toggles a part: `logo` (header), `haste`, `tp`, `stp`, `dw`, `ma`, `dt`, `acc`, `att`, `eva`, `def`, `magic`, or `all` |
| `//gi hide` | Hides everything |

DW and MA rows only appear when you're dual wielding or using hand-to-hand.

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
| `//gi save wstp` · `//gi delete wstp` | Saves or clears the current TP per hit for the "after WS" line |
| `//gi brd #` · `brd add <name> <#>` · `brd delete <name>` | Party bard song bonus, or saved bards |
| `//gi cor #` · `cor add <name> <#>` · `cor delete <name>` | Party Phantom Roll bonus, or saved CORs |
| `//gi geo #` · `geo add <name> <#>` · `geo delete <name>` | Party Geomancy bonus, or saved GEOs |
| `//gi dnc` | Toggles whether Haste Samba comes from a main-job DNC |
| `//gi show cor` | Toggles hiding COR roll messages in chat |
| `//gi updategs [true/false]` | Toggles sending info to GearSwap |
| `//gi debug` | Toggles debug mode |
| `//gi reload` | Reloads the addon, keeping buffs and party |
| `//gi help` | Lists commands in game |
