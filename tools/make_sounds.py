"""Regenerate THENGA's original sound effects with Python, NumPy and SciPy.
The exported game only needs the resulting WAV files.
"""
from pathlib import Path
import wave
import numpy as np
from scipy.signal import butter, sosfilt

folder = Path(__file__).resolve().parents[1] / 'game/audio'
sr = 24000
rng = np.random.default_rng(774)
pi = np.pi

def time(seconds):
    return np.arange(round(seconds * sr)) / sr

def noise(t, lo, hi):
    signal = rng.standard_normal(t.shape)
    out = sosfilt(butter(2, [lo, hi], fs=sr, btype='band', output='sos'), signal)
    return out / np.std(out)

def oscillator(f):
    return np.sin(np.cumsum(f) * (2*pi/sr))

def write(name, s):
    ramp = np.minimum(1.,np.arange(len(s))/(0.004*sr))
    wave_data = 0.88*s*ramp*ramp[::-1]/max(0.01, np.max(abs(s)))
    with wave.open(str(folder/(name+'.wav')), 'wb') as w:
        w.setparams((1,2,sr,0,'NONE','NONE'))
        w.writeframes(np.int16(np.clip(wave_data,-1,1)*32760).tobytes())

def tap(t, f, speed):
    return (np.sin(2*pi*t*f) + 0.65*np.sin(2*pi*t*f*1.59)+0.45*noise(t,130,980))*np.exp(-speed*t)

t = time(.36)
scrape = noise(t, 400, 3600)*np.exp(-((t-.065)*25)**2)
write('step',tap(t,135,21)+scrape*.26)
write('grip',tap(t,98,15)+0.66*scrape+0.2*noise(t,900,2100)*np.exp(-13*t))
write('swing',noise(t,190,1700)*np.exp(-((t-.135)*17)**2))
write('cut',2.5*tap(t,280,25) + 2*noise(t,950,6900)*np.exp(-53*t) + 0.42*noise(t,1800,4400)*np.exp(-8*t)+0.43*np.sin(2*pi*1580*t)*np.exp(-14*t))
t = time(.82)
write('slip',0.27*oscillator(500-404*t+np.sin(t*60)*20)*np.exp(-2.8*t)+noise(t,280,2230)*(0.4+np.sin(51*t)**2)*np.exp(-3.95*t))
write('rustle',noise(t,900,6300)*(0.4+np.sin(33*t)**2)*np.exp(-5*t)+tap(t,80,11))
write('thud',tap(t,66,11)+tap(t,112,22)*0.62+noise(t,260,630)*np.exp(-7*t))
t = time(2)
write('bees',sum(oscillator(h*(f+8*np.sin(2*pi*4*t)+5*np.sin(2*pi*t)))/h for f in [181,223] for h in range(1,5)))

def melody(name,notes):
    out = np.zeros(len(time(1.2+.106*len(notes))))
    for k,f in enumerate(notes):
        t = time(1.13)
        i = round(sr*k*.106)
        note = (np.sin(2*pi*t*f)+0.42*np.sin(2*pi*t*f*2.001)+0.185*np.sin(2*pi*t*f*3.011))
        out[i:i+len(t)] += note*(1-np.exp(-250*t))*np.exp(-5.6*t)
    write(name,out)

melody('ready',[554,830])
melody('win',[440,554,659,830,988,1108])
t = time(22)
wind = (0.65+0.25*np.sin(t*2.1)+0.18*np.sin(t*0.81))
out = (noise(t,60,380)*0.32+noise(t,620,3000)*0.13)*wind
out += noise(t,5210,6300)*(0.041+0.034*np.cos(t*38))*(1+0.6*np.sin(t*1.42))
for start in [1.15,4.83,8.2,8.99,14.7,18.6]:
    f = rng.uniform(1480,2680)
    for j in range(rng.integers(2,5)):
        tt = time(rng.uniform(0.10,0.21))
        i = int(sr*(start+j*0.222))
        envelope = np.sin(np.linspace(0,pi,len(tt)))**1.6
        tone = oscillator(f*(1+0.19*np.sin(26*tt)+0.025*np.sin(120*tt)-0.032*j))
        out[i:i+len(tt)] += tone*envelope*rng.uniform(0.12,0.38)
write('yard',out)

# Coconut fibre, the hollow shell and a few neighbourhood reactions.
t = time(.48)
write('pluck', tap(t, 395, 23)+.63*noise(t,2300,5700)*np.exp(-23*t) + .83*oscillator(680-390*t)*np.exp(-14*t))
write('toss', noise(t,130,2400)*np.exp(-((t-.082)*17)**2))
write('knock', tap(t,170,19)+.64*oscillator(450*np.exp(-11*t))*np.exp(-10*t)+.47*noise(t,190,360)*np.exp(-18*t))
melody('basket',[659,880,1108])
t = time(1.15)
write('clang', sum(np.sin(2*pi*t*f)*np.exp(-6*t) for f in [366,601,1104,1618,2102]) + 1.2*noise(t,1600,4400)*np.exp(-31*t))
glass = noise(t,2600,8750)*np.exp(-13*t)
for k in range(23):
    shift = max(0.,rng.normal(.24,.143))
    tt = np.maximum(t-shift,0)
    glass += .49*np.sin(2*pi*rng.uniform(2100,6800)*tt)*np.exp(-rng.uniform(12,31)*tt)
write('glass',glass)
write('whistle', oscillator(1280+630*np.sin(t*pi*1.9)+220*np.sin(t*13))*np.exp(-((t-.23)*7)**2))
write('cluck', sum(oscillator(420+56*np.sin(44*t+phase))*np.exp(-((t-.17*phase-.08)*21)**2) for phase in range(4)))
# Wordless cartoon exclamations. The dialogue is captioned on screen.
for hot,clip in [(True,'yelp'),(False,'hmm')]:
    freq = (216+145*np.sin(t*6.2)+17*np.sin(t*39)) if hot else (176+27*np.sin(t*8.8)+7*np.sin(t*33))
    formant = sum(oscillator(freq*k)*(1.0/(1+.38*k)) for k in [1,2,3,4,5])
    env = np.exp(-((t-.137)*9)**2) + .81*np.exp(-((t-.47)*6)**2)
    write(clip,formant*env)

# Each follow-up ground impact uses a short, quieter shell sound.
rng = np.random.default_rng(369)
t = time(0.19)
write('rebound', tap(t,133,33)+0.49*tap(t,232,46)+0.28*noise(t,1100,3800)*np.exp(-63*t))
t = time(0.38)
alarm = sum(oscillator(1990+384*np.sin(t*42)+133*np.sin(t*121))*np.exp(-((t-peak)*31)**2)
            for peak in (0.074,0.196,0.277))
write('squirrel',alarm+0.079*noise(t,1120,4550))
t = time(2.33)
gust = noise(t,102,570)+0.23*noise(t,690,3540)
write('gust',gust*np.sin(pi*t/2.33)**1.7*(0.7+0.25*np.sin(10*t)))
t = time(8)
shower = 0.68*noise(t,700,8250)+0.4*noise(t,280,1190)
for start in rng.uniform(0,7.9,450):
    i = round(start*sr)
    tt = time(0.072)
    shower[i:i+len(tt)] += 2.4*tap(tt,rng.uniform(720,2500),72)
write('monsoon',shower)
