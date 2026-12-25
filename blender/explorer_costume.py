"""Layer linen, waxed cloth, hide and rope in metres."""
from math import sin, cos, pi, sqrt
from mathutils.bvhtree import BVHTree
from explorer_mesh import (X,Y,Z,V, Piece, paint, shade, mix, ease, weights,
                           spline, SIDES, SHIRT, SILK, LEATHER, BRASS, DENIM,
                           LINEN, BAG, BLANKET, STITCH, MALE, HUNTER, SCOUT, SHOULDER, HIP, IRIS, cut,
                           SPECIES, NECK_FUR, ARM_FUR, PAW_FUR)
from explorer_face import CREAM, FUR, INK

# The shader can dress a different animal in the same kit. Preserve the
# local shading on the three exposed areas when switching coats.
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
# Measurements are independent of the rig's common vertical reaches.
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
    part.loop(p,(width,height),radius,IRON,(u,v),.25,16)
    part.sweep([p+n*.001-v*height,p+n*.002+v*height],radius*.67,shade(IRON,.8),6)
    part.sweep([p,p+u*(width+.002)+n*.001],[radius*.8,radius*.62],IRON,6)


def upper(parts):
    def spine(x,y,z):
        return weights('Waist','Chest',ease(1.171,1.347,z))
    cloth = Piece('Ranger tunic · Waxed linen',spine)
    parts.append(cloth)
    def crease(p,t,a):
        # Diagonal tension at the belt, fuller fabric over the ribcage.
        lower = ease(1.313,1.115,p.z)
        d = (.003*sin(11*a+5*t)+.003*cos(8*a-6*t))*(.21+.79*lower)
        d += .0032*cos(2*a+138*p.z)*lower
        d += .002*cos(3*a-9*t)
        if not MALE:
            d -= .010*ease(.29,0,abs(a-pi/2))*ease(.11,0,abs(p.z-1.34))
        if HUNTER:
            # Ease the unstrapped shoulder beneath the scarf's lower fold.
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
    # Draw seam lines directly onto the pleated tunic.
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
        cloth.sweep(points,.0048,shade(TUNIC,.57),6)
        cloth.sweep([p+Y*.003 for p in points],.0021,TRIM,5)
    # Sloped neck from trapezius into jaw. Both collar and scarf sit on it.
    def neck_bind(x,y,z):
        return weights('Chest','Neck',ease(1.472,1.570,z))
    neck = cut(.056,.060,.068,.053)
    cloth.stack([(1.447,.141,.072,0),(1.484,.109,.068,0),(1.51,.073,.059,-.004),
                 (1.535,neck,.054,0),(1.573,neck,.056,.003),
                 (1.613,neck*1.05,.053,-.002),(1.645,neck*.96,.04,-.006)],
                lambda x,y,z:shade(COAT[NECK_FUR],.69+.18*ease(1.577,1.514,z)),
                22,neck_bind,steps=2)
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
    for s,_ in SIDES:
        if s<0 and (HUNTER or IRIS):
            continue
        strap = Piece('Crossbelt · '+str(s),spine)
        parts.append(strap)
        deep = (.011 if s>0 else .0046) if not (HUNTER or IRIS) else .0057
        start = .126*s*TORSO
        target = -.100*s*(WAIST*.60+TORSO*.40)
        h = 1.172 if s>0 else 1.205
        guide = []
        for j in range(23):
            t = j/22
            x = start*(1-t)+target*t
            z = 1.459-(1.459-h)*t
            guide.append(chest(x,z,deep))
        # Fit side and lumbar straps to the waist. Only the tucked tab follows the pack
        # when the ribs rotate.
        for x,y,z in [(.121,.047,h-.015),(.131,.015,h-.027),
                      (.132,-.019,h-.032),(.121,-.046,h-.034),
                      (.102,-.079,h-.022),(.084,-.107,h+.011),
                      (.065,-.118,1.211)]:
            radial = V((-x*s*WAIST,y,0)).normalized()
            p = surface.ray_cast(radial*.31+Z*z,-radial)[0]
            guide.append(p+radial*.007)
        guide.extend([V((-.064*s*WAIST,-.116*cut(1.,1.,1.16,1.),1.232)),
                      V((-.069*s*WAIST,-.153*cut(1.,1.,1.19,1.),1.265))])
        width = cut(.018,.024,.028,.014) if s>0 else (.013 if not SCOUT else .018)
        def bind(x,y,z):
            unit = cut(1.,1.,1.17,1.)
            travel = ease(-.098,-.145,y/unit)
            if travel==0:
                return spine(x,y,z)
            chest = ease(1.171,1.347,z)
            return {'Waist':(1.-chest)*(1.-travel),'Chest':chest*(1.-travel),'Pack':travel}
        strap.sweep(guide,(width,.006),shade(WORN,.78) if s>0 else HIDE,10,2,bind,X,.38)
        tangent = (guide[0]-guide[20]).normalized()
        across = Y.cross(tangent).normalized()
        n = tangent.cross(across).normalized()
        for d in (-1,1):
            strap.sweep([p+across*width*.77*d+n*.006 for p in guide[:23]],
                        .00175,shade(THREAD,.82),5)
        if s>0:
            for index in ((4,11) if not IRIS else (6,)):
                buckle(strap,guide[index]+n*.010,width+.006,width+.001,(across,tangent),.0038)
            if HUNTER:
                for t in (6,8,14,17):
                    strap.sweep([guide[t]-across*width+n*.004,guide[t]+across*width+n*.004],
                                (.005,.004),shade(WORN,1.13),8,guide=tangent)
            for index in [7,9,15,17,19]:
                strap.puff(guide[index]+Y*.007,(.0026,.0018,.0026),DARK,6,3)
        # Over the clavicle, around the shoulder into the pack.
        strap.sweep([guide[0],(start,.022,1.488),(start,-.039,1.483),
                    (start,-.078,1.445),(.103*s,-.116,1.412),(.081*s,-.145,1.374),
                    (.056*s,-.182,1.334)],
                    (width,.007),shade(HIDE,.69),8,3,lambda x,y,z:
                    weights('Chest','Pack',ease(-.094,-.163,y)),X,.44)


    if IRIS:
        # Loop fastenings on the gambeson above the sash.
        for z in (1.17,1.208,1.32,1.36):
            pts = [chest(x,z+.01*sin(37*x),.004) for x in (-.043,-.012,.021,.044)]
            cloth.sweep(pts,(.006,.003),SASH,7,3,guide=Z)
            cloth.puff(chest(.028,z+.003,.009),(.007,.006,.013),IRON,9,4,.63)


