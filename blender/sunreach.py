from math import ceil, cos, sin, tau
from pathlib import Path
import random
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from canopy_mesh import Form, MODELS, X, Y, begin, save
import sunreach_horizon
import sunreach_leaves
import sunreach_weather
from sunreach_bark import plates, unwrap
from sunreach_boughs import SEEDS, STEMS
from sunreach_forks import branches
from sunreach_preview import studio
from sunreach_roots import buttresses
from sunreach_shoots import INSET
from redwood_clearance import Sprays

VOXEL = .28


def blender(p):
    return V((p[0], -p[2], p[1]))


def kinks(knots, seed):
    rng = random.Random(seed)
    result = [knots[0]]
    for p,q in zip(knots,knots[1:]):
        a,b = V(p),V(q)
        length = (a.xyz-b.xyz).length
        if p[3]<3. and length>3.2 and rng.random()<.74:
            t = rng.uniform(.24,.71)
            v = a.lerp(b,t)
            change = V(tuple(rng.uniform(-1.,1.) for _ in range(3)))
            axis = (b.xyz-a.xyz).normalized()
            strength = min(1.,(3.2-p[3])*.72)
            shift = (change-axis*change.dot(axis))*rng.uniform(.062,.183)*length*strength
            result.append((*tuple(v.xyz+shift),v.w*rng.uniform(.97,1.056)))
        result.append(q)
    return result


def scaffold():
    for name,knots in STEMS.items():
        seed = SEEDS[name]*2.717
        yield name,kinks(knots,seed),seed,72 if name=='Heart' else 32
    for i,(name,knots) in enumerate(branches()):
        yield name,kinks(knots,528+i),528+i,14
    for i,knots in enumerate(buttresses()):
        yield 'Root '+str(i+1),knots,418+i,24


def axes(growth):
    collection = bpy.data.collections.new('Growth curves')
    bpy.context.scene.collection.children.link(collection)
    collection.hide_render = True
    for name,knots,_,_ in growth:
        data = bpy.data.curves.new(name, 'CURVE')
        data.dimensions = '3D'
        spline = data.splines.new('BEZIER')
        spline.bezier_points.add(len(knots)-1)
        for point, k in zip(spline.bezier_points, knots):
            point.co = blender(k)
            point.radius = k[3]
            point.handle_left_type = point.handle_right_type = 'AUTO'
        obj = bpy.data.objects.new(name, data)
        collection.objects.link(obj)
        obj.hide_set(True)


def samples(knots, interval):
    points = [V(k) for k in knots]
    for i, (p, q) in enumerate(zip(points, points[1:])):
        prev = points[max(i-1,0)]
        after = points[min(i+2,len(points)-1)]
        length = (q-p).length
        bend = .56+.44*min(1.,max(.0,(p.w-.8)/2.4))
        a = (q-prev)*length*bend/((p-prev).length+length)
        b = (after-p)*length*bend/((after-q).length+length)
        count = max(3,ceil(length/interval))
        for j in range(count):
            t = j/count
            yield p.lerp(q,t*t*(3-2*t))+(a*(1-t)-b*t)*(t*(1-t))
    yield points[-1]


class Wood:
    def __init__(self):
        self.points = []
        self.faces = []
        self.flow = []

    def grow(self, knots, seed, sides, hollow=False):
        path = list(samples(knots,.68))
        along = 0.
        x = Y
        first = len(self.points)
        tiles = max(1,round(min(7.5,knots[0][3]*.61)*tau/6.))
        for i, knot in enumerate(path):
            p, r = knot.xyz, knot.w
            a = path[max(i-1,0)].xyz
            b = path[min(i+1,len(path)-1)].xyz
            tangent = (b-a).normalized()
            if not i and abs(tangent.dot(x))>.9:
                x = X
            x = (x-tangent*tangent.dot(x)).normalized()
            z = tangent.cross(x)
            along += (p-a).length
            angle = seed+along*.091+.29*sin(along*.31+seed)
            width = 1. + .062*sin(angle*.68)
            if hollow:
                width = 1.47
            for j in range(sides):
                theta = tau*j/sides
                spoke = x*(cos(theta)*width)+z*sin(theta)
                phase = theta+.054*sin(angle*1.83+theta*3.)
                wave = .059*sin(3*phase+angle)+.043*sin(5*phase-angle*.44)
                wave += .028*sin(9*phase+.27*angle)+.021*sin(13*phase-angle)
                swell = (.041*sin(.83*along+seed)+.023*sin(.42*along+1.9*seed))*min(1.,2.4/r)
                if spoke.y>.43 and not hollow:
                    wave *= .47
                    spoke.y -= .23*(spoke.y-.43)**2
                pos = p+spoke*(r*(1.+wave+swell))
                pos.y = max(pos.y,-88.+.14*sin(pos.x*.39)+.12*sin(pos.z*.71))
                self.points.append(blender(pos))
                self.flow.append((j/sides,along/11.+seed%1.,tiles,seed))
            if i:
                row = first+(i-1)*sides
                for j in range(sides):
                    a0 = row+j
                    a1 = row+(j+1)%sides
                    self.faces.append((a0,a1,a1+sides,a0+sides))
        last = first+(len(path)-1)*sides
        self.faces.append(tuple(reversed(range(first,first+sides))))
        self.faces.append(tuple(range(last,last+sides)))

    def link(self, name):
        data = bpy.data.meshes.new(name)
        data.from_pydata(self.points,[],self.faces)
        data.update()
        obj = bpy.data.objects.new(name,data)
        bpy.context.scene.collection.objects.link(obj)
        bpy.context.view_layer.objects.active = obj
        return obj


