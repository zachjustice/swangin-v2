"""Preview the ranger in build/explorer/ without overwriting the .blend or .glb.

blender -b --factory-startup --python-exit-code 1 -P blender/explorer.py -- --preview --render

The default is the raccoon. Use --panda for the second ranger, --hunter for
Ash the squirrel, --scout for Bram the bear or --iris for Iris the fox.
--head previews faces only. --quick reduces resolution and samples.
--turntable limits full-body renders to four angles. --publish saves
ranger views or a rival portrait to docs/review/.
"""
from collections import defaultdict
from pathlib import Path
from math import radians, sin, cos, pi, sqrt
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'blender'))
from explorer_mesh import (SIDES, V, Z, paint, SHOULDER, HIP, TITLE, SPECIES, cut,
                           NECK_FUR, SKIN, ARM_FUR, PAW_FUR)
import explorer_fabric
import explorer_face

BASENAME = 'explorer' + ('_'+TITLE if TITLE != 'ranger' else '')
SOURCE = ROOT / 'blender/source' / (BASENAME+'.blend')
MODEL = ROOT / 'game/assets/models' / (BASENAME+'.glb')
VIEWS = ROOT / 'build/explorer' / TITLE
for path in (SOURCE.parent, MODEL.parent, VIEWS):
    path.mkdir(exist_ok=True, parents=True)
QUICK = '--quick' in sys.argv
HEAD = '--head' in sys.argv
PREVIEW = '--preview' in sys.argv or HEAD

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
scene.unit_settings.system = 'METRIC'


def skeleton():
    """Local +Y follows Blender +Z, yielding identity joint rest axes in Godot."""
    data = bpy.data.armatures.new('Windrunner')
    obj = bpy.data.objects.new('Windrunner', data)
    scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')

    def bone(name, pivot, parent=None, size=.058):
        b = data.edit_bones.new(name)
        b.head, b.tail = V(pivot), V(pivot)+Z*size
        if parent:
            b.parent = data.edit_bones[parent]
        return b

    bone('Hip',(0,0,.953))
    bone('Waist',(0,0,1.123),'Hip')
    bone('Chest',(0,0,1.315),'Waist')
    bone('Neck',(0,0,1.501),'Chest')
    bone('Head',(0,.001,1.568),'Neck')
    bone('Jaw',(0,.14,1.607),'Head',.024)
    if not HEAD:
        import explorer_tail
        for name, pivot, parent in explorer_tail.joints():
            bone(name,pivot,parent)
    bone('Pack',(0,-.111,1.438),'Chest')
    bone('Purse',(.116,.067,1.123),'Waist')
    bone('Coil',(-.131,.061,1.112),'Waist')
    bone('Silk',(-.146,-.080,1.476),'Chest')
    bone('Frill',(-.236,-.153,1.394),'Silk')
    bone('Hem',(-.375,-.241,1.304),'Frill')
    for s,lab in SIDES:
        bone('Lid'+lab,(s*.071,.136,1.715),'Head',.014)
        bone('Brow'+lab,(s*.075,.126,1.796),'Head',.011)
        bone('Ear'+lab,(s*.115,0,1.859),'Head',.049)
        bone('Clavicle'+lab,(s*.061,0,1.459),'Chest')
        bone('Arm'+lab,(s*SHOULDER,0,1.466),'Clavicle'+lab)
        bone('Elbow'+lab,(s*SHOULDER,0,1.162),'Arm'+lab)
        bone('Hand'+lab,(s*SHOULDER,0,.904),'Elbow'+lab)
        bone('Thumb'+lab,(s*(SHOULDER-.013),.027,.864),'Hand'+lab,.028)
        bone('Grip'+lab,(s*SHOULDER,0,.808),'Hand'+lab)
        bone('Fingers'+lab,(s*SHOULDER,0,.773),'Grip'+lab,.022)
        bone('Thigh'+lab,(s*HIP,0,.950),'Hip')
        bone('Knee'+lab,(s*HIP,0,.522),'Thigh'+lab)
        bone('Boot'+lab,(s*HIP,0,.107),'Knee'+lab)
    bpy.ops.object.mode_set(mode='OBJECT')
    data.display_type = 'STICK'
    return obj


