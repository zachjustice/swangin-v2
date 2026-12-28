from functools import lru_cache
from math import asin, cos, degrees, exp, pi, sin, sqrt

from explorer_mesh import SIDES, SPECIES, Y, Piece, ease, mix, shade, spline, weights
from explorer_face import expressions, fur, mirror, point, sections, shell, temples


FUR, INK, CREAM, LIGHT, SHADE, LID, IRIS = map(fur, {
    'bear': ('8b4d32','3c2624','dca86d','b97341','592e25','4b2922','ad6729'),
    'squirrel': ('ae502b','512723','f3cf90','e8903b','863921','713120','bb6a26'),
}[SPECIES])
DARK, WHITE, SHINE, MOUTH = map(fur, ('20191f','eee1c5','fff7de','321f26'))

SKULL = {
    'bear': [
        (0,7,58,48,53,0,44), (5,63,106,-18,29,10,49), (24,131,138,-86,14,37,62),
        (58,190,154,-133,4,55,78), (104,216,161,-160,0,53,77),
        (153,220,160,-171,-5,25,69), (209,210,153,-173,-8,3,62),
        (262,185,130,-158,-10,0,58), (306,131,89,-114,-13,0,50),
        (328,82,42,-74,-16,0,47), (337,38,10,-40,-16,0,43),
        (339,5,-12,-20,-16,0,42)],
    'squirrel': [
        (0,7,63,52,58,0,37), (8,61,108,-8,41,9,43), (25,120,140,-64,24,23,53),
        (55,180,153,-105,17,39,54), (90,204,158,-127,12,40,52),
        (118,199,155,-139,7,30,48), (156,176,149,-148,0,10,46),
        (206,161,136,-147,-6,0,44), (251,142,113,-129,-10,0,43),
        (290,105,74,-95,-13,0,41), (311,61,33,-59,-13,0,42),
        (320,5,-9,-17,-13,0,43)],
}[SPECIES]
skull = sections(SKULL)

EYE_X, MUZZLE_POWER = (82,2.7) if SPECIES == 'bear' else (69,2.3)
NOSE = (109,47,27,28) if SPECIES == 'bear' else (104,25,17,15)

SWEEPS = {
    'bear': [
        (99,166,59,59,-.42,31,-14),
        (84,125,48,42,-.44,41,-17),
        (102,85,43,41,-.40,34,-17),
        (81,63,47,44,-.56,41,-17),
        (63,41,31,30,-.42,31,-18)],
    'squirrel': [
        (108,175,42,48,-.39,32,15),
        (87,142,51,50,.47,47,25),
        (96,89,48,49,.24,40,17),
        (81,62,42,36,.24,30,6)],
}[SPECIES]


@lru_cache(maxsize=20000)
def gust(a,h):
    angle = abs(degrees(a))
    outward = lift = highlight = 0
    for center,z,span,rise,tilt,reach,fall in SWEEPS:
        d = angle-center
        k = h-z-tilt*d
        if abs(d)>=span or abs(k)>=rise:
            continue
        dist = (abs(d/span)**1.68+abs(k/rise)**1.68)**.595
        if dist>=1:
            continue
        w = (1-dist)**2.04*(1+.57*dist)
        outward += w*reach*(1+.13*cos(.13*z+a))
        lift += w*fall*(1+.13*sin(.17*z+a))
        highlight += w*(.13+.32*sin(k*.075)+.18*sin(k*.42+.025*d))
    return outward,lift,highlight


def cranium(a, h):
    width, forehead, rear, side, lift, spread = skull(h)
    x, c = width*sin(a), cos(a)
    if c < 0:
        y = side+(side-rear)*c
    else:
        y = side+(forehead-side)*c + lift*exp(-abs(x/spread)**MUZZLE_POWER)*c
        orbital = exp(-((abs(x)-EYE_X)/49)**2)
        y += c*orbital*(12*exp(-((h-218)/27)**2)-6*exp(-((h-170)/25)**2))
    dist, rise, _ = gust(a,h)
    return point(x+dist*sin(a), y+dist*c*.72, h+rise)


def fitted(x, h, depth=0):
    p = cranium(asin(x/skull(h)[0]), h)
    p.y += depth*.001
    return p


def ear_texture(tone, a, h, radius):
    wave = .22*(abs(a)*radius)+.085*h
    v = .12*sin(1.83*wave)+.05*sin(3.73*wave)
    return shade(tone,.87+.24*ease(278,363,h)+v)


