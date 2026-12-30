#!/usr/bin/env python3
"""Renders a conch shell lying on sand, seen from straight above, with its shadow.  conch.py OUT_FOLDER [SAMPLES]     needs bpy, numpy, pillow"""
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from PIL import Image

SIZE = 384                          # of the picture; 3.7 units are its width
TURNS, GROW = 6.0, 0.105            # whorls, and how fast they widen


def spot(theta, phi):
    """A point of the shell: a loop around the axis that widens and sinks; phi goes once around the loop."""
    s, c, d = math.exp(GROW * theta), math.cos(phi), math.sin(phi)
    late = max(0.0, 1 + theta / 1.1) if theta > -1.1 else 0.0                 # the lip flares at the opening
    knob = max(0.0, math.cos(theta * 4)) ** 3 * math.exp(-((phi - 0.95) / 0.32) ** 2) * 0.24
    wide, down = 0.62 * (1 + 0.30 * late * max(0, c)), 0.52 if d > 0 else 1.55
    out = 0.46 + wide * c * (1.0 if d > 0 else 1 - 0.62 * d * d) + knob * 0.9
    up = -1.25 + down * d + knob * 0.55 + (0.25 * late * c if d > 0 else 0)
    ripple = 0.010 * math.sin(26 * phi) + 0.012 * math.sin(theta * 19)
    return (s * (out + ripple) * math.cos(theta), s * (out + ripple) * math.sin(theta), s * up)


def material():
    made = bpy.data.materials.new("shell")
    made.use_nodes = True
    nodes, links = made.node_tree.nodes, made.node_tree.links
    body = nodes["Principled BSDF"]
    noise, ramp, where, back, mix, bump = (nodes.new(k) for k in ("ShaderNodeTexNoise", "ShaderNodeValToRGB", "ShaderNodeTexCoord",
                                                                 "ShaderNodeNewGeometry", "ShaderNodeMixRGB", "ShaderNodeBump"))
    noise.inputs["Scale"].default_value, noise.inputs["Detail"].default_value = 3.2, 8
    links.new(where.outputs["Object"], noise.inputs[0])
    for place, color in ((0.36, (0.50, 0.25, 0.11, 1)), (0.60, (0.93, 0.76, 0.54, 1))):
        ramp.color_ramp.elements[0 if place < 0.5 else 1].position = place
        ramp.color_ramp.elements[0 if place < 0.5 else 1].color = color
    links.new(noise.outputs[0], ramp.inputs[0])
    links.new(ramp.outputs[0], mix.inputs[1])
    mix.inputs[2].default_value = (0.95, 0.36, 0.25, 1)                        # rosy inside
    links.new(back.outputs["Backfacing"], mix.inputs[0])
    links.new(mix.outputs[0], body.inputs["Base Color"])
    links.new(noise.outputs[0], bump.inputs["Height"])
    bump.inputs["Distance"].default_value = 0.05
    links.new(bump.outputs[0], body.inputs["Normal"])
    body.inputs["Roughness"].default_value = 0.35
    return made


def shell(spin, tilt, turn):
    along, around = 900, 120
    spots = [spot(-TURNS * 2 * math.pi * (1 - i / along), 2 * math.pi * j / around) for i in range(along + 1) for j in range(around)]
    faces = [(i * around + j, i * around + (j + 1) % around, (i + 1) * around + (j + 1) % around,
            (i + 1) * around + j) for i in range(along) for j in range(around)]
    mesh = bpy.data.meshes.new("shell")
    mesh.from_pydata(spots, [], [tuple(reversed(f)) for f in faces])
    mesh.shade_smooth()
    mesh.materials.append(material())
    thing = bpy.data.objects.new("shell", mesh)
    bpy.context.collection.objects.link(thing)
    from mathutils import Matrix
    thing.matrix_world = Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(math.radians(90) + tilt, 4, "X") @ Matrix.Rotation(spin, 4,
            "Z") @ Matrix.Translation((0, 0, 1.4))
    bpy.context.view_layer.update()
    thing.location.z -= min((thing.matrix_world @ v.co).z for v in mesh.vertices) + 0.12      # a little sunk into the sand
    return thing


def main():
    from crab import light_and_camera
    samples = int(sys.argv[2]) if len(sys.argv) > 2 else 256
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shell(*(math.radians(float(v)) for v in (sys.argv[3:6] if len(sys.argv) > 5 else (0, 8, 35))))
    scene = light_and_camera(samples, SIZE, SIZE, 3.7)
    path = os.path.join(tempfile.mkdtemp(), "conch.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    picture = Image.open(path).convert("RGBA")
    picture.save(os.path.join(sys.argv[1], "conch.png"), optimize=True)
    print("saved conch.png", np.asarray(picture)[..., 3].max())


main()
