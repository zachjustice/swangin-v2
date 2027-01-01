from math import cos, sin, tau
from random import Random

import bpy
import numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

from canopy_mesh import X, Y
from sunreach_shoots import across, turn


def radial(bearing):
    return V((sin(bearing),.0,cos(bearing)))


def convert(p):
    return V((p.x,-p.z,p.y))


def engine(p):
    return V((p.x,p.z,-p.y))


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
        for p,d in arms.tips:
            exposure = min(1.,max(.0,(p.y+38.)/67.))
            outer = min(1.,((p.x+21.)**2+p.z**2)**.5/58.)
            if self.rng.random()>.49+.39*exposure+.08*outer:
                continue
            r = u(2.41,5.14)*(.59+.35*exposure+.125*outer)
            self.umbrella(p,d,r)
        for p,d in twigs.tips:
            if self.rng.random()>.84:
                continue
            tint = u(.29,.78)
            if self.rng.random()<.39:
                size = u(.78,1.47)
                x = across(d)
                self.frond(p,x*size,(Y+d*.43)*size*.86,(d+Y).normalized(),
                           self.rng.randrange(4,8),tint,.78)
            self.fan(p,(d+Y*.41).normalized(),u(.67,1.34),tint,.87,self.rng.randint(2,4))

    def fold(self,p,axis,length,tint):
        u = self.rng.uniform
        side = across(axis)
        first = u(.0,tau)
        for i in range(self.rng.randint(6,10)):
            ray = turn(side,axis.cross(side),first+2.39996*i)
            d = turn(axis,ray,u(.21,1.38))
            normal = (axis-d*axis.dot(d)).normalized()
            right = d.cross(normal)
            r = length*u(.27,.62)
            self.frond(p+d*r,right*r*u(.59,.93),d*r,normal,15,tint+u(-.17,.14),.33,r*.175)

    def shoulders(self,bark,growth):
        surface = BVHTree.FromObject(bark,bpy.context.evaluated_depsgraph_get())
        u = self.rng.uniform
        def find(p,vector,r):
            origin = convert(p+vector*(r*1.42+.29))
            hit,n,_,_ = surface.ray_cast(origin,-convert(vector),r*1.21)
            if hit is not None and engine(n).dot(vector)>.6:
                return engine(hit),engine(n)
            return None
        for name,knots,_,_ in growth:
            if name.startswith('Root '):
                continue
            for start,end in zip(knots,knots[1:]):
                if start[1]<-36. or start[3]<.81:
                    continue
                p,q = V(start),V(end)
                tangent = (q.xyz-p.xyz).normalized()
                side = across(tangent)
                top = (Y-tangent*tangent.y).normalized()
                if abs(tangent.y)>.94:
                    continue
                side = tangent.cross(top)
                loops = 2 if name in ('Launch','Sound','Arch','Window','Lantern','Kite') else 1
                for j in range(loops):
                    if self.rng.random()>.71:
                        continue
                    tilt = u(.73,1.29)*(-1 if self.rng.random()<.5 else 1)
                    mid = u(.16,.85)
                    tint = u(.28,.67)
                    size = u(.34,.74)
                    for i in range(self.rng.randint(5,9)):
                        f = min(.99,max(.01,mid+u(-.19,.19)))
                        pole = p.lerp(q,f)
                        direction = turn(top,side,tilt+u(-.13,.13))
                        mount = find(pole.xyz,direction,pole.w)
                        if not mount:
                            continue
                        origin,n = mount
                        axis = (n+Y*u(.47,1.26)).normalized()
                        if i<2:
                            self.fold(origin-n*.017,axis,size*.64,tint)
                        self.fan(origin-n*.032,axis,size*u(.71,1.32),tint,.54,4)
                        if i%2==0:
                            strip = tangent.cross(axis).normalized()
                            width = u(.56,1.12)*size
                            self.frond(origin+axis*(width*.23),tangent*width,(axis+strip*.5)*width*.75,
                                       axis,self.rng.randrange(4,8),tint,.36)

    def gardens(self,bark,twigs):
        self.rng = Random(34071)
        u = self.rng.uniform
        surface = BVHTree.FromObject(bark,bpy.context.evaluated_depsgraph_get())
        patches = [
            ((-16,16.7,8.2),(-14,22.8,8.1),1.84),
            ((-18,16.7,8.5),(-27,18.9,6.6),1.55),
            ((-20,-1.2,4.4),(-24,-1.7,7.8),.79),
            ((-19,-.18,-7.9),(-24,.21,-6.2),.82),
            ((-11,1.5,26.5),(-7.2,1.6,26.7),.62),
            ((-2.8,3.5,30.9),(-2.41,3.4,35.8),.65),
            ((2.8,3.85,30.9),(3.51,2.7,33.),.52),
            ((-4.1,18.,15.),(-8.61,22.9,13.6),1.46),
            ((4.91,22.24,14.),(10.75,23.,16.5),1.26),
            ((-3.4,20.95,-11.),(-7.81,22.32,-9.5),1.19),
            ((11.8,21.,-20.),(17.2,26.,-26.1),1.27),
            ((-6.73,22.79,-37.),(-1.7,19.87,-36.),1.76),
            ((-7.9,2.9,-19.1),(-11.4,1.4,-16.3),.92),
            ((3.1,1.28,-30.),(2.81,1.56,-36.),.63),
            ((-2.2,2.14,-33.6),(-3.85,1.63,-39.),.53),
            ((-10.9,-8.5,-1.4),(-5.4,-9.5,-1.15),1.02),
            ((-31.1,-5.2,7.9),(-37.6,-6.,9.),1.33),
            ((-32.,35.,-5.1),(-41.,33.6,-4.1),1.43),
            ((-35.1,21.7,26.),(-43.,24.8,27.4),2.18),
            ((-17.,38.,-1.31),(-14.,43.,1.71),1.35)
        ]
        for start,end,size in patches:
            a,b = V(start),V(end)
            for i in range(11):
                p = a.lerp(b,(i+u(.0,.99))/11.)+V(tuple(u(-.59,.59) for j in range(3)))*size
                m,n,_,_ = surface.find_nearest(convert(p))
                axis = (engine(n)+Y*.63).normalized()
                point = engine(m)
                strength = size*u(.58,1.02)
                if i%3==1:
                    self.umbrella(point,axis,strength*1.14)
                else:
                    self.fan(point-axis*.027,axis,strength,u(.27,.71),.57,7)
                    self.fold(point-axis*.021,axis,strength*.59,.57)
        for p,d in twigs.tips:
            if (p-V((9.5,12.,22.9))).length<4.8:
                self.umbrella(p,d,u(1.67,3.42))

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


def foliage(bark,growth,arms,twigs):
    leaves = Canopy()
    leaves.shoots(arms,twigs)
    leaves.shoulders(bark,growth)
    leaves.gardens(bark,twigs)
    return leaves.link(),leaves.cover.link()
