"""Second sound pack for StoneVeil: monster voices, hub/town sounds, loot, racial skills, stage music.
Run AFTER make_sfx.py (it reuses its building blocks):   python tools/make_sfx.py && python tools/make_sfx2.py
Writes 22.05 kHz mono WAVs to godot/assets/audio/{sfx,music}/ . No downloads, no API, no cost.

Voices are built from a pitched "vocal" source (a sawtooth through formant filters, so it sounds like a throat
and not a beep) plus noise for breath and rasp. Every monster has its own formants and pitch, so a goblin,
an orc and a werewolf are different creatures, not one sound at three pitches.
"""
import os
import numpy as np

import make_sfx as m
from make_sfx import SR, ROOT, tt, noise, lp, hp, env, sine_sweep, saw, tone, pad, mix, delay, save, rng


# ---------- voice building blocks ----------
def bandpass(x, lo, hi):
    return lp(x, hi) - lp(x, lo)


def vocal(f0, d, vib=0.0, vib_rate=6.0, rasp=0.25, f_end=None, shape=1.0):
    """A pitched throat sound: sawtooth carrier + noise rasp. f_end glides the pitch."""
    t = tt(d)
    f = f0 + ((f_end if f_end is not None else f0) - f0) * (t / d) ** shape
    f = f * (1.0 + vib * np.sin(2 * np.pi * vib_rate * t))
    ph = np.cumsum(f) / SR
    car = 2.0 * (ph % 1.0) - 1.0
    car += rasp * noise(d) * 0.8
    return car


def formants(x, f1, f2, q_mix=(1.0, 0.7)):
    """Two resonant bands give the 'vowel' (low f1/f2 = deep 'oo/oh', high = thin 'ee/eh')."""
    return bandpass(x, f1 * 0.7, f1 * 1.4) * q_mix[0] + bandpass(x, f2 * 0.75, f2 * 1.35) * q_mix[1]


def shape_env(n, attack=0.02, hold=0.0, decay=5.0):
    t = np.arange(n) / SR
    e = np.exp(-decay * np.maximum(0.0, t - hold))
    a = max(1, int(attack * SR))
    e[:a] *= np.linspace(0, 1, a)
    return e


# ---------- GOBLIN: small, high, cackling, cowardly ----------
def goblin_aggro():
    d = 0.5
    out = np.zeros(int(SR * d))
    for i, at in enumerate((0.0, 0.14, 0.27)):                 # three quick cackles "hee-hee-heh"
        v = vocal(520 + 90 * i, 0.15, vib=0.04, vib_rate=20, rasp=0.35, f_end=380 + 60 * i, shape=0.7)
        v = formants(v, 700, 2400) * shape_env(len(v), 0.008, 0.02, 14)
        s = int(at * SR)
        out[s:s + len(v)] += v
    return out


def goblin_hurt():
    d = 0.28
    v = vocal(640, d, vib=0.03, vib_rate=14, rasp=0.4, f_end=300, shape=0.6)
    return formants(v, 800, 2300) * shape_env(len(v), 0.004, 0.04, 9)


def goblin_death():
    d = 0.9
    v = vocal(560, d, vib=0.05, vib_rate=9, rasp=0.5, f_end=120, shape=0.55)
    v = formants(v, 700, 1900) * shape_env(len(v), 0.01, 0.15, 3.2)
    thud = np.roll(pad(lp(noise(0.12), 500) * env(int(SR * 0.12), 0.001, 30), d), int(SR * 0.62))
    return v + thud * 0.7


def goblin_attack():
    d = 0.22
    v = vocal(470, d, rasp=0.5, f_end=360)
    stab = hp(noise(0.06), 2500) * env(int(SR * 0.06), 0.0005, 60)
    return mix(formants(v, 750, 2000) * shape_env(len(v), 0.006, 0.05, 11), pad(stab, d) * 0.6)


# ---------- ORC: huge, slow, guttural ----------
def orc_aggro():
    d = 0.8
    v = vocal(88, d, vib=0.03, vib_rate=5, rasp=0.55, f_end=70, shape=0.8)
    v = formants(v, 380, 900) * shape_env(len(v), 0.05, 0.15, 3.0)
    sub = sine_sweep(60, 45, d) * env(int(SR * d), 0.04, 3.0)
    return v * 1.1 + sub * 0.5


