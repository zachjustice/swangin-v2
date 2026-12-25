"""Godot metres. The watch_rock summit is at the origin.
The waterfall starts on its east shoulder at (15, -19, 9).
"""
from pathlib import Path
import math
import random
import sys
from math import pi, tau, sin, cos
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from canopy_mesh import Form, X, Y, Z, V, begin, save, tint, blend
from outpost import beam

rng = random.Random(23861)
ROCK, TWIG, FROND, GRASS, SAPLING = range(5)
TURF = 2  # Rock shader. Grass without an automatic planting site.
FISSURE = '4b5051'
CHALK = 'abb0b0'
EARTH = '786846'
MOSS = '91a05b'
DARK = '362f28'
LIT = '907357'


def radial(a):
    return X*cos(a)-Z*sin(a)


def column(m, at, height, width, deep, lean, crown=False, sides=10, steps=4):
    """Place a faulted stack with an angular, lichen-covered lip at 'at'."""
    at = V(at)
    lean = V(lean)
    skew = rng.uniform(-.318,.381)
    ridges = []
    for i in range(sides):
        a = tau*(i+rng.uniform(-.229,.231))/sides
        if sides%2==0:
            a += .36
        dx, dz = math.copysign(abs(cos(a))**.682,cos(a)), -math.copysign(abs(sin(a))**.693,sin(a))
        r = rng.uniform(.82,1.09)
        dy = rng.uniform(-.22,.17)*min(height,width*1.7)
        hue = rng.uniform(.30,.98)
        ridges.append((V((dx*width+dz*skew*deep,0,dz*deep))*r,dy,hue))
    # Merge low layers into the bank. Fracture the skyline across bedding planes.
    levels = [(1.39,1.41,.38),(1.,1.623,.45)] if not crown or height<61. else [(1.,1.86,.43)]
    for j in range(1,steps):
        portion = ((steps-j)/steps)**1.53
        chisel = .071/steps
        r = 1.+.62*portion
        ledge = .048 if width>6. else .102
        levels.extend([(portion+chisel,r*.956,.46),
                       (portion,r*(1.+ledge),.97),(portion-chisel,r*.958,1.13)])
    lip = min(width*.36,height*.18)/height
    levels.extend([(lip,1.,.56),(lip*.26,.93,1.18),(.0,.69,1.)])
    grid, colour = [], []
    for h,r,f in levels:
        for i,(ray,dy,hue) in enumerate(ridges):
            r1 = r*(1.+rng.uniform(-.107,.108)*(.58 if width>6. else 1.))
            blend_top = min(1.,h*height/(.72*width))
            grade = .031+.20*blend_top
            rise = dy*(.209+.76*blend_top if crown else .68)+grade*(ray.x-ray.z*.37)
            point = at+ray*r1+lean*min(1.,h) + Y*(rise-h*height)
            if h>1.:
                point.x *= .65
                point.z *= .63
            point += sin(1.8*pi*h)*width*V((.143,0,.19))
            grid.append(point)
            colour.append(tint(blend(FISSURE,CHALK,hue),f*rng.uniform(.74,1.32)))
    # Only the largest silhouettes of the lowest layers survive the fog.
    def visible(h,f):
        y = at.y-h*height
        return y > -25. or (y > -43. and f!=.46) or (y > -68. and f==.97)
    rows = [k for k,(h,r,f) in enumerate(levels)
            if k==0 or k==len(levels)-1 or visible(h,f)]
    def idx(u,v):
        return round(u*sides)+sides*rows[round(v*(len(rows)-1))]
    m.grid(sides,len(rows)-1,lambda u,v:grid[idx(u,v)],
           lambda u,v:colour[idx(u,v)],ROCK,loop_u=True)
    top = grid[-sides:]
    def point(u,v):
        return top[round(u*sides)].lerp(at+Y*.13,v)
    m.grid(sides,1,point,lambda u,v:tint(MOSS if crown else CHALK,.73+.17*cos(u*12)),
           GRASS if crown else ROCK,loop_u=True)


