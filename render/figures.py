#!/usr/bin/env python3
"""One picture with three looks for the large figures, to choose from: figures.py out.png    needs pillow, numpy, scipy and the fonts below"""
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import distance_transform_edt, gaussian_filter

W, H = 1920, 640
TIME, TOP, BASE = "10:50", 70, 440
GREEN, SAND = np.array([163, 204, 92]) / 255, (201, 146, 78)


def font(name, size):
    path = subprocess.run(["fc-match", "-f", "%{file}|%{index}", name], capture_output=True, text=True, check=True).stdout.split("|")
    made = ImageFont.truetype(path[0], size, index=int(path[1]) & 0xFFFF)
    if "[" in path[0]:
        made.set_variation_by_name(name.rsplit("=", 1)[1])
    return made


def sized(name, height):
    """The typeface at the size where a zero is so many pixels high."""
    box = font(name, 1000).getbbox("0")
    return font(name, round(1000 * height / (box[3] - box[1])))


def cells(face, wide, colon):
    """Middle of every sign, set flush right with room for PM."""
    widths = [colon if sign == ":" else wide for sign in TIME]
    x = W - 330 - sum(widths)
    for sign, width in zip(TIME, widths):
        yield sign, x + width / 2
        x += width


def mask(face, wide, colon, stroke=0):
    picture = Image.new("L", (W, H))
    draw = ImageDraw.Draw(picture)
    base = BASE - stroke
    for sign, x in cells(face, wide, colon):
        if sign == ":":
            r = max(stroke, 17)
            for y in (0.32, 0.72):
                middle = TOP + (BASE - TOP) * y
                draw.ellipse([x - r, middle - r, x + r, middle + r], fill=255)
        else:
            draw.text((x, base), sign, 255, face, "ms", stroke_width=stroke)
    return np.asarray(picture) / 255


def shade(light):
    return np.clip(light, 0, 1)[..., None] * GREEN


def tubes():
    shape = mask(sized("M PLUS 1:style=Thin", BASE - TOP - 24), 290, 150, 9)
    depth = distance_transform_edt(shape > 0.5)
    core = np.clip(depth / 13, 0, 1) ** 1.2
    body = shade(shape * (0.34 + 0.46 * core))
    body += (shape * core ** 4)[..., None] * np.array([0.12, 0.10, 0.12])
    return body + shade(0.50 * gaussian_filter(shape, 9) + 0.55 * gaussian_filter(shape, 34)) * 0.35


def clean():
    shape = mask(sized("M PLUS 1:style=Medium", BASE - TOP), 305, 150)
    return shade(shape * 0.82)


def flip():
    face = sized("Nimbus Sans Narrow:bold", 270)
    picture = Image.new("L", (W, H))
    draw = ImageDraw.Draw(picture)
    top, bottom, middle = TOP - 15, BASE + 15, (TOP + BASE) // 2
    for sign, x in cells(face, 285, 100):
        if sign == ":":
            for y in (0.32, 0.68):
                at = TOP + (BASE - TOP) * y
                draw.ellipse([x - 16, at - 16, x + 16, at + 16], fill=150)
            continue
        box = [x - 132, top, x + 132, bottom]
        draw.rounded_rectangle(box, 22, fill=24)
        draw.rounded_rectangle([box[0], top, box[2], middle], 22, fill=33)
        draw.rectangle([box[0], middle - 24, box[2], middle], fill=33)
        draw.text((x, middle + 135), sign, 215, face, "ms")
        draw.rectangle([box[0], middle - 3, box[2], middle + 3], fill=0)
        for side in (box[0], box[2] - 12):
            draw.rectangle([side, middle - 20, side + 12, middle + 20], fill=70)
    return shade(np.asarray(picture) / 255)


def main():
    sheet = Image.new("RGB", (W, H * 3 + 8), (60, 60, 60))
    looks = ((tubes, "M PLUS 1:style=Light", "1  Glowing tubes"), (clean, "M PLUS 1:style=Medium", "2  Plain and clean"),
             (flip, "Nimbus Sans Narrow:bold", "3  Flip clock"))
    for n, (make, face, name) in enumerate(looks):
        panel = Image.fromarray((np.clip(make(), 0, 1) * 255).astype(np.uint8))
        draw = ImageDraw.Draw(panel)
        draw.text((W - 100, BASE), "PM", (98, 122, 55), font(face, 100), "rs")
        draw.text((W - 100, BASE + 105), "Beach in 4 hours and 28 minutes", SAND, font(face, 62), "rs")
        draw.text((W - 100, BASE + 170), "3:20 PM to 5:05 PM", tuple(round(c * 0.8) for c in SAND), font(face, 48), "rs")
        draw.text((50, 530), name, (210, 210, 210), font("M PLUS 1:style=Medium", 54), "lt")
        sheet.paste(panel, (0, n * (H + 4)))
    sheet.save(sys.argv[1])


main()
