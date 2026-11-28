# StoneVeil: AI prompts for animation frames

## Sprite sheet prompts (current way: one whole sheet per character)

The game now cuts whole sprite sheets (`tools/slice_knight_sheets.py`, `tools/slice_char_sheets.py`).
Sizes in the game (the camera zooms 2x):

| Character | Figure in the texture | Drawn at | In the world | On screen |
|---|---|---|---|---|
| human (knight) | 96 px tall | 0.5x | 48 px | 96 px |
| barbarian (tank) | 118 px tall | 0.5x | 59 px | 118 px |
| elf (archer) | 92 px tall | 0.5x | 46 px | 92 px |

So for full detail every figure should be **at least ~120 px tall on the sheet** (barbarian ~140 px), and
clean. What makes a sheet blurry: lossy JPG/WebP, soft "painted" pixels, figures too small, gradients.

### Prompt (fill in the CHARACTER and ROWS parts)

```
2D pixel art sprite sheet for a side-scrolling action game, ONE character, side view facing RIGHT.
CHARACTER: <who, e.g. "a muscular red-haired barbarian with a huge double-bladed axe, bare chest, fur boots">.
True pixel art: crisp hard square pixels, every pixel the same size, no anti-aliasing, no blur, no soft
painterly shading, no gradients, limited palette of about 32 colours, 1-pixel dark outline around the figure.
Layout: a strict grid. One animation per row, frames left to right, every frame in an equal-size cell,
the character the SAME size and the feet on the SAME baseline in every frame, a clear gap between frames,
the weapon never overlapping the next frame. Each figure about 140 pixels tall.
Plain flat solid background, one single colour (#4F6066), no texture, no ground, no shadows, no scenery.
Small row labels on the far left only.
ROWS: <see below>
```

ROWS for the barbarian:
`IDLE 4, WALK 8, RUN 8, ATTACK (heavy overhead axe smash: raise over head, hold, swing down, axe hits the
ground, pull back) 6, HURT 2, DEATH 5, DEFEND 4`

ROWS for the elf:
`IDLE 4, WALK 8, RUN 8, ATTACK (bow: aim, full draw, release, follow-through, no flying arrow) 4,
CHARGED SHOT 4, HURT 2, DEATH 5`

### Tips
- **Download PNG, never JPG/WebP.** If the tool only gives JPG, take the largest size it offers.
- **Upload the knight sheet as a style reference** so all three share one pixel size and look.
- Swing trails and sparks are fine, but keep them inside the frame's own cell.
- One character per sheet. Don't mix two characters on one sheet.
- After saving, put it at `art_source/<barbarian|elf>_sheet.png`. If the layout changes, the boxes in
  `tools/slice_char_sheets.py` need updating (ask Claude).

---

## Front and back sheets (4 directions)

The game already supports 4 directions (`player_visual.gd`). The current sheets are the **side** view
(east, mirrored for west). Add one more sheet per character with the **front** (south: walking toward
the camera) and **back** (north: walking away, we see their back). Until it exists, the side view is used.

Only these are needed (hurt and death stay side-only, like most top-down packs):

| Row | Frames | Pose |
|---|---|---|
| IDLE FRONT | 4 | standing, facing the viewer, breathing |
| WALK FRONT | 8 | walking toward the viewer |
| ATTACK FRONT | 5-6 | the same attack as the side sheet, aimed toward the viewer |
| IDLE BACK | 4 | standing, back to the viewer |
| WALK BACK | 8 | walking away from the viewer |
| ATTACK BACK | 5-6 | the same attack, aimed away from the viewer |

### How to keep the character identical (most important)
1. **Upload the character's current side sheet as the reference image** (`art_source/<char>_sheet.png`,
   or for the human `art_source/knight_sheets/steel_a.png`).
2. Start the prompt with: "Same character, same outfit, same colours and same pixel size as the reference
   sheet. Do not redesign."
3. Keep the same background colour as the reference, and **the same figure height** (the ruler is the
   reference: "each figure exactly as tall as in the reference").
4. Download the biggest size, PNG if possible.

### Prompt (paste, then fill in CHARACTER and ATTACK)

