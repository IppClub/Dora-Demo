"""Compose and render SIGNAL RUN / NIGHT TRANSMISSION.

90 BPM, 58.5% swung eighths, 56 seconds. No external recordings or instruments.
Build with: uv run --with numpy --with scipy python score.py
"""
from functools import lru_cache
from pathlib import Path
import subprocess

import numpy as np
from scipy import signal

RATE = 48000
SECONDS = 56
BEAT = 60 / 90
SWING = .585
TAU = 2 * np.pi
rng = np.random.default_rng(0x45564F)
N = SECONDS * RATE
kit, upright, combo, accents = [np.zeros((N, 2), np.float32) for _ in range(4)]
room_in = np.zeros(N, np.float32)
plate_in = np.zeros(N, np.float32)
kick_times = []


def clock(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def band(x, low, high):
    filt = signal.butter(2, [low, high], "bandpass", fs=RATE, output="sos")
    return signal.sosfilt(filt, x)


def noise(t, low, high):
    return band(rng.standard_normal(len(t)), low, high)


def put(bus, sec, audio, gain, pan=0, room=0, plate=0):
    start = round(sec * RATE)
    if start >= N:
        return
    if start < 0:
        audio = audio[-start:]
        start = 0
    data = (audio[:N - start] * gain).astype(np.float32)
    end = start + len(data)
    if data.ndim == 1:
        position = (pan + 1) * np.pi / 4
        bus[start:end, 0] += data * np.cos(position)
        bus[start:end, 1] += data * np.sin(position)
        mono = data
    else:
        bus[start:end] += data
        mono = data.mean(axis=1)
    if room:
        room_in[start:end] += room * mono
    if plate:
        plate_in[start:end] += plate * mono


def swung(beat):
    """Map eighths and their subdivisions inside a beat onto the played clock."""
    whole = np.floor(beat)
    frac = beat - whole
    mapped = frac * (2 * SWING) if frac < .5 else SWING + (frac - .5) * 2 * (1 - SWING)
    return (whole + mapped) * BEAT


def gate_env(t, onset, held, release):
    return np.minimum(1, t / onset) * np.exp(-np.maximum(0, t - held) / release)


def kick(sec, strength):
    t = clock(.45)
    phase = 49 * t + 91 * .032 * (1 - np.exp(-t / .032))
    skin = np.sin(TAU * phase) + .19 * np.sin(2 * TAU * phase + .23)
    skin *= np.exp(-t / .109)
    cloth = noise(t, 490, 3700) * np.exp(-t / .012)
    wave = np.tanh(1.75 * skin + .53 * cloth) * np.minimum(1, t / .0015)
    put(kit, sec, wave, .82 * strength, -.02, room=.095)
    kick_times.append(sec)


def snare(sec, strength, ghost=False, rim=False):
    t = clock(.43)
    phase = 173 * t + 3.6 * (1 - np.exp(-t / .032))
    drum = .59 * np.sin(TAU * phase) + .18 * np.sin(TAU * phase * 1.61)
    drum *= np.exp(-t / (.056 if ghost else .088))
    wires = noise(t, 1050, 7400) * (.80 * np.exp(-t / .068) + .31 * np.exp(-t / .123))
    shell = np.sin(TAU * 768 * t) * np.exp(-t / .017) * (.39 if rim else .13)
    stick = noise(t, 1100, 4300) * np.exp(-t / .008)
    layer = .60 * drum + wires * (.64 if ghost else 1.05) + shell + stick * .27
    put(kit, sec, np.tanh(1.7 * layer) * np.minimum(1, t / .001), .62 * strength,
        -.12 if ghost else -.06, room=.28)


def brush(sec, strength, duration, pan):
    t = clock(duration)
    strokes = noise(t, 1250, 7700)
    env = np.sin(np.pi * t / duration) ** 1.6
    drag = 1 + .25 * np.sin(TAU * (36 * t + 16 * t ** 2 / duration))
    put(kit, sec, strokes * env * drag, .19 * strength, pan, room=.26)


def hat(sec, strength, length, pan, old):
    t = clock(length * 6)
    alloy = np.sin(TAU * 4330 * t + 1.5 * np.sin(TAU * 2973 * t)) * np.sin(TAU * 639 * t)
    wash = .83 * noise(t, 5600, 14300 if not old else 10700) + .20 * alloy
    env = np.minimum(1, t / .0017) * np.exp(-t / length)
    put(kit, sec, wash * env, strength * .35, pan, room=.22)


def ride(sec, strength, bell=False):
    t = clock(1.15 if bell else .72)
    dry = np.zeros(len(t))
    for i, f in enumerate([612, 933, 1799, 2567, 3463, 4921, 6023]):
        dry += np.sin(TAU * f * t + .48 * np.sin(TAU * f * 1.37 * t)) / (1 + i * .20)
    ping = dry / 4 * np.exp(-t / (.265 if bell else .14))
    wash = .60 * noise(t, 3900, 12000) * np.exp(-t / .105)
    put(kit, sec, (ping + wash) * np.minimum(1, t / .002), .28 * strength,
        .39, room=.38, plate=.13)


def cymbal_roll(end, duration, level):
    t = clock(duration)
    env = (t / duration) ** 2
    left, right = noise(t, 2300, 11500), noise(t, 2200, 10600)
    put(accents, end - duration, np.column_stack((left * env, right * env)), .16 * level, plate=.21)


def bass(sec, midi, held, velocity, slide=False):
    t = clock(held + .42)
    f = hz(midi)
    # A finger-plucked string. Each partial decays at its own rate and the
    # position of the finger imposes the comb-shaped overtone pattern.
    turn = f * t + .035 * (1 - np.exp(-t / .017))
    if slide:
        turn -= f * .0065 * (1 - np.exp(-t / .035))
    pick = .153 + rng.uniform(-.022, .022)
    wave = np.zeros(len(t))
    for harmonic in range(1, 14):
        amount = np.sin(harmonic * np.pi * pick) / (harmonic ** 1.42)
        decay = .79 / (1 + .145 * (harmonic - 1) ** 1.32)
        partial = np.sin(TAU * turn * harmonic + harmonic * .08)
        wave += amount * np.exp(-t / decay) * partial
    finger = noise(t, 340, 2750) * np.exp(-t / .022)
    wood = np.sin(TAU * 106 * t) * np.exp(-t / .085)
    env = gate_env(t, .009, held, .06)
    wave = np.tanh(2.18 * wave + .14 * finger + .085 * wood) * env
    put(upright, sec, wave, .72 * velocity, -.11, room=.15)


@lru_cache(maxsize=130)
def tine_shape(midi, held, hard):
    t = clock(held + .9)
    f = hz(midi)
    output = []
    for side, detune in enumerate((.99956, 1.00056)):
        turn = TAU * f * detune * t + .022 * np.sin(TAU * 3.3 * t + side * .49)
        brightness = (.69 + hard * .77) * np.exp(-t / .065) + .21 * np.exp(-t / .38)
        stem = np.sin(turn + brightness * np.sin(2 * turn + .27))
        bark = (.32 + .12 * hard) * np.exp(-t / .25) * np.sin(2 * turn + .08)
        tine = .15 * np.exp(-t / .073) * np.sin(6.993 * turn + .48)
        amp = gate_env(t, .004, held, .155) * (.51 * np.exp(-t / .51) + .49 * np.exp(-t / 2.9))
        tremolo = .94 + .06 * np.sin(TAU * 4.15 * t + side * 1.55)
        output.append((stem + bark + tine) * amp * tremolo)
    return np.column_stack(output)


def rhodes_note(sec, midi, held, velocity, solo=False):
    shape = tine_shape(midi, round(held, 2), int(velocity > .77))
    level = (.36 if solo else .21) * velocity
    # The keyboard sits a little to the left of the horn and its plate return.
    put(combo, sec, shape * np.array([1.0, .83]), level, room=.15, plate=.21 if solo else .11)


def chord(sec, notes, held, gain, up=True):
    ns = notes if up else notes[::-1]
    for i, midi in enumerate(ns):
        v = gain * (.95 + .065 * (i == len(ns) - 1) + rng.uniform(-.025, .025))
        rhodes_note(sec + i * .008, midi, held * (1 - .025 * i), v)


def vibes(sec, midi, held, velocity, pan=.31):
    t = clock(held + 1.08)
    f = hz(midi)
    wave = np.sin(TAU * f * t) + .39 * np.sin(TAU * 3.991 * f * t) * np.exp(-t / .15)
    wave += .105 * np.sin(TAU * 9.72 * f * t) * np.exp(-t / .032)
    amp = gate_env(t, .0035, held, .205) * np.exp(-t / 1.06)
    motor = 1.0 - .14 * (1 - np.cos(TAU * 4.62 * t)) * np.minimum(1, t / .16)
    put(combo, sec, wave * amp * motor, .36 * velocity, pan, room=.28, plate=.39)


def horn(sec, midi, held, velocity, scoop=False, fall=False):
    t = clock(held + .33)
    f = hz(midi)
    turn = f * t
    if scoop:
        turn = turn - f * .010 * (1 - np.exp(-t / .075))
    # Lip and air pressure develop before the bell's upper resonances speak.
    vibrato = np.clip((t - .115) / .28, 0, 1)
    turn = turn + f * .00026 * vibrato * np.sin(TAU * 5.05 * t)
    if fall:
        turn -= f * .16 * np.maximum(0, t - held + .08) ** 2
    embouchure = np.minimum(1, t / (.087 if scoop else .061))
    high = .63 + .37 * embouchure
    wave = .82 * np.sin(TAU * turn) + .52 * high * np.sin(2 * TAU * turn + .32)
    for h, amp in [(3, .29), (4, .17), (5, .105), (6, .070), (8, .031), (9, .017)]:
        wave += amp * high ** (h / 2) * np.sin(TAU * h * turn + .19 * h)
    breath = noise(t, 900, 5300) * (.049 + .096 * np.exp(-t / .080))
    env = gate_env(t, .037 if scoop else .022, held, .050)
    env *= .94 + .06 * np.sin(np.pi * np.minimum(t / max(held, .02), 1))
    put(combo, sec, (wave + breath) * env, .354 * velocity, .14, room=.24, plate=.33)


def chip(sec, midi, held, velocity, pan):
    t = clock(held + .145)
    f = hz(midi)
    phase = TAU * f * t
    wave = np.zeros(len(t))
    for h in range(1, min(22, int(9000 / f))):
        wave += np.sin(np.pi * h * .29) / h * np.cos(h * phase)
    env = gate_env(t, .004, held, .023) * (.74 + .26 * np.exp(-t / .065))
    wave = np.round(wave * 20) / 20
    put(accents, sec, wave * env, .28 * velocity, pan, room=.16, plate=.14)


def chip_percussion(sec, velocity):
    t = clock(.13)
    n = rng.choice([-1., 1.], int(np.ceil(len(t) / 9)))
    shift = np.repeat(n, 9)[:len(t)]
    wave = band(shift, 1800, 6800) * np.exp(-t / .021)
    put(accents, sec, wave, .16 * velocity, -.29, room=.08)


# Changes are written in beats. Some six-beat film phrases spill across the
# bar line like a DJ cutting a second copy of the same record.
EBM = (39, (54, 58, 61, 65))    # Ebm9
AB = (32, (54, 58, 60, 65))     # Ab13
DB = (37, (53, 56, 60, 63))     # Dbmaj9
DDIM = (38, (53, 56, 59, 62))   # Ddim7
FHALF = (41, (56, 59, 63, 67))  # F half-diminished 9
BBALT = (34, (50, 56, 59, 66))  # Bb7 altered
GB = (42, (53, 56, 58, 61))     # Gbmaj9
DBF = (41, (56, 60, 61, 63))    # Dbmaj9/F
ABM = (32, (54, 59, 63, 70))    # Abm9
DB13 = (37, (53, 59, 63, 70))   # Db13
EB69 = (39, (54, 58, 60, 65))   # Ebm6/9
changes = [(0, EBM), (6, AB), (12, DB), (16, DDIM), (18, EBM), (24, AB),
           (30, DB), (36, FHALF), (39, BBALT), (42, GB), (48, DBF),
           (54, ABM), (57, DB13), (60, GB), (66, FHALF), (69, BBALT),
           (72, EBM), (76, BBALT), (78, EB69)]
for i, (start, (root, notes)) in enumerate(changes):
    end = changes[i + 1][0] if i + 1 < len(changes) else 84
    next_root = changes[i + 1][1][0] if i + 1 < len(changes) else root
    length = end - start
    intro, title = start < 12, 12 <= start < 18
    logo = start == 78
    comping = [(0, 1.55, .88), (1.75, .51, .51), (2.75, .92, .68), (4.5, 1.05, .72)]
    if intro:
        comping = [(0, .98, .57), (2.5, .37, .48), (4, .73, .59)]
    if title:
        comping = [(0, 1.55, .75), (2.5, .71, .55)]
    if start in (42, 60):
        comping = [(0, 1.65, .87), (2.5, .52, .61), (4.5, .82, .69)]
    if logo:
        comping = [(0, 1.32, .93), (2.5, 1.65, .62)]
    for offset, duration, gain in comping:
        if offset < length - .35:
            chord(swung(start + offset) + (.009 if offset else 0), notes,
                  min(duration, length - offset) * BEAT, gain, up=i % 3 != 1)
    if logo:
        bass(start * BEAT, root, 1.6, .9)
        bass((start + 2.5) * BEAT, root + 12, .63, .42)
        continue
    # Root, syncopated answer, fifth, octave, chromatic approach to the next change.
    line = [(0, root, .91, .95), (1.5, root + 7, .36, .67), (2.5, root + 12, .47, .64),
            (3.5, root + 7, .58, .74), (4.5, root, .48, .86)]
    if i % 2:
        line = [(0, root, .95, .98), (1.75, root + 7, .34, .70), (2.5, root, .65, .80),
                (3.75, root + 10, .37, .64), (4.5, root + 7, .62, .74)]
    if title or intro:
        line = [(0, root, 1.19, .88), (2, root + 7, .64, .62), (3.5, root + 12, .64, .63)]
    for offset, midi, dur, vel in line:
        if offset < length - .7:
            bass(swung(start + offset) + (.012 if offset else .005), midi, dur * BEAT, vel, offset >= 3)
    approach = next_root + (1 if next_root <= root else -1)
    bass(swung(end - .5) + .014, approach, .26 * BEAT, .52, True)


# A played break, with early kick pickups, late backbeats and alternating stick hands.
for bar in range(20):
    base = 4 * bar
    patterns = [[0, 1.5, 2.5], [0, .75, 2, 3.5], [0, 1.75, 2.5], [0, 2, 2.75]]
    pulses = patterns[bar % 4]
    if bar == 0:
        pulses = [0, 2.5]
    if bar == 3:
        pulses = [0, 2.5]
    if bar in (11, 15, 18):
        pulses = [0, 1.5, 2, 2.75, 3.5]
    for b in pulses:
        beat = base + b
        if beat >= 77.25 or (16.5 < beat < 18):
            continue
        kick(swung(beat) + (0 if b == 0 else rng.uniform(-.006, .003)), .97 if b % 1 == 0 else .74)
    for b in [1, 3]:
        beat = base + b
        if beat >= 77 or beat == 17:
            continue
        snare(beat * BEAT + .025 + rng.uniform(-.004, .006),
              .57 if 12 <= beat < 18 else (.66 if beat < 8 else .79), rim=bar % 3 == 1)
    for b in [.75, 2.75] if bar % 2 == 0 else [1.75, 3.5]:
        beat = base + b
        if beat < 77 and not 12 <= beat < 18:
            snare(swung(beat) + .019, .13 + rng.uniform(0, .13), ghost=True)
    for half in range(8):
        beat = base + half / 2
        if beat >= 77.5:
            continue
        quiet = .69 if 12 <= beat < 18 else 1.0
        length = .034 if half % 2 == 0 else (.084 if half in (3, 7) else .043)
        if beat < 12:
            chip_percussion(swung(beat) + .006, .53 if half % 2 else .72)
        hat(swung(beat) + rng.uniform(-.004, .007), quiet * (.46 if half % 2 == 0 else .32),
            length, -.39 + .12 * (half % 2), beat < 18)
        if 42 <= beat < 77 and half in (0, 3, 4, 7):
            ride(swung(beat) + .011, .57 if half in (0, 4) else .45, bell=half == 0 and bar % 2 == 0)
    if base < 77:
        brush(swung(base + 1.5), .43 if base < 18 else .61, .24, -.30)
    if 36 < base < 75:
        brush(swung(base + 3.5), .52, .26, -.37)

# The tiny console calls Eb–Bb–Gb. The same rhythm gradually changes hands.
for beat, midi, length, amp in [(0, 63, .38, .95), (.5, 70, .26, .83), (1, 66, .90, .96),
                                 (3, 65, .34, .55), (3.5, 63, .72, .62), (5, 58, .36, .50),
                                 (6, 63, .39, .70), (6.5, 70, .29, .69), (7, 66, 1.05, .72),
                                 (8.75, 65, .34, .46), (9.5, 63, .53, .51), (10.5, 60, .53, .47)]:
    chip(swung(beat), midi, length * BEAT, amp, -.17 if beat < 6 else .16)
    if beat >= 6:
        vibes(swung(beat) + .014, midi + (12 if beat < 8 else 0), length * BEAT, amp * .77, .36)
for beat, midi, held, velocity in [(12, 75, .42, .94), (12.5, 82, .35, .74), (13, 78, 1.22, .84),
                                   (15, 72, .58, .63), (16, 71, .51, .58), (16.5, 68, .39, .55)]:
    vibes(swung(beat), midi, held * BEAT, velocity)

# Harbor solo: phrases are breathed, sometimes behind the snare, with short horn answers.
harbor = [
    (18, 70, .53), (18.75, 73, .32), (19.5, 75, .65), (20.5, 77, .31), (21, 78, .79),
    (22.5, 77, .31), (23, 73, .67),
    (25, 72, .43), (25.5, 73, .32), (26, 75, .58), (27, 77, .78), (28.5, 75, .65),
    (30.5, 77, .59), (31.5, 80, .36), (32, 82, .70), (33, 80, .37), (33.5, 77, .65),
    (34.5, 75, .35), (35, 72, .71),
    (36.5, 71, .40), (37, 75, .51), (38, 77, .65), (39.5, 78, .46), (40, 74, .57),
]
for i, (beat, note, length) in enumerate(harbor):
    rhodes_note(swung(beat) + .014, note, length * BEAT, .87 if i % 4 == 0 else .71, solo=True)
for beat, note, length in [(21.75, 66, .54), (22.5, 70, .47), (23, 68, .55),
                           (28, 66, .65), (29, 65, .61), (34, 68, .65), (35, 70, .65)]:
    horn(swung(beat) + .026, note, length * BEAT, .57, scoop=beat % 2 == 0)

# The electric piano carries the flight theme. Muted horn answers leave space between phrases.
flight = {
    42: [(0, 75, .69), (1, 82, .56), (1.75, 78, 1.46), (3.75, 77, .51), (4.5, 73, 1.05)],
    48: [(.5, 72, .56), (1.5, 75, .53), (2.25, 77, .44), (3, 80, 1.07), (4.75, 77, .77)],
    54: [(0, 78, .88), (1.5, 75, .58), (2.5, 71, .49), (3.5, 70, .64), (4.5, 73, .83)],
    60: [(0, 75, .65), (1, 82, .52), (1.75, 85, .83), (3, 82, .55), (4, 78, 1.17)],
    66: [(.5, 77, .53), (1.5, 75, .46), (2.25, 71, .42), (3, 74, 1.18), (4.75, 77, .65)],
    72: [(0, 78, 1.19), (1.75, 75, .71), (3, 70, 1.06), (4.5, 74, .66)],
}
for start, notes in flight.items():
    for i, (offset, midi, held) in enumerate(notes):
        vel = .85 if i == 0 else (.79 if held > .8 else .67)
        phrase_time = swung(start + offset)
        rhodes_note(phrase_time + .017, midi, held * BEAT, vel * .91, solo=True)
        if i in (0, len(notes) - 1):
            horn(phrase_time + .037, midi - 12, held * BEAT, vel * .44,
                 scoop=i == 0, fall=i == len(notes) - 1)
        if i == 0:
            vibes(phrase_time + .023, midi, held * BEAT * .68, vel * .42, .27)
for beat, midi, dur in [(45.5, 70, .3), (46, 73, .31), (46.5, 77, .47), (47.5, 78, .47),
                        (50.5, 68, .38), (51.5, 72, .45), (52.5, 75, .55),
                        (56.75, 70, .37), (57.5, 73, .33), (58, 77, .66), (59.5, 75, .32),
                        (64.5, 78, .44), (65, 77, .53), (70.5, 74, .37), (71, 77, .63),
                        (74.5, 77, .35), (75, 78, .47), (76.5, 74, .49)]:
    vibes(swung(beat) + .012, midi, dur * BEAT, .53 if midi < 75 else .63, .41)

# The cuts and three gates get distinct musical punctuation and a little stylus air.
for sec, midi, level in [(8, 75, .75), (12, 75, .91), (16, 77, .85), (20, 80, .91),
                         (24, 83, .93), (28, 85, 1.13), (36, 82, .80), (44, 83, .80), (48, 82, .94)]:
    cymbal_roll(sec, .60 if sec != 28 else 1.20, .65 if sec == 8 else 1.08)
    ride(sec, level, True)
    if sec in (12, 16, 20, 24, 28, 52):
        vibes(sec + .010, midi, .32, .59 * level, -.19)
    if sec in (12, 20, 28, 36, 44, 52) and all(abs(sec - k) > .026 for k in kick_times):
        kick(sec, .91 if sec == 28 else .80)
for sec in (12, 28, 48):
    for ahead, v in [(.32, .25), (.18, .34), (.085, .48)]:
        snare(sec - ahead, v, ghost=True)
cymbal_roll(52, .69, .72)
kick(52, .94)
ride(52, .88, True)
for offset, midi, length, level in [(0, 75, .49, .88), (.5, 82, .37, .74),
                                    (1, 78, .80, .87), (2.5, 75, .98, .67)]:
    sec = 52 + swung(offset)
    vibes(sec, midi, length * BEAT, level, .18)
    if offset < 1.1:
        chip(sec + .009, midi - 12, length * BEAT, level * .43, -.30)

# Quiet, continuous room and record texture, with a few independently placed needle pops.
t = clock(SECONDS)
for side in range(2):
    floor = .010 * noise(t, 410, 6300) + .005 * noise(t, 58, 290)
    floor *= .83 + .17 * np.sin(TAU * .54 * t + side + .13 * np.sin(t))
    accents[:, side] += floor.astype(np.float32)
for sec in rng.uniform(.08, 54.2, 160):
    p = clock(.011)
    tick = noise(p, 550, 7800) * np.exp(-p / rng.uniform(.0008, .0022))
    put(accents, sec, tick, rng.uniform(.011, .037), rng.uniform(-.79, .79))
# Soft opening stylus contact and a short room intake just before the 3D downbeat.
for sec, amp in [(0, .30), (.043, .13), (.118, .075)]:
    p = clock(.08)
    pop = noise(p, 90, 4900) * np.exp(-p / .010)
    put(accents, sec, pop, amp, -.33, room=.09)

wet = np.zeros((N, 2), np.float32)
for send, decay, pre_delay, lo, hi, amount in [
        (room_in, .093, .012, 230, 5900, .43),
        (plate_in, .31, .032, 400, 6900, .53)]:
    for side in range(2):
        t = clock(decay * 7)
        imp = noise(t, lo, hi) * np.exp(-t / decay)
        imp[:round((pre_delay + side * .0029) * RATE)] = 0
        imp *= amount / np.sqrt(np.sum(imp ** 2))
        for delay, gain in [(.020, .068), (.038, -.054), (.061, .045), (.096, .034)]:
            imp[round((pre_delay + delay + side * .0033) * RATE)] += gain
        wet[:, side] += signal.oaconvolve(send, imp, mode="full")[:N].astype(np.float32)

pump = np.ones(N, np.float32)
t = clock(.21)
gain = 1 - .18 * np.exp(-t / .070) * np.minimum(1, t / .004)
for sec in kick_times:
    i = round(sec * RATE)
    n = min(len(gain), N - i)
    pump[i:i+n] = np.minimum(pump[i:i+n], gain[:n])
# Round the cymbals and keep the opening console and timed transition hits articulate.
drum_tone = signal.butter(1, 5700, "lowpass", fs=RATE, output="sos")
soft_kit = signal.sosfilt(drum_tone, kit, axis=0)
mix = .86 * soft_kit + 1.09 * upright * (.50 + .50 * pump[:, None])
mix += 1.10 * combo * (.78 + .22 * pump[:, None]) + .86 * accents + .93 * wet
mix = signal.sosfilt(signal.butter(2, 26, "highpass", fs=RATE, output="sos"), mix, axis=0)
mix = np.tanh(1.1 * mix)
mix *= .704 / np.max(np.abs(mix))
mix[:round(.004 * RATE)] *= np.linspace(0, 1, round(.004 * RATE))[:, None]
mix[-round(.85 * RATE):] *= np.linspace(1, 0, round(.85 * RATE))[:, None]

destination = Path(__file__).resolve().parents[1] / "Audio" / "SignalRun.ogg"
destination.parent.mkdir(parents=True, exist_ok=True)
temp = destination.with_name("SignalRun.new.ogg")
subprocess.run(
    ["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "2",
     "-i", "pipe:0", "-c:a", "vorbis", "-strict", "experimental", "-q:a", "8", str(temp)],
    input=mix.astype("<f4", copy=False).tobytes(), check=True,
)
temp.replace(destination)
print(f"{destination}  {N / RATE:.3f} s  {RATE} Hz  stereo")
