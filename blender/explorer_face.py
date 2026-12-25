"""Woodland portraits. Sculpt measurements are mm above the chin, +Y forward."""
from bisect import bisect_left
from functools import lru_cache
from math import asin, cos, degrees, exp, pi, radians, sin, sqrt

from mathutils.geometry import delaunay_2d_cdt

from explorer_mesh import (EYE, GLINT, SIDES, SKIN, SPECIES, Piece, V, ease,
                           paint, spline, weights)


def fur(code):
    return paint(code, SKIN)


FUR, INK, CREAM = map(fur, {
    'raccoon': ('928e80', '39383e', 'f7e3bd'),
    'panda': ('f3e7cd', '303139', 'fff0cf'),
    'squirrel': ('b36136', '733323', 'fce0ab'),
    'bear': ('915135', '4b2922', 'e4b578'),
    'fox': ('da6432', '442726', 'fff1ce'),
}[SPECIES])
DARK = paint('211b21', EYE)
WHITE = paint('fff6d5', EYE)
SHINE = paint('fffcea', GLINT)
ROSE = fur('da7762')
MOUTH = fur('321f26')


def point(x, y, z):
    # Set the jaw down into the collar and round the nape over the neck.
    chin = 26*ease(165,0,z)
    nape = 12*ease(150,15,z)*ease(40,-85,y)
    return V((.001*x, .001*y, 1.550+.001*(z-chin-nape)))


# Height, half-span, face depth, back, cheek corner depth, muzzle lift and breadth.
# A single shell carries both the slope up the snout and the turn around the cheeks.
SKULL = {
    'raccoon': [
        (0,5,54,43,49,0,36), (5,64,98,-5,39,10,43), (16,125,134,-56,24,38,51),
        (39,200,143,-92,15,55,59), (64,239,153,-112,10,76,62),
        (74,244,152,-118,9,82,61), (91,237,150,-128,7,78,58),
        (123,220,146,-142,4,39,54), (159,198,144,-151,1,10,51),
        (203,169,139,-154,-5,0,45), (252,148,114,-137,-10,0,42),
        (287,119,77,-106,-16,0,41), (310,74,34,-67,-18,0,42),
        (319,36,6,-43,-19,0,43), (321,5,-15,-23,-19,0,44)],
    'panda': [
        (0,6,41,31,36,0,40), (6,65,90,-35,27,4,49), (24,128,133,-86,14,15,55),
        (60,183,160,-129,5,30,66), (102,207,166,-156,0,31,63),
        (144,212,166,-168,-3,14,58), (191,203,160,-171,-5,4,53),
        (238,183,141,-158,-7,0,52), (283,144,104,-122,-9,0,48),
        (310,95,67,-88,-10,0,44), (325,41,19,-40,-11,0,42),
        (328,5,-7,-15,-11,0,41)],
    'squirrel': [
        (0,7,63,52,58,0,37), (8,61,108,-8,41,9,43), (25,120,140,-64,24,23,53),
        (55,180,153,-105,17,39,54), (90,204,158,-127,12,40,52),
        (118,199,155,-139,7,30,48), (156,176,149,-148,0,10,46),
        (206,161,136,-147,-6,0,44), (251,142,113,-129,-10,0,43),
        (290,105,74,-95,-13,0,41), (311,61,33,-59,-13,0,42),
        (320,5,-9,-17,-13,0,43)],
    'bear': [
        (0,7,58,48,53,0,44), (5,63,106,-18,29,10,49), (24,131,138,-86,14,37,62),
        (58,190,154,-133,4,55,78), (104,216,161,-160,0,53,77),
        (153,220,160,-171,-5,25,69), (209,210,153,-173,-8,3,62),
        (262,185,130,-158,-10,0,58), (306,131,89,-114,-13,0,50),
        (328,82,42,-74,-16,0,47), (337,38,10,-40,-16,0,43),
        (339,5,-12,-20,-16,0,42)],
    'fox': [
        (0,5,64,53,58,0,33), (8,61,110,0,39,10,43), (24,123,132,-51,20,33,50),
        (62,190,146,-100,8,67,59), (82,222,148,-117,4,73,58),
        (92,225,148,-123,1,71,57), (112,208,146,-132,-1,57,53),
        (131,221,144,-140,-4,39,51), (145,207,143,-145,-5,24,49),
        (177,174,139,-151,-6,6,43), (216,158,130,-146,-8,0,42),
        (258,140,106,-127,-11,0,42), (291,104,69,-97,-14,0,42),
        (309,60,26,-61,-16,0,42), (316,5,-12,-20,-16,0,42)],
}[SPECIES]