def material():
    mat = bpy.data.materials.new('Sunlit canvas')
    mat.use_backface_culling = True
    mat.diffuse_color = (1,1,1,1)
    tree = mat.node_tree
    bsdf = tree.nodes.get('Principled BSDF')
    bsdf.inputs['Roughness'].default_value = .54
    bsdf.inputs['Base Color'].default_value = (1,1,1,1)
    dyes = tree.nodes.new('ShaderNodeVertexColor')
    dyes.layer_name = 'Paint'
    dyes.location = (-390,270)
    # Sample the same cloth and leather mask that the game applies.
    cloth = tree.nodes.new('ShaderNodeTexImage')
    cloth.location = (-1520,-240)
    cloth.image = bpy.data.images.load(str(explorer_fabric.PATH))
    cloth.image.colorspace_settings.name = 'Non-Color'
    channels = tree.nodes.new('ShaderNodeSeparateColor')
    channels.location = (-1155,-250)
    tree.links.new(cloth.outputs['Color'],channels.inputs[0])
    art = tree.nodes.new('ShaderNodeMixRGB')
    art.location = (-265,388)
    art.blend_type = 'MULTIPLY'
    art.inputs[0].default_value = 1.
    tree.links.new(dyes.outputs['Color'],art.inputs[1])
    tree.links.new(art.outputs['Color'],bsdf.inputs['Base Color'])
    # Match Godot’s finish codes. Vertex alpha selects wear and specularity.
    def finish(code, y):
        test = tree.nodes.new('ShaderNodeMath')
        test.location = (-650,y)
        test.operation = 'COMPARE'
        tree.links.new(dyes.outputs['Alpha'],test.inputs[0])
        test.inputs[1].default_value = (code+.5)/16
        test.inputs[2].default_value = .015
        return test.outputs[0]
    def remap(value,a,b,y):
        node = tree.nodes.new('ShaderNodeMapRange')
        node.location = (-360,y)
        tree.links.new(value,node.inputs[0])
        node.inputs[3].default_value = a
        node.inputs[4].default_value = b
        return node.outputs[0]
    dyes.location = (-935,260)
    def choose(a,b,mask,last):
        select = tree.nodes.new('ShaderNodeMixRGB')
        select.location = (-614,last)
        tree.links.new(mask,select.inputs[0])
        tree.links.new(a,select.inputs[1])
        tree.links.new(b,select.inputs[2])
        return select.outputs[0]
    wear = choose(channels.outputs[0],channels.outputs[1],finish(5,896),674)
    wear = choose(wear,channels.outputs[1],finish(12,702),482)
    fur = remap(channels.outputs[2],.37,.63,-691)
    for i, code in enumerate((SKIN, NECK_FUR, ARM_FUR, PAW_FUR)):
        wear = choose(wear,fur,finish(code,513-i*192),292-i*192)
    tree.links.new(remap(wear,.54,1.46,690),art.inputs[2])
    gold = finish(6,59)
    tree.links.new(remap(gold,.0,.56,92),bsdf.inputs['Metallic'])
    tree.links.new(remap(gold,.68,.26,-164),bsdf.inputs['Roughness'])
    white = finish(8,-135)
    tree.links.new(white,bsdf.inputs['Emission Strength'])
    bsdf.inputs['Emission Color'].default_value = (1,.96,.78,1)
    fiber = tree.nodes.new('ShaderNodeTexNoise')
    fiber.location = (-878,-333)
    fiber.inputs['Scale'].default_value = 390
    fiber.inputs['Detail'].default_value = 2
    bump = tree.nodes.new('ShaderNodeBump')
    bump.location = (-345,-450)
    bump.inputs['Strength'].default_value = .22
    bump.inputs['Distance'].default_value = .0008
    tree.links.new(fiber.outputs[0],bump.inputs['Height'])
    tree.links.new(bump.outputs[0],bsdf.inputs['Normal'])
    return mat


