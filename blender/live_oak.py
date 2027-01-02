from math import radians, sin
from pathlib import Path
from random import Random
import sys

import numpy as np
from mathutils import Vector as V

sys.path.insert(0,str(Path(__file__).resolve().parent))
from canopy_mesh import Y, begin
from redwood import foliage, roots, timber
from redwood_clearance import Sprays
from sunreach import axes, blender, export, kinks, link_form, modifier
from sunreach_foliage import radial

LEADER = [
    (0,-88,0,19),(0,-83,0,15),(-2,-76,1,12),(-3,-62,1,10),
    (-1,-46,-1,9),(0,-31,0,9.5),(-2,-19,1,10),(-4,-9,0,8),
    (-3,2,-1,7),(2,10,-2,6),(3,19,-3,4.7),(1,26,-2,4),
    (9,36,0,3.5),(11,44,2,3),(10,50,1,2.6),(16,56,2,2.2),
    (24,58,4,1.8),(29,64,4,1.4),(36,65,3,1),(41,70,1,.72),(50,72,2,.42)
]
ARMS = [
    ('Landing',90,0,[(6,-21,5.1),(14,-15,5),(23,-12,4.4),(33,-13,3.9),(41,-11,3.3),
                     (50,-14,3.6),(58,-15,3.4),(67,-16,3.1),(74,-17,2.6),(81,-15,1.5),(86,-14,.48)]),
    ('Gate',90,0,[(3,6,4.8),(11,12,4.3),(17,18,3.8),(26,21,3.4),(35,21,3),
                   (43,17,2.7),(50,16,2.4),(58,19,2.1),(68,18,1.8),(76,16,1.5),(84,17,1),(89,19,.5)]),
    ('Low',270,0,[(6,-16,6),(16,-11,5),(24,-10,4.6),(33,-14,4),(42,-13,3.6),
                  (49,-18,3),(56,-17,2.5),(63,-14,2),(72,-15,1.6),(79,-12,1),(88,-13,.46)]),
    ('Crook',270,2,[(5,0,5.4),(13,5,4.8),(21,10,4.2),(29,11,3.8),(36,9,3.4),
                    (45,12,3),(51,11,2.6),(59,14,2.2),(68,14,1.6),(73,18,1),(81,17,.48)]),
    ('Spire',270,-3,[(0,22,3.8),(7,28,3.4),(14,34,3),(21,35,2.6),(27,40,2.2),
                      (30,47,2),(38,49,1.6),(43,55,1.3),(51,56,.9),(57,60,.43)])
]
TIERS = [
    (23,-15,78,8),(151,-18,82,-6),(193,-8,77,1),(323,-23,86,-5),
    (357,-7,71,30),(132,18,72,15),(193,5,69,24),(305,10,71,17),
    (45,23,61,31),(167,28,58,30),(232,33,61,23),(333,34,53,27),
    (72,43,49,13),(202,44,46,22),(300,49,35,27),(26,52,28,26)
]


def limbs():
    for i,(name,bearing,offset,knots) in enumerate(ARMS):
        d = radial(radians(bearing))
        path = [(*(d*x+Y*y+V((0,0,offset+2.4*sin(.19*x+i)))),r) for x,y,r in knots]
        if name=='Gate':
            path = [(x,y,z-4*max(0,1-x/40),r) for x,y,z,r in path]
        if name=='Landing':
            path = [(x,y,z if x<45 else -2+.85*sin(.19*x),r) for x,y,z,r in path]
        yield name,path
    for i,(angle,h,length,rise) in enumerate(TIERS):
        a,b = next((a,b) for a,b in zip(LEADER,LEADER[1:]) if a[1]<=h<b[1])
        start = V(a).lerp(V(b),(h-a[1])/(b[1]-a[1]))
        d = radial(radians(angle))
        u = Random(95+i).uniform
        path = []
        for j in range(12):
            t = j/11
            lift = rise*t+length*(.074*sin(5*t)+.034*sin(15*t+i)*t)
            sweep = length*t*(.083*sin(9*t+i)+u(-.048,.048))
            p = start.xyz+d*(length*t+start.w*.65)+Y*lift+Y.cross(d)*sweep
            path.append((*p,.45+min(3.45,start.w*.46)*(1-t)**.83))
        yield f'Limb {i}',path


def collar(path):
    base = V(path[0])
    a,b = next((a,b) for a,b in zip(LEADER,LEADER[1:]) if a[1]<=base.y<b[1])
    center = V(a).lerp(V(b),(base.y-a[1])/(b[1]-a[1]))
    root = center.xyz.lerp(base.xyz,.86)-Y*base.w*.21
    shoulder = base.xyz.lerp(V(path[1][:3]),.28)-Y*base.w*.18
    return [(*root,base.w*.28),(*shoulder,base.w*1.09),*path[1:]]


