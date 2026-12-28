from bisect import bisect_left
from functools import lru_cache, partial
from math import asin, cos, degrees, exp, pi, sin, sqrt

import explorer_raccoon as raccoon
from explorer_face import (FUR as EAR_FUR, INK as EAR_TIP, expressions, fur, mirror,
                           point, sections, shell, temples)
from explorer_mesh import EYE, SIDES, SPECIES, Piece, V, ease, mix, paint, shade, spline, weights


FOX = SPECIES=='fox'
PANDA = SPECIES=='panda'
RACCOON = SPECIES=='raccoon'
FUR_U = 10.
INK_U = 11.
LINER = paint('271b1f',EYE)
WHITES = paint('f2dfb2',EYE)
PUPIL = paint('1e1517',EYE)
IRIS = paint({'fox':'844120','panda':'47544f','raccoon':'99622c'}[SPECIES],EYE)
GLIMMER = paint('f9d99c',EYE)

RIDGE = {
    'raccoon': raccoon.SKULL,
    'fox': [(0,3,64,53,58,0,35),(7,63,121,-4,32,18,45),(20,119,140,-59,16,47,47),
            (44,180,146,-84,7,77,49),(56,220,148,-96,6,83,49),(78,207,150,-111,5,94,46),
            (96,248,151,-118,2,96,45),(118,206,148,-128,-1,76,46),(135,223,144,-136,-2,53,46),
            (155,191,142,-144,-5,26,44),(185,171,139,-144,-8,3,41),(216,152,131,-140,-11,0,42),
            (257,126,108,-125,-13,0,43),(293,78,52,-76,-14,0,42),(308,37,18,-43,-14,0,41),
            (313,5,-10,-18,-14,0,42)],
    'panda': [(0,5,56,39,48,0,40),(8,77,107,-26,25,13,45),(24,138,142,-85,14,27,53),
              (56,206,162,-123,6,45,66),(98,226,167,-150,3,50,64),(135,212,165,-169,0,31,61),
              (197,191,157,-171,-6,4,56),(247,167,127,-148,-7,0,51),(291,122,95,-112,-11,0,49),
              (315,73,47,-71,-12,0,44),(328,34,16,-41,-13,0,42),(332,5,-9,-17,-13,0,42)],
}[SPECIES]
LAYERS = [h for h,*_ in RIDGE]
CURVE = sections(RIDGE)
if not RACCOON:
    FUR, SHADE, LIGHT, CREAM, INK = map(fur, {
        'fox': ('c75425','9c331b','f89043','ffe3af','431f1e'),
        'panda': ('efe0c2','be9f7c','fff1ce','ffefcf','272834'),
    }[SPECIES])


EARS = {
    'raccoon': [
        (212,82,64,-14,48),(267,89,63,-12,52),(309,101,52,-10,48),
        (353,111,43,-8,40),(378,116,32,-9,32),(391,119,18,-10,18),(395,120,3,-10,3)],
    'panda': [
        (208,119,33,-34,26),(246,138,53,-30,43),(289,148,61,-23,52),
        (329,151,56,-19,45),(356,148,38,-17,32),(368,144,17,-16,15),(370,142,3,-16,3)],
    'fox': [
        (220,98,59,-9,49),(259,103,66,-7,51),(301,118,60,-5,49),
        (352,134,45,-3,34),(401,152,26,0,19),(437,167,12,0,10),(449,171,3,-1,3)],
}[SPECIES]


def ear(parts, s, label):
    shape = sections(EARS)
    ear_piece = Piece('Ear · '+label, 'Ear'+label)
    parts.append(ear_piece)
    inset, tint = {
        'raccoon': ([(1,285),(35,299),(47,326),(36,349),(5,360),(-24,353),
                     (-44,334),(-39,306),(-22,291)], 'e3c09e'),
        'panda': ([], None),
        'fox': ([(1,258),(32,273),(46,303),(35,353),(6,416),(-15,394),
                 (-31,352),(-42,304),(-32,276)], 'ffcc9c'),
    }[SPECIES]
    rings = [h for h,*_ in spline(EARS, 3)]
    tip = {'raccoon':367,'fox':374}.get(SPECIES)
    if tip is not None:
        rings += [tip-1,tip]
        rings.sort()

    def surface(a,h):
        x,width,y,depth = shape(h)
        dx = width*sin(a)
        cup = max(0,cos(a))**3*exp(-((h-323)/52)**2)
        angle = .08 if RACCOON else -.13
        return point(s*(x+dx), y+depth*cos(a)-.26*dx-.42*depth*cup, h+angle*dx)

    def coat(a,h):
        if PANDA or (tip is not None and h>=tip-.1):
            return EAR_TIP
        return EAR_FUR

    def attachment(x,y,z):
        return weights('Head','Ear'+label,ease(1.785,1.864,z))

    panels = [(fur(tint),inset)] if inset else []
    shell(ear_piece, surface, rings, (45,12), panels, coat, attachment, flip=s<0, tip=tip)
    if RACCOON:
        raccoon.ear_tint(ear_piece,s,EAR_TIP,EAR_FUR)
    planes(ear_piece)


