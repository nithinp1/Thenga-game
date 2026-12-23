"""Bake THENGA's original Malayalam damage shout using the offline voice model.
Use the same local model and Python packages listed in make_reactions.py.
"""

import argparse
from pathlib import Path

import numpy as np
from piper_tts import PiperVoice, SynthesisConfig
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

OUTPUT = Path(__file__).resolve().parents[1] / "game/audio/damage.wav"
PHRASE = "പന്ന പൊലയാടി മോനേ!"
SPEAKER = 31


def shape(raw, rate):
    """A quick rise, a punch on the last word, then a short courtyard echo."""
    def filter_band(sound, low, high):
        band = butter(2, [low, high], btype="bandpass", fs=rate, output="sos")
        return sosfilt(band, sound)

    active = np.flatnonzero(abs(raw) > 0.006)
    raw = raw[max(0, active[0] - 220):active[-1] + 360]
    t = np.linspace(0, 1, len(raw))
    # Punch the vowels a little harder and stretch the final cry.
    speed = np.interp(t, [0, .12, .28, .52, .69, .83, 1],
                      [1.07, 1.16, 1.11, 1.16, 1.21, 1.04, .79])
    sound = np.interp(np.arange(len(raw)), np.cumsum(1 / speed), raw, right=0)
    sound = filter_band(sound, 87, 7700)
    sound += .53 * filter_band(sound, 1050, 3950)
    # A little clipped, as though someone shouted too close to a cheap mic.
    sound = np.tanh(sound * (.285 / max(1e-5, np.std(sound))))
    sound *= np.interp(t, [0, .1, .32, .65, .9, 1], [.86, 1, .86, 1.08, .98, .9])
    sound[:75] *= np.linspace(0, 1, 75)
    sound[-330:] *= np.linspace(1, 0, 330)
    output = np.zeros(len(sound) + int(rate * .32))
    for delay, gain in [(.083, 1), (.097, .115), (.142, .135), (.205, .072)]:
        start = int(rate * delay)
        output[start:start + len(sound)] += gain * sound
    last = np.flatnonzero(abs(output) > .001)[-1] + int(.04 * rate)
    output = output[:last]
    return np.round(output * (29000 / max(abs(output)))).astype("<i2")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model", type=Path)
    args = parser.parse_args()
    voice = PiperVoice.load(str(args.model))
    config = SynthesisConfig(speaker_id=SPEAKER, length_scale=1.04,
                             noise_scale=.63, noise_w_scale=.38)
    sound = np.concatenate([c.audio_float_array for c in voice.synthesize(PHRASE, config)])
    rate = voice.config.sample_rate
    pcm = shape(sound, rate)
    wavfile.write(OUTPUT, rate, pcm)
    print(f"{OUTPUT.name}  {len(pcm) / rate:.2f} seconds")


if __name__ == "__main__":
    main()
