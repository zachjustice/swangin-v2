from math import sin, cos, radians, tau
from pathlib import Path
from random import Random
import sys

sys.path.insert(0,str(Path(__file__).resolve().parent))
from canopy_mesh import Form, V, X, Y, begin, save

DISTANT = [
    (-22,406,90,1.19),(9,617,137,1.12),(33,442,22,1.24),(65,738,202,1.19),
    (78,372,72,1.16),(102,571,37,1.5),(135,436,112,1.14),(159,718,79,1.31),
    (179,478,39,1.09),(201,629,108,1.14),(224,381,80,1.2),(248,651,132,1.08),
    (271,404,95,1.28),(296,790,146,1.17),(315,585,58,1.21)
]


def radial(bearing):
    return V((sin(bearing),.0,-cos(bearing)))


def spline(a,b,c,d,steps):
    def at(t):
        return a*(1.-t)**3+b*(3.*t*(1.-t)**2)+c*(3.*t*t*(1.-t))+d*t**3
    return [at(i/steps) for i in range(steps+1)]


class Stand:
    def __init__(self):
        self.mesh = Form("sunreach_horizon")
        self.rng = Random(1387)

    def wood(self,path,start,end,n):
        self.mesh.vein(path,lambda t:end+(start-end)*(1.-t)**1.08,(.0,.0,.0),sides=n)

    def lobe(self,at,size,depth):
        u = self.rng.uniform
        angle = u(-.19,.19)
        size = min(size*1.36,87.)
        depth = min(depth*1.92,44.)
        tone = u(.25,.87)
        def point(x,t):
            return at+X*((x-.5)*size*2.)+Y*((.5-t)*depth*2.+(x-.5)*angle*depth)
        self.mesh.grid(1,1,point,(tone,size/90.,depth/45.),lambda x,t:x,lambda x,t:t)

    def crown(self,p,size,high):
        u = self.rng.uniform
        self.lobe(p+Y*.145*size,size*.79,size*.34)
        for j in range(14 if high else 7):
            extent = u(.44,.96)
            bearing = 2.4*j+u(.0,.51)
            spot = p+radial(bearing)*(size*extent)
            width = size*u(.23,.54)
            spot.y += (.24-.28*extent+u(-.09,.078))*size
            self.lobe(spot,width,width*u(.46,.79))
            if high:
                side = radial(bearing+u(-.56,.56))
                self.lobe(spot+side*(width*.78)+Y*.39*width,width*.50,width*.34)

    def bough(self,at,reach,radius,direction,height,near):
        u = self.rng.uniform
        bearing = radial(direction)
        arch = reach*u(.18,.43)
        first = at+bearing*reach*.26+Y*arch
        lift = u(.18,.68)
        second = at+radial(direction+u(-.47,.47))*reach*.64+Y*(height*lift)
        end = at+bearing*reach+Y*height
        branch = spline(at,first,second,end,8)
        self.wood(branch,radius,radius*.16,8)
        size = u(.36,.63)*reach
        self.crown(end,size,near)
        for j in range(5 if near else 3):
            point = branch[2+j]
            sideways = radial(direction+(-1 if j%2 else 1)*u(.75,1.75))
            tip = point.lerp(end,u(.19,.68))+sideways*(u(.17,.55)*reach)
            tip.y += reach*u(.025,.32)
            limb = spline(point,point+sideways*reach*.08+Y*reach*.11,
                          tip-(sideways+bearing).normalized()*reach*.12-Y*reach*.28,tip,5)
            self.wood(limb,radius*u(.20,.37),radius*.051,6)
            self.crown(tip,size*u(.4,.91),False)
            for side in (-1.,1.):
                sprig = limb[3]+radial(direction+side*u(1.,2.4))*size*.31
                p = sprig.lerp(tip,.48)+radial(direction+side*1.28)*size*.32+Y*size*.25
                self.wood([limb[2],sprig,p],radius*.112,radius*.039,4)
                self.lobe(p,size*u(.22,.43),size*u(.13,.19))

    def tree(self,bearing,distance,height,spread):
        u = self.rng.uniform
        angle = radians(bearing)
        side = radial(angle+1.57)
        foot = radial(angle)*distance-Y*99.
        full = height+99.
        lean = full*u(-.19,.19)
        curve = full*u(.10,.34)*self.rng.choice([-1,1])
        path = spline(foot,foot+side*(lean-curve)+Y*full*.56,foot+side*(lean+curve)+Y*full*.58,
                      foot+side*lean+Y*full*.89,17)
        radius = full*u(.058,.090)
        self.wood(path,radius,radius*.13,14)
        self.crown(path[-1],full*.179,distance<500)
        phi = angle+self.rng.choice([-1.,1.])*1.57
        for j in range(self.rng.randint(5,7)):
            start = path[5+round(j*1.8)]
            reach = u(.35,.64)*full*spread*(1.-.086*j)
            rise = (height-start.y)*u(.47,.91)
            self.bough(start,reach,radius*(.57-.061*j),phi,rise,distance<490)
            phi += u(1.85,2.95)


def build():
    begin()
    stand = Stand()
    for args in DISTANT:
        stand.tree(*args)
    stand.mesh.export()
    save('sunreach_horizon')


if __name__=="__main__":
    build()
