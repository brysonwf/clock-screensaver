#!/usr/bin/env python3
"""Renders the look "tubes": digits, colon, AM and PM as round tubes of tinted glass with a glowing line inside.
tubes.py OUT_FOLDER [SAMPLES] [VARIANT] [SIGN,SIGN]     needs the same as glass.py and the typeface M PLUS 1 (package fonts-mplus, Open Font License)"""
import os
import sys

FONT = "/usr/share/fonts/opentype/mplus/Mplus1-Thin.otf"
os.environ["CLOCK_FONT"], os.environ["CLOCK_LOOK"] = FONT, "uranium"
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bpy
import glass
from shapely import affinity
from shapely.geometry import Polygon
from shapely.ops import unary_union

TALL, NARROW = 0.56, 0.86       # height of a digit with its tube, and how much slimmer than the typeface
# Tint of the glass, its roughness, color and strength of the lamp, radius of the lamp, strength of the lights outside, glow in the air.
VARIANTS = {
    "clear": ((0.10, 0.34, 0.95), 0.02, (0.16, 0.50, 1.0), 2.6, 0.0110, 1.0, 0.22),
    "milky": ((0.16, 0.42, 1.00), 0.45, (0.10, 0.42, 1.0), 2.6, 0.0150, 0.5, 0.22),
    "ice": ((0.30, 0.60, 1.00), 0.12, (0.12, 0.46, 1.0), 2.0, 0.0170, 0.7, 0.22),
}


def lamp_light(color, power):
    """Bright and icy where the lamp faces us, deep blue and dim at its sides."""
    material = glass.surface("lamp", "ShaderNodeEmission")
    nodes, links = material.node_tree.nodes, material.node_tree.links
    shader = next(n for n in nodes if n.type == "EMISSION")
    facing, ramp = nodes.new("ShaderNodeLayerWeight"), nodes.new("ShaderNodeValToRGB")
    facing.inputs["Blend"].default_value = 0.5
    links.new(facing.outputs["Facing"], ramp.inputs[0])
    links.new(ramp.outputs[0], shader.inputs["Color"])
    first, last = ramp.color_ramp.elements
    first.color, last.position, last.color = (0.34, 0.72, 1.0, 1), 0.95, (*(v * 0.10 for v in color), 1)
    middle = ramp.color_ramp.elements.new(0.30)
    middle.color = (*(v * 0.55 for v in color), 1)
    shader.inputs["Strength"].default_value = power
    return material


def middle_line(text, tall):
    """The thin letters, so high that they are `tall` with the tube around them; the figure 0 sets the size."""
    zero = glass.figure("0", 1.0).bounds
    size = tall / (zero[3] - zero[1])
    shape = glass.figure(text, 1.0)
    left, _, right, _ = shape.bounds
    shape = affinity.translate(shape, -(left + right) / 2, -(zero[1] + zero[3]) / 2)
    return affinity.scale(shape, size * NARROW, size, origin=(0, 0))


def even(ring, step=0.001):
    """The same outline with points at even distances: bunched points leave marks on the tube."""
    count = max(12, round(ring.length / step))
    return [ring.interpolate(n / count, normalized=True) for n in range(count)]


def round_tube(line, radius):
    """A round body around the line; inner corners are eased so that the glass does not run into itself."""
    eased = line.buffer(radius, 24).buffer(-radius * 0.98, 24)
    core = radius * 0.13                                     # round ends: take a little off all around and put it back
    eased = eased.buffer(-core, 24).buffer(core, 24)
    parts = [Polygon(even(p.exterior), [even(hole) for hole in p.interiors]) for p in getattr(eased, "geoms", [eased])]
    return glass.solid(unary_union(parts).buffer(radius * 0.98, 24), radius * 0.98, 0.0)


def tube(line, radius, lamp):
    return [("glass", round_tube(line, radius)), ("core", round_tube(line, lamp))]


def colon(radius, lamp):
    from shapely.geometry import MultiPoint
    line = MultiPoint([(0, -0.19 * TALL), (0, 0.19 * TALL)]).buffer(0.004)
    return tube(line, radius * 1.05, lamp * 1.2)


def main():
    folder, samples = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 256
    tint, rough, lamp, power, thin, outside, air = VARIANTS[sys.argv[3] if len(sys.argv) > 3 else "ice"]
    only = sys.argv[4].split(",") if len(sys.argv) > 4 else [*"0123456789", "colon", "am", "pm"]
    os.makedirs(folder, exist_ok=True)
    scene, camera, looks = glass.set_up(samples)
    scene.render.threads_mode, scene.render.threads = "FIXED", max(1, os.cpu_count() - 2)
    looks["glass"] = glass.surface("blue", "ShaderNodeBsdfGlass", Color=(*tint, 1), Roughness=rough, IOR=1.45)
    looks["core"] = lamp_light(lamp, power)
    for box in bpy.data.lights:
        box.color, box.energy = (0.75, 0.88, 1.0), box.energy * outside * 0.35
    glass.HALO = air
    for sign in only:
        if sign in ("am", "pm"):
            first, last = (middle_line(letter, 0.125 - 0.018) for letter in sign.upper())
            gap = (first.bounds[2] - last.bounds[0] + 0.036) / 2
            word = unary_union([affinity.translate(first, -gap), affinity.translate(last, gap)])
            parts, box = tube(word, 0.009, thin * 0.36), (-0.3, -0.2, 0.3, 0.2)
        elif sign == "colon":
            parts, box = colon(0.027, thin), glass.DIGIT_BOX
        else:
            parts, box = tube(middle_line(sign, TALL - 0.054), 0.027, thin), glass.DIGIT_BOX
        name = sign if len(sign) == 2 else "digit-" + sign
        glass.finish(glass.shoot(scene, camera, looks, parts, box), name, folder, (0.10, 0.36, 1.0))


main()