def bind(piece, arm, mat):
    data = bpy.data.meshes.new(piece.label)
    data.from_pydata(piece.vertices,[],piece.faces,shade_flat=False)
    data.update()
    if data.validate(verbose=True):
        raise ValueError('Invalid mesh: '+piece.label)
    data.materials.append(mat)
    colors = data.color_attributes.new(name='Paint',type='FLOAT_COLOR',domain='POINT')
    colors.data.foreach_set('color',[c for p in piece.colors for c in p])
    uv = data.uv_layers.new(name='Weave')
    coords = [piece.texcoord[loop.vertex_index] for loop in data.loops]
    uv.data.foreach_set('uv',[k for pair in coords for k in pair])
    obj = bpy.data.objects.new(piece.label, data)
    scene.collection.objects.link(obj)
    obj.parent = arm
    if hasattr(piece,'morphs'):
        obj.shape_key_add(name='Basis',from_mix=False)
        for name, coords in piece.morphs.items():
            assert len(coords)==len(data.vertices)
            shape = obj.shape_key_add(name=name,from_mix=False)
            shape.value = 0.0
            shape.data.foreach_set('co',[k for p in coords for k in p])
    groups = defaultdict(lambda: defaultdict(list))
    for i, binding in enumerate(piece.binding):
        links = {binding:1} if isinstance(binding,str) else binding
        if len(links) > 4 or abs(sum(links.values())-1) > 1e-4:
            raise ValueError(f'Invalid bone weights in {piece.label}: {links}')
        for name,weight in links.items():
            if name not in arm.data.bones:
                raise ValueError('Unknown bone: '+name)
            if weight > 0:
                groups[name][weight].append(i)
    for name, weights in groups.items():
        group = obj.vertex_groups.new(name=name)
        for w, ids in weights.items():
            group.add(ids, w, 'REPLACE')
    mod = obj.modifiers.new('Skin','ARMATURE')
    mod.object = arm
    return obj


def contact_tones(garments):
    """Bake short-range occlusion into vertex colours to avoid permanent limb shadows."""
    verts, faces = [], []
    for obj in garments:
        off = len(verts)
        verts.extend(v.co.copy() for v in obj.data.vertices)
        faces.extend([off+k for k in p.vertices] for p in obj.data.polygons)
    bvh = BVHTree.FromPolygons(verts,faces)
    samples = 20
    for obj in garments:
        data = obj.data
        colors = data.color_attributes['Paint'].data
        for i,v in enumerate(data.vertices):
            color = colors[i].color
            finish = int(color[3]*16)
            if finish in [7,8]:
                continue
            # Keep contact light around cheeks and eyelids. Darken cloth seams more.
            organic = finish in (SKIN, NECK_FUR, ARM_FUR, PAW_FUR)
            radius = .027 if organic else .048
            contrast = .41 if organic else .72
            n = v.normal
            u = n.orthogonal().normalized()
            w = n.cross(u)
            p = v.co + n*.0009
            covered = 0
            for k in range(samples):
                a = k*2.39996
                r = sqrt((k+.5)/samples)
                d = u*(r*cos(a))+w*(r*sin(a))+n*sqrt(1-r*r)
                dist = bvh.ray_cast(p,d,radius)[3]
                if dist is not None:
                    covered += 1-dist/radius
            gain = 1-contrast*covered/samples
            colors[i].color = (color[0]*gain,color[1]*gain,color[2]*gain,color[3])