def bristle(tone, a, h, radius):
    u = abs(a)*radius
    slant = .24*sin(u*.011+.65)+.11
    v = h-u*slant+3.4*sin(.043*u+.022*h)
    d = u+.29*h+4*sin(.042*h)
    flicker = .081*sin(v*.31+.76*cos(.052*u))+.089*sin(.11*v+.028*u)+.06*sin(.185*d+.061*v)
    streak = .091*sin(.28*d+.068*h)+.066*sin(.13*d+1.7*cos(.043*h))+.064*sin(.5*d)
    flicker += (streak-flicker)*ease(148,284,h)*ease(195,66,u)
    dark = .79+.21*ease(6,98,h)-.09*ease(240,415,u)
    return shade(tone,dark+.96*flicker+gust(a,h)[2])


def streaks(panel):
    shade_mid = mix(FUR,SHADE,.43)
    highlight = mix(FUR,LIGHT,.6)
    if SPECIES == 'bear':
        panel(mix(SHADE,INK,.49),[(34,70),(45,59),(58,51),(76,36),(69,46),(89,39),
            (75,51),(58,64),(62,58),(46,69)])
        panel(mix(SHADE,FUR,.42),[(52,83),(68,91),(81,108),(74,104),(87,113),(73,91),(57,80)])
        panel(highlight,[(53,154),(69,153),(81,141),(78,149),(93,136),(72,158),(68,155)])
        panel(shade_mid,[(53,186),(68,173),(95,162),(85,171),(96,169),(76,175)])
    else:
        cream_low = mix(CREAM,SHADE,.31)
        panel(cream_low,[(46,59),(59,61),(71,68),(68,62),(85,72),(81,67),(76,61),(63,55)])
        panel(highlight,[(55,162),(73,167),(90,183),(86,175),(92,177),(74,160)])
        panel(shade_mid,[(62,130),(83,137),(103,158),(94,145),(102,145),(84,134)])
    panel(shade_mid,[(83,215),(102,207),(120,192),(114,201),(130,191),(119,208),(96,216)])
    panel(shade_mid,[(94,87),(115,84),(138,71),(127,81),(136,80),(121,88)])


def markings():
    panels = []
    if SPECIES == 'bear':
        panels.append((SHADE,mirror([(0,117),(13,108),(29,80),(43,88),(53,102),(70,126),
            (89,115),(107,86),(107,49),(85,28),(63,19),(33,9),(0,4)])))
        panels.append((CREAM,mirror([(0,150),(9,143),(16,129),(24,105),(30,83),
            (27,85),(31,77),(29,61),(25,50),(23,39),(15,25),(0,21)])))
    else:
        panels.append((CREAM,mirror([(0,118),(12,107),(22,98),(36,109),(46,126),(61,119),
            (82,104),(89,68),(78,42),(51,23),(23,12),(0,8)])))
        panels.append((mix(LIGHT,FUR,.35),mirror([(0,268),(4,273),(11,260),(6,244),(10,242),
            (4,221),(6,221),(0,190)])))

    for side, _ in SIDES:
        def panel(tone, path):
            panels.append((tone, [(side*a,z) for a,z in path]))

        if SPECIES == 'bear':
            panel(SHADE,[(5,194),(14,228),(32,235),(41,219),(56,187),(43,194),
                (46,181),(39,160),(29,140),(19,130),(11,149)])
            panel(LID,[(12,173),(15,194),(23,198),(40,191),(37,184),(42,182),
                (31,162),(23,150),(14,154)])
            panel(LIGHT,[(13,149),(22,141),(30,144),(38,155),(35,143),(27,133),(19,133)])
            panel(LIGHT,[(34,118),(44,128),(62,147),(50,128),(53,128),(43,116)])
            panel(fur('b17b4d'),[(16,81),(20,88),(23,88),(20,83)])
            panel(LIGHT,[(39,230),(50,218),(54,204),(47,209)])
            brow_path = [(28,207),(46,226),(74,234),(105,236),(136,223),(119,224),
                         (129,215),(103,218),(83,214),(49,204),(34,202)]
            offset = -3*side
        else:
            panel(SHADE,[(9,174),(16,210),(29,216),(42,202),(57,178),(51,181),
                (54,173),(43,160),(33,139),(23,129),(15,138)])
            panel(LID,[(11,161),(17,191),(27,197),(39,192),(43,184),(39,162),
                (31,144),(23,135),(16,140)])
            panel(LIGHT,[(9,140),(20,125),(32,131),(45,147),(44,140),(56,146),
                (48,137),(41,129),(28,117),(19,114)])
            panel(LIGHT,[(42,212),(50,211),(59,190),(49,198)])
            panel(fur('d9a05a'),[(33,94),(39,97),(52,109),(47,100),(40,95)])
            brow_path = [(26,215),(37,232),(61,240),(92,233),(116,216),(96,222),
                         (102,215),(78,220),(59,222),(43,214)]
            offset = -9*side
        brow_curve = []
        for x,z in brow_path:
            z += offset
            brow_curve.append((degrees(asin(x/skull(z)[0])),z))
        panel(INK,brow_curve)
        streaks(panel)
        if SPECIES == 'bear':
            panel(mix(FUR,LIGHT,.61),[(9,232),(14,248),(22,253),(17,246),(21,247),(15,241)])
            panel(mix(FUR,LIGHT,.49),[(14,230),(20,239),(29,241),(22,235)])
        else:
            low = mix(CREAM,SHADE,.57)
            panel(low,[(13.2,76),(14,80),(16.2,79),(15.3,75)])
            panel(low,[(19.4,69),(20.7,74),(22.9,73),(21.5,68)])
            panel(low,[(13.5,62),(14.7,65),(16.2,65),(15,61)])
            panel(mix(FUR,SHADE,.5),[(12,260),(18,270),(24,274),(19,269),(18,266)])
    return panels


