"""Render the minimal grayscale Discord banner (assets/discord-banner.png). Requires Pillow.

Pure Apple / Linear minimalism: silky obsidian studio surface with a soft ambient radial glow,
zero clutter lines, and the crisp Discord Clyde tile paired cleanly beside the machined
Aperture E mark with generous negative space.
Grayscale on purpose so Exorion UI's Tint = "Accent" adapts it cleanly to every theme while
keeping the left and bottom-left dark and calm for the live server name and member count.
"""

import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from render_aperture import LAYERS

ASSETS = Path(__file__).resolve().parent
WIDTH, HEIGHT = 1200, 400
SS = 2  # 2x supersampling for razor-sharp edges

# Official Discord Clyde silhouette (viewBox 0 0 127.14 96.36), sampled as cubic Beziers
CLYDE_BEZIERS = (
    ((107.7, 8.07), (99.4, 4.27), (90.5, 1.47), (81.2, 0.0)),
    ((81.2, 0.0), (80.1, 2.0), (78.8, 4.6), (77.9, 6.7)),
    ((77.9, 6.7), (68.0, 5.2), (58.1, 5.2), (48.3, 6.7)),
    ((48.3, 6.7), (47.4, 4.6), (46.1, 2.0), (45.0, 0.0)),
    ((45.0, 0.0), (35.7, 1.47), (26.8, 4.27), (18.5, 8.07)),
    ((18.5, 8.07), (2.2, 32.5), (-2.2, 56.3), (0.0, 79.8)),
    ((0.0, 79.8), (11.1, 88.0), (21.9, 93.0), (32.5, 96.36)),
    ((32.5, 96.36), (35.1, 92.8), (37.4, 89.0), (39.4, 85.0)),
    ((39.4, 85.0), (35.6, 83.6), (32.0, 81.8), (28.6, 79.8)),
    ((28.6, 79.8), (29.5, 79.1), (30.4, 78.4), (31.2, 77.7)),
    ((31.2, 77.7), (52.1, 87.4), (74.9, 87.4), (95.5, 77.7)),
    ((95.5, 77.7), (96.3, 78.4), (97.2, 79.1), (98.1, 79.8)),
    ((98.1, 79.8), (94.7, 81.8), (91.1, 83.6), (87.3, 85.0)),
    ((87.3, 85.0), (89.3, 89.0), (91.6, 92.8), (94.2, 96.36)),
    ((94.2, 96.36), (104.8, 93.0), (115.6, 88.0), (126.7, 79.8)),
    ((126.7, 79.8), (129.3, 52.6), (122.4, 29.0), (107.7, 8.07)),
)


def sample_bezier(p0, p1, p2, p3, steps=24):
    pts = []
    for i in range(steps):
        t = i / steps
        mt = 1.0 - t
        x = (mt**3) * p0[0] + 3 * (mt**2) * t * p1[0] + 3 * mt * (t**2) * p2[0] + (t**3) * p3[0]
        y = (mt**3) * p0[1] + 3 * (mt**2) * t * p1[1] + 3 * mt * (t**2) * p2[1] + (t**3) * p3[1]
        pts.append((x, y))
    return pts


