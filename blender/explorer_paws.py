from math import cos, pi, sin
from mathutils.bvhtree import BVHTree

from explorer_mesh import Piece, SHOULDER, SKIN, V, X, Y, Z, ease, paint, shade, spow, weights


PAD = paint('462f33',SKIN)
HORN = paint('816a5d',SKIN)


def cushion(paw,center,u,v,rise,skin,lobes=False):
    if lobes:
        outline = [(0,-.56),(.13,-.61),(.26,-.78),(.40,-.93),(.57,-.99),
                   (.75,-.94),(.90,-.77),(.98,-.52),(.97,-.25),(.89,-.02),
                   (.76,.12),(.60,.19),(.49,.31),(.43,.55),(.38,.76),
                   (.28,.93),(.15,1.03),(0,1.06)]
        outline += [(-a,b) for a,b in reversed(outline[1:-1])]
        surface = BVHTree.FromPolygons(paw.vertices,paw.faces)
    else:
        outline = [(cos(i*pi/7),sin(i*pi/7)) for i in range(14)]
    normal = u.cross(v).normalized()
    prev = None
    for r,h,tone in ((.70,-.94,.28),(1,.12,.56),(.86,.70,.97),(.45,1,1.15)):
        row = []
        for a,b in outline:
            p = center + r*(u*a+v*b)
            fullness = 1.
            if lobes:
                p = surface.ray_cast(p+normal*50,-normal)[0]
                fullness -= .25*r*ease(.96,.54,a*a+b*b)
            p += normal*(rise*h*fullness)
            row.append(paw.point(p,shade(PAD,tone*fullness*(.98-.17*b)),skin))
        if prev:
            paw.bridge(prev,row)
        else:
            paw.faces.append(tuple(reversed(row)))
        prev = row
    paw.faces.append(tuple(row))


def claw(paw,tip,forward,back,size,skin):
    path = [tip+size*(forward*h+back*b) for h,b in
            [(-11,6),(-5,7.4),(1.6,6.6),(6,4.4),(9,1)]]
    paw.sweep(path,[(size*w,size*d) for w,d in [(3,2),(6,4.5),(4.7,3.9),(2.8,2.5),(.65,.72)]],
              [shade(HORN,k) for k in (.18,.33,.52,.86,1.)],8,skin=skin,guide=forward.cross(back))


def thumb(paw,rim,fur,lab):
    joint = 'Thumb'+lab
    profile = [(-15,31,854,20,22),(-30,44,852,19,20),(-39,51,846,18,18),
               (-46,59,838,16,16.4),(-50,64,827,14.6,16),(-51,64,817,16,16),
               (-50,62,810,15,15.4),(-48,58,804,13,13),(-45,54,800,9,9),
               (-42,50,799,4,4)]
    centers = [V(row[:3]) for row in profile]
    prev = rim
    for i,(_,_,_,w,r) in enumerate(profile[1:],1):
        direction = (centers[min(i+1,len(centers)-1)]-centers[i-1]).normalized()
        v = V((-.7,.7,ease(4,0,i)*1.65))
        u = direction.cross(v).normalized()
        v = u.cross(direction)
        skin = weights('Hand'+lab,joint,ease(0,3,i))
        row = []
        for j in range(16):
            a = (j+1.5)*pi/8
            p = centers[i]+u*(w*spow(cos(a),.91))+v*(r*spow(sin(a),.91))
            tone = (.74+.21*sin(a))*(1.-.25*ease(6,9,i))
            row.append(paw.point(p,shade(fur,tone),skin))
        paw.bridge(row,prev)
        prev = row
    paw.faces.append(tuple(reversed(row)))
    cushion(paw,centers[6]+V((6.5,-6.5,5)),V((8.3,8.3,0)),V((-5,5,10.4)),5.0,joint)
    claw(paw,centers[-1],V((.46,-.54,-.70)),V((-.5,.5,-.71)),1.02,joint)


