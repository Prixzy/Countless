# Draws the gear on the Settings button: gold on a transparent background, as a 32x32
# uncompressed 32-bit TGA. Needs only Python. Run from the repo root:
#   python3 tools/icon/draw_settings.py
import math
import struct

SIZE, SAMPLES = 32, 4
GOLD = (255, 209, 0)
CENTRE = SIZE / 2
TEETH = 8
TIP, ROOT, HOLE = 14.0, 10.5, 4.5  # radius at a tooth's end, between teeth, and of the hole


def inside(px, py):
    dx, dy = px - CENTRE, py - CENTRE
    r = math.hypot(dx, dy)
    # Where in its tooth-and-gap period the angle is (0.5: the middle of a tooth).
    phase = (math.atan2(dy, dx) / (2 * math.pi) * TEETH + 0.5) % 1.0
    outer = TIP if abs(phase - 0.5) < 0.24 else ROOT
    return HOLE <= r <= outer


def coverage(x, y):
    hits = 0
    for i in range(SAMPLES):
        for j in range(SAMPLES):
            if inside(x + (i + 0.5) / SAMPLES, y + (j + 0.5) / SAMPLES):
                hits += 1
    return hits / (SAMPLES * SAMPLES)


# Header like icon.tga: true colour, 32 bits, 8 of them alpha, rows from the bottom.
data = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8))
for y in reversed(range(SIZE)):
    for x in range(SIZE):
        data += bytes((GOLD[2], GOLD[1], GOLD[0], round(255 * coverage(x, y))))
with open("Media/settings.tga", "wb") as out:
    out.write(data)
