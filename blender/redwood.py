from math import pi, radians, sin, tau
from pathlib import Path
from random import Random
import sys

import numpy as np
from mathutils import Vector as V

sys.path.insert(0,str(Path(__file__).resolve().parent))
from canopy_mesh import Form, Y, begin
from sunreach import Wood, axes, check_surface, export, kinks, link_form, modifier
from sunreach_bark import unwrap
from redwood_clearance import Sprays, grow_frame
from sunreach_foliage import radial
from sunreach_shoots import turn

LEADER = [
    (.3,-88,0,16),(.1,-83,-.1,13.6),(-.3,-74,.2,11.5),(-.7,-61,.4,10),
    (-.8,-38,.7,8.9),(-.5,-12,.3,7.9),(-.85,6,.5,7.2),(-1,24,.4,6.1),
    (-1.3,40,-.1,5),(-1.1,56,-.8,4),(-.3,69,-1.2,2.96),(1.5,78,-1.6,2.15),
    (1,84,-.6,1.5),(2.6,90,.6,.65)
]
CROSSING = (7,310,35,-5)
BOUGHS = [
    (-22,72,20,-8),(-12,234,28,-13),(-4,173,14,-3),
    (2,51,45,-6),CROSSING,(10,147,40,-8),(14,235,43,-3),
    (20,100,19,0),(24,343,36,-3),(27,188,38,-4),(31,252,34,-4),
    (35,135,23,1),(40,27,34,1),(44,287,30,0),(50,151,24,2),
    (54,230,23,1),(58,62,22,1),(62,345,16,6),(65,178,14,3),
    (69,275,12,4),(72,94,9,4),(76,222,8,4),(80,12,6,4),(84,148,4,4)
]


def roots():
    u = Random(475).uniform
    for i in range(11):
        d = radial((i+u(-.32,.32))*tau/11)
        side = Y.cross(d)
        size = u(.76,1.14)
        sweep = u(-5,5)
        yield [(*(d*(dist*size)+side*sweep*t+Y*h),r*size) for dist,h,t,r in [
            (5,u(-69,-52),0,3.7),(9,-73,.1,4),(13,-81,.32,3.6),(18,-85,.56,2.7),
            (24,-87,.91,1.45),(u(26,31),-87.8,1,.48)]]


def collar(h):
    for p,q in zip(LEADER,LEADER[1:]):
        if p[1]<=h<q[1]:
            return V(p).lerp(V(q),(h-p[1])/(q[1]-p[1]))


def branches():
    for i,(h,a,length,drop) in enumerate(BOUGHS):
        u = Random(831+i).uniform
        d = radial(radians(a))
        side = Y.cross(d)
        start = collar(h)
        radius = min(start.w*.45,.47+length*.051)
        bend = length*u(.07,.2)*(-1 if i%2 else 1)
        lift = u(.078,.21)*length
        path = []
        for t in (0,.15,.26,.39,.53,.66,.79,.91,1):
            high = lift*sin(t*pi)+drop*t
            if 0<t<1:
                high += u(-.05,.05)*length
            shift = bend*sin(4.2*t)+u(-.039,.039)*length
            point = start.xyz+d*(start.w*.63+t*length)+side*shift+Y*high
            path.append((*point,.46+(radius-.46)*(1-t)**.77))
        name = 'Crossing' if BOUGHS[i]==CROSSING else f'Arm {i}'
        yield name,kinks(path,i+10)
        if i in (3,4,6,9,10,12,14,16):
            joint = V(path[3])
            outward = (d+side*u(.47,1.32)*(-1 if i%2 else 1)).normalized()
            arch = u(.12,.27)
            fork = []
            for t in (0,.19,.37,.55,.73,1):
                height = arch*sin(t*2.21)+u(-.032,.032) if t else 0
                point = joint.xyz+length*(outward*(t*.48)+Y*height+d*.062*sin(t*5))
                fork.append((*point,.42+(1-t)*joint.w*.53))
            yield name+' fork',kinks(fork,i+79)


def scaffold():
    yield 'Leader',LEADER,0,84
    for i,path in enumerate(roots()):
        yield f'Root {i}',path,i+1,24
    for i,(name,path) in enumerate(branches()):
        yield name,path,i+21,18
    for i,(h,a,length) in enumerate([(-37,241,4),(-27,158,2.4),(-17,51,6),(-5,320,3),(19,209,5),(49,9,3.6)]):
        p = collar(h)
        d = radial(radians(a))
        path = [(*(p.xyz+d*(p.w+t*length)+Y*rise),size) for t,rise,size in [
            (-.6,-1,1.73),(.33,.57,1.31),(.8,1.3,.91),(1,.98,.61)]]
        yield f'Snag {i}',path,90+i,16


