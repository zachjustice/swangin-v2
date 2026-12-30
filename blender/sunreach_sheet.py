import argparse
import json
from math import radians
from pathlib import Path
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT/'blender'))
from sunreach_preview import surface

TIMBER = ('Heartwood','Branchlets','Twigs')


def extent(objects):
    bounds = []
    deps = bpy.context.evaluated_depsgraph_get()
    for ob in objects:
        obj = ob.evaluated_get(deps)
        mesh = obj.data
        data = np.ones((len(mesh.vertices),3),np.float32)
        mesh.vertices.foreach_get('co',data.ravel())
        matrix = np.array(obj.matrix_world)
        v = data@matrix[:3,:3].T+matrix[:3,3]
        bounds += [v.min(0),v.max(0)]
    return np.array([np.min(bounds,0),np.max(bounds,0)])


def open_scene(asset,size, samples):
    bpy.ops.wm.open_mainfile(filepath=str(ROOT/('blender/source/'+asset+'.blend')))
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = samples
    scene.cycles.max_bounces = 1
    scene.cycles.transparent_max_bounces = 18
    scene.cycles.filter_width = 1.36
    scene.cycles.use_denoising = samples >= 16
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = .025
    scene.render.use_persistent_data = True
    scene.render.film_transparent = True
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.color_depth = '8'
    scene.render.dither_intensity = .41
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'
    scene.view_settings.exposure = .0
    world = bpy.data.worlds.new('Studio')
    world.node_tree.nodes.get('Background').inputs[0].default_value = (1.,1.,1.,1.)
    world.node_tree.nodes.get('Background').inputs[1].default_value = .78
    scene.world = world
    for ob in scene.objects:
        if ob.type == 'LIGHT' or ob.name == 'Sand cyclorama':
            ob.hide_render = True
    camera = bpy.data.cameras.new('Plate')
    camera.type = 'ORTHO'
    camera.clip_end = 1200.
    scene.camera = bpy.data.objects.new('Observer',camera)
    scene.collection.objects.link(scene.camera)
    data = bpy.data.lights.new('Daylight',type='SUN')
    sun = bpy.data.objects.new('Diffuser',data)
    scene.collection.objects.link(sun)
    data.energy = 3.75
    data.angle = radians(14.)
    return scene,sun


def render(scene, sun, out, label, at, toward, up, scale):
    lens = scene.camera
    axis = Vector(toward).normalized()
    right = Vector(up).cross(axis).normalized()
    upper = axis.cross(right)
    lens.location = Vector(at)+axis*scale*3
    lens.rotation_euler = Matrix([right,upper,axis]).transposed().to_euler()
    lens.data.ortho_scale = scale
    light = axis*.41+upper*.74-right*.76
    sun.rotation_euler = (-light).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath = str(out/(label+'.png'))
    bpy.ops.render.render(write_still=True)


def sheet(out, args):
    views = args.views.split(",")
    out.mkdir(exist_ok=True,parents=True)
    scene,sun = open_scene('sunreach',args.size,args.samples)
    wood = [scene.objects[name] for name in TIMBER]
    body = extent(wood)
    bounds = extent(wood+[scene.objects['Foliage']])
    at = body.mean(0)
    info = dict(wood=body.tolist(),crown=bounds.tolist(),scale=220.)
    print('Wood',body,'envelope',bounds,flush=True)
    for title,axis in [('front',(0,1,0)),('side',(-1,0,0)),('rear',(0,-1,0)),('top',(0,0,1))]:
        if title in views:
            render(scene,sun,out,title,at,axis,(0,-1,0) if title == 'top' else (0,0,1),220.)
    if 'clay' in views:
        clay = surface('Clay','c5bdb5')
        scene.world.node_tree.nodes.get('Background').inputs[1].default_value = .32
        sun.data.energy = 3.52
        sun.data.angle = radians(19.)
        for ob in wood:
            ob.data.materials.clear()
            ob.data.materials.append(clay)
        scene.objects['Foliage'].hide_render = True
        scene.render.resolution_x = scene.render.resolution_y = round(args.size*1.4)
        render(scene,sun,out,'clay',at,(-.63,1,.37),(0,0,1),221.)
    scene,sun = open_scene('explorer',min(args.size,1380),args.samples)
    visible = [ob for ob in scene.objects if ob.type == 'MESH' and not ob.hide_render]
    frame = extent(visible)
    info['ranger'] = frame.tolist()
    if 'ranger' in views:
        at = (0.,0.,frame[:,2].mean())
        render(scene,sun,out,'ranger',at,(-.57,1.,.04),(0,0,1),2.34)
    print('Ranger',frame,flush=True)
    (out/'bounds.json').write_text(json.dumps(info,indent=2)+'\n')


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--size', type=int, default=2200)
    parser.add_argument('--samples', type=int, default=40)
    parser.add_argument('--out', type=Path, default=ROOT/'build/evidence/sunreach-model')
    parser.add_argument('--views', default='front,side,rear,top,clay,ranger')
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    sheet(args.out.resolve(), args)


if __name__ == '__main__':
    main()
