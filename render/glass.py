#!/usr/bin/env python3
"""Renders the clock's glowing parts in metal frames: tinted glass that glows from inside, green like uranium glass, with Blender (Cycles):
the three hands, the hub, the twelve hour figures and the digits of the digital clock.
CLOCK_LOOK=steel glass.py OUT_FOLDER [SAMPLES]     needs bpy, numpy, scipy, pillow, shapely
One unit = the dial's radius = SCALE pixels. Every picture is lit glass on nothing: transparent where it is dark."""
import os
import sys
import tempfile

import bpy
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from shapely.geometry import Point, Polygon
from shapely.ops import unary_union

SCALE = 1000
# A look: color of the frame, tint of the glass, color and strength of the lamp, how thin the lamp is, how far the glow reaches.
LOOKS = {
    "steel": ((0.80, 0.80, 0.76), (0.30, 0.86, 0.34), (0.16, 1.0, 0.05), 1.5, 1.35, 0.55),
    "smoked": ((0.62, 0.64, 0.62), (0.10, 0.42, 0.14), (0.14, 1.0, 0.05), 2.4, 1.7, 0.40),
    "uranium": ((0.80, 0.80, 0.76), (0.62, 0.95, 0.22), (0.34, 1.0, 0.04), 1.1, 0.9, 0.80),
    "brass": ((0.90, 0.62, 0.26), (0.30, 0.86, 0.34), (0.20, 1.0, 0.05), 1.5, 1.35, 0.55),
}
# Polished stone instead of glass and lamp: frame, dark grain, light grain, glow of the light grain, its strength, reach of the glow.
STONES = {
    "granite": ((0.62, 0.64, 0.60), (0.012, 0.050, 0.010), (0.26, 0.62, 0.14), (0.30, 1.0, 0.06), 0.22, 0.10),
    "jade": ((0.80, 0.72, 0.52), (0.050, 0.230, 0.050), (0.30, 0.66, 0.24), (0.24, 1.0, 0.12), 0.16, 0.14),
    "lume": ((0.70, 0.70, 0.66), (0.140, 0.300, 0.060), (0.52, 0.80, 0.24), (0.42, 1.0, 0.08), 0.42, 0.18),
}
LOOK = os.environ.get("CLOCK_LOOK", "uranium")
if LOOK in STONES:
    METAL, DARK, LIGHT, SHINE, POWER, HALO = STONES[LOOK]
else:
    METAL, TINT, LAMP, POWER, THIN, HALO = LOOKS[LOOK]
FONT = os.environ.get("CLOCK_FONT", "/usr/share/fonts/truetype/liberation/LiberationSerif-Bold.ttf")
HAND_BOX = (-0.2, -0.3, 0.2, 1.0)      # left, bottom, right, top; the pivot is 0, 0
FIGURE_BOX = (-0.24, -0.24, 0.24, 0.24)
DIGIT_BOX = (-0.42, -0.48, 0.42, 0.48)     # for the digital clock, 3.4 times as large as the figures on the dial
HUB_BOX = (-0.2, -0.2, 0.2, 0.2)


def taper(y0, w0, y1, w1):
    return Polygon([(-w0 / 2, y0), (w0 / 2, y0), (w1 / 2, y1), (-w1 / 2, y1)])


def ring(y, outer, inner):
    return Point(0, y).buffer(outer, 64).difference(Point(0, y).buffer(inner, 64))


def pomme(length, width, eye):
    """A Breguet hand: tapered stem, hollow moon near the tip, needle point, drop-shaped tail."""
    moon = length * 0.70
    stem = taper(-length * 0.2, width * 1.25, moon - eye * 0.8, width * 0.85)
    tip = Polygon([(-width * 0.85, moon + eye * 0.7), (width * 0.85, moon + eye * 0.7), (0, length + 0.03)])
    tail = Point(0, -length * 0.2).buffer(width * 1.05, 32)
    return unary_union([stem, tip, tail, ring(moon, eye, eye * 0.42)])


def second_hand():
    needle = taper(-0.17, 0.021, 0.86, 0.011)
    return unary_union([needle, ring(-0.2, 0.038, 0.016)])