def sections(profile):
    """Interpolate the same spline for the shell and all its animated features."""
    path = spline(profile, 4)
    heights = [row[0] for row in path]

    @lru_cache(maxsize=512)
    def section(h):
        i = min(max(1, bisect_left(heights, h)), len(path)-1)
        a, b = path[i-1], path[i]
        t = (h-a[0])/(b[0]-a[0])
        return tuple(p+(q-p)*t for p,q in zip(a[1:],b[1:]))

    return section


skull = sections(SKULL)


def cranium(a, h):
    width, forehead, rear, side, lift, spread = skull(h)
    x, c = width*sin(a), cos(a)
    if c<0:
        y = side+(side-rear)*c
    else:
        y = side+(forehead-side)*c + lift*exp(-(x/spread)**2)*c
    return point(x, y, h)


def fitted(x, h, depth=0):
    """Keep eye, brow and mouth strokes on the changing slope of the face."""
    p = cranium(asin(x/skull(h)[0]), h)
    p.y += depth*.001
    return p


def mirror(path):
    return path+[(-a,h) for a,h in reversed(path[1:-1])]


def markings():
    """Closed fur boundaries in longitude and height, including the sideburns."""
    if SPECIES=='raccoon':
        mask = mirror([(0,291),(3,284),(5,260),(7,230),(11,214),(19,209),
                       (31,206),(42,187),(48,163),(49,135),(44,114),(35,102),
                       (25,100),(16,109),(9,119),(4,121),(0,116)])
        cheeks = [(34,46),(36,81),(46,109),(60,131),(77,132),(97,117),(106,91),
                  (101,61),(85,44),(62,33),(45,32)]
        muzzle = mirror([(0,113),(10,104),(16,86),(18,61),(21,37),(19,23),(11,14),(0,12)])
        return [(INK,mask),(CREAM,muzzle)]+[(CREAM,[(s*a,h) for a,h in cheeks]) for s,_ in SIDES]
    if SPECIES=='panda':
        patch = [(6,171),(8,195),(14,210),(21,215),(29,210),(36,194),
                 (40,159),(39,124),(34,104),(25,102),(17,117),(10,143)]
        blush = [(34,94),(37,103),(46,107),(53,103),(53,91),(44,84),(37,85)]
        return [(tone,[(s*a,h) for a,h in path]) for s,_ in SIDES
                for tone,path in [(INK,patch),(fur('e9967c'),blush)]]
    if SPECIES=='bear':
        return [(CREAM,mirror([(0,149),(9,144),(17,125),(23,91),
                               (26,60),(25,34),(17,18),(0,12)]))]
    if SPECIES=='squirrel':
        return [(CREAM,mirror([(0,121),(9,107),(19,94),(30,96),(42,109),
                               (55,118),(69,126),(78,120),(80,90),(75,62),
                               (62,38),(46,21),(28,13),(0,9)]))]
    return [(CREAM,mirror([(0,108),(8,96),(16,89),(25,98),(37,122),(55,136),
                           (68,139),(87,134),(103,116),(112,92),(109,69),
                           (92,51),(66,34),(43,19),(19,9),(0,7)]))]


def brow(s):
    if SPECIES=='raccoon':
        arch = [(9,239),(10,256),(17,266),(28,266),(39,252),(50,231),
                (57,211),(54,201),(44,201),(32,212),(23,221),(14,227)]
        return CREAM,[(s*a,h) for a,h in arch]
    x0, h0, tilt = {
        'panda': (77,239,-4), 'bear': (82,230,-4),
        'squirrel': (67,231,-7), 'fox': (73,229,5),
    }[SPECIES]
    curve = []
    for i in range(15):
        a = i*2*pi/15
        u = cos(a)
        h = h0+tilt*u-8*u*u+5.8*sin(a)*(1-.38*u)
        x = x0+30*u
        curve.append((s*degrees(asin(x/skull(h)[0])),h))
    return INK,curve


