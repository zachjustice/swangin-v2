"""Build single-surface GLBs in Godot metres, +Z toward the viewer.

View Paint in Blender's Solid mode. Motion stores surface type in U.
Blender V is 1 − weight, so Godot V equals weight.
"""
from functools import lru_cache
from math import cos, sin, pi, tau, sqrt
from pathlib import Path

import bpy
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / 'game/assets/models'
SCENES = ROOT / 'blender/source'
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
MATTE, BRASS, FLAG, TAIL, SUNLEAF, WING, WATER = range(7)


def begin():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    MODELS.mkdir(exist_ok=True, parents=True)
    SCENES.mkdir(exist_ok=True, parents=True)


def save(name):
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == 'VIEW_3D':
                area.spaces.active.shading.color_type = 'VERTEX'
                area.spaces.active.clip_end = 5000
    bpy.ops.wm.save_as_mainfile(filepath=str(SCENES / (name+'.blend')), compress=True)


@lru_cache(None)
def paint(color):
    if type(color) != str:
        return color
    # Linear RGB stored in the glTF color stream.
    return tuple((int(color[i:i+2], 16)/255+.055)**2.4/1.055**2.4 for i in (0, 2, 4))


def tint(color, factor):
    return tuple(min(1, n*factor) for n in paint(color))


def blend(a, b, t):
    return tuple(i*(1-t)+j*t for i, j in zip(paint(a), paint(b)))


class Form:
    def __init__(self, name, moving=(4, 5, 6)):
        self.name = name
        self.moving = moving
        self.points = []
        self.faces = []
        self.colors = []
        self.uv = []

    def grid(self, nu, nv, point, color, family=MATTE, weight=0,
             loop_u=False, loop_v=False, flip=False):
        start = len(self.points)
        cols, rows = nu+int(not loop_u), nv+int(not loop_v)
        for j in range(rows):
            for i in range(cols):
                u, v = i/nu, j/nv
                x, y, z = point(u, v)
                self.points.append((x, -z, y))
                c = color(u, v) if callable(color) else color
                w = weight(u, v) if callable(weight) else weight
                self.colors.append((*paint(c), 1))
                kind = family(u, v) if callable(family) else family
                self.uv.append((kind, 1-w))
        for j in range(nv):
            a = start+j*cols
            b = start+((j+1) % rows)*cols
            for i in range(nu):
                k = (i+1) % cols
                q = (a+i, a+k, b+k, b+i)
                self.faces.append(q[::-1] if flip else q)

    def lathe(self, center, profile, color, family=MATTE, segments=24, axis=Y, weight=0):
        axis = axis.normalized()
        e = (Z if abs(axis.z) < .95 else X).cross(axis).normalized()
        f = axis.cross(e)
        center = V(center)
        def point(u, v):
            radius, height = profile[round(v*(len(profile)-1))]
            return center + axis*height + (e*cos(u*tau)+f*sin(u*tau))*max(radius, .0001)
        # Walk profile from base up. Normals look outward.
        self.grid(segments, len(profile)-1, point, color, family, weight, loop_u=True)

    def orb(self, center, radii, color, family=MATTE, steps=12, rings=7, weight=0):
        x, y, z = radii
        def point(u, v):
            t = (v-.5)*(pi-.001)
            return V(center) + V((cos(t)*x*cos(u*tau), y*sin(t), -cos(t)*z*sin(u*tau)))
        self.grid(steps, rings, point, color, family, weight, loop_u=True)

    def hoop(self, center, normal, radius, wire, color, family=MATTE, steps=24, sides=8):
        normal = normal.normalized()
        e = normal.cross(Y if abs(normal.y) < .97 else X).normalized()
        f = normal.cross(e)
        def point(u, v):
            line = e*cos(u*tau) + f*sin(u*tau)
            return V(center)+line*(radius+wire*cos(v*tau))+normal*wire*sin(v*tau)
        self.grid(steps, sides, point, color, family, loop_u=True, loop_v=True)

    def vein(self, path, radius, color, family=MATTE, sides=6, weight=0):
        pts = list(map(V, path))
        frames = []
        for j, p in enumerate(pts):
            axis = (pts[min(j+1, len(pts)-1)]-pts[max(0, j-1)]).normalized()
            if not frames:
                spoke = axis.orthogonal().normalized()
            else:
                spoke = (spoke - axis*axis.dot(spoke)).normalized()
            frames.append((p, spoke, axis.cross(spoke)))
        def point(u, v):
            c, e, f = frames[round(v*(len(frames)-1))]
            r = radius(v) if callable(radius) else radius
            return c+r*(e*cos(tau*u)+f*sin(tau*u))
        self.grid(sides, len(pts)-1, point, color, family, weight, loop_u=True)

    def bake_contacts(self, mesh, radius, samples=30):
        """Bake close ambient shadow into linear colors for distant props."""
        tree = BVHTree.FromPolygons(self.points, self.faces)
        directions = []
        for i in range(samples):
            a = 2.399963*i
            h = (i+.5)*2./samples - 1.
            span = sqrt(1.-h*h)
            directions.append(V((cos(a)*span,sin(a)*span,h)))
        for v in mesh.vertices:
            if self.uv[v.index][0] in self.moving:
                continue
            n = v.normal
            origin = v.co+n*.024
            shadow, weight = 0., .001
            for d in directions:
                w = n.dot(d)
                if w <= 0.:
                    continue
                weight += w
                _, _, _, distance = tree.ray_cast(origin,d,radius)
                if distance:
                    shadow += w*(1.-distance/radius)**.58
            albedo = self.colors[v.index][:3]
            occ = (1.-shadow/weight)**1.74
            self.colors[v.index] = tuple(x*(.12+.88*occ) for x in albedo)+(1.,)

    def export(self, offset=(0, 0, 0), contact_radius=None):
        # Weld loops for smooth normals and Godot’s automatic silhouette LODs. Keep one material.
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.points, [], self.faces)
        mesh.update()
        if contact_radius:
            self.bake_contacts(mesh, contact_radius)
        attr = mesh.color_attributes.new(name='Paint', type='FLOAT_COLOR', domain='POINT')
        attr.data.foreach_set('color', [x for c in self.colors for x in c])
        uv = mesh.uv_layers.new(name='Motion')
        uv.data.foreach_set('uv', [x for loop in mesh.loops for x in self.uv[loop.vertex_index]])
        mesh.polygons.foreach_set('use_smooth', [True]*len(mesh.polygons))
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        bpy.ops.object.select_all(action='DESELECT')
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        status = bpy.ops.export_scene.gltf(
            filepath=str(MODELS / (self.name+'.glb')), export_format='GLB', export_yup=True,
            export_vertex_color='ACTIVE', export_materials='NONE', use_selection=True)
        if 'FINISHED' not in status:
            raise RuntimeError('Export failed: '+self.name)
        obj.location = offset
        print(self.name, len(mesh.vertices), 'points', len(self.faces)*2, 'triangles')
