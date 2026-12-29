#!/usr/bin/env python3
"""Renders beach sand and night ocean seen from straight above, as square tiles that repeat without a seam in both directions.
coast.py OUT_FOLDER KIND VARIANT [SAMPLES] [PIXELS]     KIND: sand or ocean      needs bpy, numpy, pillow. All surfaces are computed, no photos."""
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from PIL import Image

WIDE = 2.0                      # size of a tile
# Sand: dark grain, light grain, size of the grains, height of the wind ripples, ripples per tile, how much they bend.
SAND = {
    "soft": ((0.30, 0.170, 0.075), (0.72, 0.47, 0.235), 70, 0.30, 17, 5.0),
    "ripples": ((0.30, 0.165, 0.070), (0.74, 0.47, 0.225), 70, 0.60, 13, 7.0),
}
# Ocean: color of the deep, color where light comes through, size of the waves, their steepness, roughness.
OCEAN = {
    "calm": ((0.002, 0.016, 0.055), (0.008, 0.085, 0.260), 2.6, 0.55, 0.14),
    "chop": ((0.002, 0.014, 0.050), (0.008, 0.090, 0.280), 4.0, 0.80, 0.10),
}


class Ground:
    """A flat ground whose look comes from nodes."""

    def __init__(self, wide=WIDE, high=WIDE):
        self.wide, self.high = wide, high
        self.material = bpy.data.materials.new("ground")
        self.material.use_nodes = True
        self.nodes, self.links = self.material.node_tree.nodes, self.material.node_tree.links
        self.body = self.nodes["Principled BSDF"]
        place = self.add("ShaderNodeSeparateXYZ", self.add("ShaderNodeTexCoord").outputs["Object"])
        self.x, self.y = place.outputs[0], place.outputs[1]

    def rolled(self, value, long, stretch):
        """The tile rolled up in a space of four dimensions, so that opposite edges meet."""
        turn, far = self.math("MULTIPLY", value, 2 * math.pi / long), stretch * long / (2 * math.pi)
        return self.math("MULTIPLY", self.math("COSINE", turn), far), self.math("MULTIPLY", self.math("SINE", turn), far)

    def add(self, kind, *inputs, **settings):
        node = self.nodes.new(kind)
        for key, value in settings.items():
            setattr(node, key, value)
        for socket, value in zip(node.inputs, inputs):
            self.put(value, socket)
        return node

    def put(self, value, socket):
        if hasattr(value, "links"):
            self.links.new(value, socket)
        else:
            socket.default_value = value

    def math(self, operation, *inputs):
        return self.add("ShaderNodeMath", *inputs, operation=operation).outputs[0]

    def noise(self, scale, detail=4, rough=0.55, stretch=1.0, shift=0.0):
        """stretch > 1 makes long shapes that lie across the picture."""
        (a, b), (c, d) = self.rolled(self.x, self.wide, 1.0), self.rolled(self.y, self.high, stretch)
        node = self.nodes.new("ShaderNodeTexNoise")
        node.noise_dimensions = "4D"
        self.put(self.add("ShaderNodeCombineXYZ", a, b, self.math("ADD", c, shift)).outputs[0], node.inputs["Vector"])
        self.put(d, node.inputs["W"])
        for name, value in (("Scale", scale), ("Detail", detail), ("Roughness", rough)):
            node.inputs[name].default_value = value
        return node.outputs[0]

    def step(self, value, low, high):
        node = self.add("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        self.put(value, node.inputs["Value"])
        node.inputs["From Min"].default_value, node.inputs["From Max"].default_value = low, high
        return node.outputs["Result"]

    def mix(self, share, a, b):
        node = self.nodes.new("ShaderNodeMix")
        node.data_type = "RGBA"
        colors = [s for s in node.inputs if s.type == "RGBA"]
        self.put(share, node.inputs[0])
        for value, socket in zip((a, b), colors):
            self.put((*value, 1) if isinstance(value, tuple) else value, socket)
        return next(s for s in node.outputs if s.type == "RGBA")

    def blend(self, share, a, b):
        return self.math("ADD", self.math("MULTIPLY", a, self.math("SUBTRACT", 1.0, share)), self.math("MULTIPLY", b, share))


def sand(g, variant):
    """Color, height and roughness of dry sand with wind ripples."""
    dark, light, grain, ripple, count, bend = SAND[variant]
    grains = g.step(g.noise(grain, 3, 0.7), 0.36, 0.66)
    color = g.mix(grains, dark, light)
    color = g.mix(g.math("MULTIPLY", g.step(g.noise(2.2, 4, 0.55, 1, 3), 0.35, 0.75), 0.40), color, tuple(v * 0.5 for v in dark))
    bent = g.math("ADD", g.math("MULTIPLY", g.y, count * 2 * math.pi / WIDE), g.math("MULTIPLY", g.noise(1.3, 3, 0.5, 1, 11), 2 * math.pi * bend / 2))
    strong = g.step(g.noise(1.8, 2, 0.5, 1, 15), 0.35, 0.65)
    height = g.math("MULTIPLY", g.math("MULTIPLY", g.math("SINE", bent), strong), ripple * 0.016)
    height = g.math("ADD", height, g.math("MULTIPLY", g.noise(grain * 0.8, 3, 0.7, 1, 5), 0.010))
    return color, g.math("ADD", height, g.math("MULTIPLY", g.noise(5, 4, 0.5, 1, 9), 0.04)), 0.85


def ocean(g, variant):
    deep, bright, size, steep, rough = OCEAN[variant]
    swell = g.noise(size, 3, 0.45, 2.2)
    waves = g.math("ADD", g.math("MULTIPLY", swell, 0.16), g.math("MULTIPLY", g.noise(size * 4, 3, 0.5, 1.8, 7), 0.04))
    return g.mix(g.step(swell, 0.42, 0.72), deep, bright), g.math("MULTIPLY", waves, steep), rough


def set_up(samples, pixels):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    chosen = bpy.context.preferences.addons["cycles"].preferences
    chosen.compute_device_type = "OPTIX"
    chosen.get_devices()
    for device in chosen.devices:
        device.use = device.type == "OPTIX"
    scene.cycles.device = "GPU"
    scene.cycles.samples, scene.cycles.use_denoising = samples, False
    scene.render.threads_mode, scene.render.threads = "FIXED", max(1, os.cpu_count() - 2)
    scene.view_settings.view_transform = "Raw"
    scene.render.image_settings.file_format, scene.render.image_settings.color_depth = "OPEN_EXR", "32"
    scene.render.resolution_x, scene.render.resolution_y = pixels, pixels
    # A dim sky, brighter toward the horizon, and a low moon-like light from the left.
    scene.world = bpy.data.worlds.new("sky")
    scene.world.use_nodes = True
    sky = scene.world.node_tree
    ramp, where, split = (sky.nodes.new(k) for k in ("ShaderNodeValToRGB", "ShaderNodeTexCoord", "ShaderNodeSeparateXYZ"))
    sky.links.new(where.outputs["Generated"], split.inputs[0])
    sky.links.new(split.outputs[2], ramp.inputs[0])
    sky.links.new(ramp.outputs[0], sky.nodes["Background"].inputs["Color"])
    ramp.color_ramp.elements[0].color, ramp.color_ramp.elements[1].color = (0.55, 0.75, 1.0, 1), (0.03, 0.06, 0.12, 1)
    sky.nodes["Background"].inputs["Strength"].default_value = 0.7
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.data.color = 2.6, 0.06, (1.0, 0.95, 0.88)
    sun.rotation_euler = (math.radians(50), math.radians(-35), 0)
    bpy.context.collection.objects.link(sun)
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type, camera.data.ortho_scale = "ORTHO", WIDE
    camera.location = (0, 0, 10)
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    bpy.ops.mesh.primitive_plane_add(size=20)
    return scene, bpy.context.object


def main():
    folder, kind, variant = sys.argv[1:4]
    samples, pixels = (int(v) for v in (sys.argv[4:6] if len(sys.argv) > 5 else (256, 1024)))
    os.makedirs(folder, exist_ok=True)
    scene, plane = set_up(samples, pixels)
    ground = Ground()
    color, height, rough = {"sand": sand, "ocean": ocean}[kind](ground, variant)
    ground.put(color, ground.body.inputs["Base Color"])
    ground.put(rough, ground.body.inputs["Roughness"])
    bump = ground.nodes.new("ShaderNodeBump")
    bump.inputs["Distance"].default_value = 1.0
    ground.put(height, bump.inputs["Height"])
    ground.links.new(bump.outputs[0], ground.body.inputs["Normal"])
    plane.data.materials.append(ground.material)
    path = os.path.join(tempfile.mkdtemp(), "tile.exr")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    picture = bpy.data.images.load(path)
    picture.colorspace_settings.name = "Non-Color"
    light = np.array(picture.pixels[:], dtype=np.float32).reshape(picture.size[1], picture.size[0], -1)[::-1, :, :3]
    os.remove(path)
    shown = 1 - np.exp(-np.maximum(light, 0) * 1.1)
    shown = np.where(shown <= 0.0031308, shown * 12.92, 1.055 * np.power(np.maximum(shown, 1e-9), 1 / 2.4) - 0.055)
    Image.fromarray(np.clip(np.round(shown * 255), 0, 255).astype(np.uint8)).save(os.path.join(folder, f"{kind}-{variant}.png"), optimize=True)
    print("saved", kind, variant)


if __name__ == "__main__":
    main()
