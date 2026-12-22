"""Draw the pets (assets/pets.png). Requires Pillow.

Six 16x16 frames across: awake, breathing in, blinking, asleep, asleep, happy.
Two rows per pet: the body in white and grey, which the library tints with the theme, and the
details on top, which keep their own colours.
"""
import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "pets.png"
E = "." * 16
# b body, d shaded body, z sleeping letters | l shine, o outline, k face, w eye light, p cheeks
BODY = {"b": 255, "d": 150, "z": 255}
DETAIL = {
    "o": (14, 22, 40, 255),
    "k": (14, 20, 36, 255),
    "w": (255, 255, 255, 255),
    "p": (255, 150, 175, 255),
    "l": (255, 255, 255, 120),
}
SLIME = [
    E, E, E, E,
    "......oooo......",
    "....oobbbboo....",
    "...oblbbbbbbo...",
    "..oblbbbbbbbbo..",
    "..obbbbbbbbbbo..",
    ".obbbkwbbkwbbbo.",
    ".obbbkkbbkkbbbo.",
    ".obbbbbkkbbbbbo.",
    ".obdbbbbbbbbdbo.",
    ".odddbbbbbbdddo.",
    "..oddddddddddo..",
    "...oooooooooo...",
]
SLIME_SLEEP = [
    E,
    "...........zzz..",
    ".............z..",
    "............z...",
    "...........zzz..",
    E, E, E,
    "....oooooooo....",
    "..oobbbbbbbboo..",
    ".oblbbbbbbbbbbo.",
    ".obbkkbbbbkkbbo.",
    "obbbbbbbbbbbbbbo",
    "obdbbbbkkbbbbdbo",
    "oddddddddddddddo",
    ".oooooooooooooo.",
]
SLIME_HAPPY = [
    E, E, E, E,
    "......oooo......",
    "....oobbbboo....",
    "...oblbbbbbbo...",
    "..oblbbbbbbbbo..",
    "..obbkbbbbkbbo..",
    "..obkbkbbkbkbo..",
    "..obbbbbbbbbbo..",
    "..obpbkkkkbpbo..",
    "..obbbbkkbbbbo..",
    "..oddbbbbbbddo..",
    "...oddddddddo...",
    "....oooooooo....",
]
GHOST = [
    E,
    ".....oooooo.....",
    "...oobbbbbwoo...",
    "..obbbbbbbbwwo..",
    "..obbbbbbbbbbo..",
    ".obbbbbbbbbbbbo.",
    ".obbkwbbbbkwbbo.",
    ".obbkkbbbbkkbbo.",
    ".obbbbbbbbbbbbo.",
    ".obpbbbkkbbbpbo.",
    ".obbbbbbbbbbbbo.",
    ".obbbbbbbbbbbbo.",
    ".odbbbbbbbbbbdo.",
    ".oddbddbbddbddo.",
    ".odo.oddo.oddo..",
    "..o...oo...oo...",
]
GHOST_SLEEP = [
    "...........zzz..",
    ".............z..",
    "............z...",
    "...........zzz..",
    ".....ooooo......",
    "...oobbbbwoo....",
    "..obbbbbbbwwo...",
    ".obbbbbbbbbbbbo.",
    ".obbbbbbbbbbbbo.",
    ".obkkkbbbbkkkbo.",
    ".obbbbbbbbbbbbo.",
    ".obbbbbkkbbbbbo.",
    ".odbbbbbbbbbbdo.",
    ".oddbddbbddbddo.",
    ".odo.oddo.oddo..",
    "..o...oo...oo...",
]
GHOST_HAPPY = [
    E,
    ".....oooooo.....",
    "...oobbbbbwoo...",
    "..obbbbbbbbwwo..",
    "oo.bbbbbbbbbb.oo".replace(".", "o"),
    "obbbbkbbbbkbbbbo",
    "obbbkbkbbkbkbbbo",
    ".obbbbbbbbbbbbo.",
    ".obpbkkkkkkbpbo.",
    ".obbbbkkkkbbbbo.",
    ".obbbbbbbbbbbbo.",
    ".odbbbbbbbbbbdo.",
    ".odbbbbbbbbbbdo.",
    "..oddbddbbddbo..",
    "..odo.oddo.odo..",
    "...o...oo...o...",
]


def without(rows, index):
    """One row lower: the body sinks while breathing."""
    return [E] + rows[:index] + rows[index + 1 :]


def blink(rows):
    lid = next(i for i, row in enumerate(rows) if "kw" in row)
    return rows[:lid] + [rows[lid].replace("kw", "bb")] + rows[lid + 1 :]


def drift(rows):
    """The sleeping letter moves a pixel to the side."""
    return ["." + row[:-1] if "z" in row else row for row in rows]


def flutter(rows):
    return rows[:13] + [row[::-1] for row in rows[13:]]


PETS = [
    [SLIME, without(SLIME, 12), blink(SLIME), SLIME_SLEEP, drift(SLIME_SLEEP), SLIME_HAPPY],
    [GHOST, flutter(GHOST), blink(GHOST), GHOST_SLEEP, drift(GHOST_SLEEP), GHOST_HAPPY],
]
sheet = Image.new("RGBA", (96, len(PETS) * 32), (0, 0, 0, 0))
for pet, frames in enumerate(PETS):
    for frame, rows in enumerate(frames):
        assert len(rows) == 16 and all(len(row) == 16 for row in rows), (pet, frame)
        for y, row in enumerate(rows):
            for x, mark in enumerate(row):
                at = (frame * 16 + x, pet * 32 + y)
                if mark in BODY:
                    sheet.putpixel(at, (BODY[mark],) * 3 + (255,))
                elif mark == "l":
                    sheet.putpixel(at, (255, 255, 255, 255))
                if mark in DETAIL:
                    sheet.putpixel((at[0], at[1] + 16), DETAIL[mark])
sheet.save(OUT, optimize=True)
print(f"Rendered assets/pets.png, {OUT.stat().st_size} bytes")
if len(sys.argv) > 1:  # a large preview in a few theme colours
    from PIL import ImageChops

    tints = [(76, 155, 240), (240, 84, 110), (92, 214, 160), (170, 120, 245)]
    view = Image.new("RGB", (6 * 112 + 20, 5 * 112 + 20), (11, 14, 21))
    for line in range(5):
        pet = 0 if line < 4 else 1
        tint = tints[line] if pet == 0 else (233, 243, 253)
        for frame in range(6):
            body = sheet.crop((frame * 16, pet * 32, frame * 16 + 16, pet * 32 + 16))
            top = sheet.crop((frame * 16, pet * 32 + 16, frame * 16 + 16, pet * 32 + 32))
            body = ImageChops.multiply(body, Image.new("RGBA", (16, 16), tint + (255,)))
            body = Image.alpha_composite(body, top).resize((96, 96), Image.NEAREST)
            view.paste(body, (14 + frame * 112, 14 + line * 112), body)
    view.save(sys.argv[1])