@lru_cache(maxsize=1024)
def cross(h):
    i = min(max(1,bisect_left(LAYERS,h)),len(LAYERS)-1)
    a,b = RIDGE[i-1],RIDGE[i]
    t = (h-a[0])/(b[0]-a[0])
    p = CURVE(h)
    return [k+(x+(y-x)*t-k)*s for x,y,k,s in zip(a[1:],b[1:],p,(.89,.29,.6,.42,.19,.33))]


def surface(a,h):
    w,forehead,rear,side,lift,spread = cross(h)
    c = cos(a)
    x = w*sin(a)
    if c<0:
        y = side+(side-rear)*c
    else:
        facet = abs(sin(a))
        fold = max(0.,min(facet-.47,(.97-facet)*.8))
        y = side+(forehead-side)*c+lift*exp(-(abs(x)/spread)**2.18)*c
        y += fold*27*ease(268,154,h)
        y += 6.8*exp(-((h-213)/19)**2-((abs(x)-81)/48)**2)
        y -= 6.9*exp(-((h-169)/25)**2-((abs(x)-82)/39)**2)
    return point(x,y,h)


def fit(tree,x,h,d):
    if tree is not None:
        return raccoon.contact(tree,raccoon.fitted(x,h),d)
    p = surface(asin(max(-.999,min(.999,x/cross(h)[0]))),h)
    p.y += d*.001
    return p


def motif():
    if FOX:
        main = [(0,106),(7,93),(16,90),(29,103),(42,121),(64,122),(54,115),
                (75,114),(98,103),(118,88),(86,91),(104,68),(71,54),
                (65,44),(36,29),(20,14),(0,9)]
        cheek = [(39,151),(68,160),(60,154),(83,153),(71,148),(97,138),(76,137),(57,140)]
        eye = [(5,170),(18,184),(34,195),(49,203),(42,195),(60,197),
               (45,181),(36,177),(24,141),(14,144)]
        return [(CREAM,mirror(main))]+twice([(LIGHT,cheek),(SHADE,eye)])
    patches = []
    for s,_ in SIDES:
        high = 5 if s<0 else 0
        path = [(6,159),(9,199+high),(16,214+high),(28,217+high),(49,193+high),
                (65,166),(53,172),(74,145),(46,151),(59,131),(46,134),
                (50,119),(33,99),(23,100),(14,121)]
        cheek = [(31,49),(47,93),(69,108),(62,99),(81,108),(78,101),
                 (97,110),(99,90),(75,68),(76,77),(50,58)]
        patches.extend([(INK if s>0 else fur('303340'),[(s*a,h) for a,h in path]),
                        (CREAM,[(s*a,h) for a,h in cheek])])
    return patches


def twice(marks):
    return [(color,[(s*a,h) for a,h in path]) for s,_ in SIDES for color,path in marks]


def brows(side):
    x0,h0,tilt,wide,thick,curve = {
        'fox': (75,216+side*7.0,11-side*7,49,21,11.0),
        'panda': (84,246+side*5,-4.+side*5,44,14,8.),
    }[SPECIES]
    path = []
    for u,v in ((-.94,.08),(-.8,.86),(-.35,1.),(.68,.78),(1.,.25),(.42,.19),(.58,.07),(-.63,.02)):
        h = h0+tilt*u+thick*(v-.45)+curve*(1-u*u)
        x = min(x0+wide*u,cross(h)[0]-.01)
        path.append((side*degrees(asin(x/cross(h)[0])),h))
    return INK,path


def coat(a,h):
    side = abs(sin(a))
    flow = sin(a*4.2+.027*h)
    ridge = ease(.28,.92,side)*ease(209,92,h)
    back = ease(95,10,h)+.25*ease(0,-.5,cos(a))
    p = mix(FUR,SHADE,min(1.,.68*back+.32*ridge))
    return shade(p,1.09+.047*flow+.25*ease(176,293,h))