def temples(x,y,z):
    # Move the painted brow with the skull underneath. Blend to zero at the
    # eye corners so a raised brow never pulls on the lid.
    if y<0:
        return 'Head'
    u = abs(x)-.076
    height = 1.796
    if SPECIES=='raccoon':
        height -= .40*u+3.0*u*u
        reach = .74*ease(.097,.062,abs(u))*ease(.012,.046,abs(x))
    else:
        reach = ease(.070,.040,abs(u))
        height -= .014
    band = ease(.055,.024,abs(z-height))
    return weights('Head','BrowR' if x>0 else 'BrowL',reach*band)


def shell(part, surface, heights, radii, panels, coat, skin=None, flip=False, tip=None):
    """Weld a painted wrap. Constrain triangles to the marking outlines so the
    colour edges and silhouette remain seated on one continuous surface."""
    radius, step = radii
    grid = [(radians(a)*radius,h) for h in heights for a in range(-180,181,step)]
    loops, edges = [], []
    if tip is not None:
        count = 360//step
        for h in (tip-1,tip):
            start = heights.index(h)*(count+1)
            edges.extend((i,i+1) for i in range(start,start+count))
    for _,path in panels:
        outline = spline([path[-1]]+path+path[:2], 4)[4:-5]
        points = [V((radians(a)*radius,h)) for a,h in outline]
        if sum(p.x*q.y-q.x*p.y for p,q in zip(points,points[1:]+points[:1]))<0:
            points.reverse()
        loops.append(list(range(len(grid),len(grid)+len(points))))
        grid.extend(points)
        # One narrow transition just outside the marking keeps a hard painted
        # edge with shared vertex normals and a single material.
        outer = len(grid)
        for i,p in enumerate(points):
            tangent = (points[(i+1)%len(points)]-points[i-1]).normalized()
            grid.append(p+V((tangent.y,-tangent.x))*1.25)
            edges.append((outer+i,outer+(i+1)%len(points)))
    coords, _, faces, _, _, labels = delaunay_2d_cdt(grid, edges, loops, 0, .04)
    motif = [-1]*len(coords)
    for tri,groups in zip(faces,labels):
        if groups:
            for v in tri:
                motif[v] = max(motif[v],*groups)
    indices, seam = [], {}
    caps = {heights[0]:[], heights[-1]:[]}
    for i,(u,h) in enumerate(coords):
        a = u/radius
        back = abs(abs(a)-pi)<.0001
        if back and h in seam:
            indices.append(seam[h])
            continue
        tone = panels[motif[i]][0] if motif[i]>=0 else coat(a,h)
        idx = part.point(surface(a,h),tone,skin)
        indices.append(idx)
        if back:
            seam[h] = idx
        if h in caps:
            caps[h].append((a,idx))
    for tri in faces:
        part.faces.append(tuple(indices[k] for k in (tri if flip else reversed(tri))))
    for h,end in caps.items():
        part.faces.append(tuple(i for _,i in sorted(end,reverse=(h==heights[-1])!=flip)))