def clearings(m):
    """Exclude pines under overhangs. Mesh points already use Blender Z-up."""
    stone = BVHTree.FromPolygons(m.points,m.faces)
    for i,(kind,v) in enumerate(m.uv):
        if kind<GRASS:
            continue
        pos = V(m.points[i])
        if stone.ray_cast(pos+Z*9.,-Z,8.38)[0] is not None:
            m.uv[i] = TURF,v


def shard(m, at, ray, width, size, shade):
    """Split angular scree. Extend the cracked base down into the cap."""
    across = ray.cross(Y)
    def point(u,v):
        k = (.78+.21*sin(3*tau*u+at.x))*(1.24-.58*v)
        a = tau*u
        z = width*(cos(a)*k+.14-.37*v)
        x = size*(sin(a)*k+.23*v)
        h = (-2.42 if v==0 else .17 if v<1. else .67)+.17*sin(a*2+.81)
        return at+ray*z-across*x+Y*(h*size)
    m.grid(4,2,point,lambda u,v:tint(shade,.47+.74*v),ROCK,loop_u=True)
    m.grid(4,1,lambda u,v:point(u,1.).lerp(at+Y*(size*.76),v),
           tint(shade,1.18),ROCK,loop_u=True)


def fringe(m, center, w, d, count=18):
    # Low slivers of broken scree soften the boundary between turf and stone.
    for j in range(count):
        a = tau*j/count+rng.uniform(-.061,.068)
        point = center+V((w*cos(a),rng.uniform(-.81,.14),d*sin(a)))
        r = rng.uniform(.66,1.52)
        shard(m,point-Y*.17,radial(-a),r*1.126,r*.92,
              rng.choice([EARTH,CHALK,CHALK,MOSS]))


def ledge(m, path, seed, reach=9.):
    """Trace the rim left to right with the cliff on the left."""
    dice = random.Random(seed)
    path = list(map(V,path))
    edge = [path[0]]
    for p,q in zip(path,path[1:]):
        count = max(2, round((q-p).length/1.21))
        edge.extend(p.lerp(q,(j+dice.uniform(-.22,.19))/count) for j in range(1,count))
        edge.append(q)
    mantle = []
    face = []
    for i,p in enumerate(edge):
        along = edge[min(i+1,len(edge)-1)]-edge[max(i-1,0)]
        outer = along.cross(Y).normalized()
        fade = max(.0,1.-min(i,len(edge)-1-i)*.317)
        grade = dice.uniform(.84,1.13)
        chip = dice.uniform(-.49,.34)
        lip = p + outer*(dice.uniform(-.72,.71)-3.89*fade)+Y*(chip-2.32*fade)
        rock = blend('8f8983','b8b2a5',dice.random())
        shelf = lip-outer*dice.uniform(1.3,2.45)+Y*(.5-.21*chip)
        mantle.append([(lip-outer*5.56-Y*.24,MOSS), (shelf,MOSS),
                       (lip,tint('abaf69',grade))])
        # A short unweathered rim, warm exposed facets, then dark cracks.
        foot = lip+outer*.618-Y*.416
        heave = (.92+.19*sin(i*.75+seed))*grade
        drift = (outer*.17-X*.19-Y)*reach*heave
        face.append([(lip,tint(CHALK,1.32*grade)),(foot,tint(rock,1.26*grade)),
                     (foot+drift*.202+outer*chip,tint(rock,grade)),
                     (foot+drift*.531+outer*.391,tint(rock,.44*grade)),
                     (foot+drift*.558-outer*.41,tint(FISSURE,.76)),
                     (foot+drift*.997+outer*.32,tint(rock,grade)),
                     (lip+drift*1.68-outer*1.27,tint(FISSURE,.79))])
        if (i*17+seed)%7<3 and not fade:
            shard(m,lip-outer*.37-Y*.119,outer,.656,.354+.213*sin(i),rock)
    for strip, material in [(mantle,TURF),(face,ROCK)]:
        nx, ny = len(strip)-1, len(strip[0])-1
        def index(u,v):
            return strip[round(u*nx)][round(v*ny)]
        def terrain(u,v):
            i = round(u*nx)
            if material==TURF and v==.5 and 3<i<nx-2 and (i+seed)%5==0:
                return SAPLING
            return material
        m.grid(nx,ny,lambda u,v:index(u,v)[0],lambda u,v:index(u,v)[1],
               terrain, flip=True)


