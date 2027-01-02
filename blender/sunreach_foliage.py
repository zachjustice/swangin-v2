from math import cos, sin, tau
from random import Random

import bpy
import numpy as np
from mathutils import Vector as V

from canopy_mesh import Y
from sunreach_shoots import across, turn


def radial(bearing):
    return V((sin(bearing),.0,cos(bearing)))


def convert(p):
    return V((p.x,-p.z,p.y))


class Canopy:
    def __init__(self,shadow=False,clear_fork=True):
        self.clear_fork = clear_fork
        self.points = []
        self.faces = []
        self.uv = []
        self.color = []
        self.rng = Random(19382)
        self.cover = None if shadow else Canopy(True)
        self.cloud = Random(353)

    def frond(self,center,right,up,normal,cell,warmth,wind,bend=.0):
        if self.cover:
            c = center
            chance = .56 if cell<8 else .081
            if self.clear_fork and abs(c.x-22.)<24. and abs(c.z+49.)<17.:
                slot = ((c.x-17.)/9.9)**2+((c.y-7.1)/3.72)**2+((c.z+46.)/4.35)**2
                gap = ((c.x-29.)/14.)**2+((c.y-9.2)/4.12)**2+((c.z+54.)/6.56)**2
                slot = min(slot,gap)
                if slot<1.:
                    return
                size = min(1.,.42+.58*(slot-1.))
                right *= size
                up *= size
            if self.cloud.random()<chance:
                self.cover.frond(center,right,up,normal,cell,warmth,wind)
        axis = (normal*.5)+V((.5,.5,.5))
        columns = (-1.,.0,1.) if bend else (-1.,1.)
        index = len(self.points)
        for i,x in enumerate(columns):
            for j in range(2):
                y = j*2-1
                p = center+right*x+up*y
                if bend and i==1:
                    p += normal*(bend*(1.+.45*y))
                self.points.append((p.x,-p.z,p.y))
                self.uv.append(((cell%4+.5+.499*x)*.25,1.-(cell//4+.5-.499*y)*.25))
                gradient = min(1.,max(.0,warmth+.094*y))
                weight = wind*(1. if j else (.0 if cell>=8 else .76))
                self.color.append((axis.x,axis.y,axis.z,gradient))
                self.uv[-1] += (weight,1.-wind)
            if i:
                k = index+i*2
                self.faces.append((k-2,k,k+1,k-1))

    def umbrella(self,p,d,r):
        u = self.rng.uniform
        angle = u(0.,tau)
        center = p+d*r*.09+Y*r*.09
        tint = u(.25,.74)
        count = self.rng.randint(11,18)
        for i in range(count):
            bearing = angle+i*2.39996
            away = radial(bearing)
            f = (i/count)**.71
            depth = .34-.41*f*f+u(-.17,.16)
            spot = center+r*(away*(f*.65)+Y*depth)
            x = Y.cross(away)
            tilt = u(-.13,.93) if i%3 else u(.97,1.69)
            deck = turn(Y,away,tilt)
            size = r*u(.52,.81)*(1.-.39*f)
            n = (away*(f+.19)+Y*(.95-.91*f+u(-.23,.29))).normalized()
            cell = self.rng.randrange(4) if size>1.31 else self.rng.randrange(4,8)
            right = (x+Y*u(-.32,.32))*size
            self.frond(spot,right,deck*size*u(.82,1.14),n,cell,tint+depth*.46,u(.62,1.))
        self.fan(p,(d+Y*.81).normalized(),r*.48,tint,.92,6)

    def fan(self,p,axis,length,tint,wind,count):
        u = self.rng.uniform
        side = across(axis)
        start = u(.0,tau)
        for i in range(count):
            around = turn(side,axis.cross(side),start+i*2.39996)
            d = turn(axis,around,u(.25,1.26))
            width = across(d)
            n = width.cross(d)
            if n.y<.0:
                n = -n
                width = -width
            angle = u(-.87,.87)
            normal = turn(n,width,angle)
            right = d.cross(normal)
            r = length*u(.39,.61)
            cell = self.rng.randrange(8,15)
            self.frond(p+d*(.83*r),right*r*u(.75,1.08),d*r,
                       normal,cell,tint+u(-.11,.11),wind,r*.176 if count>3 else .0)

    def shoots(self,arms,twigs):
        u = self.rng.uniform
        for p,d in self.tips(arms):
            exposure = min(1.,max(.0,(p.y+38.)/67.))
            outer = min(1.,((p.x+21.)**2+p.z**2)**.5/58.)
            if self.rng.random()>.49+.39*exposure+.08*outer:
                continue
            r = u(2.41,5.14)*(.59+.35*exposure+.125*outer)
            self.umbrella(p,d,r)
        for p,d in self.tips(twigs):
            if self.rng.random()>.84:
                continue
            tint = u(.29,.78)
            if self.rng.random()<.39:
                size = u(.78,1.47)
                x = across(d)
                self.frond(p,x*size,(Y+d*.43)*size*.86,(d+Y).normalized(),
                           self.rng.randrange(4,8),tint,.78)
            self.fan(p,(d+Y*.41).normalized(),u(.67,1.34),tint,.87,self.rng.randint(2,4))

        self.rng = Random(34071)
        for p,d in self.tips(twigs):
            if (p-V((9.5,12.,22.9))).length<4.8:
                self.umbrella(p,d,self.rng.uniform(1.67,3.42))

    def link(self):
        name = 'Foliage' if self.cover else 'LeafShadows'
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(self.points,[],self.faces)
        mesh.update()
        data = np.asarray(self.uv,np.float32)
        loops = np.empty(len(mesh.loops),np.int32)
        mesh.loops.foreach_get('vertex_index',loops)
        for i,label in enumerate(('Sprays','Wind')):
            layer = mesh.uv_layers.new(name=label)
            layer.data.foreach_set('uv',data[loops,i*2:i*2+2].ravel())
        color = mesh.color_attributes.new(name='Crown',type='FLOAT_COLOR',domain='POINT')
        color.data.foreach_set('color',np.asarray(self.color,np.float32).ravel())
        obj = bpy.data.objects.new(mesh.name,mesh)
        bpy.context.scene.collection.objects.link(obj)
        print(name,len(mesh.vertices),'vertices',len(mesh.polygons),'quads',flush=True)
        return obj
