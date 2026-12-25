"""Build Cloud Circuit props with editable parts and joined GLBs.

blender -b --factory-startup -P blender/arena.py
Blender (x, y, z) maps to Godot (x, z, -y). Launch origin is deck centre.
"""
from math import cos, sin, pi, tau
from pathlib import Path
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "game/assets/models"
SOURCE = ROOT / "blender/source"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
palette = {}


def paint(name, color, rough=0.44):
    material = bpy.data.materials.new(name)
    srgb = [int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    material.diffuse_color = [((n+.055)/1.055)**2.4 if n > .04045 else n/12.92 for n in srgb] + [1]
    material.roughness = rough
    bsdf = material.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = material.diffuse_color
    bsdf.inputs["Roughness"].default_value = rough
    material.use_backface_culling = True
    palette[name] = material


paint("Cream", "fff6df")
paint("Trim", "273061")
paint("Gasket", "151b3e")
paint("Deck", "28c8c6", .6)
paint("Rail", "1c94b1")
paint("Paint", "e3fffa")
paint("Gold", "ffb723")
paint("Melon", "ff535f")
paint("Honey", "ff8a21")
paint("Cherry", "d83657")
paint("Peppermint", "fffbec")
paint("Wicker", "b05138")


def start(label):
    global collection
    collection = bpy.data.collections.new(label)
    scene.collection.children.link(collection)
    bpy.context.view_layer.active_layer_collection = bpy.context.view_layer.layer_collection.children[label]


def polygon(name, vertices, faces, paint_name, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    collection.objects.link(obj)
    obj.data.materials.append(palette[paint_name])
    for poly in mesh.polygons:
        poly.use_smooth = smooth
    return obj


def round_edges(obj, width, segments):
    if not width:
        return
    bevel = obj.modifiers.new('Mould radius', 'BEVEL')
    bevel.segments = segments
    bevel.width = width
    bevel.harden_normals = True
    normals = obj.modifiers.new('Panel normals', 'WEIGHTED_NORMAL')
    normals.keep_sharp = True


def box(name, pos, dims, color, radius=0, segments=3, angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos, scale=dims)
    obj = bpy.context.object
    obj.name = name
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.z = angle
    obj.data.materials.append(palette[color])
    round_edges(obj, radius, segments)
    return obj


def cylinder(name, p, q, r, color, segments=16, bevel=0):
    axis = Vector(q) - Vector(p)
    bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=r, depth=axis.length,
                                       location=(Vector(p)+Vector(q))/2)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_mode = 'QUATERNION'
    obj.rotation_quaternion = axis.to_track_quat('Z', 'Y')
    obj.data.materials.append(palette[color])
    for poly in obj.data.polygons:
        poly.use_smooth = len(poly.vertices) == 4
    round_edges(obj, bevel, 2)
    return obj


def turn(x, y, z, azimuth):
    return x*cos(azimuth)-y*sin(azimuth), y*cos(azimuth)+x*sin(azimuth), z


def decal(name, coords, color, angle=0, height=.004):
    verts = [turn(x, y, height, angle) for x, y in coords]
    return polygon(name, verts, [tuple(range(len(verts)))], color)


def build_launch():
    start("Launch")
    box("Keel", (0, 0, -4.7), (9.5, 9.5, 1.6), "Gasket", .7, 5)
    box("Lower lip", (0, 0, -3.8), (11.2, 11.2, 1.6), "Rail", .66, 5)
    box("Impact bumper", (0, 0, -2.68), (11.62, 11.62, 3.2), "Trim", .68, 5)
    box("Pressure band", (0, 0, -1.41), (11.67, 11.67, .38), "Gasket", .18)
    box("Rubber rim", (0, 0, -.85), (12, 12, 1.16), "Gold", .35, 5)
    box("Deck surround", (0, 0, -.42), (11.55, 11.55, .7), "Cream", .29, 5)
    box("Race mat", (0, 0, -.24), (11.01, 11.01, .48), "Deck", .22, 5)
    cylinder("Turbine lip", (0,0,-5.49), (0,0,-5.62), 3.5, "Trim", 40, .06)
    cylinder("Turbine core", (0,0,-5.61), (0,0,-5.70), 2.93, "Rail", 40, .04)
    cylinder("Engine", (0,0,-5.69), (0,0,-5.75), 2.1, "Deck", 40, .028)
    cylinder("Engine light", (0,0,-5.74), (0,0,-5.78), 1.38, "Paint", 40)
    for j in range(4):
        a = j*pi/2
        box("Skid", turn(0, -4, -4.87, a), (5, 1.1, .86), "Trim", .32, 3, a)
        box("Slot", turn(0, -5.815, -2.76, a), (7.8, .15, 1.62), "Gasket", .072, 2, a)
        box("Side inlay", turn(0, -5.895, -2.76, a), (7.4, .08, 1.28), "Rail", .035, 2, a)
        for sign in (-1,1):
            x = sign*4.61
            cylinder("Bolt", turn(x,-5.78,-2.78,a), turn(x,-5.88,-2.78,a), .26, "Gasket", 8, .035)
            cylinder("Bolt cap", turn(x,-5.87,-2.78,a), turn(x,-5.91,-2.78,a), .16, "Cream", 8, .015)
            box("Track stripe", turn(sign*3.7, -4.85, .001, a), (2.28,.13,.006), "Paint", angle=a)
            box("Tick", turn(sign*2.17, -4.85, .001, a), (.35,.13,.006), "Paint", angle=a)
        for x in (-1.28,0,1.28):
            vertices = [turn(x+u,-5.945,-2.76+v,a) for u,v in [(-.62,-.46),(.08,-.46),(.62,.46),(-.08,.46)]]
            polygon("Pylon stripes",vertices,[(0,1,2,3)],"Cream")
    for y in (2.05,3.20):
        decal("Forward", [(-1.37,y-.51),(0,y+.04),(1.37,y-.51),(1.37,y+.13),(0,y+.68),(-1.37,y+.13)],"Paint")
    for x in (-3.32,3.32):
        box("Sprint lane", (x,0,.001), (.078,6.8,.006), "Paint")
        for j in range(-3,4):
            box("Sprint graduation", (x*1.09,j,.001), (.23,.065,.006), "Paint")
    for k in range(2):
        for i in range(-4,4):
            if (i+k)%2 == 0:
                box("Check mark", ((i+.5)*.44,-3.8+k*.44,.001),(.44,.44,.006),"Paint")


def build_anchor():
    start("Anchor")
    box("Anchor housing", (0,0,0), (4.91,4.91,4.78), "Cherry", .56, 6)
    for sign in (-1,1):
        box("Collar", (0,0,sign*1.68), (4.96,4.96,.54), "Cream", .2, 4)
        box("Cap", (0,0,sign*2), (5,5,1), "Gold", .43, 5)
    box("Grip", (0,0,0), (5,5,3.1), "Honey", .41, 6)
    sparkle = [(0,-.72),(.24,-.24),(.69,0),(.24,.24),(0,.72),(-.24,.24),(-.69,0),(-.24,-.24)]
    for i in range(4):
        a = i*pi/2
        cylinder("Socket", turn(0,-2.47,0,a),turn(0,-2.57,0,a),1.25,"Cherry",32,.044)
        cylinder("Socket bezel",turn(0,-2.56,0,a),turn(0,-2.65,0,a),1.116,"Cream",32,.036)
        cylinder("Socket inset",turn(0,-2.64,0,a),turn(0,-2.7,0,a),.89,"Melon",32,.025)
        points = [turn(u,-2.706,v,a) for u,v in sparkle]
        polygon("Sparkle", points, [tuple(range(8))],"Cream")
        for sign in (-1,1):
            cylinder("Screw",turn(sign*1.8,-2.48,0,a),turn(sign*1.8,-2.52,0,a),.11,"Cream",8)
    for sign in (-1,1):
        cylinder("Lid", (0,0,sign*2.47),(0,0,sign*2.55),1.47,"Honey",32,.03)
        cylinder("Target", (0,0,sign*2.54),(0,0,sign*2.58),1.28,"Cream",32,.018)
        cylinder("Socket inset", (0,0,sign*2.57),(0,0,sign*2.62),1,"Melon",32,.018)
        decal("Sparkle",[(u*1.1,v*1.1*sign) for u,v in sparkle],"Cream",height=sign*2.626)


def build_balloon():
    start("Balloon")
    # Ripstop gores, inflated at the center of each strip.
    profile = [(.68,-2.9),(.72,-2.48),(1.23,-1.8),(1.93,-1.04),(2.56,-.16),
               (2.91,.78),(3.0,1.68),(2.9,2.52),(2.53,3.28),(1.9,3.97),
               (1.1,4.38),(.25,4.58),(0,4.61)]
    for i in range(12):
        points, faces = [], []
        for j,(r,z) in enumerate(profile):
            for k in range(5):
                a = (i+k/4)*tau/12
                radius = r*(1+.032*sin(k*pi/4))
                points.append((radius*cos(a),radius*sin(a),z))
                if j and k:
                    m = len(points)-1
                    faces.append((m-6,m-5,m,m-1))
        polygon("Gore",points,faces,"Peppermint" if i%2 else "Melon",True)
    cylinder("Crown",(0,0,4.49),(0,0,4.75),.48,"Gold",24,.10)
    for i in range(6):
        a = tau*i/6+tau/24
        cylinder("Tie",turn(0,2.9,.5,a),turn(0,3.03,.5,a),.23,"Gold",12,.03)
        previous = turn(0,2.98,.5,a)
        for j in range(1,7):
            point = turn(0,2.98-.25*sin(pi*j/6),.5-.65*sin(pi*j/6),a+tau*j/36)
            cylinder("Swag",previous,point,.07,"Gold",8)
            previous = point
    cylinder("Collar",(0,0,-3.02),(0,0,-2.46),.8,"Gold",24,.07)
    for i in range(4):
        a = pi/4+i*pi/2
        cylinder("Tether",turn(0,.73,-2.95,a),turn(0,.96,-4.55,a),.042,"Trim",8)
    box("Basket",(0,0,-5.02),(1.54,1.54,1.22),"Wicker",.18)
    box("Basket rim",(0,0,-4.51),(1.68,1.68,.36),"Gold",.14)
    box("Basket stripe",(0,0,-4.94),(1.57,1.57,.14),"Cream",.058,2)


def export(group):
    # Keep bevels and parts editable in Blender. Merge evaluated copies on export, one
    # surface per material.
    bpy.ops.object.select_all(action='DESELECT')
    deps = bpy.context.evaluated_depsgraph_get()
    copies = []
    for source in list(group.objects):
        mesh = bpy.data.meshes.new_from_object(source.evaluated_get(deps))
        prop = bpy.data.objects.new("Baked",mesh)
        scene.collection.objects.link(prop)
        prop.matrix_world = source.matrix_world
        prop.select_set(True)
        copies.append(prop)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.object.join()
    merged = bpy.context.object
    merged.name = group.name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    result = bpy.ops.export_scene.gltf(filepath=str(OUT/f"{group.name.lower()}.glb"),
        export_format="GLB", export_apply=True, export_yup=True, use_selection=True)
    if 'FINISHED' not in result:
        raise RuntimeError(f'Export failed: {group.name}')
    bpy.data.objects.remove(merged,do_unlink=True)


build_launch()
build_anchor()
build_balloon()
groups = list(scene.collection.children)
for group in groups:
    export(group)
for x,group in zip((0,10,-11),groups):
    for obj in group.objects:
        obj.location.x += x
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "arena.blend"),compress=True)
