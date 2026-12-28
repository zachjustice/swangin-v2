from math import sin, cos, pi, acos
from mathutils.bvhtree import BVHTree
from explorer_mesh import (X,Y,Z,V, Piece, paint, shade, mix, ease, weights,
                           spline, spow, SIDES, SHIRT, SILK, LEATHER, BRASS, DENIM,
                           LINEN, BAG, BLANKET, STITCH, MALE, HUNTER, SCOUT, SHOULDER, HIP, IRIS, cut,
                           SPECIES, NECK_FUR, ARM_FUR, PAW_FUR)
from explorer_face import CREAM, FUR, INK
from explorer_paws import paw

COAT = {
    NECK_FUR: (CREAM if SPECIES in ('fox', 'squirrel') else FUR)[:3] + ((NECK_FUR+.5)/16,),
    ARM_FUR: (INK if SPECIES == 'panda' else FUR)[:3] + ((ARM_FUR+.5)/16,),
    PAW_FUR: (FUR if SPECIES in ('bear', 'squirrel') else INK)[:3] + ((PAW_FUR+.5)/16,),
}

TUNIC = paint('966134' if HUNTER else ('384d64' if SCOUT else '6e4357' if IRIS else '3b5543'),SHIRT)
TRIM = paint('756346',LINEN)
FLAX = paint('ad987e',LINEN)
SCARF = paint('934931' if HUNTER else ('5d6567' if SCOUT else '723532' if IRIS else '923a29'),SILK)
TROUSER = paint('423a31',DENIM)
HIDE = paint('623b25',LEATHER)
WORN = paint('805235',LEATHER)
SHAFT = paint('51311f',LEATHER)
DARK = paint('38251f',LEATHER)
IRON = paint('907c60',BRASS)
SOLE = paint('32251f',LEATHER)
CORD = paint('947046',LINEN)
CANVAS = paint('724b33' if HUNTER else ('684730' if SCOUT else '60372b' if IRIS else '815735'),BAG)
WEAVE = paint('816842' if HUNTER else ('6a5447' if SCOUT else '997954' if IRIS else '877457'),BLANKET)
THREAD = paint('98724f',STITCH)
TORSO = cut(.985,1.04,1.235,.972)
WAIST = cut(.985,.938,1.245,.936)
ARM = cut(.972,1.094,1.23,.913)
LEG = cut(1.,.895,1.14,1.041)
SHAFT_WIDTH = cut(1.,.932,1.131,.914)
SASH = cut(paint('514332',LINEN),paint('673027',LINEN),
           paint('3b4045',LINEN),paint('613646',LINEN))


def fit(piece,center,scale,offset=(0,0,0)):
    pivot = V(center)
    target = pivot+V(offset)
    size = V(scale)
    piece.vertices = [tuple(target+(V(p)-pivot)*size) for p in piece.vertices]


def buckle(part,center,width,height,axes=(X,Z),radius=.0034):
    u,v = axes
    n = v.cross(u)
    p = V(center)
    part.loop(p,(width,height),radius,IRON,(u,v),.31,20 if radius>.003 else 16)
    part.sweep([p-v*height,p+v*height],radius*.67,shade(IRON,.73),5)
    part.sweep([p-n*radius,p+n*radius*.8,p+u*width+n*radius*1.36,
                p+u*(width+radius)+n*radius],[radius*.8,radius*.84,radius*.64,radius*.53],IRON,5)


def fasten(strap,front,width):
    def fitting(i):
        p,u,_ = front[i]
        return p,u,(front[i+1][0]-front[i-1][0]).cross(u).normalized()
    p,u,n = fitting(14)
    along = u.cross(n)
    half = .013+.31*width
    bar = p+n*(.0085 if IRIS else .0058)
    hinge = p+n*.0036
    radius = .0026+.048*width
    span = u*(width+.0047)
    strap.loop(bar,(width+.0047,half),radius,IRON,(u,along),.29,20,segments=6)
    strap.sweep([bar-span,hinge-u*width*.74,hinge+u*width*.74,bar+span],
                .0024,shade(IRON,.72),6)
    lip = bar+along*half
    strap.sweep([lip+u*width*d for d in (-.86,-.77,.77,.86)],
                [radius*k for k in (.95,1.24,1.24,.95)],shade(IRON,.88),8)
    strap.sweep([hinge,hinge+n*.007+along*.003,lip+n*.004,lip+n*.003+along*.003],
                [.0029,.0026,.0023,.0018],IRON,7)
    tail = []
    for i,scale,rise in [(7,.36,.005),(8,.82,.0065),(9,.88,.0066),(11,.88,.0067),
                         (12,.88,.0045),(13,.89,.0048)]:
        q,v,w = front[i]
        tail.append((q+w*rise,v*(width*scale),w*.0024,.42))
    for i in range(5):
        a = i*pi/4
        radial = n*cos(a)+along*sin(a)
        tail.append((hinge+radial*.0039,u*(width*.89),radial*.0019,.42))
    strap.loft(tail,10,shade(WORN,.82))
    q,v,w = front[10]
    strap.sweep([q+v*width*a+w*b for a,b in
                 [(-1,-.001),(-1,.007),(-.89,.011),(0,.0115),(.89,.011),(1,.007),(1,-.001)]],
                (.0054,.0024),SHAFT,8,guide=v.cross(w),power=.46)
    for i in (8,17,19,21,23):
        q,v,w = fitting(i)
        q += w*(.0092 if i==8 else .0045)
        strap.loft([(q+w*d,v.cross(w)*r,v*r,1) for d,r in
                    [(0,.0037),(.0007,.0028),(.0001,.0022)]],8,
                   [WORN,shade(HIDE,.58),shade(DARK,.32)])


def drape(guide,first,width,layers):
    frames = []
    lift = []
    for i,(q,normal) in enumerate(guide):
        a,na = guide[max(0,i-1)]
        b,nb = guide[min(len(guide)-1,i+1)]
        t = (b-a).normalized()
        u = (na+2*normal+nb).cross(t).normalized()
        n = t.cross(u)
        p = q.lerp((a+b)*.5,.57) if 0<i<len(guide)-1 else q
        rise = 0
        if first<=i<len(guide)-2:
            turn = ease(1.23,1.19,p.z)
            measured = []
            for d in (-1,-.67,-.33,0,.33,.67,1):
                origin = p+u*(width*d)+n*.04
                gap = -.012
                for layer,depth in layers:
                    distance = layer.ray_cast(origin,-n,.062)[3]
                    if distance is not None:
                        gap = max(gap,.04+depth-distance)
                measured.append((d,gap))
            slope = .5*(measured[-1][1]-measured[0][1])*turn
            u = (u+n*(slope/width)).normalized()
            n = t.cross(u)
            rise = max(0,max(gap-slope*d for d,gap in measured)-.001*turn)
        frames.append((p,u,n))
        lift.append(rise)
    for i,(p,u,n) in enumerate(frames):
        p += n*max(lift[i],.67*max(lift[max(0,i-1):i+2]),.31*max(lift[max(0,i-2):i+3]))
    return frames


