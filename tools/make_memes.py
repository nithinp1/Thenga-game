"""THENGA's original reaction sounds. No samples, voice models or downloads."""
from pathlib import Path
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

OUT = Path(__file__).resolve().parents[1] / "game" / "audio"
RATE = 32000
rng = np.random.default_rng(38)
tau = np.pi * 2

def clock(duration):
    return np.arange(round(RATE * duration)) / RATE

def curve(t, *points):
    return np.interp(t, points[::2], points[1::2])

def pitch(f):
    return np.cumsum(f) * tau / RATE

def wind(t, low, high):
    filt = butter(2, [low, high], fs=RATE, output="sos", btype="bandpass")
    n = sosfilt(filt, rng.normal(size=len(t)))
    return n / (np.std(n) + 1e-6)

def room(x, damp=0.17):
    out = x.copy()
    for delay, amount in [(0.041,1), (0.094,0.63), (0.115,-0.44), (0.161,0.38), (0.206,0.31), (0.312,0.22)]:
        i = round(RATE * delay)
        out[i:] += x[:-i] * amount * damp
    return out

def write(name, x):
    ramp = np.minimum(1, clock(len(x)/RATE)*250)
    samples = np.tanh(x * (0.76 / (np.percentile(np.abs(x), 98.4) + 1e-6)))
    wavfile.write(OUT / (name + ".wav"), RATE,
                  (29200 * samples * ramp * ramp[::-1]).astype("<i2"))

def vowel(t, f, first, second, third, rasp):
    """Harmonic vocal source shaped by moving resonances, like a talking synth."""
    phase = pitch(f * (1 + 0.013*np.sin(t*76) + 0.025*wind(t, 2, 74)))
    signal = np.zeros_like(t)
    for h in range(1, 35):
        freq = f*h
        form = 0.035 + 0.49*np.exp(-freq/510)
        for centre, breadth, gain in [(first,157,1.1), (second,176,0.71), (third,202,0.37), (3700,330,0.073)]:
            form += gain * np.exp(-0.5*((freq-centre)/breadth)**2)
        signal += np.sin(h*phase + h*0.13)*form*(freq<12000)
    signal *= 1 + rasp*0.36*np.sin(phase*0.5)
    return signal + rasp*(0.21*wind(t,350,2800) + 0.08*wind(t,2300,6800))

# A sharp breath, a strained open "AA" and an absurd, descending tail.
t = clock(1.39)
f = curve(t, 0,138, .078,177, .139,334, .21,352, .44,293, .62,258, .80,207, .96,129, 1.38,117)
f += 8*np.sin(t*31) + 3*np.cos(53*t)
mouth = curve(t, 0,0, .077,0, .14,1, .69,.93, .99,.52)
shout = vowel(t, f, 370+519*mouth, 1070+295*mouth, 2580+123*mouth, 0.86)
shout = np.tanh(1.65*shout)*curve(t, 0,0, .057,0, .095,.42, .132,1, .49,.97, .72,.88, .93,.41, 1.04,0)
breath = wind(t, 1650,8900) * curve(t, 0,0,.028,.25,.075,.48,.121,.05,.15,0)
thump = 0.42*np.sin(pitch(61+132*np.exp(-24*t)))*np.exp(-6*t)
write("faaah", room(shout + breath + thump, 0.27))

# A short, bright, upward "wow" on a successful rescue.
t = clock(1.12)
f = curve(t, 0,235, .07,262, .22,451, .35,476, .56,402, .77,361)
jaw = curve(t, 0,0, .109,.02, .23,1, .46,.87, .62,.26, .78,0)
wow = vowel(t, f, 328+644*jaw, 811+881*jaw, 2840+386*jaw, 0.12)
write("wow", room(wow * curve(t, 0,0, .068,.48, .15,.96,.44,1,.64,.53,.75,0),0.23))

# A short bass drop, followed by a long room reflection.
t = clock(1.46)
drop = np.sin(pitch(43+220*np.exp(-39*t)+32*np.exp(-5*t)))*np.exp(-4.1*t)
drop += 0.49*np.sin(pitch(96+87*np.exp(-9*t)))*np.exp(-5*t)
drop += 0.42*wind(t,63,235)*np.exp(-4.3*t)+0.33*wind(t,430,2800)*np.exp(-28*t)
write("boom", room(np.tanh(drop*2.1),0.36))

t = clock(1.52)
pipe = np.zeros_like(t)
for hit, gain in [(0,1),(.169,.45),(.242,.25),(.364,.14)]:
    z = np.maximum(t-hit,0)
    for hz, fall in [(379,6.5),(583,3.8),(873,4.2),(1233,3.5),(1631,4.1),(2691,8),(4911,11)]:
        pipe += gain*np.sin(tau*hz*z)*np.exp(-z*fall)
    pipe += gain*(z>0)*wind(t,315,8500)*np.exp(-z*48)
write("pipe", room(pipe,0.21))

# Original three-note, very small violin.
t = clock(2.59)
tune = curve(t, 0,516,.13,587,.55,588,.69,523, .98,523, 1.16,441, 1.83,433, 2.25,367)
bow = np.sin(t*37)*(0.002+0.011*np.minimum(t*2,1))
v = pitch(tune*(1+bow))
fiddle = sum(np.sin(v*i) / i**1.11 for i in range(1,16)) + 0.05*wind(t,800,5900)
for cut in [.61,1.079]:
    fiddle *= 1-.77*np.exp(-((t-cut)/.031)**2)
write("violin",room(fiddle*curve(t,0,0,.13,.8,.41,.69,.87,.72,1.38,.85,1.96,.58,2.32,0),0.24))

t = clock(1.0)
splash = .075*wind(t,1200,7100)
for i in range(62):
    z = np.maximum(0,t-rng.uniform(0,0.8))
    hz = rng.uniform(387,1520)
    splash += np.sin(tau*hz*(z+3.0*z**2))*np.exp(-z*rng.uniform(24,65))*.43
write("pour", splash * curve(t, 0,0,.058,1,.79,.74,.98,0))
