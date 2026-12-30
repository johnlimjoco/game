#!/usr/bin/env python3
"""Makes the bear's sounds: python3 concepts/source/bear_voice.py assets/audio/bear

A voice is rough pulses from the throat, never quite even, shaped by the resonances of a long,
heavy chest and muzzle. Everything is generated here, so nothing is borrowed from a recording.

What makes it a bear and not an engine, measured from recordings of grizzlies:
- A growl is pulses at about 50 Hz that come in surges, some four a second and no two alike. The mouth
  opens a little on each. It swells, then falls apart into single gurgles, slower and slower.
- A roar bursts out in under a tenth of a second, with hardly anything below 100 Hz. It is strongest
  around 340 Hz at first; halfway through the mouth opens wide and it turns harsh.
"""
import array
import math
import multiprocessing
import os
import random
import sys
import wave

RATE = 48000
## This bear is far bigger than a real one, so its throat is longer and everything sits lower.
THROAT = 0.80


def ease(share):
    """A smoothing step that was tuned at 22050 Hz, for the rate used now."""
    return 1.0 - (1.0 - share) ** (22050.0 / RATE)


HUSH = math.sqrt(RATE / 22050.0)  # Noise spreads thinner at a higher rate.


class Resonance:
    """One resonance of the throat, which can move while it sounds."""

    def __init__(self):
        self.x1 = self.x2 = self.y1 = self.y2 = 0.0

    def tune(self, hertz, width):
        w = math.tau * min(hertz, RATE * 0.45) / RATE
        alpha = math.sin(w) * width / (2.0 * hertz)
        a0 = 1.0 + alpha
        self.b = alpha / a0
        self.a1 = -2.0 * math.cos(w) / a0
        self.a2 = (1.0 - alpha) / a0

    def step(self, x):
        y = self.b * (x - self.x2) - self.a1 * self.y1 - self.a2 * self.y2
        self.x2, self.x1, self.y2, self.y1 = self.x1, x, self.y1, y
        return y


def curve(points, u):
    for (a, x), (b, y) in zip(points, points[1:]):
        if u <= b:
            t = (u - a) / max(b - a, 1e-6)
            return x + (y - x) * t * t * (3 - 2 * t)
    return points[-1][1]


def surges(rng, seconds, rate, depth):
    """How far open the throat is over time: it closes a little, or fully, between one surge and the next."""
    marks, t = [], 0.0
    while t < seconds:
        u = t / seconds
        long = 1.0 / (curve(rate, u) * rng.uniform(0.80, 1.25))
        # Now and then it catches, and two run together or one hardly comes.
        strength = rng.uniform(0.70, 1.0) if rng.random() > 0.14 else rng.uniform(0.35, 0.6)
        marks.append((t, long, strength, rng.uniform(0.16, 0.34), rng.uniform(-0.05, 0.06), curve(depth, u) * rng.uniform(0.75, 1.15)))
        t += long
    n, out, k = int(seconds * RATE), [], 0
    for i in range(n):
        t = i / RATE
        while k + 1 < len(marks) and t >= marks[k + 1][0]:
            k += 1
        start, long, strength, rise, bend, deep = marks[k]
        # The deeper it closes, the longer it stays shut before the next one.
        deep = min(deep, 1.0)
        u = min((t - start) / (long * (1.0 - 0.34 * max(deep - 0.5, 0.0) * 2.0)), 1.0)
        shape = math.sin(math.pi * 0.5 * min(u / rise, 1.0)) if u < rise else math.cos(math.pi * 0.5 * ((u - rise) / (1.0 - rise)) ** 1.7)
        out.append(((1.0 - deep) + deep * max(shape, 0.0) * strength, max(shape, 0.0) * strength, bend))
    return out


