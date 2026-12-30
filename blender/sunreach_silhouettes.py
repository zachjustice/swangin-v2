import argparse
from math import cos, radians, sin
from pathlib import Path
import sys

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
TIMBER = {'Heartwood', 'Branchlets', 'Twigs'}


def setup(scene, size, samples):
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = samples
    scene.cycles.max_bounces = 0
    scene.cycles.filter_width = 1.15
    scene.cycles.use_denoising = False
    scene.cycles.use_adaptive_sampling = False
    scene.render.use_persistent_data = True
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'BW'
    scene.render.image_settings.color_depth = '8'
    scene.render.dither_intensity = 0.
    scene.view_settings.view_transform = 'Raw'
    scene.view_settings.look = 'None'
    world = bpy.data.worlds.new('Paper')
    world.node_tree.nodes.get('Background').inputs[0].default_value = (1., 1., 1., 1.)
    scene.world = world
    ink = bpy.data.materials.new('Ink')
    nodes = ink.node_tree.nodes
    nodes.clear()
    emission = nodes.new('ShaderNodeEmission')
    emission.inputs[0].default_value = (.0, .0, .0, 1.)
    output = nodes.new('ShaderNodeOutputMaterial')
    ink.node_tree.links.new(emission.outputs[0], output.inputs[0])
    for obj in scene.objects:
        obj.hide_render = obj.name not in TIMBER
    for name in TIMBER:
        obj = scene.objects[name]
        obj.data.materials.clear()
        obj.data.materials.append(ink)


def orbit(scene, out, frames):
    focus = Vector((-20., .0, 4.))
    distance = 850.
    elevation = radians(-5.7)
    camera = bpy.data.cameras.new('Study')
    camera.clip_end = 1500.
    camera.lens = camera.sensor_width*distance/225.
    eye = bpy.data.objects.new('Eye', camera)
    scene.collection.objects.link(eye)
    scene.camera = eye
    for i in range(frames):
        degrees = 360*i/frames
        azimuth = radians(degrees+180)
        v = Vector((sin(azimuth)*cos(elevation), -cos(azimuth)*cos(elevation), sin(elevation)))
        eye.location = focus+v*distance
        eye.rotation_euler = (-v).to_track_quat('-Z', 'Y').to_euler()
        name = f'{int(degrees):03d}' if frames == 8 else f'frame{i:04d}'
        scene.render.filepath = str(out/(name+'.png'))
        bpy.ops.render.render(write_still=True)


def render():
    parser = argparse.ArgumentParser()
    parser.add_argument('--out', type=Path, default=ROOT/'build/evidence/sunreach-silhouettes')
    parser.add_argument('--frames', type=int, default=8)
    parser.add_argument('--size', type=int, default=4096)
    parser.add_argument('--samples', type=int, default=64)
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/'blender/source/sunreach.blend'))
    scene = bpy.context.scene
    setup(scene, args.size, args.samples)
    orbit(scene, out, args.frames)


if __name__ == '__main__':
    render()
