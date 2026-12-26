# Makes the simple impact sounds for wood, foam, can, glass and plaster. Run: python make_hits.py
import math, os, random, struct, wave
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'sounds')
RATE = 44100
# name: length s, [(Hz, loudness, decay per s)], noise loudness, noise decay, noise softness 0..1
KINDS = {
    'wood_hit': (0.22, [(410, 1, 38), (890, .6, 55), (1630, .3, 80)], .35, 160, .5),
    'foam_hit': (0.16, [(120, 1, 45), (205, .4, 60)], .45, 70, .92),
    'can_hit': (0.45, [(1180, .7, 14), (2710, .6, 18), (4390, .4, 25), (6120, .2, 32)], .3, 200, .2),
    'glass_break': (0.7, [(3100, .4, 12), (4700, .4, 14), (6900, .3, 18), (8300, .2, 20)], .9, 16, .05),
    'plaster_break': (0.5, [(170, .7, 30), (320, .4, 40)], 1.0, 14, .7),
}
random.seed(7)
for name, (length, tones, noise, nd, soft) in KINDS.items():
    for take in range(1, 4):
        k = random.uniform(.93, 1.07); out = []; low = 0.0
        phase = [random.uniform(0, 6.28) for _ in tones]
        for i in range(int(length * RATE)):
            t = i / RATE
            s = sum(a * math.sin(6.28318 * f * k * t + p) * math.exp(-d * t) for (f, a, d), p in zip(tones, phase))
            low = low * soft + random.uniform(-1, 1) * (1 - soft)
            s += low * noise * math.exp(-nd * t) / max(1 - soft, .15) * .6
            out.append(s * min(1, i / 40) * min(1, (length - t) * 60))
        top = max(abs(x) for x in out)
        with wave.open(os.path.join(OUT, f'{name}_{take}.wav'), 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes(b''.join(struct.pack('<h', int(x / top * 26000)) for x in out))