def orc_hurt():
    d = 0.4
    v = vocal(110, d, rasp=0.6, f_end=65, shape=0.6)
    return formants(v, 420, 950) * shape_env(len(v), 0.01, 0.05, 6.5)


def orc_death():
    d = 1.5
    v = vocal(100, d, vib=0.04, vib_rate=4, rasp=0.6, f_end=38, shape=0.45)
    v = formants(v, 350, 800) * shape_env(len(v), 0.04, 0.3, 2.2)
    land = np.roll(pad(mix(sine_sweep(90, 35, 0.4) * env(int(SR * 0.4), 0.002, 9), lp(noise(0.3), 300) * env(int(SR * 0.3), 0.001, 14)), d), int(SR * 0.95))
    return v + land * 1.2


def orc_attack():
    d = 0.5
    v = vocal(95, d, rasp=0.6, f_end=140, shape=1.4)
    roar = formants(v, 480, 1000) * shape_env(len(v), 0.03, 0.18, 6)
    smash = np.roll(pad(mix(lp(noise(0.2), 400) * env(int(SR * 0.2), 0.001, 14), sine_sweep(120, 40, 0.2) * env(int(SR * 0.2), 0.001, 12)), d), int(SR * 0.28))
    return roar + smash * 0.9


# ---------- WEREWOLF: a howl and a snarl ----------
def werewolf_aggro():
    d = 1.4
    t = tt(d)
    f = 240 + 330 * np.sin(np.pi * np.clip(t / d, 0, 1)) ** 0.8          # rises then falls: a howl
    f = f * (1 + 0.03 * np.sin(2 * np.pi * 5.5 * t))
    ph = np.cumsum(f) / SR
    car = np.sin(2 * np.pi * ph) + 0.5 * np.sin(4 * np.pi * ph) + 0.25 * np.sin(6 * np.pi * ph)
    breath = lp(noise(d), 1800) * 0.15
    return (car + breath) * shape_env(len(t), 0.18, 0.5, 1.8)


def werewolf_attack():
    d = 0.45
    v = vocal(150, d, vib=0.06, vib_rate=28, rasp=0.7, f_end=110)        # fast vibrato = growl
    growl = formants(v, 500, 1400) * shape_env(len(v), 0.02, 0.1, 5)
    claw = hp(noise(0.25), 1800) * env(int(SR * 0.25), 0.001, 16)
    return mix(growl, pad(claw, d) * 0.7)


def werewolf_hurt():
    d = 0.5
    t = tt(d)
    f = 520 - 300 * (t / d)                                               # a yelp that drops
    ph = np.cumsum(f) / SR
    y = np.sin(2 * np.pi * ph) + 0.4 * np.sin(4 * np.pi * ph)
    return y * shape_env(len(t), 0.01, 0.06, 6.5)


def werewolf_death():
    d = 1.6
    t = tt(d)
    f = 380 - 250 * (t / d) ** 0.6
    f = f * (1 + 0.04 * np.sin(2 * np.pi * 4 * t))
    ph = np.cumsum(f) / SR
    y = np.sin(2 * np.pi * ph) + 0.4 * np.sin(4 * np.pi * ph) + lp(noise(d), 900) * 0.2
    thud = np.roll(pad(mix(lp(noise(0.2), 400) * env(int(SR * 0.2), 0.001, 12), tone(60, 0.25, 14)), d), int(SR * 1.2))
    return y * shape_env(len(t), 0.05, 0.4, 1.9) + thud * 0.7


# ---------- hub / town sounds (docs/design/hub.md) ----------
def upgrade():
    """Permanent upgrade bought: a rising three-note chime over a soft whoosh."""
    notes = [delay(tone(f, 0.55, 4.5, (1, 0.35, 0.15)), i * 0.09, 0.9) for i, f in enumerate((523, 659, 784, 1047))]
    whoosh = lp(noise(0.5), 2500) * np.sin(np.pi * np.clip(tt(0.5) / 0.5, 0, 1)) * 0.25
    return mix(*notes, whoosh, d=0.85)