def stacks(m, at, width, deep, height, nr, sweep, bare=False):
    at = V(at)
    bend = V((-height*(.115+.064*sin(sweep*8.)),.0,height*.059))
    column(m,at,height,width,deep,bend,crown=True,sides=16,steps=4)
    fringe(m,at,width*.73,deep*.742)
    for i in range(nr):
        a = i/nr*tau
        x = (width+1.86+1.33*sin(5*a))*cos(a)
        z = (deep+1.347+1.2*cos(4*a))*sin(a)
        rise = min(height*.72,(.35+.65*cos(3.*a+sweep))*.192*height+rng.uniform(2.,12.))
        rise = max(1.88,rise)
        if bare and z>deep*.56 and abs(x)<5.91:
            continue
        spot = at+V((x,-rise,z))+bend*(rise/height)
        half = width*rng.uniform(.118,.338)
        tall = rng.uniform(.58,.98)*(height-rise)
        column(m,spot,tall,half,half*rng.uniform(.73,1.39),
               bend*(tall/height)+radial(-a)*(tall*rng.uniform(.039,.158)),
               crown=rng.random()<.62,sides=7,steps=rng.randint(2,5))
        if i%3==0:
            column(m,spot+Y*-7.23+radial(-a)*3.45, tall*.791,half*.85,half*.94,
                   (bend+radial(-a)*4.)*tall/height, sides=7,steps=2)
    for j in range(6):
        a = (j+.43)/6*tau
        if bare and sin(a)>.52:
            continue
        r = width*rng.uniform(.28,.66)
        x,z = width*cos(a)*1.38,deep*sin(a)*1.42
        p = at+V((x*1.35,-height*rng.uniform(.27,.697),z*1.34))
        column(m,p,height*.81,r,r*1.15,bend*.36+radial(-a)*7.,True,9,4)