def cry(rng, seconds, pitch, loud, breath, throat, drive=3.0, jitter=0.03, uneven=0.35, wander=0.05, surge=None):
    """pitch in Hz, loud, breath: curves over 0..1. throat: resonances, each (Hz curve, width, strength curve,
    how much a surge opens it)."""
    n = int(seconds * RATE)
    tubes = [Resonance() for _ in throat]
    gains = [0.0] * len(throat)
    out, phase, power, this, drift, aim, other = [], 0.0, 1.0, 1.0, 0.0, 0.0, 1.0
    shake, shake_to, slow = 1.0, 1.0, ease(0.004)
    for i in range(n):
        u = i / n
        gate, swell, bend = surge[i] if surge else (1.0, 1.0, 0.0)
        if i % 96 == 0:
            for k, (hertz, width, strength, opens) in enumerate(throat):
                tubes[k].tune(curve(hertz, u) * THROAT, width * THROAT)
                gains[k] = curve(strength, u) * (1.0 - opens + opens * swell * swell * 1.5)
            base, noisy, level = curve(pitch, u), curve(breath, u), curve(loud, u)
            if rng.random() < 0.02:
                aim = rng.gauss(0, wander)
            drift += (aim - drift) * 0.02
        if i % 1700 == 0:
            shake_to = rng.uniform(0.6, 1.0)
        shake += (shake_to - shake) * slow
        phase += base * (1.0 + drift + bend + (swell - 0.5) * 0.06) * this / RATE
        if phase >= 1.0:
            phase -= 1.0
            # No two pulses are the same length or strength, and every other one tends to be weaker.
            this = 1.0 + rng.gauss(0, jitter)
            other = 1.0 - uneven * 0.5 * rng.random() if other == 1.0 else 1.0
            power = rng.uniform(1.0 - uneven, 1.0) * other
        pulse = (math.exp(-phase * 9.0) - 0.11) * power
        air = rng.gauss(0, 0.32 * HUSH) * (0.30 + 0.70 * math.exp(-phase * 3.5) * power)
        x = (pulse * (1.0 - noisy) * 1.6 + air * noisy) * gate
        y = sum(t.step(x) * g for t, g in zip(tubes, gains))
        out.append(math.tanh(y * drive * level * shake))
    return out


def spittle(rng, s, amount):
    """The click and bubble of a wet throat, where the voice is strong enough to move it."""
    n = len(s)
    for _ in range(int(n / RATE * 24 * amount)):
        start = int(rng.random() * n)
        near = max((abs(x) for x in s[start:start + 400]), default=0.0)
        click = Resonance()
        click.tune(rng.uniform(700, 3000), rng.uniform(250, 700))
        size = rng.uniform(0.2, 0.7) * amount * near
        for k in range(min(int(0.012 * RATE), n - start)):
            s[start + k] += click.step(size * HUSH * rng.gauss(0, 1) * math.exp(-k / (0.0022 * RATE)))
    return s


def hiss(rng, seconds, loud):
    """Breath forced through an open mouth, with a little of the chest behind it."""
    chest, mouth, teeth = Resonance(), Resonance(), Resonance()
    chest.tune(92, 100)
    mouth.tune(1080, 760)
    teeth.tune(2450, 1900)
    out, rasp, rasp_to, slow = [], 1.0, 1.0, ease(0.006)
    for i in range(int(seconds * RATE)):
        if i % int(RATE / 24) == 0:
            rasp_to = rng.uniform(0.55, 1.0)
        rasp += (rasp_to - rasp) * slow
        x = rng.gauss(0, 0.5 * HUSH)
        y = chest.step(x) * 1.7 + mouth.step(x) * 1.0 + teeth.step(x) * 0.62
        out.append(math.tanh(y * 1.5 * curve(loud, i / (seconds * RATE)) * rasp))
    return out


def in_turn(*parts):
    """One after the other, each running a little into the next."""
    out = []
    for s, share in parts:
        lap = min(int(0.07 * RATE), len(out))
        s = fade([x * share for x in s], 0.05, 0.07)
        for i in range(lap):
            out[len(out) - lap + i] += s[i]
        out += s[lap:]
    return out


def fade(s, start=0.01, end=0.06):
    a, b = int(start * RATE), int(end * RATE)
    for i in range(min(a, len(s))):
        s[i] *= i / a
    for i in range(min(b, len(s))):
        s[-1 - i] *= i / b
    return s