def studio():
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 5 if QUICK else 20
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.render.resolution_x = scene.render.resolution_y = 640 if QUICK else 1024
    scene.render.resolution_percentage = 100
    scene.render.threads_mode = 'FIXED'
    scene.render.threads = 5
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - High Contrast'
    scene.view_settings.exposure = -.64
    scene.world = bpy.data.worlds.new('Air')
    scene.world.color = (.56,.71,1.)
    world = scene.world.node_tree
    if world:
        background = world.nodes.get('Background')
        if background:
            background.inputs['Color'].default_value = (.76,.74,.70,1)
            background.inputs['Strength'].default_value = .62
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0,0,0))
    floor = bpy.context.object
    floor.name = 'Sand cyclorama'
    mat = bpy.data.materials.new('Sand')
    mat.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value = paint('b69c87')[:3]+(1,)
    floor.data.materials.append(mat)
    for pos, energy, size, color, label in [
            ((-3,4,5),540,3.5,(1,.78,.57),'Sun key'),
            ((2,-3,4),630,1.65,(1,.73,.44),'Rim'),
            ((3,3,2),85,4,(.68,.86,1),'Soft bounce')]:
        bpy.ops.object.light_add(type='AREA', location=pos)
        light = bpy.context.object
        light.name = label
        light.data.energy = energy
        light.data.color = color
        light.data.shape = 'DISK'
        light.data.size = size
        light.rotation_euler = (Vector((0,0,1))-light.location).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add()
    scene.camera = bpy.context.object
    scene.camera.data.type = 'ORTHO'
    view(-29)


def view(degrees,head=False,pitch=3):
    a = radians(degrees)
    camera = scene.camera
    center = V((0,.005,1.787)) if head else V((0,-.12,1.025))
    camera.data.ortho_scale = .59 if head else 2.23
    camera.location = center+V((4*sin(a),4*cos(a),4*sin(radians(pitch))))
    camera.rotation_euler = (center-camera.location).to_track_quat('-Z','Y').to_euler()


def pose(rig):
    # Lower preview hips as the stance widens. Export the straight rest pose.
    stance = cut(6,4,8,5)
    rig.pose.bones['Hip'].location.y = -.843*(1.-cos(radians(stance)))
    for s,lab in SIDES:
        arm = rig.pose.bones['Arm'+lab]
        arm.rotation_mode = 'XYZ'
        arm.rotation_euler = (radians(-7),radians(-s*8),radians(s*12))
        elbow = rig.pose.bones['Elbow'+lab]
        elbow.rotation_mode = 'XYZ'
        elbow.rotation_euler.x = radians(14)
        thumb = rig.pose.bones['Thumb'+lab]
        thumb.rotation_mode = 'XYZ'
        thumb.rotation_euler = (radians(-6),0,radians(-s*7))
        grip = rig.pose.bones['Grip'+lab]
        grip.rotation_mode = 'XYZ'
        grip.rotation_euler.z = radians(-s*21)
        fingers = rig.pose.bones['Fingers'+lab]
        fingers.rotation_mode = 'XYZ'
        fingers.rotation_euler.z = radians(-s*27)
        thigh = rig.pose.bones['Thigh'+lab]
        thigh.rotation_mode = 'XYZ'
        thigh.rotation_euler.z = radians(s*stance)
        foot = rig.pose.bones['Boot'+lab]
        foot.rotation_mode = 'XYZ'
        foot.rotation_euler.z = radians(-s*stance)
        foot.rotation_euler.y = radians(-s*cut(12,16,19,9))


def join(parts, name):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in parts:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    combined = bpy.context.object
    combined.name = combined.data.name = name
    print(name, len(combined.data.vertices), 'verts', len(combined.data.loop_triangles), 'triangles')
    return combined


def export(rig, anatomy, outfit, coat):
    # Keep editable parts in the source. In game a single animal mesh and its
    # expressions fit all four outfits thanks to shared head and tail pivots.
    animal = join([obj for obj in anatomy if not obj.data.shape_keys], 'Animal')
    body = join(outfit, 'Explorer')
    animal['species'] = SPECIES
    for finish, label in ((NECK_FUR, 'neck'), (ARM_FUR, 'arms'), (PAW_FUR, 'paws')):
        animal[label] = list(coat[finish][:3])
    # Store local occlusion on the exposed fur. Its colour follows the animal
    # when the player changes species without changing the outfit.
    paint = body.data.color_attributes['Paint'].data
    for vertex in paint:
        color = vertex.color
        finish = int(color[3]*16)
        if finish in coat:
            gain = max(color[:3]) / max(coat[finish][:3])
            vertex.color = (gain, gain, gain, color[3])
    for obj in (rig, animal, body, bpy.data.objects['Expression']):
        obj.select_set(True)
    result = bpy.ops.export_scene.gltf(filepath=str(MODEL),export_format='GLB',
        use_selection=True,export_yup=True,export_animations=False,export_skins=True,
        export_vertex_color='ACTIVE',export_texcoords=True,export_materials='NONE',export_extras=True,
        export_rest_position_armature=True,export_cameras=False,export_lights=False)
    if 'FINISHED' not in result:
        raise RuntimeError('Explorer export failed')
    if '--render' in sys.argv:
        # A combined export/render still uses the full palette in Cycles.
        for vertex in paint:
            color = vertex.color
            finish = int(color[3]*16)
            if finish in coat:
                vertex.color = (*(color[0] * c for c in coat[finish][:3]), color[3])


