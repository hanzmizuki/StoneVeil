# Hub (Raphdonia)

> **Status**: In Design
> **Checkpoint**: CP8   **Owner**: Person 3   **Tier**: Must
> **Last Updated**: 2026-11-28
> **Pillar check**: CONCERNS 2026-11-28 (Swiftness eased the 120 s clock; fixed by lowering it to 0.05; economy length is Open Question 1)
> **Files (planned)**: `scenes/hub.tscn` (explore map), `scripts/hub.gd`, `scripts/ui/*`, `data/hub.gd`, `data/camps.gd`

## Summary

Outside the cave lies a small walkable explore map: the town of Raphdonia in the centre (tax, heal,
torch, Essences), the Cave Mouth to the north, and a camp for each race where your own race buys
permanent upgrades with gold and monster materials.

> **Quick reference**: Category `UI` · Depends on `maze-floor1`, `loot-essences` · Used by `save-load`, the run loop

## Overview

- The Hub menu is replaced by an **explore map**: one walkable overworld of about **2x2 screens**
  (~40x22 tiles), camera following at 2x. Same character and controls as in the dungeon.
- **Raphdonia sits in the centre**; walk up to a building and press **E** to open its small panel:
  - **Tax Office**: pay the monthly tax.
  - **Healer**: heal for gold.
  - **Torch Smith**: upgrade the torch radius.
  - **Essence Altar**: equip up to 3 Essences (CP7).
- **Cave Mouth** at the north edge of the map: start the next expedition; you also come out here.
- **Three race camps** around town: **Human Oath Shrine** (west), **Elf Rune Grove** (east),
  **Barbarian Ink Pit** (south). Anyone can visit any camp; only **your own race's camp** sells
  permanent upgrades (oaths / runes / tattoos) for gold plus monster materials.
- No fog, no timer, no enemies: the **one calm place** in the game, and the place where the pressure
  shows (gold, month, tax due, expeditions left before the collector comes).
- Without it the game is a list of buttons and the tax threat stays abstract.
- Scope note: CP8 only requires the Essence panel and floor entry. The explore map and camps are
  extra; the current menu (`hub.gd`) stays as the fallback if the team runs late.

## Player Fantasy

**"Back from the dark, but not safe."**
- **Relief:** you come out of the cave into warm lamplight. No fog, no timer, you can breathe.
- **Dread:** you walk past the Tax Office and the number is bigger than your purse. The relief turns
  into "I have to go back down".
- Contrast does the work: **warm, lit, quiet town** vs **cold, blue, dark cave**. The town is never a
  threat itself, but it always reminds you of the debt.
- Reference: Darkest Dungeon's hamlet (rest that is never free).

## Detailed Design

### Core Rules

1. **Arrive:** after a run the player appears at the **Cave Mouth** (north edge, next to town); on
   New Game or Continue, in the town square.
2. **Move:** WASD over the whole map, same character and speed as in the cave; the camera follows and
   the map edges are walls. **No attacking** (LMB/RMB do nothing), no fog, no timer, no enemies.
3. **Interact:** each building has a zone right in front of its door. Standing in it shows
   `[E] <Building>`; E opens that building's panel; Esc or walking out of the zone closes it.
4. **Buildings:**
   - **Tax Office**: shows tax due and expeditions left. **Pay** only works when expeditions left = 0.
   - **Healer**: +25 HP for 10 g. Not offered at full HP.
   - **Torch Smith**: +30 torch radius for 40 g, up to 400.
   - **Essence Altar**: 3 slots, equip/swap (*provisional until the `loot-essences` GDD*).
   - **Cave Mouth** (on the map, not in town): starts an expedition if expeditions left > 0;
     otherwise "The collector is waiting."
5. **Month = 3 expeditions.** Walking through the Cave Mouth uses one, **counted on entry**: escaping,
   dying and giving up (Esc) all count.
6. **Tax day:** after the 3rd expedition the Cave Mouth is locked.
   - Pay: `gold -= tax`, `month += 1`, expeditions left back to 3.
   - **Arriving with gold < tax** brings the collector at once: **Game Over + full reset** (with no
     runs left you cannot earn more, so walking to the office would only drag it out).
   - With gold >= tax, Healer and Torch Smith **warn** before a purchase would leave you short.