def tax_paid():
    """Coins poured onto a counter, then one heavy ledger stamp."""
    coins = [delay(tone(rng.uniform(2200, 4200), 0.18, rng.uniform(20, 40), (1, 0.3)) * rng.uniform(0.3, 0.7), rng.uniform(0, 0.55), 1.0) for _ in range(14)]
    stamp = delay(mix(sine_sweep(150, 60, 0.15) * env(int(SR * 0.15), 0.001, 20), lp(noise(0.08), 900) * env(int(SR * 0.08), 0.001, 40)), 0.7, 1.1)
    return mix(*coins, stamp, d=1.0)


def collector():
    """The collector arrives: a slow bell, a low drone, then a hard knock."""
    bell = sum(tone(f, 1.6, 2.0) * a for f, a in ((196, 1.0), (392, 0.5), (588, 0.3), (1176, 0.15)))
    drone = lp(saw(55, 1.6) + saw(58, 1.6), 300) * np.linspace(0, 1, int(SR * 1.6)) ** 1.2
    knock = delay(mix(sine_sweep(110, 45, 0.18) * env(int(SR * 0.18), 0.001, 16), lp(noise(0.1), 500) * env(int(SR * 0.1), 0.001, 30)), 1.35, 1.2)
    return mix(bell * 0.8, drone * 0.6, knock, d=1.7)


def door():
    """A wooden door opening: creak then a soft thud."""
    t = tt(0.5)
    creak = np.sin(2 * np.pi * np.cumsum(180 + 140 * (t / 0.5) ** 2 + 30 * np.sin(2 * np.pi * 14 * t)) / SR) * 0.4
    creak = (creak + 0.3 * np.sign(creak)) * np.sin(np.pi * np.clip(t / 0.5, 0, 1)) ** 0.7
    thud = delay(lp(noise(0.12), 350) * env(int(SR * 0.12), 0.002, 25), 0.38, 0.9)
    return mix(lp(creak, 900), thud, d=0.55)


def purchase_denied():
    return mix(tone(150, 0.16, 18, (1, 0.5)), delay(tone(120, 0.2, 16, (1, 0.5)), 0.1, 0.9), d=0.32)


# ---------- loot / items ----------
def item_pickup():
    return mix(lp(noise(0.12), 2600) * env(int(SR * 0.12), 0.003, 28) * 0.5, tone(880, 0.12, 22, (1, 0.3)), d=0.16)


def item_drop():
    return mix(sine_sweep(300, 110, 0.14) * env(int(SR * 0.14), 0.002, 22), lp(noise(0.1), 800) * env(int(SR * 0.1), 0.001, 32) * 0.6, d=0.18)


def potion():
    """Eat/drink: two soft gulps then a bright healing shimmer."""
    gulp = lambda at: delay(sine_sweep(260, 120, 0.09) * env(int(SR * 0.09), 0.004, 30), at, 0.8)
    shimmer = delay(mix(*[delay(tone(f, 0.4, 6, (1, 0.25)), i * 0.05, 0.7) for i, f in enumerate((1047, 1319, 1568))]), 0.22, 1.0)
    return mix(gulp(0.0), gulp(0.11), shimmer, d=0.7)


def bag_full():
    return mix(tone(260, 0.1, 25, (1, 0.6)), delay(tone(260, 0.1, 25, (1, 0.6)), 0.12, 1.0), d=0.26)


# ---------- racial skills (Q) ----------
def surge():
    """Barbarian Ancestral Surge: a war cry over a fire roar."""
    d = 1.1
    cry = formants(vocal(110, d, vib=0.03, rasp=0.5, f_end=170, shape=0.6), 420, 1000) * shape_env(int(SR * d), 0.05, 0.3, 2.6)
    fire = lp(noise(d), 1400) * np.sin(np.pi * np.clip(tt(d) / d, 0, 1)) ** 0.6
    crackle = hp(noise(d), 3500) * (rng.random(int(SR * d)) > 0.992) * 5
    return mix(cry, fire * 0.5, crackle * 0.3, sine_sweep(70, 45, 0.5) * env(int(SR * 0.5), 0.01, 4) * 0.6, d=d)