def crossbelt(parts,s,surface,chest,spine,layers):
    def bind(x,y,z):
        travel = ease(-.098,-.145,y/(1.17 if SCOUT else 1.))
        if travel==0:
            return spine(x,y,z)
        bend = ease(1.171,1.347,z)
        return {'Waist':(1.-bend)*(1.-travel),'Chest':bend*(1.-travel),'Pack':travel}
    strap = Piece('Crossbelt · '+str(s),bind)
    parts.append(strap)
    start = s*.118*TORSO
    end = -s*.103*WAIST
    hem = cut(1.181,1.199,1.186,1.188) if s>0 else 1.198
    width = cut(.018,.023,.026,.014) if s>0 else (.017 if SCOUT else .013)
    guide = [(V((x,y,z)),normal) for x,y,z,normal in [
             (.056*s,-.182,1.334,-Y),(.087*s,-.122,1.406,-Y),
             (start,-.073,1.459,Z-Y),(start,-.034,1.49,Z),
             (start,.011,1.495,Z),(start,.04,1.485,Z+Y)]]
    first = len(guide)
    down = V((end-start,0,hem-1.459)).normalized()
    side = Y.cross(down)*width
    for i in range(29):
        t = i/28
        x,z = start+(end-start)*t,1.459+(hem-1.459)*t
        p = chest(x,z,0)
        a,b = [chest(x+side.x*d,z+side.z*d,0) for d in (-1,1)]
        p.y = max(p.y,.5*(a.y+b.y))+.0054
        guide.append((p,down.cross(b-a).normalized()))
    for x,y,h in [(.117,.043,-.010),(.123,.03,-.015),(.128,.015,-.018),
                  (.131,0,-.020),(.130,-.017,-.021),(.126,-.033,-.020),
                  (.119,-.049,-.018),(.099,-.079,-.007),(.078,-.105,.013)]:
        radial = V((-x*s*WAIST,y,0)).normalized()
        p = surface.ray_cast(radial*.31+Z*(hem+h),-radial)[0]
        guide.append((p+radial*.0035,radial))
    guide.extend([(V((-.064*s*WAIST,-.116*cut(1.,1.,1.16,1.),1.232)),-Y),
                  (V((-.069*s*WAIST,-.153*cut(1.,1.,1.19,1.),1.265)),-Y)])
    dye = mix(HIDE,WORN,.48) if s>0 else shade(HIDE,.84)
    profile = [(1,-.002,.47),(1,.0015,.7),(.92,.0034,1.29),(.76,.0038,.93),
               (0,.004,1.),(-.76,.0038,.93),(-.92,.0034,1.29),(-1,.0015,.7),
               (-1,-.002,.47),(-.86,-.0035,.46),(.86,-.0035,.46)]
    frames = drape(guide,first,width,layers)
    prev = None
    length = 0
    for i,(p,u,n) in enumerate(frames):
        if i:
            length += (p-frames[i-1][0]).length
        row = [strap.point(p+u*(x*width)+n*h,shade(dye,k+.091*sin(i*1.37+3*x)),None,(x*width,length))
               for x,h,k in profile]
        if prev:
            strap.bridge(prev,row)
        prev = row
    front = frames[first:first+31]
    for d in (-1,1):
        for i,((p,u,n),(q,v,w)) in enumerate(zip(front,front[1:])):
            if i==0 or s>0 and 9<=i<14:
                continue
            a = p+u*(width-.0037)*d+n*.00435
            b = q+v*(width-.0037)*d+w*.00435
            count = max(1,round((b-a).length/.0076))
            for j in range(count):
                stitch = shade(THREAD,.85+.13*sin(i*3+j+d))
                points = [a.lerp(b,(j+f)/count)+u*r for f,r in
                          [(.1,.00083),(.2,-.00083),(.88,-.00083),(.78,.00083)]]
                strap.faces.append(tuple(strap.point(pt,stitch,None) for pt in points))
    if s>0:
        fasten(strap,front,width)
    else:
        layers.append((BVHTree.FromPolygons(strap.vertices,strap.faces),.0075))


def upper(parts):
    def spine(x,y,z):
        return weights('Waist','Chest',ease(1.171,1.347,z))
    cloth = Piece('Ranger tunic · Waxed linen',spine)
    parts.append(cloth)
    def crease(p,t,a):
        lower = ease(1.313,1.115,p.z)
        d = (.003*sin(11*a+5*t)+.003*cos(8*a-6*t))*(.21+.79*lower)
        d += .0032*cos(2*a+138*p.z)*lower
        d += .002*cos(3*a-9*t)
        if not MALE:
            d -= .010*ease(.29,0,abs(a-pi/2))*ease(.11,0,abs(p.z-1.34))
        if HUNTER:
            p.y -= .025*ease(1.412,1.464,p.z)*ease(.0,.048,p.y)*ease(-.016,-.072,p.x)
            p.y -= .009*ease(1.183,1.147,p.z)*ease(.0,.047,p.y)
        width = WAIST+(TORSO-WAIST)*ease(1.133,1.37,p.z)
        depth = cut(.994,1.01,1.173,.986)
        d += .0054*cos(3*a+82*p.z)*ease(1.301,1.145,p.z)
        return V(((p.x+d*cos(a))*width,p.y*depth+d*sin(a),
                  p.z+.006*sin(3*a+8*t)+.002*sin(7*a+11*t)))
    cloth.stack([(1.067,.133,.091),(1.093,.127,.093),(1.122,.122,.09),
                 (1.146,.13,.102),(1.167,.128,.100),(1.181,.119,.091),
                 (1.203,.125,.096),(1.225,.122,.095),(1.262,.128,.098),
                 (1.29,.142,.111,.010),(1.337,.158,.119,.016),
                 (1.371,.164,.116,.013),(1.411,.171,.103,.004),
                 (1.442,.177,.088,0),(1.467,.17,.077,-.005),
                 (1.484,.146,.066,0),(1.504,.058,.052)],
                TUNIC,32,steps=2,warp=crease)
    surface = BVHTree.FromPolygons(cloth.vertices,cloth.faces)
    def chest(x,z,depth=.003):
        p = surface.ray_cast(V((x,.29,z)),-Y)[0]
        if p is None:
            raise ValueError('Harness missed tunic at '+str((x,z)))
        return p+Y*depth
    for s,_ in SIDES:
        path = [(s*x*TORSO,z) for x,z in [(.071,1.112),(.066,1.178),
                (.056,1.218),(.071,1.309),(.112,1.393),(.115,1.445)]]
        points = [chest(x,z) for x,z in spline(path,5)]
        cloth.sweep(points,.0045,shade(TUNIC,.57),5)
        cloth.sweep([p+Y*.004 for p in points],.0019,TRIM,5)
    def neck_bind(x,y,z):
        return weights('Chest','Neck',ease(1.472,1.570,z))
    neck = cut(.056,.060,.068,.053)
    cloth.stack([(1.447,.141,.072,0),(1.484,.109,.068,0),(1.51,.073,.059,-.004),
                 (1.535,neck,.054,0),(1.573,neck,.056,.003),
                 (1.613,neck*1.05,.053,-.002),(1.645,neck*.96,.04,-.006)],
                lambda x,y,z:shade(COAT[NECK_FUR],.69+.18*ease(1.577,1.514,z)),
                20,neck_bind)
    def collar(p,t,a):
        h = p.z-.011*max(0,sin(a))**4-.034*ease(.32,0,abs(a-pi/2))
        if HUNTER:
            h -= .016*max(0,sin(a))
        return V((p.x*(1.16 if MALE else 1),p.y*(1.106 if MALE else 1.),
                  h+.004*cos(6*a)+.003*sin(3*a+1.7)))
    cloth.stack([(1.457,.100,.107),(1.499,.082,.083),(1.524,.074,.065),
                 (1.529,.078,.071),(1.532,.079,.071),(1.533,.07,.062)],
                [shade(FLAX,.42),shade(FLAX,.54),FLAX,shade(FLAX,.70),FLAX,
                 shade(FLAX,.53)],36,'Chest',warp=collar,caps=False)
    if IRIS:
        for z in (1.17,1.208,1.32,1.36):
            pts = [chest(x,z+.01*sin(37*x),.004) for x in (-.043,-.012,.021,.044)]
            cloth.sweep(pts,(.006,.003),SASH,7,3,guide=Z)
            cloth.puff(chest(.028,z+.003,.009),(.007,.006,.013),IRON,9,4,.63)
    layers = [(BVHTree.FromPolygons(cloth.vertices,cloth.faces),.005 if IRIS else .004)]
    for s,_ in SIDES:
        if s>0 or not (HUNTER or IRIS):
            crossbelt(parts,s,surface,chest,spine,layers)


