# Draws the trash can a Dashboard stat's star turns into while hovered: gold on a transparent
# background, as a 32x32 uncompressed 32-bit TGA. Needs only Python. Run from the repo root:
#   python3 tools/icon/draw_trash.py
import struct

SIZE, SAMPLES = 32, 4
GOLD = (255, 209, 0)


def inside(px, py):
    # x right, y down. The handle, the lid, then the can, which narrows downwards with two slots.
    if 12 <= px <= 20 and 2 <= py <= 7:
        return not (14.5 <= px <= 17.5 and py >= 4.5)
    if 4 <= px <= 28 and 6.5 <= py <= 10:
        return True
    if 11.5 <= py <= 30:
        taper = (py - 11.5) / 18.5 * 2
        if 6.5 + taper <= px <= 25.5 - taper:
            return not (15 <= py <= 26 and (11 <= px <= 13.5 or 18.5 <= px <= 21))
    return False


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
with open("Media/trash.tga", "wb") as out:
    out.write(data)
