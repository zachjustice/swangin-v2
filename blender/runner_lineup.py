"""Check four GLB colour variants in the runner.blend studio without saving it.

blender -b --factory-startup -P blender/runner_lineup.py
"""
from math import radians
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
GLB = ROOT / 'game/assets/models/runner.glb'
PREVIEW = ROOT / 'build/review/runner/lineup.png'
PREVIEW.parent.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.open_mainfile(filepath=str(ROOT / 'blender/source/runner.blend'))
scene = bpy.context.scene
for obj in scene.objects:
    if obj.parent:
        obj.hide_render = True


def srgb(value):
    def linear(c):
        x = int(c, 16) / 255
        return x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4

    return tuple(linear(value[i:i + 2]) for i in (0, 2, 4)) + (1,)


for index, (color, angle) in enumerate([
    ('FF5469', -12), ('20DBCC', 21), ('FFBB32', 153), ('9472FF', -17)
]):
    bpy.ops.object.select_all(action='DESELECT')
    bpy.ops.import_scene.gltf(filepath=str(GLB))
    batch = list(bpy.context.selected_objects)
    roots = [obj for obj in batch if obj.parent is None]
    if len(roots) != 6:
        raise ValueError('Expected six root joints in the exported model')
    move = Matrix.Translation(Vector(((index - 1.5) * -1.82, 0, 0)))
    rotate = Matrix.Rotation(radians(angle), 4, 'Z')
    for obj in roots:
        obj.matrix_world = move @ rotate @ obj.matrix_world
    suit, = {mat for obj in batch if obj.type == 'MESH'
             for mat in obj.data.materials if mat.name.split('.')[0] == 'Suit'}
    suit.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = srgb(color)

scene.camera.data.ortho_scale = 7.6
scene.camera.location = (0, 6, 2.25)
aim = Vector((0, 0, .94)) - scene.camera.location
scene.camera.rotation_euler = aim.to_track_quat('-Z', 'Y').to_euler()
scene.render.resolution_x = 1600
scene.render.resolution_y = 550
scene.render.filepath = str(PREVIEW)
bpy.ops.render.render(write_still=True)
