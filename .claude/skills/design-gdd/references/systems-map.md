# StoneVeil systems map

Replaces the original's `systems-index.md`. Source of truth for scope is `docs/CHECKPOINTS.md`;
if they disagree, CHECKPOINTS wins and this file should be updated.

Person 1 = World, Person 2 = Combat and enemies, Person 3 = Systems, UI and content.
Tier: **Must** = CP1-CP9 plus saving and basic audio. **Should** = CP10-CP12. CP13 = ship.

| System (kebab-case) | CP | Owner | Category | Tier | Depends on | Likely files |
|---|---|---|---|---|---|---|
| `web-deploy` | 2 | P1 | Core | Must | none | `.github/workflows/*`, `export_presets.cfg` |
| `maze-floor1` | 3 | P1 | Gameplay | Must | player | `scripts/maze/maze_generator.gd`, `scripts/maze/cross_mask.gd`, `scenes/floor.tscn` |
| `combat-core` | 4 | P2 | Gameplay | Must | player | `scripts/combat/*.gd`, `player.gd` |
| `enemies` | 5 | P2 | Gameplay | Must | combat-core | `scripts/enemies/*.gd`, `data/enemies.gd` |
| `fog-torch-timer` | 6 | P1 | Gameplay | Must | maze-floor1 | `scripts/fog/fog.gd`, `scripts/expedition_timer.gd` |
| `loot-essences` | 7 | P3 | Economy | Must | combat-core, enemies | `data/essences.gd`, `scripts/essence/*.gd`, `scripts/loot/*.gd` |
| `hub` | 8 | P3 | UI | Must | maze-floor1, loot-essences | `scripts/hub.gd`, `scripts/ui/*` (GDD: docs/design/hub.md) |
| `boss-floor1` | 9 | P2 | Gameplay | Must | enemies, loot-essences | `scripts/boss/crystal_golem.gd`, `data/bosses.gd` |
| `floor2-final-boss` | 10 | P2 | Gameplay | Should | boss-floor1 | `data/floors.gd`, `scripts/boss/hollow_king.gd` |
| `audio` | 11 | P3 | Audio | Should (basics are Must) | none (called by all) | `scripts/autoload/audio_manager.gd` |
| `art-pass` | 12 | P3 | Presentation | Should | none | `assets/**`, credits scene |
| `save-load` | 8 | P3 | Persistence | Must | game-state | `scripts/autoload/game_state.gd` |
| `ship` | 13 | all | Meta | Must | everything | README, itch page |

Already built (CP1, do not redesign, only reference): `GameState` autoload + save, Title,
Hub (tax / heal / torch), Game Over, player movement + wall collision, test room.

## Hand-offs between owners (design these as explicit interfaces)

- P2 -> P3: enemy death emits a drop request (position, enemy id). Loot listens. Define the signal in the `enemies` GDD, consume it in `loot-essences`.
- P1 -> P2: the center chamber and Exit Portal spot for the boss. Until the maze exists, the boss is tested in the test room.
- P1 <-> P3: palettes live in `data/floors.gd`; torch radius lives in `GameState`.
- Everyone -> `audio`: other systems only call `AudioManager.play("<id>")`. Each GDD lists the sound ids it needs.

## Category hints (used for which sections are required, see sections.md)

`Gameplay`, `UI`, `Audio`, `Economy`, `Persistence`, `Core`, `Presentation`, `Meta`.
