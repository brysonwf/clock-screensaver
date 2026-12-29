#!/usr/bin/env python3
"""Renders a small ghost crab from straight above that walks sideways: one row of pictures, a full step.  crab.py OUT_FOLDER [SAMPLES]     needs bpy, numpy, pillow"""
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Vector
from PIL import Image

STEPS, WIDE, HIGH = 16, 256, 160     # pictures in the row, size of one; 2.56 units are its width


def shell(color, name, rough=0.42):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    body = nodes["Principled BSDF"]
    speck, ramp, bump = (nodes.new(k) for k in ("ShaderNodeTexNoise", "ShaderNodeValToRGB", "ShaderNodeBump"))
    speck.inputs["Scale"].default_value, speck.inputs["Detail"].default_value = 9, 6
    ramp.color_ramp.elements[0].position, ramp.color_ramp.elements[1].position = 0.35, 0.65
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = (*(v * 0.55 for v in color), 1), (*color, 1)
    links.new(speck.outputs[0], ramp.inputs[0])
    links.new(ramp.outputs[0], body.inputs["Base Color"])
    links.new(speck.outputs[0], bump.inputs["Height"])
    bump.inputs["Distance"].default_value = 0.02
    links.new(bump.outputs[0], body.inputs["Normal"])
    body.inputs["Roughness"].default_value = rough
    return material


def ball(place, size, material, turn=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, location=place, rotation=turn)
    thing = bpy.context.object
    thing.scale = size
    bpy.ops.object.shade_smooth()
    thing.data.materials.append(material)
    return thing


def limb(points, widths, material):
    """A jointed limb: thicker and thinner along its way."""
    curve = bpy.data.curves.new("limb", "CURVE")
    curve.dimensions, curve.bevel_depth, curve.bevel_resolution, curve.use_fill_caps = "3D", 1.0, 5, True
    line = curve.splines.new("POLY")
    line.points.add(len(points) - 1)
    for spot, place, width in zip(line.points, points, widths):
        spot.co, spot.radius = (*place, 1), width
    thing = bpy.data.objects.new("limb", curve)
    thing.data.materials.append(material)
    bpy.context.collection.objects.link(thing)


def crab(phase):
    """The crab looks down the picture and walks to the right. phase 0 to 1 = one full step."""
    back, pale, dark = shell((0.62, 0.47, 0.29), "back"), shell((0.74, 0.62, 0.44), "legs"), shell((0.012, 0.010, 0.010), "eyes", 0.08)
    lift = 0.50 + 0.018 * math.sin(4 * math.pi * phase)
    body = ball((0, 0, lift), (0.44, 0.31, 0.21), back)
    box = body.modifiers.new("box", "CAST")
    box.cast_type, box.factor = "CUBOID", 0.45      # ghost crabs are nearly square
    for side in (-1, 1):
        limb([(side * 0.15, -0.25, lift + 0.11), (side * 0.19, -0.31, lift + 0.33)], [0.030, 0.026], pale)
        ball((side * 0.195, -0.315, lift + 0.37), (0.048, 0.048, 0.085), dark)
        for n in range(4):
            along = (phase + (n % 2) * 0.5 + (0.25 if side > 0 else 0)) % 1
            forward, up = (1 - along / 0.6 * 2, 0) if along < 0.6 else ((along - 0.6) / 0.4 * 2 - 1, math.sin((along - 0.6) / 0.4 * math.pi))
            y = -0.20 + n * 0.17
            foot = Vector((side * (0.98 - 0.05 * abs(n - 1.5)) + 0.13 * forward, y * 2.0 + 0.02, 0.02 + 0.15 * up))
            hip = Vector((side * 0.38, y, lift - 0.04))
            knee = hip.lerp(foot, 0.50) + Vector((0, 0, 0.30 + 0.05 * up))
            ankle = knee.lerp(foot, 0.58) + Vector((side * 0.05, 0, 0.03))
            limb([hip, hip.lerp(knee, 0.5) + Vector((0, 0, 0.02)), knee, ankle, foot], [0.040, 0.062, 0.042, 0.032, 0.006], pale)
        # Claws held in front, one larger than the other as in the real animal.
        big, sway = (1.25 if side > 0 else 0.95), 0.015 * math.sin(2 * math.pi * phase + side)
        elbow, wrist = (side * 0.56, -0.42, lift - 0.06 + sway), (side * 0.40, -0.62, lift - 0.17 + sway)
        limb([(side * 0.32, -0.24, lift - 0.06), elbow, wrist], [0.05, 0.062, 0.050], pale)
        ball((side * 0.29, -0.68, lift - 0.19 + sway), (0.135 * big, 0.075 * big, 0.090 * big), pale)
        for bend in (1, -1):
            x, z = side * (0.29 - 0.10 * big), lift - 0.19 + sway
            tip = (side * (0.29 - 0.27 * big), -0.74, z + 0.015 * bend)
            limb([(x, -0.70, z + 0.035 * bend), ((x + tip[0]) / 2, -0.74, z + 0.060 * bend * big), tip], [0.040 * big, 0.028 * big, 0.006], pale)


def light_and_camera(samples, wide, high, across):
    """Warm light from the left, a camera straight above, and a floor that only catches shadows."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    chosen = bpy.context.preferences.addons["cycles"].preferences
    chosen.compute_device_type = "OPTIX"
    chosen.get_devices()
    for device in chosen.devices:
        device.use = device.type == "OPTIX"
    scene.cycles.device, scene.cycles.samples = "GPU", samples
    scene.render.threads_mode, scene.render.threads = "FIXED", max(1, os.cpu_count() - 2)
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = wide, high
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("night")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.25, 0.42, 0.75, 1)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.30
    ground = bpy.ops.mesh.primitive_plane_add(size=8)
    bpy.context.object.is_shadow_catcher = bool(ground)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.data.color = 2.3, 0.15, (1.0, 0.93, 0.82)
    sun.rotation_euler = (math.radians(20), math.radians(-24), 0)
    bpy.context.collection.objects.link(sun)
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type, camera.data.ortho_scale = "ORTHO", across
    camera.location = (0, -0.05, 8)
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    return scene


def picture(phase, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    crab(phase)
    scene = light_and_camera(samples, WIDE, HIGH, 2.56)
    path = os.path.join(tempfile.mkdtemp(), "crab.png")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return Image.open(path).convert("RGBA")


def main():
    samples = int(sys.argv[2]) if len(sys.argv) > 2 else 128
    row = Image.new("RGBA", (WIDE * STEPS, HIGH))
    for n in range(STEPS):
        row.paste(picture(n / STEPS, samples), (n * WIDE, 0))
    row.save(os.path.join(sys.argv[1], "crab.png"), optimize=True)
    print("saved crab.png", np.asarray(row).max())


if __name__ == "__main__":
    main()
