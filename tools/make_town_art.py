"""Cuts a generated town building (magenta background) into a game sprite.

Run:  python tools/make_town_art.py <name> [width_tiles]
Reads  art_source/town/<name>_raw.png   (or <name>_raw2.png if the second take exists and is the one to use: pass --take 2)
Writes godot/assets/town/<name>.png     transparent, cropped to the building, scaled so its width = width_tiles * 32 px
                                        (the door sits at the bottom centre, which is where TownData puts the door tile).
Nothing else is shipped: the 1 MB originals stay in art_source/ (outside godot/) so the web build stays small.
Needs Pillow + numpy.
"""
import sys
from collections import deque

import numpy as np
from PIL import Image

TILE = 32


def cutout(img):
    a = np.array(img.convert("RGB")).astype(int)
    h, w, _ = a.shape
    bg = np.median(np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]]), axis=0)
    close = np.abs(a - bg).sum(axis=2) < 110
    seen = np.zeros((h, w), bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if close[y, x] and not seen[y, x]:
                seen[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if close[y, x] and not seen[y, x]:
                seen[y, x] = True
                q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and close[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True
                q.append((ny, nx))
    # enclosed magenta (between a door and its frame): strongly magenta only
    tight = (np.abs(a - bg).sum(axis=2) < 70) & (a[..., 2] > 90) & (a[..., 1] < 60)
    seen |= tight
    return Image.fromarray(np.dstack([a.astype(np.uint8), np.where(seen, 0, 255).astype(np.uint8)]), "RGBA")


def main():
    args = [x for x in sys.argv[1:] if not x.startswith("--")]
    take = "2" if "--take" in sys.argv and sys.argv[sys.argv.index("--take") + 1] == "2" else ""
    name = args[0]
    tiles = float(args[1]) if len(args) > 1 else 4.0
    src = "art_source/town/%s_raw%s.png" % (name, take)
    im = cutout(Image.open(src))
    im = im.crop(im.getbbox())
    scale = tiles * TILE / im.width
    out = im.resize((round(im.width * scale), round(im.height * scale)), Image.NEAREST)
    arr = np.array(out)
    arr[..., 3] = np.where(arr[..., 3] > 127, 255, 0)           # hard edges, no magenta fringe
    fringe = (arr[..., 0] > 150) & (arr[..., 2] > 100) & (arr[..., 1] < 90) & (arr[..., 3] > 0)
    arr[fringe, 3] = 0
    out = Image.fromarray(arr)
    out.save("godot/assets/town/%s.png" % name)
    print("%s: %dx%d px (%.1f x %.1f tiles)" % (name, out.width, out.height, out.width / TILE, out.height / TILE))


if __name__ == "__main__":
    main()
