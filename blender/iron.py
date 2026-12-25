"""Grapple hardware in metres, +Z outward. U selects the finish.
V controls paint or deformation.
"""

import math
import random
import sys
from math import cos, sin, pi, tau
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from canopy_mesh import Form, V, X, Y, Z, begin, save, blend, tint

HEMP, IRON, RAG, ORE, GIMBAL = range(5)
BRONZE, HORIZONTAL, VERTICAL, EYELET = range(6,10)
OXIDE = '885e40'
RUST = '66372a'
STEEL = '7b7265'
PEWTER = '847c71'
FIBRE = 'a07b52'


def rosette(u, radius=1.):
    return V((cos(u)*radius, sin(u)*radius, 0))


def braid(m, path, radius, turns):
    for i in range(3):
        pts = []
        for j, point in enumerate(path):
            axis = (path[min(j+1,len(path)-1)] - path[max(j-1,0)]).normalized()
            if j == 0:
                a = axis.orthogonal().normalized()
            else:
                a = (a-axis*a.dot(axis)).normalized()
            b = axis.cross(a)
            theta = tau*(turns*j/(len(path)-1)+i/3.)
            pts.append(point+radius*.47*(a*cos(theta)+b*sin(theta)))
        m.vein(pts, radius*.585,
               lambda u,v:tint(FIBRE,.85+.14*sin(u*tau*3+v*15)+.16*i),HEMP,7)


def hitch(m, center, radius, top):
    v = V(center)
    for i in (-1,1):
        def loop(u):
            a = tau*u
            return v + radius*V((i*(.54+.25*sin(a)),1.8*sin(a)+.58,1.35*cos(a)))
        braid(m,[loop(j/48) for j in range(49)],radius*.54,4)
    braid(m,[center+Y*(radius*1.6 + j/58*(top-center.y-radius*1.6)) for j in range(59)],radius*.91,3.3)
    for j in range(3):
        angle = [-.34,.26,-.37][j]
        def bind(u):
            q = tau*u
            return center + radius*V((1.47*cos(q),1.63+j*.59+angle*cos(q),1.12*sin(q)))
        braid(m,[bind(i/42) for i in range(43)],radius*.46,5)


def loop():
    m = Form("iron_loop")
    radius = .56
    def forged(u,v):
        a = tau*u
        r = .078*(1.+.023*sin(14*a)+.026*cos(7*a+v*tau))
        return rosette(a, radius+cos(tau*v)*r) + Z*(sin(tau*v)*r+.012*sin(a*7))
    def wear(u,v):
        return tint(STEEL,.79+.29*sin(u*121)+.11*sin(v*tau))
    m.grid(64,12,forged,wear,EYELET,loop_u=True,loop_v=True)
    for a in [1.32*pi,1.32*pi+.069,.16,.22]:
        m.hoop(rosette(a,radius),rosette(a+pi/2),.082,.0087,'be8758',BRONZE,14,6)
    hitch(m, Y*radius,.078,1.84)
    # Knotted, wind-torn cloth identifier.
    knot = rosette(pi+.12,radius)
    for i in range(4):
        m.hoop(knot+Y*(i-1.5)*.038,Y+X*(.27-.07*i),
               .103,.031,('99432b','7a3226')[i%2],RAG,14,6)
    m.hoop(knot-X*.11, X+Y*.63, .093,.038,'aa5033',RAG,14,6)
    streamer(m,knot,1.)
    m.export(contact_radius=.29)


def streamer(m, knot, scale):
    # Taper cloth at the knot. Weight frayed threads like the adjacent cut edge.
    for j in range(2):
        def scarf(u,v):
            r = v + v**4*(-.063*sin(19*u)-.048*sin(53.*u+.33)+.042*cos(4.*u))
            width = .076+(.256-.096*j)*r
            point = V((-.082-(.605+.18*j)*r,-.046-r*(.924-.38*j),j*.077))
            point += V((.8,-.6,0))*((u-.5)*width+.011*sin(17*r+j))
            point += V((.094,-.051,.018))*sin(6*r-1.2*j)*r
            point.z += (.016+.011*r)*cos(13*u+3*r) + .13*r*cos(r*(6+j)+1.1*j)
            return knot+point*scale
        def dye(u,v):
            sun = .88+.19*sin(13*u)+.14*v
            seam = 1.-min(1.,min(u,1.-u)*19.)
            return tint(blend('ac432a','d5965b',.44*seam),sun)
        m.grid(26,16,scarf,dye,RAG,weight=lambda u,v:v)
        for k in range(8):
            u = (k+.16)/8
            tip = .034+.084*(.5+.5*sin(57*k))
            def strand(s,t):
                return scarf(u+s*.01+.034*t**2,.978+t*(tip+.032))
            m.grid(1,4,strand,'ca6641',RAG,weight=lambda u,v:.978+v*(tip+.032))


def axis_frame(normal):
    a = normal.cross(X if abs(normal.x)<.9 else Z).normalized()
    return a,normal.cross(a)