def skirts(parts):
    # Split riding hem. Its front flaps travel with the leading thighs.
    for s,lab in SIDES:
        def bind(x,y,z):
            if z>1.022:
                return weights('Hip','Waist',ease(1.021,1.12,z))
            # Let the front clear the raised thigh and the back drape over the seat.
            front = ease(-.11,.02,y)
            rear = .34+.57*ease(.917,.718,z)
            reach = ease(1.012,.849,z)*(rear+(1.-rear)*front)
            return weights('Hip','Thigh'+lab,reach)
        flaps = Piece('Tunic · Riding vent '+lab,bind)
        parts.append(flaps)
        def surface(u,v,expand=0):
            a = -.5*pi+pi*u
            # Start the flare below the hips. Overlap the front and flank the rear vent
            # with pointed gores.
            hem = (.824+.138*abs(u-.26) if u<.5 else .819+.19*abs(u-.73))
            hem += .041*ease(.22,.15,u)+.047*ease(.78,.87,u)+.011*s
            if HUNTER:
                # A long left-hand panel leaves the push-off knee clear.
                hem = .875+.078*s-.090*sin(u*pi)**2+.056*abs(u-.81)
            elif SCOUT:
                hem = .748+.21*abs(u-.52)+.039*s+.045*cos(6*pi*u)
            elif IRIS:
                hem = .925-.158*sin(pi*u)**2+.063*sin(2*pi*u+.37)*s
            hem += .009*cos(u*pi*4+s)+.007*sin(u*pi*9-.4*s)
            # Curve the bound edges up around the tail root. Bram's second
            # belt sits lower than the other sashes.
            vent = 1.004 if SCOUT else 1.012
            opening = ease(.19,.068,u) if SCOUT else ease(.17,.040,u)
            hem += (vent-hem)*opening
            h = 1.113-(1.113-hem)*v
            b = ease(1.110,.922,h)
            rx = .132*WAIST+(cut(.181,.167,.218,.196)-.132*WAIST)*b+.013*v
            depth = cut(1.,.963,1.09+.105*ease(1.087,1.011,h),1.063)
            ry = (.100+.035*b+.014*v)*depth
            drape = v*(.004*sin(8*a+.5)+.003*sin(5*a-.9)+expand)
            return V((s*(rx+drape)*cos(a)+s*.003*v,
                      (ry+drape)*sin(a)-.006*b,h))
        if SCOUT or IRIS:
            def lining(u,v):
                p = surface(u,.26+.74*v,-.013)
                p.z -= (.054+.024*cos(7*u+s*1.52))*v*ease(.119,.20,u)
                return p
            facing = shade(FLAX,.40) if SCOUT else shade(SASH,.71)
            flaps.patch(24,7,lining,facing,flip=s>0)
            flaps.patch(24,3,lambda u,v:lining(u,.59+.41*v)-Z*.001,
                        shade(facing,.58),flip=s<0)
            flaps.sweep([lining(i/24,1) for i in range(25)],.0023,shade(TRIM,.74),5)
        flaps.patch(27,12,surface,lambda u,v:shade(TUNIC,.92+.074*sin(u*19)-.19*ease(.95,1,v)),flip=s>0)
        # Visible reverse of the open hem in a deep tuck or side profile.
        flaps.patch(27,6,lambda u,v:surface(u,.48+.52*v,-.002),
                    shade(TUNIC,.48),flip=s<0)
        flaps.sweep([surface(i/27,1) for i in range(28)],.0034,shade(TRIM,.83),6)
        flaps.sweep([surface(i/27,.947,.002) for i in range(28)],.0018,THREAD,5)
        for u in [0,.169,.818,1]:
            flaps.sweep([surface(u,i/12) for i in range(13)],.0026,TRIM,6)