def main():
    parts = []
    explorer_face.face(parts)
    if not HEAD:
        import explorer_tail
        import explorer_costume
        explorer_tail.tail(parts)
        anatomy_count = len(parts)
        explorer_costume.dress(parts)

    if (not PREVIEW and TITLE=='ranger') or not explorer_fabric.PATH.exists():
        explorer_fabric.build()
    rig, mat = skeleton(),material()
    objects = [bind(part,rig,mat) for part in parts]
    for o in objects:
        print(o.name,len(o.data.vertices),len(o.data.loop_triangles))
    if not QUICK or not PREVIEW:
        contact_tones(objects)
    studio()
    pose(rig)
    bpy.ops.object.select_all(action='DESELECT')
    if not PREVIEW:
        bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE),compress=True,relative_remap=True)
        export(rig, objects[:anatomy_count], objects[anatomy_count:], explorer_costume.COAT)
    if '--render' in sys.argv or HEAD:
        shots = [('eyes',0,True,0), ('smile',35,True,-5), ('silhouette',89,True,0),
                 ('glance',0,True,0), ('laugh',-8,True,3), ('alarm',-10,True,0),('dazed',-2,True,0)]
        if not HEAD:
            shots = [('front',0,False,4),('rear',180,False,4),('profile',90,False,4),
                     ('quarter',cut(-33,-27,34,29),False,4),('chase',146,False,4)] + shots
        shots += [('wink',-18,True,0),('focus',-29,True,0)]
        if '--turntable' in sys.argv and not HEAD:
            shots = shots[:4]
        expressions = bpy.data.objects['Expression'].data.shape_keys.key_blocks
        for label,angle,close,pitch in shots:
            expressions['Joy'].value = .68 if label=='smile' else (.12 if label=='quarter' else 0)
            if label in ('laugh','glance'):
                expressions['Joy'].value = .54
            expressions['Dazed'].value = 1 if label=='dazed' else 0
            expressions['Alarm'].value = 1 if label=='alarm' else 0
            expressions['Right'].value = 1 if label=='glance' else 0
            expressions['Up'].value = .73 if label=='glance' else 0
            expressions['Blink'].value = 1 if label=='wink' else 0
            expressions['Effort'].value = 1 if label=='focus' else 0
            for s,lab in SIDES:
                brow = rig.pose.bones['Brow'+lab]
                brow.rotation_mode = 'XYZ'
                brow.rotation_euler.z = (.27 if label=='focus' else -.016)*s
                brow.location.y = .003 if label=='alarm' else 0
            view(angle,close,pitch)
            scene.render.filepath = str(VIEWS/(label+'.png'))
            bpy.ops.render.render(write_still=True)
            turn = TITLE=='ranger' and label in ('front','quarter','profile','rear')
            portrait = TITLE!='ranger' and label=='quarter'
            if '--publish' in sys.argv and (turn or portrait):
                album = ROOT / 'docs/review'
                album.mkdir(parents=True,exist_ok=True)
                output = album / ('explorer-'+(label if turn else TITLE)+'.jpg')
                scene.render.image_settings.file_format = 'JPEG'
                scene.render.image_settings.quality = 97
                bpy.data.images['Render Result'].save_render(str(output),scene=scene)
                scene.render.image_settings.file_format = 'PNG'


main()