def figure(text, size=0.25):
    """The outline of a number, taken from the typeface."""
    curve = bpy.data.curves.new("figure", "FONT")
    curve.body, curve.font = text, bpy.data.fonts.load(FONT, check_existing=True)
    curve.size, curve.align_x, curve.align_y, curve.resolution_u = size, "CENTER", "CENTER", 24
    thing = bpy.data.objects.new("figure", curve)
    bpy.context.collection.objects.link(thing)
    mesh = thing.to_mesh()
    faces = [Polygon([mesh.vertices[k].co[:2] for k in face.vertices]) for face in mesh.polygons]
    shape = unary_union([face.buffer(1e-5, join_style="mitre") for face in faces if face.area > 0])
    thing.to_mesh_clear()
    bpy.data.objects.remove(thing)
    return shape


def surface(name, kind, **values):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    nodes.clear()
    shader = nodes.new(kind)
    for key, value in values.items():
        shader.inputs[key].default_value = value
    links.new(shader.outputs[0], nodes.new("ShaderNodeOutputMaterial").inputs["Surface"])
    return material


def stone(name, dark, light_grain, shine, power, grain, polish=0.9):
    """Grainy stone under a polished clear surface; the light grains glow a little of their own."""
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    body = nodes["Principled BSDF"]
    place = nodes.new("ShaderNodeTexCoord")
    speck = nodes.new("ShaderNodeTexNoise")
    speck.inputs["Scale"].default_value, speck.inputs["Detail"].default_value = grain, 8
    speck.inputs["Roughness"].default_value = 0.75
    links.new(place.outputs["Object"], speck.inputs["Vector"])
    sharp = nodes.new("ShaderNodeValToRGB")
    sharp.color_ramp.elements[0].position, sharp.color_ramp.elements[1].position = 0.40, 0.66
    links.new(speck.outputs[0], sharp.inputs[0])
    paint = nodes.new("ShaderNodeValToRGB")
    paint.color_ramp.elements[0].color, paint.color_ramp.elements[1].color = (*dark, 1), (*light_grain, 1)
    links.new(sharp.outputs[0], paint.inputs[0])
    links.new(paint.outputs[0], body.inputs["Base Color"])
    glow = nodes.new("ShaderNodeMath")
    glow.operation = "MULTIPLY"
    glow.inputs[1].default_value = power
    links.new(sharp.outputs[0], glow.inputs[0])
    links.new(glow.outputs[0], body.inputs["Emission Strength"])
    body.inputs["Emission Color"].default_value = (*shine, 1)
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 0.35, 0.0015
    links.new(speck.outputs[0], bump.inputs["Height"])
    links.new(bump.outputs[0], body.inputs["Normal"])
    body.inputs["Roughness"].default_value = 0.42
    body.inputs["Coat Weight"].default_value, body.inputs["Coat Roughness"].default_value = polish, 0.07
    if not polish:
        body.inputs["Roughness"].default_value, body.inputs["Specular IOR Level"].default_value = 0.9, 0.1
    return material


def surfaces():
    if LOOK in STONES:
        return {
            "metal": surface("steel", "ShaderNodeBsdfAnisotropic", Color=(*METAL, 1), Roughness=0.22),
            "stone": stone("stone", DARK, LIGHT, SHINE, POWER, 170),
            "pool": stone("pool", DARK, LIGHT, SHINE, POWER, 110, 0),
            "slab": stone("slab", (0.004, 0.005, 0.004), (0.050, 0.058, 0.048), SHINE, 0.0, 60, 0),
        }
    return {
        "metal": surface("steel", "ShaderNodeBsdfAnisotropic", Color=(*METAL, 1), Roughness=0.16),
        "glass": surface("tinted", "ShaderNodeBsdfGlass", Color=(*TINT, 1), Roughness=0.02, IOR=1.52),
        "core": surface("glow", "ShaderNodeEmission", Color=(*LAMP, 1), Strength=POWER),
    }


