"""Render Ember Run's original adaptive score, ambience and foley to Vorbis.

Requires NumPy and SoundFile. Music and sci-fi effects use
original voices and arrangement. Two CC0 field recordings support the rain and
fan layers, with provenance in AudioSources/CREDITS.md.
"""
from pathlib import Path
import argparse
import math

import numpy as np
import soundfile as sf

from production_paths import GAME_DIR, PRODUCTION_DIR

OUT = GAME_DIR / "Audio" / "Soundscape"
SR = 48000
BPM = 132
BEAT = 60.0 / BPM
TAU = 2 * np.pi
RNG = np.random.default_rng(190124)


def time(duration):
    return np.arange(round(duration * SR)) / SR


def hz(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def sin(t, f, phase=0):
    return np.sin(TAU * f * t + phase)


def sweep(t, start, end):
    return np.sin(TAU * (start * t + (end - start) * .5 * t**2 / (t[-1] or 1)))


def noise(t, low, high, color=0, rng=RNG):
    """Band-limited, periodic noise with optional tilt per frequency decade."""
    s = np.fft.rfft(rng.standard_normal(t.size))
    freq = np.fft.rfftfreq(t.size, d=1/SR)
    gain = 1 / np.sqrt(1 + (low / np.maximum(1, freq))**12)
    gain /= np.sqrt(1 + (freq / high)**12)
    gain *= np.maximum(1, freq / max(low, 80))**color
    s *= gain
    s[0] = 0
    voice = np.fft.irfft(s, n=t.size)
    return voice / max(1e-8, np.std(voice))


def env(t, attack, decay, release=.09):
    on = np.clip(t / attack, 0, 1)
    off = np.clip((t[-1] - t) / release, 0, 1)
    return np.sin(on * np.pi/2)**2 * off**2 * np.exp(-t / decay)


def stereo(left, right, width=.8):
    mid = (left + right) * .5
    side = (left - right) * .5 * width
    return np.column_stack((mid+side, mid-side))


def master(s, peak):
    s = np.tanh(s * 1.2)
    return s * peak / np.max(np.abs(s))


def save(name, s):
    sf.write(OUT / (name + ".ogg"), s, SR, format="OGG", subtype="VORBIS")


def reverb(s, amount):
    """Sparse, differently timed early reflections and a decorrelated tail."""
    wet = np.zeros_like(s)
    for i in range(32):
        offset = .032 + .013 * i + RNG.uniform(0, .021)
        k = round(offset * SR)
        wet += ((-1)**i * math.exp(-offset * 6.8) *
                np.roll(s if i%2 else s[:,::-1], k, axis=0))
    return s + wet * amount


def bowed(t, midi, spread, vibrato=1):
    f = hz(midi) * (1+spread)
    drift = .5 * sin(t, .28+abs(spread)*40, spread*51) + .18 * sin(t, 4.45, spread*80)*vibrato
    phase = TAU*f*t + drift
    body = np.zeros_like(t)
    for k in range(1, 19):
        formant = .69 + .35*np.exp(-((f*k - 990)/370)**2) + .44*np.exp(-((f*k - 2480)/450)**2)
        bow = 0.7 + 0.3*sin(t, .44 + .07*k, .4*k + 300*spread)
        body += formant * bow * np.sin(k*phase + spread*k*24) / k**1.37
    return body


def pluck(t, midi):
    f = hz(midi)
    mod = sin(t, f*2.001) * 1.65 * np.exp(-t*7)
    crystal = sin(t, f, mod) + .25*sin(t, f*3.005)*np.exp(-t*10)
    transient = noise(t, 750, 4400) * np.exp(-t*105) * .075
    return (crystal + transient) * env(t, .011, .24)


def bass(t, midi):
    f = hz(midi)
    phase = TAU*f*t + .25*sin(t, 8)
    voice = .59*np.sin(phase)
    for k in range(2, 13):
        cutoff = np.exp(-k / (2.3 + 6*np.exp(-t*7)))
        voice += cutoff * np.sin(k*phase + k*.02*sin(t, 9.0)) / k**.84
    return np.tanh(voice * 1.43) * env(t, .027, .34, .081)


def bent_brass(t,midi):
    f = hz(midi)
    instability = .27 * sin(t, 4.1) + 3.3*(1-np.exp(-t*8))
    bright = .38 + .48 * np.clip(t / .6, 0, 1)
    return env(t,.104,2.5,.16) * (
        .48*sin(t,f,instability)+.51*sin(t, f*2,instability*.8)*bright
        + .24*sin(t,f*3,instability*2)*bright + .05*noise(t,250,1600))


def drums():
    t = time(.44)
    kick = (.92 * np.sin(TAU*(45*t + 3.4*(1-np.exp(-t*43)))) * env(t,.003,.11)
            + .16 * noise(t, 1050, 2700) * env(t,.003,.023))
    t = time(.82)
    tom = (.68 * np.sin(TAU*(53*t + 2.2*(1-np.exp(-t*23)))) +
           .26 * sin(t, 143) * np.exp(-t*6) + .33*noise(t,45,200)*np.exp(-t*4)) * env(t,.007,.24)
    t = time(.48)
    snare = (.54 * noise(t, 1250, 8600) * np.exp(-t*13) +
             .32 * noise(t, 340, 1980) * np.exp(-t*22) +
             .36*sin(t, 174)*np.exp(-t*31)) * env(t,.003,.24)
    t = time(.22)
    hat = noise(t, 5750, 14500) * env(t,.002,.053)
    t = time(1.55)
    slam = (noise(t,45,330)*.52 + noise(t,910,3250)*np.exp(-t*8)*.23 +
            sweep(t, 63, 19)*.52) * env(t,.012,.31,.18)
    return kick, tom, snare, hat, slam


def score():
    # Eight bars share a common grid across all layers. Tails wrap around
    # the loop and the traversal controls the balance between layers.
    bars = 8
    sample_count = round(bars*4*BEAT*SR)
    main, tunnel, reactor, title = [np.zeros((sample_count,2)) for _ in range(4)]

    def put(dest, voice, beat, gain, pan=0):
        offset = round(beat*BEAT*SR)
        indices = (offset + np.arange(voice.size)) % sample_count
        angle = (pan+1)*np.pi/4
        dest[indices,0] += voice*(gain*np.cos(angle))
        dest[indices,1] += voice*(gain*np.sin(angle))

    kick,tom,snare,hat,slam = drums()
    # D minor, Bb major, G minor, C suspended. Held F and A keep the storm
    # motif suspended while the bass and close percussion build underneath.
    roots = [38,38,34,34,31,31,36,36]
    voicings = [(50,57,65,69), (50,60,64,69), (46,57,62,65), (46,53,60,65),
                (43,53,57,62), (43,50,60,65), (48,55,62,65), (48,55,60,67)]
    motif = [
        [(0.00,74,1.15), (1.50,77,.37), (2.00,81,.59), (3.00,79,.73)],
        [(0.00,76,.61), (.75,77,.52), (1.75,74,1.65)],
        [(0.25,74,1.11), (1.75,77,.45), (2.75,81,.86)],
        [(0.00,79,.72), (1.25,77,.60), (2.25,72,1.16)],
        [(0.00,70,.68), (1.00,74,1.14), (2.50,77,1.08)],
        [(0.00,81,.63), (1.00,79,.62), (2.00,74,1.54)],
        [(0.25,79,.91), (1.50,84,.65), (2.50,81,.73)],
        [(0.00,79,.67), (1.00,76,.72), (2.50,74,1.07)]
    ]
    for bar, harmony in enumerate(voicings):
        tick = bar*4
        t = time(2.65)
        for voice, midi in enumerate(harmony):
            pad = (.44*bowed(t,midi,-.0037) + .40*bowed(t,midi,.0029) +
                   .11*sin(t,hz(midi-12), .2*sin(t,.58))) * env(t,.52,3.7,.66)
            pan = (voice-1.5)*.49
            put(main,pad,tick-.5,.099,pan)
            put(title,pad,tick-.62,.145,pan)
        for pos, midi, beats in motif[bar]:
            t = time(beats*BEAT+.27)
            wav = pluck(t,midi)
            put(tunnel,wav,tick+pos,.214,.32)
            put(main,wav,tick+pos,.042,-.23)
            put(tunnel,wav,tick+pos+.75,.074,-.6)
            voice = (.57 * bowed(t,midi,.0008) + .29*bowed(t,midi,-.0027)) * env(t,.064,.95,.24)
            put(title,voice,tick+pos+.08,.115,.14)
            put(title,pluck(t,midi-12),tick+pos,.106,-.34)
            put(reactor,bent_brass(t,midi-12),tick+pos,.18,.16)
            put(reactor,voice,tick+pos,.072,-.42)
        for index, offset in enumerate([0,.75,1.5,2,2.75,3.5]):
            pitch = (roots[bar] if index!=5 else roots[(bar+1)%8]+(0 if bar%2 else 7))
            put(main,bass(time(.38),pitch),tick+offset,.23)
        for offset in ((0,1.5,2.75) if bar%2 == 0 else (0,1.75,2.5,3.5)):
            put(main,kick,tick+offset,.275)
        for offset in (1.0,3.0):
            put(main,snare,tick+offset,.155,-.06)
            put(tunnel,snare,tick+offset+.75,.063,.54)
        for eighth in range(8):
            put(main,hat,tick+eighth*.5,.027 if eighth%2==0 else .052,(-1)**eighth*.45)
        for offset, gain, pan in ((0,.29,0),(1.5,.12,-.61),(2.75,.16,.4),(3.75,.07,-.4)):
            put(reactor,tom,tick+offset,gain,pan)
        if bar%2 == 0:
            put(reactor,slam,tick,.23)
        if bar == 7:
            for i, offset in enumerate((2.5,2.75,3,3.5,3.75)):
                put(reactor,tom,tick+offset,.11+i*.026,(i-2)*.3)

    # Keep the additive layers below transient headroom at full gain.
    stems = {
        "ScoreBed": master(reverb(main,.055),.46),
        "ScoreTunnel": master(reverb(tunnel,.092),.35),
        "ScoreSpillway": master(reverb(reactor,.060),.41),
        "Title": master(reverb(title,.125),.39)
    }
    for name,s in stems.items():
        save(name,s)
    return stems


def field_loop(name, start, duration, overlap, low, high):
    recording, source_rate = sf.read(PRODUCTION_DIR / "AudioSources" / name, always_2d=True)
    count = round(duration*SR)
    cross = round(overlap*SR)
    positions = start*source_rate + np.arange(count+cross)*source_rate/SR
    linear = np.arange(len(recording))
    loop = np.column_stack([np.interp(positions, linear, c) for c in recording.T])
    progress = np.linspace(0, np.pi/2, cross)[:,None]
    loop[:cross] = loop[count:count+cross]*np.cos(progress) + loop[:cross]*np.sin(progress)
    loop = loop[:count]
    frequency = np.fft.rfftfreq(count, 1/SR)
    gain = 1/np.sqrt(1+(low/np.maximum(frequency,1))**10+(frequency/high)**10)
    signal = np.fft.irfft(np.fft.rfft(loop,axis=0)*gain[:,None],axis=0,n=count)
    return signal / max(1e-8,np.std(signal))


def texture_loops():
    t = time(4)
    basic = sin(t,57) + .22*sin(t,114) + .15*sin(t,172,.22*sin(t,3))
    nacelle = (.43*basic + .12*sin(t,84.25,.42*sin(t,4)) + .15*noise(t,45,360))
    nacelle *= .81 + .10*sin(t,3.25)+.08*sin(t,6.5)
    save("DriveLow",master(nacelle,.56))
    blower = (.38*sin(t,129,.53*sin(t,8.0)) + .20*sin(t,253.25,1.1*sin(t,13)) +
              .12*sin(t,381.75,.45*sin(t,4.0)) + .27*noise(t,180,1620))
    blower *= .86 + .08*sin(t,5.25) + .062*sin(t,7)
    save("DriveHigh",master(blower,.47))
    gas = .32*noise(t,160,1750,-.25) + .093*noise(t,4100,9200)
    gas *= 1+.14*sin(t,2.5)+.18*sin(t,3.25,.5)
    save("Nozzle",master(gas,.53))

    t = time(7)
    wind = []
    for side in (0,1):
        air = .32*noise(t,62,540,-.38)+.10*noise(t,790,3900,-.29)
        speeds = .71+.13*sin(t,4/7,.7*side)+.12*sin(t,9/7,1.17)
        wind.append(air*speeds)
    save("Wind",master(stereo(*wind,.83),.48))
    rain = []
    for side in (0,1):
        wav = .095*noise(t,1800,11000,-.40)
        for i in range(250):
            drop_t = time(RNG.uniform(.012,.058))
            index = (RNG.integers(t.size)+np.arange(drop_t.size))%t.size
            f = RNG.uniform(1900,6200)
            drip = (.72*sin(drop_t,f)+.28*noise(drop_t,1450,9700))*env(drop_t,.002,.012)
            wav[index] += drip*RNG.uniform(.023,.106)
        rain.append(wav)
    rain_layer = np.tile(stereo(*rain,.89),(3,1))
    field_rain = field_loop("eRobb4-344460.mp3",5.0,21,.83,180,10700)
    save("Rain",master(.18*rain_layer + .31*field_rain,.50))

    t = time(5)
    vent = (.37*noise(t,95,275,-.23) + .14*noise(t,850,3380,-.24) + .12*sin(t,47,.4*sin(t,4.2)))
    save("Vent", master(vent*(.85+.13*sin(t,1.4)),.55))
    t = time(6)
    turbine = (.48*sin(t,42, .52*sin(t,2.5)) + .18*sin(t,84,.43*sin(t,6)) +
               .13*sin(t,156, .44*sin(t,11)) + .19*noise(t,49,480,-.15))
    save("Reactor",master(turbine*(.77+.15*sin(t,1.5)+.08*sin(t,2.5)),.61))
    t = time(4)
    relay = .25*sin(t,67) + .31*sin(t,134,.4*sin(t,6)) + .13*sin(t,204) + .20*noise(t,85,840)
    save("Relay",master(relay*(.74+.14*sin(t,2.75)+.09*sin(t,7)),.45))

    t = time(6)
    # Three separate acoustic signatures mark the spillway, ventilator bays
    # and steam relief valves on opposite sides of the tunnel.
    water = noise(t,72,420,-.38)*.51 + noise(t,606,2800,-.29)*.22
    water *= .74+.12*sin(t,5/6)+.09*sin(t,17/6,1.1)+.07*sin(t,29/6,.35)
    save("Water",master(water,.51))
    fan = .60*sin(t,34,.23*sin(t,3.5)) + .27*sin(t,68,.42*sin(t,3.5))
    fan += .14*sin(t,102,.44*sin(t,3.5)) + .25*noise(t,54,890,-.33)
    fan *= .83+.08*sin(t,4)+.05*sin(t,12.5,.68)
    field_fan = field_loop("Rvgerxini-518037.mp3",1.29,6,.94,38,2300).mean(axis=1)
    save("Fan",master(fan+.27*field_fan,.62))
    steam = noise(t,420,5800,-.24)*.51+noise(t,110,420,-.22)*.20
    steam *= .52 + .28*np.maximum(-.1,sin(t,.5)) + .11*sin(t,19/6,.16)
    save("Steam",master(steam,.55))


def foley():
    t = time(.96)
    engage = (sweep(t,128,546)*.24+noise(t,180,3600,-.4)*.26 + .19*sweep(t,57,137))
    engage *= env(t,.053,.34,.19) * (.79 + .21*sweep(t,19,8))
    save("Engage",master(engage,.68))
    t = time(1.1)
    charge = (.32*sweep(t,55,243)+.24*sweep(t,110,374)+.19*noise(t,400,3250))
    charge *= env(t,.24,.64,.23)*(.75+.25*sin(t,18.0))
    save("Launch",master(charge,.63))
    t = time(.68)
    skim = (noise(t,440,5600,-.20)*.29 + .22*sweep(t,1820,1150))*env(t,.062,.24)
    save("Skim",master(skim,.55))
    t = time(.55)
    gate = (.27*noise(t,410,2890) + .44*sweep(t,171,78)) * env(t,.11,.32)
    save("Pass",master(gate,.58))

    for i in range(3):
        t = time(1.24)
        head = (.67*noise(t,36,120,-.2)+.41*sweep(t,93-7*i,29)) * env(t,.007,.25,.18)
        metal = (.37*noise(t,500,3560,-.14)+.39*sweep(t,466+61*i,169)) * env(t,.006,.075)
        rattle = .21*noise(t,840,6800)*env(t,.017,.18)*np.maximum(0,sweep(t,43,19))**2
        save(f"Strike{i+1}",master(head+metal+rattle,.78))
        t = time(.93)
        sig = noise(t,280,2760)*env(t,.015,.13)*.14
        for step, midi in enumerate((77,81,86)):
            offset = round(step*.069*SR)
            sub_t = time(.58)
            voice = pluck(sub_t,midi+i*(step==1))*.47
            sig[offset:offset+voice.size] += voice
        save(f"Pickup{i+1}",master(sig,.63))

    t = time(4.2)
    thunder = (.63*noise(t,32,190,-.5) + .18*noise(t,161,644,-.36) +
               .12*sin(t,44,.83*sin(t,6))) * env(t,.33,1.17,.64)
    thunder *= .69+.22*sin(t,1.76,.5)+.09*sin(t,3.7,1.8)
    save("Thunder",master(thunder,.72))
    t = time(.25)
    tick = (.63*sin(t,739.99,.32*sin(t,110))+.22*sin(t,1174.66)) * env(t,.011,.069)
    save("Count",master(tick,.45))
    t = time(.75)
    go = (pluck(t,74)+.42*pluck(t,86)+.28*sweep(t,53,130)*env(t,.028,.22))
    save("Go",master(go,.66))

    for name, notes in (("Clear",[(0,50),(0,57),(.18,65),(.40,77),(.57,81),(.79,86)]),
                        ("Wreck",[(0,38),(0,50),(.20,48),(.41,44),(.58,38)])):
        duration = 3.6
        waveform = np.zeros((round(SR*duration),2))
        for i,(offset,pitch) in enumerate(notes):
            t = time(duration-offset)
            voice = ((.39*bowed(t,pitch,.0018)+.31*bowed(t,pitch,-.0026)) * env(t,.076,1.32,.51)
                     + .21*pluck(t,pitch+12))
            pan = (i % 3-1)*.42
            waveform[round(offset*SR):] += voice[:,None]*np.array([1+pan,1-pan])[None,:]
        punch_time = time(.72)
        waveform[:punch_time.size] += (sweep(punch_time,66,39)*env(punch_time,.014,.17)*.75)[:,None]
        save(name,master(reverb(waveform,.073),.67))



def drive_feedback():
    """Diegetic cockpit feedback is separate from scenery and the score."""
    rng = np.random.default_rng(55112)

    t = time(8)
    center = .37*noise(t,105,540,-.35,rng) + .16*noise(t,650,1900,-.22,rng)
    channels = []
    for side in (-1,1):
        hiss = .22*noise(t,1380,6200,-.37,rng)
        gust = 1 + .11*sin(t,1.25,side*.66) + .06*sin(t,2.125,side*.29)
        channels.append(center + gust*hiss)
    save("Slipstream",master(stereo(*channels,.72),.62))

    t = time(6)
    pulse = .85 + .08*sin(t,3.5,.24) + .065*sin(t,6.5,-.57)
    turbine = .41*sin(t,72.5,.42*sin(t,9.5)) + .16*sin(t,146,.42*sin(t,13.5))
    body = turbine + .29*noise(t,175,820,-.24,rng)
    jet = .31*noise(t,690,2900,-.18,rng) + .075*noise(t,3100,5700,-.41,rng)
    save("Afterburn",master(body + pulse*jet,.66))

    t = time(.46)
    release = (.47*noise(t,340,2550,-.25,rng)*env(t,.018,.096,.13)
               + .39*sweep(t,337,89)*env(t,.007,.095,.14)
               + .21*noise(t,1600,5100,-.18,rng)*env(t,.006,.043,.12))
    save("CompressorDown",master(release,.58))

    t = time(.68)
    # A short valve impact and counter-thrust vent replace a rubber skid cue.
    clack = (.47*noise(t,1040,3550,-.12,rng) + .24*sweep(t,1130,437))*env(t,.006,.037)
    thrust = (.52*noise(t,295,2860,-.16,rng) + .25*sweep(t,178,67))*env(t,.069,.17)
    body = .21*sweep(t,87,48)*env(t,.017,.14)
    save("AeroBrake",master(clack+thrust+body,.66))

    t = time(.34)
    lock = (.49*sin(t,587.33,.64*sin(t,109)) + .15*sin(t,1174.66))*env(t,.008,.064,.08)
    top_time = time(.28)
    top = .43*sin(top_time,880)*env(top_time,.011,.075,.07)
    lock[-top.size:] += top
    save("CoreLock",master(lock,.59))


def relief_station():
    """Mono actuator and water cues for a fixed station in world space."""
    rng = np.random.default_rng(176018)

    t = time(.68)
    arm = .21*sweep(t,128,248)*env(t,.03,.36,.18)
    arm += .11*noise(t,170,1250,-.32,rng)*env(t,.07,.24,.17)
    tick_time = time(.13)
    for i, offset in enumerate((0,.075,.147,.208,.259,.304)):
        signal = (.56*noise(tick_time,970,3800,-.22,rng)
                  + .26*sin(tick_time,1180+118*i)
                  + .16*sin(tick_time,2160+146*i))
        sample = signal*env(tick_time,.0027,.022,.042)
        start = round(offset*SR)
        arm[start:start+sample.size] += (.58+.068*i)*sample
    latch_time = time(.31)
    latch = (.55*sweep(latch_time,171,57) + .42*noise(latch_time,310,3150,-.18,rng))
    latch *= env(latch_time,.006,.075,.065)
    latch_index = round(.37*SR)
    arm[latch_index:latch_index+latch.size] += latch
    save("ReliefArm",master(arm,.79))

    t = time(4.5)
    # A dry ram contact leads the wider steam and water envelope.
    ram = (.56*sweep(t,73,28) + .34*noise(t,31,190,-.37,rng))*env(t,.009,.23)
    gate = (.40*noise(t,350,4800,-.20,rng) + .28*sweep(t,840,240))*env(t,.008,.096)
    vent = (.53*noise(t,740,4700,-.38,rng) + .24*noise(t,160,550,-.08,rng))*env(t,.065,.61)
    water = (.53*noise(t,47,325,-.32,rng) + .32*noise(t,260,1480,-.36,rng)
             + .12*noise(t,1560,5100,-.42,rng))
    water *= .82+.11*sin(t,.81,.14)+.09*sin(t,3.74,1.3)
    water *= env(t,.215,2.43,.70)
    early_echo = np.zeros_like(t)
    delay = round(.094*SR)
    early_echo[delay:] = gate[:-delay]*.35
    save("ReliefRelease",master(ram + gate + .77*vent + 1.02*water + early_echo,.74))


def preview(stems, path):
    # A compact audition follows the default normal/tunnel/spillway balance.
    t = time(42)
    length = len(stems["ScoreBed"])
    idx = np.arange(t.size)%length
    tunnel = np.clip((t-11)/2.1,0,1) * np.clip((28-t)/1.8,0,1)
    reactor = np.clip((t-25)/2.6,0,1)
    s = stems["ScoreBed"][idx]*.72 + stems["ScoreTunnel"][idx]*tunnel[:,None]*.79
    s += stems["ScoreSpillway"][idx]*reactor[:,None]*.84
    s *= (np.clip(t/.8,0,1) * np.clip((42-t)/1.8,0,1))[:,None]
    sf.write(path,master(s,.79),SR,format="OGG",subtype="VORBIS")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview", type=Path, help="Render an optional 42-second score audition to Vorbis")
    scope = parser.add_mutually_exclusive_group()
    scope.add_argument("--drive-feedback-only", action="store_true",
                       help="Rebuild only the cockpit driving cues")
    scope.add_argument("--relief-only", action="store_true",
                       help="Rebuild only the flood station cues")
    args = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    if (args.drive_feedback_only or args.relief_only) and args.preview:
        parser.error("--preview requires the full score render")
    if not args.relief_only:
        drive_feedback()
    if not args.drive_feedback_only:
        relief_station()
    if not args.drive_feedback_only and not args.relief_only:
        stems = score()
        texture_loops()
        foley()
        if args.preview:
            preview(stems,args.preview)