7. **Death** (existing, `run_result.gd`): carried loot is lost; HP is set to at least 50% of max.
8. **Always on screen:** month, gold, HP, tax due, expeditions left.
9. **Save** after every change (as `hub.gd` does now).
10. **Camps:** your race's camp NPC (**Oath Keeper** / **Rune Carver** / **Tattoo Artist**) sells
    **3 tracks x 3 ranks**: **Vitality** (+max HP), **Might** (+damage), **Swiftness** (+speed).
    Paid with **gold + materials from `stash`**; ranks are bought in order; upgrades are saved and
    **wiped on Game Over** (full reset). Other races' camps only give a flavour line ("Not for your kind.").
11. **Materials:** items carried in the cave go in `bag`; they are lost on death and moved to `stash`
    when escaping through the portal (loot system, main session). Only `stash` can be spent.

**Cannot:** pay early, skip or bank expeditions, bring run gold or items into town without escaping,
fight on the map, buy another race's upgrades, keep upgrades after Game Over.

> Conflict noted: CHECKPOINTS CP8 says "Tax = 50 x 2^(month-1); unpaid -> Game Over + full reset;
> paid -> next month". The formula and both outcomes are unchanged; this GDD **adds** the
> 3-expedition deadline and the Game-Over-on-arrival rule. Update CP8 to match.

### States and Transitions

| State | What happens | Goes to |
|---|---|---|
| **Arriving** | fade in from black (0.4 s); if 0 expeditions left and gold < tax, the collector comes | Walking / Collector |
| **Walking** | free movement over the whole map, HUD visible | Near a door or NPC |
| **Near a door or NPC** | `[E] <Building or NPC>` prompt shown | Walking (leave zone) / Panel open (E) |
| **Panel open** | movement frozen, panel buttons work | Near a door or NPC (Esc or close) / Leaving (Cave Mouth: Enter) / Collector (pay fails) |
| **Leaving** | fade out, then `floor.tscn` | (scene change) |
| **Collector** | short "the collector arrives" beat, then `game_over.tscn` | (scene change) |

