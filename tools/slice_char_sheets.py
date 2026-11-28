"""Cuts the barbarian, elf and goblin sprite sheets (art_source/<char>_sheet.png) into the game's animation strips.

Run:  python tools/slice_char_sheets.py [barbarian|elf|goblin] [preview_dir]     (no name = both)
High-detail mode: frames are cut at 2x their world size and the game draws them at 0.5x, so under the
2x camera one sprite pixel = one screen pixel (twice the detail of the floor tiles, still razor sharp).
Writes godot/assets/sprites/<char>_<anim>.png   one strip per animation, every frame the same size,
                                                 feet on the bottom row, facing right.

Each sheet has two columns of rows, so every animation gets a box (x0, y0, x1, y1) on the sheet. Inside
it each figure is cut out as a blob (a weapon can reach over the next frame's columns), small blobs like
swing trails join the figure next to them, tiny specks are dropped. The flat blue-grey background is
removed, the art is scaled down (box filter, then hard alpha), and frames are lined up on the feet and
the body centre, same as tools/slice_knight_sheets.py. Needs Pillow + numpy.
(The human comes from tools/slice_knight_sheets.py.)
"""
import os
from collections import deque
import sys

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from slice_knight_sheets import body_centre, crisp, split_frames  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "godot", "assets", "sprites")
MIN_BLOB = 60            # blobs smaller than this (pixels on a 1376x768 sheet; scaled for bigger sheets) are dropped
REF_SIZE = (1376, 768)   # default sheet size the boxes are measured on (a character can set its own "ref")

# anims:  name -> (frame count, box on the sheet)
# combos: animations built from frames of other rows: name -> [(row, frame index), ...]
# skip:   rows only used as a source for combos, not saved on their own
CHARS = {
    "barbarian": {
        "bg": (80, 98, 103),
        "scale": 1.24,   # ~90 px tall on the sheet -> ~112 px: high detail, drawn at 0.5x = ~56 px in the world
        "colors": 48,
        "anims": {
            "idle": (4, (195, 20, 520, 128)),
            "walk": (7, (195, 128, 765, 229)),
            "run": (10, (195, 231, 1240, 329)),
            "overhead": (5, (195, 333, 675, 461)),      # row "RUN + ATTACK" (axe stays up the whole row)
            "protect": (1, (870, 355, 962, 459)),
            "hurt": (2, (1095, 355, 1285, 459)),
            "attack_sweep": (4, (195, 462, 665, 559)),  # row "ATTACK 1": sideways sweep
            "jump": (4, (860, 455, 1180, 559)),
            "attack2": (5, (195, 559, 665, 659)),
            "death": (5, (815, 559, 1355, 660)),
            "defend": (5, (195, 659, 675, 755)),
        },
        # heavy smash: wind-up + swing from the overhead row, then the axe really comes down ("ATTACK 2")
        "combos": {
            "attack": [("overhead", 0), ("overhead", 1), ("overhead", 2), ("attack2", 2), ("attack2", 3), ("attack2", 4)],
        },
        "skip": {"overhead"},
    },
    "goblin": {
        "bg": (80, 93, 99),
        "ref": (2752, 1536),
        "scale": 0.36,   # ~195 px tall on the sheet -> ~70 px: drawn at 0.5x = ~35 px, smaller than the knight
        "colors": 40,
        "anims": {
            "idle": (4, (470, 40, 1560, 265)),
            "walk": (4, (470, 270, 1560, 505)),
            "telegraph": (3, (470, 512, 1460, 745)),   # wind-up before the stab (CP5 0.6 s warning)
            "attack": (4, (470, 750, 1900, 998)),
            "hurt": (2, (470, 1010, 1100, 1245)),
            "row_death": (5, (470, 1246, 2620, 1525)),
        },
        # the 4th death pose (kneeling, knife up) reads like getting back up, so it's left out
        "combos": {"death": [("row_death", 0), ("row_death", 1), ("row_death", 2), ("row_death", 4)]},
        "skip": {"row_death"},
    },
    "elf": {
        "bg": (80, 92, 96),
        "ref": (2752, 1536),   # boxes below are measured on this sheet size
        "scale": 0.52,   # ~177 px tall on the sheet -> ~92 px: high detail, drawn at 0.5x = ~46 px in the world
        "colors": 64,    # 48 lost the blue glow of the charged shot
        "anims": {
            "idle": (4, (370, 60, 1060, 255)),
            "walk": (10, (370, 260, 2030, 455)),
            "run": (10, (370, 465, 2450, 662)),
            "attack": (5, (370, 690, 1380, 920)),          # ready, draw, aim, aim, release
            "attack_charged": (4, (370, 925, 1220, 1118)),  # glowing charged shot
            "hurt": (2, (370, 1120, 740, 1318)),
            "knockdown": (5, (1630, 1118, 2700, 1320)),     # unlabelled row right of HURT: knocked flat
            "death": (4, (370, 1325, 1185, 1510)),
        },
        "combos": {},
        "skip": set(),
    },
}

def mask_of(rgb, bg):
    return np.abs(rgb.astype(int) - np.array(bg)).sum(axis=2) > 36


def label(m):
    """8-connected blobs -> (label image, count). Small and simple; no scipy needed."""
    h, w = m.shape
    lab = np.zeros((h, w), np.int32)
    k = 0
    for y, x in zip(*np.nonzero(m)):
        if lab[y, x]:
            continue
        k += 1
        lab[y, x] = k
        q = deque([(y, x)])
        while q:
            cy, cx = q.popleft()
            for ny in (cy - 1, cy, cy + 1):
                for nx in (cx - 1, cx, cx + 1):
                    if 0 <= ny < h and 0 <= nx < w and m[ny, nx] and not lab[ny, nx]:
                        lab[ny, nx] = k
                        q.append((ny, nx))
    return lab, k


