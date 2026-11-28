"""Cuts the Level 2 monster sheets (art_source/monster_sheets/<monster>_8x4.jpg) into animation strips.

Run:  python tools/slice_level2_monsters.py [shadow_stalker|shadow_behemoth] [preview_dir]     (no name = both)
Writes godot/assets/sprites/<monster>_<anim>.png   one strip per animation, every frame the same size,
                                                    feet on the bottom row, facing right.

The sheets are painted (not pixel art) on flat grey, 4 rows. They do NOT sit on an even grid: figures
straddle the cell lines and the Behemoth has gaps, so frames are found by blob (same helpers as
slice_monster_sheets.py). `rows` below says how many figures each row has, top to bottom; a row whose count is
wrong stops the script. `anims` maps an animation name to (row, first frame, last frame).
Scale: the sheet figures are ~330 px wide, the game draws sprites at 0.5x under a 2x camera, so SCALE is chosen
per monster to land at the in-game size wanted (stalker ~75 px long, behemoth ~90 px tall, the boss). Needs Pillow + numpy.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from slice_knight_sheets import body_centre, runs  # noqa: E402
from slice_monster_sheets import figure_masks  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SRC = os.path.join(ROOT, "art_source", "monster_sheets")
OUT = os.path.join(ROOT, "godot", "assets", "sprites")

MONSTERS = {
    "shadow_stalker": {
        "scale": 0.45,
        "rows": [8, 8, 8, 8],
        "anims": {
            "walk": (0, 0, 7),
            "idle": (0, 0, 1),            # a slow two-frame shuffle of the prowl stance
            "attack": (1, 0, 7),          # pounce: crouch, leap, impact on frame 4
            "attack2": (2, 0, 7),         # claw swipe, trail on frames 4-5
            "hurt": (3, 0, 1),            # flinch
            "death": (3, 2, 7),           # collapse, dissolve into smoke
        },
    },
    "shadow_behemoth": {
        "scale": 0.55,
        "gap": 12,                        # the slam debris nearly touches the death row: a thin gap splits them
        "min_px": 40,                     # ...and a few stray pixels in that gap must not count as figure
        "rows": [8, 6, 7, 6],
        "anims": {
            "walk": (0, 0, 7),
            "idle": (0, 0, 0),
            "attack": (1, 0, 5),          # shadow claw swipe, trail on frame 3
            "slam": (2, 0, 6),            # rears up, smashes down: shockwave on frame 4
            "hurt": (3, 0, 1),            # ember flinch
            "death": (3, 2, 5),           # kneels, collapses, smoulders away
        },
    },
}


def mask_of(rgb, bg):
    """True on the monster. Shadows and the blurred grey rim are neutral and close to the background, so they count as background."""
    c = rgb.astype(int)
    spread = c.max(axis=2) - c.min(axis=2)
    lum = c.mean(axis=2)
    greyish = (spread < 10) & (np.abs(lum - bg) < 28)
    return (np.abs(c - bg).sum(axis=2) > 36) & ~greyish


def cut_sheet(name, cfg):
    rgb = np.array(Image.open(os.path.join(SRC, f"{name}_8x4.jpg")).convert("RGB"))
    bg = float(np.median(rgb))
    m = mask_of(rgb, bg)
    bands = [b for b in runs(m.sum(axis=1) > cfg.get("min_px", 3), cfg.get("gap", 25)) if b[1] - b[0] > 40]
    if len(bands) != len(cfg["rows"]):
        raise SystemExit(f"{name}: expected {len(cfg['rows'])} rows, found {len(bands)}: {bands}")
    rows = []
    for (y0, y1), count in zip(bands, cfg["rows"]):
        sub, sm = rgb[y0:y1], m[y0:y1]
        frames = []
        for fm in figure_masks(sm, count):
            im = Image.fromarray(np.dstack([sub, np.where(fm, 255, 0).astype(np.uint8)]), "RGBA")
            im = im.crop(im.getbbox())
            s = cfg["scale"]
            im = im.resize((max(1, round(im.width * s)), max(1, round(im.height * s))), Image.LANCZOS)
            rgb_part = im.convert("RGB").filter(ImageFilter.UnsharpMask(radius=1.0, percent=40, threshold=2))
            px = np.array(Image.merge("RGBA", (*rgb_part.split(), im.getchannel("A"))))
            px[..., 3] = np.where(px[..., 3] >= 110, 255, 0)
            im = Image.fromarray(px, "RGBA")
            frames.append(im.crop(im.getbbox()))
        rows.append(frames)
    return {a: rows[r][f0:f1 + 1] for a, (r, f0, f1) in cfg["anims"].items()}


def build(name, preview):
    cfg = MONSTERS[name]
    anims = cut_sheet(name, cfg)
    left = right = top = 0
    for frames in anims.values():
        for im in frames:
            c = body_centre(np.array(im)[..., 3])
            left, right, top = max(left, c), max(right, im.width - c), max(top, im.height)
    half = int(np.ceil(max(left, right))) + 2
    fw, fh = half * 2, top + 2
    for anim, frames in anims.items():
        strip = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
        for i, im in enumerate(frames):
            c = body_centre(np.array(im)[..., 3])
            strip.paste(im, (i * fw + int(round(half - c)), fh - 1 - im.height), im)
        strip.save(os.path.join(OUT, f"{name}_{anim}.png"))
        if preview:
            os.makedirs(preview, exist_ok=True)
            big = strip.resize((strip.width * 2, strip.height * 2), Image.NEAREST)
            bg = Image.new("RGBA", big.size, (40, 44, 60, 255))
            bg.alpha_composite(big)
            bg.save(os.path.join(preview, f"{name}_{anim}.png"))
    print(name, f"frame {fw}x{fh}", {k: len(v) for k, v in anims.items()})


def main():
    args = sys.argv[1:]
    names = [a for a in args if a in MONSTERS] or list(MONSTERS)
    rest = [a for a in args if a not in MONSTERS]
    for n in names:
        build(n, rest[0] if rest else None)


if __name__ == "__main__":
    main()
