from math import cos, radians, sin
from random import Random


FLARES = [
    (4,69,6.1,.18,2.1), (42,54,4.3,-.06,1.), (74,81,7.6,.08,3.1),
    (116,77,5.9,.17,3.6), (154,63,4.9,.09,1.9), (188,81,6.8,-.11,3.9),
    (221,54,4.7,-.07,1.4), (248,78,5.8,.16,4.3), (284,73,6.7,-.16,2.5),
    (320,72,5.2,-.21,2.7)
]


def toe(rng,base,heading,length,lift):
    x,y,z,r = base
    path = [(x,y,z,r*.72)]
    for j in range(1,7):
        t = j/6.
        step = length*rng.uniform(.13,.21)
        heading += rng.uniform(-.51,.51)
        x += cos(heading)*step
        z += sin(heading)*step
        roll = lift*sin(t*6.1+.6)-rng.random()*.44
        h = -88.3+(88.+y)*((1.-t)**1.7)+roll*(1.-t)
        path.append((x,h,z,max(.23,r*(.77-.72*t))))
    return path


def buttresses():
    rng = Random(913)
    u = rng.uniform
    for degrees,reach,r,turn,arch in FLARES:
        a = radians(degrees)
        side = 1 if rng.random()>.5 else -1
        def position(d,y,radius,offset):
            theta = a+offset+turn*(d/reach)
            return -22+d*cos(theta),y,d*sin(theta),radius
        advance = u(-3.6,4.4)
        heel = {42:.48,74:1.,154:.84,248:.67}.get(degrees,.0)
        knee = 30+heel*7
        points = [
            position(3,-45+u(-5,8),r*.61,.08*side),
            position(8.6,-53+advance+heel*2.,r*.67,.12*side),
            position(12+.8*heel,-62+advance+heel*1.8,r*.79,.02*side),
            position(16+heel,-70+advance+heel*1.4,r*.98,-.04*side),
            position(22+heel*3.7,-76+advance*.6+heel*.78,r*.93,-.07*side),
            position(knee,-80.9+advance*.3,r*.68,.01*side)
        ]
        for t,h,w in [(.18,-82,.53),(.34,-83.9,.42),(.52,-85.9,.29),
                      (.64,-86.4,.21),(.75,-86,.16),(.89,-87.3,.11),(1.,-88.2,.038)]:
            d = knee+(reach-knee)*t
            bend = arch*max(.0,1.-abs(.38-t)*5.1)+u(-1.,1.)*(1.-t*t)
            if degrees in (116,320):
                crest = .63 if degrees==116 else .74
                bend += max(.0,1.-abs(crest-t)*6.4)*2.2
            points.append(position(d,h+bend,r*w,u(-.048,.048)))
        yield points
        for i in (4,6,8,10):
            a0 = a+turn+side*u(.47,1.1)
            length = u(2.3,3.5)*(12-i)
            branch = toe(rng,points[i],a0,length,u(-.47,1.7))
            yield branch
            if i<=6:
                yield toe(rng,branch[2],a0+side*1.32,length*.68,u(.7,1.9))
            side *= -1.