def planes(part):
    for i,(pt,col) in enumerate(zip(part.vertices,part.colors)):
        x,y,z = pt
        dz = (z-1.55)*1000
        u = abs(x)
        f = 1+.16*max(0.,(y-.13)*10)
        f *= 1.0-.21*ease(.086,.147,u)*ease(145,21,dz)
        f *= 1.0-.26*ease(.143,.216,u)*ease(202,116,dz)
        f *= 1.0-.21*ease(71,28,dz)
        f *= 1.+.055*cos(53*x+31*z-14*y)
        part.colors[i] = shade(col,f)
        part.texcoord[i] = (FUR_U+x*(1.28-y*1.6),z-1.55+.042*y)


def nose():
    h,w,depth,rise = (96,30,21,19) if FOX else (99,39,23,23)
    y = fit(None,0,h,1).y*1000
    colors = [paint(c,EYE) for c in ('1e1619','22191b','2c2022','332424','42302c','604339','76554a')]
    nosepiece = Piece('Nose plate','Head')
    rings = [(point(0,y+q*depth,h+v*rise),V((k*w*.001,0,0)),V((0,l*depth*.001,0)),.70)
             for v,k,q,l in ((-1,.09,.28,.1),(-.78,.45,.17,.55),(-.32,.79,.1,.91),
                             (.35,.99,.02,1.),(.61,1.,0,.97),(.80,.74,-.05,.68),(.92,.14,-.15,.23))]
    nosepiece.loft(rings,12,colors)
    for s,_ in SIDES:
        def nostril(u,v):
            return point(s*(.55+u*.21)*w,y+(1.-.27*u-.037*u*u)*depth,
                         h+(-.19+.29*u+(.49-v)*.265*sin(pi*u)**.62)*rise)
        nosepiece.patch(9,3,nostril,paint('1b1415',EYE),flip=s<0)
    ink(nosepiece)
    return nosepiece


def ink(part, start=0):
    for i in range(start,len(part.vertices)):
        x,_,z = part.vertices[i]
        part.texcoord[i] = (INK_U+x, z-1.55)


def eye(part,tree,s,side,blink,joy,effort,alarm,dazed,gaze):
    part.joint = 'Lid'+side
    x0,h0,rx,rise,roof,bowl,iris = {
        'raccoon': (73,164,35,9.-s*1.4,12.1-s*1.9,23.,15.9),
        'fox': (73,164,38,10,13+s*2.3,19,15.2),
        'panda':(81,164,34,1.,4.5+s*2.,23,16.2),
    }[SPECIES]
    shut = max(blink,dazed*(1 if s<0 else .37))
    tilt = rise+effort*3.7-alarm*6.7
    rx *= 1.+alarm*.06
    roof += 15*alarm-3.7*effort+joy*3
    bowl += -5*effort-4*joy+alarm*3
    iris *= 1.-alarm*.25
    sharp = .72 if FOX else .68
    look_x = ({"fox":-5.5,"panda":-6.7,"raccoon":-2.1}[SPECIES]+gaze[0]*7.4)*s-3.8
    look_z = (roof-bowl)*.25+gaze[1]*4.7+(1.2 if PANDA else 2.4)
    h0 += 1.5*joy-1.1*effort
    def profile(u):
        r = min(1.,max(-1.,u))
        b = max(.00001,1.-r*r)
        upper = roof*b**sharp*(1.-.17*r)
        lower = -bowl*(b**.77)*(1.-.31*r)
        z = h0+tilt*u
        return z+lower,z+upper
    def pt(u,z,d):
        target = h0+u*(1.2+.3*rise)+(3+joy*2.3)*(1-u*u)
        collapse = target+(z-h0-tilt*u)*.004
        if RACCOON:
            d = .44+(1.-u*u)*.97+(d-3.18-1.18*(1.-u*u))*.60
        return fit(tree,s*(x0+rx*u),z*(1.-shut)+collapse*shut,d)
    def sclera(u,v):
        t = 2*u-1
        low,hi=profile(t)
        return pt(t,low+(hi-low)*v,3.18+1.18*(1-t*t))
    def ivory(u,v):
        if RACCOON and (u==0 or u==1):
            return LINER
        return mix(WHITES,paint('b79265',EYE),ease(.62,1.,v)*.38)
    part.patch(36,7,sclera,ivory,flip=s>0)
    def band(radius,shiftx,shiftz,depth,tone):
        def column(u,v):
            r = (2*u-1)*.999
            t = (look_x+shiftx+radius*r)/rx
            low,hi=profile(t)
            dz = radius*1.27*sqrt(1.-r*r)
            center = h0+look_z+shiftz+.12*tilt*t
            a = min(hi-.02,max(low+.05,center-dz))
            b = min(hi,max(a+.01,center+dz))
            return pt(t,a+(b-a)*v,depth+1.18*(1-t*t))
        part.patch(24,5,column,tone,flip=s>0)
    band(iris,0.,.0,3.72,LINER)
    band(iris*.87,0.,-.62,4.13,lambda u,v:mix(IRIS,LINER,v*.74))
    lift = .17 if RACCOON else 0.
    band(iris*.57,0.,.0,4.51+lift,PUPIL)
    band(iris*.121,-s*iris*.22,0.,4.93+lift,GLIMMER)
    for top in (False,True):
        def lash(u,v):
            t = 2*u-1
            low,hi = profile(t)
            stroke = (6.8 if FOX else 5.4) if top else 2.85
            width = (stroke*(max(.0,1.-t*t)**.31)*(1.+.1*t)+.6)
            edge = hi if top else low
            delta = (v-.2)*width if top else (v-.73)*width
            p = pt(t,edge,4.67+1.18*(1-t*t))
            p.z += delta*.001*(1-.4*shut)
            if RACCOON:
                fence = v if top else 1.-v
                depth = .87+(1.-t*t)*1.79
                return raccoon.contact(tree,p,depth*(1.-fence**6)-.32*fence**6)
            return p
        part.patch(36,3,lash,LINER,flip=s>0)
    if FOX:
        def corner(u,v):
            t = .51+u*.97
            wing = 10.
            top = profile(t)[1] if t<=1 else h0+tilt+wing*(t-1.)
            end = h0+tilt+wing*1.3
            blend = ease(.66,1.22,t)
            h = top+(end-top)*blend+(v-.36)*8*(1.-u**2)
            return pt(t,h,5.14)
        part.patch(16,2,corner,LINER,flip=s>0)


