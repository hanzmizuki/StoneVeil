# StoneVeil

A dark top-down dungeon crawler made for the Xsolla game jam. Descend into a
fog-filled crystal labyrinth with a dying torch, grab what you can, and get back
to the Hub before the cave collapses. The tax collector does not wait.

**Play in the browser:** https://hanzmizuki.github.io/StoneVeil/

> Work in progress. See [Status](#status) for what is playable today.

## The loop

1. **Hub (Raphdonia):** pay the monthly tax, heal, upgrade your torch, then enter the labyrinth.
2. **Labyrinth:** a freshly generated cross-shaped maze every run. You only see what your torch lights.
3. **Expedition timer:** you have 120 seconds. At 0:00 the cave collapses and you lose 5 HP every 2 seconds until you get out.
4. **Tax:** it doubles every month (`50 x 2^(month-1)`). Can't pay, and it's game over.

## Controls

| Input | Action |
|---|---|
| `W` `A` `S` `D` | Move |
| Mouse | Aim (the player faces the cursor) |
| `Esc` | Pause menu. Closes an open shop, bag or trait window first. In the Hub: Resume / Exit to Main Menu. In the cave: Resume only, you leave through an exit portal or by dying. "Exit Game" is on the title screen |

Attack and Essence skills are planned and not bound yet.

## Status

Checkpoints are tracked in [`docs/CHECKPOINTS.md`](docs/CHECKPOINTS.md).

| Area | State |
|---|---|
| Title, Hub (tax, heal, torch), Game Over, save/continue | Done |
| Player movement and wall collision | Done |
| Seeded cross-shaped maze, Floor 1 scene | Done (wall edge outlines and floor shadows included) |
| Fog of war, torch, 120 s collapse timer, crystal glows | Done |
| Web deploy to GitHub Pages | Done |
| Combat, enemies, loot and Essences, boss | Not started |
| Hub link to the real Floor 1 | Not started (the Hub still opens the test room) |

## Run it locally

You need **Godot 4.7.2** (exactly that version; the project file records it).

1. Open `godot/project.godot` in the Godot editor.
2. Press `F5` to run from the Title screen, or open `godot/scenes/floor.tscn` and press `F6` to go straight into Floor 1.
3. Check the Output panel for errors.

The `src/` folder is the old Phaser prototype. It is legacy and not used.

## Web build

Pushes to `main` that touch `godot/**` are exported and deployed by
`.github/workflows/pages.yml`. To run the workflow by hand, use the Actions tab.
The deployed build is about 10 MB over the wire (the raw `.wasm` is about 39 MB, served gzipped).

## Project layout

```
godot/
  scenes/            title, hub, game_over, test_room, floor
  scripts/
    autoload/        GameState (all shared run state + save)
    maze/            CrossMask, MazeGenerator, Floor
    fog/             Fog (fog of war + torch + glows)
    expedition_timer.gd
  assets/            tileset, sprites, design references
docs/
  CHECKPOINTS.md     team plan and status
  design/            design docs
```

## Credits

- **Tileset:** Craftpix free assets (https://craftpix.net/freebies/). *Licence terms still to be verified before release; see `godot/assets/license.txt`.*
- **Character sprites:** to be credited here once chosen.
- **Engine:** Godot Engine 4.7.2.
- **Team:** Xsolla game jam entry by the StoneVeil team.