def beast(rng, seconds, pitch, loud, breath, mouth, weight=0.5, spit=0.5, **how):
    """The whole animal: its voice, the chest that booms along an octave below, and a wet mouth."""
    s = voice(rng, seconds, pitch, loud, breath, mouth, **how)
    chest = voice(rng, seconds, [(u, p * 0.5) for u, p in pitch], loud, [(0, 0.04)], [(0, 0.0), (1, 0.0)], uneven=0.12, drive=2.2)
    low, dull = 0.0, 1.0 - math.exp(-math.tau * 170 / RATE)
    lower = 0.0
    n = len(s)
    for i in range(n):
        low += (chest[i] - low) * dull
        lower += (low - lower) * dull
        s[i] += lower * weight * 1.5
    # Spittle and the click of its throat, only where there is breath to move it.
    for _ in range(int(seconds * 26 * spit)):
        at = rng.random()
        if rng.random() > curve(loud, at):
            continue
        click = Resonance()
        click.tune(rng.uniform(900, 3400), rng.uniform(250, 700))
        size, start = rng.uniform(0.15, 0.6) * spit, int(at * n)
        for k in range(min(int(0.012 * RATE), n - start)):
            s[start + k] += click.step(size * HUSH * rng.gauss(0, 1) * math.exp(-k / (0.0022 * RATE)))
    return s


def woods(s, tail=0.9, amount=0.22):
    """Dozens of trunks throw the sound back, each a little later, fainter and duller."""
    out = s + [0.0] * int(tail * RATE)
    rng = random.Random(len(s))
    for k in range(26):
        delay = 0.035 + (tail - 0.06) * ((k + rng.random()) / 26) ** 1.3
        share = amount * 0.95 * math.exp(-delay * 3.6) * rng.choice((1, -1)) * rng.uniform(0.6, 1.0)
        dull = 1.0 - math.exp(-math.tau * lerp(2600, 420, delay / tail) / RATE)
        d, low = int(delay * RATE), 0.0
        for i in range(min(len(s), len(out) - d)):
            low += (s[i] - low) * dull
            out[i + d] += low * share
    return out


def lerp(a, b, t):
    return a + (b - a) * min(max(t, 0.0), 1.0)


def step(self, x):
        y = self.b * (x - self.x2) - self.a1 * self.y1 - self.a2 * self.y2
        self.x2, self.x1, self.y2, self.y1 = self.x1, x, self.y1, y
        return y


def curve(points, u):
    for (a, x), (b, y) in zip(points, points[1:]):
        if u <= b:
            t = (u - a) / max(b - a, 1e-6)
            return x + (y - x) * t * t * (3 - 2 * t)
    return points[-1][1]


def voice(rng, seconds, pitch, loud, breath, mouth, flutter=22.0, uneven=0.5, drive=2.5):
    """pitch, loud, breath, mouth: curves over 0..1. mouth: 0 shut, 1 wide open."""
    n = int(seconds * RATE)
    throat = [Resonance() for _ in range(5)]
    shut = [(88, 60, 0.85), (185, 85, 1.0), (345, 110, 0.95), (1435, 520, 1.15), (2950, 1300, 0.95)]
    wide = [(105, 70, 0.55), (225, 95, 1.35), (335, 130, 0.65), (1435, 620, 1.75), (3100, 1700, 1.30)]
    out, phase, power, drift, shake, shake_to, every_other = [], 0.0, 1.0, 0.0, 0.0, 0.0, 0
    gains = [0.0] * 5
    slow = ease(0.004)
    for i in range(n):
        u = i / n
        if i % 128 == 0:
            m = curve(mouth, u)
            for k, r in enumerate(throat):
                f, w, g = (a + (b - a) * m for a, b in zip(shut[k], wide[k]))
                r.tune(f * THROAT, w * THROAT)
                gains[k] = g
            hertz, noisy, level = curve(pitch, u) * FOLDS, curve(breath, u), curve(loud, u)
            drift = drift * 0.9 + rng.gauss(0, 0.030)
        if i % int(RATE / (flutter * 2)) == 0:
            shake_to = rng.uniform(0.0, 1.0)
        shake += (shake_to - shake) * slow
        phase += hertz * (1.0 + drift) / RATE
        if phase >= 1.0:
            phase -= 1.0
            every_other ^= 1
            # Folds this heavy never close the same way twice, which is what makes it a growl.
            power = rng.uniform(1.0 - uneven, 1.0) * (1.0 - 0.45 * uneven * every_other)
        pulse = (math.exp(-phase * 9.0) - 0.11) * power
        air = rng.gauss(0, 0.32 * HUSH) * (0.35 + 0.65 * math.exp(-phase * 4.0))
        x = pulse * (1.0 - noisy) * 1.6 + air * noisy
        y = sum(r.step(x) * g for r, g in zip(throat, gains))
        out.append(math.tanh(y * drive * level * (0.80 + 0.25 * shake)))
    return out


