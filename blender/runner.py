"""Build Cloud Circuit's runner. Keep parts editable in the .blend.
The GLB joins meshes per joint. Append -- --render for turntables.

blender -b --factory-startup -P blender/runner.py
"""
from pathlib import Path
from math import pi, sin, cos, copysign, radians
import sys

import bmesh
import bpy
from mathutils import Vector, Matrix

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'blender/source/runner.blend'
MODEL = ROOT / 'game/assets/models/runner.glb'
VIEWS = ROOT / 'build/review/runner'
for path in (SOURCE.parent, MODEL.parent, VIEWS):
    path.mkdir(exist_ok=True, parents=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
bpy.context.preferences.filepaths.save_version = 0
scene.unit_settings.system = 'METRIC'


def srgb(value):
    def linear(c):
        x = int(c, 16) / 255
        return x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4
    return tuple(linear(value[i:i + 2]) for i in (0, 2, 4)) + (1,)


def color(name, hexcode, roughness=.41):
    mat = bpy.data.materials.new(name)
    mat.use_backface_culling = True
    mat.diffuse_color = srgb(hexcode)
    bsdf = mat.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = mat.diffuse_color
    bsdf.inputs['Roughness'].default_value = roughness
    return mat


suit = color('Suit', 'FF4562', .34)
ink = color('Midnight', '192544')
dark = color('Licorice', '171635', .22)
white = color('Milk', 'FFF9EF')
face = color('Fondant', 'FFE5BA', .54)
gold = color('Saffron', 'FFB11A')
cheek = color('Peach', 'FF907E')

parts = {}


def joint(name, origin, parent=None):
    empty = bpy.data.objects.new(name, None)
    scene.collection.objects.link(empty)
    empty.empty_display_size = .10
    empty.empty_display_type = 'PLAIN_AXES'
    empty.parent = parent
    empty.location = Vector(origin) - (parts[parent] if parent else Vector())
    parts[empty] = Vector(origin)
    return empty


def mesh(part, name, points, faces, materials, indices=None, smooth=True):
    data = bpy.data.meshes.new(name)
    data.from_pydata([Vector(v) - parts[part] for v in points], [], faces)
    data.update()
    for mat in (materials if isinstance(materials, list) else [materials]):
        data.materials.append(mat)
    for p in data.polygons:
        p.use_smooth = smooth
        if indices:
            p.material_index = indices[p.index]
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.parent = part
    return obj


def spow(x, n):
    return copysign(abs(x) ** n, x)


def round_path(samples):
    """Catmull–Rom midpoints on a list of cross-section parameters."""
    curve = []
    for i in range(len(samples) - 1):
        curve.append(samples[i])
        neighbors = (samples[max(i-1, 0)], samples[i], samples[i+1],
                     samples[min(i+2, len(samples)-1)])
        curve.append(tuple((9*(b+c) - a-d)/16 for a, b, c, d in zip(*neighbors)))
    return curve + [samples[-1]]


def loft(part, name, rings, mats):
    """Closed sweep. Each ring is center, two radius vectors, and roundness."""
    points, faces, indices = [], [], []
    n = rings[0][4]
    if not isinstance(mats, list):
        mats = [mats] * (len(rings) - 1)
    palette = list(dict.fromkeys(mats))
    for i, (p, u, v, exponent, _) in enumerate(rings):
        for j in range(n):
            t = j * 2 * pi / n
            points.append(Vector(p) + Vector(u) * spow(cos(t), exponent) +
                          Vector(v) * spow(sin(t), exponent))
            if i:
                a, b = (i - 1) * n + j, (i - 1) * n + (j + 1) % n
                faces.append((a, b, b + n, a + n))
                indices.append(palette.index(mats[i - 1]))
    faces.extend((tuple(reversed(range(n))), tuple(range(len(points) - n, len(points)))))
    indices.extend((0, palette.index(mats[-1])))
    return mesh(part, name, points, faces, palette, indices)


def puff(part, name, p, radii, mat, shape=1., n=20, rows=12, rotation=0):
    """Smooth superellipsoid. Local Y-axis rotation is in degrees."""
    transform = Matrix.Rotation(radians(rotation), 3, 'Y')
    rx, ry, rz = radii
    rings = []
    for i in range(rows + 1):
        a = pi * (i / rows - .5)
        r, z = max(spow(cos(a), shape), .012), spow(sin(a), shape)
        rings.append((Vector(p) + transform @ Vector((0, 0, rz * z)),
                      transform @ Vector((rx * r, 0, 0)), (0, ry * r, 0), shape, n))
    return loft(part, name, rings, mat)


def stack(part, name, path, mat, shape=1., n=24):
    rings = [((x, y, z), (rx, 0, 0), (0, ry, 0), shape, n)
             for x, y, z, rx, ry in path]
    return loft(part, name, rings, mat)


def tube(part, name, path, rad, mat, n=10):
    rings = []
    for i, p in enumerate(path):
        axis = (Vector(path[min(i + 1, len(path) - 1)]) - Vector(path[max(i - 1, 0)])).normalized()
        right = Vector((0, 1, 0)).cross(axis).normalized()
        up = axis.cross(right)
        r = rad[i] if isinstance(rad, list) else rad
        rings.append((p, right * r, up * r, 1, n))
    return loft(part, name, rings, mat)


def badge(part, name, shape, y, height, mat, bevel=.006):
    """A bevelled raised graphic in the XZ plane facing backward."""
    shape = list(reversed(shape))
    pts = [(x, dy, z) for dy in (y, y - height) for x, z in shape]
    n = len(shape)
    faces = [tuple(reversed(range(n))), tuple(range(n, 2*n))]
    faces.extend((i, (i+1) % n, (i+1) % n+n, i+n) for i in range(n))
    obj = mesh(part, name, pts, faces, mat, smooth=False)
    mod = obj.modifiers.new('Piping', 'BEVEL')
    mod.width, mod.segments = bevel, 3
    mod.harden_normals = True
    return obj


body = joint('Body', (0, 0, .47))
head = joint('Head', (0, 0, 1.095))
# A pear silhouette. The shoulder and thigh joints articulate inside the suit.
stack(body, 'Jumpsuit', [
    (0, 0, .30, .045, .06), (0, 0, .312, .15, .15),
    (0, 0, .368, .286, .239), (0, 0, .44, .353, .284),
    (0, 0, .555, .390, .32), (0, 0, .695, .393, .326),
    (0, 0, .82, .37, .304), (0, 0, .938, .349, .275),
    (0, 0, 1.01, .319, .249), (0, 0, 1.09, .23, .185),
    (0, 0, 1.13, .07, .06)
], suit, .94, 32)
stack(body, 'Padded collar', [
    (0, 0, .945, .272, .212), (0, 0, .961, .352, .279),
    (0, 0, .994, .373, .294), (0, 0, 1.055, .363, .29),
    (0, 0, 1.087, .308, .248), (0, 0, 1.09, .223, .207),
], [ink, ink, gold, gold, gold], .91, 28)
tube(body, 'Jacket tape', [(0, .30, .5), (0, .321, .595),
    (0, .32, .70), (0, .302, .82), (0, .269, .95), (0, .27, .97)], .018, ink)
puff(body, 'Zip', (0, .301, .899), (.036, .027, .064), gold, .55, 12, 8)

# A little mailbag with a high-contrast enamel relay badge, legible from behind.
puff(body, 'Pack welt', (0, -.316, .742), (.263, .114, .233), ink, .47, 24)
puff(body, 'Pack', (0, -.362, .742), (.236, .116, .211), gold, .48, 24)
puff(body, 'Patch', (0, -.468, .742), (.158, .023, .158), ink, 1, 28)
badge(body, 'Flash', [(-.031, .861), (.078, .861), (.022, .767),
    (.106, .767), (-.061, .610), (-.025, .715), (-.105, .715)], -.483, .025, white)
puff(body, 'Pom', (0, -.329, .419), (.122, .124, .113), white, 1, 20, 10)

# Swept helmet, sculpted seam and rounded face panel with one continuous skin.
stations = [
    (-.403, .028, .023), (-.398, .107, .09), (-.379, .208, .173),
    (-.335, .327, .272), (-.274, .416, .351), (-.184, .477, .404),
    (-.074, .508, .431), (.017, .51, .432), (.111, .501, .420),
    (.185, .481, .391), (.249, .449, .35), (.288, .416, .317),
    (.296, .408, .305), (.297, .397, .292), (.313, .389, .285),
    (.348, .367, .262), (.387, .307, .219), (.412, .23, .161),
    (.428, .143, .097), (.433, .062, .043), (.434, .022, .015)
]
stations = round_path(stations[:13]) + stations[13:]
zc = 1.464
loft(head, 'Bonnet', [((0, y, zc), (rx, 0, 0), (0, 0, -rz), .84, 40)
                      for y, rx, rz in stations],
     [suit] * 24 + [ink] * 2 + [face] * 6)

# Twin sport stripes follow the bonnet surface around the crown and nape.
for sign, label in ((-1, 'L'), (1, 'R')):
    verts, faces = [], []
    for i, (y, rx, rz) in enumerate(stations[:25]):
        for dx in (.022, .087):
            x = min(rx * .91, dx)
            z = (1 - (x / rx) ** (2 / .84)) ** (.84 / 2) * rz
            verts.append((sign * x, y + y * .004, zc + z + .0017))
        if i:
            f = (2 * i - 2, 2 * i - 1, 2 * i + 1, 2 * i)
            faces.append(f if sign > 0 else f[::-1])
    stripe = mesh(head, 'Crown stripe.'+label, verts, faces, white)
    mod = stripe.modifiers.new('Flush fit', 'SOLIDIFY')
    mod.thickness = .005

    # Playful floppy ears, with movable roots and a cream tip.
    ear = joint('Ear'+label, (sign * .385, -.028, 1.642), head)
    rings = []
    path = [
        (.34, -.028, 1.638, 32, .093, .09),
        (.43, -.015, 1.692, 29, .104, .099),
        (.519, -.014, 1.718, 1, .101, .115),
        (.594, -.023, 1.698, -30, .099, .121),
        (.659, -.045, 1.627, -61, .110, .128),
        (.701, -.071, 1.513, -78, .126, .138),
        (.718, -.090, 1.431, -86, .124, .136),
        (.72, -.10, 1.388, -89, .118, .13),
        (.719, -.106, 1.344, -94, .104, .119),
        (.714, -.111, 1.312, -98, .077, .088),
        (.711, -.113, 1.293, -98, .040, .047),
        (.71, -.113, 1.288, -98, .01, .011)
    ]
    for x, y, z, tilt, w, d in round_path(path):
        a = radians(tilt)
        rings.append(((sign*x, y, z), (0, d*sign, 0), (-sign*w*sin(a), 0, w*cos(a)), .90, 20))
    loft(ear, 'Floppy ear.' + label, rings, [suit] * 12 + [white] * 2 + [suit] * 8)

    puff(head, 'Headset.'+label, (sign*.477, .019, 1.423),
         (.073, .183, .193), ink, 1, 20, 12)
    puff(head, 'Ear pad.'+label, (sign*.519, .019, 1.423),
         (.052, .139, .147), gold, 1, 20, 12)

    puff(head, 'Eye.'+label, (sign*.153, .415, 1.487), (.054, .034, .082), dark, .90)
    puff(head, 'Glimmer.'+label, (sign*.153 + .014, .445, 1.526),
         (.016, .009, .017), white, 1, 12, 8)
    puff(head, 'Cheek.'+label, (sign*.245, .400, 1.401),
         (.052, .019, .031), cheek, 1., 16, 8)
    puff(head, 'Muzzle.'+label, (sign*.048, .416, 1.392),
         (.088, .046, .068), white, .97, 20, 10)
    tube(head, 'Smile.'+label, [(0, .467, 1.401), (sign*.015, .466, 1.387),
         (sign*.030, .465, 1.382), (sign*.048, .464, 1.386),
         (sign*.058, .463, 1.397)], [.009, .009, .009, .009, .005], dark, 8)

    arm = joint('Arm'+label, (sign*.345, 0, .95))
    loft(arm, 'Sleeve.'+label, [
        ((sign*x, 0, z), (r, 0, sign*slope*r), (0, r, 0), .94, 20)
        for x,z,r,slope in [
            (.540, .56, .113, .32), (.526, .624, .125, .32), (.498, .702, .124, .34),
            (.472, .786, .125, .32), (.423, .900, .142, .2), (.393, .954, .14, .16),
            (.367, 1.012, .114, .12), (.357, 1.055, .070, .08), (.352, 1.068, .017, 0)
        ]], [ink, white, suit, suit, suit, suit, suit, suit])
    puff(arm, 'Cuff.'+label, (sign*.54, .007, .59),
         (.147, .144, .068), gold, .65, 20, 10, -sign*18)
    puff(arm, 'Glove.'+label, (sign*.577, .041, .474),
         (.152, .163, .147), ink, .83, 20, 12, -sign*18)
    puff(arm, 'Thumb.'+label, (sign*.507, .151, .504),
         (.084, .081, .089), ink, 1, 16, 8)

    leg = joint('Leg'+label, (sign*.185, 0, .43))
    x = sign*.185
    puff(leg, 'Legging.'+label, (x, 0, .34), (.143, .15, .19), ink, .86, 20, 10)
    puff(leg, 'Sock.'+label, (x, 0, .251), (.157, .16, .067), white, .64, 20, 8)
    shoe = stack(leg, 'Trainer.'+label, [
        (x, y, z, rx, ry) for y,z,rx,ry in [
            (.057, 0, .122, .166), (.057, .009, .162, .210),
            (.057, .024, .171, .226), (.057, .049, .171, .226),
            (.057, .080, .17, .224), (.057, .098, .164, .218),
            (.056, .138, .163, .217), (.050, .171, .156, .209),
            (.036, .193, .153, .199), (.019, .212, .150, .176), (.006, .237, .141, .147),
            (.0, .256, .079, .086)
        ]], [ink]*3 + [white]*2 + [suit]*6, .78, 24)
    for j in range(5, 8):
        for k in range(2, 10):
            shoe.data.polygons[j * 24 + k].material_index = 1
    # Pull the corner of the toe cap around the side of the trainer.
    for j, height in ((6, .123), (7, .144), (8, .168)):
        for k in (2, 10):
            shoe.data.vertices[j * 24 + k].co.z = height - parts[leg].z
    for k in (3, 9):
        shoe.data.vertices[8 * 24 + k].co.z = .187 - parts[leg].z
    puff(leg, 'Heel tab.'+label, (x, -.157, .163), (.053, .021, .057), gold, .50, 12, 8)

puff(head, 'Button nose', (0, .47, 1.421), (.042, .031, .030), dark, .91, 16, 10)


def studio():
    """Keep a studio in the editable source, outside the export selection."""
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 10
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.resolution_x = scene.render.resolution_y = 680
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Medium High Contrast'
    scene.world = bpy.data.worlds.new('Studio')
    scene.world.color = (.54, .65, .88)
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, -.002))
    ground = bpy.context.object
    ground.name = 'Studio floor'
    ground.data.materials.append(color('Background', 'C1E5F1'))

    for pos, strength, size, name in [
        ((-3, 4, 6), 580, 4., 'Softbox'),
        ((2, -3, 4), 420, 3., 'Rim'),
        ((3, 3, 2), 130, 4., 'Fill'),
    ]:
        bpy.ops.object.light_add(type='AREA', location=pos)
        obj = bpy.context.object
        obj.name = name
        obj.data.energy = strength
        obj.data.shape = 'DISK'
        obj.data.size = size
        obj.rotation_euler = (Vector((0,0,1)) - obj.location).to_track_quat('-Z','Y').to_euler()
    bpy.ops.object.camera_add()
    scene.camera = bpy.context.object
    scene.camera.data.type = 'ORTHO'
    scene.camera.data.ortho_scale = 2.24
    view(-30)


