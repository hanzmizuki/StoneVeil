# StoneVeil: Team Checkpoints

Engine: **Godot 4.7.2**, GDScript, Compatibility renderer, Web export to GitHub Pages / itch.io.
Open `godot/project.godot`. The old Phaser prototype in `src/` is legacy and not used.

Status: ✅ done · 🟡 partly done · ⬜ not started

## Team rules (read first, avoids merge pain)

1. **One owner per scene/script at a time.** `.tscn` files merge badly. Don't edit someone else's scene without telling them.
2. **Content lives in data files** (`godot/data/*.gd` or `.json`: essences, enemies, bosses, floors). Balancing never touches game logic.
3. **Branch per checkpoint:** `cp3-maze`, `cp5-enemies`, and so on. Open a PR into `main` and keep `main` always runnable.
4. **Commit the `.uid` files** Godot generates. Never commit `.godot/` or `build/`.
5. **Use Godot 4.7.2 exactly.** The project file records the version.
6. **No API keys in game code.** Generated art goes in `godot/assets/`.
7. Keep each script under ~300 lines. Shared state only in the `GameState` autoload.
8. After any change: press F5, check the Output panel for errors, then PR.

## Current state

| Area | Status |
|---|---|
| Project setup, GameState autoload + save, Title, Hub (tax / heal / torch), Game Over | ✅ |
| Player movement + wall collision (placeholder circle) | ✅ |
| Tileset imported, fog of war shader, HUD (test room only) | 🟡 |
| GitHub Pages deploy workflow | 🟡 (needs Pages turned on in repo settings; never run yet) |
| Everything below | ⬜ |

---

## CP1: Foundation ✅
Project, GameState, Title/Hub/GameOver, player move, test room.
**Done when:** the Title → Hub → test room loop runs with no errors.

## CP2: Web deploy 🟡
- [ ] Repo Settings → Pages → Source = GitHub Actions
- [ ] Run the workflow, fix any export errors
- [ ] Open the live URL in Chrome **and** Firefox, confirm the game starts
**Done when:** the live link plays Title → Hub → room.
**Owner type:** anyone with repo admin. About 30 min. **Do this early** so web bugs show up early.

## CP3: Maze + Floor 1 map ⬜
- [ ] `MazeGenerator` (seeded `RandomNumberGenerator`): recursive backtracker + a few loop openings
- [ ] Cross-shaped mask template (hand-made), maze fills only the mask
- [ ] Center chamber, top entrance, Exit Portal spot
- [ ] Wall auto-tiling (edges/corners) from the Craftpix `walls_floor.png`
- [ ] Wall collision generated from the grid
- [ ] Same seed → same maze; different seeds keep the cross silhouette
**Files:** `scripts/maze/maze_generator.gd`, `scripts/maze/cross_mask.gd`, `scenes/floor.tscn`
**Depends on:** CP1. **Done when:** every run differs, always a cross, always connected, and the player can walk from entrance to center.

## CP4: Combat core ⬜
- [ ] Cleave (LMB): arc hitbox toward the mouse, ~0.15 s active, cooldown
- [ ] Roar (RMB): area knockback + brief damage reduction, cooldown
- [ ] Hit-stop ~40 ms (pause the update step only, not a global time scale)
- [ ] Knockback, screen shake, hit flash
- [ ] Player HP and death → back to Hub
**Files:** `scripts/combat/*.gd`, edits to `player.gd`
**Depends on:** CP1 (can use the test room). **Done when:** you can hit a dummy target and feel the juice.

## CP5: Enemies (FSM) ⬜
- [ ] State machine: idle/patrol → aggro → chase → 0.6 s red telegraph → lunge → recovery
- [ ] Enemies can't hit through walls (line-of-sight check)
- [ ] **Swarmer** (fast, weak) first, then **Brute** (slow, long telegraph)
- [ ] **Spitter** (ranged, telegraphed projectile, pooled) ← cut first if behind
- [ ] HP shown only as body tint (healthy → dark red). No numbers, no bars.
- [ ] Hit-stop on every kill, death particles
**Files:** `scripts/enemies/*.gd`, `data/enemies.gd`
**Depends on:** CP4. **Done when:** each enemy's telegraph is readable and fair.

## CP6: Fog, torch, timer ⬜
Fog shader exists in the test room and needs to move into a reusable module.
- [ ] Fog as its own scene/node, works with camera scrolling (not fixed to screen coords)
- [ ] Enemies and pickups visible only inside the torch radius
- [ ] Crystals emit small permanent glows
- [ ] Camera follow + zoom for 1280x720
- [ ] 120 s Expedition Timer; at 0:00 crimson tint, 5 dmg every 2 s until exit or death
**Files:** `scripts/fog/fog.gd`, `scripts/expedition_timer.gd`
**Depends on:** CP3. **Done when:** the torch upgrade visibly widens the light, and the collapse hurts.

