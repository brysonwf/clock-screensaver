#!/usr/bin/env python3
"""Renders every look and puts one whole clock per look into a folder to choose from: looks.py OUT_FOLDER [SAMPLES] [LOOK,LOOK]"""
import math
import os
import re
import subprocess
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
WIDTH, HEIGHT = 3840, 2160
R = round(HEIGHT * 0.42)
DIM = (32, 37, 31)
HOUR, MINUTE, SECOND = 7, 52, 18


def put(canvas, part, angle=0.0, at=(0, 0), pivot=(0.5, 0.5)):
    """Pastes a part turned clockwise about its pivot, which lies at `at` (in dial radii, y down) from the middle."""
    part = part.resize((round(part.width * R / 1000), round(part.height * R / 1000)), Image.LANCZOS)
    side = 2 * max(part.size)
    sheet = Image.new("RGBA", (side, side))
    sheet.paste(part, (round(side / 2 - part.width * pivot[0]), round(side / 2 - part.height * pivot[1])))
    sheet = sheet.rotate(-angle, Image.BICUBIC)
    canvas.paste(sheet, (round(WIDTH / 2 + at[0] * R - side / 2), round(HEIGHT / 2 + at[1] * R - side / 2)), sheet)


def clock(folder, lit):
    canvas = Image.new("RGB", (WIDTH, HEIGHT))
    stone = os.path.exists(f"{folder}/dial.png")
    if stone:
        put(canvas, Image.open(f"{folder}/dial.png"))
    draw = ImageDraw.Draw(canvas)
    big = ImageFont.truetype("LiberationSerif-Bold.ttf", round(R * 0.21))
    small = ImageFont.truetype("Hack-Regular.ttf", round(R * 0.07))
    for i in range(60):
        a = math.radians(i * 6)
        # The whole ring glows a little; the segments near the minute hand are the bright ones.
        away = min((i - MINUTE) % 60, (MINUTE - i) % 60)
        level = 0.20 + (0.50 if stone else 0.80) * math.exp(-((away / 2.6) ** 2))
        color = tuple(round(c * level) for c in lit)
        near = 1 - (0.055 if i % 5 == 0 else 0.032)
        ends = [(WIDTH / 2 + math.sin(a) * d * R, HEIGHT / 2 - math.cos(a) * d * R) for d in (near, 1)]
        draw.line(ends, fill=color, width=round(R * 0.02))
    for reach, share in ((0.006, 0.25),) if stone else ((0.010, 0.9), (0.030, 0.8)):
        soft = canvas.filter(ImageFilter.GaussianBlur(R * reach))
        canvas.paste(ImageChops.add(canvas, soft.point(lambda v, share=share: round(v * share))))
    for k in range(12):
        a = math.radians(k * 30)
        x, y = math.sin(a), -math.cos(a)
        draw.text((WIDTH / 2 + x * R * 0.885, HEIGHT / 2 + y * R * 0.885), str(k * 5 or 60), DIM if k != MINUTE // 5 else lit, small, "mm")
        if k != HOUR:
            draw.text((WIDTH / 2 + x * R * 0.695, HEIGHT / 2 + y * R * 0.695), str(k or 12), DIM, big, "mm")
    a = math.radians(HOUR * 30)
    put(canvas, Image.open(f"{folder}/{HOUR}.png"), at=(math.sin(a) * 0.695, -math.cos(a) * 0.695))
    turns = (("hour", HOUR * 30 + MINUTE / 2), ("minute", MINUTE * 6), ("second", SECOND * 6))
    for name, angle in turns:
        put(canvas, Image.open(f"{folder}/{name}.png"), angle, pivot=(0.5, 1 / 1.3))
    put(canvas, Image.open(f"{folder}/hub.png"))
    return canvas


def main():
    out, samples = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "256"
    with open(os.path.join(HERE, "glass.py"), encoding="utf-8") as handle:
        looks = re.findall(r'^    "(\w+)": \(\(', handle.read(), re.MULTILINE)
    if len(sys.argv) > 3:
        looks = sys.argv[3].split(",")
    sheet = Image.new("RGB", (1920, 1080))
    for n, look in enumerate(looks):
        parts = os.path.join(out, "parts", look)
        subprocess.run([sys.executable, os.path.join(HERE, "glass.py"), parts, samples, f"hour,minute,second,hub,dial,{HOUR}"], check=True, env={**os.environ, "CLOCK_LOOK": look})
        picture = clock(parts, (150, 255, 70) if look == "uranium" else (105, 255, 75))
        picture.save(os.path.join(out, f"{n + 1}-{look}.png"))
        sheet.paste(picture.resize((960, 540), Image.LANCZOS), (n % 2 * 960, n // 2 * 540))
    sheet.save(os.path.join(out, "all-looks.png"))
    print("done:", out)


main()
