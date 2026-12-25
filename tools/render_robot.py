"""Draw the robot, the pet of the menu (assets/robot-v1.png). Requires Pillow and numpy.

Six 96x96 frames across: awake, breathing in, blinking, asleep, asleep, happy.
Two rows. The first is what the library
tints with the theme (white and grey, so it keeps its shading), the second is drawn on top in its
own colours.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "assets" / "robot-v1.png"
FRAME = 96
SCALE = 4  # drawn large, then scaled down for smooth edges
SIZE = FRAME * SCALE
INK = (18, 22, 40)
FLOOR = 90  # the line it stands on, in frame pixels


def px(*values):
    return [v * SCALE for v in values]


def blank():
    return Image.new("L", (SIZE, SIZE), 0)


class Pose:
    """Squash and stretch about the floor, plus a lift off it."""

    def __init__(self, wide=1.0, tall=1.0, lift=0.0):
        self.wide, self.tall, self.lift = wide, tall, lift

    def at(self, x, y):
        return (48 + (x - 48) * self.wide, FLOOR - (FLOOR - y) * self.tall - self.lift)

    def box(self, x0, y0, x1, y1):
        a, b = self.at(x0, y0), self.at(x1, y1)
        return px(a[0], a[1], b[0], b[1])

    def path(self, points):
        return [tuple(px(*self.at(x, y))) for x, y in points]


def curve(points, steps=24):
    """A closed smooth outline through the points (Catmull-Rom)."""
    out, n = [], len(points)
    for i in range(n):
        p0, p1, p2, p3 = (np.array(points[(i + k - 1) % n], float) for k in range(4))
        for s in range(steps):
            t = s / steps
            out.append(
                tuple(
                    0.5
                    * (
                        2 * p1
                        + (p2 - p0) * t
                        + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                        + (3 * p1 - p0 - 3 * p2 + p3) * t**3
                    )
                )
            )
    return out


def shaded(mask, light=(0.34, 0.24), base=190, lift=65, rim=70):
    """Soft clay: lit from the top left, darker towards its own edge."""
    inner = np.asarray(mask.filter(ImageFilter.GaussianBlur(7 * SCALE)), float) / 255
    edge = np.clip((0.95 - inner) * 1.7, 0, 1)
    ys, xs = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    box = mask.getbbox() or (0, 0, SIZE, SIZE)
    lx = (box[0] + (box[2] - box[0]) * light[0]) / SIZE
    ly = (box[1] + (box[3] - box[1]) * light[1]) / SIZE
    reach = max(box[2] - box[0], box[3] - box[1]) / SIZE
    glow = np.clip(1 - np.hypot(xs - lx, ys - ly) / reach, 0, 1)
    value = np.clip(base + lift * glow - rim * edge**1.4, 0, 255)
    grey = Image.fromarray(value.astype(np.uint8), "L")
    return Image.merge("RGBA", (grey, grey, grey, mask))


def over(base, top):
    return Image.alpha_composite(base, top)


def paint(mask, colour, alpha=255, soft=0.0):
    if soft:
        mask = mask.filter(ImageFilter.GaussianBlur(soft * SCALE))
    layer = Image.new("RGBA", (SIZE, SIZE), colour + (0,))
    layer.putalpha(mask.point(lambda v: v * alpha // 255))
    return layer


def shape(draw):
    mask = blank()
    draw(ImageDraw.Draw(mask))
    return mask


def ellipse(box):
    return shape(lambda d: d.ellipse(box, fill=255))


def stroke(points, width):
    def draw(d):
        w = int(width * SCALE)
        d.line(points, fill=255, width=w, joint="curve")
        for x, y in (points[0], points[-1]):
            d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=255)

    return shape(draw)


def arc_points(pose, cx, cy, half, rise):
    return pose.path([(cx + half * (2 * t - 1), cy - rise * (1 - (2 * t - 1) ** 2)) for t in np.linspace(0, 1, 12)])


def clear():
    """No shadow: the pet sits on the menu's edge, where one would hang in the air."""
    return Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))


def gloss(pose, x, y, w, h):
    big = paint(ellipse(pose.box(x, y, x + w, y + h)).rotate(28, center=tuple(px(*pose.at(x + w / 2, y + h / 2)))), (255, 255, 255), 200, soft=0.9)
    dot = paint(ellipse(pose.box(x + w + 1, y - 3, x + w + 5, y + 1)), (255, 255, 255), 170, soft=0.3)
    return over(big, dot)


