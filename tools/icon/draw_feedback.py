# Draws the envelope on the Feedback button: gold lines on a transparent background, as a
# 32x32 uncompressed 32-bit TGA. Needs only Python. Run from the repo root:
#   python3 tools/icon/draw_feedback.py
import struct

SIZE, SAMPLES = 32, 4
GOLD = (255, 209, 0)
HALF_WIDTH = 1.6  # half the line's width

# The outline of the envelope, then its flap (x right, y down).
LEFT, TOP, RIGHT, BOTTOM = 3, 7, 29, 25
LINES = [
    ((LEFT, TOP), (RIGHT, TOP)),
    ((RIGHT, TOP), (RIGHT, BOTTOM)),
    ((RIGHT, BOTTOM), (LEFT, BOTTOM)),
    ((LEFT, BOTTOM), (LEFT, TOP)),
    ((LEFT, TOP), (16, 17)),
    ((16, 17), (RIGHT, TOP)),
]


def distance(px, py, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    t = max(0.0, min(1.0, ((px - a[0]) * dx + (py - a[1]) * dy) / (dx * dx + dy * dy)))
    return ((px - a[0] - t * dx) ** 2 + (py - a[1] - t * dy) ** 2) ** 0.5


def coverage(x, y):
    hits = 0
    for i in range(SAMPLES):
        for j in range(SAMPLES):
            px, py = x + (i + 0.5) / SAMPLES, y + (j + 0.5) / SAMPLES
            if any(distance(px, py, a, b) <= HALF_WIDTH for a, b in LINES):
                hits += 1
    return hits / (SAMPLES * SAMPLES)


# Header like icon.tga: true colour, 32 bits, 8 of them alpha, rows from the bottom.
data = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8))
for y in reversed(range(SIZE)):
    for x in range(SIZE):
        data += bytes((GOLD[2], GOLD[1], GOLD[0], round(255 * coverage(x, y))))
with open("Media/feedback.tga", "wb") as out:
    out.write(data)