def skirts(parts):
    front_vent = SCOUT or HUNTER or IRIS
    for s,lab in SIDES:
        def bind(x,y,z):
            if z>1.022:
                return weights('Hip','Waist',ease(1.021,1.068,z))
            front = ease(-.11,.02,y)
            rear = .34+.57*ease(.917,.718,z)
            reach = ease(1.012,.849,z)*(rear+(1.-rear)*front)
            if front_vent:
                reach *= 1.-.84*ease(.074,.001,abs(x))*ease(.05,.11,y)
            return weights('Hip','Thigh'+lab,reach)
        flaps = Piece('Tunic · Riding vent '+lab,bind)
        parts.append(flaps)
        def surface(u,v,expand=0):
            a = -.5*pi+pi*u
            hem = (.824+.138*abs(u-.26) if u<.5 else .819+.19*abs(u-.73))
            hem += .041*ease(.22,.15,u)+.047*ease(.78,.87,u)+.011*s
            if HUNTER:
                hem = .875+.078*s-.090*sin(u*pi)**2+.056*abs(u-.81)
            elif SCOUT:
                hem = .748+.21*abs(u-.52)+.039*s+.045*cos(6*pi*u)
            elif IRIS:
                hem = .925-.158*sin(pi*u)**2+.063*sin(2*pi*u+.37)*s
            hem += .009*cos(u*pi*4+s)+.007*sin(u*pi*9-.4*s)
            vent = 1.004 if SCOUT else 1.012
            opening = ease(.19,.068,u) if SCOUT else ease(.17,.040,u)
            if front_vent:
                opening += .92*ease(.81,.99,u)
            hem += (vent-hem)*opening
            h = 1.113-(1.113-hem)*v
            b = ease(1.110,.922,h)
            rx = .132*WAIST+(cut(.181,.167,.218,.196)-.132*WAIST)*b+.013*v
            depth = cut(1.,.963,1.09+.105*ease(1.087,1.011,h),1.063)
            ry = (.100+.035*b+.014*v)*depth
            if front_vent:
                ry -= .012*ease(.74,.88,u)*ease(1.01,.852,h)
            drape = v*(.004*sin(8*a+.5)+.003*sin(5*a-.9)+expand)
            drape -= .009*ease(1.026,1.076,h)
            return V((s*(rx+drape)*cos(a)+s*.003*v,
                      (ry+drape)*sin(a)-.006*b,h))
        if SCOUT or IRIS:
            def lining(u,v):
                p = surface(u,.26+.74*v,-.013)
                p.z -= (.054+.024*cos(7*u+s*1.52))*v*ease(.119,.20,u)
                p.z += .045*v*ease(.79,1.,u)
                return p
            facing = shade(FLAX,.40) if SCOUT else shade(SASH,.71)
            flaps.patch(24,7,lining,facing,flip=s>0)
            flaps.patch(24,3,lambda u,v:lining(u,.59+.41*v)-Z*.001,
                        shade(facing,.58),flip=s<0)
            flaps.sweep([lining(i/24,1) for i in range(25)],.0023,shade(TRIM,.74),5)
        flaps.patch(27,12,surface,lambda u,v:shade(TUNIC,.92+.074*sin(u*19)-.19*ease(.95,1,v)),flip=s>0)
        flaps.patch(27,4,lambda u,v:surface(u,.48+.52*v,-.002),
                    shade(TUNIC,.48),flip=s<0)
        flaps.sweep([surface(i/27,1) for i in range(28)],.0034,shade(TRIM,.83),6)
        flaps.sweep([surface(i/27,.947,.002) for i in range(28)],.0018,THREAD,5)
        for u in [0,.169,.818,1]:
            flaps.sweep([surface(u,i/12) for i in range(13)],.0026,TRIM,6)


