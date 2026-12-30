#!/usr/bin/env python3
"""Renders a small weathered buoy with an empty board, tilted toward the viewer as in a picture book; the clock writes on the board.
buoy.py OUT_FOLDER [SAMPLES]     needs bpy, numpy, pillow. The lower edge of the hull fades out, as it lies under water."""
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from PIL import Image

from crab import light_and_camera

SIZE, WIDE = 640, 3.4               # pixels and units across the picture
LOOK = math.radians(62)             # from straight above toward the front


def paint(name, color, worn, amount=0.45, streaks=(3, 3, 3)):
    """Old paint: patches where the wood or the undercoat shows through."""
    made = bpy.data.materials.new(name)
    made.use_nodes = True
    nodes, links = made.node_tree.nodes, made.node_tree.links
    body = nodes["Principled BSDF"]
    where, stretch, noise, ramp, bump = (nodes.new(k) for k in ("ShaderNodeTexCoord", "ShaderNodeMapping", "ShaderNodeTexNoise", "ShaderNodeValToRGB",
            "ShaderNodeBump"))
    stretch.inputs["Scale"].default_value = streaks
    noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value, noise.inputs["Roughness"].default_value = 2.0, 12, 0.7
    links.new(where.outputs["Object"], stretch.inputs[0])
    links.new(stretch.outputs[0], noise.inputs[0])
    links.new(noise.outputs[0], ramp.inputs[0])
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = amount - 0.06, amount + 0.05
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = (*worn, 1), (*color, 1)
    links.new(ramp.outputs[0], body.inputs["Base Color"])
    links.new(ramp.outputs[0], bump.inputs["Height"])
    bump.inputs["Distance"].default_value = 0.015
    links.new(bump.outputs[0], body.inputs["Normal"])
    body.inputs["Roughness"].default_value = 0.6
    return made


def add(kind, material, place, size, turn=(0, 0, 0), soft=0.04, **more):
    getattr(bpy.ops.mesh, f"primitive_{kind}_add")(location=place, rotation=turn, **more)
    thing = bpy.context.object
    thing.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if soft:
        edge = thing.modifiers.new("soft", "BEVEL")
        edge.width, edge.segments = soft, 4
    bpy.ops.object.shade_smooth()
    thing.data.materials.append(material)
    return thing


def build():
    red, white = paint("red", (0.55, 0.045, 0.03), (0.30, 0.13, 0.08), 0.43), paint("white", (0.80, 0.76, 0.66), (0.42, 0.33, 0.25), 0.42)
    board, steel = paint("board", (0.84, 0.79, 0.67), (0.60, 0.49, 0.36), 0.40, (1.2, 14, 14)), paint("steel", (0.16, 0.15, 0.14), (0.28, 0.13, 0.06), 0.5)
    # The hull: a drum in three rings.
    for low, high, wide, material in ((-0.45, -0.02, 0.98, red), (-0.02, 0.20, 1.0, white), (0.20, 0.42, 0.96, red)):
        add("cylinder", material, (0, 0, (low + high) / 2), (wide, wide, (high - low) / 2), soft=0.05, vertices=96)
    add("torus", steel, (0, 0, 0.44), (1, 1, 1), soft=0, major_radius=0.80, minor_radius=0.035, major_segments=96)
    # The board faces the viewer; planks, a red frame, two posts and a small lamp on top.
    back = math.radians(90) - (math.pi / 2 - LOOK)
    up, out = np.array([0, math.cos(back), math.sin(back)]), np.array([0, -math.sin(back), math.cos(back)])
    middle = np.array([0, -0.30, 0.50]) + up * 0.66
    for side in (-0.78, 0.78):
        add("cylinder", steel, (side, *(middle - up * 0.35 - out * 0.10)[1:]), (0.055, 0.055, 0.85), (back - math.pi / 2, 0, 0), 0)
    for n in range(4):
        spot = middle + up * (n - 1.5) * 0.262
        add("cube", board, tuple(spot), (1.36, 0.127, 0.035), (back, 0, 0), 0.012)
    for n in (-1, 1):
        add("cube", red, tuple(middle + up * n * 0.565 + out * 0.03), (1.46, 0.045, 0.05), (back, 0, 0), 0.015)
        spot = middle + out * 0.03
        add("cube", red, (n * 1.42, *spot[1:]), (0.045, 0.60, 0.05), (back, 0, 0), 0.015)
    add("cylinder", steel, tuple(middle + up * 0.72 - out * 0.05), (0.09, 0.09, 0.10), (back - math.pi / 2, 0, 0), 0.02)
    lamp = add("uv_sphere", steel, tuple(middle + up * 0.88 - out * 0.05), (0.10, 0.10, 0.13), soft=0)
    glow = bpy.data.materials.new("lamp")
    glow.use_nodes = True
    body = glow.node_tree.nodes["Principled BSDF"]
    body.inputs["Base Color"].default_value = (1.0, 0.55, 0.20, 1)
    body.inputs["Emission Color"].default_value, body.inputs["Emission Strength"].default_value = (1.0, 0.50, 0.16, 1), 2.5
    lamp.data.materials.clear()
    lamp.data.materials.append(glow)


def main():
    samples = int(sys.argv[2]) if len(sys.argv) > 2 else 256
    bpy.ops.wm.read_factory_settings(use_empty=True)
    build()
    scene = light_and_camera(samples, SIZE, SIZE, WIDE)
    bpy.data.objects.remove(bpy.data.objects["Plane"])          # the floor that catches shadows: here is water
    sun = next(thing for thing in bpy.data.objects if thing.type == "LIGHT")
    sun.rotation_euler, sun.data.energy = (math.radians(52), 0, math.radians(38)), 1.8        # from the beach side, upper right
    scene.camera.rotation_euler = (LOOK, 0, 0)
    scene.camera.location = (0, -9 * math.sin(LOOK), 0.42 + 9 * math.cos(LOOK))
    path = os.path.join(tempfile.mkdtemp(), "buoy.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    dots = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32)
    rows = np.where(dots[..., 3].max(axis=1) > 8)[0]
    y = np.arange(SIZE)[:, None]
    x = (np.arange(SIZE)[None, :] / SIZE - 0.5) * WIDE
    water = rows[-1] - 0.36 * SIZE / WIDE + 0.24 * SIZE / WIDE * (np.sqrt(np.clip(1 - x ** 2, 0, 1)) - 1)      # the water stands around the hull in an arc
    dots[..., 3] *= 1 - np.clip((y - water) / 26, 0, 1)
    dots[..., :3] *= 1 - 0.55 * np.clip((y - water + 26) / 40, 0, 1)[..., None]
    Image.fromarray(dots.round().astype(np.uint8)).save(os.path.join(sys.argv[1], "buoy.png"), optimize=True)
    print("saved buoy.png, rows", rows[0], rows[-1])


main()
