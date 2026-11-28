"""Procedural SFX + ambient generator for StoneVeil (no external assets, no API cost).

Run:  python tools/make_sfx.py
Writes 22.05 kHz mono 16-bit WAVs to godot/assets/audio/{sfx,music}/.
Tweak a recipe below and re-run. Needs numpy only.
"""
import os
import wave
import numpy as np

SR = 22050
rng = np.random.default_rng(7)
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "audio")


# ---------- building blocks ----------
def tt(d):
    return np.arange(int(SR * d)) / SR


def noise(d):
    return rng.standard_normal(int(SR * d))


def lp(x, fc):
    """one-pole low-pass"""
    a = 1.0 - np.exp(-2.0 * np.pi * fc / SR)
    y = np.empty_like(x)
    s = 0.0
    for i in range(len(x)):
        s += a * (x[i] - s)
        y[i] = s
    return y


def hp(x, fc):
    return x - lp(x, fc)


def env(n, attack=0.005, decay=6.0):
    """fast linear attack, exponential decay (decay = rate per second)"""
    t = np.arange(n) / SR
    e = np.exp(-decay * t)
    a = max(1, int(attack * SR))
    e[:a] *= np.linspace(0, 1, a)
    return e


def sine_sweep(f0, f1, d, curve=1.0):
    t = tt(d)
    k = (t / d) ** curve
    f = f0 + (f1 - f0) * k
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def saw(f, d):
    t = tt(d)
    return 2.0 * ((t * f) % 1.0) - 1.0


def tone(f, d, decay=8.0, harmonics=(1.0,)):
    t = tt(d)
    y = sum(h * np.sin(2 * np.pi * f * (i + 1) * t) for i, h in enumerate(harmonics))
    return y * env(len(t), 0.003, decay)


def pad(x, d):
    out = np.zeros(int(SR * d))
    out[: min(len(x), len(out))] = x[: len(out)]
    return out


def mix(*parts, d=None):
    n = max(len(p) for p in parts) if d is None else int(SR * d)
    out = np.zeros(n)
    for p in parts:
        out[: len(p)] += p[:n]
    return out


def delay(x, secs, gain):
    n = int(SR * secs)
    return np.concatenate([np.zeros(n), x * gain])


def fade_out(x, ms=8):
    n = int(SR * ms / 1000)
    x = x.copy()
    x[-n:] *= np.linspace(1, 0, n)
    return x


def save(path, x, peak=0.85, fade=True):
    x = np.nan_to_num(x)
    x = x - np.mean(x)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    if fade:  # one-shots fade to silence; loops must not, or the seam clicks
        x = fade_out(x, 6)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


# ---------- sound recipes ----------
def step(seed_f):
    n = noise(0.10)
    body = lp(n, seed_f) * env(len(n), 0.002, 38)
    thump = tone(70 + seed_f / 20, 0.10, 40)
    return body * 1.0 + thump * 0.6


def cleave():
    d = 0.22
    n = noise(d)
    t = np.arange(len(n)) / SR
    # sweeping band: lowpass cutoff glides up then down
    out = np.zeros_like(n)
    for lo, hi, w in ((500, 1600, 1.0), (1500, 4200, 0.5)):
        band = lp(n, hi) - lp(n, lo)
        out += band * w
    shape = np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.5
    thump = pad(tone(95, 0.12, 30), d) * np.linspace(0, 1, len(n)) ** 3
    return out * shape + thump * 0.8


def hit():
    n = noise(0.10)
    crack = lp(n, 3200) * env(len(n), 0.001, 45)
    thump = sine_sweep(170, 55, 0.14, 0.6) * env(int(SR * 0.14), 0.002, 22)
    clink = tone(1850, 0.12, 40, (1.0, 0.3))
    return mix(crack * 0.9, thump * 1.2, clink * 0.35)