def belt(parts):
    belt = Piece('Natural hide · Girdle','Waist')
    parts.append(belt)
    tilt = cut(.014,-.019,.021,-.03)/.14
    def tip(p,t,a):
        return V((p.x*WAIST,p.y*cut(1.,.982,1.149,1.)-.003,
                  p.z-tilt*p.x))
    def hide(p,t,a):
        if HUNTER or IRIS:
            p.x *= 1.077
            p.y *= 1.138
        return tip(p,t,a)
    belt.stack([(1.069,.137,.101),(1.071,.145,.108),(1.076,.146,.109),
                (1.120,.142,.106),(1.125,.141,.105),(1.127,.132,.097)],
               [DARK,WORN,HIDE,shade(HIDE,.85),WORN,DARK],36,power=.81,warp=hide)
    def edge(a,z):
        k = (z-1.076)/.044
        return hide(V(((.146-.004*k)*spow(cos(a),.81),(.109-.003*k)*spow(sin(a),.81),z)),0,a)
    for z in (1.079,1.117):
        belt.sweep([edge(2*pi*j/36,z) for j in range(37)],.0013,shade(THREAD,.85),5)
    if HUNTER or IRIS:
        def wrap(p,t,a):
            p.z += .007*sin(3*a+4*t)+.014*sin(a+.72)
            if HUNTER:
                p.y += .018*ease(1.117,1.151,p.z)*sin(a)
                p.x *= 1.+.07*ease(1.11,1.148,p.z)
            return tip(p,t,a)
        belt.stack([(1.042,.136,.106),(1.055,.155,.115),(1.066,.146,.107),
                    (1.103,.142,.099),(1.129,.138,.104),(1.152,.14,.108),
                    (1.165,.122,.098)],SASH,30,warp=wrap,steps=2,power=.8)
    def front(x):
        a = acos(spow(x/.144,1/.81))
        p = edge(a,1.098)
        u = (edge(a-.015,1.098)-edge(a+.015,1.098)).normalized()
        n = Z.cross(u).normalized()
        return p,u,u.cross(n),n
    flap = []
    for x,h,w in [(-.105,.002,.007),(-.097,.003,.016),(-.085,.003,.021),
                  (-.067,.004,.022),(-.049,.004,.022),(-.029,.005,.022),
                  (-.014,.004,.022),(.008,.003,.022),(.046,.001,.022)]:
        p,u,v,n = front(x)
        flap.append((p+n*h,n*.0038,v*w,.38))
    belt.loft(flap,10,shade(WORN,.76))
    for x in (-.091,-.074,-.057):
        p,u,v,n = front(x)
        belt.puff(p+n*.0075,(.0028,.001,.0028),shade(DARK,.46),8,3,axes=(u,n,v))
    p,u,v,n = front(-.008)
    buckle(belt,p+n*.009,.034*WAIST,.026,(-u,-v),.0044)
    for s,_ in SIDES:
        p,u,v,n = front(.066 if s>0 else -.065)
        belt.sweep([p+v*h+n*d for h,d in [(-.030,-.005),(-.030,.007),(-.025,.011),
                                         (.024,.010),(.029,.006),(.029,-.005)]],
                   (.007,.0033),WORN,8,guide=u,power=.49)
    purse = Piece('Kit · Map case','Purse')
    parts.append(purse)
    def attachment(x,y,z):
        return weights('Waist','Purse',ease(1.102,1.046,z))
    for d in (-1,1):
        hook = [(.098-d*.017,.064+d*.022,1.102),
                (.110-d*.020,.069+d*.024,1.118),
                (.126-d*.023,.083+d*.027,1.105),
                (.131-d*.025,.085+d*.026,1.081),
                (.145-d*.031,.087+d*.021,1.045)]
        purse.sweep(hook,(.016,.006),SHAFT,8,3,attachment,V((.62,-.78,0)),.54)
        purse.puff((.134-d*.021,.088+d*.028,1.098),(.005,.005,.005),IRON,7,4,skin=attachment)
    body = len(purse.vertices)
    p = V((.154,.114,1.016))
    purse.puff(p,(.063,.042,.073),SHAFT,14,8,.42)
    purse.puff(p+Y*.019,(.061,.034,.071),HIDE,14,7,.44)
    purse.puff(p+Y*.037+Z*.034,(.064,.024,.037),WORN,13,7,.51)
    purse.loop(p+Y*.050,(.057,.065),.002,shade(THREAD,.85),power=.42,n=18)
    purse.sweep([p+Y*.058+Z*.042,p+Y*.063-Z*.003,p+Y*.054-Z*.051],
                (.011,.004),SHAFT,7,3,guide=X,power=.44)
    buckle(purse,p+Y*.069,.015,.014,(-Z,X),.0021)
    for z in (-.025,-.038):
        purse.puff(p+Y*(.068+z*.22)+Z*z,(.002,.0016,.002),DARK,7,3)
    u = V((cos(.42),-sin(.42),0))
    for i in range(body,len(purse.vertices)):
        x,y,z = V(purse.vertices[i])-p
        purse.vertices[i] = tuple(p+u*(.91*x)+Z.cross(u)*(.89*y)+Z*(.91*z))

    def sling(gear,start,end):
        u = V((.55,.835,0))
        def anchor(x,y,z):
            return weights('Waist','Coil',ease(start.x,end.x,x))
        for s,_ in SIDES:
            loop = [start,start+V((-.015,.006,.016)),
                    start.lerp(end,.68)+Z*.022,end+Z*.009,end-Z*.019]
            gear.sweep([q+u*s*.019 for q in loop],(.011,.005),SHAFT,7,2,anchor,u,.53)
    if HUNTER:
        parts.remove(purse)
        flask = Piece('Flask · Hammered pewter','Coil')
        parts.append(flask)
        p = V((-.158,.071,1.012))
        sling(flask,V((-.108,.054,1.098)),V((-.15,.052,1.081)))
        flask.puff(p,(.052,.059,.091),DARK,14,8,.78)
        flask.puff(p+Y*.01,(.048,.062,.084),paint('877f6e',BRASS),14,8,.75)
        flask.stack([(1.076,.021,.022),(1.104,.022,.021),
                     (1.11,.027,.026),(1.12,.025,.026)],
                    SHAFT,12,x=p.x,y=p.y)
        for a in (-1.,1.):
            flask.sweep([(-.109,.051,1.095),p+X*(.05*a)+Z*.061,p+X*.055*a,
                         p+X*.04*a-Z*.075,p-Z*.089],(.015,.006),WORN,8,3,guide=Y)
        flask.sweep([p+Y*.075+Z*z for z in (-.046,.011,.056)],
                    (.017,.007),WORN,7,2,guide=X)
        return
    if SCOUT:
        fit(purse,(.125,.061,1.087),(1.23,1.17,1.28),(.021,.015,-.022))
        box = Piece('Kit · Tool roll','Coil')
        parts.append(box)
        p = V((-.195,.054,1.038))
        sling(box,V((-.141,.071,1.104)),V((-.187,.061,1.092)))
        box.puff(p,(.043,.065,.071),SHAFT,13,8,.46)
        box.puff(p+Y*.011+Z*.042,(.048,.072,.031),WORN,13,7,.48)
        for s in (-1,1):
            box.sweep([p+X*s*.023+Y*.065-Z*.06,p+X*s*.023+Y*.078+Z*.04,
                       p+X*s*.023+Y*.015+Z*.072,p+X*s*.023-Y*.056+Z*.047],
                      (.009,.005),DARK,8,3,guide=X)
        return
    if IRIS:
        fit(purse,(.115,.083,1.105),(.76,.81,.75),(-.005,.004,0))
    coil(parts)


def coil(parts):
    rope = Piece('Coiled line · Whipped end','Coil')
    parts.append(rope)
    u = V((.78,.626,0))
    n = Z.cross(u)
    p = V((-.148,.089,1.022))
    turns = 2 if IRIS else 3
    path = []
    for j in range(36*turns+1):
        t = j/36
        a = 2*pi*t
        drop = (1-cos(a))*(.082-.008*cos(2.37*t))
        lateral = (.041+.004*cos(1.94*t))*sin(a)+.105*drop*cos(2.66*t)
        path.append(p+n*(.014*t)+Z*(.075-drop)+u*lateral)
    tip = path[-1]+n*.005
    path.extend([tip+u*.011-Z*.007,tip+u*.013-Z*.024,tip-u*.007-Z*.071,
                 tip-u*.015-Z*.105,tip-u*.023-Z*.120,tip-u*.026-Z*.125])
    path = [q+V((-.035,.13,0))*(1.106-q.z) for q in path]
    rope.sweep(path,.0073,CORD,8,guide=n)
    for i,(point,color) in enumerate(zip(rope.vertices,rope.colors)):
        j,k = divmod(i,8)
        ply = cos(.75*pi*k+2.16*j)
        rope.colors[i] = shade(color,.81+.23*ply)
        rope.vertices[i] = tuple(path[j].lerp(V(point),1+.059*ply))
    axis = (path[-1]-path[-3]).normalized()
    rope.sweep([path[-1]+axis*d for d in (-.020,-.018,-.016,-.008,-.006,-.004)],
               [.007,.0088,.0084,.0084,.0088,.007],
               [SHAFT,WORN,HIDE,HIDE,WORN,SHAFT],8)
    for sign in (-1,1):
        route = [V(p)+sign*.014*u for p in
                 [(-.084,.065,1.113),(-.121,.079,1.118),(-.155,.099,1.116),
                  (-.177,.110,1.104),(-.172,.105,1.078),(-.155,.098,1.076)]]
        rope.sweep(route,(.012,.006),SHAFT,8,2,
                   lambda x,y,z:weights('Waist','Coil',ease(.094,.151,-x)),u,.62)
    if IRIS:
        fit(rope,(-.13,.034,1.11),(.86,.82,.78),(-.003,.012,.005))