def modifier(obj, kind, **values):
    mod = obj.modifiers.new(kind,kind)
    for key, value in values.items():
        setattr(mod,key,value)
    bpy.context.view_layer.objects.active = obj
    status = bpy.ops.object.modifier_apply(modifier=mod.name)
    if 'FINISHED' not in status:
        raise RuntimeError(kind+' on '+obj.name)
    print(kind,len(obj.data.vertices),len(obj.data.polygons),flush=True)


def check_surface(mesh):
    surface = bmesh.new()
    surface.from_mesh(mesh)
    spurs = [v for v in surface.verts if len(v.link_faces)==1 and len(v.link_edges)==2]
    if spurs:
        bmesh.ops.delete(surface,geom=spurs,context='VERTS')
    start = max(surface.verts,key=lambda v:v.co.z)
    stack = [start]
    start.tag = True
    while stack:
        root = stack.pop()
        for edge in root.link_edges:
            child = edge.other_vert(root)
            if not child.tag:
                stack.append(child)
                child.tag = True
    debris = [v for v in surface.verts if not v.tag]
    if any(v.co.z>-54. for v in debris):
        raise RuntimeError("Detached limb in the crown")
    if debris:
        bmesh.ops.delete(surface,geom=debris,context='VERTS')
    surface.to_mesh(mesh)
    open_edges = sum(1 for edge in surface.edges if not edge.is_manifold)
    surface.free()
    if open_edges:
        raise RuntimeError(f"Heartwood has {open_edges} unsealed edges")


def shape_forks(x,y,z):
    def falloff(cx,cy,cz,rx,ry,rz):
        w = np.maximum(.0,1.-((x-cx)/rx)**2-((y-cy)/ry)**2-((z-cz)/rz)**2)
        return w*w*(3.-2.*w)
    arch = falloff(-12.5,27.4,-3.,9.,10.2,10.6)
    x -= 1.05*arch
    y -= 2.98*arch
    window = np.maximum(.0,1.-((x+11.4)/3.4)**2-((y-33.86)/2.9)**2-((z-7.6)/3.7)**2)
    x += .46*window**2
    saddle = 33.63+.293*(z-3.)-.028*(z-3.)**2+.06*(x+12.3)**2
    y += .78*(saddle-y)*falloff(-12.1,33.5,2.,5.7,5.55,10.)
    z += 1.81*falloff(-41.83,71.6,-9.95,4.85,4.7,5.)


def finish_forks(mesh,wood,growth):
    surface = np.empty((len(mesh.vertices),3),np.float32)
    mesh.vertices.foreach_get('co',surface.ravel())
    frame = np.asarray(wood.points,np.float32)
    for x,back,y in (surface.T,frame.T):
        z = -back
        shape_forks(x,y,z)
        back[:] = -z
    mesh.vertices.foreach_set('co',surface.ravel())
    wood.points = frame.tolist()
    for _,knots,_,_ in growth:
        points = np.asarray(knots,dtype=float)
        shape_forks(*points[:,:3].T)
        knots[:] = points.tolist()


def round_collar(bark):
    weights = bark.vertex_groups.new(name='Arch collar')
    for v in bark.data.vertices:
        x,back,y = v.co
        w = 1.-((x+13.)/5.)**2-((back+3.)/4.5)**2-((y-27.75)/4.2)**2
        if w>.0:
            weights.add([v.index],w*w,'REPLACE')
    modifier(bark,'SMOOTH',vertex_group=weights.name,factor=.56,iterations=40)
    bark.vertex_groups.remove(bark.vertex_groups['Arch collar'])


