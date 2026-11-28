"""Builds a race intro cutscene video (motion-comic style) from still images.

Run:  python tools/make_cutscene.py human            (or another key of CUTSCENES)
Reads  art_source/cutscenes/<race>/01.png ... (one image per shot, made with the jam-image key)
       godot/assets/audio/music/*.wav            (the game's own music, looped per part of the story)
Writes godot/assets/video/<race>_intro.ogv       960x540, 24 fps, Ogg Theora + Vorbis (what Godot plays)

Each shot gets a slow camera move (pan or zoom, "Ken Burns"), shots crossfade, the narration lines are
drawn as subtitles, and it fades in from and out to black. Black or white borders around a generated image
are cropped away first. Needs Pillow + numpy, and ffmpeg (pip install imageio-ffmpeg; run with plain
`python`, not `python -I`, so the user site-packages are found).
Add another race: put its images in art_source/cutscenes/<race>/ and add an entry to CUTSCENES.
"""
import os
import subprocess
import sys
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
W, H, FPS = 960, 540, 24
XFADE = 0.5                       # seconds of crossfade between shots
FADE = 0.7                        # fade from/to black at the start and end
FONT = "C:/Windows/Fonts/georgia.ttf"
MUSIC = os.path.join(ROOT, "godot", "assets", "audio", "music")

# shot: (image, seconds, move)   move: "down"/"up" = pan, "in"/"out" = zoom, "top" = zoom in on the top (faces)
# lines: (start, end, text)      music: (start, end, track)
CUTSCENES = {
    "human": {
        "shots": [("01", 4.0, "down"), ("02", 3.0, "in"), ("03", 3.5, "up"), ("04", 3.5, "in"), ("05", 3.5, "out"),
                  ("06", 3.0, "in"), ("07", 3.0, "down"), ("08", 3.0, "in"), ("09", 3.5, "out")],
        "lines": [(0.5, 4.3, "The lord wanted his due. Our farm had nothing left to give."),
                  (4.5, 6.9, "So I swore an oath."),
                  (7.2, 10.4, "Raphdonia. They say the labyrinth pays... if you come back."),
                  (14.2, 17.4, "Steel breaks. Will does not."),
                  (26.0, 29.4, "One more month. One more oath kept.")],
        "music": [(0.0, 10.5, "menu_music"), (10.5, 20.5, "boss_music"), (20.5, 30.0, "town_ambient")],
    },
    "barbarian": {
        "shots": [("01", 4.0, "in"), ("02", 3.0, "top"), ("03", 3.5, "in"), ("04", 3.5, "up"), ("05", 3.5, "out"),
                  ("06", 3.0, "in"), ("07", 3.0, "down"), ("08", 3.0, "in"), ("09", 3.5, "out")],
        "lines": [(0.5, 4.3, "Winter came early. The racks stayed empty."),
                  (4.5, 6.9, "The elders woke the old marks on my skin."),
                  (7.2, 10.4, "Raphdonia. Soft people, behind hard walls."),
                  (14.2, 17.4, "Hit it until it stops moving."),
                  (25.8, 29.4, "Pay the collector. Feed the clan. Go back down.")],
        "music": [(0.0, 10.5, "menu_music"), (10.5, 20.5, "boss_music"), (20.5, 30.0, "town_ambient")],
    },
    "elf": {
        "shots": [("01", 4.0, "out"), ("02", 3.0, "in"), ("03", 3.5, "in"), ("04", 3.5, "up"), ("05", 3.5, "in"),
                  ("06", 3.0, "in"), ("07", 3.0, "down"), ("08", 3.0, "in"), ("09", 3.5, "out")],
        "lines": [(0.5, 4.3, "The great tree is dying. Its lights go out, one by one."),
                  (4.5, 6.9, "The elders sent the quietest of us."),
                  (7.2, 10.4, "Humans built a city on the door to the dark."),
                  (14.2, 17.4, "I hear them before they see me."),
                  (25.8, 29.4, "The tax keeps the door open. The orb keeps my forest alive.")],
        "music": [(0.0, 10.5, "menu_music"), (10.5, 20.5, "boss_music"), (20.5, 30.0, "town_ambient")],
    },
}


def crop_borders(im):
    """Cut uniform black/white bars that some generated images come with."""
    a = np.asarray(im.convert("L"), dtype=float)
    def solid(v):
        return v.std() < 6 and (v.mean() < 25 or v.mean() > 230)
    t, b, l, r = 0, a.shape[0], 0, a.shape[1]
    while t < b - 10 and solid(a[t]):
        t += 1
    while b > t + 10 and solid(a[b - 1]):
        b -= 1
    while l < r - 10 and solid(a[t:b, l]):
        l += 1
    while r > l + 10 and solid(a[t:b, r - 1]):
        r -= 1
    return im.crop((l, t, r, b))


