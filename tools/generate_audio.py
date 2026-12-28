#!/usr/bin/env python3
"""Synthesises every sound in the game (original, soft, child-friendly).

Run:  python3 tools/generate_audio.py
Writes 16-bit mono WAV files to assets/audio/.
"""
import math
import os
import random
import struct
import wave

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'audio')
random.seed(7)


def note(n):
    """MIDI note number -> Hz."""
    return 440.0 * 2 ** ((n - 69) / 12)


def env(i, n, attack=0.01, release=0.3):
    t = i / RATE
    dur = n / RATE
    a = min(1.0, t / attack) if attack > 0 else 1.0
    r = min(1.0, (dur - t) / release) if release > 0 else 1.0
    return max(0.0, a * r)


def tone(freq, dur, vol=0.5, attack=0.01, release=None, shape='sine', bend=0.0):
    n = int(dur * RATE)
    release = dur * 0.7 if release is None else release
    out = []
    phase = 0.0
    for i in range(n):
        f = freq * (1 + bend * i / n)
        phase += 2 * math.pi * f / RATE
        if shape == 'sine':
            s = math.sin(phase)
        elif shape == 'marimba':
            s = math.sin(phase) + 0.25 * math.sin(phase * 4) * math.exp(-i / (RATE * 0.05))
        elif shape == 'bell':
            s = (math.sin(phase) + 0.5 * math.sin(phase * 2.76) + 0.25 * math.sin(phase * 5.4)) / 1.75
        else:
            s = math.sin(phase)
        out.append(s * vol * env(i, n, attack, release))
    return out


def noise(dur, vol=0.3, smooth=0.6, attack=0.005, release=None):
    n = int(dur * RATE)
    release = dur * 0.8 if release is None else release
    out, last = [], 0.0
    for i in range(n):
        last = last * smooth + (random.random() * 2 - 1) * (1 - smooth)
        out.append(last * vol * env(i, n, attack, release))
    return out


def silence(dur):
    return [0.0] * int(dur * RATE)


def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]


def seq(*parts):
    out = []
    for p in parts:
        out.extend(p)
    return out


def at(track, start):
    return silence(start) + track


def save(name, samples, gain=0.8):
    peak = max(1e-6, max(abs(s) for s in samples))
    scale = gain / peak if peak > gain else 1.0
    path = os.path.join(OUT, name + '.wav')
    with wave.open(path, 'w') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, s * scale)) * 32000)) for s in samples))
    print('wrote', path)


def main():
    os.makedirs(OUT, exist_ok=True)
    save('bell', mix(tone(note(88), 0.9, 0.5, shape='bell'), at(tone(note(84), 1.0, 0.45, shape='bell'), 0.18)))
    save('pickup', tone(note(76), 0.14, 0.5, bend=0.5, release=0.08))
    save('place', mix(tone(note(55), 0.12, 0.6, release=0.1), noise(0.05, 0.15)))
    save('beep', tone(1760, 0.13, 0.35, attack=0.004, release=0.03))
    save('scan_error', seq(tone(note(67), 0.12, 0.35), tone(note(64), 0.16, 0.3)))
    save('receipt', seq(*[seq(noise(0.025, 0.25, smooth=0.2), silence(0.02)) for _ in range(10)]))
    save('register', mix(noise(0.06, 0.4, smooth=0.3), at(tone(note(93), 0.6, 0.35, shape='bell'), 0.05),
                         at(tone(note(98), 0.7, 0.3, shape='bell'), 0.12)))
    save('coin', mix(tone(note(96), 0.25, 0.35, shape='bell'), at(tone(note(100), 0.35, 0.3, shape='bell'), 0.07)))
    save('scale', seq(tone(note(72), 0.08, 0.3), silence(0.04), tone(note(79), 0.2, 0.3, shape='marimba')))
    save('bag', seq(*[noise(random.uniform(0.04, 0.09), 0.3, smooth=0.15) for _ in range(5)]))
    save('trolley', seq(*[mix(noise(0.05, 0.25, smooth=0.5), tone(110, 0.05, 0.1)) for _ in range(8)]))
    save('truck', seq(tone(note(57), 0.25, 0.4, shape='marimba'), silence(0.06), tone(note(60), 0.35, 0.4, shape='marimba')))
    save('greet', seq(tone(note(72), 0.12, 0.4, shape='marimba'), tone(note(76), 0.12, 0.4, shape='marimba'),
                      tone(note(79), 0.3, 0.4, shape='marimba')))
    save('thanks', seq(tone(note(79), 0.12, 0.4, shape='marimba'), tone(note(76), 0.12, 0.4, shape='marimba'),
                       tone(note(81), 0.12, 0.4, shape='marimba'), tone(note(84), 0.4, 0.4, shape='marimba')))
    save('success', mix(*[at(tone(note(n), 0.7, 0.3, shape='marimba'), i * 0.09) for i, n in enumerate([72, 76, 79, 84, 88])]))
    save('oops', seq(tone(note(71), 0.14, 0.3, shape='marimba'), tone(note(67), 0.24, 0.3, shape='marimba')))
    save('sparkle', mix(*[at(tone(note(n), 0.3, 0.2, shape='bell'), i * 0.05) for i, n in enumerate([88, 91, 95, 100])]))
    save('pop', mix(noise(0.03, 0.5, smooth=0.1), tone(note(70), 0.06, 0.3, bend=1.0)))
    save('door', seq(tone(note(62), 0.1, 0.25), noise(0.15, 0.15, smooth=0.7)))
    save('box_open', seq(noise(0.08, 0.3, smooth=0.4), tone(note(74), 0.15, 0.3, shape='marimba', bend=0.3)))
    save('mop', seq(*[noise(0.09, 0.25, smooth=0.85) for _ in range(3)]))

    # Gentle 24-second loop: I-V-vi-IV in C with a marimba melody.
    bpm = 96
    beat = 60 / bpm
    chords = [[48, 55, 64], [43, 50, 59], [45, 52, 60], [41, 48, 57]]
    melody = [76, 79, 81, 79, 76, 74, 72, 74, 76, 76, 74, 72, 74, 71, 72, None,
              72, 76, 79, 81, 79, 77, 76, 74, 72, 74, 76, 79, 77, 74, 72, None]
    bars = 8
    music = silence(bars * 4 * beat + 0.5)
    for b in range(bars):
        ch = chords[b % 4]
        start = b * 4 * beat
        for k in range(4):
            n = ch[k % 3]
            t = tone(note(n), beat * 0.9, 0.12, shape='marimba', release=beat * 0.6)
            s0 = int((start + k * beat) * RATE)
            for i, v in enumerate(t):
                music[s0 + i] += v
    for i, n in enumerate(melody):
        if n is None:
            continue
        t = tone(note(n), beat * 0.95, 0.2, shape='marimba', release=beat * 0.7)
        s0 = int(i * beat * RATE)
        for j, v in enumerate(t):
            if s0 + j < len(music):
                music[s0 + j] += v
    music = music[: int(bars * 4 * beat * RATE)]
    save('music_loop', music, gain=0.6)


if __name__ == '__main__':
    main()
