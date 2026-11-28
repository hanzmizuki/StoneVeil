# StoneVeil: AI art prompts (characters and monsters)

Copy-paste prompts for your own AI image tool. Every number below was read from the game code
(`godot/scripts/player_visual.gd`, `godot/data/races.gd`, `godot/data/monsters.gd`), so a sheet that follows
this page drops in without code changes. If the code changes, update section 1 first.

**Recommended method: one sprite sheet per character** (section 2). It keeps the character identical in every
frame. Drawing frame by frame (section 6) drifts between images and is only a fallback.

---

## 1. What the game needs (single source of truth)

The camera zooms 2x and sprites are drawn at 0.5x, so **1 sheet pixel = 1 screen pixel**. A figure should be
drawn at the height below, and **crisp**: lossy JPG/WebP, soft painted shading and gradients all turn blurry.

| Character | Figure height (sheet px) | idle | walk | attack | hurt | death | Not used by the game yet |
|---|---|---|---|---|---|---|---|
| human (knight) | 96 | 4 | 8 | 5 | 2 | 6 | run 7, attack2 4, attack3 4, run_attack 6, jump 6, defend 5, protect 1 |
| elf (archer) | 92 | 4 | 10 | 5 | 2 | 4 | run 10, attack_charged 4, knockdown 5 |
| barbarian | 118 | 4 | 7 | 6 | 2 | 5 | run 10, attack_sweep 4, attack2 5, jump 4, defend 5, protect 1 |
| goblin | 69 | 4 | 4 | 4 | 2 | 4 | telegraph 3 (the goblin already has it) |
| orc | 120 | 7 | 8 | 5 | 3 | 5 | run 8, run_attack 5, attack2 4, attack3 4, jump 8 |
| werewolf | 87 | 8 | 8 | 6 | 2 | 2 | run 7, run_attack 7, attack2 4, attack3 5, jump 8 |

- **Required rows: idle, walk, attack, hurt, death.** Anything else is optional and unused today, so do not spend
  generations on run, jump or defend until gameplay needs them.
- **Impact frame** (the frame where the blow or arrow must visibly land; the hit is registered on it):
  human frame 3 of 5 (sword strikes) · elf frame 5 of 5 (arrow leaves the bow) · barbarian frame 5 of 6 (axe hits the
  ground) · goblin 2 of 4 · orc 4 of 5 · werewolf 5 of 6. Draw the build-up before it and the recovery after it.
- **Elf arrows are drawn by the game.** Do not draw a flying arrow in her attack frames.
- **Enemy health is shown only by tinting the body toward dark red.** Draw monsters in a light, desaturated base
  colour. A monster that is already dark red or black shows no tint.
- **Changing a frame count?** Tell Claude, so the count in `player_visual.gd` is updated to match.

---

## 2. Character sheet (side view)

The side view faces **right**; the game mirrors it for left. Paste this, then fill in `<CHARACTER>` and `<ROWS>`:

```
2D pixel art sprite sheet for an action game, ONE character, side view facing RIGHT.
CHARACTER: <CHARACTER>.
True pixel art: crisp hard square pixels, every pixel the same size, no anti-aliasing, no blur, no soft
painterly shading, no gradients, limited palette of about 32 colours, 1-pixel dark outline around the figure.
Layout: a strict grid. One animation per row, frames left to right, every frame in an equal-size cell,
the character the SAME size and the feet on the SAME baseline in every frame, a clear gap between frames,
the weapon never overlapping the next frame. Each figure about <HEIGHT> pixels tall.
Plain flat solid background, one single colour, no texture, no ground, no shadows, no scenery.
Small row labels on the far left only.
ROWS: <ROWS>
```

| Character | CHARACTER | HEIGHT |
|---|---|---|
| human | a knight in steel plate armour and a closed helmet, brown leather belt, longsword and a round shield | 120 |
| elf | a slim female elf archer, long white hair, pointed ears, green tunic with a dark green hooded cloak, brown leather boots and gloves, a white wooden longbow, quiver on the back | 115 |
| barbarian | a muscular red-haired barbarian, bare chest with scars, leather straps, fur boots, a huge double-bladed axe | 145 |

(HEIGHT is ~20% above section 1 so the cut-out can be scaled down cleanly instead of up.)

**ROWS** (counts are the real ones from section 1):