def shoulder():
    m = Form('watch_rock',())
    stacks(m,(0.,0.,.0),12.8,11.8,99.,22,.31)
    stacks(m,(15.,-19.,.0),12.8,9.38,86.,16,1.37,True)
    stacks(m,(27.,-32.,-4.1),7.41,8.,72.,12,3.58)
    stacks(m,(-9.2,-11.2,-4.6),9.41,9.71,88.,14,2.14)
    column(m,(14.,-18.9,6.32),17.,4.9,3.262,(-1.,.0,-1.),False,8,2)
    column(m,(20.82,-17.1,4.26),23.,3.768,5.129,(-3.,.0,.39),True,9,3)
    # Broken pieces of an older parapet beside the weather station.
    for k in range(25):
        angle = tau*k/25.
        if k in (1,7,11,17,18,19):
            continue
        steps = 2 if k in (3,8,9,15,16,21,24) else 1
        for row in range(steps):
            h = row*.714+.343
            a = radial(angle)*7.13 + Y*h
            b = radial(angle+.241)*7.13 + Y*h
            beam(m,a,b,.69,.64,'a39f8c',ROCK,radial(angle+.119),.081,low=True)
        if k in (9,15,21):
            a = radial(angle)*7.13
            beam(m,a,a+Y*2.236,.91,.89,'aaa38f',ROCK,radial(angle),.086,low=True)
    # Slope ledges west across vertical fractures. Step down from the tower to expose dark faces.
    state = rng.getstate()
    steps = [
        (5.61,-4.06,11.62,4.36,3.77), (.8,-6.35,12.36,3.99,3.38),
        (-3.81,-8.2,13.68,3.27,3.76), (-7.29,-9.8,14.46,3.67,3.41),
        (-11.32,-12.7,13.78,4.06,3.86), (-15.06,-14.56,12.68,3.06,4.79),
        (-17.57,-18.6,10.61,3.56,3.86), (-20.6,-21.45,6.86,3.21,3.51),
        (-2.79,-23.3,16.92,4.23,3.66), (1.56,-20.9,16.47,2.77,2.18),
        (6.56,-18.3,12.64,2.95,2.32), (8.97,-16.71,9.3,1.86,2.36),
        (9.29,-30.7,15.07,3.23,2.34), (4.91,-33.3,17.94,3.71,2.69),
        (-.31,-35.47,19.61,3.61,3.19), (-7.39,-39.,20.92,4.13,2.29),
        (20.83,-18.,9.37,2.41,2.09), (23.31,-21.05,10.88,2.69,2.96),
        (26.63,-24.72,9.02,3.17,3.14), (26.,-32.06,15.5,4.97,4.36),
        (21.37,-34.56,17.62,2.86,3.96), (33.17,-36.48,6.51,4.82,4.91),
        (6.82,-13.87,-13.98,4.7,4.21), (12.77,-16.49,-12.39,3.69,3.96)]
    for i,(x,y,z,w,d) in enumerate(steps):
        p = V((x,y,z))
        height = rng.uniform(31.,51.)
        cant = (-height*.189,.0,height*.113)
        column(m,p,height,w,d,cant,True,9,3)
        # A row of smaller and more steeply tilted joint faces.
        for j in [-1,1]:
            lit = i%3==1
            q = p+V((w*j*.61,-rng.uniform(.71,3.64),d*.872))
            column(m,q,height*.61,w*.347,d*.38,(-4.76,.0,4.48),lit,6,2)
        fringe(m,p,w*.58,d*.58,7)
    # Split the falls around two islands. The west branch hits a shelf 13 m down and spills again.
    column(m,(11.,-31.1,15.22),29.,2.86,2.13,(-3.8,.0,.4),False,10,3)
    for x,y,z,w in [(10.84,-17.67,8.87,1.07),(13.07,-18.21,9.72,.703),
                    (13.43,-18.73,11.14,.492),(17.94,-18.31,9.17,.552),
                    (19.26,-17.68,9.56,1.24),(10.27,-30.62,16.64,.671),
                    (12.67,-31.,16.83,.531),(13.1,-31.68,17.62,.789)]:
        column(m,(x,y,z),9.,w,1.15*w,(-.34,.0,-.48),False,7,2)
    column(m,(5.68,-18.68,19.49),18.,2.81,1.92,(-4.36,.0,3.71),True,8,3)
    rng.setstate(state)
    # Step overlapping benches west from the parapet. Keep both channels open.
    ledge(m,[(-17.,-12.,5.),(-13.5,-9.4,12.),(-8.4,-6.3,16.4),(-2.,-5.2,16.6),
             (3.8,-2.91,15.9),(8.7,-4.31,15.1),(12.91,-6.18,10.41),
             (14.26,-7.89,5.24),(15.64,-11.6,1.3),(11.06,-13.42,-7.61)],32,6.85)
    ledge(m,[(-24.,-25.,3.),(-21.6,-19.8,12.2),(-15.1,-17.3,17.4),
             (-10.3,-15.1,19.7),(-4.3,-14.7,18.56),(3.3,-11.8,20.2),
             (7.81,-10.65,18.65),(10.,-10.49,15.6),(10.6,-11.63,9.7)],64,10.1)
    ledge(m,[(-22.,-31.,8.),(-17.2,-28.1,19.3),(-11.,-26.2,21.6),
             (-6.41,-22.31,22.34),(.76,-20.89,19.69),(5.88,-18.4,15.6),
             (7.43,-17.2,10.6)],120,12.71)
    ledge(m,[(19.3,-21.6,5.8),(22.9,-19.1,10.),(26.7,-22.43,12.31),
             (30.9,-24.2,8.8),(33.11,-26.8,2.)],174,10.31)
    clearings(m)
    m.export((0.,0.,0.),contact_radius=1.26)