def shot_frames(path, seconds, move):
    im = crop_borders(Image.open(path).convert("RGB"))
    iw, ih = im.size
    n = int(round((seconds + XFADE) * FPS))
    base_w = min(iw, ih * 16 / 9)                 # biggest 16:9 window that fits
    base_h = base_w * 9 / 16
    out = []
    for i in range(n):
        k = i / max(1, n - 1)
        k = k * k * (3 - 2 * k)                    # ease in and out
        zoom = {"in": 1.0 + 0.10 * k, "top": 1.0 + 0.10 * k, "out": 1.10 - 0.10 * k}.get(move, 1.04)
        cw, ch = base_w / zoom, base_h / zoom
        cx = iw / 2
        if move == "down":
            cy = ch / 2 + (ih - ch) * (0.15 + 0.6 * k)
        elif move == "top":                        # zoom in but keep the upper part (faces) in frame
            cy = ch / 2 + (ih - ch) * 0.08
        elif move == "up":
            cy = ch / 2 + (ih - ch) * (0.75 - 0.6 * k)
        else:
            cy = ih / 2
        box = (cx - cw / 2, cy - ch / 2, cx + cw / 2, cy + ch / 2)
        out.append(im.resize((W, H), Image.LANCZOS, box=box))
    return out


def subtitle_layer(text, alpha, font):
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    tw = d.textlength(text, font=font)
    x, y = (W - tw) / 2, H - 70
    band = Image.new("RGBA", (W, H), (0, 0, 0, 0))     # a soft dark band behind the text
    ImageDraw.Draw(band).rectangle((0, y - 14, W, y + 46), fill=(0, 0, 0, int(120 * alpha)))
    band = band.filter(ImageFilter.GaussianBlur(8))
    d.text((x, y), text, font=font, fill=(245, 236, 214, int(255 * alpha)),
           stroke_width=2, stroke_fill=(0, 0, 0, int(255 * alpha)))
    band.alpha_composite(layer)
    return band


def render(race):
    cfg = CUTSCENES[race]
    src = os.path.join(ROOT, "art_source", "cutscenes", race)
    font = ImageFont.truetype(FONT, 26)
    clips = [shot_frames(os.path.join(src, f"{name}.png"), sec, move) for name, sec, move in cfg["shots"]]
    starts, t = [], 0.0
    for _, sec, _ in cfg["shots"]:
        starts.append(t)
        t += sec
    total = t
    frames = []
    for f in range(int(round(total * FPS))):
        now = f / FPS
        i = max(j for j in range(len(starts)) if starts[j] <= now + 1e-6)
        local = int(round((now - starts[i]) * FPS))
        img = clips[i][min(local, len(clips[i]) - 1)]
        if i > 0 and now - starts[i] < XFADE:       # the previous shot fades out over this one
            prev = clips[i - 1]
            pl = int(round((now - starts[i - 1]) * FPS))
            img = Image.blend(prev[min(pl, len(prev) - 1)], img, (now - starts[i]) / XFADE)
        img = img.convert("RGBA")
        for a, b, text in cfg["lines"]:
            if a <= now <= b:
                al = min(1.0, (now - a) / 0.3, (b - now) / 0.3)
                img.alpha_composite(subtitle_layer(text, al, font))
        black = min(1.0, now / FADE, (total - now) / FADE)
        img = Image.blend(Image.new("RGBA", (W, H), (0, 0, 0, 255)), img, max(0.0, black))
        frames.append(img.convert("RGB"))
    return frames, total


def music(race, total, path):
    """Loop each track over its part of the story, crossfade between parts, fade in/out."""
    rate = 22050
    out = np.zeros(int(total * rate), np.float32)
    xf = int(1.0 * rate)
    for a, b, track in CUTSCENES[race]["music"]:
        w = wave.open(os.path.join(MUSIC, track + ".wav"))
        data = np.frombuffer(w.readframes(w.getnframes()), np.int16).astype(np.float32) / 32768.0
        if w.getnchannels() == 2:
            data = data.reshape(-1, 2).mean(axis=1)
        s0, s1 = int(a * rate), min(len(out), int(b * rate) + xf)
        seg = np.resize(data, s1 - s0)
        env = np.ones(len(seg), np.float32)
        ramp = min(xf, len(seg) // 2)
        env[:ramp] = np.linspace(0, 1, ramp)
        env[-ramp:] = np.linspace(1, 0, ramp)
        out[s0:s1] += seg * env
    fade = int(FADE * rate)
    out[:fade] *= np.linspace(0, 1, fade)
    out[-fade:] *= np.linspace(1, 0, fade)
    out = np.clip(out * 0.9, -1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        w.writeframes((out * 32767).astype(np.int16).tobytes())


def main():
    race = sys.argv[1] if len(sys.argv) > 1 else "human"
    import imageio_ffmpeg
    ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    frames, total = render(race)
    wav = os.path.join(ROOT, "art_source", "cutscenes", race, "_music.wav")
    music(race, total, wav)
    out = os.path.join(ROOT, "godot", "assets", "video", f"{race}_intro.ogv")
    cmd = [ffmpeg, "-hide_banner", "-loglevel", "error", "-y",
           "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
           "-i", wav, "-c:v", "libtheora", "-q:v", "4", "-c:a", "libvorbis", "-q:a", "3", "-shortest", out]
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    for f in frames:
        p.stdin.write(f.tobytes())
    p.stdin.close()
    p.wait()
    os.remove(wav)
    print(f"{out}  {total:.1f}s  {os.path.getsize(out) / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
