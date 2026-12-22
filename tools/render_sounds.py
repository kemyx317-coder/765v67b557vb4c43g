"""Render the UI sounds (assets/sounds/*.wav). Standard library only.

click: a soft, short tap for buttons and toggles.
tick:  a lighter, higher tick for tabs, slider steps and list choices.
Both are mono 16-bit WAV, a few kilobytes each.
"""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"


def render(name, seconds, tones, noise, decay, level):
    random.seed(7)
    frames = []
    count = int(RATE * seconds)
    for i in range(count):
        t = i / RATE
        envelope = math.exp(-t * decay) * min(1.0, i / (RATE * 0.0015))  # 1.5 ms soft attack
        sample = sum(amp * math.sin(2 * math.pi * freq * t) for freq, amp in tones)
        # a tiny burst of noise at the very start gives the tap its edge
        sample += noise * (random.random() * 2 - 1) * math.exp(-t * decay * 4)
        frames.append(max(-1.0, min(1.0, sample * envelope * level)))
    # fade the last 3 ms so it never clicks off
    tail = int(RATE * 0.003)
    for i in range(tail):
        frames[-1 - i] *= i / tail
    OUT.mkdir(exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b"".join(struct.pack("<h", round(v * 32767)) for v in frames))


def main():
    render("click", 0.06, ((1850, 0.55), (3700, 0.18), (920, 0.25)), 0.25, 95, 0.8)
    render("tick", 0.035, ((3100, 0.5), (6200, 0.12)), 0.18, 170, 0.6)
    print("Rendered assets/sounds/click.wav and tick.wav")


if __name__ == "__main__":
    main()