def bluff():
    m = Form('bluff',())
    stacks(m,(.0,.0,.0),10.8,11.9,76.,15,.77)
    stacks(m,(-5.8,-7.09,6.9),9.78,6.5,84.,11,2.61)
    ledge(m,[(-15.3,-7.6,.89),(-13.8,-6.92,10.3),(-9.4,-5.3,13.6),
             (-4.71,-3.28,14.8),(1.3,-1.18,12.31),(7.21,.14,10.3),
             (10.28,-.49,5.67),(10.56,-1.38,-.62)],73,8.48)
    ledge(m,[(-15.6,-19.1,6.8),(-13.43,-15.47,14.61),(-7.,-13.43,18.3),
             (-2.13,-11.06,17.42),(2.78,-8.21,16.43),(8.04,-7.87,13.8),
             (12.82,-7.3,8.4),(13.02,-6.7,1.93)],198,11.4)
    ledge(m,[(9.2,-4.13,6.3),(13.65,-6.1,-3.8),(10.71,-7.52,-10.3),
             (5.14,-5.8,-13.57),(.83,-3.88,-14.42),(-5.53,-4.1,-11.34),
             (-11.65,-2.48,-7.6),(-13.14,-2.8,-1.91)],210,10.2)
    ledge(m,[(9.2,-16.11,-6.48),(4.3,-14.14,-14.84),(-.81,-11.54,-16.7),
             (-10.8,-10.4,-15.8),(-14.64,-8.51,-8.),(-13.2,-7.49,-3.3)],32)
    # Erode the east shoulder down into a descending wooded ridge.
    for i,(x,z,y) in enumerate(m.points):
        trim = max(.0,x-4.51)*min(1.,max(.0,1.+y*.038))
        m.points[i] = x,z,y-trim*(.71+.19*sin(z*.52+x*.34))
    ledge(m,[(.3,-3.12,9.7),(7.91,-3.31,11.8),(11.3,-6.89,9.61),
             (15.82,-11.6,4.66),(15.86,-14.91,-.67),(11.43,-16.6,-7.63)],236)
    ledge(m,[(8.3,-5.52,5.3),(12.62,-4.74,1.68),(12.2,-4.28,-1.41),
             (10.89,-2.96,-4.1),(8.4,-2.32,-8.8),(4.46,-1.21,-10.68),
             (.68,-1.54,-8.72)],253,5.42)
    clearings(m)
    m.export((88,0,0),contact_radius=1.28)


def cascade():
    # Give each waterfall channel its own banks, speed and width.
    m = Form('cascade')
    def stream(i, base, direction, span, reach, radius, soft, froth=.0):
        def sheet(u,v):
            drip = v*v
            advance = span*(.39*v+.64*sin(v**.55*pi*.53))
            width = radius*(1.+.63*drip+.21*sin(21*v+i))
            x = direction*drip+(u-.5)*2.*width+.074*sin(v*31.+i)
            y = -drip*reach+.079*sin(8*u+v*41.+i)
            if froth>.0:
                y += froth*sin(v*pi)
            return base+V((x,y,advance+width*(2.*u-1.)**2*.16))
        def paint(u,v):
            return (soft,(i*7%27+1)/29.,min(1.,froth*1.31))
        m.grid(4,32 if reach>24. else 16,sheet,paint,lambda u,v:u,lambda u,v:v,flip=True)
    for i in range(15):
        side = (i-6.)*.481
        radius = rng.uniform(.23,.489)*(.71 if i<3 else 1.)
        if i<3:
            side -= .57
        if i>10:
            side += .412
        base = V((15.+side,-18.565+rng.uniform(-.16,.068),8.271+rng.uniform(-.39,.39)))
        direction = side*.17+rng.uniform(-.61,.61)
        span = rng.uniform(7.91,10.17)
        reach = rng.uniform(35.,50.)
        soft = rng.uniform(.69,1.)
        if i>10:
            span -= rng.uniform(.18,1.4)
            radius *= .78
        if i<3:
            reach,span = 17.,rng.uniform(6.2,7.92)
        stream(i,base,direction,span,reach,radius,soft)
    # Keep water continuous behind the fast surface ribbons, which break up before the main jet.
    for i in range(5):
        base = V((12.94+i*1.27,-18.78,8.06+rng.uniform(-.25,.23)))
        stream(i+31,base,((i-2.)*.39),7.66,rng.uniform(26.5,38.42),
               rng.uniform(.78,1.17),.36)
    for i in range(7):
        x = 10.58+i*.395
        base = V((x,-30.89+rng.uniform(-.12,.14),14.8+rng.uniform(-.5,.5)))
        stream(15+i,base,(i-4)*.46,rng.uniform(4.65,6.28),
               rng.uniform(17.4,32.76),rng.uniform(.16,.49),rng.uniform(.49,.85))
    # Spume at the foot of the first drop.
    for i in range(16):
        base = V((11.74+rng.uniform(-1.24,1.03),-31.11,15.47+rng.uniform(-.97,.68)))
        stream(22+i,base,rng.uniform(-1.64,1.13),rng.uniform(.5,2.21),
               1.4,rng.uniform(.11,.21),.51,rng.uniform(.53,1.73))
    m.export((0.,-43.,0.))