```
Same character, same outfit, same colours and same pixel size as the reference sprite sheet. Do not redesign.
2D pixel art sprite sheet, 3/4 top-down view, ONE character: <CHARACTER>.
True pixel art: crisp hard square pixels, no anti-aliasing, no blur, no painterly shading, about 32 colours,
1-pixel dark outline.
Layout: strict grid, one animation per row, frames left to right in equal cells, the character the same
size and the feet on the same baseline in every frame, a clear gap between frames, nothing overlapping
the next frame. Each figure exactly as tall as in the reference.
Plain flat solid background, the same single colour as the reference, no ground, no shadows, no scenery.
Small row labels on the far left only.
Rows:
IDLE FRONT 4 (facing the viewer), WALK FRONT 8 (walking toward the viewer), ATTACK FRONT 6 (<ATTACK>, toward the viewer),
IDLE BACK 4 (back to the viewer), WALK BACK 8 (walking away from the viewer), ATTACK BACK 6 (<ATTACK>, away from the viewer)
```

Fill in:

| Character | CHARACTER | ATTACK |
|---|---|---|
| human | a knight in steel plate armour and a closed helmet, brown leather belt, longsword and a round shield | sword slash with the shield up |
| elf | a slim female elf archer, long white hair, pointed ears, green tunic with a dark green hooded cloak, brown leather boots and gloves, a white wooden longbow, quiver on the back | draw the bow and release an arrow |
| barbarian | a muscular red-haired barbarian, bare chest with scars, leather straps, fur boots, a huge double-bladed axe | heavy overhead axe smash into the ground |

Save as `art_source/<char>_sheet_frontback.png` and ask Claude to cut it: the strips come out as
`<char>_idle_south.png`, `<char>_walk_north.png` and so on, and the game picks them up by itself.

---

## Older way: one image per frame

For generating frames in your own AI image tool. Each frame = one image.
Frame counts match the game code (`player_visual.gd`), so the files drop straight in.

## How to keep the character the same in every frame (most important)

AI tools drift between images. To stop that:
1. **Make one reference image first** (the "idle frame 1" prompt). Pick the version you like.
2. **For every other frame, upload that reference** to your tool's image-reference / image-to-image feature
   (names vary: "reference image", "character reference", "img2img", "style reference"), keep the reference
   strength high (about 0.6-0.8), and paste the frame prompt below.
3. **Always paste the same STYLE block and the same CHARACTER block** word for word. Only the POSE line changes.
4. Use the **same seed** for every frame of one character if your tool has a seed setting.
5. Generate 2-3 options per frame and keep the one closest to the reference.
6. If one frame is bad, regenerate only that frame. Do not change the character block.

## Output rules (so I can process the files)

- Square image, 1024x1024 if possible.
- Solid pure magenta background `#FF00FF`, nothing else in the picture.
- One character, centered, **feet near the bottom, same size in every frame**.
- File names: `<name>_<animation>_<frame>.png`, e.g. `human_walk_3.png`.
- Put them in a folder, for example `art_source/frames/human/`, and tell me the path.
  I will cut out the background, scale to 128x128, align the feet, and build the sprite sheets.

---

## STYLE block (paste into every prompt)

```
top-down 3/4 view 2D dark-fantasy pixel art character sprite, crisp hard pixel edges, no anti-aliasing,
limited palette matching a dark slate-blue stone dungeon tileset with warm brown and orange accents,
single character centered, full body visible head to feet, facing down toward the viewer,
flat solid pure magenta (#FF00FF) background, no shadow, no ground, no text, no border, no UI
```

## NEGATIVE prompt (if your tool has one)

```
blurry, smooth gradients, anti-aliasing, 3D render, realistic, photo, extra limbs, extra characters,
cropped body, different outfit, different hair, different colors, text, watermark, frame border, shadow, background scenery
```

---

## CHARACTER blocks (paste the one you are drawing)

**HUMAN**
```
a human knight: polished steel plate armor, short brown hair, bare face (no helmet), dark blue cloak with gold clasps,
brown leather belt, steel boots, holding a longsword with a gold crossguard
```

**ELF**
```
an elf ranger: long pointed ears, long silver-white hair, slim build, dark grey leather armor with green accents,
green hooded cloak, brown belt, dark boots, holding a brown wooden recurve bow
```

**BARBARIAN**
```
a barbarian warrior: huge muscular build, bare chest, brown fur shoulder pads, red war paint on face and arms,
long braided dark beard, leather straps and wrist wraps, brown fur loincloth, fur-wrapped boots,
holding a large two-handed iron axe
```

---