def scarf(parts):
    collar = Piece('Scarf · Handwoven madder','Chest')
    parts.append(collar)
    collar.stack([(1.454,.1,.083),(1.467,.121,.104),(1.497,.134,.113),
                  (1.521,.116,.092),(1.528,.068,.069)],
                 shade(SCARF,.56),20,warp=lambda p,t,a:
                 V((p.x*TORSO,p.y-.023,p.z-.041*max(sin(a),0)**2)))
    for i in range(4 if SCOUT else 3):
        def fold(p,t,a):
            d = .006*sin(5*a+3*t)+.002*sin(9*a+t)
            p.x = (p.x+d*cos(a))*TORSO*cut(1.,1.021,1.077,.932)
            p.y += .004*sin(a*5+.5)
            p.z += (.012-.029*i)*sin(a)*.6-.043*max(0,sin(a))**3
            p.y *= cut(.995,1.046,1.18,.971)
            if HUNTER:
                p.z += .031*cos(a+.39)-.031*max(sin(a),0)**2
                p.y += .041*max(sin(a),0)**2
                p.z += .026*max(0.,-cos(a))
            if SCOUT:
                p.z -= .037*max(sin(a),0)**2
            if IRIS:
                p.z += .004*i-.019*cos(a+.43)
            p.z += (.021*cos(a+.89*i)+.008*sin(a*2-.76*i)+.002*cos(a*9+3*t))
            return p
        base = 1.467+.018*i
        profile = [(base-.019,.104,.094),(base-.009,.154,.120),
                   (base+.009,.161,.126),(base+.022,.141,.109),
                   (base+.033,.088,.084)]
        collar.stack(profile,shade(SCARF,1-.115*i),28,'Chest',steps=2,warp=fold)
    rim = []
    base = 1.467+.018*i
    for k in range(29):
        a = pi*(.023+.96*k/28)
        p = V((.161*cos(a),.126*sin(a),base+.009))
        rim.append(fold(p,.52,a))
    collar.sweep(rim,.0028,shade(SCARF,.56),6,2)
    def flutter(x,y,z):
        span = -x
        if span<.246:
            return weights('Silk','Frill',ease(.169,.246,span))
        return weights('Frill','Hem',ease(.27,.414,span))
    def crease(p,t,a):
        p.y += .009*sin(3*a+12*t)+.006*cos(7*a-6*t)
        p.x -= (.029*cos(a)+.017*sin(a*4.2)+.008*sin(a*10))*t**5
        return p
    points = [(-.112,-.066,1.498),(-.175,-.09,1.463),
              (-.241,-.156,1.425),(-.298,-.197,1.351),
              (-.374,-.246,1.313),(-.437,-.308,1.268),
              (-.489,-.340,1.178),(-.536,-.364,1.141)]
    radii = [(.027,.011),(.049,.012),(.064,.012),(.061,.012),
             (.059,.011),(.046,.008),(.031,.005),(.019,.003)]
    trail = Piece('Scarf · Torn edge','Silk')
    parts.append(trail)
    trail.sweep(points,radii,SCARF,18,4,flutter,Z,.53,crease,.59)
    for i in range(5):
        w = [.003,.004,.010,.006,.0028][i]
        d = [-.014,-.012,.002,.013,.019][i]
        trail.sweep([(-.356,-.232,1.328+d),(-.42,-.301,1.279+d),
                     (-.477,-.337,1.195+d),(-.532,-.37,1.146+d),
                     (-.555-.008*i,-.396-.013*sin(i*3),1.098+.018*sin(i*4)+.011*i)],
                    [(w,.002),(w,.003),(w*.81,.002),(w*.38,.001),(.0004,.0003)],
                    shade(SCARF,.77+.09*i),5,2,flutter,Z)
    if SCOUT:
        fit(trail,(-.112,-.066,1.498),(.73,.89,.76))
    elif HUNTER:
        fit(trail,(-.112,-.066,1.498),(.85,1.21,1.11))
    elif IRIS:
        fit(trail,(-.112,-.066,1.498),(.91,1.22,.71))


def pack(parts):
    bag = Piece('Trail bag · Weathered flap','Pack')
    parts.append(bag)
    bag.puff((0,-.168,1.318),(.124,.076,.115),SHAFT,16,7,.37)
    bag.puff((0,-.192,1.322),(.121,.073,.11),CANVAS,16,7,.40)
    bag.puff((0,-.234,1.307),(.111,.047,.092),shade(CANVAS,.81),18,8,.40)
    surface = BVHTree.FromPolygons(bag.vertices,bag.faces)
    def cover(x,z,depth):
        return surface.ray_cast(V((x,-.4,z)),Y)[0]-Y*depth
    for w,h,r,dye in [(.106,.085,.0044,SHAFT),(.100,.078,.0015,THREAD)]:
        points = [cover(w*spow(cos(a),.38),1.307+h*spow(sin(a),.38),r*.24)
                  for a in [pi*j/16 for j in range(33)]]
        bag.sweep(points,r,dye,5)
    def diagonal(p,t,a):
        if IRIS:
            p.z += .34*p.x*ease(1.444,1.324,p.z)
        return p
    bag.puff((0,-.242,1.379),(.118,.052,.066),HIDE,22,9,.53,warp=diagonal)
    surface = BVHTree.FromPolygons(bag.vertices,bag.faces)
    for h,r,dye in [(0,.0039,shade(WORN,.84)),(.009,.0015,THREAD)]:
        seam = []
        for x,z in spline([(-.109,1.401),(-.103,1.363),(-.082,1.341),(-.046,1.327),
                           (0,1.324),(.046,1.327),(.082,1.341),(.103,1.363),(.109,1.401)],4):
            p = diagonal(V((x*(1.-h*9),0,z+h)),0,0)
            seam.append(cover(p.x,p.z,.0007))
        bag.sweep(seam,r,dye,5)
    for x in ([-.051,.051] if HUNTER else [0]):
        tab = [(1.391,.002,.012),(1.383,.004,.016),(1.351,.005,.016),
               (1.329,.006,.016),(1.317,.011,.016),(1.301,.011,.016),
               (1.283,.006,.016),(1.266,.005,.016),(1.253,.004,.015),(1.246,.002,.008)]
        bag.sweep([cover(x,z,d) for z,d,w in tab],[(w,.004) for z,d,w in tab],
                  WORN,10,guide=X,power=.48)
        buckle(bag,cover(x,1.317,.016),.019,.020,(-Z,-X),.0036)
        for z,d,w in (tab[6],tab[7]):
            bag.puff(cover(x,z,d+.004),(.003,.001,.003),shade(DARK,.46),8,3)
        bag.puff(cover(x,1.38,.008),(.0043,.002,.0043),IRON,9,4)
    for s,_ in SIDES:
        bag.puff((s*.112,-.188,1.301),(.026,.068,.081),HIDE,11,7,.52)
        bag.sweep([(s*.121,-.195,1.386),(s*.14,-.193,1.31),(s*.13,-.195,1.228)],
                  (.015,.005),WORN,7,2,guide=Y,power=.53)
    if SCOUT:
        fit(bag,(0,-.124,1.37),(1.25,1.07,1.14),(0,-.014,-.045))
    elif HUNTER:
        fit(bag,(0,-.123,1.422),(.9,.91,.782),(0,0,-.023))
    elif IRIS:
        fit(bag,(0,-.114,1.377),(.894,.801,.983),(-.033,0,.009))
    roll = Piece('Trail bag · Rolled blanket','Pack')
    parts.append(roll)
    center = V((0,-.196,1.161))
    outer = .154 if MALE else .138
    sections = [(center+X*x*outer,Y*r,Z*r,1) for x,r in
                [(-1,.050),(-.94,.060),(-.75,.059),(-.54,.055),
                 (-.35,.058),(0,.061),(.36,.060),(.54,.055),(.75,.060),(.94,.059),(1,.051)]]
    roll.loft(sections,22,lambda x,y,z:shade(WEAVE,.98+.14*sin(x*82)+.11*sin(z*73)))
    for s,_ in SIDES:
        p = center+X*s*outer
        roll.puff(p,(.003,.051,.051),shade(WEAVE,.51),16,6)
        path = []
        for j in range(48):
            a = .294*j
            path.append(p+X*s*.004+(Z*cos(a)+Y*sin(a))*(.004+.00347*a))
        roll.sweep(path,.008,WEAVE,6)
        x = s*.074
        roll.loop(center+X*x,(.057,.057),.0061,SHAFT,(Y,Z),1,22)
        roll.sweep([(x,-.237,1.22),(x,-.258,1.163),(x,-.239,1.117),
                  (x,-.187,1.104),(x,-.149,1.129),(x,-.133,1.212)],
                  (.012,.0048),WORN,8,2,guide=X,power=.54)
    if SCOUT:
        fit(roll,center,(1.22,1.14,1.13),(0,-.022,.263))
        for s in (-1.,1.):
            roll.sweep([(s*.09,-.313,1.313),(s*.09,-.279,1.416),
                        (s*.09,-.257,1.478),(s*.09,-.193,1.495),
                        (s*.09,-.15,1.421)],(.013,.005),WORN,8,3,guide=X)
    elif HUNTER:
        fit(roll,center,(.921,.725,.729),(0,.017,.048))
    elif IRIS:
        for i,p in enumerate(roll.vertices):
            d = V(p)-center
            roll.vertices[i] = tuple(V((-.147,-.161,1.302))+V((-.66*d.z,d.y*.74,.78*d.x)))