def mouth(part,tree,joy,effort,alarm,dazed):
    part.joint = 'Jaw'
    width,height,bend,skew,depth,high = {
        'raccoon':(49,42,6.8,-4.45,4.9,93),
        'fox': (55,46,2.2,5.2,5.,96),
        'panda':(51,44,-1.4,1.9,5.,99)
    }[SPECIES]
    anchor = height-2.45
    width += 4*joy-16*alarm-5*effort
    height += 4*joy+14*alarm+5*effort
    gap = depth+16*joy+18*alarm+4*effort+5*dazed
    bend += 14*joy-6*effort-14*alarm
    def line(t):
        return height+bend*t*t+(skew+5*dazed)*t-1.45*exp(-(t/.17)**2)
    def inside(u,v):
        t = 2*u-1
        if RACCOON:
            r = max(0.,min(1.,(v-.1)*1.25))
            d = -.33 if v==0 or v==1 else 1.47
            return fit(tree,width*t,line(t)-gap*(1-r)*max(.005,1.-t*t)**.64,d)
        return fit(tree,width*t,line(t)-gap*(1-v)*max(.005,1.-t*t)**.64,4.13)
    part.patch(44,10 if RACCOON else 7,inside,LINER,flip=True)
    def groove(u,v):
        spread = 2.28+1.58*v
        if RACCOON:
            rise = (line(0)-1-anchor)*max(0.,1.-2.*v)**1.42
            z = anchor+(high-anchor)*v+rise
            depth = .83+.46*ease(.49,.06,v)
            return fit(tree,(2*u-1)*spread,z,depth-(depth+.59)*(2*u-1)**6)
        return fit(tree,(2*u-1)*spread,line(0)-1+(high-line(0)+1)*v,1.65+.78*sin(pi*u)+1.3*(1.-v)**6)
    part.patch(5,16,groove,LINER,flip=True)


def expression(tree,blink=0.,joy=0.,effort=0.,alarm=0.,dazed=0.,gaze=(.0,.0)):
    part = Piece('Expression','Head')
    for s,label in SIDES:
        eye(part,tree,s,label,blink,joy,effort,alarm,dazed,gaze)
    mouth(part,tree,joy,effort,alarm,dazed)
    ink(part)
    return part


def face(parts):
    head = Piece('Portrait · '+SPECIES,'Head')
    parts.append(head)
    tree = None
    if RACCOON:
        tree = raccoon.mask(head)
    else:
        levels = sorted(set(LAYERS+list(range(2,LAYERS[-1],6))))
        panels = motif()+[brows(s) for s,_ in SIDES]
        shell(head,surface,levels,(155,4),panels,coat,temples)
    planes(head)
    for side,label in SIDES:
        ear(parts,side,label)
    if RACCOON:
        first = len(head.vertices)
        raccoon.nose(head)
        ink(head,first)
    else:
        parts.append(nose())
    features = expressions(partial(expression,tree))
    if RACCOON:
        raccoon.check_groove(features,tree)
    parts.append(features)