def view(deg, height=1.78):
    cam = scene.camera
    a = radians(deg)
    cam.location = (4 * sin(a), 4 * cos(a), height)
    cam.rotation_euler = (Vector((0,0,.93)) - cam.location).to_track_quat('-Z', 'Y').to_euler()


def validate(obj):
    """Closed, outward-facing islands are important with backface culling."""
    bm = bmesh.new()
    try:
        bm.from_mesh(obj.data)
        if not all(edge.is_manifold and edge.is_contiguous for edge in bm.edges):
            raise ValueError(f'Broken seam in {obj.name}')
        if bm.calc_volume(signed=True) <= 0 or any(f.calc_area() < 1e-13 for f in bm.faces):
            raise ValueError(f'Invalid faces in {obj.name}')
    finally:
        bm.free()


def export():
    bpy.ops.object.select_all(action='DESELECT')
    for part in parts:
        objs = [obj for obj in part.children if obj.type == 'MESH']
        for obj in objs:
            obj.select_set(True)
            bpy.context.view_layer.objects.active = obj
            for mod in list(obj.modifiers):
                bpy.ops.object.modifier_apply(modifier=mod.name)
            validate(obj)
        if len(objs) > 1:
            bpy.ops.object.join()
        bpy.context.object.name = part.name + 'Shell'
        bpy.context.object.data.name = part.name + 'Shell'
        bpy.ops.object.select_all(action='DESELECT')
    for obj in scene.objects:
        obj.select_set(obj in parts or obj.parent in parts)
    out = bpy.ops.export_scene.gltf(filepath=str(MODEL), export_format='GLB', use_selection=True,
                                     export_yup=True, export_apply=True, export_cameras=False,
                                     export_lights=False, export_texcoords=False, export_animations=False)
    if 'FINISHED' not in out:
        raise RuntimeError('Runner export failed')


def action_pose():
    """Test joint coverage at the extremes of a swing, after the rest export."""
    for name, angles in {
        'Head': (12, -7, -12), 'ArmR': (117, -8, 0),
        'ArmL': (-30, 54, 0), 'LegL': (-62, 15, 0),
        'LegR': (29, -15, 0), 'EarL': (-47, 12, 0), 'EarR': (-38, -9, 0)
    }.items():
        bpy.data.objects[name].rotation_euler = tuple(map(radians, angles))


studio()
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE))
export()
if '--render' in sys.argv:
    for label, angle, height in [('hero', -29, 1.68), ('rear', 180, 2.25),
                                 ('front', 0, 1.18), ('profile', 90, 1.70),
                                 ('reach', 46, 1.75), ('swing', 142, 2.42)]:
        if label == 'reach':
            action_pose()
            scene.camera.data.ortho_scale = 2.5
        view(angle, height)
        scene.render.filepath = str(VIEWS / (label + '.png'))
        bpy.ops.render.render(write_still=True)