def upper_limbs(parts,s,lab):
    x = s*SHOULDER
    arm,elbow = 'Arm'+lab,'Elbow'+lab
    skin = Piece('Foreleg · '+lab,arm)
    parts.append(skin)
    def bind(x,y,z):
        return weights(arm,elbow,ease(1.214,1.113,z))
    def muscle(p,t,a):
        top = cut(1.195,1.33,1.181,1.217)
        hide = ease(top,top+.072,p.z)
        scale = ARM*(1.-.53*hide)
        if IRIS:
            scale *= 1.-.095*ease(1.135,1.092,p.z)
        fore = ease(1.168,.974,p.z)
        biceps = ease(1.198,1.296,p.z)*ease(1.422,1.316,p.z)
        p.x = x+(p.x-x)*scale+.0025*s*sin(pi*t)+s*.004*biceps
        p.y = p.y*scale+.004*cos(pi*t*2)-.005*fore+.013*biceps*max(sin(a),0)*(1.-hide)
        return p
    def foreleg(u,y,z):
        a = (u-x)*s
        cuff = ease(1.117,1.064,z+.15*y)
        sleeve = ease(1.327 if HUNTER else 1.21,1.409 if HUNTER else 1.296,z)
        ridge = ease(-.028,.035,a-.44*y)
        return shade(COAT[ARM_FUR],(.78+.21*ridge)*(1.-.31*cuff-.35*sleeve))
    skin.stack([(.888,.015,.015),(.919,.022,.023),(.965,.030,.032),
               (1.014,.036,.038),(1.078,.044,.047),(1.108,.047,.050),
               (1.147,.046,.046),(1.168,.045,.045),(1.191,.046,.048),
               (1.258,.049,.053),(1.321,.049,.055),(1.373,.049,.057),
               (1.422,.058,.058),(1.456,.052,.053)],
               foreleg,16,bind,x=x,warp=muscle)

    sleeve = Piece('Sleeve · '+lab,arm)
    parts.append(sleeve)
    gusset = [(.42,1.431,.061,.065),(.64,1.435,.063,.059),
              (.80,1.441,.060,.056),(.92,1.451,.055,.046),
              (1.,1.464,.052,.036),(1.10,1.467,.037,.031)]
    if SCOUT:
        gusset = [(t,z-.015*ease(.58,.94,t),w,h) for t,z,w,h in gusset]
    sleeve.loft([((x*t,0,h-.011*ease(.62,.91,t)*HUNTER),Y*width,Z*height*s,.89)
                 for t,h,width,height in gusset],16,
                shade(TUNIC,.76),lambda u,v,w:
                weights('Chest','Clavicle'+lab,ease(.44,.97,abs(u/x))))
    def folds(p,t,a):
        scale = ARM*cut(.97,1.,1.03,.91)
        d = .002*sin(5*a+3*t)+.002*sin(8*a-6*t)
        return V((x+(p.x-x+d*cos(a))*scale,(p.y+d*sin(a))*scale,
                  p.z+.007*sin(a*2+2*t)+.003*sin(7*a+t)))
    linen = Piece('Cuff · '+lab,arm)
    parts.append(linen)
    linen.stack([(1.216,.055,.060),(1.256,.060,.069),(1.269,.065,.073),
                  (1.293,.054,.065),(1.306,.060,.069),(1.339,.058,.067),
                  (1.359,.056,.058),(1.381,.041,.044),(1.398,.026,.028)],
                 FLAX,20,x=x,warp=folds,steps=2)
    linen.stack([(1.212,.050,.057),(1.215,.065,.068),(1.229,.068,.072),
                  (1.245,.065,.068),(1.254,.069,.073),(1.266,.067,.072),
                  (1.271,.06,.063)],
                 [shade(FLAX,.49),shade(FLAX,.78),FLAX,shade(FLAX,.66),FLAX,
                  shade(FLAX,.91),shade(FLAX,.55)],20,x=x,warp=folds)
    if HUNTER:
        parts.remove(linen)
        if s<0:
            for h in (1.251,1.273):
                sleeve.stack([(h-.009,.055,.068),(h-.006,.059,.071),
                              (h+.006,.059,.071),(h+.009,.054,.068)],
                             WORN,18,x=x,y=.009)
    elif IRIS:
        fit(linen,(x,0,1.345),(1.14,1.14,.812))
        linen.colors = [mix(c,SASH,.51) for c in linen.colors]
    elif SCOUT:
        fit(linen,(x,0,1.37),(1.,1.,1.107))
    first = cut(1.348,1.321,1.306,1.332)+(.022*s if IRIS else 0)
    if not HUNTER:
        for i,(u,v,h) in enumerate(linen.vertices):
            r = 1.-.50*ease(first-.023,first+.047,h)
            linen.vertices[i] = (x+(u-x)*r,v*r,h)
    def wing(p,t,a):
        p = folds(p,t,a)
        height = ease(0.,1.,t)
        p.x -= .015*height*s
        p.z -= .001*height+.014*s*cos(a)
        p.z -= (1-height)*cut(.008,.017,.048,.027)
        p.z += (1-height)*(.007*sin(5*a)+.003*cos(11*a+3*s))
        if IRIS:
            p.z += .022*s*(1-height)
        return p
    panel = HIDE if SCOUT and s>0 else TUNIC
    sleeve.stack([(1.356,.069,.078),(1.363,.073,.081),(1.383,.071,.077),
                  (1.423,.069,.072),(1.458,.067,.068),(1.486,.054,.056),
                  (1.498,.022,.035)],
                 [TRIM,shade(panel,.66),shade(panel,.90),panel,panel,panel,panel],
                 28,x=x,warp=wing)
    for z,rx,ry,t,r,c in [(1.357,.070,.078,.04,.0024,TRIM),
                          (1.367,.073,.081,.21,.0015,THREAD)]:
        seam = []
        for i in range(33):
            a = i*pi/16
            seam.append(wing(V((x+rx*cos(a),ry*sin(a),z)),t,a))
        sleeve.sweep(seam,r,c,5)
    if SCOUT and s>0:
        for i in (-1.,1.):
            seam = [wing(V((x+r*cos(a),d*sin(a),h)),j/6,a)
                    for j,(r,d,h,a) in enumerate([
                        (.071,.081,1.356,i*.76),(.074,.082,1.363,i*.76),
                        (.072,.078,1.383,i*.75),(.070,.074,1.423,i*.62),
                        (.069,.071,1.458,i*.58),(.057,.059,1.486,i*.46),
                        (.024,.039,1.498,i*.35)])]
            sleeve.sweep(seam,.0031,shade(WORN,.96),6,2)
            sleeve.sweep([p+X*.0025 for p in seam],.0014,THREAD,6,2)
    bracer = Piece('Vambrace · '+lab,elbow)
    parts.append(bracer)
    w = ARM
    end = (1.045,.045*w,.048*w) if IRIS else (1.064,.048*w,.051*w)
    def contour(p,t,a):
        ridge = .5+.5*s*cos(a)
        p.z += (.019*ridge**3-.009*(1.-ridge))*ease(1.025,1.064,p.z)*(not IRIS)
        p.z -= .009*ridge**4*ease(.913,.89,p.z)
        p.y -= .003*ease(.965,1.065,p.z)
        return p
    shell = SASH if HUNTER else SHAFT
    bracer.stack([(.89,.029*w,.031*w),(.892,.035*w,.036*w),(.896,.036*w,.036*w),
                  (.903,.035*w,.034*w),(.941,.036*w,.037*w),(.972,.038*w,.039*w),
                  (1.009,.042*w,.045*w),(1.033,.045*w,.048*w),
                  (end[0]-.009,end[1],end[2]),end,
                  (end[0]+.002,end[1]-.003,end[2]-.003)],
                 [DARK,shade(WORN,.87),WORN,DARK,shade(shell,.76),shell,
                  shade(shell,1.08),shade(shell,.73),shell,WORN,DARK],
                 18,x=x,warp=contour)
    bands = cut([(.911,.036),(1.031,.049)],[(.930,.039)],
                [(.914,.036),(.974,.042),(1.046,.049)],
                [(.934,.039),(1.045,.049)])
    if IRIS:
        bracer.stack([end,(1.060,.048*w,.050*w),(1.092,.052*w,.056*w,-.004),
                      (1.124,.053*w,.056*w,-.007),(1.128,.052*w,.055*w,-.007)],
                     SASH,18,x=x)
    if HUNTER:
        for i in range(4):
            a = 2*pi*i/4
            bracer.sweep([(x+w*.039*cos(a),w*.039*sin(a),.922),
                          (x+w*.043*cos(a+.44),w*.046*sin(a+.44),.973),
                          (x+w*.047*cos(a+.94),w*.049*sin(a+.94),1.009),
                          (x+w*.054*cos(a+1.13),w*.054*sin(a+1.13),1.067)],
                          (.009,.003),shade(WEAVE,.54),7,3,guide=Z)
    for z,r in bands:
        r *= w
        def wrap(p,t,a):
            p.z += (.005 if z<.97 else -.007)*sin(a)
            p.y -= .003*ease(.965,1.065,p.z)
            return p
        bracer.stack([(z-.012,r-.001,r),(z-.01,r+.004,r+.005),
                      (z-.007,r+.004,r+.005),(z+.007,r+.005,r+.006),
                      (z+.01,r+.005,r+.006),(z+.012,r,r+.001)],
                     [DARK,WORN,HIDE,shade(HIDE,1.16),WORN,DARK],16,x=x,warp=wrap)
        bracer.puff((x+s*(r+.004),0,z),(.004,.017,.011),shade(WORN,.81),8,4,.52)
        bracer.puff((x+s*(r+.008),.005,z),(.0027,.004,.004),IRON,7,3)
    seam = [(x+s*.032*w,-.012,.9),(x+s*.035*w,-.013,.94),
            (x+s*.039*w,-.016,.985),(x+s*.043*w,-.019,1.032),
            (x+s*(end[1]-.002*w),-.019,end[0]+(.007 if not IRIS else -.002))]
    bracer.sweep(seam,.0029,shade(WORN,.82),6,2)
    bracer.sweep([V(p)+X*s*.0024 for p in seam],.0013,THREAD,5,2)
    if not MALE:
        fit(bracer,(x,0,.907),(1.,1.,1.04))
    paw(parts,s,lab,COAT[PAW_FUR],ARM)