def hiss(rng, seconds, loud):
    """Breath forced through an open mouth, with a little of the chest behind it."""
    chest, mouth, teeth = Resonance(), Resonance(), Resonance()
    chest.tune(92, 100)
    mouth.tune(1080, 760)
    teeth.tune(2450, 1900)
    out, rasp, rasp_to, slow = [], 1.0, 1.0, ease(0.006)
    for i in range(int(seconds * RATE)):
        if i % int(RATE / 24) == 0:
            rasp_to = rng.uniform(0.55, 1.0)
        rasp += (rasp_to - rasp) * slow
        x = rng.gauss(0, 0.5 * HUSH)
        y = chest.step(x) * 1.7 + mouth.step(x) * 1.0 + teeth.step(x) * 0.62
        out.append(math.tanh(y * 1.5 * curve(loud, i / (seconds * RATE)) * rasp))
    return out


def in_turn(*parts):
    """One after the other, each running a little into the next."""
    out = []
    for s, share in parts:
        lap = min(int(0.07 * RATE), len(out))
        s = fade([x * share for x in s], 0.05, 0.07)
        for i in range(lap):
            out[len(out) - lap + i] += s[i]
        out += s[lap:]
    return out


def fade(s, start=0.01, end=0.06):
    a, b = int(start * RATE), int(end * RATE)
    for i in range(min(a, len(s))):
        s[i] *= i / a
    for i in range(min(b, len(s))):
        s[-1 - i] *= i / b
    return s


def woods(s, tail=0.9, amount=0.22):
    """Trunks throw the sound back, duller each time."""
    out = s + [0.0] * int(tail * RATE)
    for delay, share in ((0.083, 1.0), (0.137, 0.8), (0.211, 0.62), (0.318, 0.46), (0.467, 0.32), (0.641, 0.2)):
        d, low = int(delay * RATE), 0.0
        for i, x in enumerate(s):
            low += (x - low) * 0.16
            out[i + d] += low * share * amount * 2.0
    return out


def step(rng, heavy):
    n, low, mid, out = int(0.55 * RATE), 0.0, 0.0, []
    turn, soft, hard = 0.0, ease(0.05), ease(0.45)
    grains = [(rng.uniform(0.0, 0.16), rng.uniform(0.2, 1.0)) for _ in range(14)]
    for i in range(n):
        t = i / RATE
        turn += math.tau * (34.0 + 52.0 * math.exp(-t * 26.0)) / RATE
        noise = rng.gauss(0, HUSH)
        low += (noise - low) * soft
        mid += (noise - mid) * hard
        thud = math.sin(turn) * math.exp(-t * 10.0) + low * 2.2 * math.exp(-t * 20.0)
        litter = (noise - mid) * sum(p * math.exp(-(t - a) * 130.0) for a, p in grains if t >= a) * 0.10
        out.append(math.tanh((thud * heavy + litter) * 1.4))
    return out


def snap(rng):
    n, out = int(0.30 * RATE), []
    a, b = Resonance(), Resonance()
    a.tune(rng.uniform(900, 1300), 260)
    b.tune(rng.uniform(2300, 3200), 700)
    cracks = [(0.0, 1.0), (rng.uniform(0.012, 0.03), 0.7), (rng.uniform(0.05, 0.09), 0.35)]
    for i in range(n):
        t = i / RATE
        x = rng.gauss(0, HUSH) * sum(p * math.exp(-(t - at) * 260.0) for at, p in cracks if t >= at)
        out.append(math.tanh((a.step(x) + b.step(x) * 0.7) * 3.0))
    return out