## ANIMATION frames: HUMAN, ELF, BARBARIAN

Prompt format: `[STYLE block]. [CHARACTER block]. [POSE line]`
Frame counts: **idle 4, walk 6, attack 5, hurt 3, death 6** = 24 images per character.
Minimum version if you are short on time: idle 2, walk 4, attack 3, hurt 1, death 3 (tell me and I will change the counts in the code).

### IDLE (4 frames, loops, tiny movement only)

| # | POSE line |
|---|---|
| 1 | `standing relaxed, weapon held at his side, neutral pose, chest at normal height` (this is your reference image) |
| 2 | `same standing pose, chest rises very slightly, shoulders 1 pixel higher, cloak/hair barely moves` |
| 3 | `same as frame 1, neutral pose` |
| 4 | `same standing pose, chest lowers slightly, shoulders 1 pixel lower, cloak/hair barely moves the other way` |

### WALK (6 frames, loops, walking toward the viewer)

| # | POSE line |
|---|---|
| 1 | `walking, contact pose: left foot forward touching the ground, right foot behind, right arm forward, left arm back` |
| 2 | `walking, down pose: body lowest, weight on left foot, right foot lifting off the ground` |
| 3 | `walking, passing pose: right leg swinging forward past the left leg, body highest, arms level at the sides` |
| 4 | `walking, contact pose: right foot forward touching the ground, left foot behind, left arm forward, right arm back` |
| 5 | `walking, down pose: body lowest, weight on right foot, left foot lifting off the ground` |
| 6 | `walking, passing pose: left leg swinging forward past the right leg, body highest, arms level at the sides` |

Weapon stays in the same hand and same position in all 6 frames.

### ATTACK (5 frames, plays once)

**Human (sword swing)**
| # | POSE line |
|---|---|
| 1 | `anticipation: weight shifts back, sword hand pulls slightly back, knees bent a little` |
| 2 | `wind-up: sword raised high behind the shoulder, body leaning back, front foot planted` |
| 3 | `strike: sword slashing forward and down across the body, body lunging forward, arm fully extended` |
| 4 | `follow-through: sword low and past the body on the far side, torso twisted, leaning forward` |
| 5 | `recovery: sword coming back to the side, body straightening, almost back to standing` |

**Barbarian (two-handed axe)**
| # | POSE line |
|---|---|
| 1 | `anticipation: gripping the axe with both hands, crouching slightly, axe pulled back` |
| 2 | `wind-up: axe raised high over the head with both hands, back arched, mouth open roaring` |
| 3 | `strike: axe slamming down in front, body lunging forward, both arms fully extended` |
| 4 | `follow-through: axe head low near the ground, body bent forward, heavy` |
| 5 | `recovery: lifting the axe back up, straightening, almost standing` |

**Elf (bow shot)**
| # | POSE line |
|---|---|
| 1 | `anticipation: reaching back to draw an arrow, bow held out in the left hand` |
| 2 | `drawing: bowstring pulled back to the cheek, arrow nocked, bow arm straight, one eye aiming` |
| 3 | `release: bowstring just released, hand open, a bright arrow leaving the bow, recoil in the shoulder` |
| 4 | `follow-through: bow arm still extended, string vibrating, body steady` |
| 5 | `recovery: lowering the bow, relaxing, almost standing` |

### HURT (3 frames, plays once)

| # | POSE line |
|---|---|
| 1 | `hit reaction: head and torso snapping back, eyes squeezed shut, arms flung out, weapon loose in the hand` |
| 2 | `staggering: leaning back, one knee bent, grimacing, recovering` |
| 3 | `recovered: back to the neutral standing pose, slightly hunched` |

The code adds the white hit flash itself, so draw these in normal colors.

### DEATH (6 frames, plays once, stays on the last frame)

| # | POSE line |
|---|---|
| 1 | `struck: head thrown back, weapon slipping from the hand, knees starting to buckle` |
| 2 | `falling: dropping to the knees, weapon falling, head down` |
| 3 | `collapsing: tipping sideways, one hand to the ground` |
| 4 | `falling over: body mostly horizontal, almost on the ground` |
| 5 | `landing: lying on the ground on the side, weapon beside the body, limbs loose` |
| 6 | `dead: lying still on the ground, same as frame 5 but fully relaxed, weapon on the ground` |

---

## MONSTER blocks

