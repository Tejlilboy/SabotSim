# Makes the tank engine loop and the explosion of a tank. Run: python make_battle.py
import math, os, random, struct, wave
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'sounds')
RATE = 32000
random.seed(4)
def save(name, out, level):
    top = max(abs(x) for x in out)
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(b''.join(struct.pack('<h', int(x / top * level)) for x in out))
# engine: 2 s that repeat without a seam. Every part fits a whole number of times
n = RATE * 2; low = 0.0; noise = []
for i in range(n + 4000): low += (random.uniform(-1, 1) - low) * .10; noise.append(low)
for i in range(4000): k = i / 4000; noise[i] = noise[i] * math.sqrt(k) + noise[n + i] * math.sqrt(1 - k)
out = []
for i in range(n):
    t = i / RATE; fire = (t * 26) % 1; lump = 1 + .25 * math.sin(6.28318 * 6.5 * t)
    s = sum(a * math.sin(6.28318 * 26 * h * t + h * 1.7) for h, a in ((1, .9), (2, .8), (3, .5), (4, .35), (6, .2), (9, .1)))
    out.append(math.tanh((s * lump + noise[i] * 5 * math.exp(-fire * 3)) * .8) + noise[i] * .8)
save('tank_engine', out, 20000)
for take in range(1, 4):      # a sharp crack, a deep body, then rubble and fire
    out = []; a = b = 0.0; f = random.uniform(38, 48); ph = 0.0; length = 2.2
    for i in range(int(length * RATE)):
        t = i / RATE; r = random.uniform(-1, 1); a += (r - a) * .45; b += (r - b) * (.02 + .10 * math.exp(-4 * t)); ph += 6.28318 * (f + 70 * math.exp(-22 * t)) / RATE
        out.append(math.tanh(a * 2.2 * math.exp(-26 * t) + b * 9 * math.exp(-2.6 * t) + .55 * math.sin(ph) * math.exp(-6 * t) + (r * .5 if random.random() < .004 * math.exp(-1.5 * t) * 8 else 0) * math.exp(-1.2 * t)) * min(1, i / 30) * min(1, (length - t) * 6))
    save('tank_blast_%d' % take, out, 29000)
