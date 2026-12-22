"""Rebuild the transparent Aperture theme PNGs. Requires Pillow."""

import math
import re
from pathlib import Path

from PIL import Image, ImageColor, ImageDraw, ImageFilter

ASSETS = Path(__file__).resolve().parent.parent / "assets"
SIZE = 160
SCALE = 2
VIEW = 224
LAYERS = (
    (((63, 140), (63, 100), (90, 71), (165, 71), (153, 84), (96, 84), (76, 106), (76, 127)),),
    (((257, 176), (257, 215), (229, 245), (154, 245), (166, 232), (223, 232), (244, 210), (244, 189)),),
    (((118, 103), (220, 103), (204, 129), (144, 129), (135, 149), (192, 149), (178, 173), (124, 173),
      (113, 194), (195, 194), (180, 220), (71, 220), (86, 193), (91, 193), (121, 129), (102, 129)),),
    (((118, 103), (220, 103), (215, 111), (124, 111), (109, 129), (102, 129)),
     ((86, 193), (91, 193), (121, 129), (129, 129), (89, 210), (77, 210))),
    (((147, 123), (208, 123), (204, 129), (144, 129)),
     ((136, 166), (182, 166), (178, 173), (132, 173)),
     ((115, 213), (184, 213), (180, 220), (112, 220))),
)


def mix(a, b, weight):
    return tuple(math.floor(x + (y - x) * weight + .5) for x, y in zip(a, b))


def luminance(rgb):
    values = (v / 255 for v in rgb)
    return sum(k * (v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4)
               for k, v in zip((.2126, .7152, .0722), values))


def paints(panel, accent, alt, text):
    bg = luminance(panel)
    light = bg > .5

    def readable(color):
        for i in range(13):
            candidate = mix(color, text, .065 * i)
            lum = luminance(candidate)
            if (max(bg, lum) + .05) / (min(bg, lum) + .05) >= 3:
                return candidate
        return text

    edge = readable(mix(alt, text, .40) if light else mix(alt, panel, .31))
    edge_hi = readable(mix(alt, text, .18) if light else mix(alt, accent, .26))
    body = readable(mix(accent, text, .53) if light else mix(accent, alt, .45))
    return (
        (edge_hi, edge), (edge, edge_hi),
        (mix(accent, text, .10 if light else .26), readable(accent), body),
        (readable(mix(accent, alt, .55) if light else mix(accent, text, .52)), readable(accent)),
        (mix(accent, text if light else panel, .65 if light else .50), body),
    )


def render(panel, accent, alt, text):
    size = SIZE * SCALE
    image = Image.new("RGBA", (size, size))
    for index, (polygons, stops) in enumerate(zip(LAYERS, paints(panel, accent, alt, text))):
        mask = Image.new("L", image.size)
        draw = ImageDraw.Draw(mask)
        for polygon in polygons:
            draw.polygon([((x - 48) * size / VIEW, (y - 46) * size / VIEW) for x, y in polygon], fill=255)
        if index == 2 and luminance(panel) <= .5:
            halo = Image.new("RGBA", image.size, accent)
            halo.putalpha(mask.filter(ImageFilter.GaussianBlur(5)).point(lambda a: round(a * .08)))
            image.alpha_composite(halo)
        left, top, right, bottom = mask.getbbox()
        width, height = right - left, bottom - top
        # Match the diagonal editable gradients on the Penpot logo.
        layer = Image.new("RGBA", (width, height))
        pixels = []
        for y in range(height):
            for x in range(width):
                position = min(1, max(0, ((x / width - .16) * .67 + y / height) / (1 + .67**2)))
                position *= len(stops) - 1
                first = min(int(position), len(stops) - 2)
                pixels.append(mix(stops[first], stops[first + 1], position - first) + (255,))
        layer.putdata(pixels)
        layer.putalpha(mask.crop((left, top, right, bottom)))
        image.alpha_composite(layer, (left, top))
    return image.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def main():
    source = (ASSETS.parent / "src" / "00_core.luau").read_text(encoding="utf-8")
    presets = re.findall(r'(\w+) = theme\(\{(.*?)\}\)', source, re.S)
    if not presets:
        raise ValueError("No built-in theme palettes found")
    output = ASSETS / "aperture"
    output.mkdir(exist_ok=True)
    for name, body in presets:
        slots = re.findall(r'"([0-9A-Fa-f]{6})"', body)
        if len(slots) != 10:
            raise ValueError(f"{name}: expected ten palette slots")
        colors = (ImageColor.getrgb("#" + slots[i]) for i in (1, 5, 6, 7))
        image = render(*colors)
        image.save(output / f"{name}.png", optimize=True)
    print(f"Rendered {len(presets)} transparent Aperture icons")


if __name__ == "__main__":
    main()