## CP7: Loot + Essences ⬜
- [ ] Magic Stones (gold) drop from enemies and crystals; pickup to GameState
- [ ] Essence orb drop chance; walking over opens a non-pausing popup: **[E] Absorb** into a slot 1–3, or **[Q] Shatter** for gold
- [ ] Essence data: id, name, passiveType, passiveValue, activeSkillId, cooldown, color
- [ ] Passives: speed, armor, frenzy, regen, ambush, max_hp (apply instantly)
- [ ] Active skills on keys 1/2/3 with cooldown icons in the HUD
- [ ] Ship **4 Essences first (Must)**, then 6 (Should): dash, shockwave, heal pulse, torch flare, rage buff, shield
**Files:** `data/essences.gd`, `scripts/essence/*.gd`, `scripts/loot/*.gd`
**Depends on:** CP4, CP5. **Done when:** absorb → passive applies → skill works with a cooldown icon.

## CP8: Hub completion ⬜
- [ ] Essence slot panel with tooltips
- [ ] Enter Labyrinth goes to the real Floor 1 (replaces the test room)
- [ ] Gold and Essences kept after returning
- [ ] Tax = 50 × 2^(month−1); unpaid → Game Over + full reset; paid → next month
- [ ] Month = 3 expeditions: Cave Mouth locks after the 3rd until tax is paid; arriving unable to pay → Game Over
- [ ] Explore map: Raphdonia in the centre, Cave Mouth north, 3 race camps (design: `docs/design/hub.md`)
- [ ] Own race's camp sells Vitality / Might / Swiftness ranks for gold + materials from stash
- [ ] Save/Continue works across restarts
**Files:** `scenes/hub.tscn` (explore map), `scripts/hub.gd`, `scripts/ui/*`, `data/hub.gd`, `data/camps.gd`
**Depends on:** CP3, CP7. **Done when:** a full run loops: Hub → Floor 1 → Hub → pay tax → month 2.

## CP9: Floor 1 boss ⬜
- [ ] Crystal Golem in the center chamber, 2 telegraphed attacks (AoE slam ring)
- [ ] Summons Swarmers at 50% HP
- [ ] HP by tint only; dramatic intro; death slow-mo
- [ ] Guaranteed Essence drop; opens the Exit Portal
**Files:** `scripts/boss/crystal_golem.gd`, `data/bosses.gd`
**Depends on:** CP5, CP7. **Done when:** beatable, and the exit returns to the Hub.

> **MVP line:** CP1–CP9 + saving + audio basics is the **Must** tier. Don't start CP10–11 until this is playable end to end.

## CP10: Floor 2 + final boss ⬜ (Should)
- [ ] `data/floors.gd`: a second floor with a different palette and silhouette (ring or X mask)
- [ ] Elite enemy variants via tint + stat scaling
- [ ] Hollow King: 3 phases, charge, fire zones, enrage at 33%
- [ ] Win screen
**Depends on:** CP9. **Done when:** a player can win the game.

## CP11: Audio + juice ⬜
- [ ] AudioManager with procedural SFX (hit, cleave, roar, pickup, absorb, boss) + one looping ambient track
- [ ] Mute button (browsers need a click first; the Title screen covers it)
- [ ] Bloom-like glow, vignette, particles (pooled)
- [ ] Player sprite swap: xzany "Top-Down Adventurer" (**check its license first**)
**Can start any time:** doesn't block anything.

## CP12: Art pass ⬜
- [ ] Floor 1 look: blue crystal cavern palette, glowing entrance, ice-crystal essence clusters
- [ ] Floor 2 palette
- [ ] Enemy / boss / pickup sprites (placeholders are fine until late)
- [ ] Credits screen: Craftpix tileset + xzany sprite + any other credits
**Can start any time:** each new image costs money from the jam budget, so ask first.

## CP13: Ship ⬜ (reserve the last ~5 h, **no new features**)
- [ ] Balance pass (tax curve vs gold income)
- [ ] Bug-fix pass; no console errors; 60 FPS on a mid laptop
- [ ] Web build under 20 MB, tested in Chrome + Firefox
- [ ] itch.io page: cover image, screenshots, credits, controls
- [ ] Verify the Craftpix and xzany license terms are met
- [ ] README: how to play, how to run, credits

---

## Who can work in parallel

| Track | Checkpoints | Needs from others |
|---|---|---|
| **A: World** | CP3 → CP6 | none |
| **B: Combat & enemies** | CP4 → CP5 → CP9 | can build in the test room, no maze needed |
| **C: Systems & UI** | CP7 → CP8 | needs enemy drops from B for testing |
| **D: Audio & art** | CP11, CP12 | none, can start now |
| **E: Release / QA** | CP2 → CP13 | owns the deploy and the web testing |

Merge order: A and B in parallel → C joins when enemies exist → CP9 → CP10.

## Cut first if behind
Spitter · extra Essences (stay at 4) · Floor 2 palette variants · pause menu · tutorial text beyond one hint line. Floor 2 and its boss (CP10) go only if CP1–CP9 isn't solid.

## Open items for the team
- Check the **Craftpix** license (`godot/assets/license.txt` only links to their page).
- Check the **xzany** sprite license and frame layout before using it.
- Turn on GitHub Pages (CP2).
