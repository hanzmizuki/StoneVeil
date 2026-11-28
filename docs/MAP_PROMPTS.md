# StoneVeil: map design and image prompts

How the Floor 1 map works today (from the code), the flow of one run, and prompts for making map art.
The map code belongs to Track A (Mizi): `godot/scripts/maze/`. Art made from these prompts goes in
`godot/assets/design/` (concepts) or `godot/assets/` (game art).

## 1. How Floor 1 is built (what the code does)

| Piece | Value | Where |
|---|---|---|
| Shape | a **plus sign (+)**, 4 arms, seen from above | `cross_mask.gd` |
| Grid | 15 x 15 cells; each arm is 5 cells wide | `CrossMask.SIZE`, `ARM_FIRST..ARM_LAST` |
| Cell | 3 x 3 floor tiles + 1-tile walls between cells = 61 x 61 tiles | `MazeGenerator.STRIDE` |
| Tile | 16 px art drawn at 2x = 32 px in the world | `floor.gd TILE` |
| Corridors | 3 tiles wide, walls 1 tile thick | `CELL_TILES` |
| Maze | recursive backtracker (a perfect maze) + 8 extra openings so there are loops | `DEFAULT_LOOPS` |
| Entrance | top of the vertical arm, cell (7, 0) | `CrossMask.ENTRANCE` |
| Center chamber | 3 x 3 cells, fully open: boss + Exit Portal | `CHAMBER_FIRST..LAST`, `CENTER` |
| Crystals | 8, placed in dead ends, glow through the fog | `floor.gd CRYSTAL_COUNT` |
| Seed | random every run; the same seed gives the same maze | `fixed_seed` |
| Camera | 2x zoom: about 20 x 11 tiles on screen | `CAMERA_ZOOM` |

Why a cross: from the entrance the player always heads **down toward the center**, but the side arms
hold the dead ends with crystals and loot. Going sideways costs time, so it's a gamble against the
120 s timer. That trade-off is the core of the map.

## 2. The flow of one run

1. **Hub:** pay tax, heal, upgrade the torch, then Enter Labyrinth.
2. **Top entrance:** the 120 s timer starts, the fog hides everything outside the torch.
3. **Explore the arms:** goblins (common) in the corridors, now and then an orc (rare), crystals in dead ends.
4. **Rift (optional, new idea):** a crack in the wall of one arm opens into a side cave. Werewolves only
   spawn here (`data/monsters.gd`, zone `"rift"`). More danger, more gold and Essence drops.
5. **Center chamber:** the Crystal Golem boss (CP9). Beating it opens the **Exit Portal**.
6. **Out:** through the portal, gold and Essences are kept, back to the Hub. Next month the tax doubles.
7. **Fail states:** at 0:00 the cave collapses (5 damage every 2 s). At 0 HP the player is sent back to the Hub.

Open questions for the team:
- **Rift placement:** one rift per floor, at the end of a random side arm? Does it open only after some
  time, or after killing X monsters? Does it close when the collapse starts?
- **Return path:** is the Exit Portal the only way out, or can the player walk back to the top entrance
  (keeping the loot) without fighting the boss?

## 3. Prompts

All prompts: paste the STYLE line, then the prompt. Download PNG at the biggest size.

**STYLE**
```
2D pixel art, top-down view seen straight from above, dark fantasy crystal cavern, slate-blue stone,
cool blue and teal palette with warm torch light and violet magic accents, crisp hard square pixels,
no anti-aliasing, no blur, no text, no labels, no UI.
```

### 3a. Concept / mood image of Floor 1 (for the itch.io page, title, pitch)
```
A dungeon level map shaped exactly like a plus sign with FOUR arms only (up, down, left, right), NOT a
star, NOT diagonal arms. Each arm is filled with a twisting maze of narrow corridors with many corners
and dead ends, not straight halls. One-tile dark stone walls, three-tile-wide corridors.
Top arm end: an entrance gate lit by an orange torch.
Exact center: a square open chamber with a glowing blue crystal golem and a swirling violet portal.
Small ice-blue crystal clusters glow in some dead ends. One arm has a jagged purple rift crack in its
wall leading to a small side cave with red eyes in the darkness.
Black fog covers everything outside the corridors.
```
What went wrong the first time (`godot/assets/design/floor1_concept.png`): the model drew 8 straight
arms. Saying **"exactly FOUR arms, NOT a star, NOT diagonal"** and **"twisting maze, many dead ends,
not straight halls"** fixes most of it. Image models are bad at real mazes, so treat this as mood art,
not a layout reference. The real layout is the code.