def trunk(t, mature):
    z = sin(t*11.2+.41)*.118-.037
    bend = -.33*t if not mature else .63*sin(t*8.68)+.73*t-2.08*t**4
    return V((bend,t*9.42,z))


def evergreen(mature=False):
    m = Form('crooked_fir' if mature else 'fir')
    def stem(u,v):
        r = (.362 if mature else .253)*(.95-.902*v+.65*math.exp(-v*21.))
        a = tau*u
        flare = .14*sin(4*a+v*11.)+.08*sin(a*6.-.34*v)
        return trunk(v,mature)+radial(a)*r*(1.+flare)
    m.grid(9 if mature else 6,16 if mature else 8,stem,
           lambda u,v:tint(blend(DARK,LIT,.61+.39*sin(67*u+9*v)),.82+.53*v),TWIG,loop_u=True)
    if mature:
        for i in range(6):
            ray = radial(i/6*tau+.5)
            m.vein([trunk(.133,mature),trunk(.048,mature)+ray*.41,ray*1.16-Y*.14],
                   lambda t:.21*(1.-.85*t),LIT,TWIG,6)
    total = 24 if mature else 24
    for j in range(total):
        group = (j//4)*4
        t = .211+j/(total-1)*.774 if not mature else .277+group/(total-2)*.702+.026*(j-group)
        t = min(.984,t)
        theta = j*2.4+rng.uniform(-.371,.39)
        direction = radial(theta)
        across = direction.cross(Y)
        size = (.816+(1.-t)*3.79)*rng.uniform(.82,1.085)
        size *= 1.07 if mature else .839
        start = trunk(t,mature)
        tip = start+direction*size+Y*(.049+rng.uniform(-.39,.32)+t*.305)
        base = start.lerp(tip,.57)-Y*(.098*size)
        if mature or j%3==0:
            m.vein([start,base,tip],lambda v:.088*(1.07-v)*(.95 if mature else .66),LIT,TWIG,5 if mature else 3)
        for twig in range(5 if mature else 3):
            sign = (twig%2)*2.-1.
            a = .46*sign if twig!=0 else 0.
            if twig>2:
                a *= 1.53
            orig = start if twig==0 else (base if twig<3 else start.lerp(base,.76))
            count = size*(1.09 if twig==0 else rng.uniform(.574,.797))
            wide = count*(.73 if mature else .94)
            way = direction*cos(a)+across*sin(a)
            normal = way.cross(Y)
            roll = rng.uniform(-.421,.52)
            lift = rng.uniform(-.16,.26) if mature else rng.uniform(-.33,.004)
            if twig==0:
                roll = .34 if j%2 else -.34
                lift = .079 if mature else .113
            brightness = rng.uniform(.53,1.11)
            def needle(u,v):
                w = u-.5
                dx = normal*w*wide*(1.-.087*v)
                dy = lift*v+w*roll-.93*w*w-.077*sin(v*pi)
                return orig+way*count*v + dx+Y*(dy*count+.08)
            def ink(u,v):
                return tint(blend('63928b','adbd83',v*.91),brightness*(.63+.46*t+.29*v))
            m.grid(2,2 if mature else 1,needle,ink,lambda u,v:FROND+u,lambda u,v:1.-v)
    # Angular wind-pruned tip.
    top = trunk(1.,mature)
    for i in range(4):
        direction = radial(tau*i/4)
        def brush(u,v):
            rise = .86 if mature else 1.06
            lean = 1.41 if mature else .18
            return top+Y*(-.39+v*rise)+direction*(u-.5)*.91 - X*(v*v*lean)
        m.grid(1,1,brush,'b6ca74',lambda u,v:FROND+u,lambda u,v:1.-v)
    m.export((15 if mature else 24,0,0))


begin()
evergreen()
evergreen(True)
shoulder()
bluff()
cascade()
save("ridge")