def aura_burst():
    """Human Aura Burst: a bright rising charge, then a ringing shockwave."""
    d = 0.9
    t = tt(d)
    charge = np.sin(2 * np.pi * np.cumsum(300 + 1400 * np.clip(t / 0.35, 0, 1) ** 1.5) / SR) * np.clip(t / 0.35, 0, 1) * (t < 0.35)
    boom = delay(sine_sweep(180, 40, 0.5, 0.5) * env(int(SR * 0.5), 0.002, 6), 0.33, 1.1)
    ring = delay(sum(tone(f, 0.55, 5, (1, 0.2)) * a for f, a in ((1568, 1.0), (2093, 0.5), (2637, 0.3))), 0.33, 0.5)
    return mix(charge * 0.7, boom, ring, d=d)


def shadow_veil():
    """Elf Shadow Veil: air being pulled in, a cold breathy fade."""
    d = 0.9
    n = noise(d)
    t = tt(d)
    swell = bandpass(n, 400, 3000) * np.sin(np.pi * np.clip(t / d, 0, 1)) ** 1.4
    hum = np.sin(2 * np.pi * np.cumsum(880 - 500 * (t / d)) / SR) * 0.15 * np.exp(-2.0 * t)
    return swell * 0.6 + hum


def arrow_hit():
    return mix(sine_sweep(900, 300, 0.07) * env(int(SR * 0.07), 0.001, 40) * 0.5, lp(noise(0.08), 3000) * env(int(SR * 0.08), 0.001, 40), d=0.12)


def poison_tick():
    return mix(sine_sweep(180, 90, 0.12) * env(int(SR * 0.12), 0.002, 25), lp(noise(0.1), 1200) * env(int(SR * 0.1), 0.002, 30) * 0.4, d=0.14)


def dodge():
    n = noise(0.18)
    return bandpass(n, 1200, 5000) * np.sin(np.pi * np.clip(tt(0.18) / 0.18, 0, 1)) ** 0.8


def aura_wave():
    return mix(bandpass(noise(0.3), 800, 4500) * np.sin(np.pi * np.clip(tt(0.3) / 0.3, 0, 1)), tone(1320, 0.3, 9, (1, 0.3)) * 0.35, d=0.3)


def portal_open():
    """An exit opens: a swelling magical chord."""
    d = 1.3
    chord = sum(tone(f, d, 2.2, (1, 0.4, 0.2)) * a for f, a in ((261, 1.0), (392, 0.8), (523, 0.7), (784, 0.5)))
    sweep = np.sin(2 * np.pi * np.cumsum(200 + 700 * (tt(d) / d) ** 2) / SR) * 0.25 * np.exp(-2.0 * tt(d))
    return (chord * np.minimum(1, tt(d) / 0.25) + sweep) * 0.8


def portal_enter():
    d = 0.8
    t = tt(d)
    return (np.sin(2 * np.pi * np.cumsum(1200 - 1000 * (t / d)) / SR) * 0.6 + lp(noise(d), 2500) * 0.3) * np.exp(-3.0 * t)


# ---------- music ----------
def town_ambient(d=12.0):
    """Warm, quiet town at dusk: a soft low pad, a slow lantern-lit melody, crickets. Loops without a click."""
    n = int(SR * d)
    t = np.arange(n) / SR
    cyc = lambda f: np.round(f * d) / d
    pad_ = sum(a * np.sin(2 * np.pi * cyc(f) * t + p) for f, a, p in ((110, 1.0, 0), (165, 0.6, 1.1), (220, 0.4, 2.2), (277, 0.25, 0.7)))
    pad_ *= 0.75 + 0.25 * np.sin(2 * np.pi * cyc(0.25) * t)
    out = pad_ * 0.22
    # slow melody: one soft pluck every 1.5 s, a gentle pentatonic walk, wrapped so nothing is cut at the seam
    scale = (440, 495, 554, 659, 740, 659, 554, 495)
    for i, f in enumerate(scale):
        at = int(i * 1.5 * SR)
        p = tone(f, 1.4, 3.2, (1, 0.3, 0.1)) * 0.16
        idx = (at + np.arange(len(p))) % n
        out[idx] += p
    # crickets: very high, fast pulses, always on
    cr = np.sin(2 * np.pi * cyc(4200) * t) * (np.sin(2 * np.pi * cyc(7) * t) > 0.6) * 0.035
    out += cr
    return out