### 3b. Rift side cave (art for the rift area)
```
A small irregular side cave seen from above, entered through a jagged glowing violet crack in a stone
wall. Cracked dark floor with violet light leaking through the cracks, bones and claw marks, broken
crystals, darker and more dangerous than the main maze. About 6 x 6 tiles. No characters.
```

### 3c. Map props (single objects, for the game itself)
Ask for each on its own, **solid flat #FF00FF magenta background**, centered, so it can be cut out:
```
<OBJECT>, single game prop, top-down 3/4 view, centered, flat solid #FF00FF background, about 64 pixels.
```
| OBJECT | Used for |
|---|---|
| a glowing ice-blue crystal cluster growing from the floor | dead-end crystals (replaces `crystal.svg`) |
| a swirling violet magic portal ring on a stone floor | Exit Portal (CP9) |
| a stone archway entrance gate with a burning torch on each side | top entrance |
| a jagged glowing violet crack in a stone wall | rift entrance |
| a pile of glowing gold magic stones | Magic Stone pickup (CP7) |
| a floating glowing essence orb with a soft aura | Essence pickup (CP7) |

### 3d. Floor 2 (CP10, only if Floor 1 is solid)
Same prompt as 3a with a different shape and palette, for example:
```
...shaped like a RING (a donut) around a central island, volcanic red rock and ember-orange lava cracks
instead of blue crystal...
```

## 4. The explore map: Raphdonia and the race camps (CP8 / CP12)

Design source: `docs/design/hub.md` (walkable explore map about 2x2 screens, Raphdonia in the centre,
Cave Mouth to the north, a camp for each race; walk up and press E, no fighting).
Mood: **"back from the dark, but not safe"**: warm lamplight and quiet after the cold blue cave, with
the Tax Office always looming.

### Layout (the map as BUILT: 40 x 26 tiles = 1280 x 832 world px, camera follows at 2x)

This is the real layout from `godot/data/town.gd` (not the early sketch). Every box is drawn in code today, so each
prompt below replaces one of them. Door = the tile you stand on to press E. Tile = 32 world px.

```
        col 0                    20                      39
 row 0  +----------------------------------------------------+
        |   trees                                      trees |
 row 3  |                  [ CAVE MOUTH  6x3 ]                |  north: you come OUT here
        |                         | dirt road                 |
 row 11 |                         |                           |
 row 13 |             [TAX OFFICE] [HEALER]       (4x3 each)  |  warm orange / green roofs
 row 14 | [HUMAN OATH SHRINE 5x3]   town square + well   [ELF RUNE GROVE 5x3]
 row 15 |  west  ======= main east-west road =======  east   |
 row 19 |             [TORCH SMITH][ESSENCE ALTAR]    \       |
 row 21 |                         |             [TRADING POST 5x3]   <- NEW, south-east
 row 24 |                [ BARBARIAN INK PIT 5x3 ]            |  south
 row 25 +----------------------------------------------------+
```

| Place | Door tile (col,row) | Footprint (tiles) | Kind |
|---|---|---|---|
| Cave Mouth | 20, 3 | 6 x 3 | start an expedition |
| Tax Office | 17, 13 | 4 x 3 | pay the tax (only on tax day) |
| Healer | 23, 13 | 4 x 3 | heal for gold |
| Torch Smith | 17, 19 | 4 x 3 | torch radius upgrade |
| Essence Altar | 23, 19 | 4 x 3 | equip Essences (coming) |
| **Trading Post (new)** | **29, 21** | **5 x 3** | **sell monster materials for gold** |
| Human Oath Shrine (west) | 7, 14 | 5 x 3 | human's racial traits |
| Elf Rune Grove (east) | 33, 14 | 5 x 3 | elf's racial traits |
| Barbarian Ink Pit (south) | 20, 24 | 5 x 3 | barbarian's racial traits |

Raphdonia itself is the cluster of four buildings round the square (about 12 x 10 tiles). Walking from the square:
Cave Mouth 3.6 s, farthest camp 3.9 s, Trading Post about 3.6 s (at walking pace; Shift runs about 1.7x faster).
Ask for art **bigger than needed** (about 2x the world size); it is scaled down sharp, like the characters.