def roar():
    d = 1.0
    t = tt(d)
    vib = 1.0 + 0.05 * np.sin(2 * np.pi * 7 * t)
    f = (95 - 25 * (t / d)) * vib
    ph = 2 * np.pi * np.cumsum(f) / SR
    growl = sum(np.sin(ph * k) / k for k in range(1, 12))
    growl *= 0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 32 * t))  # rough AM
    breath = lp(noise(d), 700) * 0.6
    boom = sine_sweep(70, 38, 0.5, 0.7) * env(int(SR * 0.5), 0.005, 5)
    shape = np.minimum(1, t / 0.08) * np.exp(-2.2 * np.maximum(0, t - 0.25))
    return lp(growl + breath, 1800) * shape + pad(boom, d) * 0.9


def hurt():
    d = 0.2
    t = tt(d)
    f = 150 - 70 * (t / d)
    g = lp(saw(1, d) * 0 + np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.5 * np.sin(4 * np.pi * np.cumsum(f) / SR), 900)
    g *= env(len(t), 0.004, 12)
    thud = lp(noise(0.1), 500) * env(int(SR * 0.1), 0.001, 35)
    return mix(g, thud * 0.7)


def armor_hit():
    d = 0.35
    partials = (420, 1130, 1780, 2610)
    m = sum(tone(f, d, 9 + i * 3) * (1.0 / (i + 1) ** 0.7) for i, f in enumerate(partials))
    thump = sine_sweep(110, 50, 0.16, 0.6) * env(int(SR * 0.16), 0.002, 20)
    return mix(m * 0.8, thump * 1.3)


def death():
    d = 0.9
    s = sine_sweep(240, 45, d, 0.7)
    s = lp(s + 0.4 * np.sign(s), 700) * env(int(SR * d), 0.01, 3.2)
    land = pad(tone(60, 0.3, 14), d)
    land = np.roll(land, int(SR * 0.55))
    nz = np.roll(pad(lp(noise(0.12), 600) * env(int(SR * 0.12), 0.001, 30), d), int(SR * 0.55))
    return mix(s, land * 1.1, nz * 0.7)


def aggro_swarmer():
    d = 0.28
    t = tt(d)
    f = 1500 + 1100 * (t / d) ** 0.8
    car = np.sin(2 * np.pi * np.cumsum(f) / SR + 3 * np.sin(2 * np.pi * 90 * t))
    return car * np.sin(np.pi * np.clip(t / d, 0, 1)) ** 0.6


def aggro_brute():
    d = 0.4
    sn = lp(noise(d), 800) * np.sin(np.pi * np.clip(tt(d) / d, 0, 1)) ** 1.5
    low = sine_sweep(110, 70, d) * env(int(SR * d), 0.02, 5)
    return mix(sn * 0.8, low * 1.0)


def telegraph():
    d = 0.6  # matches the 0.6 s enemy telegraph rule
    t = tt(d)
    f = 220 + 560 * (t / d) ** 2
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.3 * np.sin(4 * np.pi * np.cumsum(f) / SR)
    trem = 0.75 + 0.25 * np.sin(2 * np.pi * (6 + 14 * t / d) * t)
    hiss = hp(noise(d), 2500) * (t / d) * 0.25
    return (s * trem + hiss) * np.minimum(1, t / 0.03) * np.minimum(1, (d - t) / 0.02)


def lunge():
    d = 0.16
    n = noise(d)
    out = (lp(n, 4500) - lp(n, 900)) * np.sin(np.pi * np.clip(tt(d) / d, 0, 1)) ** 0.8
    return out


def spit():
    pluck = sine_sweep(520, 230, 0.16, 0.5) * env(int(SR * 0.16), 0.001, 22)
    click = hp(noise(0.02), 2000) * env(int(SR * 0.02), 0.0005, 150)
    pfft = pad(lp(hp(noise(0.12), 900), 4000) * env(int(SR * 0.12), 0.004, 20), 0.2)
    return mix(pluck, click * 0.8, pfft * 0.5, d=0.2)


def spit_hit():
    sp = lp(noise(0.22), 1800) * env(int(SR * 0.22), 0.002, 16)
    wob = sine_sweep(120, 70, 0.18) * env(int(SR * 0.18), 0.002, 14)
    return mix(sp, wob * 0.9)