- Esc while walking does nothing (a pause menu is on the cut list).
- On purpose there is no way back to the Title from town except Game Over (same as today's Hub).

### Interactions with Other Systems

- **GameState** (shared state, P3): reads `month, gold, hp, max_hp, torch_radius, equipped_essences,
  race, last_run`; writes `gold, hp, torch_radius, month, equipped_essences`.
  **New field `expeditions_left`** (int, saved; old saves load as 3).
  **New field `upgrades`** (`{"vitality": 0, "might": 0, "swiftness": 0}`, saved, reset on Game Over).
- **Stash** (loot system, main session): the camp reads and spends `GameState.stash`
  (Dictionary id -> count). Material ids come from `data/items.gd`: `goblin_ear`, `orc_tusk`,
  `wolf_pelt`, `crystal_shard`.
- **Camp table:** new `data/camps.gd` (P3): camp per race, NPC name, track names, costs, bonus per rank.
- **Stats** (P2 combat / player): effective max HP, damage and speed = race value x upgrade bonus
  (see Formulas). P2 applies the multiplier where `data/races.gd` values are read.
- **Scene path:** the explore map **takes over `res://scenes/hub.tscn`**, so `floor.gd`,
  `run_result.gd` and `title.gd` need no change. The old menu moves to `hub_menu.tscn` as the fallback.
- **Cave Mouth -> Floor 1** (P1): `expeditions_left -= 1`, `save()`, change scene to `floor.tscn`.
- **Run result -> town**: `run_result.gd`'s "Return to Raphdonia" already goes to `hub.tscn`; no change.
- **Player / combat** (P2): the town reuses `Player` with attacks off. Needs a small switch from P2,
  e.g. `player.combat.enabled = false` (*provisional, ask P2*).
- **Essence Altar <-> loot-essences** (CP7, P3, *provisional*): reads the owned-Essence list and writes
  `equipped_essences[0..2]`; the data shape is set in the `loot-essences` GDD.
- **Input:** new `interact` action = **E** in `project.godot` (shared file, tell the team). E in the
  cave stays reserved for Absorb (CP7); different scenes, no clash.
- **Audio:** only `AudioManager.play(id)` calls; ids listed in Visual/Audio Requirements.

## Formulas

The **tax** formula is defined as (locked: CHECKPOINTS CP8 / `GameState.tax()`):

`tax = TAX_BASE * 2^(month - 1)`

**Variables:**
| Variable | Type | Range | Source | Description |
|----------|------|-------|--------|-------------|
| TAX_BASE | int | 50 | constant (locked) | month-1 tax |
| month | int | 1+ | GameState | current month |

**Output Range:** 50, 100, 200, 400, 800... never decreases, no cap on purpose (the run must end).
**Example:** month 4 -> 50 x 8 = **400 g**.

The **heal** formula is defined as:

`hp_after = min(max_hp, hp + HEAL_AMOUNT)` (costs `HEAL_COST` gold)

**Variables:**
| Variable | Type | Range | Source | Description |
|----------|------|-------|--------|-------------|
| HEAL_AMOUNT | int | 10-50 | data file | HP per purchase (25) |
| HEAL_COST | int | 5-30 | data file | gold per purchase (10, flat) |
| hp | int | 1-max_hp | GameState | current HP |
| max_hp | int | 70-140 | GameState (from `data/races.gd`) | race max HP |

**Output Range:** hp_after <= max_hp. Not offered at full HP or with gold < HEAL_COST.
**Example:** elf 35/70 pays 10 g -> 60/70.

The **torch upgrade** formula is defined as:

`radius_after = min(TORCH_MAX, torch_radius + TORCH_STEP)` (costs `TORCH_COST` gold)

**Variables:**
| Variable | Type | Range | Source | Description |
|----------|------|-------|--------|-------------|
| TORCH_STEP | int | 20-50 | data file | radius per buy (30) |
| TORCH_COST | int | 20-100 | data file | gold per buy (40) |
| TORCH_MAX | int | 390 | data file | cap = 150 + 8 x 30, so no partial step |
| torch_radius | int | 150-390 | GameState | current radius (start 150) |

**Output Range:** 150 to 390, reached after 8 buys (320 g); not offered at the cap.
**Example:** 330 -> 360 for 40 g.
Code change: `hub.gd` has `TORCH_MAX := 400` today; it becomes **390** when the knobs move to
`data/hub.gd`. Keep `(TORCH_MAX - 150)` divisible by `TORCH_STEP` if either changes.

The **expeditions** rule is defined as:

`expeditions_left = EXPEDITIONS_PER_MONTH` when tax is paid or a new game starts; `expeditions_left -= 1` on each Cave Mouth entry

**Variables:**
| Variable | Type | Range | Source | Description |
|----------|------|-------|--------|-------------|
| EXPEDITIONS_PER_MONTH | int | 1-5 | data file | runs per month (3) |
| expeditions_left | int | 0-EXPEDITIONS_PER_MONTH | GameState | runs left before tax |

**Output Range:** never below 0; at 0 the Cave Mouth is locked.
**Example:** tax paid in month 2 -> month 3 starts with 3 runs.

The **revive** formula is defined as (existing in `run_result.gd`):

`hp_after_death = max(hp, floor(max_hp * REVIVE_FRACTION))`

**Variables:**
| Variable | Type | Range | Source | Description |
|----------|------|-------|--------|-------------|
| REVIVE_FRACTION | float | 0.25-1.0 | data file (hard-coded 0.5 today) | HP floor after dying |

**Output Range:** at least half of max HP after any death.
**Example:** barbarian (max 140) dies -> 70 HP.

The **shortfall warning** is defined as:

`warn = (expeditions_left == 0) and (gold - price < tax)`

**Variables:**
| Variable | Type | Range | Source | Description |
|----------|------|-------|--------|-------------|
| price | int | HEAL_COST or TORCH_COST | data file | the purchase being made |
| gold, tax | int | 0+ | GameState / tax formula | purse and amount due |

**Output Range:** true or false; true shows "This leaves you short for the tax." and asks to confirm.
**Example:** tax 200, gold 205, torch 40 -> 165 < 200 -> warn.

The **upgrade bonus** formula is defined as:

`stat = race_base * (1 + PER_RANK[track] * rank)`

**Variables:**
| Variable | Type | Range | Source | Description |
|----------|------|-------|--------|-------------|
| race_base | float | from `data/races.gd` | data file | the race's hp / damage / speed |
| PER_RANK | float | vitality 0.15, might 0.10, swiftness 0.05 | data file | bonus per rank |
| rank | int | 0-3 | GameState.upgrades | ranks bought on that track |

**Output Range:** at rank 3: HP x1.45, damage x1.30, speed x1.15 (speed lowest so the player cannot
simply outrun everything, and the 120 s clock keeps its bite). Buying Vitality also raises current HP by the same amount.
**Example:** elf (70 HP) with Vitality 2 -> 70 x 1.30 = **91 HP**.

The **rank cost** table (same for every track):

| Rank | Gold | Materials | Time to earn (approx.) |
|---|---|---|---|
| 1 | 30 g | 4 goblin_ear | ~1 run (about 4.5 ears a run) |
| 2 | 70 g | 3 orc_tusk + 4 goblin_ear | ~2 runs (about 1.7 tusks a run) |
| 3 | 140 g | 2 wolf_pelt + 3 crystal_shard | needs a rift |

A full set costs 3 x 240 = **720 g**, so ink competes directly with the tax.

Economy note: about 38 g per run (12 monsters, at most 2 orcs, `data/monsters.gd`) x 3 = ~114 g a
month against a doubling tax, so a typical run ends around **month 4**. Intended pressure, but deeper
floors / Essence shattering must add income later (see Open Questions).

## Edge Cases

1. **If gold exactly equals the tax**: paying works and leaves 0 g (the check is `gold >= tax`).
2. **If the player arrives with 0 expeditions left and gold < tax**: the collector comes before they can
   move; Game Over (rule 6).
3. **If gold >= tax on tax day but the player ignores the warning and spends below it**: paying fails,
   Collector, Game Over. The warning is the only safety net.
4. **If HP is full**: the Healer says "You look fine." and offers no purchase.
5. **If the torch is at 390**: the Torch Smith says "That's the best torch in Raphdonia." and offers no purchase.
6. **If the player gives up (Esc) right after entering the cave**: the expedition is still used (counted
   on entry). Otherwise the maze could be re-rolled for free.
7. **If an old save has no `expeditions_left`**: it loads as 3.
8. **If an old save has `torch_radius` 400** (above the new 390 cap): keep it, offer no more upgrades.
   Never take away something the player bought.
9. **If two interaction zones overlap**: the door nearest the player wins.
10. **If the Essence Altar is opened before CP7 exists**: "The altar is silent." (empty slots, no error).
11. **If the browser closes mid-panel**: nothing is lost; every purchase saves at once and the Cave
    Gate saves `expeditions_left` before changing scene.
12. **If the tab loses focus or the window is resized in town**: nothing happens (no timer in town);
    the HUD is anchored to the corners and stays readable at 1280x720.
13. **If audio is still locked by the browser**: the town is silent until the first key or click; the
    Title screen normally unlocks it first.
14. **If gold or materials are short for a rank**: the rank shows what is missing in red and buying is
    disabled. No partial payment.
15. **If the player visits another race's camp**: the NPC says one line ("Not for your kind.") and no
    panel opens.
16. **If Vitality is bought while hurt**: max HP and current HP both rise by the same amount; current HP
    never goes above max.
17. **If tax is due and an upgrade would leave gold < tax**: the same shortfall warning as Healer and
    Torch Smith.
18. **If an old save has no `upgrades` or `stash`**: they load as zeros / empty.
19. **If the player dies carrying items**: the `bag` is lost (loot system rule); `stash` and upgrades
    are untouched.
20. **If a track is at rank 3**: its row says "Mastered" and is not buyable.

## Dependencies

| System | Hard / soft | Interface |
|---|---|---|
| `GameState` | hard | `month, gold, hp, max_hp, torch_radius, equipped_essences, race, last_run`; new `expeditions_left, upgrades`; `stash` (loot) |
| `maze-floor1` (P1) | hard | Cave Mouth -> `floor.tscn`; the player comes back out at the Cave Mouth |
| `run_result.tscn` | hard | "Return to Raphdonia" -> `hub.tscn` (already) |
| `data/races.gd` | hard | race base hp / damage / speed for the upgrade formula |
| loot / items (main session) | hard for camps, soft for the town | `GameState.stash` + item ids in `data/items.gd`; without it camps say "Bring me materials." |
| `loot-essences` (CP7) | soft | Essence Altar works empty until CP7 |
| `combat-core` (P2) | soft | applies the upgrade multipliers and the `combat.enabled` switch; until then upgrades are bought but do nothing |
| `audio` | soft | `AudioManager.play(id)` |

One-way links to fix: `maze-floor1.md` should list `hub` as a dependent (Cave Mouth in/out), and the
future `loot-essences` / items GDD must list `hub` as a consumer of `stash`.

## Tuning Knobs

| Knob | File | Default | Safe range | Too high | Too low | Interacts with |
|---|---|---|---|---|---|---|
| `EXPEDITIONS_PER_MONTH` | `data/hub.gd` | 3 | 2-4 | tax stops mattering | one bad run = Game Over | tax, drop rates |
| `HEAL_COST` | `data/hub.gd` | 10 | 5-20 | players skip healing and die | HP never matters | `REVIVE_FRACTION` |
| `HEAL_AMOUNT` | `data/hub.gd` | 25 | 15-40 | one buy fully heals the elf (70) | many clicks to heal | race max HP |
| `TORCH_COST` | `data/hub.gd` | 40 | 25-60 | torch never upgraded | maxed in month 1 | `TORCH_STEP`, fog |
| `TORCH_STEP` | `data/hub.gd` | 30 | 20-50 | fog loses its tension | upgrades feel pointless | keep `(TORCH_MAX - 150) % TORCH_STEP == 0` |
| `TORCH_MAX` | `data/hub.gd` | 390 | 300-450 | cave fully lit, fog pillar broken | little to buy | fog (P1) |
| `REVIVE_FRACTION` | `data/hub.gd` (read by `run_result.gd`; tell its owner) | 0.5 | 0.25-0.75 | death costs only loot | forced Heal after every death | `HEAL_COST` |
| `PER_RANK` vitality / might / swiftness | `data/camps.gd` | 0.15 / 0.10 / 0.05 | 0.05-0.2 (swiftness 0.03-0.07) | swiftness > 0.07 eases the 120 s clock and lets the player outrun everything | upgrades not worth the gold | monster speed / damage in `data/monsters.gd` |
| `RANK_COSTS` (gold + materials, 3 ranks) | `data/camps.gd` | 30 / 70 / 140 g + materials | +-50% | ignored next to the tax | bought out by month 2 | drop chances in `data/monsters.gd` (loot side owns them; do not duplicate) |
| `TAX_BASE` | `GameState.tax()` | 50 | **locked** (CHECKPOINTS) | - | - | everything |

## Visual/Audio Requirements

- **Style anchor:** the map is at **dusk**: dark grass, a dirt path, crisp pixels, Nearest filter.
  **Raphdonia** is warm lamplight orange (wooden roofs, lit windows): the warm side of the contrast.
  The **Cave Mouth** is cold blue crystal glow in a dark slate arch: the colour you just escaped.
- **Camps** (readable from afar by colour **and** silhouette):
  - **Human Oath Shrine**: grey stone, silver and blue banners, candle-lit altar.
  - **Elf Rune Grove**: tall trees, glowing **green runes** carved in bark, hanging charms.
  - **Barbarian Ink Pit**: hide tents, fire pit, red war paint, bone totems, an ink bench.
- **NPCs:** Tax Collector, Healer, Torch Smith, Altar Keeper, Oath Keeper, Rune Carver, Tattoo Artist;
  each a 4-frame idle loop on magenta, side view, matching the character sheet style.
- **UI:** `[E]` prompt above the door / NPC. Panels: NPC portrait left, options right. Top-left HUD bar:
  month, gold, HP, tax due, expeditions left; tax due turns red **with a "!" icon** when gold < tax.

| Event | Visual | Sound id |
|---|---|---|
| Arrive from the cave | fade in 0.4 s at the Cave Mouth | `town_ambient` loop starts (**new**) |
| Open / close a panel | 0.12 s fade | `click` (exists) |
| Heal | HP number ticks up, green flash | `heal` (exists) |
| Torch upgrade | small flame burst on the HUD torch icon | `torch_upgrade` (exists) |
| Upgrade bought | ink / rune / oath glow on the portrait | `upgrade` (**new**) |
| Cannot afford | panel shakes 4 px, missing items turn red | `click` at low pitch |
| Tax paid | gold coins fall, "Month N" banner | `tax_paid` (**new**) |
| Collector comes | screen darkens, the collector's silhouette appears | `collector` (**new**) |
| Footsteps | as in the cave | `step` (exists) |

New sounds (`town_ambient`, `upgrade`, `tax_paid`, `collector`) must be added to `AudioManager.IDS`
and generated with `tools/make_sfx.py`.

> **Asset spec**: Visual/Audio requirements are defined. Prompts are in `docs/MAP_PROMPTS.md`
> section 4 (explore map, camps, NPCs). Image generation costs about US$0.04 each, so ask first.

## Game Feel

- **Walking:** same speed as in the cave (180 px/s x race). Town centre to any camp in **<= 4 s**,
  Cave Mouth **<= 3 s** from town, so the map never feels like a chore.
- **Interact:** the `[E]` prompt appears the frame the player enters a zone; E opens the panel in
  **<= 0.12 s**; movement is frozen while a panel is open.
- **Purchases:** result applied within 1 frame, number tick-up 0.3 s, sound on the same frame as the click.
- **Cannot afford:** 4 px shake over 0.15 s; no extra popup.
- **Tax paid:** "Month N" banner for 1.2 s, does not block movement.
- **Collector:** 0.8 s darken, then Game Over; not skippable, so it reads as a punishment.
- No hit-stop or camera shake on the map: it is the calm place.

## Acceptance Criteria

1. **GIVEN** a run just ended by escaping, **WHEN** the result screen's button is pressed, **THEN** the
   player stands at the Cave Mouth on the explore map within 0.5 s. *(playtest)*
2. **GIVEN** the explore map, **WHEN** the player walks into any edge, **THEN** they stop at it, and
   LMB/RMB do nothing. *(playtest)*
3. **GIVEN** the player at the Healer's door, **WHEN** E is pressed, **THEN** the Healer panel opens in
   <= 0.12 s and WASD no longer moves the player. *(playtest)*
4. **GIVEN** expeditions left = 2, **WHEN** the player enters the Cave Mouth, **THEN**
   `expeditions_left` = 1 and is saved before `floor.tscn` loads. *(auto)*
5. **GIVEN** expeditions left = 0, **WHEN** E is pressed at the Cave Mouth, **THEN** "The collector is
   waiting." shows and no scene change happens. *(auto)*
6. **GIVEN** month 3, gold 200, expeditions 0, **WHEN** Pay is pressed, **THEN** gold = 0, month = 4,
   expeditions = 3. *(auto, boundary: gold equals tax)*
7. **GIVEN** month 4, gold 399, expeditions 0, **WHEN** the player arrives from the cave, **THEN** the
   collector sequence plays and `game_over.tscn` loads, with upgrades and stash reset. *(auto)*
8. **GIVEN** an elf at 60/70 HP with 10 g, **WHEN** Heal is bought, **THEN** HP = 70 (not 85) and
   gold = 0. *(auto, cap)*
9. **GIVEN** torch radius 360 and 40 g, **WHEN** the torch is upgraded, **THEN** radius = 390; at 390 the
   Torch Smith offers no purchase. *(auto, cap)*
10. **GIVEN** tax 200, gold 205, expeditions 0, **WHEN** a torch upgrade (40 g) is chosen, **THEN** the
    shortfall warning appears and nothing is spent until it is confirmed. *(auto)*
11. **GIVEN** a barbarian (max 140) dies, **WHEN** the result screen opens, **THEN** HP >= 70. *(auto)*
12. **GIVEN** a human with 30 g and 4 `goblin_ear` in stash, **WHEN** Vitality rank 1 is bought,
    **THEN** max HP = 115, current HP +15, gold 0, ears 0. *(auto)*
13. **GIVEN** 30 g and 3 `goblin_ear`, **WHEN** the Vitality rank 1 row is viewed, **THEN** the ear count
    shows red and Buy is disabled. *(auto, boundary)*
14. **GIVEN** an elf at the Barbarian Ink Pit, **WHEN** E is pressed at the Tattoo Artist, **THEN** only
    "Not for your kind." shows, no panel. *(auto)*
15. **GIVEN** Might rank 2 bought, **WHEN** the player hits a goblin in the cave, **THEN** damage = race
    damage x 1.20. *(auto, cross-system: P2 combat)*
16. **GIVEN** 2 `orc_tusk` in the bag, **WHEN** the player escapes through the portal, **THEN** stash
    `orc_tusk` += 2; **WHEN** they die instead, **THEN** the stash does not change. *(auto, cross-system: loot)*
17. **GIVEN** an old save without `expeditions_left`, `upgrades` or `stash`, **WHEN** Continue is pressed,
    **THEN** it loads with 3 expeditions, zero ranks and an empty stash, no error. *(auto)*
18. **GIVEN** the town centre, **WHEN** the player walks to the farthest camp, **THEN** it takes <= 4 s at
    base speed. *(playtest)*
19. **GIVEN** the map at 1280x720, **WHEN** a screenshot is taken, **THEN** the HUD shows month, gold, HP,
    tax due and expeditions left, and tax due shows a red "!" when gold < tax. *(visual)*

## Open Questions

1. **Income vs tax:** ~114 g a month against a doubling tax ends a typical run around month 4, and camp
   upgrades (720 g for a full set) compete for the same gold. Do deeper floors / Essence shattering
   raise income, or is month ~4-5 the intended length? *Owner: P3 + team. Decide by: CP13 balance pass.*
2. **Rift access:** rank 3 needs `wolf_pelt`, which only drops in rifts; how rifts appear (placement,
   when they open) is not designed yet. *Owner: P1. Decide by: CP9.*
3. **Combat switch:** P2 adds `combat.enabled` (attacks off on the map) and applies the upgrade
   multipliers. *Owner: P2. Decide when building the explore map.*
4. **Essence Altar contents:** the owned-Essence list and slot rules come from the `loot-essences` GDD.
   *Owner: P3. Decide by: CP7.*
5. ~~**CHECKPOINTS update**~~: done 2026-11-28 (CP8 now lists the 3-expedition deadline,
   Game-Over-on-arrival, explore map and camps).
6. **Map art scope:** the 2x2 map as one painted image, or tiles + props? *Decide when building* (the
   prompts allow both).
7. **Other camps:** do they ever do more than a flavour line (trade, quests)? *Owner: team. Decide
   post-jam (Should).*

## Implementation Hand-off

- **Branch:** `cp8-hub`. All files are P3's unless noted.
- **Files:**
  - `scenes/hub.tscn` becomes the explore map; `scripts/hub.gd` its controller.
  - Old menu moves to `scenes/hub_menu.tscn` / `scripts/hub_menu.gd` (fallback).
  - New `scripts/ui/building_panel.gd`, `scripts/ui/hud_bar.gd`, `data/hub.gd`, `data/camps.gd`.
  - `scripts/autoload/game_state.gd`: new fields and functions (below).
  - `project.godot`: `interact` action (shared file, tell the team).
  - `run_result.gd`: read `REVIVE_FRACTION` from `data/hub.gd` (its owner).
  - `scripts/combat/player_combat.gd`: `enabled` flag and upgrade multipliers (**P2**).
- **Data entries:**
  - `data/hub.gd`: `EXPEDITIONS_PER_MONTH = 3`, `HEAL_COST = 10`, `HEAL_AMOUNT = 25`, `TORCH_COST = 40`,
    `TORCH_STEP = 30`, `TORCH_MAX = 390`, `REVIVE_FRACTION = 0.5`.
  - `data/camps.gd`: `CAMPS = {race: {name, npc, track_names}}`,
    `PER_RANK = {vitality: 0.15, might: 0.10, swiftness: 0.05}`,
    `RANK_COSTS = [{gold: 30, items: {goblin_ear: 4}}, {gold: 70, items: {orc_tusk: 3, goblin_ear: 4}},
    {gold: 140, items: {wolf_pelt: 2, crystal_shard: 3}}]`.
- **GameState:** `expeditions_left := 3` and `upgrades := {vitality: 0, might: 0, swiftness: 0}`, both
  saved; on load missing values become 3 / zeros; `reset()` clears them. New
  `stat_multiplier(track) -> float` and `buy_rank(track) -> bool` (spends `gold` + `stash`, applies
  Vitality to max and current HP). Reads `stash` (loot system).
- **Input:** `interact` = E (no clash on the map; E in the cave stays for Absorb).
- **AudioManager ids:** new `town_ambient`, `upgrade`, `tax_paid`, `collector`; existing `click`, `heal`,
  `torch_upgrade`, `step`.
- **Build order** (each step testable with F5):
  1. `data/hub.gd` + GameState fields + the 3-expedition rule in the **old menu** (criteria 4-11).
  2. Explore map scene: walking, edges, camera.
  3. Interaction zones + building panels (reuse the menu logic).
  4. Camps + `data/camps.gd` + upgrades (needs `stash` from the loot system).
  5. HUD bar, audio ids, collector sequence.
  6. Swap in the generated art (`docs/MAP_PROMPTS.md` section 4).
- **Test plan:** criteria 4-11 first (old menu), then 1-3 and 18-19 (map), then 12-16 once `stash` exists.

After implementing: press F5, check the Output panel for errors, then PR.