def pants(parts):
    pants = Piece('Breeches · Storm canvas','Hip')
    parts.append(pants)
    pants.puff((0,-.006,.895),(.051,.099,.059),shade(TROUSER,.75),14,8)
    join = {}
    for s,lab in SIDES:
        x = HIP*s
        thigh,knee = 'Thigh'+lab,'Knee'+lab
        def bind(x,y,z):
            if z<.685:
                return weights(knee,thigh,ease(.475,.59,z))
            if z>1.01:
                return weights('Hip','Waist',ease(1.01,1.066,z))
            if abs(x)<.00001:
                return 'Hip'
            return weights(thigh,'Hip',ease(.805,.964,z))
        shaft = cut(.455,.358,.486,.434)
        path = [(shaft-.084,.044,.048),(shaft-.035,.051,.053),
                (shaft-.010,.057,.057),
                (.475,.068,.067),(.491,.069,.072),(.501,.064,.066),
                (.516,.061,.063),(.531,.066,.065),(.543,.062,.065),
                (.558,.064,.066),(.578,.070,.073),(.596,.066,.071),
                (.615,.069,.074),(.689,.074,.085),(.755,.080,.091),(.793,.083,.095),(.827,.085,.098)]
        if HUNTER:
            path[3:3] = [(.374,.069,.071),(.398,.076,.077),(.411,.072,.077),
                         (.423,.075,.078),(.438,.066,.071)]
        elif SCOUT:
            path[3:5] = [(.484,.056,.059),(.499,.066,.070)]
        angles = [pi*(j-9)/12 for j in range(24)]
        seam = []
        prev = None
        bulk = LEG
        profile = spline(path,2)
        pants.strips.append((len(pants.vertices),len(pants.faces)+1,len(profile),len(angles)))
        for z,rx,ry in profile:
            row = []
            for j,a in enumerate(angles):
                fold = cut(.014,.012,.022,.009)*sin(2*a+42*z+s)*ease(.711,.539,z)
                d = cut(.005,.004,.008,.004)*cos(4*a+112*z)*ease(.742,.565,z)
                gather = 1.-.183*ease(shaft+.033,shaft-.018,z)
                p = (x+s*(rx*bulk+d)*gather*cos(a),(.005*s+ry*bulk+d)*gather*sin(a),z+fold)
                c = shade(TROUSER,1+.11*cos(4*a+18*z)+fold*13)
                row.append(pants.point(p,c,bind))
            seam.append(V(pants.vertices[row[8]])+X*(s*.001))
            if prev:
                pants.bridge(prev,row,flip=s<0)
            else:
                pants.faces.append(tuple(reversed(row)) if s>0 else tuple(row))
            prev = row
        for z,w,d,base in [(.925,.172,.114,-.007),(.965,.167,.118,-.011),
                            (1.017,.147,.104,-.003),(1.066,.133,.093,0),(1.109,.123,.086,0)]:
            if IRIS:
                taper = ease(.932,1.065,z)
                w *= 1.-.18*taper
                d *= 1.-.11*taper
            fork = z==.925
            row = []
            for i in range(24 if fork else 19):
                a = pi*(i-9)/18
                p = (s*w*bulk*cos(a),base+d*sin(a)*cut(1.,.942,1.14,1.05),z)
                if i>18:
                    a = pi*(i-18)/6
                    p = (0,base+d*cos(a),z-.085*sin(a))
                if i in (0,18) or i>18:
                    if s<0:
                        join[z,i] = pants.point(p,TROUSER,bind)
                    row.append(join[z,i])
                else:
                    row.append(pants.point(p,TROUSER,bind))
            if fork:
                mid = []
                for i,(a,b) in enumerate(zip(prev,row)):
                    p = V(pants.vertices[a]).lerp(V(pants.vertices[b]),.508)
                    p.y += .007*sin(angles[i])
                    p.z -= .012
                    mid.append(pants.point(p,TROUSER,bind))
                pants.bridge(prev,mid,flip=s<0)
                pants.bridge(mid,row,flip=s<0)
            else:
                pants.bridge(prev[:19],row,wrap=False,flip=s<0)
            prev = row
        pants.sweep(seam,.0023,shade(TROUSER,1.34),5,1,bind)