**TOWN STYLE** (paste first in every town / map prompt)
```
2D pixel art, top-down 3/4 view (we see the roofs and the front walls), small dark-fantasy mining town
and its surroundings at dusk, warm orange lamplight and lit windows, cobblestone, dark slate roofs,
weathered wood and stone, dark grass and dirt paths, cool blue night shadows, crisp hard square pixels,
no anti-aliasing, no blur, no text, no UI.
```

### 4a. Whole explore map (ONE image: paste this whole prompt)

The first concept came out **isometric** (a tilted corner view). The game is a flat top-down grid, so this prompt
says "straight down" three times and describes the layout as a compass, which image tools follow much better than
coordinates. Use it as a **mood and layout reference** first; whole-map images can't be cut into game tiles.

```
2D pixel art game map, seen STRAIGHT DOWN from directly above like a flat plan (NOT isometric, NOT angled, no
perspective, no tilt), a wide rectangular overworld, dark-fantasy mining village at dusk, warm orange lamplight in
the village and cold blue night around it, crisp hard square pixels, no anti-aliasing, no blur, no text, no UI,
no people, no characters.

Layout, exactly like a compass, all connected by brown dirt roads:
- TOP CENTER (north): a dark cave mouth cut into a rocky cliff, wooden mine beams, a torch on each side, cold blue
  crystal glow inside. A wide dirt road runs from it straight down to the village.
- CENTER: a small village around a cobblestone square with a stone well in the middle. Around the square, four
  buildings: top-left a grim stone tax office with a dark tower and a gold coin sign, top-right a small herbalist
  cottage with green roof and a lit window, bottom-left a forge with a glowing orange furnace, bottom-right a round
  stone altar with three glowing sockets and a floating blue crystal.
- BOTTOM RIGHT (south-east), a short road off the main road: a busy trading post, a sturdy timber shop with a wide
  lit window of hanging furs, goblin ears on strings and orc tusks on a rack, a hanging scale sign, stacked crates
  and sacks, a covered wagon beside it, warm yellow lantern light.
- LEFT (west): a human camp, a grey stone oath shrine on a low platform with silver and blue banners and candles.
- RIGHT (east): an elf camp, a ring of tall trees with glowing green runes carved into the bark and hanging charms.
- BOTTOM CENTER (south): a barbarian camp, three hide tents around a stone fire pit, bone totems, red war paint.
Dark grass everywhere else with small rocks, flowers and a few dark trees, thicker trees along all four edges
so the map feels enclosed.
```

**If it still comes out angled**, add this line at the very start: `Orthographic top-down plan view, like a game
level layout or a blueprint, every building drawn as its roof seen from above.` and remove the word "village".

**Then make the real game art piece by piece** (4c to 4i below), uploading the whole-map image as the style
reference so the colours match.

### 4b. Ground (tileable)
One image each, **seamless tile, flat top-down**, no lighting baked in:
```
seamless tileable cobblestone ground tile, dark grey stones, moss between them, top-down, 16x16 pixel art scaled up
seamless tileable packed dirt road tile, top-down, 16x16 pixel art scaled up
seamless tileable dark grass with small stones, top-down, 16x16 pixel art scaled up
```

### 4c. Buildings (one per image, for the game)
Prompt: `TOWN STYLE. <BUILDING>, single building, centered, flat solid #FF00FF background, nothing else.`

| Building | BUILDING text | Footprint |
|---|---|---|
| Tax Office | a grim stone guildhall with a tall narrow dark tower, iron-barred windows, heavy iron door, a hanging gold coin sign, a red wax seal banner | 6x4 |
| Healer | a small crooked timber cottage, herb garden with pots, a mortar and pestle sign, one warm lit window, smoke from the chimney | 4x3 |
| Torch Smith | an open-front forge with a stone furnace glowing orange, an anvil, a rack of torches and lanterns, a chimney with sparks | 4x3 |
| Essence Altar | a round stone shrine on three steps, three empty glowing sockets in a ring, a small blue crystal floating above | 3x3 |
| **Trading Post** (south-east, on the road to the camps) | a sturdy two-storey timber trading house with a wide lit shop window full of hanging furs, bundles of goblin ears on strings, and orc tusks on a rack; a big hanging scale sign over the door; crates and sacks stacked outside; a covered wagon cart beside it; warm yellow lantern light | 5x3 |
| Cave Mouth (on the map, north edge, not in town) | a dark cave mouth in a rough rock cliff, wooden mine beams, a torch on each side, cold blue crystal glow deep inside, a warning sign | 4x4 |