def enemy_death():
    pop = lp(noise(0.12), 2200) * env(int(SR * 0.12), 0.001, 35)
    thump = sine_sweep(150, 60, 0.12) * env(int(SR * 0.12), 0.002, 25)
    parts = [pad(tone(rng.uniform(2200, 5200), 0.3, rng.uniform(14, 30)) * rng.uniform(0.15, 0.4), 0.4) for _ in range(9)]
    parts = [np.roll(p, int(rng.uniform(0, 0.05) * SR)) for p in parts]
    return mix(pop * 0.9, thump, *parts, d=0.4)


def stone_pickup():
    a = tone(1318, 0.12, 14, (1, 0.35, 0.15))
    b = delay(tone(1760, 0.22, 11, (1, 0.35, 0.15)), 0.07, 1.0)
    return mix(a, b)


def essence_pickup():
    return mix(*[delay(tone(f, 0.5, 5, (1, 0.25)), i * 0.06, 0.8) for i, f in enumerate((880, 1175, 1568))])


def absorb():
    d = 0.7
    t = tt(d)
    f = 420 + 1200 * (t / d) ** 1.4
    base = np.sin(2 * np.pi * np.cumsum(f) / SR) * (1 + 0.15 * np.sin(2 * np.pi * 9 * t))
    up = np.sin(2 * np.pi * np.cumsum(f * 2) / SR) * 0.3
    return (base + up) * np.sin(np.pi * np.clip(t / d, 0, 1)) ** 0.7 * np.exp(-1.2 * t)


def shatter():
    d = 0.55
    glass = hp(noise(d), 3200) * env(int(SR * d), 0.001, 9)
    ting = [delay(pad(tone(rng.uniform(2600, 6200), 0.25, rng.uniform(10, 22)) * 0.3, 0.3), rng.uniform(0, 0.12), 1) for _ in range(8)]
    coin = delay(stone_pickup(), 0.18, 0.7)
    return mix(glass * 0.6, *ting, coin, d=d + 0.1)


def skill_ready():
    return tone(1500, 0.06, 40, (1, 0.2))


def torch_upgrade():
    d = 0.6
    t = tt(d)
    n = noise(d)
    cut = 400 + 2600 * (t / d)
    # time-varying lowpass approximated in blocks
    out = np.zeros_like(n)
    blk = 1024
    for i in range(0, len(n), blk):
        out[i : i + blk] = lp(n[i : i + blk], cut[i])
    crackle = hp(noise(d), 4000) * (rng.random(len(t)) > 0.995) * 6
    return out * np.sin(np.pi * np.clip(t / d, 0, 1)) ** 0.9 + crackle * 0.3


def heal():
    notes = (523, 659, 784, 1047)
    return mix(*[delay(tone(f, 0.45, 5, (1, 0.3)), i * 0.07, 0.8) for i, f in enumerate(notes)])


def collapse_tick():
    rumble = lp(noise(0.5), 130) * env(int(SR * 0.5), 0.01, 4)
    alarm = pad(np.sign(np.sin(2 * np.pi * 220 * tt(0.14))) * 0.5 * env(int(SR * 0.14), 0.002, 14), 0.5)
    return mix(rumble * 1.2, alarm * 0.6)


def boss_intro():
    d = 2.2
    t = tt(d)
    drone = (saw(55, d) + saw(82.4, d) * 0.7 + saw(110.5, d) * 0.4)
    drone = lp(drone, 420) * (t / d) ** 1.5
    crack = np.roll(pad(hp(noise(0.25), 400) * env(int(SR * 0.25), 0.001, 16), d), int(SR * 1.75))
    swell = sine_sweep(40, 70, d, 1.5) * (t / d) ** 2
    return drone * 0.9 + swell * 0.7 + crack * 0.9


