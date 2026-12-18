"""Render the grayscale Discord banner (assets/discord-banner.png). Requires Pillow.

The banner is the Aperture mark lit from the upper right on near-black, with soft light rays,
thin echo outlines of its brackets and a dark glossy floor that reflects it.
It is grayscale on purpose: the library multiplies it by the theme's accent, so one picture
matches every theme. The left and bottom-left stay dark for the title and member count.
"""

import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from render_aperture import LAYERS

ASSETS = Path(__file__).resolve().parent
WIDTH, HEIGHT = 1200, 400
SS = 2  # supersampling
# brightness of each logo layer at its lit edge (outer brackets, the E, its bevels, its bars)
LEVELS = (0.85, 0.80, 1.00, 0.72, 0.85)
MARK_HEIGHT = 240  # the whole mark, brackets included, with room around it and a floor below
CENTER = (890, 168)
LIGHT = (1150, -60)  # where the light comes from


def to_banner(point, scale):
    x, y = point
    # logo space: x 63..257, y 71..245, centre about (160, 158)
    return ((CENTER[0] + (x - 160) * scale) * SS, (CENTER[1] + (y - 158) * scale) * SS)


def radial(size, center, radius, inner, outer):
    """A soft round light: `inner` at the centre fading to `outer` at `radius`."""
    width, height = size
    small = Image.new("L", (width // 8, height // 8))
    pixels = []
    cx, cy = center[0] / 8, center[1] / 8
    r = radius / 8
    for y in range(small.height):
        for x in range(small.width):
            d = min(1.0, ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 / r)
            t = (1 - d) ** 2.2
            pixels.append(round(outer + (inner - outer) * t))
    small.putdata(pixels)
    return small.resize(size, Image.Resampling.BICUBIC)


def main():
    size = (WIDTH * SS, HEIGHT * SS)
    scale = MARK_HEIGHT / (245 - 71)
    # near-black, with a faint pool of light behind the mark
    canvas = radial(size, (LIGHT[0] * SS * 0.92, 140 * SS), 900 * SS, 42, 7)

    # light rays: a few soft beams falling from the light towards the lower left
    rays = Image.new("L", size)
    draw = ImageDraw.Draw(rays)
    source = (LIGHT[0] * SS, LIGHT[1] * SS)
    for angle, spread, strength in ((128, 4.0, 30), (141, 2.5, 22), (152, 5.5, 26), (166, 3.0, 16)):
        reach = 1700 * SS
        corners = [source]
        for side in (-spread, spread):
            a = math.radians(angle + side)
            corners.append((source[0] + math.cos(a) * reach, source[1] + math.sin(a) * reach))
        draw.polygon(corners, fill=strength)
    canvas = ImageChops.add(canvas, rays.filter(ImageFilter.GaussianBlur(14 * SS)))

    union = Image.new("L", size)
    layers = []
    for polygons in LAYERS:
        mask = Image.new("L", size)
        draw = ImageDraw.Draw(mask)
        for polygon in polygons:
            draw.polygon([to_banner(p, scale) for p in polygon], fill=255)
        layers.append(mask)
        union = ImageChops.lighter(union, mask)

    # echo outlines: thin copies of the brackets around the mark, fading outward
    for factor, strength in ((1.14, 150), (1.30, 95), (1.48, 50)):
        echo = Image.new("L", size)
        draw = ImageDraw.Draw(echo)
        for polygons in LAYERS[:2]:
            for polygon in polygons:
                points = [to_banner(p, scale * factor) for p in polygon]
                draw.line(points + [points[0]], fill=strength, width=2 * SS, joint="curve")
        canvas = ImageChops.lighter(canvas, echo.filter(ImageFilter.GaussianBlur(0.6 * SS)))

    # a wide soft glow around the mark, then a tighter one, as if the slabs give off light
    for blur, strength in ((90, 0.30), (28, 0.22)):
        glow = union.filter(ImageFilter.GaussianBlur(blur * SS)).point(lambda a, s=strength: round(a * s))
        canvas = ImageChops.add(canvas, glow)

    # each slab: lit towards the light, darker away from it
    light = radial(size, (LIGHT[0] * SS, LIGHT[1] * SS), 1500 * SS, 255, 70)
    for mask, level in zip(layers, LEVELS):
        shade = light.point(lambda v, k=level: round(v * k))
        # a dark lip on the lower left of each slab gives it thickness
        lip = ImageChops.subtract(mask, ImageChops.offset(mask, 5 * SS, -5 * SS))
        body = Image.composite(shade, canvas, mask)
        canvas = Image.composite(body.point(lambda v: round(v * 0.45)), body, lip)
        # a bright rim on the edges facing the light
        rim = ImageChops.subtract(mask, ImageChops.offset(mask, -3 * SS, 3 * SS))
        rim = rim.filter(ImageFilter.GaussianBlur(1.2 * SS))
        canvas = ImageChops.lighter(canvas, rim.point(lambda a, k=level: round(a * min(1, k + 0.15))))

    # a dark glossy floor just under the mark, with a soft mirrored reflection of it
    floor = union.getbbox()[3] + 8 * SS
    above = canvas.crop((0, max(0, 2 * floor - size[1]), size[0], floor))
    mirror = above.transpose(Image.Transpose.FLIP_TOP_BOTTOM).filter(ImageFilter.GaussianBlur(2.5 * SS))
    depth = size[1] - floor
    falloff = Image.linear_gradient("L").resize((size[0], depth)).point(lambda v: round(255 - v))
    mirror = ImageChops.multiply(mirror.crop((0, 0, size[0], depth)), falloff.point(lambda v: round(v * 0.55)))
    # the floor is a little darker than the air above it, eased in so there is no hard step
    darker = Image.linear_gradient("L").resize((size[0], depth)).point(lambda v: round(255 - 95 * min(1, v / 90)))
    lower = ImageChops.multiply(canvas.crop((0, floor, size[0], size[1])), darker)
    canvas.paste(ImageChops.lighter(lower, mirror), (0, floor))
    # the floor's edge catches a little light under the mark
    edge = Image.new("L", size)
    ImageDraw.Draw(edge).line([(0, floor), (size[0], floor)], fill=90, width=SS)
    edge = ImageChops.multiply(edge, radial(size, (CENTER[0] * SS, floor), 520 * SS, 255, 0))
    canvas = ImageChops.lighter(canvas, edge.filter(ImageFilter.GaussianBlur(1.5 * SS)))

    # keep the words' corner calm: darken the left and the bottom-left
    fade = Image.linear_gradient("L").rotate(90, expand=True).resize(size)  # dark left -> light right
    fade = fade.point(lambda v: round(70 + 185 * (v / 255) ** 0.8))
    canvas = ImageChops.multiply(canvas, fade)

    banner = canvas.resize((WIDTH, HEIGHT), Image.Resampling.LANCZOS)
    banner.save(ASSETS / "discord-banner.png", optimize=True)
    print(f"Rendered assets/discord-banner.png ({WIDTH}x{HEIGHT})")


if __name__ == "__main__":
    main()