def solid(shape, bevel, depth, z=0.0):
    """The shape as a body with rounded edges; its outer size stays that of the shape."""
    curve = bpy.data.curves.new("part", "CURVE")
    curve.dimensions, curve.fill_mode = "2D", "BOTH"
    curve.bevel_depth, curve.bevel_resolution, curve.extrude = bevel, 6, depth
    shape = shape.buffer(-bevel, join_style="mitre", mitre_limit=8)
    for piece in getattr(shape, "geoms", [shape]):
        if piece.is_empty or piece.area < 1e-6:
            continue
        for line in [piece.exterior, *piece.interiors]:
            points = list(line.simplify(0.00005).coords)[:-1]
            spline = curve.splines.new("POLY")
            spline.points.add(len(points) - 1)
            for point, (x, y) in zip(spline.points, points):
                point.co = (x, y, 0, 1)
            spline.use_cyclic_u = True
    thing = bpy.data.objects.new("part", curve)
    thing.location.z = z
    return thing


def inlay(shape, wall, dome, core):
    """Metal frame, tinted glass set into it, and the glowing part inside the glass."""
    inner = shape.buffer(-wall, join_style="mitre", mitre_limit=8)
    if LOOK in STONES:
        return [("metal", solid(shape.difference(inner), wall * 0.32, 0.010)), ("stone", solid(inner.buffer(-0.0002), dome * 0.8, 0.008))]
    lamp = inner.buffer(-core * THIN, join_style="mitre", mitre_limit=8)
    lamp = lamp.buffer(-0.0012).buffer(0.0012)     # no slivers: their edges would shoot out as stray lines
    return [("metal", solid(shape.difference(inner), wall * 0.32, 0.010)),
            ("glass", solid(inner.buffer(-0.0002), dome, 0.004)),
            ("core", solid(lamp, 0.0008, 0.0006, -0.002))]