def radial(size, center, radius, inner, outer, power=2.0):
    """Smooth elliptical/circular light falloff rendered at 1/8 res and upscaled."""
    width, height = size
    small = Image.new("L", (width // 8, height // 8))
    pixels = []
    cx, cy = center[0] / 8, center[1] / 8
    rx = (radius[0] if isinstance(radius, tuple) else radius) / 8
    ry = (radius[1] if isinstance(radius, tuple) else radius) / 8
    for y in range(small.height):
        for x in range(small.width):
            d = min(1.0, (((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2) ** 0.5)
            t = (1.0 - d) ** power
            pixels.append(round(outer + (inner - outer) * t))
    small.putdata(pixels)
    return small.resize(size, Image.Resampling.BICUBIC)


def draw_clyde_mask(size, cx, cy, target_w):
    """Crisp antialiased mask of the Discord Clyde icon centered at (cx, cy)."""
    scale = target_w / 127.14
    ox = cx - 63.57 * scale
    oy = cy - 48.18 * scale
    pts = []
    for p0, p1, p2, p3 in CLYDE_BEZIERS:
        for x, y in sample_bezier(p0, p1, p2, p3, steps=24):
            pts.append((ox + x * scale, oy + y * scale))
    mask = Image.new("L", size, 0)
    draw = ImageDraw.Draw(mask)
    draw.polygon(pts, fill=255)
    for ex in (42.5, 84.64):
        ey = 53.0
        erx, ery = 10.6 * scale, 11.4 * scale
        draw.ellipse(
            (ox + ex * scale - erx, oy + ey * scale - ery, ox + ex * scale + erx, oy + ey * scale + ery),
            fill=0,
        )
    return mask


def main():
    size = (WIDTH * SS, HEIGHT * SS)

    # 1. Pure silky obsidian studio backdrop with a single soft ambient bloom behind the marks
    canvas = radial(size, (875 * SS, 165 * SS), (680 * SS, 380 * SS), 44, 8, power=2.3)
    top_light = radial(size, (920 * SS, -60 * SS), (560 * SS, 280 * SS), 38, 0, power=2.0)
    canvas = ImageChops.add(canvas, top_light)

    # 2. Sleek frosted-obsidian Discord tile (left of the Aperture E, clean generous spacing)
    tile_cx, tile_cy = 724 * SS, 198 * SS
    tile_w, tile_h = 132 * SS, 132 * SS
    tile_r = 30 * SS
    tile_box = (tile_cx - tile_w // 2, tile_cy - tile_h // 2, tile_cx + tile_w // 2, tile_cy + tile_h // 2)

    tile_mask = Image.new("L", size, 0)
    ImageDraw.Draw(tile_mask).rounded_rectangle(tile_box, radius=tile_r, fill=255)

    # Soft lift glow behind the tile
    tile_glow = tile_mask.filter(ImageFilter.GaussianBlur(42 * SS)).point(lambda v: round(v * 0.22))
    canvas = ImageChops.add(canvas, tile_glow)

    # Smooth smoked-glass vertical gradient fill
    tile_fill = Image.linear_gradient("L").resize((tile_w, tile_h)).point(lambda v: round(48 - 24 * (v / 255)))
    tile_layer = Image.new("L", size, 0)
    tile_layer.paste(tile_fill, (tile_box[0], tile_box[1]))
    canvas = Image.composite(tile_layer, canvas, tile_mask)

    # Subtle top-lit 1px glass edge around the tile (fades softly toward the bottom)
    tile_border = Image.new("L", size, 0)
    ImageDraw.Draw(tile_border).rounded_rectangle(tile_box, radius=tile_r, outline=140, width=2 * SS)
    border_fade = Image.linear_gradient("L").resize(size).point(lambda v: round(255 - 175 * (v / 255)))
    canvas = ImageChops.lighter(canvas, ImageChops.multiply(tile_border, border_fade))

    # Crisp Discord Clyde emblem centered in the tile
    clyde = draw_clyde_mask(size, tile_cx, tile_cy, 76 * SS)
    clyde_glow = clyde.filter(ImageFilter.GaussianBlur(14 * SS)).point(lambda v: round(v * 0.24))
    canvas = ImageChops.add(canvas, clyde_glow)
    clyde_shade = radial(size, (tile_cx + 12 * SS, tile_cy - 34 * SS), (118 * SS, 118 * SS), 252, 190, power=1.2)
    canvas = Image.composite(clyde_shade, canvas, clyde)

    # 3. Clean machined Aperture E mark on the right — no echo outlines, pure geometry
    mark_cx, mark_cy = 964, 198
    mark_h = 186
    scale = mark_h / (245 - 71)
    levels = (0.86, 0.82, 1.00, 0.78, 0.88)

    def to_banner(point):
        x, y = point
        return ((mark_cx + (x - 160) * scale) * SS, (mark_cy + (y - 158) * scale) * SS)

    union = Image.new("L", size, 0)
    layers = []
    for polygons in LAYERS:
        mask = Image.new("L", size, 0)
        draw = ImageDraw.Draw(mask)
        for polygon in polygons:
            draw.polygon([to_banner(p) for p in polygon], fill=255)
        layers.append(mask)
        union = ImageChops.lighter(union, mask)

    # Soft studio halo behind the mark
    for blur, strength in ((64, 0.24), (20, 0.16)):
        glow = union.filter(ImageFilter.GaussianBlur(blur * SS)).point(lambda a, s=strength: round(a * s))
        canvas = ImageChops.add(canvas, glow)

    # Smooth top-right studio lighting with crisp subtle bevels
    light = radial(size, (1080 * SS, 20 * SS), (540 * SS, 440 * SS), 255, 145, power=1.35)
    for mask, level in zip(layers, levels):
        shade = light.point(lambda v, k=level: round(v * k))
        lip = ImageChops.subtract(mask, ImageChops.offset(mask, 3 * SS, -3 * SS))
        body = Image.composite(shade, canvas, mask)
        canvas = Image.composite(body.point(lambda v: round(v * 0.56)), body, lip)
        rim = ImageChops.subtract(mask, ImageChops.offset(mask, -2 * SS, 2 * SS))
        rim = rim.filter(ImageFilter.GaussianBlur(0.8 * SS))
        canvas = ImageChops.lighter(canvas, rim.point(lambda a, k=level: round(a * min(1.0, k + 0.10))))

    # 4. Keep left and bottom-left calm and dark so the title and member count read cleanly
    left_fade = Image.linear_gradient("L").rotate(90, expand=True).resize(size)
    left_fade = left_fade.point(lambda v: round(72 + 183 * ((v / 255) ** 0.75)))
    canvas = ImageChops.multiply(canvas, left_fade)

    bot_fade = Image.linear_gradient("L").resize(size)
    bot_fade = bot_fade.point(lambda v: round(255 - 65 * ((v / 255) ** 2.4)))
    canvas = ImageChops.multiply(canvas, bot_fade)

    # Downscale with LANCZOS and add imperceptible 1-level dither so gradients stay banding-free
    banner = canvas.resize((WIDTH, HEIGHT), Image.Resampling.LANCZOS)
    rng = random.Random(42)
    px_data = list(banner.get_flattened_data() if hasattr(banner, "get_flattened_data") else banner.getdata())
    dithered = [max(0, min(255, p + rng.randint(-1, 1))) for p in px_data]
    banner.putdata(dithered)
    banner.save(ASSETS / "discord-banner.png", optimize=True)
    print(f"Rendered assets/discord-banner.png ({WIDTH}x{HEIGHT})")


if __name__ == "__main__":
    main()
