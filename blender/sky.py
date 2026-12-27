"""Bake the two sun elevations used by the valley, in linear scene radiance."""
from math import pi, radians
from pathlib import Path

import bpy


def bake():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 8
    scene.cycles.use_denoising = False
    scene.render.resolution_percentage = 100
    scene.render.resolution_x, scene.render.resolution_y = 512, 256
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.color_depth = "16"

    # Looking along +Y puts the solar meridian at the centre of the panorama.
    bpy.ops.object.camera_add(rotation=(pi / 2, 0, 0))
    camera = scene.camera = bpy.context.object
    camera.data.type = "PANO"
    camera.data.panorama_type = "EQUIRECTANGULAR"
    world = scene.world = bpy.data.worlds.new("Valley")
    nodes = world.node_tree.nodes
    sky = nodes.new("ShaderNodeTexSky")
    world.node_tree.links.new(sky.outputs[0], nodes["Background"].inputs[0])
    sky.sky_type = "MULTIPLE_SCATTERING"
    # Direct sun is shadowed by the arena. Keep it out of the diffuse probe.
    sky.sun_disc = False
    sky.sun_rotation = 0
    sky.altitude = 1100
    sky.aerosol_density = 1.3
    folder = Path(__file__).resolve().parents[1] / "game/assets/sky"
    for name, degrees in [("high_sun", 41), ("low_sun", 19)]:
        sky.sun_elevation = radians(degrees)
        scene.render.filepath = str(folder / (name + ".exr"))
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    bake()