def lock(part, tone, tip, path):
    start = len(part.vertices)
    n = 30
    steps = 4
    part.sweep([point(x,y,z) for x,y,z,_,_ in path],
               [(.001*r,.001*d) for _,_,_,r,d in path],
               tone,n,steps,guide=Y,power=.81,twist=.12)
    for i in range(len(part.vertices)-start):
        ring,col = divmod(i,n)
        t = ring/(steps*(len(path)-1))
        w = col*2*pi/n
        blade = .12*cos(5*w+.52)+.19*cos(10*w+.66*t)+.055*sin(3*w+.9*t)
        edge = .75+.24*ease(.03,.41,t)+.08*t+.085*cos(2*w)
        glow = .82*ease(.27,.99,t+.27*cos(6*w+.43*t))
        part.colors[start+i] = shade(mix(tone,tip,glow),edge+blade)


def mane(head):
    if SPECIES == 'bear':
        lock(head,FUR,LIGHT,[(68,-3,265,23,32),(42,4,313,52,38),(-8,-9,338,41,23),(-52,-55,377,1,1)])
        lock(head,FUR,LIGHT,[(61,17,249,27,33),(26,37,296,38,35),(-23,35,327,28,22),(-69,1,347,1,1)])
    else:
        lock(head,FUR,LIGHT,[(-69,18,228,33,27),(-22,36,286,53,43),(28,24,328,43,32),(74,-30,389,1,1)])
        lock(head,FUR,LIGHT,[(-77,50,219,24,24),(-37,63,271,31,31),(27,58,302,26,21),(83,31,350,1,1)])
        lock(head,SHADE,FUR,[(-53,2,248,39,38),(-57,-8,298,41,26),(-39,-47,355,1,1)])


EARS = {
    'bear': [
        (213,115,31,-27,26),(257,140,54,-24,39),(299,152,63,-20,49),
        (341,154,56,-17,43),(369,149,40,-15,31),(381,145,20,-13,17),(384,143,3,-13,3)],
    'squirrel': [
        (224,86,47,-16,39),(274,91,47,-13,47),(323,104,43,-8,38),
        (366,112,39,-6,34),(395,112,30,-5,26),(411,108,16,-8,16),(415,106,2,-9,2)],
}[SPECIES]
EAR_PANELS = {
    'bear': [
        (fur('8e4934'), [(4,261),(37,285),(44,318),(29,346),(3,355),(-25,345),
                         (-40,322),(-36,289)]),
        (fur('69362e'), [(27,284),(25,312),(2,332),(-20,326),(-6,339),(18,334),(33,313),(33,294)]),
        (fur('b26944'), [(-18,285),(-26,307),(-14,294),(-9,308),(-3,289),(10,293),(3,280)])],
    'squirrel': [
        (fur('d37c46'), [(3,264),(36,287),(41,330),(36,371),(2,390),(-33,370),
                         (-40,329),(-31,291)]),
        (fur('9d4528'), [(27,286),(25,319),(15,352),(-3,376),(9,371),(24,346),(34,316)]),
        (fur('f3b866'), [(-20,289),(-25,322),(-8,306),(-8,343),(5,320),(13,326),(6,294),(-6,281)])],
}[SPECIES]