def light(place, size, power):
    lamp = bpy.data.lights.new("softbox", "AREA")
    lamp.shape, lamp.size, lamp.size_y, lamp.energy = "RECTANGLE", size[0], size[1], power
    lamp.color = (0.86, 1.0, 0.9)
    thing = bpy.data.objects.new("softbox", lamp)
    thing.location = place
    thing.rotation_euler = (-bpy.app.driver_namespace["Vector"](place)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(thing)


def set_up(samples):
    from mathutils import Vector
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.app.driver_namespace["Vector"] = Vector
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    chosen = bpy.context.preferences.addons["cycles"].preferences
    try:
        chosen.compute_device_type = "OPTIX"
        chosen.get_devices()
        for device in chosen.devices:
            device.use = device.type == "OPTIX"
        scene.cycles.device = "GPU"
    except TypeError:
        print("no graphics card for Cycles: using the processor")
    scene.cycles.samples, scene.cycles.use_denoising = samples, True
    scene.cycles.max_bounces, scene.cycles.transmission_bounces, scene.cycles.volume_bounces = 16, 16, 0
    scene.world = bpy.data.worlds.new("dark")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0
    scene.view_settings.view_transform = "Raw"
    scene.render.image_settings.file_format, scene.render.image_settings.color_depth = "OPEN_EXR", "32"
    # Long strips left and right: they draw one clean line of light down each hand.
    share = 0.10 if LOOK in STONES else 1
    light((-1.9, 0.5, 1.7), (0.45, 5), 150 * share)
    light((2.0, 0.2, 0.7), (0.2, 5), 40 * share)
    light((0.3, 3.0, 2.2), (2.0, 0.4), 50 * share)
    camera = bpy.data.objects.new("camera", bpy.data.cameras.new("camera"))
    camera.data.type = "ORTHO"
    bpy.context.collection.objects.link(camera)
    scene.camera = camera
    return scene, camera, surfaces()


def shoot(scene, camera, looks, things, box):
    """The part alone, in linear light."""
    for look, thing in things:
        thing.data.materials.append(looks[look])
        bpy.context.collection.objects.link(thing)
    left, bottom, right, top = box
    camera.location = ((left + right) / 2, (bottom + top) / 2, 5)
    camera.data.ortho_scale = max(right - left, top - bottom)
    scene.render.resolution_x, scene.render.resolution_y = round((right - left) * SCALE), round((top - bottom) * SCALE)
    path = os.path.join(tempfile.mkdtemp(), "part.exr")
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    picture = bpy.data.images.load(path)
    picture.colorspace_settings.name = "Non-Color"
    pixels = np.array(picture.pixels[:], dtype=np.float32).reshape(picture.size[1], picture.size[0], -1)[::-1, :, :3]
    bpy.data.images.remove(picture)
    for _, thing in things:
        bpy.data.objects.remove(thing)
    os.remove(path)
    return np.maximum(pixels, 0)


def finish(light_map, name, folder, tint=(0.55, 1.0, 0.45)):
    """Adds the glow in the air around the glass and saves a picture that is transparent where no light is."""
    halo = np.zeros_like(light_map)
    for sigma, weight in ((2, 0.08), (7, 0.10), (22, 0.18), (50, 0.26)):
        halo += HALO * weight * gaussian_filter(np.minimum(light_map, 4), (sigma, sigma, 0))
    halo *= np.array(tint, dtype=np.float32)
    height, width = light_map.shape[:2]
    y, x = np.mgrid[0:height, 0:width]
    border = np.minimum.reduce([x, y, width - 1 - x, height - 1 - y]) / 60.0
    fade = np.clip(border, 0, 1)
    halo *= (fade * fade * (3 - 2 * fade))[..., None]
    shown = 1 - np.exp(-(light_map + halo) * 1.15)
    shown = np.where(shown <= 0.0031308, shown * 12.92, 1.055 * np.power(np.maximum(shown, 1e-9), 1 / 2.4) - 0.055)
    alpha = shown.max(axis=2)
    color = shown / np.maximum(alpha, 1e-4)[..., None]
    grain = np.random.default_rng(1).random(alpha.shape) - 0.5     # hides steps in the faint outer glow
    packed = np.dstack([color * 255, np.where(alpha > 0.002, alpha * 255 + grain, 0)])
    Image.fromarray(np.clip(np.round(packed), 0, 255).astype(np.uint8), "RGBA").save(os.path.join(folder, name + ".png"), optimize=True)
    print("saved", name, light_map.shape[1::-1], "brightest", round(float(light_map.max()), 2))


def main():
    folder, samples = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 256
    only = sys.argv[3].split(",") if len(sys.argv) > 3 else None
    os.makedirs(folder, exist_ok=True)
    scene, camera, looks = set_up(samples)
    parts = {
        "hour": (lambda: inlay(pomme(0.52, 0.050, 0.072), 0.0065, 0.0070, 0.0085), HAND_BOX),
        "minute": (lambda: inlay(pomme(0.78, 0.036, 0.054), 0.0050, 0.0055, 0.0062), HAND_BOX),
        "second": (lambda: inlay(second_hand(), 0.0022, 0.0018, 0.0016), HAND_BOX),
        "hub": (lambda: inlay(Point(0, 0).buffer(0.046, 64), 0.012, 0.012, 0.012), HUB_BOX),
    }
    if LOOK in STONES:
        parts["dial"] = (lambda: [("slab", solid(Point(0, 0).buffer(1.05, 256), 0.012, 0.01, -0.06))], (-1.1, -1.1, 1.1, 1.1))
        parts["water"] = (lambda: [("pool", solid(Point(0, 0).buffer(1.5, 8), 0.001, 0.01))], (-0.6, -0.5, 0.6, 0.5))
    for number in range(1, 13):
        parts[str(number)] = (lambda text=str(number): inlay(figure(text), 0.0022, 0.0022, 0.0014), FIGURE_BOX)
    for sign in "0123456789:":
        name = "digit-" + sign.replace(":", "colon")
        parts[name] = (lambda text=sign: inlay(figure(text, 0.85), 0.0065, 0.0065, 0.0050), DIGIT_BOX)
    for name, (make, box) in parts.items():
        if only is None or name in only:
            finish(shoot(scene, camera, looks, make(), box), name, folder)


if __name__ == "__main__":
    main()
