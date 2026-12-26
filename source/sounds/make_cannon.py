# Makes the layered cannon sounds, the motor and servo loops and the menu clicks. Run: python make_cannon.py
# Every shot is played as four layers: crack, boom, clunk, tail. Each has a few takes, so no two shots sound the same.
import math, os, random, struct, wave
from multiprocessing import Pool
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'sounds')
SR = 44100
TAU = 2 * math.pi
# bright: top of the blast, Hz. close: how fast it goes dull, s. body: blast length, s. sub: low push from..to Hz.
# tail: rumble length, s. roll: how dark the rumble is, Hz. clunk: [(Hz, loudness, decay per s)], at: seconds after the shot.
STYLES = {
    'howitzer': dict(takes=(12, 12, 6, 10), vary=2.4, snap=.0030, crack=.030, bright=5600, close=.10, body=.26, sub=(92, 30), low=.45, grit=2.8, slaps=(.031, .058, .094), tail=3.0, fade=.75, roll=620,
                     clunk=[(178, 1, 26), (412, .5, 30), (967, .35, 34), (1630, .2, 42)], at=.13),
    'tank':     dict(snap=.0016, crack=.045, bright=9000, close=.045, body=.17, sub=(120, 42), low=.40, grit=4.0, slaps=(.017, .036, .055), tail=2.2, fade=.50, roll=1150,
                     clunk=[(265, .8, 20), (731, .6, 20), (1494, .5, 22), (2710, .3, 26)], at=.10),
    'scaled':   dict(snap=.0011, crack=.018, bright=6500, close=.030, body=.085, sub=(210, 85), low=.45, grit=2.2, slaps=(.009, .019), tail=.9, fade=.20, roll=1500,
                     clunk=[(520, .8, 45), (1240, .5, 55), (2350, .35, 60)], at=.06),
}

def low(x, fc):
    """Two-stage low pass. fc is a number or a function of time."""
    a = b = 0.0; out = []; k = 1 - math.exp(-TAU * fc / SR) if not callable(fc) else 0
    for i, v in enumerate(x):
        if callable(fc) and i % 16 == 0: k = 1 - math.exp(-TAU * min(fc(i / SR), 16000) / SR)
        a += k * (v - a); b += k * (a - b); out.append(b)
    return out
def high(x, fc):
    return [v - s for v, s in zip(x, low(x, fc))]
def noise(n, r): return [r.uniform(-1, 1) for _ in range(n)]
def level(x, top=1.0):
    p = max(max(abs(v) for v in x), 1e-9); return [v * top / p for v in x]
def slow(n, hz, r): return level(low(noise(n, r), hz))      # a slowly wandering value, -1..1
def ends(x, a=.0003, b=.02):
    n = len(x); return [v * min(1, i / (a * SR)) * min(1, (n - 1 - i) / (b * SR)) for i, v in enumerate(x)]
def save(name, *ch):
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(len(ch)); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b''.join(struct.pack('<h', int(max(-1, min(1, v)) * 32000)) for f in zip(*ch) for v in f))

def changed(s, r):
    """One gun, never quite the same shot: charge, ground and distance to the walls differ."""
    v = s.get('vary')
    if not v: return s
    d = dict(s); w = lambda a: 1 + r.uniform(-a, a) * v
    d.update(snap=s['snap'] * w(.12), crack=s['crack'] * w(.15), bright=s['bright'] * w(.12), close=s['close'] * w(.14), body=s['body'] * w(.12), low=s['low'] * w(.12), grit=s['grit'] * w(.10),
             sub=tuple(f * w(.06) for f in s['sub']), slaps=tuple(t * w(.16) for t in s['slaps']), fade=s['fade'] * w(.12), roll=s['roll'] * w(.14))
    return d

def crack(name, s, take):
    """The shock wave: one very short pressure swing, then torn air."""
    r = random.Random(f'{name}crack{take}'); s = changed(s, random.Random(f'{name}c{take}')); n = int(.16 * SR); d = s['snap'] * r.uniform(.85, 1.2)
    air = level(high(noise(n, r), 1400)); mid = level(low(noise(n, r), 3800)); out = []
    for i in range(n):
        t = i / SR
        v = 1.6 * (1 - 2 * t / d) if t < d else 0
        v += air[i] * math.exp(-t / (s['crack'] * .35)) + mid[i] * .8 * math.exp(-t / s['crack'])
        out.append(math.tanh(2.2 * v))
    save(f'shot_{name}_crack_{take}', level(ends(out, .00005), .95))

def boom(name, s, take):
    """The blast: loud noise that turns dull while it dies, over a low push. The noise leads. A clean low tone on its own is what sounds like a drum."""
    r = random.Random(f'{name}boom{take}'); s = changed(s, random.Random(f'{name}b{take}')); n = int((s['body'] * 4 + .15) * SR); k = r.uniform(.9, 1.1)
    top = s['bright'] * k; close = s['close'] * r.uniform(.85, 1.15); floor = s['sub'][0] * 1.6
    fc = lambda t: floor + (top - floor) * math.exp(-t / close)
    blast = low(noise(n, r), fc); rough = slow(n, 70, r); wob = slow(n, 25, r); rumble = level(low(noise(n, r), s['sub'][0]))
    ph = 0.0; dry = []
    for i in range(n):
        t = i / SR
        f = (s['sub'][1] + (s['sub'][0] - s['sub'][1]) * math.exp(-t / .07)) * k * (1 + .22 * wob[i]); ph += TAU * f / SR
        env = (1 - math.exp(-t / .0012)) * (.75 * math.exp(-t / (s['body'] * .4)) + .25 * math.exp(-t / s['body']))
        v = blast[i] * (top / fc(t)) ** .5 * 1.5 * env * (1 + .6 * rough[i])      # lift it as it goes dull, or it fades too soon
        v += s['low'] * (math.sin(ph) * .6 + rumble[i] * .7) * (1 - math.exp(-t / .004)) * math.exp(-t / (s['body'] * .7))
        dry.append(math.tanh(s['grit'] * v))
    far = low(dry, 1500); out = dry[:]                       # the ground and nearby walls answer
    for j, d in enumerate(s['slaps']):
        o = int(d * r.uniform(.85, 1.15) * SR); g = .42 * .75 ** j
        for i in range(o, n): out[i] += far[i - o] * g
    save(f'shot_{name}_boom_{take}', level(ends(high(out, 22), .0003, .08), .95))