def bolt(m, center, d, radius, length, kind=IRON):
    m.lathe(center,[(.001,-.02),(radius,-.02),(radius,.0),(radius*.97,length*.76),
             (radius*.84,length),(radius*.36,length),(.001,length*.79)],
            lambda u,v:blend('593723','d9a267',min(1.,v*1.52)),kind,6,axis=d)
    if radius>.1 and kind!=GIMBAL:
        m.hoop(center+d*.012,d,radius*.992,.021,'906238',BRONZE,16,6)


def band(m, n, radius, half, length, count, kind=IRON):
    # Bent flat bar with a chamfered cross-section and hexagonal rivets.
    a,b = axis_frame(n)
    def radial(u):
        return a*cos(u*tau)+b*sin(u*tau)
    profile = [(1,-.77),(1,.77),(.85,.97),(.66,1.),(-.65,1),(-.96,.87),
               (-1,.66),(-1,-.70),(-.90,-.91),(-.56,-1),(.56,-1),(.85,-.942)]
    def point(u,v):
        r,h = profile[round(v*len(profile))]
        return radial(u)*(radius+r*half)+n*(length*h)
    def wear(u,v):
        r,h = profile[round(v*len(profile))]
        c = blend('724936','a99578',.55+.45*cos(u*17.1))
        edge = .66 if abs(h)>.84 and abs(r)>.78 else 0.
        return tint(c, .63+.39*abs(h)+edge+.32*r+.13*cos(u*151))
    ring = GIMBAL if kind==GIMBAL else (VERTICAL if n==X else HORIZONTAL)
    def width(u,v):
        return .5+.5*profile[round(v*len(profile))][1]
    m.grid(80,len(profile),point,wear,ring,weight=width,loop_u=True,loop_v=True)
    if count:
        for j in range(count):
            d = radial(j/count)
            r = .126 if j%(count//4)==0 else .072
            if kind==GIMBAL:
                r = .052
            bolt(m,d*(radius+half),d,r,.069,GIMBAL if kind==GIMBAL else BRONZE)


def geode(m):
    rng = random.Random(15)
    white = 'dffff4'
    def shard(start, end, radius, facets=5):
        d = (end-start).normalized()
        e,f = axis_frame(d)
        angle = rng.random()*tau
        pts = []
        ridge = start.lerp(end,rng.uniform(.57,.81))
        for i in range(facets):
            theta = angle+i*tau/facets
            q = (cos(theta)*e + sin(theta)*f)
            p = ridge + q*radius*rng.uniform(.7,1.07) + d*radius*rng.uniform(-.28,.28)
            low = start.lerp(end,.29) + q*(radius*.73) + d*radius*rng.uniform(-.14,.21)
            pts.append([start,low,p,end])
        for i in range(facets):
            for j in range(3):
                t = rng.uniform(.41,1.)
                def point(u,v):
                    return pts[(i+int(u))%facets][j+int(v)]
                def paint(u,v):
                    c = blend('06443d',white,t*(j+v)/3.)
                    return tint(c,.88+.12*(1-u))
                m.grid(1,1,point,paint,ORE,weight=lambda u,v:(v+j)/3.)
    shard(Y*-1.12,Y*1.148+X*.061,.536,7)
    for k in range(7):
        a = k*tau/7
        radial = cos(a)*X+sin(a)*Z
        shard(-Y*1.15,radial*rng.uniform(.56,.83)+Y*rng.uniform(.33,.77),rng.uniform(.22,.33))
    for k in range(8):
        a = k*tau/8+.43
        radial = cos(a)*X+sin(a)*Z
        shard(-Y*.94,radial*rng.uniform(.63,.85)+Y*rng.uniform(-.32,.06),rng.uniform(.11,.24))


def cage():
    m = Form('astrolabe')
    band(m,X,1.466,.056,.171,20)
    band(m,Y,1.536,.063,.202,24)
    band(m,(.56*X+Y+.47*Z).normalized(),1.238,.048,.097,12,GIMBAL)
    for sign in [-1,1]:
        m.lathe(Y*(1.45*sign),[(.001,-.205),(.14,-.19),(.19,-.08),(.197,.01),
                (.24,.056),(.235,.11),(.20,.125),(.115,.126),(.094,.236),(.01,.24)],
                OXIDE,IRON,18,axis=Y*sign)
    m.hoop(Y*1.76,Z,.159,.043,'504538',IRON,22,8)
    bolt(m,Y*1.638-Z*.18,Z,.079,.353)
    hitch(m,Y*1.924,.091,2.91)
    knot = Y*2.153-X*.047
    m.hoop(knot,Y,.128,.031,'933b29',RAG,16,6)
    m.hoop(knot+Y*.079,Y+X*.38,.115,.041,'b04e31',RAG,16,6)
    streamer(m,knot,1.19)
    geode(m)
    m.export((4,0,0),contact_radius=.52)


if __name__ == '__main__':
    begin()
    loop()
    cage()
    save("hardware")