def boss_slam():
    d = 1.0
    boom = sine_sweep(130, 32, d, 0.45) * env(int(SR * d), 0.002, 3.2)
    nz = lp(noise(d), 350) * env(int(SR * d), 0.001, 7)
    crack = hp(noise(0.08), 1500) * env(int(SR * 0.08), 0.0005, 40)
    return mix(boom * 1.3, nz * 0.9, pad(crack, d) * 0.6)


def click():
    return mix(lp(noise(0.04), 2500) * env(int(SR * 0.04), 0.0005, 90), tone(680, 0.04, 70) * 0.4)


def low_hp():
    def beat(): return tone(58, 0.16, 20) + pad(tone(48, 0.14, 22), 0.16) * 0
    one = pad(beat(), 0.7)
    two = np.roll(pad(beat() * 0.8, 0.7), int(SR * 0.2))
    return one + two


def ambient(d=10.0):
    """Seamless cave loop: periodic drones/hum (whole cycles) + crossfaded wind noise + drips."""
    n = int(SR * d)
    t = np.arange(n) / SR
    cyc = lambda f: np.round(f * d) / d  # force whole cycles per loop so ends match
    drone = sum(a * np.sin(2 * np.pi * cyc(f) * t + p) for f, a, p in ((55, 1.0, 0), (82.5, 0.6, 1), (110, 0.4, 2), (164, 0.18, 3)))
    drone *= 0.8 + 0.2 * np.sin(2 * np.pi * cyc(0.2) * t)
    hum = (np.sin(2 * np.pi * cyc(880) * t) * 0.05 + np.sin(2 * np.pi * cyc(1320) * t) * 0.03) * (0.6 + 0.4 * np.sin(2 * np.pi * cyc(0.3) * t))
    # wind noise with crossfaded seam
    fade = int(SR * 1.5)
    w = lp(noise(d + 1.5), 260)
    seam = w[:n].copy()
    ramp = np.linspace(0, 1, fade)
    seam[:fade] = seam[:fade] * ramp + w[n : n + fade] * (1 - ramp)
    wind = seam * (0.6 + 0.4 * np.sin(2 * np.pi * cyc(0.1) * t + 1))
    wind = wind / (np.max(np.abs(wind)) or 1)
    out = drone * 0.5 + hum + wind * 0.55
    # drips (wrapped so none is cut at the seam)
    for _ in range(6):
        at = int(rng.uniform(0, d) * SR)
        f0 = rng.uniform(1100, 1900)
        drip = sine_sweep(f0, f0 * 1.5, 0.12) * env(int(SR * 0.12), 0.001, 30)
        drip = np.concatenate([drip, delay(drip, 0.18, 0.35)]) * 0.12
        idx = (at + np.arange(len(drip))) % n
        out[idx] += drip
    return out


def build():
    sfx = os.path.join(ROOT, "sfx")
    recipes = {
        "step_1": lambda: step(520),
        "step_2": lambda: step(430),
        "step_3": lambda: step(610),
        "cleave": cleave, "hit": hit, "roar": roar, "hurt": hurt, "armor_hit": armor_hit,
        "death": death, "aggro_swarmer": aggro_swarmer, "aggro_brute": aggro_brute,
        "telegraph": telegraph, "lunge": lunge, "spit": spit, "spit_hit": spit_hit,
        "enemy_death": enemy_death, "stone_pickup": stone_pickup, "essence_pickup": essence_pickup,
        "absorb": absorb, "shatter": shatter, "skill_ready": skill_ready,
        "torch_upgrade": torch_upgrade, "heal": heal, "collapse_tick": collapse_tick,
        "boss_intro": boss_intro, "boss_slam": boss_slam, "click": click, "low_hp": low_hp,
    }
    total = 0
    for name, fn in recipes.items():
        p = os.path.join(sfx, name + ".wav")
        save(p, fn())
        total += os.path.getsize(p)
    p = os.path.join(ROOT, "music", "ambient_cave.wav")
    save(p, ambient(), peak=0.6, fade=False)
    total += os.path.getsize(p)
    print("wrote %d sounds, %.2f MB total" % (len(recipes) + 1, total / 1e6))


if __name__ == "__main__":
    build()