- **human:** `IDLE 4, WALK 8, ATTACK 5 (sword slash with the shield up: weight back, sword raised behind the shoulder, strike forward and down, follow-through low, recover), HURT 2, DEATH 6`
- **elf:** `IDLE 4, WALK 10, ATTACK 5 (bow: ready, draw, full draw and aim, release with the string snapping forward, follow-through; NO flying arrow), HURT 2, DEATH 4`
- **barbarian:** `IDLE 4, WALK 7, ATTACK 6 (heavy overhead axe smash: raise over the head, hold, swing down, axe hits the ground, pull back, hold), HURT 2, DEATH 5`

**Tips**
- **Download PNG, never JPG/WebP.** Take the largest size the tool offers (the current barbarian and elf sheets are 2752x1536).
- **Upload an existing sheet as a style reference** so every character shares one pixel size and look.
- **Background:** one flat colour that does not appear in the character. The AI never hits the exact colour you ask
  for (our sheets came back anywhere from `#505E61` to `#53646C`); that is fine as long as it is flat.
- Swing trails and sparks are fine, but keep them inside the frame's own cell.
- One character per sheet. Never mix two on one sheet.
- Save to `art_source/<char>_sheet.png`. The cutter (`tools/slice_char_sheets.py`) uses **hard-coded boxes** for
  each row, so a new layout needs those boxes updated: tell Claude and it will do it and show you a preview.

---

## 3. Front and back views (4 directions)

`player_visual.gd` already uses `<char>_<anim>_south.png` (facing the camera) and `<char>_<anim>_north.png` (back
turned) when they exist, and falls back to the side view otherwise. **Nothing cuts these sheets yet**:
`tools/` has no front/back slicer, so say so when you hand the sheet over and Claude will write it.

Only these rows are needed (hurt and death stay side-only):

| Row | Frames | Pose |
|---|---|---|
| IDLE FRONT / IDLE BACK | 4 | standing, facing the viewer / back to the viewer |
| WALK FRONT / WALK BACK | 6-8 | walking toward / away from the viewer (any count works, the game counts them) |
| ATTACK FRONT / ATTACK BACK | 5-6 | the same attack as the side sheet, aimed toward / away from the viewer |

**Keeping the character identical:**
1. Upload the character's current sheet as the reference (`art_source/<char>_sheet.png`, or
   `art_source/knight_sheets/steel_a.png` for the human).
2. Start the prompt with "Same character, same outfit, same colours and same pixel size as the reference. Do not redesign."
3. Same flat background colour, and "each figure exactly as tall as in the reference".

```
Same character, same outfit, same colours and same pixel size as the reference sprite sheet. Do not redesign.
2D pixel art sprite sheet, 3/4 top-down view, ONE character: <CHARACTER from section 2>.
True pixel art: crisp hard square pixels, no anti-aliasing, no blur, no painterly shading, about 32 colours,
1-pixel dark outline.
Layout: strict grid, one animation per row, frames left to right in equal cells, the character the same
size and the feet on the same baseline in every frame, a clear gap between frames, nothing overlapping
the next frame. Each figure exactly as tall as in the reference.
Plain flat solid background, the same single colour as the reference, no ground, no shadows, no scenery.
Small row labels on the far left only.
Rows:
IDLE FRONT 4 (facing the viewer), WALK FRONT 8 (walking toward the viewer), ATTACK FRONT 5 (<ATTACK>, toward the viewer),
IDLE BACK 4 (back to the viewer), WALK BACK 8 (walking away from the viewer), ATTACK BACK 5 (<ATTACK>, away from the viewer)
```

`<ATTACK>`: human = sword slash with the shield up · elf = draw the bow and release (no arrow drawn) ·
barbarian = heavy overhead axe smash into the ground (use 6 frames for him).

Save as `art_source/<char>_sheet_frontback.png`.

---

## 4. Monsters

**Already in the game:** goblin (swarmer), orc (brute), werewolf (rift only). They have sheets, but
**orc and werewolf have no telegraph strip**, and the telegraph is the 0.6 s warning before every attack that makes
combat fair. That is the most useful art to add next.

