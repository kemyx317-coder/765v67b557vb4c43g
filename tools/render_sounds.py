"""Render the UI sounds (assets/sounds/*.wav). Needs numpy.

One family: a soft fingertip tap on glass, all tuned to the same chord (D, A, E), so any two
sounds that overlap still fit together. Mono 16-bit WAV.

click   a button                 tick    slider steps, list choices
on/off  a switch, up or down     tab     changing tabs
open    the menu appears         close   the menu goes away
notice  a message arrives
"""

import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"
D5, A5, D6, E6, A6, D7 = 587.33, 880.0, 1174.66, 1318.51, 1760.0, 2349.32


def note(freq, length, decay, glass=0.3, attack=0.0015, drop=0.0):
    """One struck note: a pure body, two quick glassy overtones and an optional pitch drop."""
    t = np.arange(int(RATE * length)) / RATE
    phase = 2 * np.pi * freq * (t + drop * (1 - np.exp(-t * 260)) / 260)
    body = np.sin(phase) * np.exp(-t * decay)
    body += glass * np.sin(2.756 * phase) * np.exp(-t * decay * 2.6)
    body += glass * 0.35 * np.sin(5.404 * phase) * np.exp(-t * decay * 5)
    return body * np.minimum(1, t / attack)


def tap(length, cutoff, decay, seed=7):
    """The contact of a finger: a very short burst of softened noise."""
    count = int(RATE * length)
    noise = np.random.default_rng(seed).uniform(-1, 1, count)
    spectrum = np.fft.rfft(noise)
    freqs = np.fft.rfftfreq(count, 1 / RATE)
    spectrum *= 1 / (1 + (freqs / cutoff) ** 4) * (freqs / (freqs + 250))
    t = np.arange(count) / RATE
    burst = np.fft.irfft(spectrum, count) * np.exp(-t * decay) * np.minimum(1, t / 0.0006)
    return burst / np.abs(burst).max()


def thump(length, start, end, decay):
    """A round low knock whose pitch slides from start to end."""
    t = np.arange(int(RATE * length)) / RATE
    freq = end + (start - end) * np.exp(-t * 55)
    return np.sin(2 * np.pi * np.cumsum(freq) / RATE) * np.exp(-t * decay) * np.minimum(1, t / 0.004)


def brush(length, low, high, seed=11):
    """Soft air: noise between two pitches that swells and fades, with no hard edge."""
    count = int(RATE * length)
    spectrum = np.fft.rfft(np.random.default_rng(seed).normal(0, 1, count))
    freqs = np.fft.rfftfreq(count, 1 / RATE)
    spectrum *= 1 / (1 + (freqs / high) ** 6) * freqs**2 / (freqs**2 + low**2)
    shape = np.sin(np.pi * np.linspace(0, 1, count) ** 0.6) ** 2
    air = np.fft.irfft(spectrum, count) * shape
    return air / np.abs(air).max()


def mix(length, *layers):
    out = np.zeros(int(RATE * length))
    for start, gain, layer in layers:
        at = int(RATE * start)
        part = layer[: len(out) - at]
        out[at : at + len(part)] += gain * part
    return out


def room(sound, amount):
    """A few tiny early echoes: air around the sound without an audible reverb."""
    out = sound.copy()
    for delay, gain in ((0.0113, 0.5), (0.0191, 0.34), (0.0307, 0.22), (0.0433, 0.13)):
        at = int(RATE * delay)
        out[at:] += amount * gain * sound[:-at]
    return out


def save(name, sound, peak, air=0.0):
    sound = room(sound, air) if air else sound
    sound = sound / np.abs(sound).max() * peak
    tail = min(len(sound) // 4, int(RATE * 0.02))
    sound[-tail:] *= np.cos(np.linspace(0, np.pi / 2, tail)) ** 2  # never clicks off
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).round().astype("<i2").tobytes())


def main():
    save("click", mix(0.11, (0, 0.5, tap(0.03, 3800, 260)), (0, 0.8, note(D6, 0.11, 62, 0.22, drop=0.5))), 0.72, 0.35)
    save("tick", mix(0.05, (0, 0.35, tap(0.015, 6000, 420)), (0, 0.6, note(D7, 0.05, 130, 0.12))), 0.5)
    # tabs: a page brushing past with a round, low "pup" under it; no bell
    save("tab", mix(0.12, (0, 0.5, brush(0.085, 500, 1900)), (0.012, 0.55, thump(0.1, 230, 330, 42))), 0.5, 0.2)
    # switches: a soft key press you can feel, then two round notes that melt together
    low, high = note(D5, 0.2, 30, 0.05, 0.006), note(A5, 0.2, 24, 0.05, 0.009)
    press = mix(0.09, (0, 1, thump(0.09, 150, 105, 48)), (0, 0.16, tap(0.02, 1800, 260)))
    save("on", mix(0.24, (0, 0.75, press), (0.006, 0.42, low), (0.05, 0.5, high)), 0.6, 0.35)
    low, high = note(D5, 0.2, 27, 0.04, 0.009), note(A5, 0.2, 34, 0.04, 0.006)
    save("off", mix(0.22, (0, 0.75, press), (0.006, 0.34, high), (0.05, 0.46, low)), 0.52, 0.3)
    # the menu: a breath of air around two low, slow notes, rising to open and falling to close
    low, high = note(D5 / 2, 0.34, 13, 0.03, 0.022), note(A5 / 2, 0.3, 13, 0.03, 0.026)
    save("open", mix(0.36, (0, 0.16, brush(0.2, 300, 1300)), (0, 0.5, low), (0.055, 0.5, high)), 0.42, 0.4)
    low, high = note(D5 / 2, 0.24, 18, 0.03, 0.02), note(A5 / 2, 0.24, 22, 0.03, 0.016)
    save("close", mix(0.28, (0, 0.14, brush(0.16, 300, 1100)), (0, 0.42, high), (0.05, 0.5, low)), 0.36, 0.35)
    save("notice", mix(0.55, (0, 0.6, note(A6, 0.5, 15, 0.16, 0.003)), (0.09, 0.7, note(D7, 0.46, 12, 0.12, 0.003))), 0.5, 0.6)
    print("Rendered 8 sounds in assets/sounds")


if __name__ == "__main__":
    main()
