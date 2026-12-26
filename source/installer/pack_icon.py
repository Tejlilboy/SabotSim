"""Puts the pictures of make_icon.gd into sabot.ico, icon.png and the small picture of the setup window."""
import pathlib, shutil, struct
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent; src = root / 'build/icon'
def dib(raw, s, bits=32, ground=None):
    rows = []
    for y in range(s - 1, -1, -1):
        row = bytearray()
        for x in range(s):
            r, g, b, a = raw[(y * s + x) * 4:(y * s + x) * 4 + 4]
            if ground is not None: r, g, b = (round(c * a / 255 + ground * (255 - a) / 255) for c in (r, g, b))
            row += bytes((b, g, r, a) if bits == 32 else (b, g, r))
        rows.append(bytes(row) + b'\0' * (-len(row) % 4))
    return b''.join(rows)
parts = []
for s in (256, 128, 64, 48, 32, 24, 16):
    if s == 256: data = (src / '256.png').read_bytes()
    else:
        raw = (src / f'{s}.rgba').read_bytes(); mask = b'\0' * (((s + 31) // 32) * 4 * s)
        data = struct.pack('<IiiHHIIiiII', 40, s, s * 2, 1, 32, 0, 0, 0, 0, 0, 0) + dib(raw, s) + mask
    parts.append((s, data))
at = 6 + 16 * len(parts); head = struct.pack('<HHH', 0, 1, len(parts))
for s, d in parts: head += struct.pack('<BBBBHHII', s % 256, s % 256, 0, 0, 1, 32, len(d), at); at += len(d)
(here / 'sabot.ico').write_bytes(head + b''.join(d for _, d in parts))
shutil.copy(src / '256.png', root / 'icon.png')
px = dib((src / '128.rgba').read_bytes(), 128, 24, 255)
(here / 'setup_small.bmp').write_bytes(b'BM' + struct.pack('<IHHI', 54 + len(px), 0, 0, 54) + struct.pack('<IiiHHIIiiII', 40, 128, 128, 1, 24, 0, len(px), 2835, 2835, 0, 0) + px)
print('icon packed')
