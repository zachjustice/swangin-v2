from math import cos, sin, tau
from random import Random

from mathutils import Vector as V

from canopy_mesh import X, Y

INSET = .85


def across(d):
    return d.cross(X if abs(d.y)>.83 else Y).normalized()


def turn(d,axis,angle):
    return d*cos(angle)+axis*sin(angle)


class ShootMesh:
    def __init__(self,name):
        self.name = name
        self.points = []
        self.faces = []
        self.tips = []

    def extend(self,path,widths,sides):
        ring = [(cos(i*tau/sides),sin(i*tau/sides)) for i in range(sides)]
        d = (path[1]-path[0]).normalized()
        u = across(d)
        a = len(self.points)
        self.faces.append(tuple(reversed(range(a,a+sides))))
        for i,(p,r) in enumerate(zip(path,widths)):
            d = (path[min(i+1,len(path)-1)]-path[max(i-1,0)]).normalized()
            u = (u-d*d.dot(u)).normalized()
            v = d.cross(u)
            row = len(self.points)
            for x,y in ring:
                q = p+u*(r*x)+v*(r*y)
                self.points.append((q.x,-q.z,q.y))
            if i:
                for j in range(sides):
                    k = (j+1)%sides
                    self.faces.append((row+j-sides,row+k-sides,row+k,row+j))
        self.faces.append(tuple(range(row,row+sides)))
        self.tips.append((path[-1],d))


class Ramification:
    def __init__(self):
        self.arms = ShootMesh("Branchlets")
        self.twigs = ShootMesh("Twigs")

    def grow(self,rng,p,direction,length,base,lift,depth=0):
        u = rng.uniform
        d = direction.normalized()
        count = max(3,min(9,int(length**.66*1.3+u(.8,2.6))))
        raw = [u(.49,1.52) for _ in range(count)]
        step = length/sum(raw)
        end = min(base*.27,u(.008,.015))
        rough = u(.81,1.24)
        path = [p]
        widths = [base*1.06]
        young = length<1.32 or depth>=4
        forks = []
        angle = u(.0,tau)
        for i,w in enumerate(raw):
            t = (i+1)/count
            side = across(d)
            plane = turn(side,d.cross(side),angle)
            angle += u(1.73,3.69)
            split = not young and i<count-1 and (rng.random()<.51 or (i==count-2 and not forks))
            change = u(.23,.61) if split else u(-.44,.45)
            bearing = turn(d,plane,-change*rough)
            d = (bearing+Y*(lift/count)*.86).normalized()
            p = p+d*(w*step)
            r = end+(base-end)*(1.-t)**.67
            path.append(p)
            widths.append(r*(u(1.03,1.19) if split else u(.94,1.05)))
            if split:
                tilt = u(.83,1.42)-.15*t
                axis = (plane-d*d.dot(plane)).normalized()
                new = (turn(d,axis,tilt)+Y*u(-.09,.21)).normalized()
                span = min(length*u(.39,.73),length*(1.36-t))
                size = min(r*u(.57,.88),span*u(.037,.068))
                if size>.014:
                    forks.append((p,new,span,size,.38*lift+u(-.16,.36)))
        mesh = self.arms if base>.12 else self.twigs
        self.attach(mesh,path,widths,6 if base>.18 else 4 if base>.061 else 3,depth)
        for shoot in forks:
            self.grow(rng,*shoot,depth+1)

    def attach(self,mesh,path,widths,sides,depth):
        mesh.extend(path,widths,sides)

    def shoot(self,name,knots):
        rng = Random(name)
        u = rng.uniform
        end = V(knots[-1][:3])
        d = (end-V(knots[-2][:3])).normalized()
        lift = u(-.12,.84)
        exposure = min(1.,(end.y+50.)/62.)
        if rng.random()<.07:
            length = u(3.,5.)
        else:
            length = u(11.,17.5)*(.73+exposure*.27)
        self.grow(rng,end-d*INSET,d,length,knots[-1][3]*.92,lift)
        spacing = 0.
        for i in range(len(knots)-2,0,-1):
            p = V(knots[i][:3])
            r = knots[i][3]
            if r>2.05:
                break
            q = V(knots[i+1][:3])
            spacing += (q-p).length
            if spacing<u(3.1,6.9) or (abs(p.x)<13. and abs(p.z)<43. and p.y<31.):
                continue
            spacing = .0
            d = (q-V(knots[i-1][:3])).normalized()
            away = V((p.x+21.,8.,p.z)).normalized()
            axis = across(d)
            side = turn(axis,d.cross(axis),u(.0,tau))
            bearing = turn(d,side,u(.65,1.37))
            bearing = (bearing+away*.33+Y*u(-.14,.46)).normalized()
            radius = min(r*u(.31,.59),u(.245,.36))
            length = u(22.,42.)*radius
            self.grow(rng,p,bearing,length,radius,u(-.15,.73))


def brushwood(scaffold):
    tree = Ramification()
    for name,knots,_,_ in scaffold:
        if not name.startswith('Root '):
            tree.shoot(name,knots)
    for mesh in (tree.arms,tree.twigs):
        print(mesh.name,len(mesh.tips),len(mesh.points),len(mesh.faces),flush=True)
    return tree.arms,tree.twigs