def clunk(name, s, take):
    """Piston and breech: two knocks of heavy metal."""
    r = random.Random(f'{name}clunk{take}'); n = int((s['at'] + .32) * SR); out = [0.0] * n; k = r.uniform(.95, 1.05)
    for start, loud in ((s['at'], .6), (s['at'] + .055 * r.uniform(.8, 1.25), 1.0)):
        o = int(start * SR); ph = [r.uniform(0, 1) for _ in s['clunk']]; hit = low(noise(n - o, r), 2600)
        for i in range(n - o):
            t = i / SR
            out[o + i] += loud * (sum(a * math.sin(TAU * f * k * t + p) * math.exp(-d * t) for (f, a, d), p in zip(s['clunk'], ph)) * min(1, t / .0006) + hit[i] * 3 * math.exp(-t / .006))
    save(f'shot_{name}_clunk_{take}', level(ends([math.tanh(1.4 * v) for v in out], .0003, .04), .8))

def tail(name, s, take):
    """The rumble rolling away. Left and right differ, so it sounds wide."""
    chans = []; shared = random.Random(f'{name}tail{take}'); s = changed(s, random.Random(f'{name}t{take}'))
    hills = [(shared.uniform(.12, .65) * s['tail'], shared.uniform(.35, .8), shared.uniform(.05, .12) * s['tail']) for _ in range(5)]
    for side in range(2):
        r = random.Random(f'{name}tail{take}{side}'); n = int(s['tail'] * SR)
        x = low(noise(n, r), lambda t: 85 + s['roll'] * math.exp(-t / (s['fade'] * .8))); roll = slow(n, 5, r); out = []
        for i in range(n):
            t = i / SR
            v = (1 - math.exp(-t / .05)) * math.exp(-t / s['fade']) * (1 + .5 * roll[i])
            for at, g, wide in hills:                         # echoes from further away swell and pass
                v += g * .55 * math.exp(-at / s['fade'] * .8) * math.exp(-((t - at - side * .012) / wide) ** 2)
            out.append(x[i] * v * (1 + 2.2 * min(t / s['tail'], 1)))
        chans.append(ends(high(out, 30), .001, s['tail'] * .3))
    p = max(max(abs(v) for v in c) for c in chans)
    save(f'shot_{name}_tail_{take}', *[[math.tanh(1.5 * v / p) for v in c] for c in chans])

def looped(n, make):
    """Noise that joins up with itself: the overlap is faded across."""
    m = n // 8; x = make(n + m)
    return [x[i] * math.sqrt(i / m) + x[n + i] * math.sqrt(1 - i / m) if i < m else x[i] for i in range(n)]

def loops(which, *_):
    r = random.Random(which); n = 2 * SR; T = [i / SR for i in range(n)]
    if which == 'motor_hum':        # quiet and low: two wheels nearly in step
        air = level(looped(n, lambda c: low(noise(c, r), 260)))
        out = [sum((math.sin(TAU * 96 * k * t) + math.sin(TAU * 96.5 * k * t + k)) / k ** 1.7 for k in range(1, 6)) * .5 + .5 * a for t, a in zip(T, air)]
    elif which == 'motor_whine':    # played faster as the wheels speed up
        air = level(looped(n, lambda c: high(low(noise(c, r), 2400), 500)))
        out = [sum(math.sin(TAU * 620 * k * t + 1.2 * math.sin(TAU * 31 * t)) / k ** 1.8 for k in range(1, 5)) + .45 * math.sin(TAU * 933 * t) + .35 * a for t, a in zip(T, air)]
    else:                           # servo gears: soft buzz with teeth
        air = level(looped(n, lambda c: high(low(noise(c, r), 1800), 300)))
        out = [(sum(math.sin(TAU * 310 * k * t) / k ** 1.5 for k in range(1, 5)) + .5 * a) * (1 + .35 * math.sin(TAU * 47 * t)) for t, a in zip(T, air)]
    save(which, level(out, .6))

def click(which, f, length):
    r = random.Random(which); n = int(length * SR); x = low(noise(n, r), 3000)
    save(which, level(ends([math.sin(TAU * f * i / SR) * math.exp(-i / SR * 5 / length) + x[i] * 2 * math.exp(-i / SR / .002) for i in range(n)], .0003, .005), .6))

def run(job): job[0](*job[1:])
if __name__ == '__main__':
    jobs = [(f, k, s, i) for k, s in STYLES.items() for f, c in zip((crack, boom, clunk, tail), s.get('takes', (4, 4, 3, 3))) for i in range(1, c + 1)]
    jobs += [(loops, k) for k in ('motor_hum', 'motor_whine', 'servo_loop')] + [(click, 'ui_move', 900, .03), (click, 'ui_press', 420, .07)]
    with Pool(6) as p: p.map(run, jobs, 1)