def boss_music(d=8.0):
    """Tense boss loop: a low pulsing drone, a heartbeat of drums and a dissonant string."""
    n = int(SR * d)
    t = np.arange(n) / SR
    cyc = lambda f: np.round(f * d) / d
    drone = (np.sin(2 * np.pi * cyc(55) * t) + 0.6 * np.sin(2 * np.pi * cyc(58) * t) + 0.4 * np.sin(2 * np.pi * cyc(82.5) * t)) * 0.3
    out = drone * (0.7 + 0.3 * np.sin(2 * np.pi * cyc(0.5) * t))
    for k in range(16):                                                   # drums every half second
        at = int(k * 0.5 * SR)
        hit_ = sine_sweep(120 if k % 2 == 0 else 90, 45, 0.25) * env(int(SR * 0.25), 0.002, 11) * (0.9 if k % 4 == 0 else 0.55)
        idx = (at + np.arange(len(hit_))) % n
        out[idx] += hit_
    string = np.sin(2 * np.pi * cyc(233) * t) + np.sin(2 * np.pi * cyc(247) * t)        # a semitone clash
    out += string * 0.07 * (0.4 + 0.6 * np.sin(2 * np.pi * cyc(0.25) * t) ** 2)
    return out


def menu_music(d=10.0):
    """Title screen: slow, mysterious, a little sad."""
    n = int(SR * d)
    t = np.arange(n) / SR
    cyc = lambda f: np.round(f * d) / d
    out = sum(a * np.sin(2 * np.pi * cyc(f) * t + p) for f, a, p in ((98, 1.0, 0), (147, 0.5, 0.8), (196, 0.35, 1.6), (233, 0.25, 2.4))) * 0.16
    out *= 0.7 + 0.3 * np.sin(2 * np.pi * cyc(0.2) * t)
    for i, f in enumerate((392, 349, 311, 349)):
        at = int(i * 2.5 * SR)
        p = tone(f, 2.4, 1.8, (1, 0.25)) * 0.13
        idx = (at + np.arange(len(p))) % n
        out[idx] += p
    return out


def build():
    sfx = os.path.join(ROOT, "sfx")
    recipes = {
        "goblin_aggro": goblin_aggro, "goblin_hurt": goblin_hurt, "goblin_death": goblin_death, "goblin_attack": goblin_attack,
        "orc_aggro": orc_aggro, "orc_hurt": orc_hurt, "orc_death": orc_death, "orc_attack": orc_attack,
        "werewolf_aggro": werewolf_aggro, "werewolf_hurt": werewolf_hurt, "werewolf_death": werewolf_death, "werewolf_attack": werewolf_attack,
        "upgrade": upgrade, "tax_paid": tax_paid, "collector": collector, "door": door, "purchase_denied": purchase_denied,
        "item_pickup": item_pickup, "item_drop": item_drop, "potion": potion, "bag_full": bag_full,
        "surge": surge, "aura_burst": aura_burst, "shadow_veil": shadow_veil, "arrow_hit": arrow_hit,
        "poison_tick": poison_tick, "dodge": dodge, "aura_wave": aura_wave,
        "portal_open": portal_open, "portal_enter": portal_enter,
    }
    total = 0
    QUIETER = {"werewolf_aggro": 0.55, "werewolf_hurt": 0.55, "werewolf_death": 0.55, "door": 0.7}   # peak scale, matches the rest
    for name, fn in recipes.items():
        p = os.path.join(sfx, name + ".wav")
        save(p, fn(), peak=0.85 * QUIETER.get(name, 1.0))
        total += os.path.getsize(p)
    for name, fn, peak in (("town_ambient", town_ambient, 0.5), ("boss_music", boss_music, 0.6), ("menu_music", menu_music, 0.5)):
        p = os.path.join(ROOT, "music", name + ".wav")
        save(p, fn(), peak=peak, fade=False)
        total += os.path.getsize(p)
    print("wrote %d sounds + 3 music loops, %.2f MB" % (len(recipes), total / 1e6))


if __name__ == "__main__":
    build()