def frame_masks(m, count, min_blob=MIN_BLOB):
    """One mask per frame. Each big blob is a figure; small blobs (swing trails, sparks, a dropped axe)
    join the figure they overlap in x, or the nearest one. An axe can reach over the next figure's
    columns, which is why this is done by blobs and not by empty columns."""
    lab, k = label(m)
    blobs = []
    for i in range(1, k + 1):
        xs = np.nonzero((lab == i).any(axis=0))[0]
        blobs.append((int((lab == i).sum()), xs.min(), xs.max(), i))
    biggest = max(b[0] for b in blobs)
    figs = sorted([b for b in blobs if b[0] >= 0.35 * biggest], key=lambda b: b[1])
    if len(figs) != count:                       # fall back to splitting at empty columns
        return [np.pad(m[:, a:b], ((0, 0), (a, m.shape[1] - b))) for a, b in split_frames(m.any(axis=0), count)]
    masks = [lab == f[3] for f in figs]
    for size, a, b, i in blobs:
        if any(i == f[3] for f in figs) or size < min_blob:
            continue                             # tiny specks: stray sparks from the row below, noise
        gap = [max(0, f[1] - b, a - f[2]) for f in figs]          # 0 when the x ranges overlap
        centre = (a + b) / 2
        best = min(range(count), key=lambda j: (gap[j], abs(centre - (figs[j][1] + figs[j][2]) / 2)))
        masks[best] |= lab == i
    return masks


def cut(rgb, count, box, bg, scale, min_blob=MIN_BLOB, slim=1.0):
    x0, y0, x1, y1 = box
    sub = rgb[y0:y1, x0:x1]
    m = mask_of(sub, bg)
    frames = []
    for fm in frame_masks(m, count, min_blob):
        piece = np.dstack([sub, np.where(fm, 255, 0).astype(np.uint8)])
        im = Image.fromarray(piece, "RGBA")
        im = im.crop(im.getbbox())
        # the sheets are soft (AI art, lossy webp, no clean pixel grid): shrink with a sharp filter and
        # sharpen a little; the colours get snapped to one palette afterwards (see crisp())
        im = im.resize((max(1, round(im.width * scale * slim)), max(1, round(im.height * scale))), Image.LANCZOS)
        rgb_part = im.convert("RGB").filter(ImageFilter.UnsharpMask(radius=1.0, percent=70, threshold=2))
        im = Image.merge("RGBA", (*rgb_part.split(), im.getchannel("A")))
        px = np.array(im)
        px[..., 3] = np.where(px[..., 3] >= 128, 255, 0)
        im = Image.fromarray(px, "RGBA")
        frames.append(im.crop(im.getbbox()))
    return frames


def build(char, preview):
    cfg = CHARS[char]
    sheet = Image.open(os.path.join(ROOT, "art_source", f"{char}_sheet.png")).convert("RGB")
    # boxes are measured on the sheet size in "ref"; a bigger export of the same layout works too
    ref = cfg.get("ref", REF_SIZE)
    k = sheet.width / ref[0]
    if abs(sheet.height / ref[1] - k) > 0.02:
        raise SystemExit(f"{char}_sheet.png is {sheet.size}, not the {ref[0]}x{ref[1]} layout (or a scaled copy of it)")
    rgb = np.array(sheet)
    rows = {name: cut(rgb, n, tuple(round(v * k) for v in box), cfg["bg"], cfg["scale"] / k,
                      MIN_BLOB * (sheet.width / REF_SIZE[0]) ** 2, cfg.get("slim", 1.0))
            for name, (n, box) in cfg["anims"].items()}
    print(f"{char}: sheet {sheet.width}x{sheet.height}")
    anims = {k: v for k, v in rows.items() if k not in cfg["skip"]}
    for name, parts in cfg["combos"].items():
        anims[name] = [rows[r][i] for r, i in parts]
    anims = crisp(anims, cfg["colors"])

    left = right = top = 0
    for frames in anims.values():
        for im in frames:
            c = body_centre(np.array(im)[..., 3])
            left, right, top = max(left, c), max(right, im.width - c), max(top, im.height)
    half = int(np.ceil(max(left, right))) + 2
    fw, fh = half * 2, top + 2
    print(f"{char}: frame size {fw}x{fh}")

    for name, frames in anims.items():
        strip = Image.new("RGBA", (fw * len(frames), fh), (0, 0, 0, 0))
        for i, im in enumerate(frames):
            c = body_centre(np.array(im)[..., 3])
            strip.paste(im, (i * fw + int(round(half - c)), fh - 1 - im.height), im)
        strip.save(os.path.join(OUT, f"{char}_{name}.png"))
        if preview:
            os.makedirs(preview, exist_ok=True)
            big = strip.resize((strip.width * 3, strip.height * 3), Image.NEAREST)
            bg = Image.new("RGBA", big.size, (40, 44, 60, 255))
            bg.alpha_composite(big)
            bg.save(os.path.join(preview, f"{char}_{name}.png"))
            gif = [bg.crop((i * fw * 3, 0, (i + 1) * fw * 3, fh * 3)).convert("RGB") for i in range(len(frames))]
            gif[0].save(os.path.join(preview, f"{char}_{name}.gif"), save_all=True,
                        append_images=gif[1:], duration=120, loop=0)
    print(char, {k: len(v) for k, v in anims.items()})


def main():
    args = sys.argv[1:]
    chars = [a for a in args if a in CHARS] or list(CHARS)
    rest = [a for a in args if a not in CHARS]
    for c in chars:
        build(c, rest[0] if rest else None)


if __name__ == "__main__":
    main()