# Ear sections list height, lateral center, width, setback and half-depth.
EARS = {
    'raccoon': [
        (212,82,64,-14,48),(267,89,63,-12,52),(309,101,52,-10,48),
        (353,111,43,-8,40),(378,116,32,-9,32),(391,119,18,-10,18),(395,120,3,-10,3)],
    'panda': [
        (208,119,33,-34,26),(246,138,53,-30,43),(289,148,61,-23,52),
        (329,151,56,-19,45),(356,148,38,-17,32),(368,144,17,-16,15),(370,142,3,-16,3)],
    'bear': [
        (213,115,31,-27,26),(257,140,54,-24,39),(299,152,63,-20,49),
        (341,154,56,-17,43),(369,149,40,-15,31),(381,145,20,-13,17),(384,143,3,-13,3)],
    'squirrel': [
        (224,86,47,-16,39),(274,91,47,-13,47),(323,104,43,-8,38),
        (366,112,39,-6,34),(395,112,30,-5,26),(411,108,16,-8,16),(415,106,2,-9,2)],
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
        'bear': ([(4,261),(37,285),(44,318),(29,346),(3,355),(-25,345),
                  (-40,322),(-36,289)], 'ca7b55'),
        'squirrel': ([(3,264),(36,287),(41,330),(36,371),(2,390),(-33,370),
                      (-40,329),(-31,291)], 'ec9d6b'),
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
        angle = .08 if SPECIES=='raccoon' else -.13
        return point(s*(x+dx), y+depth*cos(a)-.26*dx-.42*depth*cup, h+angle*dx)

    def coat(a,h):
        if SPECIES=='panda' or (tip is not None and h>=tip-.1):
            return INK
        return FUR

    def attachment(x,y,z):
        return weights('Head','Ear'+label,ease(1.785,1.864,z))

    panels = [(fur(tint),inset)] if inset else []
    shell(ear_piece, surface, rings, (45,12), panels, coat, attachment, flip=s<0, tip=tip)
    if SPECIES=='squirrel':
        ear_piece.sweep([point(s*x,y,z) for x,y,z in
                         [(108,-9,389),(114,-11,404),(122,-18,417),(123,-29,431)]],
                        [.025,.020,.010,.001],FUR,12,3)
        ear_piece.sweep([point(s*x,y,z) for x,y,z in
                         [(120,-11,379),(129,-13,391),(137,-17,402),(142,-28,415)]],
                        [.020,.016,.009,.001],FUR,12,3)


NOSE = {
    'raccoon': (93,31,20,22), 'panda': (99,30,20,21),
    'bear': (107,42,25,27), 'squirrel': (105,23,15,16), 'fox': (95,27,19,19),
}[SPECIES]


def nose(part):
    h,rx,ry,rz = NOSE
    y = fitted(0,h,3).y*1000

    def taper(p,t,a):
        return point(rx*p.x*(1+.23*p.z), y+ry*p.y, h+rz*p.z)

    part.puff((0,0,0),(1,1,1),DARK,24,13,.91,warp=taper)
    part.puff(point(-.18*rx,y+.88*ry,h+.43*rz),(.00026*rx,.0029,.00023*rz),SHINE,14,6)


def eye(part, side, label, blink, joy, effort, alarm, dazed, gaze):
    """Continuous painted lens. The entire eye narrows to a dark crease,
    including the limbal ring and glint, without stacked translucent layers.
    """
    part.joint = 'Lid'+label
    cx,h,rx,rz,rake,lid,slope,iris = {
        'raccoon': (73,163,28,31,.00,.62,.46,.68), 'panda': (75,165,27,30,-.04,1.,.08,.79),
        'bear': (82,170,25,28,.03,.91,.12,.78), 'fox': (71,167,27,29,.11,.82,.22,.78),
        'squirrel': (66,168,28,33,.01,1.,.06,.78),
    }[SPECIES]
    close = max(blink,dazed*(1 if side<0 else .47))
    width = rx*(1+.09*alarm)
    height = rz*(1-.14*effort+.17*alarm)
    lean = rake+.06*effort-.13*alarm
    aperture = lid-.20*effort+.52*alarm
    slope += .11*effort
    iris -= .21*alarm
    dx = -.032+side*gaze[0]*.083
    dz = .022+gaze[1]*.057
    gx,gz = dx-.14*side,dz+.19

    # Arc between the canthi. The pigmented rings compress to one line in
    # space so they stay hidden even in profile and mid-smile.
    inner = fitted(side*(cx-width),h-1.7,3.4)
    outer = fitted(side*(cx+width),h+1.7,3.4)

    def lens(u,v,rim=False):
        scale = 1.070 if rim else 1.
        x = side*(cx+width*u*scale)
        # The upper lid flattens into a diagonal as the brow lowers.
        arch = sqrt(max(.0001,1-u*u))
        delta = arch-aperture-slope*u
        crop = .5*(delta+sqrt(delta*delta+.016))
        fraction = max(0,(1+v/arch)*.5)
        opening = v-min(crop,.85*arch)*fraction**1.30
        z = h+lean*rz*u+height*opening
        if rim:
            z += (3.4 if v>0 else 1.6)*v
        p = fitted(x,z,1.55+2.7*(1-u*u-v*v))
        if close:
            if rim:
                crease = h+1.7*u*scale+2.0*(1-u*u)+4.2*v
                closed = fitted(x,crease,2.0)
            else:
                closed = inner.lerp(outer,.5+.5*u)
                closed.z += .000016*v
            p = p.lerp(closed,close)
        p.z += .0045*joy*(.45-u*scale)
        return p

    # Keep each colour boundary in the mesh. All gaze keys shift the inner
    # rings together while the white of the eye stretches to the fixed rim.
    rings = [
        (gx, gz, .15, .18, SHINE), (gx, gz, .17, .20, DARK),
        ((gx+dx)*.5, (gz+dz)*.5, .5*iris+.085, .51*iris+.10, DARK),
        (dx, dz, iris, 1.025*iris, DARK), (dx, dz, iris+.025, 1.025*iris+.025, WHITE),
        (.5*dx, .5*dz, .5+.5*iris, .5+.5125*iris, WHITE),
        (0, 0, .98, .98, WHITE), (0, 0, 1, 1, DARK), (0, 0, 1, 1, DARK),
    ]
    center = part.point(lens(gx,gz),SHINE,None)
    prev = None
    for index,(x0,z0,radius_x,radius_z,tone) in enumerate(rings):
        row = []
        for j in range(36):
            angle = 2*pi*j/36
            p = lens(x0+radius_x*cos(angle),z0+radius_z*sin(angle),index==len(rings)-1)
            row.append(part.point(p,tone,None))
        if prev:
            part.bridge(prev,row,flip=side<0)
        else:
            for j,idx in enumerate(row):
                tri = center,idx,row[(j+1)%len(row)]
                part.faces.append(tri[::-1] if side>0 else tri)
        prev = row

    if SPECIES=='fox':
        for angle in (.73,.37):
            root = lens(cos(angle),sin(angle),True)

            def flick(u,v):
                x = root.x*1000+side*(u-.14)*(14-4*angle)
                z = (root.z-1.55)*1000+(4+8*angle)*u+(v-.5)*(5-4*u)+1.6*u*u
                return fitted(x,z,2.2)

            part.patch(6,2,flick,DARK,flip=side>0)


def smile(part, joy, effort, alarm, dazed):
    part.joint = 'Jaw'
    width = 46+5*joy-22*alarm-5*effort
    top = 39+5*joy+9*effort+15*alarm+6*dazed
    bend = 17-26*effort-33*alarm-22*dazed
    gap = 4+14*joy+5*effort+23*alarm+6*dazed

    def stroke(t,v,depth):
        z = top+bend*t*t+(1+7*dazed)*t-gap*(1-v)*max(.007,1-t*t)**.66
        return fitted(t*width,z,depth)

    # The pink edge opens with the smile on the same surface as the mouth.
    def interior(u,v):
        t = 2*u-1
        rise = .42*(joy+alarm)*sqrt(max(0,1-(t/.49)**2))
        rows = (0,.084,.092,.096+rise,.104+rise,.37+.65*rise,.69+.31*rise,1)
        return stroke(t,rows[round(7*v)],3.5)

    def tongue(u,v):
        return ROSE if abs(u-.5)<.24 and round(7*v) in (2,3) else MOUTH

    part.patch(32,7,interior,tongue,flip=True)
    part.patch(6,12,lambda u,v:fitted((u-.5)*(5.5+3*v),top-2+(NOSE[0]-top)*v,
                                       1.5+1.7*sin(pi*u)+1.1*(1-v)**6),
               MOUTH,flip=True)
    if SPECIES=='squirrel':
        for s,_ in SIDES:
            def tooth(u,v):
                t = .013+.205*u
                z = top+bend*t*t+s*t-(13-7*alarm)*(1-v)*(1-.16*u**4)
                return fitted(s*width*t,z,4.95)

            part.patch(6,5,tooth, WHITE, flip=s>0)


def expression(blink=0, joy=0, effort=0, alarm=0, dazed=0, gaze=(0,0)):
    part = Piece('Expression','Head')
    for side,label in SIDES:
        eye(part,side,label,blink,joy,effort,alarm,dazed,gaze)
    smile(part,joy,effort,alarm,dazed)
    return part


def face(parts):
    head = Piece('Portrait · '+SPECIES,'Head')
    parts.append(head)
    levels = [h for h,*_ in spline(SKULL,3)]
    panels = markings()+[brow(s) for s,_ in SIDES]
    shell(head,cranium,levels,(155,4),panels,lambda a,h:FUR,temples)
    for side,label in SIDES:
        ear(parts,side,label)
    nose(head)
    features = expression()
    features.morphs = {
        'Blink': expression(blink=1).vertices,
        'Joy': expression(joy=1).vertices,
        'Effort': expression(effort=1).vertices,
        'Alarm': expression(alarm=1).vertices,
        'Dazed': expression(dazed=1).vertices,
        'Left': expression(gaze=(-1,0)).vertices,
        'Right': expression(gaze=(1,0)).vertices,
        'Up': expression(gaze=(0,1)).vertices,
        'Down': expression(gaze=(0,-1)).vertices,
    }
    parts.append(features)
