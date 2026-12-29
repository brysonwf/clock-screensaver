#!/usr/bin/env python3
"""Renders the upper edge of the beach from straight above: dunes with sea grass and one wooden walkway with a bit of fence. Its left and right ends meet.
dunes.py OUT_FOLDER [SAMPLES] [PIXELS_PER_UNIT] [TUFTS]     needs bpy, numpy, pillow. The lower edge fades out, so it lies on the plain sand of coast.py."""
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from PIL import Image

from coast import Ground, sand, set_up

LONG, HIGH = 8.0, 1.6          # size of the strip; 2 units are one tile of sand
WALK = 1.2                      # where the walkway lies, from the middle
END = -0.12                     # nothing stands below this line, seen from the middle: the test in test-rules.js relies on it


def paint(name, color, rough=0.8, speckle=0.0):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    body = material.node_tree.nodes["Principled BSDF"]
    body.inputs["Base Color"].default_value, body.inputs["Roughness"].default_value = (*color, 1), rough
    if speckle:
        nodes, links = material.node_tree.nodes, material.node_tree.links
        info, ramp = nodes.new("ShaderNodeObjectInfo"), nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].color = (*(v * (1 - speckle) for v in color), 1)
        ramp.color_ramp.elements[1].color = (*(min(1, v * (1 + speckle)) for v in color), 1)
        links.new(info.outputs["Random"], ramp.inputs[0])
        links.new(ramp.outputs[0], body.inputs["Base Color"])
    return material


def rise(x, y):
    """Height of the dunes: a ridge along the upper edge, uneven, open at the walkway."""
    turn = 2 * math.pi * x / LONG
    foot = -0.07 + 0.09 * math.sin(2 * turn + 1) + 0.06 * math.sin(3 * turn + 2) + 0.04 * math.sin(7 * turn)
    up = np.clip((y - foot) / 0.75, 0, 1)
    lumps = 0.75 + 0.25 * np.sin(5 * turn + 5 * y) * np.cos(2 * turn - 4 * y + 1)
    path = 1 - 0.85 * np.exp(-((x - WALK) / 0.30) ** 2)
    return 0.42 * up * up * (3 - 2 * up) * lumps * path


def hills(material):
    nx, ny = 800, 140
    xs, ys = np.linspace(-LONG / 2 - 1, LONG / 2 + 1, nx), np.linspace(-HIGH / 2 - 0.6, HIGH / 2 + 0.6, ny)
    spots = [(x, y, float(rise(x, y))) for y in ys for x in xs]
    faces = [(j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i) for j in range(ny - 1) for i in range(nx - 1)]
    mesh = bpy.data.meshes.new("hills")
    mesh.from_pydata(spots, [], faces)
    mesh.shade_smooth()
    mesh.materials.append(material)
    bpy.context.collection.objects.link(bpy.data.objects.new("hills", mesh))


def tuft(rng, material):
    """A clump of sea grass: thin bent blades that lean to all sides."""
    spots, faces = [], []
    for _ in range(26):
        turn, long, lean = rng.uniform(0, 2 * math.pi), rng.uniform(0.09, 0.20), rng.uniform(0.35, 1.0)
        out, side, start = np.array([math.cos(turn), math.sin(turn)]), np.array([-math.sin(turn), math.cos(turn)]) * 0.0035, rng.normal(0, 0.012, 2)
        first = len(spots)
        for k in range(4):
            share = k / 3
            middle, up = start + out * long * lean * share ** 1.5, long * (share - 0.35 * lean * share * share)
            for way in (-1, 1):
                spots.append((*(middle + way * side * (1 - 0.8 * share)), up))
        faces += [(first + 2 * k, first + 2 * k + 1, first + 2 * k + 3, first + 2 * k + 2) for k in range(3)]
    mesh = bpy.data.meshes.new("tuft")
    mesh.from_pydata(spots, [], faces)
    mesh.materials.append(material)
    return mesh