def boots(parts,s,lab):
    x = s*HIP
    def bind(x,y,z):
        return weights('Boot'+lab,'Knee'+lab,ease(.086,.186,z))
    boot = Piece('Riding boot · '+lab,bind)
    parts.append(boot)
    def toe(p,t,a):
        p.z += .021*ease(.139,.219,p.y)
        return p
    boot.stack([(.009,.059,.146,.072),(.012,.068,.149,.072),(.024,.069,.149,.072),
                (.026,.067,.148,.072),(.032,.069,.149,.072),(.037,.062,.146,.072)],
               [SOLE,SOLE,DARK,shade(DARK,.51),WORN,SHAFT],24,x=x,power=.73,warp=toe)
    boot.puff((x,-.031,.013),(.063,.046,.013),SOLE,16,6,.46)
    for y,w in [(.076,.058),(.112,.061),(.15,.059),(.182,.05)]:
        boot.puff((x,y,.011+.011*ease(.146,.199,y)),(w,.019,.008),SOLE,9,4,.42)
    def fold(p,t,a):
        p.z+=.006*sin(2*a+9*t)+.003*cos(a*3+12*t)
        return p
    def leather(p,t,a):
        p.z += (.005*sin(2*a+67*p.z)+.002*cos(3*a+81*p.z))*ease(.094,.166,p.z)
        return toe(p,t,a)
    def polish(u,y,z):
        cap = ease(.123,.162,y+.045*((u-x)/.066)**2)
        dust = .18*ease(.10,.036,z)+.16*ease(.17,.22,y)
        return shade(mix(HIDE,SHAFT,max(ease(.089,.156,z),cap)),.94+dust+.08*sin(z*172))
    boot.stack([(.027,.062,.145,.072),(.042,.066,.144,.072),
                (.061,.065,.141,.070),(.084,.063,.113,.047),
                (.099,.056,.083,.022),(.119,.052,.067,.007),
                (.133,.053,.060,.003),(.147,.047,.053,.001),
                (.156,.046,.052),(.168,.050,.053),(.178,.046,.050),
                (.212,.049,.052),(.261,.057,.059),(.292,.061,.063),
                (.351,.067,.070),(.395,.064,.068)],
               polish,22,x=x,power=.84,steps=2,warp=leather)
    surface = BVHTree.FromPolygons(boot.vertices,boot.faces)
    def upper(u,y,z,n):
        return surface.ray_cast(V((x+u,y,z))+n*.21,-n)[0]+n*.0006
    for offset,r,dye in [(0,.0026,shade(WORN,.83)),(.0055,.0012,shade(THREAD,.77))]:
        seam = []
        for i in range(-12,13):
            a = pi*i/24
            n = V((sin(a),0,cos(a)))
            seam.append(upper(0,.143+offset-.053*sin(a)**2,.039,n))
        boot.sweep(seam,r,dye,5)
    heel = [upper(0,0,.038+.073*abs(sin(a))**.41,V((cos(a),sin(a),0)))
            for a in [pi+pi*i/20 for i in range(21)]]
    boot.sweep(heel,.0024,shade(WORN,.82),5)
    boot.sweep([upper(0,0,h,-Y) for h in (.044,.077,.099,.125,.151,.173,.214,.255,.31,.36,.39)],
               (.009,.003),HIDE,8,guide=X,power=.51)
    boot.stack([(.377,.065,.068),(.382,.075,.078),(.393,.076,.078),
                (.428,.073,.075),(.451,.076,.077),(.455,.07,.071),
                (.453,.059,.06)],
               [shade(HIDE,.55),HIDE,WORN,HIDE,HIDE,WORN,shade(DARK,.63)],20,x=x,warp=fold)
    straps = cut([(.257,.059),(.322,.067)],[(.211,.052)],
                 [(.341,.069),(.274,.062),(.188,.049)],[(.328,.069)])
    for z,w in straps:
        boot.stack([(z-.013,w,w+.003),(z-.011,w+.005,w+.007),
                    (z-.006,w+.005,w+.007),(z+.008,w+.006,w+.008),
                    (z+.011,w+.006,w+.008),(z+.013,w,w+.004)],
                   [DARK,WORN,HIDE,HIDE,WORN,DARK],18,x=x,power=.93)
        center = V((x+s*(w+.009),.012,z))
        buckle(boot,center,.016,.014,((X*.18-s*Y).normalized(),Z),.0025)
    if HUNTER:
        for sign in (-1,1):
            wrap = []
            for i in range(49):
                a = sign*i*pi/12
                h = .202+.15*i/48
                r = .052+.019*i/48
                wrap.append((x+r*cos(a),(r+.004)*sin(a),h))
            boot.sweep(wrap,(.012,.005),shade(WEAVE,1+.1*sign),7,guide=Z)
    elif IRIS:
        for i in range(5):
            h = .157+i*.031
            r = .054+.004*i
            for sign in (-1,1):
                boot.sweep([(x-.024*sign,r-.008,h),(x,r+.002,h+.014),
                           (x+.024*sign,r-.006,h+.029)],.0032,WORN,6,3)
    for i,(u,v,h) in enumerate(boot.vertices):
        length = cut(1.,.985,1.108,.971)
        rise = cut(0.,-.097,.031,-.021)
        height = h+rise*ease(.141,.455,h)
        if SCOUT:
            height += .01*ease(.0,.046,h)*ease(.21,.105,h)
        scale = SHAFT_WIDTH
        scale_y = length+(scale-length)*ease(.11,.23,h)
        boot.vertices[i] = (x+(u-x)*scale,v*scale_y,height)


def dress(parts):
    upper(parts)
    skirts(parts)
    belt(parts)
    scarf(parts)
    pack(parts)
    pants(parts)
    for s,lab in SIDES:
        upper_limbs(parts,s,lab)
        boots(parts,s,lab)