Variants to ask for later: **Tax Office with its door open and red light inside** (tax day), **Cave Mouth
with a wooden barrier across it** (locked after the 3rd expedition).

### 4d. Props (one per image, `#FF00FF` background, about 1x1 to 2x2 tiles)
```
iron street lamp with a warm flame          wooden notice board with a nailed tax notice
round stone well with a bucket               stack of wooden crates and barrels
small market stall with a cloth awning      wooden bench
broken mine cart with rocks                 low wooden fence segment
hanging cloth banner on a pole              flower pots by a door
```

### 4e. Town NPCs (sprite sheets, same layout as the character sheets)
Use the sheet prompt from `ANIMATION_PROMPTS.md` with rows **IDLE 4, TALK 4**, side view facing right,
background `#4F6066`, each figure about 140 px tall:

| NPC | CHARACTER |
|---|---|
| Tax collector | a tall thin pale man in a long black coat and tall hat, holding a ledger and a quill, cold smile |
| Healer | an old hunched woman with a grey shawl, a bundle of herbs and a small glass vial |
| Torch smith | a burly bald man with a leather apron, soot on his arms, a hammer and a lit torch |
| Altar keeper | a quiet hooded figure in deep blue robes, face hidden, glowing hands |

| **Trader** | a cheerful stout merchant with a bushy red beard, a patched green coat and a wide hat, a heavy coin purse on his belt, a hand scale in one hand and a bundle of monster furs over his shoulder |

The tax collector also gets a **WALK 6** row: he walks to the player when tax day comes.

### 4f. HUD icons (one image, a row of icons, `#FF00FF` background, each about 32 px)
```
gold coin, red heart, torch flame, empty essence slot (glowing ring), calendar page (month),
small boot print (expeditions left)
```

### 4g. Race camps (one per image, `#FF00FF` background, for the game)
Prompt: `TOWN STYLE. <CAMP>, a small camp seen from above, centered, flat solid #FF00FF background, nothing else.`

| Camp | CAMP text | Footprint |
|---|---|---|
| Human Oath Shrine (west) | a grey stone shrine on a low platform, a kneeling cushion before a candle-lit altar, two silver and blue banners, a rack of old shields | 8x6 |
| Elf Rune Grove (east) | a ring of tall slender trees with glowing green runes carved into the bark, hanging wooden charms and feathers, a mossy carving stump with tools | 8x6 |
| Barbarian Ink Pit (south) | three hide tents around a stone fire pit, bone totems with skulls, a low wooden ink bench with bowls of black and red ink, red war paint on the rocks | 8x6 |

Each camp needs one **"lit"** variant (its sign glows) for when it is your race's camp.

### 4h. Camp NPCs (sprite sheets, same layout as the character sheets)
Same sheet prompt as 4e, rows **IDLE 4, TALK 4, WORK 4** (WORK = the upgrade being done):

| NPC | CHARACTER |
|---|---|
| Oath Keeper (human) | an old knight in a worn silver surcoat, grey beard, holding a sword upright like a cross, blue sash |
| Rune Carver (elf) | a slender elf with long silver hair braided with beads, green hooded cloak, a small glowing carving knife and a wooden charm |
| Tattoo Artist (barbarian) | a broad bald barbarian woman covered in black and red tattoos, bone needle and a bowl of ink, fur shoulder wrap |

### 4i. Upgrade icons (one image, a row of icons, `#FF00FF` background, each about 32 px)
```
Vitality: a red heart wrapped in a black tattoo line / a green rune / a silver oath seal (3 variants)
Might: a clenched fist / a sharp rune / a sword crest (3 variants)
Swiftness: a running boot / a wind rune / a feather crest (3 variants)
Materials: a pointed goblin ear, a curved orc tusk, a grey wolf pelt, a blue crystal shard
Trading: a small hand scale / a coin purse / a stack of gold coins (3 icons for the Trading Post panel)
```

### Tips for the town
- Generate the **Tax Office first**. It sets the look, so upload it as the reference for the rest.
- Keep the **same 3/4 angle** for every building, or they won't sit together on one map.
- **Warm town, cold cave:** the only blue light on the map should come from the Cave Mouth and the Altar.
  That's what ties the two places together.
- Save as `art_source/town/<name>.png` (camps: `art_source/camps/<name>.png`). Claude cuts them out and places them.

Concept made: `godot/assets/design/raphdonia_concept.png` (layout and mood are right, but it came out
**isometric**; the game is a straight top-down grid, so make the game buildings one by one with 4c).