def ear(parts, s, label):
    shape = sections(EARS)
    rings = [h for h,*_ in spline(EARS,3)]
    ear_piece = Piece('Ear · '+label, 'Ear'+label)
    parts.append(ear_piece)

    def surface(a, h):
        x, width, y, depth = shape(h)
        dx = width*sin(a)
        cup = max(0,cos(a))**3*exp(-((h-323)/52)**2)
        return point(s*(x+dx), y+depth*cos(a)-.26*dx-.42*depth*cup, h-.13*dx)

    def coat(a, h):
        return mix(FUR,SHADE,.68*ease(10,50,abs(degrees(a)))+.28*ease(300,390,h))

    def attachment(x, y, z):
        return weights('Head','Ear'+label,ease(1.785,1.864,z))

    shell(ear_piece, surface, rings, (45,12), EAR_PANELS, coat, attachment,
          flip=s<0, texture=ear_texture)
    if SPECIES == 'squirrel':
        ear_piece.sweep([point(s*x,y,z) for x,y,z in
                         [(108,-9,389),(114,-11,404),(122,-18,417),(123,-29,431)]],
                        [.025,.020,.010,.001],FUR,12,3)
        ear_piece.sweep([point(s*x,y,z) for x,y,z in
                         [(120,-11,379),(129,-13,391),(137,-17,402),(142,-28,415)]],
                        [.020,.016,.009,.001],FUR,12,3)


def nose(part):
    h, rx, ry, rz = NOSE
    y = fitted(0,h,3).y*1000

    def taper(p, t, a):
        return point(rx*p.x*(1+.23*p.z), y+ry*p.y, h+rz*p.z)

    def leather(x, y0, z):
        dx = x*1000/rx
        dy = (y0*1000-y)/ry
        dz = ((z-1.550)*1000-h+26*ease(165,0,h))/rz
        tone = mix(fur('1e1920'),fur('554046'),.88*ease(-.38,.93,dz))
        ridge = exp(-((dz-.58+.11*dx)**2/.07+((dx+.09)/.59)**2))
        return mix(tone,fur('90746a'),.44*ridge*ease(.3,.82,dy))

    part.puff((0,0,0),(1,1,1),leather,32,14,.75,warp=taper)
    for side, _ in SIDES:
        def nostril(u, v):
            a = .44+.24*cos(2*pi*u)*v
            b = -.07+.135*sin(2*pi*u)*v+.34*(a-.44)
            d = max(.01,1-abs(a)**(2/.75)-abs(b)**(2/.75))**(.75/2)
            return point(side*rx*a*(1+.23*b),y+ry*d+.55,h+rz*b)

        part.patch(16,3,nostril,fur('14131a'),flip=side<0)


def eye(part, side, label, blink, joy, effort, alarm, dazed, gaze):
    part.joint = 'Lid'+label
    h, rx, rz, rake, lid, slope, iris, lift = {
        'bear': (170,30,22,.095,.53,.155,.65,-.085),
        'squirrel': (168,33,24,.12,.51,.115,.61,-.13),
    }[SPECIES]
    h += lift*side*16
    close = max(blink,dazed*(1 if side<0 else .47))
    width = rx*(1+.09*alarm)
    height = rz*(1-.14*effort+.17*alarm)*(1+.30*alarm)
    lean = rake+.06*effort-.13*alarm
    aperture = lid+lift*side-.08*effort+.52*alarm+.04*joy
    slope += .11*effort
    iris -= .21*alarm
    dx, dz = -.058+side*gaze[0]*.14, -.025+gaze[1]*.085
    gx, gz = dx-.13*side, dz+.135

    def lens(u, v, rim=False, liner=False):
        scale = 1.070 if rim else 1.
        x = side*(EYE_X+width*u*scale)
        arch = sqrt(max(.0001,1-u*u))
        delta = arch-aperture-slope*u
        crop = .5*(delta+sqrt(delta*delta+.016))
        upper = (arch-min(crop,.86*arch))*(1-.2*u*u)
        lower = -arch*(.93-.11*u*u)
        peak = upper-min(.067,.55*upper)
        base = lower+min(.09,-.41*lower)
        if v>peak:
            opening = peak+(upper-peak)*(v-peak)/(arch-peak)
        elif v<base:
            opening = base+(lower-base)*(base-v)/(arch+base)
        else:
            opening = v
        z = h+lean*rz*u+height*opening
        if rim:
            z += (6.1 if v>0 else 2.35)*v
        p = fitted(x,z,1.55+2.7*(1-u*u-v*v)+(.21 if liner else 0))
        if close:
            crease = h+1.7*u*scale+2.0*(1-u*u)
            if rim:
                closed = fitted(x,crease+4.2*v,2.6 if blink else 2.0)
            elif blink and liner:
                closed = fitted(x,crease-.38*v,2.95)
            elif blink:
                closed = fitted(x,crease+.018*v,1.1)
            else:
                closed = fitted(x,crease+.01*v,.16)
            p = p.lerp(closed,close)
        p.z += .0045*joy*(.45-u*scale)
        return p

    iris_x = iris*.87
    iris_z = min(.825,iris_x*width/height)
    rings = [
        (gx,gz,.063,.09,SHINE), (gx,gz,.083,.112,DARK),
        (dx,dz,.64*iris_x,.83*iris_z,DARK),
        (dx,dz,.71*iris_x,.86*iris_z,IRIS), (dx,dz,.9*iris_x,.95*iris_z,IRIS),
        (dx,dz,iris_x,iris_z,DARK), (dx,dz,iris_x+.03,iris_z+.03,WHITE),
        (.5*dx,.5*dz,.5+.5*iris_x,.5+.5*iris_z,WHITE),
        (0,0,.965,.965,WHITE), (0,0,1,1,DARK), (0,0,.994,.994,DARK), (0,0,1,1,DARK)
    ]
    uv = (0.,0.)
    center = part.point(lens(gx,gz),SHINE,None,uv)
    prev = None
    for index, (x0,z0,radius_x,radius_z,tone) in enumerate(rings):
        rim = index == len(rings)-1
        liner = index == len(rings)-2
        row = []
        for j in range(36):
            angle = 2*pi*j/36
            p = lens(x0+radius_x*cos(angle),z0+radius_z*sin(angle),rim,liner)
            color = tone
            if tone == IRIS:
                color = mix(tone,fur('2c1e22'),ease(-1,.44,sin(angle))*.88)
            row.append(part.point(p,color,None,uv))
        if prev is None:
            for j, idx in enumerate(row):
                tri = center,idx,row[(j+1)%len(row)]
                part.faces.append(tri[::-1] if side>0 else tri)
        elif not liner:
            part.bridge(prev,row,flip=side<0)
        prev = row