**Telegraph prompt** (upload the monster's existing sheet as the reference, one sheet per monster):

```
Same character, same outfit, same colours and same pixel size as the reference sprite sheet. Do not redesign.
2D pixel art sprite sheet, side view facing RIGHT, ONE monster: <orc | werewolf>.
True pixel art: crisp hard square pixels, no anti-aliasing, no blur, no gradients, 1-pixel dark outline.
One row, 3 frames left to right, the figure the same size and the feet on the same baseline in every frame,
a clear gap between frames. Same flat single-colour background as the reference. Small row label on the far left.
Row: TELEGRAPH 3 (frame 1: crouching and pulling back, body coiling; frame 2: fully coiled, shaking, mouth open;
frame 3: maximum tension, drawn back as far as it goes, about to explode forward). The pose must be obvious at small size.
```

**Not built yet** (CHECKPOINTS says cut the Spitter first if behind schedule):

| Monster | Role | CHARACTER | Figure height |
|---|---|---|---|
| Spitter | ranged, telegraphed projectile | a hunched cave creature, thin pale green-grey body, swollen throat sac, wide mouth, long thin arms, small glowing cyan eyes | ~100 |
| Crystal Golem | Floor 1 boss, centre chamber | a huge golem made of jagged pale blue ice crystals and grey stone, glowing cyan core in the chest, thick crystal fists, small crystal head | ~240 (about 120 px in the world, fits the 9-tile chamber) |

Use the section 2 prompt with `HEIGHT` from this table and rows:
- **Spitter:** `IDLE 4, WALK 4, TELEGRAPH 3 (throat sac swelling, head thrown back), ATTACK 4 (head snaps forward, green spit leaves the mouth, sac shrinks), HURT 2, DEATH 4`
- **Golem:** `IDLE 4, WALK 6 (slow heavy steps), TELEGRAPH 3 (both fists raised above the head, cracks glowing brighter), ATTACK 4 (fists slam the ground, crystal shards fly, shockwave ring), HURT 2, DEATH 6 (crumbles into crystal pieces)`

Monsters belong to Person 2. Check with them before spending generations.

---

## 5. When you have the images

1. Put sheets in `art_source/` (see names above). Do not put 1024 px originals under `godot/`: the web build must stay under 20 MB.
2. Tell Claude which character and which rows are new. It cuts them with the slicer, shows a preview image of every strip,
   and you check feet alignment and size before anything is committed.
3. Open the Godot editor once so the new files import, then run the Title screen and play that character.
4. Add the credits (section 7).

---

## 6. Fallback: one image per frame

Use only when a tool cannot make a sheet. Counts are the table in section 1.

- 1024x1024 square, solid pure magenta `#FF00FF`, one centred character, **feet near the bottom, the same size in every frame**.
- File names: `<name>_<animation>_<frame>.png` (for example `human_walk_3.png`) in `art_source/frames/<char>/`.
  There is no cutter for this in `tools/` yet, so ask Claude to cut them.
- **Make the idle frame 1 first**, then upload it as the reference for every other frame (reference strength ~0.6-0.8), paste the same
  STYLE and CHARACTER text word for word, change only the pose line, reuse the seed, and keep the best of 2-3 tries.

**STYLE:** `top-down 3/4 view 2D dark-fantasy pixel art character sprite, crisp hard pixel edges, no anti-aliasing, limited palette matching a dark slate-blue stone dungeon tileset with warm brown and orange accents, single character centered, full body visible head to feet, facing down toward the viewer, flat solid pure magenta (#FF00FF) background, no shadow, no ground, no text, no border, no UI`

**NEGATIVE:** `blurry, smooth gradients, anti-aliasing, 3D render, realistic, photo, extra limbs, extra characters, cropped body, different outfit, different hair, different colors, text, watermark, frame border, shadow, background scenery`

**Pose lines**

| Animation | Frames | Pose line pattern |
|---|---|---|
| idle | 4 | `standing relaxed, neutral` · `chest rises 1 pixel` · `neutral` · `chest lowers 1 pixel` |
| walk | 8 (cut to your count) | for each half-cycle: `contact: left foot forward, right arm forward` · `down: body lowest, weight on left foot` · `passing: right leg swings past, body highest` · `up: pushing off`, then repeat mirrored |
| attack | 5-6 | `anticipation` · `wind-up (weapon raised)` · `strike (impact frame, see section 1)` · `follow-through` · `recovery` |
| hurt | 2-3 | `head and torso snap back, eyes shut` · `staggering` · `back to neutral, slightly hunched` |
| death | 4-6 | `struck, buckling` · `dropping to the knees` · `tipping over` · `almost horizontal` · `lying on the ground` · `lying still` |

The weapon stays in the same hand in every frame. The game adds the white hit flash itself, so draw hurt in normal colours.

---

## 7. Credits (CP12)

- All generated art is **AI-generated**: put the tool name and "AI-generated" on the credits screen.
- **Before shipping, confirm where `art_source/knight_sheets/` and `art_source/monster_sheets/` came from and that their licence allows
  use in the game.** This page does not record their source.
