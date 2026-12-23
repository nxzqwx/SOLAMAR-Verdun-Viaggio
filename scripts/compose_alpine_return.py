"""The Long Way Back. Original 6/8 cue for the post-chapel switchback.
Run from project root with NumPy and ffmpeg. The last 16 bars loop from 28.8 s.
"""
import subprocess
import numpy as np

SR = 24000
BEAT = .4
BAR = 6 * BEAT
mix = np.zeros((round(29 * BAR * SR), 2))


def play(start, midi, duration, level, pan, kind):
    t = np.arange(round(duration * SR)) / SR
    phase = 2*np.pi*440*2**((midi-69)/12)*t
    if kind == "felt":
        # The opening theme's slightly inharmonic keys, damped like felt piano.
        tone = (np.sin(phase + .3*np.exp(-3*t)*np.sin(2.007*phase))
                + .42*np.sin(phase*1.0018) + .28*np.sin(2.005*phase)*np.exp(-1.6*t)
                + .16*np.sin(3.017*phase)*np.exp(-3*t) + .08*np.sin(5.04*phase)*np.exp(-6*t))
        env = (1-np.exp(-105*t))*np.exp(-1.17*t)*np.minimum(1,(duration-t)/.3)
    elif kind == "bow":
        vib = .14*np.sin(2*np.pi*4.65*t)*np.minimum(t,1)
        p = phase + vib + .28*np.sin(3.8*t)
        tone = sum(np.sin(h*p + .12*h)/(h**1.65) for h in range(1,8))
        tone += .46*np.sin(phase*.997 - vib) + .27*np.sin(phase*1.004)
        env = np.sin(np.pi*t/duration)**1.25
    else:
        tone = np.sin(phase + .12*np.exp(-16*t)) + .33*np.sin(2*phase)
        env = (1-np.exp(-45*t))*np.exp(-5*t)*np.minimum(1,(duration-t)/.15)
    i = round(start*SR)
    n = min(len(t),len(mix)-i)
    mix[i:i+n] += (level*env[:n]*tone[:n])[:,None]*np.sqrt([.5-.5*pan,.5+.5*pan])


# D minor, descending bass. The A-E-D figure recalls the gondola.
harmony = [
    (38,53,57,64), (36,52,55,60), (34,53,57,62), (33,52,57,60),
    (31,50,53,58), (34,53,57,60), (36,52,55,62), (33,52,56,62),
    (38,53,57,64), (41,53,57,60), (34,50,53,57), (36,52,55,60),
    (31,50,53,58), (34,50,57,60), (33,52,57,62), (33,52,56,61),
]
melody = [
    [(0,69),(2.5,76),(4,74)], [(1,72),(4.5,67)], [(0,69),(3,65)], [(1,64),(3,60)],
    [(0,62),(3,65),(5,67)], [(0,69),(4,72)], [(1,67),(3,64)], [(0,62),(4,61)],
    [(0,74),(3,76),(4,77)], [(0,81),(4,79)], [(0,77),(2,76),(3,74)], [(1,72),(4,67)],
    [(0,70),(3,69),(5,65)], [(0,62),(3,65)], [(0,64),(3,62)], [(2,61),(5,64)],
]
for bar in range(29):
    k = (bar-8) % 16 if bar >= 8 else bar
    at = bar*BAR
    bass, low, mid, high = harmony[k]
    rise = min(1, bar/8)
    for beat, pitch in melody[k]:
        play(at+.08+beat*BEAT, pitch, 3.9, .18+.04*rise, -.17, "felt")
    for j, pitch in enumerate([bass,low,mid,high]):
        play(at+.035*j, pitch, 3.48, (.048+.109*rise)*[1.4,.74,.58,.5][j],
             [0,-.55,.59,.22][j], "bow")
    if bar >= 2:
        for j, pitch in enumerate([low,mid,high,mid,low,mid]):
            if bar < 5 and j % 2:
                continue
            play(at+BEAT*j+.024*(j%3), pitch, 1.65, (.043+.037*rise)*(1 if j%3==0 else .7), .39, "felt")
    if bar >= 4:
        for beat, weight in [(0,1),(3,.7),(5,.38)]:
            play(at+beat*BEAT,bass,.76,.19*rise*weight,0,"pulse")
    if bar >= 6:
        play(at+.14, [65,64,62,60,58,60,64,64,65,69,69,67,65,62,62,61][k],
             3.31,.088*rise,-.31,"bow")

# Short early reflections and diffuse stereo tails. Four repeated bars before
# the loop point let the entire decay match across the splice.
dry = mix.copy()
for i in range(1,43):
    delay = round(SR*(.026*i+.00096*i*i))
    mix[delay:] += dry[:-delay,::(-1 if i%2 else 1)] * (.093*np.exp(-i*.079))
mix = np.tanh(mix*1.28)*.83
assert np.max(np.abs(mix[round(12*BAR*SR):round(12*BAR*SR)+500] -
                     mix[round(28*BAR*SR):round(28*BAR*SR)+500])) < 1e-5
mix = mix[:round(28*BAR*SR)]
for a,b in [(0,5),(5,12),(12,19),(19,29),(29,67)]:
    print(a,b,round(10*np.log10(np.mean(mix[a*SR:b*SR]**2)),1),"dBFS")
subprocess.run(["ffmpeg","-v","error","-y","-f","s16le","-ar",str(SR),"-ac","2","-i","-",
                "-c:a","libvorbis","-q:a","6","-metadata","title=The Long Way Back",
                "assets/audio/ost_alpine_return.ogg"],input=(mix*32767).astype("<i2").tobytes(),check=True)

