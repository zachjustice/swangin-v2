from math import tau

import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from explorer_fabric import save, smooth
from sunreach_weather import ROOT, periodic, rgba


def fissures(seed, rows, cols, x, y):
    rng = np.random.default_rng(seed)
    offsets = rng.uniform(.04,.96,(rows,cols,3)).astype(np.float32)
    a,b = np.floor(x*cols).astype(np.int32),np.floor(y*rows).astype(np.int32)
    u,v = x*cols-a.astype(np.float32),y*rows-b.astype(np.float32)
    first = np.full_like(u,10.)
    second = first.copy()
    value = np.zeros_like(first)
    for i in (-1,0,1):
        for j in (-1,0,1):
            center = offsets[(b+j)%rows,(a+i)%cols]
            d = (u-center[:,:,0]-i)**2+(v-center[:,:,1]-j)**2
            value = np.where(d<first,center[:,:,2],value)
            second = np.minimum(second,np.maximum(d,first))
            first = np.minimum(first,d)
    return np.sqrt(second)-np.sqrt(first),value


def plates(path=ROOT/'plates.png', n=1536):
    u = (np.arange(n,dtype=np.float32)+.5)/n
    v = u[:,None]
    coarse = periodic(117,9,5,u,v)
    drift = .065*periodic(31,4,3,u,v)+.025*coarse+.014*periodic(121,11,12,u,v)
    curl = periodic(30,32,19,u,v)
    fibre = periodic(120,91,55,u,v)
    x = u+drift+.0058*curl+.0029*fibre+.0014*periodic(41,203,132,u,v)
    y = v+.067*periodic(16,8,5,u,v)+.025*curl+.015*fibre
    scar = np.zeros_like(x)
    for i,j,r in [(.17,.36,.044),(.74,.65,.067),(.45,.82,.021)]:
        dx,dy = x-i,y-j
        d = np.sqrt(dx*dx+dy*dy*.44)/r
        x += dx*.52*np.exp(-d*d*.48)
        scar += (.17*np.cos(18.*d)-.19)*np.exp(-d*d*3.)
    gap,block = fissures(158,4,17,x,y)
    chip,chip_color = fissures(231,10,51,x,y)
    grain = periodic(131,48,6,x,y)
    strands = periodic(78,124,32,x,y)
    rough = periodic(62,265,64,x,y)
    groove = 1.-smooth(.0,.116,gap+.087*grain+.055*strands)
    blade = 1.-smooth(.0,.061,chip+.127*rough)
    ridge = np.clip(np.roll(gap,-4,axis=1)-gap,-.12,.12)
    deep = (1.-smooth(.0,.28,gap))*(.6+.73*grain+.34*fibre)
    oak = .36+.27*block+.24*coarse+.22*grain+.094*strands+.141*ridge+scar
    oak -= .148*deep+.21*groove+.111*blade
    tip = .42+.145*chip_color+.32*rough+.32*strands+.40*ridge-.28*blade
    edge = .5+ridge*2.12-.34*groove+.25*grain+.108*rough
    lichen = .5+periodic(139,6,13,u,v)*.58+grain*.235+curl*.36+fibre*.21+rough*.11
    save(path,rgba(oak,tip,edge,lichen))


def light(mesh,positions,faces):
    count = len(positions)
    normals = np.empty((count,3),np.float32)
    mesh.vertices.foreach_get('normal',normals.ravel())
    bvh = BVHTree.FromPolygons(positions,faces,all_triangles=True)
    directions = []
    for i in range(24):
        z = (i+.5)/12.-1.
        h = (1.-z*z)**.5
        directions.append(Vector((h*np.cos(i*2.39996),h*np.sin(i*2.39996),z)))
    def ambient(p,n):
        origin = p+n*.046
        blocked = .0
        for d in directions:
            w = n.dot(d)
            if w<.08:
                continue
            distance = bvh.ray_cast(origin,d,10.)[3]
            if distance is not None:
                blocked += w*(1.-distance*.1)**2
        return max(.0,1.-blocked/5.7)
    values = np.array([ambient(Vector(p),Vector(n)) for p,n in zip(positions,normals)],np.float32)
    return smooth_neighbors(values,faces,2)


def smooth_neighbors(values,faces,steps):
    a = faces.ravel()
    b = np.roll(faces,1,axis=1).ravel()
    total = np.maximum(1,np.bincount(a,minlength=len(values)))
    for i in range(steps):
        values = .44*values+.56*np.bincount(a,weights=values[b],minlength=len(values))/total
    return values


def unwrap(mesh,stems):
    positions = np.empty((len(mesh.vertices),3),np.float32)
    mesh.vertices.foreach_get('co',positions.ravel())
    faces = np.empty((len(mesh.polygons),3),np.int32)
    mesh.loops.foreach_get('vertex_index',faces.ravel())
    points,quads,coords = [],[],[]
    for wood in stems:
        for face in wood.faces:
            if len(face)==4:
                quads.append(tuple(k+len(points) for k in face))
        points.extend(wood.points)
        coords.extend(wood.flow)
    raw = BVHTree.FromPolygons(points,quads)
    nearest = np.asarray([raw.find_nearest(p)[2] for p in positions])
    corners = np.asarray(quads)[nearest]
    quad = np.asarray(points,np.float32)[corners]
    axes = np.asarray(coords,np.float32)[corners]
    delta = positions-quad[:,0]
    def dot(a,b):
        return (a*b).sum(axis=1)
    a,b = quad[:,1]-quad[:,0],quad[:,3]-quad[:,0]
    aa,bb,ab = dot(a,a),dot(b,b),dot(a,b)
    inv = 1./np.maximum(1e-8,aa*bb-ab*ab)
    u = (bb*dot(delta,a)-ab*dot(delta,b))*inv
    v = (aa*dot(delta,b)-ab*dot(delta,a))*inv
    arc,along,tiles,stem = axes[:,0].T
    across = axes[:,1,0]-arc
    turn = arc+np.where(across<-.5,across+1.,across)*np.clip(u,-.19,1.19)
    run = along+(axes[:,3,1]-along)*np.clip(v,-.19,1.19)
    joins = np.ptp(stem[faces],axis=1)>.5
    mask = np.ones(len(turn),np.float32)
    mask[faces[joins]] = 0.
    strength = smooth_neighbors(mask,faces,2)*mask
    across = turn[faces]
    across -= np.rint(across-across[:,:1])
    uv = np.stack((across*tiles[faces],1.-run[faces]),axis=2)
    uv[joins] = positions[faces[joins],:2]*.156
    layer = mesh.uv_layers.new(name='Growth')
    layer.data.foreach_set('uv',uv.astype(np.float32).ravel())
    shade = light(mesh,positions,faces)
    colors = np.stack((shade,strength,np.minimum(1.,tiles*.26),np.ones_like(arc)),axis=1)
    color = mesh.color_attributes.new(name='Shelter',type='FLOAT_COLOR',domain='POINT')
    color.data.foreach_set('color',colors.astype(np.float32).ravel())
    print('Bark',len(turn),'vertices',int(joins.sum()),'junction faces',flush=True)