Enemy HP is shown only by **tinting the body from healthy to dark red**, so draw monsters in a **light, neutral base
color** (pale grey, bone, light stone). Do not draw them already red or dark.

**SWARMER**: small fast cave crawler
```
a small fast cave crawler: low spiny insect-like body, pale blue-grey chitin shell, six thin legs, two glowing red eyes,
small sharp mandibles, about half the size of a human
```

**BRUTE**: big slow ogre
```
a hulking stone-skinned ogre: very wide heavy body, light grey cracked stone hide with faint glowing orange cracks,
huge fists, tiny head, short thick legs, about twice the size of a human
```

**SPITTER**: ranged enemy (cut this first if behind schedule)
```
a hunched cave creature: thin pale green-grey body, swollen throat sac, wide mouth, long thin arms,
small glowing cyan eyes, about the size of a human
```

**CRYSTAL GOLEM**: Floor 1 boss
```
a huge golem made of jagged pale blue ice crystals and grey stone, glowing cyan core in the chest,
thick crystal fists, small crystal head, about three times the size of a human
```

For the Golem use a **bigger canvas** (it will be scaled to 192x192 in the game, not 128).

### MONSTER animation frames

Frame counts: **idle 4, walk 4, telegraph 3, attack 4, hurt 2, death 5** = 22 images per monster.
(The 3 telegraph frames are the 0.6 s red warning before every attack. It is the most important animation for fair combat.)

**IDLE (4)**: same pattern as the humans: `standing`, `breathing in slightly`, `standing`, `breathing out slightly`.

**WALK (4)** (Swarmer: scuttling, Brute: stomping, Spitter: hunched shuffle, Golem: slow heavy steps)
| # | POSE line |
|---|---|
| 1 | `moving forward, left side legs/leg forward, body low` |
| 2 | `moving forward, legs passing, body slightly raised` |
| 3 | `moving forward, right side legs/leg forward, body low` |
| 4 | `moving forward, legs passing, body slightly raised` |

**TELEGRAPH (3)** (the readable warning, pose must be obvious at small size)
| # | POSE line |
|---|---|
| 1 | `warning: crouching down and pulling back, body coiling, ready to attack` |
| 2 | `warning: fully coiled, body shaking, eyes/cracks glowing brighter, mouth open` |
| 3 | `warning: maximum tension, body drawn back as far as it goes, about to explode forward` |

**ATTACK (4)**
| # | Swarmer (lunge) | Brute (smash) | Spitter (spit) | Golem (slam) |
|---|---|---|---|---|
| 1 | `launching forward, legs pushing off` | `fist raised high overhead` | `head thrown back, throat sac swollen` | `both fists raised high above the head` |
| 2 | `mid-air lunge, mandibles open wide` | `fist slamming down hard` | `head snapping forward, mouth open, green spit leaving` | `fists slamming into the ground, crystal shards flying` |
| 3 | `landing, body stretched forward` | `fist on the ground, body bent over it` | `mouth open, spit flying away, sac small` | `crouched with fists in the ground, shockwave ring` |
| 4 | `recovering, pulling back` | `slowly straightening up` | `closing the mouth, sac refilling` | `slowly lifting fists, straightening` |

**HURT (2)**: `flinching, body jerked back, eyes shut` and `recovering to the neutral pose`.

**DEATH (5)** (Swarmer curls up on its back, Brute topples, Spitter collapses, Golem crumbles into crystal pieces)
| # | POSE line |
|---|---|
| 1 | `struck: body jerking back, staggering` |
| 2 | `falling: losing balance, limbs flailing` |
| 3 | `collapsing: hitting the ground` |
| 4 | `lying down: limbs going limp` |
| 5 | `dead: completely still on the ground, eyes/glow gone` |

---

## Facing directions (optional, later)

Everything above faces **down**. The game mirrors left/right. A back-facing (up) version is a second set:
repeat the same prompts with `facing away from the viewer, back view` instead of `facing down toward the viewer`.
Do this only for walk + idle first (10 images per character); attacks can reuse the front view.

## Credits

If you use AI-generated art, add it to the credits screen (CP12): tool name + "AI-generated".

## Suggested order (so you can test early)

1. Human: idle 1 (reference) -> walk 1-6 -> look at it in the game before doing anything else.
2. Human: attack, hurt, death.
3. Swarmer (all frames), then Brute. Spitter and Golem later.
4. Elf, then Barbarian.