## 5. The three dungeon levels

Each level is a new **shape** (mask), **palette**, **hazard** and **boss**, so a run feels like going
deeper. One level per expedition, unlocked by beating the boss of the one before (`floors_cleared`).

| | Level 1: Crystal Caverns | Level 2: Drowned Mine | Level 3: Hollow Throne |
|---|---|---|---|
| Shape | plus sign (+), 4 arms (built) | ring around a flooded central pit | X, 4 diagonal arms |
| Entrance | top of the vertical arm | south of the ring | the four arm tips (random one) |
| Boss room | centre chamber | island in the pit, 2 bridges | centre, where the arms cross |
| Palette | ice blue, teal, slate | rust amber, wet black stone, murky teal water | obsidian black, ember red, bone |
| Light | crystals glow in dead ends | hanging lanterns, some broken | lava cracks glow, no crystals |
| Monsters | goblin (common), orc (rare) | orc (common), goblin (common) | elite goblin / orc / werewolf |
| Rift | 1, werewolves | 1-2, werewolves | rift cracks everywhere: werewolves roam |
| Hazard | none (learn the timer) | flooded tiles: speed x0.7 | lava cracks: 4 dmg per second standing on them |
| Boss | Crystal Golem (CP9) | Orc Warlord: big tinted orc, charge + war cry summons goblins | Hollow King (CP10): 3 phases, charge, fire zones, enrage at 33% |
| Timer | 120 s | 120 s | 100 s |