def save(folder, name, s, peak):
    s = fade(s)
    top = max(abs(x) for x in s)
    data = array.array("h", (int(x / top * peak * 32767) for x in s))
    with wave.open(os.path.join(folder, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())
    rms = math.sqrt(sum(x * x for x in s) / len(s)) / top * peak
    # How the sound is spread: below 150 Hz, where small speakers are silent, and above it.
    low = under = total = 0.0
    for x in s:
        low += (x - low) * (1 - math.exp(-math.tau * 150 / RATE))
        under += low * low
        total += x * x
    print("%-8s %.2f s  level %.2f  under 150 Hz %d%%" % (name, len(s) / RATE, rms, 100 * under / total))


BLOW = [(0, 0), (0.08, 1.0), (0.35, 0.75), (0.7, 0.4), (1, 0)]


def flat(x):
    return [(0, x), (1, x)]


# The throat while it growls, mouth nearly shut: the last three only sound as each surge opens it.
GROWL = [(flat(62), 34, flat(0.55), 0.0), (flat(128), 55, flat(1.0), 0.0), (flat(235), 90, flat(0.40), 0.2),
         ([(0, 640), (0.6, 700), (1, 620)], 170, flat(0.62), 0.9), (flat(1420), 480, flat(0.55), 0.7), (flat(2900), 1500, flat(0.50), 0.6)]


def growl(k):
    """It swells, surge upon surge, then breaks up into gurgles and lets its breath go."""
    secs, base, fast = ((2.7, 47, 4.4), (3.3, 44, 4.0), (2.2, 50, 4.7), (3.0, 46, 4.2), (3.7, 43, 3.9))[k]
    r = random.Random(1100 + k)
    beat = surges(r, secs, [(0, fast), (0.55, fast * 1.05), (1, fast * 0.72)], [(0, 0.40), (0.3, 0.45), (0.55, 0.65), (0.72, 1.0), (1, 1.1)])
    s = cry(r, secs, [(0, base * 0.88), (0.35, base * 1.08), (0.6, base * 1.17), (0.85, base * 1.02), (1, base * 0.86)],
            [(0, 0.18), (0.10, 0.42), (0.42, 0.9), (0.70, 1.0), (0.88, 0.8), (1, 0.35)],
            [(0, 0.30), (0.4, 0.14), (0.8, 0.18), (1, 0.4)], GROWL, drive=4.6, jitter=0.045, uneven=0.45, wander=0.07, surge=beat)
    s = spittle(r, s, 0.7)
    if k % 2 == 0:
        s = in_turn((s, 1.0), (hiss(r, r.uniform(0.6, 0.9), BLOW), 0.42))
    return woods(s, 1.0, 0.08)


def huff(k):
    """Breath blown out hard."""
    r = random.Random(200 + k)
    return hiss(r, (0.85, 0.7, 1.1, 0.95, 0.78)[k], BLOW)


def wide_open(at, high=1.0):
    """The throat of a roar. Up to `at` the voice is held tight; from there the mouth opens."""
    a, b = max(at - 0.12, 0.05), min(at + 0.14, 0.95)
    return [(flat(120), 60, [(0, 0.10), (a, 0.12), (b, 0.26), (1, 0.2)], 0.0), (flat(225), 70, [(0, 0.55), (a, 0.40), (b, 0.40), (1, 0.4)], 0.0),
            ([(0, 330 * high), (a, 355 * high), (b, 440 * high), (0.9, 480 * high), (1, 400 * high)], 95, [(0, 1.15), (1, 1.0)], 0.0),
            ([(0, 620), (a, 650), (b, 850), (1, 760)], 230, [(0, 0.28), (a, 0.30), (b, 1.0), (1, 0.7)], 0.0),
            ([(0, 1450), (a, 1500), (b, 1180), (1, 1100)], 420, [(0, 0.55), (a, 0.40), (b, 1.05), (1, 0.6)], 0.0),
            (flat(2500), 1100, [(0, 0.45), (a, 0.35), (b, 0.75), (1, 0.4)], 0.0), (flat(3900), 2000, [(0, 0.30), (b, 0.5), (1, 0.3)], 0.0)]


def big_chest(rng, s, pitch, amount):
    """Only for size: a body this large hums underneath, faintly."""
    n, turn = len(s), 0.0
    follow, slow = 0.0, 1.0 - math.exp(-1.0 / (0.03 * RATE))
    for i in range(n):
        follow += (abs(s[i]) - follow) * slow
        turn += math.tau * curve(pitch, i / n) * 0.5 / RATE
        s[i] += (math.sin(turn) + 0.4 * math.sin(turn * 2.0 + 0.7)) * follow * amount
    return s


def roar(k):
    """It bursts out from nothing, opens up, and stops short."""
    secs, base, at = ((1.35, 98, 0.46), (1.05, 104, 0.30), (1.75, 94, 0.50))[k]
    r = random.Random(1300 + k)
    pitch = [(0, base * 0.86), (0.07, base * 0.98), (at, base * 1.02), (min(at + 0.2, 0.8), base * 1.12), (0.92, base * 1.06), (1, base * 0.8)]
    s = cry(r, secs, pitch, [(0, 0.0), (0.05, 1.0), (at, 0.80), (at + 0.15, 1.0), (0.90, 0.85), (1, 0.0)],
            [(0, 0.34), (at - 0.1, 0.26), (at + 0.15, 0.50), (1, 0.6)], wide_open(at), drive=9.0, jitter=0.035, uneven=0.55, wander=0.03)
    s = big_chest(r, spittle(r, s, 0.6), pitch, 0.22)
    return woods(in_turn((s, 1.0), (hiss(r, 0.6, [(0, 0.8), (0.15, 0.8), (1, 0)]), 0.25)), 1.4, 0.22)


def bark(k):
    """A short burst behind a blow: all attack."""
    secs, base = ((0.42, 108), (0.52, 100), (0.36, 114))[k]
    r = random.Random(1400 + k)
    pitch = [(0, base * 0.9), (0.2, base * 1.12), (1, base * 0.75)]
    s = cry(r, secs, pitch, [(0, 0.0), (0.09, 1.0), (0.55, 0.8), (1, 0)], [(0, 0.3), (0.5, 0.42), (1, 0.7)], wide_open(0.35, 1.1),
            drive=8.0, jitter=0.04, uneven=0.5)
    return big_chest(r, s, pitch, 0.25)


def hurt(k):
    r = random.Random(1500 + k)
    base = 128 + 14 * k
    return cry(r, 0.8, [(0, base * 0.9), (0.15, base * 1.3), (0.5, base * 1.1), (1, base * 0.6)], [(0, 0.2), (0.08, 1.0), (0.5, 0.7), (1, 0)],
               [(0, 0.25), (0.6, 0.4), (1, 0.75)], wide_open(0.3, 1.25), drive=7.0, jitter=0.04, uneven=0.45)


def dying(_k):
    """A last roar that sinks into gurgles, and one long breath."""
    r = random.Random(1600)
    first = cry(r, 1.1, [(0, 100), (0.15, 122), (0.6, 96), (1, 62)], [(0, 0.2), (0.08, 1.0), (0.6, 0.75), (1, 0.25)],
                [(0, 0.3), (1, 0.5)], wide_open(0.3), drive=7.0, jitter=0.04, uneven=0.5)
    beat = surges(r, 2.2, [(0, 4.0), (1, 2.0)], [(0, 0.7), (0.3, 1.0), (1, 1.0)])
    last = cry(r, 2.2, [(0, 48), (1, 32)], [(0, 0.8), (0.5, 0.5), (1, 0.05)], [(0, 0.25), (1, 0.6)], GROWL, drive=4.0, jitter=0.06, uneven=0.5, surge=beat)
    return woods(in_turn((first, 1.0), (spittle(r, last, 0.8), 0.8), (hiss(r, 1.6, [(0, 0.2), (0.2, 0.7), (1, 0)]), 0.35)), 1.2)


def paw(k):
    return step(random.Random(700 + k), 1.0 + 0.08 * k)


def twig(k):
    return snap(random.Random(800 + k))


# name, how it's made, how many takes, how loud its peak is.
SOUNDS = (("growl", growl, 1, 0.90), ("huff", huff, 1, 0.62), ("roar", roar, 3, 0.95), ("bark", bark, 3, 0.88),
          ("hurt", hurt, 2, 0.9), ("dying", dying, 1, 0.9), ("step", paw, 6, 0.85), ("snap", twig, 4, 0.6))


def make(job):
    folder, n, k = job
    name, how, takes, peak = SOUNDS[n]
    save(folder, name + (str(k + 1) if takes > 1 else ""), how(k), peak)


def main():
    folder = sys.argv[1]
    os.makedirs(folder, exist_ok=True)
    jobs = [(folder, n, k) for n in range(len(SOUNDS)) for k in range(SOUNDS[n][2])]
    with multiprocessing.Pool(4) as pool:
        pool.map(make, jobs, chunksize=1)


if __name__ == "__main__":
    main()
