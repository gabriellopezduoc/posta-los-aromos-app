"""Genera una cama musical ambiental original para el reel (sin licencias externas)."""

import math
import os
import struct
import wave

SR = 22050
DURATION = 180.0
CHORD_SECONDS = 8.0

# Cmaj7 - Am7 - Fmaj7 - G6 (voces en Hz)
CHORDS = [
    [261.63, 329.63, 392.00, 493.88],
    [220.00, 261.63, 329.63, 392.00],
    [174.61, 220.00, 261.63, 329.63],
    [196.00, 246.94, 293.66, 329.63],
]


def smoothstep(x: float) -> float:
    x = max(0.0, min(1.0, x))
    return x * x * (3.0 - 2.0 * x)


def chord_block(chord):
    n = int(CHORD_SECONDS * SR)
    samples = []
    attack = 1.4
    release = 1.6

    for i in range(n):
        t = i / SR
        env = smoothstep(t / attack) * smoothstep((CHORD_SECONDS - t) / release)
        trem = 1.0 + 0.07 * math.sin(2 * math.pi * 0.18 * t)
        value = 0.0

        for f in chord:
            value += 0.62 * math.sin(2 * math.pi * f * t)
            value += 0.12 * math.sin(2 * math.pi * f * 2 * t)
            value += 0.05 * math.sin(2 * math.pi * f * 3 * t)
            value += 0.14 * math.sin(2 * math.pi * (f / 2) * t)
            value += 0.02 * math.sin(2 * math.pi * f * 4 * t) * (
                0.5 + 0.5 * math.sin(2 * math.pi * 0.11 * t)
            )

        samples.append(0.24 * env * trem * value)

    return samples


def main():
    total = int(DURATION * SR)
    raw = [0.0] * total
    block_len = int(CHORD_SECONDS * SR)

    for ci in range((total // block_len) + 1):
        block = chord_block(CHORDS[ci % len(CHORDS)])
        offset = ci * block_len
        for i, sample in enumerate(block):
            if offset + i >= total:
                break
            raw[offset + i] += sample

    # Fades globales de entrada y salida
    fade_in = int(4.0 * SR)
    fade_out_start = total - int(6.0 * SR)
    for i in range(total):
        if i < fade_in:
            raw[i] *= smoothstep(i / fade_in)
        if i > fade_out_start:
            raw[i] *= smoothstep((total - i) / (6.0 * SR))

    peak = max(abs(s) for s in raw) or 1.0
    scale = 0.55 / peak

    out_dir = os.path.join("public", "music")
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, "ambient.wav")

    with wave.open(path, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(SR)
        frames = bytearray()
        for s in raw:
            frames.extend(struct.pack("<h", int(max(-1.0, min(1.0, s * scale)) * 32767)))
        wav.writeframes(bytes(frames))

    print(f"OK: {path} ({total / SR:.1f}s, {os.path.getsize(path) / 1024 / 1024:.1f} MB)")


if __name__ == "__main__":
    main()