def belt(parts):
    belt = Piece('Natural hide · Girdle','Waist')
    parts.append(belt)
    def tip(p,t,a):
        return V((p.x*WAIST,p.y*cut(1.,.982,1.149,1.)-.003,
                  p.z-cut(.014,-.019,.021,-.03)*p.x/.14))
    def hide(p,t,a):
        if HUNTER or IRIS:
            p.x *= 1.077
            p.y *= 1.138
        return tip(p,t,a)
    belt.stack([(1.069,.137,.101),(1.072,.145,.108),(1.123,.139,.105),
               (1.128,.129,.096)],HIDE,28,power=.81,warp=hide)
    for z in [1.078,1.117]:
        belt.sweep([hide(V((.142*cos(a),.108*sin(a),z)),0,a)
                    for a in [pi*2*j/36 for j in range(37)]],.00185,THREAD,5)
    if HUNTER or IRIS:
        # A length of woven linen folded under a narrower leather belt.
        def wrap(p,t,a):
            p.z += .007*sin(3*a+4*t)+.014*sin(a+.72)
            if HUNTER:
                p.y += .018*ease(1.117,1.151,p.z)*sin(a)
                p.x *= 1.+.07*ease(1.11,1.148,p.z)
            return tip(p,t,a)
        belt.stack([(1.042,.136,.106),(1.055,.155,.115),(1.066,.146,.107),
                    (1.103,.142,.099),(1.129,.138,.104),(1.152,.14,.108),
                    (1.165,.122,.098)],SASH,30,warp=wrap,steps=2,power=.8)
        if IRIS:
            belt.sweep([tip(V((.145*cos(a),.112*sin(a),1.08-.072*cos(a))),1,a)
                        for a in [2*pi*j/36 for j in range(37)]],
                       (.014,.006),HIDE,8,guide=Z,power=.49)
    if SCOUT:
        # Bram's second hip belt hangs lower on the satchel side.
        band = [V((.210*cos(a),.154*sin(a)-.004,1.026-.044*cos(a)-.011*sin(2*a)))
                for a in [pi*j/27 for j in range(55)]]
        belt.sweep(band,(.022,.007),HIDE,9,guide=Z,power=.52)
        belt.sweep([p+Z*.016 for p in band],.0018,THREAD,5)
        buckle(belt,(.055,.153,1.008),.028,.017)
    buckle(belt,(-.014,cut(.115,.125,.135,.127),1.101),.036*WAIST,.026,radius=.0045)
    for s,_ in SIDES:
        belt.puff((s*.074*WAIST,cut(.089,.099,.103,.101),1.102-.007*s),(.009,.017,.036),WORN,10,6,.45)
    purse = Piece('Kit · Map case','Purse')
    parts.append(purse)
    # Align both loops with the belt tangent. Keep the front loop over the pouch corner
    # as the knee rises.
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
    p = V((.153,.096,1.009))
    purse.puff(p,(.063,.042,.073),SHAFT,14,8,.42)
    purse.puff(p+Y*.019,(.061,.034,.071),HIDE,14,7,.44)
    purse.puff(p+Y*.037+Z*.034,(.064,.024,.037),WORN,13,7,.51)
    purse.loop(p+Y*.050,(.057,.065),.002,shade(THREAD,.85),power=.42,n=18)
    purse.sweep([p+Y*.058+Z*.042,p+Y*.063-Z*.003,p+Y*.054-Z*.051],
                (.011,.004),SHAFT,7,3,guide=X,power=.44)
    buckle(purse,p+Y*.068,.014,.014,radius=.0021)

    if HUNTER:
        # Ash carries a stoppered flask against his left hip instead.
        parts.remove(purse)
        flask = Piece('Flask · Hammered pewter','Coil')
        parts.append(flask)
        p = V((-.152,.039,1.002))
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
        box.puff(p,(.043,.065,.071),SHAFT,13,8,.46)
        box.puff(p+Y*.011+Z*.042,(.048,.072,.031),WORN,13,7,.48)
        for s in (-1,1):
            box.sweep([p+X*s*.023+Y*.065-Z*.06,p+X*s*.023+Y*.078+Z*.04,
                       p+X*s*.023+Y*.015+Z*.072,p+X*s*.023-Y*.056+Z*.047],
                      (.009,.005),DARK,8,3,guide=X)
        return
    if IRIS:
        fit(purse,(.115,.083,1.105),(.76,.81,.75),(-.005,.004,0))
    rope = Piece('Coiled line · Three turns','Coil')
    parts.append(rope)
    u = V((.78,.626,0))
    n = Z.cross(u)
    p = V((-.169,.066,1.009))
    for i in range(2 if IRIS else 4):
        r = [.042,.049,.045,.055][i]
        length = [.084,.093,.105,.094][i]
        a = [.04,-.14,.21,-.02][i]
        origin = p+n*(.012*i)-Z*(length-.089)+u*(.006-i*.006)
        rope.loop(origin,(r,length),.0086,shade(CORD,.94-.14*(i%2)),
                  (u*cos(a)+Z*sin(a),Z*cos(a)-u*sin(a)),.94,28,segments=7)
    for sign in (-1,1):
        route = [V(p)+sign*.014*u for p in
                 [(-.093,.049,1.113),(-.143,.060,1.118),(-.176,.074,1.116),
                  (-.202,.085,1.104),(-.194,.077,1.078),(-.177,.075,1.076)]]
        rope.sweep(route,(.012,.006),SHAFT,8,2,
                   lambda x,y,z:weights('Waist','Coil',ease(.105,.18,-x)),u,.62)
    rope.sweep([p+n*.055+Z*.09,p+n*.06+Z*.022-u*.03,
                p+n*.042-Z*.044-u*.042,p+n*.053-Z*.069-u*.052],
               [.006,.007,.007,.004],CORD,7,3)
    if IRIS:
        fit(rope,(-.13,.034,1.11),(.86,.82,.78),(-.003,.012,.005))