def scaffold():
    yield 'Leader',LEADER,0,84
    for i,path in enumerate(roots()):
        yield f'Root {i}',path,i+1,24
    for i,(name,path) in enumerate(limbs()):
        yield name,collar(kinks(path,31+i)),31+i,24
        joint = V(path[5])
        d = (V(path[6][:3])-V(path[4][:3])).normalized()
        side = Y.cross(d).normalized()*(1 if i%2 else -1)
        u = Random(326+i).uniform
        length = min(39,joint.w*14)
        slope = u(.28,.72)
        if name in ('Landing','Low'):
            slope = -.31-d.y*.74
        fork = []
        for j in range(8):
            t = j/7
            p = joint.xyz+length*(d*t*.74+side*(t*.47+.056*sin(9*t))+Y*(slope*t+.07*sin(11*t)))
            if name in ('Limb 1','Limb 2') and j in (1,2):
                p.y -= 6-2*j
            fork.append((*p,.41+joint.w*.46*(1-t)))
        fork[0] = (*joint.xyz,joint.w*.20)
        yield name+' fork',kinks(fork,67+i),67+i,16


def blend_collars(bark,growth):
    points = np.empty((len(bark.data.vertices),3),np.float32)
    bark.data.vertices.foreach_get('co',points.ravel())
    weights = np.zeros(len(points),np.float32)
    for name,path,_,_ in growth:
        if name=='Leader':
            continue
        p = V(path[1])
        delta = points-np.array(blender(p),np.float32)
        distance = np.sqrt(np.einsum('ij,ij->i',delta,delta))
        weights = np.maximum(weights,2.5-distance/p.w)
    group = bark.vertex_groups.new(name='Collars')
    levels = np.rint(np.clip(weights,0,1)*16)
    for i in range(1,17):
        group.add(np.flatnonzero(levels==i).tolist(),i/16,'REPLACE')
    modifier(bark,'SMOOTH',factor=.85,iterations=6,vertex_group=group.name)
    bark.vertex_groups.remove(bark.vertex_groups["Collars"])


def sprays(growth,bark):
    shoots = Sprays()
    for name,path,seed,_ in growth:
        if name.startswith('Root'):
            continue
        rng = Random(420+seed)
        u = rng.uniform
        if not name.endswith(' fork') and name!='Leader':
            path = path[1:]
        for j in range(1,len(path)):
            p = V(path[j][:3])
            if name=='Gate' and 55<p.x<82:
                shoots.grow(rng,p,Y+V((0,0,-.55)),11,.35,.3)
            if path[j][3]>2.7 or (name in ('Gate','Landing') and p.x>49):
                continue
            d = (p-V(path[j-1][:3])).normalized()
            side = Y.cross(d).normalized()*(1 if j%2 else -1)
            tip = j==len(path)-1
            if tip:
                shoots.grow(rng,p-d*.8,d,u(10,15),.37,.26)
            away = d*.58+side*u(.64,1.1)+Y*u(-.22,.95)
            length = u(7,13)
            shoots.grow(rng,p-d*.55,away,length,min(.41,path[j][3]*.48),.26)
    for name,path,seed,_ in growth:
        if name.startswith('Root'):
            continue
        p = V(path[-1][:3])
        d = (p-V(path[-2][:3])).normalized()
        rng = Random(seed+1170)
        side = Y.cross(d).normalized()
        lift = -.56 if name=='Landing' else .52
        approach = name in ('Landing','Gate')
        forward = {'Gate':-.38,'Landing':.24}.get(name,.78)
        for sign in (1,-1):
            axis = d*forward+side*sign*.65+Y*lift
            shoots.grow(rng,p-d*(1.8 if name=='Landing' else .72),axis,5 if approach else 7,.26,.22)
        if approach:
            for j,knot in enumerate(path[:-1]):
                if 72<knot[0]<85:
                    axis = side*(-1 if j%2 else 1)+Y*lift-d*.24
                    shoots.grow(rng,V(knot[:3]),axis,8,.38,.21)
    landing = next(path for name,path,_,_ in growth if name=='Landing')
    p = V(landing[-1][:3])
    axis = [p+V(offset) for offset in [
        (-.52,-.1,.05),(.58,.08,-.08),(1.41,-.38,-.26),(2.3,-.57,-.32),
        (2.85,-1.52,-.71),(3.52,-1.94,-1.02),(3.72,-2.63,-1.05)]]
    leader = len(shoots.paths)
    shoots.attach(shoots.arms,axis,[.29,.26,.23,.18,.14,.08,.012],7,0)
    shoots.grow(Random(470),axis[2],V((.52,.52,-.84)),3,.14,.14,1)
    shoots.grow(Random(475),axis[4],V((-.21,-.83,.48)),2.8,.1,.13,1)
    arms,twigs,crown = shoots.prune(bark.data)
    if not any(i==leader for _,_,i in arms.tips):
        raise RuntimeError('Landing lost its terminal fork')
    for name,path,_,_ in growth:
        if name.startswith('Root'):
            continue
        end = V(path[-1][:3])
        dist = min((shoots.paths[i][1][0]-end).length for _,_,i in arms.tips if shoots.paths[i][4]==-1)
        if dist>1:
            raise RuntimeError(f'{name} needs a terminal shoot')
    return arms,twigs,crown


def build():
    begin()
    growth = list(scaffold())
    bark = timber(growth,blend_collars)
    axes(growth)
    arms,twigs,crown = sprays(growth,bark)
    leaves,shade,volume = foliage(arms,twigs,crown)
    export([bark,link_form(arms),link_form(twigs),leaves,shade],volume,'live_oak',(0,0,4))


if __name__=='__main__':
    build()