def finger(paw,rim,fur,lab,index):
    y,fan,w,z0,z1,bend = [(-37.8,-6.5,.89,809,746,-3),(-13,-2.6,1.02,807,736,0),
                           (13,2,1.04,806,729,3),(38,6.4,.99,808,735,9)][index]
    grip,ends = 'Grip'+lab,'Fingers'+lab
    curl = (.65,.68,.76,.83)[index]
    skin = weights(grip,ends,curl)
    profile = [(.16,4.4,15.1,12.7,.97),(.31,5.7,13.6,11.9,.68),
               (.42,6,13.9,12.3,.90),(.53,5.7,13.6,12.4,.92),
               (.64,4.3,12.7,11.7,.61),(.76,2,12.6,12.3,.79),
               (.86,-.8,13.2,12.7,.86),(.93,-3,11.6,11.1,.88),
               (.98,-5,7.9,7.7,.76),(1.,-6,3.3,3.3,.58)]
    prev = rim
    for t,x,r,b,tone in profile:
        z = z0+t*(z1-z0)
        c = V((x+bend,y+fan*t,z))
        a = .39*ease(.55,1.,t)
        back = X*cos(a)-Z*sin(a)
        row = []
        for j in range(12):
            angle = j*pi/6
            d = spow(cos(angle),.89)
            p = c+w*(back*r*d+Y*b*spow(sin(angle),.89))
            gain = tone*(.53+.47*d*d)*(.87+.13*d)
            binding = skin
            if t<.3:
                binding = weights('Hand'+lab,grip,ease(828,790,p.z))
            elif t<.76:
                binding = weights(grip,ends,curl*ease(793,753,p.z))
            row.append(paw.point(p,shade(fur,gain),binding))
        paw.bridge(row,prev)
        prev = row
    paw.faces.append(tuple(reversed(row)))
    cushion(paw,c+V((-5*w,-fan*.14,13*w)),Y*(9.7*w),V((-4,0,-11.7))*w,4.5*w,skin)
    claw(paw,c,V((-.38,0,-.925)),back,w,skin)


def paw(parts,s,lab,fur,arm):
    wrist = 'Hand'+lab
    hand = Piece('Paw · '+lab,wrist)
    parts.append(hand)
    palm = []
    profile = [(925,0,21,24),(904,0,25,28),(890,0,26,32),
               (881,0,27,35),(867,-1,28.5,40),(849,-2,29,46),(833,0,27,50),
               (825,1.2,25.8,51),(817,2.2,23.6,52),(807,3,19.5,52)]
    for i,(z,dx,depth,width) in enumerate(profile):
        spread = ease(905,814,z)
        joint = ease(861,806,z)
        row = []
        for j in range(36):
            if 3<i<6 and 17<j<22:
                row.append(None)
                continue
            u = 1.-abs(j-17)/9
            back = 1 if j<17 else -1
            a = u*pi/2
            y = width*((1.-spread)*sin(a)+spread*1.08*u)
            if j in (17,35):
                y = width*u
            x = dx+depth*back*max(0,cos(a))**(.88-.49*spread)
            ridge = (1.-back*cos(j*pi/2))*.5
            knuckle = 1.-(1.-ridge)**2
            x += back*joint*(knuckle*4.8-2.6)+joint*u*(7.+2.5*u)
            h = z+joint*(4.4*u*u-1.6*u-1.9*knuckle)
            tone = .66+.12*back+.21*ridge-.31*joint*(1.-ridge)
            tone *= 1.-.38*ease(870,894,z)
            skin = weights(wrist,'Elbow'+lab,ease(879,923,z))
            if z<=833:
                skin = weights(wrist,'Grip'+lab,ease(828,790,h))
            row.append(hand.point((x,y,h),shade(fur,tone),skin))
        if palm:
            for j in range(36):
                k = (j+1)%36
                if not (3<i<=6 and 17<=j<22):
                    hand.faces.append((row[j],row[k],palm[-1][k],palm[-1][j]))
        else:
            hand.faces.append(tuple(row))
        palm.append(row)
    rim = palm[3][17:23]+[palm[i][22] for i in (4,5)]
    rim += palm[6][22:16:-1]+[palm[i][17] for i in (5,4)]
    cushion(hand,V((-23,-6,845)),Y*29,-Z*20,5,wrist,True)
    thumb(hand,rim,fur,lab)
    knuckles = palm[-1]
    web = [knuckles[35]]
    for y in (-25,0,25):
        web.append(hand.point((3+y*.16,y,799),shade(fur,.31),weights(wrist,'Grip'+lab,.79)))
    web.append(knuckles[17])
    for i in range(4):
        d = 4*i
        rim = knuckles[d+2:d+5]+[web[i+1]]+knuckles[30-d:35-d]+[web[i]]+knuckles[d:d+2]
        first = len(hand.vertices)
        finger(hand,rim,fur,lab,i)
    hand.vertices = [(s*(SHOULDER+.001*x*(.61*arm+.39)),.001*y*(.65*arm+.35),.001*z)
                     for x,y,z in hand.vertices]
    if s<0:
        hand.faces = [face[::-1] for face in hand.faces]
    else:
        index = hand.vertices[:first]
        for x,y,z in hand.vertices[first:]:
            tip = ease(.795,.738,z)
            spread = .023*ease(.81,.784,z)-.008*tip
            index.append((x+.011*tip*tip-.005*sin(pi*tip),y+spread,z+.032*tip))
        hand.morphs = {'Trigger':index}
    hand.texcoord = [(y+.37*x,z-.24*x) for x,y,z in hand.vertices]