def grass(rng, count):
    kinds = [tuft(rng, paint(f"grass{n}", color, 0.7, 0.35)) for n, color in enumerate([(0.17, 0.20, 0.10), (0.24, 0.23, 0.11), (0.33, 0.27, 0.13)] * 3)]
    placed = 0
    while placed < count:
        x, y = rng.uniform(-LONG / 2, LONG / 2), rng.uniform(-HIGH / 2, HIGH / 2 + 0.2)
        high = float(rise(x, y))
        if high < 0.05 or rng.random() > high * 3.2 or abs(x - WALK) < 0.24:
            continue
        size = rng.uniform(0.6, 1.25)
        if y - 0.24 * size < END:                           # its longest blade would reach too far down
            continue
        turn, mesh = rng.uniform(0, 6.28), kinds[rng.integers(len(kinds))]
        for shift in (-LONG, 0, LONG):                      # again beyond both ends, so that nothing is cut there
            if abs(x + shift) < LONG / 2 + 0.6:
                thing = bpy.data.objects.new("tuft", mesh)
                thing.location, thing.scale, thing.rotation_euler = (x + shift, y, high), (size,) * 3, (0, 0, turn)
                bpy.context.collection.objects.link(thing)
        placed += 1


def box(place, size, material, turn=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=place, rotation=(0, 0, turn))
    bpy.context.object.scale = size
    bpy.context.object.data.materials.append(material)


def walkway(rng):
    wood, post = paint("wood", (0.30, 0.25, 0.20), 0.8, 0.30), paint("post", (0.24, 0.20, 0.16), 0.8, 0.2)
    bottom, step = END + 0.03, 0.052
    for n in range(int((HIGH / 2 + 0.3 - bottom) / step)):
        y = bottom + n * step
        box((WALK + rng.normal(0, 0.004), y, 0.10 + 0.10 * max(0, min(1, y - bottom))), (0.30, 0.042, 0.02), wood, rng.normal(0, 0.012))
    for side in (-1, 1):
        for n in range(6):
            box((WALK + side * 0.165, bottom + 0.05 + n * 0.24, 0.16), (0.026, 0.026, 0.34), post)
        box((WALK + side * 0.165, bottom + 0.65, 0.33), (0.018, 1.30, 0.018), post)
        for n in range(26):                                 # sand fence along the foot of the dunes, a little out of line
            x = WALK + side * (0.24 + n * 0.050)
            box((x, bottom + 0.06 + 0.05 * math.sin(n * 0.35 + side), 0.06), (0.016, 0.008, 0.12), post, rng.normal(0, 0.2))


def main():
    samples, pixels, tufts = (int(v) for v in (sys.argv[2:5] if len(sys.argv) > 4 else (96, 512, 1300)))
    scene, plane = set_up(samples, pixels)
    bpy.data.objects.remove(plane)
    scene.render.resolution_x, scene.render.resolution_y = round(LONG * pixels), round(HIGH * pixels)
    scene.camera.data.ortho_scale = LONG
    scene.cycles.use_denoising = False
    ground, rng = Ground(LONG, 2.0), np.random.default_rng(7)
    color, height, rough = sand(ground, "soft")
    ground.put(color, ground.body.inputs["Base Color"])
    ground.put(rough, ground.body.inputs["Roughness"])
    bump = ground.nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = 1.0
    ground.put(height, bump.inputs["Height"])
    ground.links.new(bump.outputs[0], ground.body.inputs["Normal"])
    hills(ground.material)
    grass(rng, tufts)
    walkway(rng)
    path = os.path.join(tempfile.mkdtemp(), "dunes.exr")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    picture = bpy.data.images.load(path)
    picture.colorspace_settings.name = "Non-Color"
    light = np.array(picture.pixels[:], dtype=np.float32).reshape(picture.size[1], picture.size[0], -1)[::-1, :, :3]
    os.remove(path)
    shown = 1 - np.exp(-np.maximum(light, 0) * 1.1)
    shown = np.where(shown <= 0.0031308, shown * 12.92, 1.055 * np.power(np.maximum(shown, 1e-9), 1 / 2.4) - 0.055)
    up = np.linspace(1, 0, light.shape[0])
    seen = np.clip(up / 0.16, 0, 1)
    alpha = np.broadcast_to((seen * seen * (3 - 2 * seen))[:, None, None], (*light.shape[:2], 1))
    Image.fromarray(np.clip(np.round(np.dstack([shown, alpha]) * 255), 0, 255).astype(np.uint8)).save(os.path.join(sys.argv[1], "dunes.png"), optimize=True)
    print("saved dunes")


main()
