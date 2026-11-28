# Asset prompts (spec only, never calls the API)

Use this to turn a GDD's Visual/Audio section into prompts. **This skill writes prompts only.**
Generating an image is a separate step the user asks for; it costs about US$0.04 each, so confirm
before suggesting a batch, and do one at a time unless the user asks for more.

## Shared STYLE block (paste at the end of every sprite prompt)

> top-down 3/4 view 2D dark-fantasy pixel art, crisp pixel edges, limited palette matching a dark
> slate-blue stone dungeon tileset with warm brown and orange accents (blue crystal cavern accents:
> deep navy, cyan glow, ice-white highlights), flat solid pure magenta (#FF00FF) background, no
> shadow, no text, single subject centered

Why magenta: the cutout script removes it to get a transparent background. Why 128x128 frames and
Nearest filter: this is how the existing human / elf / barbarian sheets were made.

## Conventions
- Characters: 128x128 frame, feet at the bottom, idle sheet = 4 frames side by side (512x128).
- Files go in `godot/assets/sprites/`. Raw 1024px originals stay outside `godot/` (e.g. `art_source/`)
  so the web build stays under 20 MB.
- Import setting for pixel art: Filter = Nearest.
- Credit: AI-generated assets must appear on the credits screen.

## Prompt template per asset
`<subject: shape, silhouette, 2-3 key colours, one signature feature>. <size/view>. <STYLE>`

Examples to adapt: Swarmer (fast spiny crawler, pale shell, red eyes), Brute (hulking stone ogre,
glowing red cracks), Spitter (hunched, throat sac, green-cyan glow), Crystal Golem boss (huge jagged
blue crystals, cyan core, 96x96), Magic Stone (small faceted gold gem), Essence orb (neutral white
translucent, tinted per essence in code), Exit portal (swirling blue-white ring seen from above).

HP is shown only by body tint (healthy to dark red), so enemy sprites should be drawn in a
neutral/light base colour that tints well, not already dark red.