> Team note: CHECKPOINTS has **two** floors (CP10 = Floor 2 + Hollow King). Three levels add
> **Level 2** and push the Hollow King to Level 3. Level 3 (and Level 2's boss) go on the
> **cut-first list** if CP1-CP9 isn't solid. Masks and palettes belong in `data/floors.gd` (Track A).

### Prompts for every level (same 4 kinds per level)

Paste **STYLE** (section 3) first, then swap in the level's words. Save as
`art_source/levels/<level>_<kind>.png` and send them back; they are used as references for the
real tiles, props and bosses.

**Kind A: concept map** (mood + layout reference)
```
Top-down 2D pixel art dungeon level map seen straight from above. Shape: <SHAPE>. Every arm is a
twisting maze of narrow corridors with many corners and dead ends, not straight halls, one-tile dark
walls, three-tile-wide corridors. <ENTRANCE>. <BOSS ROOM>. Palette: <PALETTE>. Light: <LIGHT>.
<RIFT>. <HAZARD LOOK>. Black fog outside the corridors. No characters, no text.
```

**Kind B: tile set** (for the game tiles, like the Craftpix `walls_floor.png`)
```
Pixel art top-down dungeon tile set on a flat #FF00FF background, a neat grid of separate 16x16 tiles
scaled up 4x with no gaps blending: plain floor x3 variants, cracked floor, wall top, wall front,
wall outer corner, wall inner corner, wall end, floor edge shadow, small decoration x3.
Palette: <PALETTE>. Material: <MATERIAL>. No characters, no text.
```

**Kind C: props** (one image, a row of separate objects on `#FF00FF`)
```
Row of separate top-down 3/4 pixel art dungeon props on a flat #FF00FF background, evenly spaced,
not touching: <PROPS>. Palette: <PALETTE>. No text.
```

**Kind D: boss sprite sheet** (same layout as the character sheets, background `#4F6066`)
```
2D pixel art sprite sheet, ONE boss monster, side view facing RIGHT: <BOSS>. True pixel art, crisp
hard pixels, no anti-aliasing, about 32 colours, 1-pixel dark outline. Strict grid, one animation per
row, equal cells, same size and same feet baseline in every frame, clear gaps, nothing overlapping
the next frame. Each figure about 260 pixels tall. Flat solid #4F6066 background, small row labels
on the far left. Rows: <ROWS>
```

### Level 1: Crystal Caverns
| Slot | Text |
|---|---|
| SHAPE | a plus sign with FOUR arms only (up, down, left, right), NOT a star |
| ENTRANCE | an entrance gate with orange torches at the top end of the vertical arm |
| BOSS ROOM | a square open chamber in the exact centre with a violet exit portal |
| PALETTE | ice blue, teal and dark slate, with violet magic accents |
| MATERIAL | dark slate cave rock with ice-blue crystal veins |
| LIGHT | small glowing ice-blue crystal clusters in the dead ends |
| RIFT | one arm has a jagged purple rift crack leading to a small side cave |
| HAZARD LOOK | (none) |
| PROPS | crystal cluster x3 sizes, broken mine cart, wooden support beam, skull pile, rock rubble, purple rift crack |
| BOSS | a hulking golem made of ice-blue crystal shards, glowing core in its chest, huge fists |
| ROWS | IDLE 4, WALK 6, SLAM (both fists smash the ground, shockwave ring) 6, SUMMON (raises arms, crystals glow) 5, HURT 2, DEATH 6 (shatters into crystals) |

### Level 2: Drowned Mine
| Slot | Text |
|---|---|
| SHAPE | a RING (a donut) of maze corridors around a large flooded pit in the middle, NOT a cross |
| ENTRANCE | a collapsed mine entrance with wooden beams at the bottom (south) of the ring |
| BOSS ROOM | a rocky island in the centre of the dark water, reached by two rickety wooden bridges |
| PALETTE | rusty amber, wet black stone, murky teal water, warm lantern orange |
| MATERIAL | wet black rock, rotten wooden mine supports, rusty rails |
| LIGHT | hanging oil lanterns on beams, a few broken and dark |
| RIFT | one or two purple rift cracks in the outer wall |
| HAZARD LOOK | some corridors are flooded with shallow murky water, ripples |
| PROPS | hanging lantern lit and broken, rusty mine cart on rails, wooden support beam, flooded floor patch, barrel of explosives, rope bridge piece |
| BOSS | a giant orc warlord, green skin, bone and iron armour, a huge spiked club, war paint, broken tusks |
| ROWS | IDLE 4, WALK 6, CHARGE (runs forward with the club low) 6, SMASH (overhead club slam) 6, WAR CRY (roars, summons) 4, HURT 2, DEATH 6 |

### Level 3: Hollow Throne
| Slot | Text |
|---|---|
| SHAPE | a big letter X with FOUR diagonal arms meeting in the middle, NOT a plus sign |
| ENTRANCE | small collapsed archways at the outer tip of each diagonal arm |
| BOSS ROOM | a round throne room where the arms cross, a broken black throne on a raised dais |
| PALETTE | obsidian black, ember red and orange, pale bone |
| MATERIAL | black obsidian rock, glowing red lava cracks, bones set in the walls |
| LIGHT | lava cracks glowing red along the corridors, braziers, no crystals |
| RIFT | many small purple rift cracks spread through every arm |
| HAZARD LOOK | glowing lava cracks across some corridor floors |
| PROPS | stone brazier with fire, bone pile, broken throne piece, iron cage, lava crack floor patch, chained skeleton |
| BOSS | the Hollow King, a tall empty suit of black crowned armour with nothing inside, red fire in the eye slits and chest, a long greatsword, a torn red cape |
| ROWS | IDLE 4, WALK 6, CHARGE (greatsword thrust dash) 6, FIRE SLAM (sword into the ground, fire bursts) 6, ENRAGE (armour cracks, fire flares) 5, HURT 2, DEATH 8 (armour collapses into a pile, crown rolls) |

### Concept maps made (Kind A, 2026-11-28)
| File | Result |
|---|---|
| `art_source/levels/level1_concept.png` | correct 4-arm plus, torch gate on top, portal in the centre, crystals, rift on the left arm. Arms are halls more than a maze (the code makes the real maze). |
| `art_source/levels/level2_concept.png` | ring around a flooded pit, rock island in the middle, wooden bridges (3, design says 2), lanterns, 2 rifts, broken beams at the south entrance. |
| `art_source/levels/level3_concept.png` | X with 4 diagonal arms, black throne on a round dais in the centre, bone archways at the tips, red lava cracks, purple rifts, braziers. |

### Order to generate (cheapest path)
1. One **concept map** per level (3 images): check the mood and shape first.
2. **Tile sets** (3 images): these matter most, they become the walls and floors.
3. **Bosses** (3 sheets), then **props** (3 images) last.

## 6. Tips
- **Say the shape twice** ("plus sign, FOUR arms, not a star"). Image models love symmetry and add arms.
- **Describe the walls in tiles** (1 tile thick, 3 tiles wide) to get something closer to the game grid.
- **Props on magenta, one per image.** Whole-map images can't be cut into game tiles.
- **Upload the concept image as a reference** when making props so the colours match.
- Keep the camera **straight from above** for maps and **3/4 view** for props and characters.