def scarf(parts):
    collar = Piece('Scarf · Handwoven madder','Chest')
    parts.append(collar)
    # Cover the nape under the collar when an overhead reach lifts the sleeves.
    collar.stack([(1.454,.1,.083),(1.467,.121,.104),(1.497,.134,.113),
                  (1.521,.116,.092),(1.528,.068,.069)],
                 shade(SCARF,.56),24,steps=2,warp=lambda p,t,a:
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
        collar.stack(profile,shade(SCARF,1-.115*i),30,'Chest',steps=2,warp=fold)
    # A narrow frayed edge lies on the outward-facing side of the folds.
    rim = []
    base = 1.467+.018*i
    for k in range(29):
        a = pi*(.023+.96*k/28)
        p = V((.161*cos(a),.126*sin(a),base+.009))
        rim.append(fold(p,.52,a))
    collar.sweep(rim,.0028,shade(SCARF,.56),6,2)
    # Articulate the uneven trailing edge in three sections. Fold on the bias to catch light.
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
    trail.sweep(points,radii,SCARF,20,4,flutter,Z,.53,crease,.59)
    for i in range(5):
        w = [.003,.004,.010,.006,.0028][i]
        d = [-.014,-.012,.002,.013,.019][i]
        trail.sweep([(-.356,-.232,1.328+d),(-.42,-.301,1.279+d),
                     (-.477,-.337,1.195+d),(-.532,-.37,1.146+d),
                     (-.555-.008*i,-.396-.013*sin(i*3),1.098+.018*sin(i*4)+.011*i)],
                    [(w,.002),(w,.003),(w*.81,.002),(w*.38,.001),(.0004,.0003)],
                    shade(SCARF,.77+.09*i),6,3,flutter,Z)
    if SCOUT:
        fit(trail,(-.112,-.066,1.498),(.73,.89,.76))
    elif HUNTER:
        fit(trail,(-.112,-.066,1.498),(.85,1.21,1.11))
    elif IRIS:
        fit(trail,(-.112,-.066,1.498),(.91,1.22,.71))


def pack(parts):
    bag = Piece('Trail bag · Weathered flap','Pack')
    parts.append(bag)
    bag.puff((0,-.168,1.318),(.124,.076,.115),SHAFT,22,10,.37)
    bag.puff((0,-.192,1.322),(.121,.073,.11),CANVAS,20,9,.40)
    bag.puff((0,-.234,1.307),(.111,.047,.092),shade(CANVAS,.81),19,9,.40)
    bag.loop((0,-.272,1.307),(.106,.085),.0044,SHAFT,power=.35,n=24)
    bag.loop((0,-.279,1.307),(.100,.078),.0021,THREAD,power=.39,n=22)
    def diagonal(p,t,a):
        # Iris's weatherproof flap closes on the bias.
        if IRIS:
            p.z += .34*p.x*ease(1.444,1.324,p.z)
        return p
    bag.puff((0,-.242,1.379),(.118,.052,.066),HIDE,22,9,.53,warp=diagonal)
    bag.sweep([(-.109,-.268,1.392),(-.095,-.285,1.34),(-.043,-.291,1.329),
              (0,-.292,1.325),(.043,-.291,1.329),(.095,-.285,1.34),(.109,-.268,1.392)],
              .0043,shade(WORN,.84),7,3,warp=diagonal)
    bag.sweep([(-.096,-.278,1.38),(-.083,-.291,1.352),(0,-.294,1.337),
              (.083,-.291,1.352),(.096,-.278,1.38)],.0018,THREAD,5,3,warp=diagonal)
    for x in ([-.051,.051] if HUNTER else [0]):
        bag.sweep([(x,-.288,1.390),(x,-.294,1.363),(x,-.301,1.324),
                (x,-.296,1.275),(x,-.292,1.246)],
                (.016,.005),WORN,8,2,guide=X,power=.48)
        buckle(bag,(x,-.309,1.317),.020,.019,(-X,Z),.0039)
        for z in [1.269,1.287,1.346]:
            bag.puff((x,-.301,z),(.0029,.0018,.0029),DARK,7,3)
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
    # Compact roll below the pack, its spiral visible in profile.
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
        roll.sweep(path,.008,WEAVE,7)
        x = s*.074
        roll.loop(center+X*x,(.057,.057),.0061,SHAFT,(Y,Z),1,22)
        roll.sweep([(x,-.237,1.22),(x,-.258,1.163),(x,-.239,1.117),
                  (x,-.187,1.104),(x,-.149,1.129),(x,-.133,1.212)],
                  (.012,.0048),WORN,8,2,guide=X,power=.54)
    if SCOUT:
        # Bram secures his heavy roll above the field pack.
        fit(roll,center,(1.22,1.14,1.13),(0,-.022,.263))
        for s in (-1.,1.):
            roll.sweep([(s*.09,-.313,1.313),(s*.09,-.279,1.416),
                        (s*.09,-.257,1.478),(s*.09,-.193,1.495),
                        (s*.09,-.15,1.421)],(.013,.005),WORN,8,3,guide=X)
    elif HUNTER:
        fit(roll,center,(.921,.725,.729),(0,.017,.048))
    elif IRIS:
        # Iris carries a small side roll alongside her offset pouch.
        for i,p in enumerate(roll.vertices):
            d = V(p)-center
            roll.vertices[i] = tuple(V((-.147,-.161,1.302))+V((-.66*d.z,d.y*.74,.78*d.x)))


def upper_limbs(parts,s,lab):
    x = s*SHOULDER
    arm,elbow,wrist,grip,tip = [key+lab for key in ('Arm','Elbow','Hand','Grip','Fingers')]
    skin = Piece('Foreleg · '+lab,arm)
    parts.append(skin)
    def bind(x,y,z):
        return weights(arm,elbow,ease(1.214,1.113,z))
    def muscle(p,t,a):
        # Taper under the roll so the bias-cut sleeve sits flush on the deltoid.
        top = cut(1.195,1.33,1.181,1.217)
        hide = ease(top,top+.072,p.z)
        scale = ARM*(1.-.53*hide)
        if IRIS:
            # Ease the foreleg under the purple cuff, including the overlap
            # between the flared cloth and the upper leather strap.
            scale *= 1.-.095*ease(1.135,1.092,p.z)
        fore = ease(1.168,.974,p.z)
        biceps = ease(1.198,1.296,p.z)*ease(1.422,1.316,p.z)
        p.x = x+(p.x-x)*scale+.0025*s*sin(pi*t)+s*.004*biceps
        p.y = p.y*scale+.004*cos(pi*t*2)-.005*fore+.013*biceps*max(sin(a),0)*(1.-hide)
        return p
    skin.stack([(.888,.015,.015),(.919,.022,.023),(.965,.030,.032),
               (1.014,.036,.038),(1.078,.044,.047),(1.108,.047,.050),
               (1.147,.046,.046),(1.168,.045,.045),(1.191,.046,.048),
               (1.258,.049,.053),(1.321,.049,.055),(1.373,.049,.057),
               (1.422,.058,.058),(1.456,.052,.053)],
               lambda x,y,z:shade(COAT[ARM_FUR],.99-.33*ease(1.327 if HUNTER else 1.227,1.409 if HUNTER else 1.307,z)),
               16,bind,x=x,steps=2,warp=muscle)

    sleeve = Piece('Sleeve · '+lab,arm)
    parts.append(sleeve)
    # Bind the bias-cut gusset to the shoulder and sleeve to the arm to close the
    # underarm during hangs.
    gusset = [(.42,1.431,.061,.065),(.64,1.435,.063,.059),
              (.80,1.441,.060,.056),(.92,1.451,.055,.046),
              (1.,1.464,.052,.036),(1.10,1.467,.037,.031)]
    sleeve.loft([((x*t,0,h-.011*ease(.62,.91,t)*HUNTER),Y*width,Z*height*s,.89)
                 for t,h,width,height in spline(gusset,2)],18,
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
                 FLAX,24,x=x,warp=folds,steps=2)
    linen.stack([(1.212,.050,.057),(1.215,.065,.068),(1.229,.068,.072),
                  (1.245,.065,.068),(1.254,.069,.073),(1.266,.067,.072),
                  (1.271,.06,.063)],
                 [shade(FLAX,.49),shade(FLAX,.78),FLAX,shade(FLAX,.66),FLAX,
                  shade(FLAX,.91),shade(FLAX,.55)],24,x=x,warp=folds)
    if HUNTER:
        parts.remove(linen)
        if s<0:
            # The two ends of a leather tie sit high on Ash's arm.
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
        # Roll the sleeve into the shoulder. Drop the outer hem below the underarm seam.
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
        # A heavy leather patch protects the load-bearing shoulder.
        for i in (-1.,1.):
            seam = [wing(V((x+r*cos(a),d*sin(a),h)),j/6,a)
                    for j,(r,d,h,a) in enumerate([
                        (.071,.081,1.356,i*.76),(.074,.082,1.363,i*.76),
                        (.072,.078,1.383,i*.75),(.070,.074,1.423,i*.62),
                        (.069,.071,1.458,i*.58),(.057,.059,1.486,i*.46),
                        (.024,.039,1.498,i*.35)])]
            sleeve.sweep(seam,.0031,shade(WORN,.96),6,2)
            sleeve.sweep([p+X*.0025 for p in seam],.0014,THREAD,6,2)
    # Fitted leather vambraces follow the forearm, narrowing into the gloves.
    bracer = Piece('Vambrace · '+lab,elbow)
    parts.append(bracer)
    w = ARM
    # The purple cuff meets the leather under its upper strap.
    end = (1.045,.045*w,.048*w) if IRIS else (1.064,.048*w,.051*w)
    bracer.stack([(.891,.033*w,.034*w),(.902,.036*w,.034*w),(.975,.039*w,.04*w),
                 (1.033,.044*w,.048*w),end],
                 SASH if HUNTER else SHAFT,16,x=x,steps=2)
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
        bracer.stack([(z-.012,r,r),(z-.009,r+.003,r+.004),(z+.009,r+.004,r+.004),
                     (z+.012,r,r+.001)],WORN,16,x=x)
        bracer.puff((x+s*(r+.004),0,z),(.004,.018,.012),HIDE,8,5,.43)
        bracer.puff((x+s*(r+.009),.009,z),(.003,.004,.004),IRON,7,4)
    bracer.sweep([(x+s*.034*w,-.012,.891),(x+s*.038*w,-.014,.966),
                  (x+s*.047*w,-.014,end[0]-.003)],.0028,shade(WORN,.86),6,2)
    if not MALE:
        fit(bracer,(x,0,.907),(1.,1.,1.04))
    glove = Piece('Glove · '+lab,wrist)
    parts.append(glove)
    glove.stack([(.789,.020,.038),(.806,.024,.046),(.833,.026,.048),
                 (.859,.027,.046),(.887,.026,.032),(.902,.024,.028),(.933,.021,.025)],
                DARK,16,skin=lambda x,y,z:weights(wrist,elbow,ease(.873,.927,z)),
                x=x,power=.82)
    glove.puff((x+s*.024,0,.851),(.006,.034,.035),HIDE,12,8,.46)
    glove.loop((x+s*.029,0,.849),(.029,.029),.0015,shade(THREAD,.62),(Y,Z),.6,14)
    # Roll the knuckle to keep the web continuous. Curl the last phalanx into the palm.
    def curl(x,y,z):
        if z>.790:
            return weights(wrist,grip,ease(.818,.800,z))
        return weights(grip,tip,ease(.784,.763,z))
    # Rounded, fur-covered fingertips project from the fingerless leather.
    for j in range(4):
        y = .0306-.0204*j
        length = (.066,.071,.067,.056)[j]
        r = (.0114,.0119,.0112,.0101)[j]
        glove.sweep([(x+s*.004,y,.821),(x+s*.008,y,.806),(x+s*.007,y,.797),
                     (x+s*.004,y,.801-length*.412)],
                    [r*.96,r*1.28,r*1.19,r*1.15],DARK,9,2,curl)
        glove.sweep([(x+s*.005,y,.801-length*.21),(x+s*.003,y,.801-length*.41),
                     (x-s*.001,y*1.075,.801-length*.71),(x-s*.007,y*1.09,.801-length*.89),
                     (x-s*.011,y*1.08,.801-length),(x-s*.014,y*1.08,.801-length*1.035)],
                    [r*.92,r,r,r*.95,r*.60,r*.17],COAT[PAW_FUR],10,2,curl)
    thumb = 'Thumb'+lab
    glove.sweep([(x-s*.009,.021,.875),(x-s*.019,.036,.851),(x-s*.027,.042,.836)],
                [.017,.018,.014],DARK,9,2,
                lambda x,y,z:weights(wrist,thumb,ease(.876,.849,z)))
    glove.sweep([(x-s*.023,.041,.841),(x-s*.034,.049,.822),
                 (x-s*.037,.049,.807),(x-s*.035,.046,.796),(x-s*.033,.044,.793)],
                [.012,.014,.013,.009,.003],COAT[PAW_FUR],10,2,thumb)
    fit(glove,(x,0,.88),(.61*ARM+.39,.65*ARM+.35,1.))


def pants(parts):
    pants = Piece('Breeches · Storm canvas','Hip')
    parts.append(pants)
    # Round off the seat where the two thigh sections meet.
    pants.puff((0,-.006,.895),(.051,.099,.059),shade(TROUSER,.75),14,8)
    join = {}
    for s,lab in SIDES:
        x = HIP*s
        thigh,knee = 'Thigh'+lab,'Knee'+lab
        def bind(x,y,z):
            if z<.685:
                return weights(knee,thigh,ease(.475,.59,z))
            # Bind adductors to each thigh up to the crotch. Share the pelvis only at
            # the seam and seat.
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
        for z,rx,ry in spline(path,2):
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
    boot.stack([(.009,.059,.146,.072),(.012,.068,.149,.072),
               (.024,.069,.149,.072),(.032,.068,.149,.072),(.037,.061,.146,.072)],
               [SOLE,SOLE,DARK,WORN,SHAFT],24,x=x,power=.73,warp=toe)
    boot.puff((x,-.031,.012),(.065,.048,.012),SOLE,14,5,.46)
    for y,w in [(.076,.058),(.112,.061),(.15,.059),(.182,.05)]:
        boot.puff((x,y,.011+.011*ease(.146,.199,y)),(w,.019,.008),SOLE,9,4,.42)
    boot.stack([(.026,.062,.145,.072),(.042,.066,.144,.072),
                (.061,.065,.141,.07),(.084,.063,.113,.047),
                (.099,.056,.083,.022),(.123,.052,.065,.004),
                (.151,.047,.053,.002),(.182,.042,.045,0)],
                HIDE,22,x=x,power=.79,steps=2,warp=toe)
    def fold(p,t,a):
        p.z+=.006*sin(2*a+9*t)+.003*cos(a*3+12*t)
        return p
    boot.stack([(.112,.048,.055),(.131,.054,.059),(.145,.048,.052),
                (.154,.046,.052),(.168,.051,.053),(.178,.047,.050),
                (.212,.049,.052),(.261,.058,.06),(.292,.061,.064),
                (.351,.068,.071),(.393,.065,.069),(.432,.066,.069)],
                SHAFT,18,x=x,steps=2,warp=fold)
    boot.stack([(.377,.065,.068),(.382,.075,.078),(.393,.076,.078),
                (.428,.073,.075),(.451,.076,.077),(.455,.07,.071),
                (.453,.059,.06)],
               [shade(HIDE,.55),HIDE,WORN,HIDE,HIDE,WORN,DARK],20,x=x,warp=fold)
    straps = cut([(.257,.059),(.322,.067)],[(.211,.052)],
                 [(.341,.069),(.274,.062),(.188,.049)],[(.328,.069)])
    for z,w in straps:
        boot.stack([(z-.013,w,w+.003),(z-.009,w+.004,w+.006),
                    (z+.009,w+.004,w+.006),(z+.013,w,w+.004)],HIDE,18,x=x)
        center = V((x+s*(w+.006),.013,z))
        buckle(boot,center,.016,.015,(-s*Y,Z),.0026)
    heel = [(x+.052*cos(a),-.007+.052*sin(a),.090-.014*sin(a))
            for a in [pi+pi*i/16 for i in range(17)]]
    boot.sweep(heel,.0032,shade(WORN,.82),6)
    boot.sweep([(x,-.069,.07),(x,-.065,.126),(x,-.047,.201),(x,-.070,.357),
               (x,-.066,.410)],(.012,.004),HIDE,7,2,guide=X,power=.54)
    # The vamp seam follows the actual toe rather than an idealized arc.
    surface = BVHTree.FromPolygons(boot.vertices,boot.faces)
    edge = []
    for i in range(19):
        a = i/9-1
        p = surface.ray_cast(V((x+.058*a,.139-.048*a*a,.26)),-Z)[0]
        edge.append(p+Z*.0012)
    boot.sweep(edge,.0033,shade(WORN,.91),6)
    boot.sweep([p+.002*Z for p in edge],.0015,shade(THREAD,.72),5)
    if HUNTER:
        # Waxed linen cord wrapped round the short boot shaft.
        for sign in (-1,1):
            wrap = []
            for i in range(49):
                a = sign*i*pi/12
                h = .202+.15*i/48
                r = .052+.019*i/48
                wrap.append((x+r*cos(a),(r+.004)*sin(a),h))
            boot.sweep(wrap,(.012,.005),shade(WEAVE,1+.1*sign),7,guide=Z)
    elif IRIS:
        # Double-crossed front lacing on narrow riding boots.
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