def smile(part, joy, effort, alarm, dazed):
    part.joint = 'Jaw'
    width0, top0, lean, arch, lip = {
        'bear': (62,49,-2.6,-4.6,9.0),
        'squirrel': (44,50,-1.8,-1.5,7.8),
    }[SPECIES]
    width = width0+4*joy-(width0-23)*alarm-6*effort
    top = top0+2*joy+5*effort+10*alarm+6*dazed
    gap = lip+14*joy+3*effort+23*alarm+6*dazed
    bend = arch+13*joy-8*effort-16*alarm-9*dazed

    def interior(u, v):
        t = 2*u-1
        z = top+bend*t*t+(1+7*dazed)*t-gap*(1-v)*max(.007,1-t*t)**.66
        z += ((lean-1)*t+2.0*abs(t)**.56-2.3*t*t)*(1-alarm)
        return fitted(t*width,z,3.5)

    def philtrum(u, v):
        return fitted((u-.5)*(5.5+3*v), top-2+(NOSE[0]-top)*v,
                      1.5+1.7*sin(pi*u)+1.1*(1-v)**6)

    start = len(part.vertices)
    part.patch(32,7,interior,MOUTH,flip=True)
    part.texcoord[start:] = [(0.,0.)]*(len(part.vertices)-start)
    part.patch(6,12,philtrum,MOUTH,flip=True)
    if SPECIES == 'squirrel':
        for side, _ in SIDES:
            def tooth(u, v):
                t = .013+.205*u
                z = top+bend*t*t+side*t-(13-7*alarm)*(1-v)*(1-.16*u**4)
                z += (lean-1)*side*t*(1-alarm)
                return fitted(side*width*t,z,4.95)

            part.patch(6,5,tooth,WHITE,flip=side>0)


def expression(blink=0, joy=0, effort=0, alarm=0, dazed=0, gaze=(0,0)):
    part = Piece('Expression', 'Head')
    for side, label in SIDES:
        eye(part,side,label,blink,joy,effort,alarm,dazed,gaze)
    smile(part,joy,effort,alarm,dazed)
    return part


def face(parts):
    head = Piece('Portrait · '+SPECIES, 'Head')
    parts.append(head)
    levels = {h for h,*_ in spline(SKULL,4) if h<38 or h>176}
    levels.update(h for _,h,*_ in SWEEPS)
    levels.update(range(39,176,6))
    shell(head, cranium, sorted(levels), (155,3), markings(), lambda a,h: FUR,
          temples, texture=bristle)
    mane(head)
    for side, label in SIDES:
        ear(parts,side,label)
    nose(head)
    parts.append(expressions(expression))