def timber(growth,blend=None):
    wood = Wood()
    grow_frame(wood,growth)
    bark = wood.link('Heartwood')
    modifier(bark,'REMESH',mode='VOXEL',voxel_size=.27)
    modifier(bark,'SMOOTH',factor=.68,iterations=5)
    modifier(bark,'DECIMATE',ratio=60000/len(bark.data.polygons),use_collapse_triangulate=True)
    if blend:
        blend(bark,growth)
    mesh = bark.data
    check_surface(mesh)
    mesh.polygons.foreach_set('use_smooth',np.ones(len(mesh.polygons),dtype=bool))
    mesh.update()
    unwrap(mesh,(wood,))
    return bark


def sprays(growth,bark):
    shoots = Sprays()
    trails = []
    for name,path,seed,_ in growth:
        if not name.startswith(('Arm','Crossing')):
            continue
        tip = V(path[-1][:3])
        rng = Random(957+seed)
        u = rng.uniform
        for j in range(3,len(path)):
            p = V(path[j][:3])
            if name=='Crossing' and (tip-p).length<13.:
                break
            d = (p-V(path[j-1][:3])).normalized()
            side = Y.cross(d).normalized()*(-1 if j%2 else 1)
            away = (d*.64+side*u(.44,1.26)+Y*u(-.21,.38)).normalized()
            size = min(1,(p.y+58)/50,(99-p.y)/36)
            length = u(5,10.8)*size
            origin = p-d*.52 if j==len(path)-1 else p
            shoots.grow(rng,origin,away,length,.039*length,.09)
            if j==len(path)-1:
                shoots.grow(rng,p-d*.65,d,length,.047*length,.17)
        if name!='Crossing' and tip.x**2+tip.z**2>37**2:
            trails.append((tip-d*.78,seed))
        if name!='Crossing':
            for j in range(3,len(path),2):
                p,q = V(path[j-1][:3]),V(path[j][:3])
                d = (q-p).normalized()
                side = Y.cross(d).normalized()*(-1 if j%4==1 else 1)
                length = u(4.8,9.6)*min(1.,(97-p.y)/26)
                shoots.grow(rng,p.lerp(q,.53),d*.72+side+Y*u(-.42,.54),length,length*.035,.1)
    rng = Random(827)
    for i in range(21):
        y = 68+i
        d = (radial(i*2.4)+Y*(.21+.044*i)).normalized()
        shoots.grow(rng,collar(y).xyz,d,(95-y)*.37,.32,.27)
    shoots.grow(rng,V(LEADER[-1][:3])-Y,Y,5,.36,.18)
    for tip,seed in trails:
        outward = V((tip.x,0,tip.z)).normalized()
        side = Y.cross(outward).normalized()
        rng = Random(719+seed)
        for sign in (-1,1):
            sweep = outward+side*sign*.62-Y*rng.uniform(.38,.94)
            shoots.grow(rng,tip,sweep,rng.uniform(5.,8.),.24,-.16)
    return shoots.prune(bark.data)


def foliage(arms,twigs,leaves):
    bulk = Form('LeafVolume')
    u = leaves.rng.uniform
    for shoots in (arms,twigs):
        for p,d in leaves.tips(shoots):
            reach = (p.x*p.x+p.z*p.z)**.5
            inner = min(1.,(reach+.28*max(0,p.y-32))/24)
            size = inner*min(1.,(100-p.y)*.062,(p.y+58)*.029)
            if shoots==arms:
                spread = u(3.6,5.9)*size
                radius = leaves.volume_radius(spread)
                bulk.orb(p,(radius,radius*.41,radius*.87),'909490',steps=7,rings=3)
                count = 13
            else:
                spread = u(1.52,2.81)*size
                count = 4
            side = Y.cross(d).normalized()
            axis = side.cross(Y)
            tint = u(.19,.63)
            for i in range(count):
                ray = turn(axis,side,i*2.39996)
                lift = u(-.57,.51) if i%3 else u(.62,1.17)
                sweep = turn(ray,Y,lift)
                face = (ray+Y*(.74+lift)).normalized()
                width = Y.cross(ray)+Y*u(-.29,.29)
                span = spread*u(.52,.89)
                up = sweep*span*1.32
                leaves.frond(p+up*.53,width*span*.83,up,face,i%4,tint+lift*.21,u(.56,1.))
            leaves.fan(p,(d+Y*.22).normalized(),u(.84,1.57),tint,.87,3)
    return leaves.link(),leaves.cover.link(),link_form(bulk)


def build():
    begin()
    growth = list(scaffold())
    bark = timber(growth)
    axes(growth)
    arms,twigs,crown = sprays(growth,bark)
    leaves,shade,volume = foliage(arms,twigs,crown)
    export([bark,link_form(arms),link_form(twigs),leaves,shade],volume,'redwood',(0,0,4))


if __name__=='__main__':
    build()