def zzz(step):
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    for x, y, size, alpha in ((66 + step * 3, 24 - step * 3, 9, 255), (76 - step * 2, 9 - step * 2, 6, 190)):
        points = [tuple(px(x, y)), tuple(px(x + size, y)), tuple(px(x, y + size)), tuple(px(x + size, y + size))]
        layer = over(layer, paint(stroke(points, 4.4), INK, alpha))
        layer = over(layer, paint(stroke(points, 2.2), (235, 242, 255), alpha))
    return layer


def robot(pose, mood, step):
    """A small robot with one lens for an eye, after the aperture in the logo."""
    hover = Pose(pose.wide, pose.tall, pose.lift + 6)
    shell = ellipse(hover.box(19, 24, 77, 82))
    pods = blank()
    for side in (-1, 1):
        x = 48 + side * 35
        pods = ImageChops.lighter(pods, ellipse(hover.box(x - 7, 43 + step * 2, x + 7, 63 + step * 2)))
    antenna = stroke(hover.path([(48, 26), (48, 15)]), 3)
    antenna = ImageChops.lighter(antenna, ellipse(hover.box(43, 9, 53, 19)))
    mask = ImageChops.lighter(ImageChops.lighter(shell, pods), antenna)
    layer = shaded(mask, base=180, lift=75)

    details = clear()
    screen = ellipse(hover.box(27, 33, 69, 75))
    details = over(details, paint(screen, (16, 20, 34)))
    details = over(details, paint(ImageChops.subtract(ellipse(hover.box(25.5, 31.5, 70.5, 76.5)), screen), (8, 10, 18), 150, soft=0.4))
    cx, cy = hover.at(48, 54)
    if mood == "open":
        iris = ImageChops.subtract(ellipse(hover.box(36, 42, 60, 66)), ellipse(hover.box(43, 49, 53, 59)))
        details = over(details, paint(iris, (150, 225, 255), 90, soft=3))
        details = over(details, paint(iris, (225, 244, 255)))
        for k in range(6):
            a = np.pi / 3 * k + 0.3
            blade = [tuple(px(cx + 5 * np.cos(a), cy + 5 * np.sin(a))), tuple(px(cx + 12 * np.cos(a + 0.8), cy + 12 * np.sin(a + 0.8)))]
            details = over(details, paint(stroke(blade, 1.3), (16, 20, 34)))
        details = over(details, paint(ellipse(hover.box(38, 43, 45, 49)), (255, 255, 255)))
    elif mood == "happy":
        smile = stroke(arc_points(hover, 48, 58, 12, 12), 5)
        details = over(details, paint(smile, (150, 225, 255), 110, soft=2.5))
        details = over(details, paint(smile, (225, 244, 255)))
    else:
        rest = stroke(hover.path([(37, 55), (59, 55)]), 3.6)
        details = over(details, paint(rest, (150, 225, 255), 90, soft=2))
        details = over(details, paint(rest, (190, 215, 240)))
    details = over(details, paint(ellipse(hover.box(45, 11, 49, 15)), (255, 255, 255), 230))
    details = over(details, gloss(hover, 25, 31, 11, 6))
    return layer, details


def frames(draw):
    calm, breathe = Pose(), Pose(1.04, 0.95)
    rest, deeper = Pose(1.09, 0.88), Pose(1.12, 0.85)
    for index, (pose, mood, step) in enumerate(
        ((calm, "open", 0), (breathe, "open", 1), (calm, "closed", 0), (rest, "sleep", 0), (deeper, "sleep", 1), (Pose(0.95, 1.07), "happy", 1))
    ):
        body, details = draw(pose, mood, step)
        if mood == "sleep":
            details = over(details, zzz(step))
        yield index, body.resize((FRAME, FRAME), Image.LANCZOS), details.resize((FRAME, FRAME), Image.LANCZOS)


sheet = Image.new("RGBA", (FRAME * 6, FRAME * 2), (0, 0, 0, 0))
view = Image.new("RGBA", (6 * 112 + 16, 112 + 16), (13, 18, 25, 255))
for index, body, details in frames(robot):
    sheet.paste(body, (index * FRAME, 0))
    sheet.paste(details, (index * FRAME, FRAME))
    tinted = ImageChops.multiply(body, Image.new("RGBA", body.size, (150, 130, 245, 255)))
    view.alpha_composite(over(tinted, details), (index * 112 + 16, 16))
sheet.save(OUT, optimize=True)
print(f"Rendered assets/{OUT.name} {sheet.size}, {OUT.stat().st_size} bytes")
if len(sys.argv) > 1:  # how the library shows it: the first row tinted, the second on top
    view.save(sys.argv[1])
