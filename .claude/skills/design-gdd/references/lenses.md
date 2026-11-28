# Lenses (apply yourself, spawn nothing)

A lens is a way of looking at the work. Write each as its own short block named by role,
then present conflicts to the user. The user decides; you write.

## Routing: which lenses a system gets in Section C

Use `Category` from `systems-map.md`. If two rows fit, use the union and say why.

| System type | Primary | Also apply |
|---|---|---|
| Combat, damage, health (`combat-core`) | game | systems (formulas), ai (enemy interaction), art (hit feedback), audio |
| Enemies, AI (`enemies`, `boss-*`) | game | ai (perception, telegraph fairness), systems (state table), art (tint = HP), audio |
| Loot, essences, tax (`loot-essences`) | economy | systems (curves), game (loops), ux (popup flow) |
| Hub, menus, HUD (`hub`) | game | ux (flow), art (style), godot (Control nodes, web) |
| World, maze, fog (`maze-floor1`, `fog-torch-timer`) | game | level (spatial), godot (shader/web), art |
| Audio (`audio`) | game | audio (event list), godot (web audio unlock, bus) |
| Save/infrastructure (`save-load`, `web-deploy`) | systems | godot (feasibility) |
| Art pass (`art-pass`) | art | game (readability), godot (import, size budget) |

## Roles

- **game**: the core loop this serves, the player's decisions and what makes each interesting,
  what the player cannot do, whether the rules deliver the fantasy.
  *StoneVeil pillars to test against:* tension from fog and torch; a greedy descent under a 120 s
  clock; risk vs reward with doubling tax; readable fair combat (telegraphs, tint instead of bars).
- **systems**: rules precise enough to implement; every valid transition in the state table (flag
  impossible/missing ones); feedback loops (positive loops named, with what damps them); formula
  boundaries at min, max and 0. Every `data file` variable is a knob.
- **economy**: faucets (gold from stones, shatter value) and sinks (tax, heal, torch); price vs
  progression at early/mid/late; dominant purchase; time to afford the month-N tax.
- **ai**: what the enemy perceives (aggro range, line of sight) and decides; telegraph and reaction
  windows the player can read (0.6 s red telegraph rule); cost of the behaviour at 20+ enemies.
- **level**: the spaces the system needs; pacing across the maze; entrance, center chamber, exit.
- **ux**: the flow and its steps; the key information is the most prominent; feedback on every
  action; accessibility floor (nothing by colour alone, readable text at 1280x720, non-pausing popup
  must not block input unexpectedly).
- **art**: visual feedback for each event; palette (blue crystal cavern, dark slate stone, warm
  brown/orange accents); crisp pixels with Nearest filter; HP is body tint only; floor palettes
  differ per floor; AI-generated assets must be credited.
- **audio**: what each event sounds like and why; mix priority of a warning cue over ambience;
  pitch variation to avoid repetition; web audio only starts after a click.
- **godot**: feasibility on Godot 4.7.2, Compatibility renderer, Web export. Pool projectiles and
  particles; no heavy allocation per frame; keep shaders simple; keep each script under ~300 lines;
  content in `godot/data/*.gd`; shared state only in `GameState`; one owner per `.tscn`.
  Where an API detail is uncertain say "verify in the editor docs".

## QA lens (Section H)

- Coverage: >= 1 criterion per core rule, 1 per formula, plus an edge case that could ship broken.
- Independently testable: Given/When/Then with a measurable Then. Reject "feels balanced",
  "is responsive", "works as designed": rewrite with a threshold or move to a playtest question.
- A teammate can run it from the GIVEN alone.
- Boundaries: formula criteria test 0 and the cap as well as a typical value.
- Cross-system: at least one criterion crosses a dependency boundary.
- Mark each `auto` / `playtest` / `visual`.

## Pillar check (end of design, replaces the original's creative-director gate)

Read the finished GDD from disk. For each pillar above ask: is it served by a rule, or only by
wording? Name any rule, number or edge case that weakens one, with its section. Verdict:
**ALIGNED**, **CONCERNS** (sections + issues) or **MISALIGNED** (redesign list). If you cannot
tell because the pillars are unstated, say **NOT ASSESSED** and name what is missing. Never
default to ALIGNED. Record it in the GDD header as
`> **Pillar check**: <verdict> <date>`.

## Limits

Lenses advise; the user decides. No code, and no file writes outside the section cycle.