def core(growth):
    wood = Wood()
    for _,knots,seed,sides in growth:
        wood.grow(knots,seed,sides)
    bark = wood.link('Heartwood')
    modifier(bark,'REMESH',mode='VOXEL',voxel_size=VOXEL,adaptivity=.0)
    eye = Wood()
    eye.grow([(-13,5,17,2.45),(-16,5,11,5.14),(-19,4.3,5,4.84),(-21.8,4,0,4.82),
              (-24,5,-6,5.1),(-27,6,-12,5.38),(-32,6,-18,6.2)],.7,56,True)
    cutter = eye.link('Hollow')
    modifier(bark,'BOOLEAN',operation='DIFFERENCE',object=cutter,solver='MANIFOLD')
    bpy.data.objects.remove(cutter,do_unlink=True)
    modifier(bark,'SMOOTH',factor=.7,iterations=5)
    modifier(bark,'DECIMATE',ratio=min(1.,132000/len(bark.data.polygons)),use_collapse_triangulate=True)
    mesh = bark.data
    check_surface(mesh)
    finish_forks(mesh,wood,growth)
    round_collar(bark)
    mesh = bark.data
    mesh.polygons.foreach_set('use_smooth',np.ones(len(mesh.polygons),dtype=bool))
    mesh.update()
    unwrap(mesh,(wood,eye))
    return bark


def check_growth(bark,growth,leaves):
    graph = bpy.context.evaluated_depsgraph_get()
    tree = BVHTree.FromObject(bark,graph)
    if tree.overlap(BVHTree.FromObject(leaves,graph)):
        raise RuntimeError('Foliage intersects Heartwood')
    for name,knots,_,_ in growth:
        if name.startswith('Root '):
            continue
        end = blender(knots[-1])
        joint = end-(end-blender(knots[-2])).normalized()*INSET
        point,normal,_,_ = tree.find_nearest(joint)
        if (joint-point).dot(normal)>0:
            raise RuntimeError('Detached shoot on '+name)
    for offset in (-2,0,2):
        a = blender((-29+offset,4,-14))
        b = blender((-15+offset,4,14))
        if tree.ray_cast(a,b-a,(b-a).length)[0] is not None:
            raise RuntimeError('Blocked trunk hollow')


def rough(shoots):
    rng = random.Random(7100)
    bulk = Form('LeafVolume')
    for p,d,stem in shoots.tips:
        if p.y< -28 or (p.y<39 and (p.x+21)**2+p.z**2<40**2):
            continue
        if rng.random()<.62:
            continue
        r = rng.uniform(2.4,5.3)
        if stem is None:
            continue
        bulk.orb(p+d*r*.22,(r,r*.5,r*.91),'909490',steps=10,rings=5)
    return link_form(bulk)


def link_form(form):
    data = bpy.data.meshes.new(form.name)
    data.from_pydata(form.points,[],form.faces)
    data.update()
    data.polygons.foreach_set('use_smooth',np.ones(len(data.polygons),dtype=bool))
    obj = bpy.data.objects.new(form.name,data)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def export(parts,volume,name='sunreach',center=(-20,0,4)):
    bpy.ops.object.select_all(action='DESELECT')
    for part in [*parts,volume]:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    status = bpy.ops.export_scene.gltf(
        filepath=str(MODELS/(name+'.glb')),export_format='GLB',export_yup=True,
        export_materials='NONE',export_vertex_color='ACTIVE',use_selection=True)
    if 'FINISHED' not in status:
        raise RuntimeError('Missing export for '+name)
    bpy.ops.object.select_all(action='DESELECT')
    for invisible in [volume,bpy.data.objects['LeafShadows']]:
        invisible.hide_set(True)
        invisible.hide_render = True
    studio()
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                view = area.spaces.active
                view.shading.type = 'MATERIAL'
                view.overlay.show_overlays = False
                region = view.region_3d
                region.view_location = V(center)
                region.view_distance = 340
                region.view_rotation = V((0,-1,.1)).to_track_quat('-Z','Y')
    save(name)


def build():
    begin()
    growth = list(scaffold())
    bark = core(growth)
    axes(growth)
    shoots = Sprays(sunreach=True)
    for name,knots,_,_ in growth:
        if not name.startswith('Root '):
            shoots.shoot(name,knots)
    arms,twigs,crown = shoots.prune(bark.data)
    crown.shoots(arms,twigs)
    leaves = crown.link()
    check_growth(bark,growth,leaves)
    export([bark,link_form(arms),link_form(twigs),leaves,crown.cover.link()],rough(arms))


if __name__=='__main__':
    sunreach_weather.build()
    sunreach_leaves.build()
    sunreach_horizon.build()
    plates()
    build()
