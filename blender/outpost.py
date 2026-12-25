"""Watch hut in Godot metres, Y up and +Z out the door. U selects material.
V controls texture offset, lamp intensity or hem motion.
"""
import random
import sys
from math import cos, sin, pi, tau, sqrt
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from canopy_mesh import Form, V, X, Y, Z, begin, save, blend, tint

LONG, ACROSS, RAFTER, IRON, FLAME, CLOTH, STONE, HEMP, MOSS, PANE, LENS, IVY = range(12)
EARTH = '6e6138'
LICHEN = '899144'
WOOD = 'a9957e'
CUT = 'cab397'
WET = '827872'
DARK = '443a34'
STEEL = '807467'
TARNISH = '523d30'
GOLD = 'b88d59'
PLASTER = 'ddd0c2'
rng = random.Random(92377)


def beam(m, start, end, width, depth, colour, kind=None, forward=Z, bevel=None, light=1., low=False):
    """A sawn timber or dressed stone, hand worn on the exposed arrises."""
    a, b = V(start), V(end)
    delta = b-a
    long = delta.normalized()
    if abs(long.dot(forward)) > .96:
        forward = Y
    side = long.cross(forward).normalized()
    outward = side.cross(long)
    w, d = width/2., depth/2.
    e = min(w*.31, d*.31, delta.length*.16, bevel if bevel else .018)
    if kind is None:
        kind = max((LONG, ACROSS, RAFTER), key=lambda i: abs(long[(1,0,2)[i]]))
    # Split the bevel normal from the big flat planes.
    corners = [(w,-d+e), (w-e,-d), (-w+e,-d), (-w,-d+e),
               (-w,d-e), (-w+e,d), (w-e,d), (w,d-e)]
    profile = []
    for k, (x, z) in enumerate(corners):
        px, pz = corners[k-1]
        if not low and k%2 == 0:
            h = min(.24, e/max(.0001, abs(x-px)+abs(z-pz)))
            profile.extend([(px+(x-px)*h, pz+(z-pz)*h), (x+(px-x)*h, z+(pz-z)*h)])
        profile.append((x, z))
    seed = rng.random()
    variable = rng.uniform(.87, 1.093)*light
    rough = .43 if kind < IRON else .20
    p = []
    for x, z in profile:
        q = rng.uniform(-1., 1.)
        p.append((x+q*rough*e*.35, z+q*rough*e*.48))
    ends = [(0.,.94), (e*.75,1.), (delta.length-e*.75,1.), (delta.length,.94)]
    def pattern(u, v):
        x, z = p[round(u*len(p))]
        height, k = ends[round(v*3)]
        return a + long*height + side*(x*k) + outward*(z*k)
    def paint(u,v):
        x, z = profile[round(u*len(p))]
        edge = abs(x)>w-e*1.3 and abs(z)>d-e*1.3
        return tint(colour, variable*(1.18 if edge else .93)*(.91+.11*sin(seed*tau+u*23+v*.72)))
    m.grid(len(p),3,pattern,paint,kind,seed,loop_u=True)
    for sign,origin in [(-1,a),(1,b)]:
        def cap(u,v):
            return origin + side*((u*2-1)*(w-e*.34)*.94) + outward*((v*2-1)*(d-e*.34)*.94)
        m.grid(1,1,cap,tint(colour,variable*.82),kind,seed,flip=sign==1)


def pin(m, center, axis, size=.03):
    m.lathe(V(center), [(.001, -.013), (size, -.013), (size, size*.14),
            (size*.87, size*.43), (.0001, size*.46)], STEEL, IRON, 6, axis)


def string(m, path, radius, pitch=.21, sides=4):
    path = list(path)
    for i in range(3):
        pts = []
        length = 0.
        for j, point in enumerate(path):
            d = (path[min(j+1,len(path)-1)]-path[max(0,j-1)]).normalized()
            if j==0:
                a = d.orthogonal().normalized()
            else:
                a = (a-d*a.dot(d)).normalized()
                length += (point-path[j-1]).length
            b = d.cross(a)
            t = tau*(i/3+length/pitch)
            pts.append(point + radius*.46*(a*cos(t)+b*sin(t)))
        m.vein(pts, radius*.60, tint('997955',.69+.16*i), HEMP, sides)


def chest(m, base, scale=1., coil=False):
    # Box with end-grain boards, split lid, external bands and drop handle.
    def at(x,y,z):
        return V(base) + V((x,y,z))*scale
    def plank(a, b, w, d, c, kind=None, low=False,lit=1.):
        beam(m,at(*a),at(*b),w*scale,d*scale,c,kind,bevel=.013*scale,low=low,light=lit)
    for sign in [-1,1]:
        for row in range(4):
            y = row*.158+.088
            plank((-.503,y,sign*.372),(.503,y,sign*.372),.151,.081,WOOD,lit=1.7)
            plank((.475*sign,y,-.34),(.475*sign,y,.34),.082,.152,WET,low=True)
        plank((-.53,.672,sign*.392),(.53,.672,sign*.392),.076,.069,CUT)
        plank((sign*.488,.672,-.39),(sign*.488,.672,.39),.073,.078,CUT)
        for z in [-.41,.41]:
            plank((.475*sign,.005,z),(.475*sign,.65,z),.070,.057,WET)
            for y in [.06,.563]:
                pin(m,at(.475*sign,y,z*1.067),Z*(1 if z>0 else -1),.018*scale)
    for i in range(6):
        z = (i-2.5)*.144
        plank((-.534,.754,z),(.534,.754,z),.082,.137,WOOD)
    for side in [-1,1]:
        x = side*.342
        plank((x,.811,-.45),(x,.811,.45),.093,.032,STEEL,IRON)
        for z in [-.439,.439]:
            sign = 1 if z>0 else -1
            plank((x,.0,z),(x,.808,z),.093,.035,STEEL,IRON)
            for y in [.078,.32,.56,.74]:
                pin(m, at(x,y,z*1.044), Z*sign,.019*scale)
            pin(m, at(x,.827,z*.77), Y, .016*scale)
    plank((.0,.471,.439),(.0,.743,.439),.099,.041,STEEL,IRON)
    m.hoop(at(.0,.48,.483),Z,.071*scale,.013*scale,STEEL,IRON,16,6)
    m.hoop(at(.0,.543,.467),X,.032*scale,.017*scale,TARNISH,IRON,10,4)
    pin(m, at(.0,.702,.46), Z,.021*scale)
    if coil:
        path = []
        for j in range(202):
            t = j/201.
            q = 2.5 + t*tau*3.31
            path.append(at(-.639+.251*cos(q)+.081*t, .041+t*.171+.026*sin(q+.39), .14+.314*sin(q)))
        # Settle the coil outside the crate, trail the end toward the camera.
        path = [p-X*.169 for p in reversed(path)]
        start = path[-1]
        for j in range(1,26):
            t = j/25.
            path.append(start+scale*V((.25*t*t-.12*sin(t*pi),-.004*t,.448*t)))
        string(m,path,.033*scale,.18*scale)
        axis = (path[-1]-path[-2]).normalized()
        for j in range(3):
            m.hoop(path[-1]-axis*(j*.008+.006)*scale,axis,.034*scale,.006*scale,DARK,HEMP,10,4)
        for j in range(11):
            jitter = V((rng.uniform(-.021,.021),rng.uniform(-.019,.019),rng.uniform(-.021,.021)))
            q = path[-1]+jitter*scale
            m.vein([q-axis*.01*scale,q+(axis*.041+jitter*.56)*scale,
                    q+(axis*rng.uniform(.048,.082)+jitter*.87)*scale],
                    lambda t:.011*scale*(1.-t*.91), '957451', HEMP, 4)


def lantern(m, p):
    foot = V(p)
    for i in range(6):
        q = tau*i/6
        d = cos(q)*X+sin(q)*Z
        beam(m,foot+d*.151,foot+d*.135+Y*.358,.024,.024,STEEL,IRON,low=True)
    m.lathe(foot,[(.00,-.05),(.177,-.05),(.182,.0),(.161,.028),(.132,.04),(.138,.044)],
            STEEL,IRON,12)
    m.lathe(foot,[(.143,.333),(.169,.347),(.17,.382),(.093,.427),(.079,.5),(.01,.512)],
            TARNISH,IRON,12)
    m.lathe(foot,[(.109,.032),(.133,.05),(.128,.141),(.126,.31),(.114,.356)],'ffc776',FLAME,12,
            weight=lambda u,v:.103+.85*sin(v*pi)**3)
    m.hoop(foot+Y*.571,Z,.089,.013,GOLD,IRON,14,5)
    for h in [.06,.292]:
        m.hoop(foot+Y*h,Y,.144,.009,DARK,IRON,12,4)


def shelter():
    # Open front facing toward the arena. Eaves stand clear of the fighter.
    m = Form('lean_to', (FLAME,))
    for x in [-1.68,-.055,1.68]:
        for z in [-.86,.86]:
            if z<0 and abs(x)<1.:
                continue
            beam(m,(x,-.11,z),(x,2.43-.32*z,z),.187,.19,WOOD)
            beam(m,(x,-.06,z),(x,.309,z),.241,.241,WET)
            for y in [.075,.268]:
                pin(m,(x,y,z+.118),Z,.024)
    for i in range(14):
        x = (i-6.5)*.235
        beam(m,(x,.01,-.836),(x,2.71+rng.uniform(-.022,.054),-.836),.226,.076,WOOD)
    for y in [.126,1.75,2.51]:
        for z in [-.92,-.777]:
            beam(m,(-1.79,y,z),(1.79,y,z),.18,.09,WET)
            for x in [-1.55,-.78,0.,.78,1.55]:
                pin(m,(x,y,z-.043),-Z)
    for side in [-1,1]:
        for j in range(7):
            z = (j-3)*.231
            if side<0 and j > 2:
                continue
            x = side*1.681
            beam(m,(x,-.01,z),(x,2.442-.315*z,z),.223,.081,WOOD,forward=X)
        for y in [.121,.911,1.99]:
            x = side*1.779
            beam(m,(x,y,-.956),(x,y,.951),.097,.162,WET)
            for z in [-.82,0.,.82]:
                pin(m,(x+side*.048,y,z),X*side,.033)
        beam(m,(side*1.664,1.478,.872),(side*1.141,2.087,.872),.135,.147,WOOD)
        beam(m,(side*1.669,1.502,.825),(side*1.669,2.32,.223),.132,.139,WOOD)
        pin(m,(side*1.66,1.525,.955),Z,.027)
        pin(m,(side*1.266,1.936,.948),Z,.027)
    # Diagonal tie, framed store-room, open loading bay.
    beam(m,(-1.66,.92,-.735),(.02,2.49,-.735),.135,.117,WET)
    beam(m,(-1.76,2.045,.842),(1.804,2.045,.842),.211,.194,WOOD)
    beam(m,(-1.88,2.19,1.138),(1.9,2.174,1.138),.136,.151,WET)
    for x in [-1.67,-.05,1.67]:
        pin(m,(x,2.05,.938),Z,.044)
    beam(m,(.136,.0,.857),(.136,2.02,.857),.13,.148,WOOD)
    beam(m,(1.515,.0,.857),(1.515,2.02,.857),.13,.148,WOOD)
    for x in [.049,1.594]:
        beam(m,(x,.0,.82),(x,1.96,.82),.083,.065,WOOD,low=True)
    beam(m,(.059,2.049,.962),(1.614,2.049,.962),.16,.086,WOOD)
    for x in [.136,1.512]:
        pin(m,(x,2.049,1.004),Z)
    for i in range(6):
        x = (i-2.5)*.668
        beam(m,(x,2.798,-1.166),(x,2.064,1.247),.127,.141,WET)
    for j in range(6):
        z = 1.042-j*.408
        for i in range(13):
            x = (i-6)*.3+rng.uniform(-.009,.009)
            y = 2.687-z*.301+rng.uniform(-.012,.009)
            beam(m,(x,y+.054,z-.302),(x+rng.uniform(-.009,.009),y-.054,z+rng.uniform(.279,.387)),
                 rng.uniform(.287,.303),rng.uniform(.058,.074),blend(WET,WOOD,rng.uniform(.14,.78)),low=True)
            if (j==0 or i%4==2) and rng.random()<.84:
                pin(m,(x+.051,y+.013,z+.136),Y,.012)
    beam(m,(-1.951,3.083,-1.253),(1.95,3.078,-1.253),.14,.251,WET)
    for x in [-1.69,-.56,.535,1.688]:
        beam(m,(x,3.153,-1.39),(x,3.157,-1.12),.109,.027,STEEL,IRON)
        pin(m,(x,3.17,-1.248),Y,.032)
    chest(m,(-.883,.00,.48))
    chest(m,(-1.211,.81,.126),.492)
    lantern(m,(-.802,1.18,.839))
    string(m,[V((-.802,1.819+i*.041,.839)) for i in range(8)],.015,.19)
    m.export((0,0,0),contact_radius=.72)



def banner(m, origin, width, length, seed=124):
    # Full cloth with opposing wave phases at each corner and a ragged hem.
    p = V(origin)
    rand = random.Random(seed)
    rod = p+Z*.044
    beam(m,rod-X*width*.642, rod+X*width*.642, .058*width,.062*width, STEEL,IRON)
    for sign in [-1,1]:
        a = rod + X*(width*.491)*sign
        m.hoop(a,X,.057*width,.023*width,GOLD,IRON,14,6)
        beam(m,a-Y*width*.131, a+Y*width*.107,.105*width,.063*width,GOLD, IRON)
        pin(m, a+Y*width*.062+Z*width*.031, Z,.021*width)
    cuts = [rand.uniform(-.026,.016) for _ in range(57)]
    for i in range(17):
        j = rand.randint(0,56)
        cuts[j] -= rand.uniform(.0,.136)
    def length_at(u, v):
        # Sample wind by hanging length. Adjacent threads can differ by half a metre.
        cut = cuts[round(u*56)]-.132*abs(.42-u)+.032*sin(13*u)
        return v*(1.+max(-.223,cut)*v**2.86)
    def point(u,v):
        t = length_at(u,v)
        crease = sin(11.*u-2.*t)+.29*sin(21.*u+4*t)+.14*sin(37.*u+2.7*t)
        dip = .149*(sin(pi*u)**.6)*cos(t*4.)*width
        x = width*((u-.5)*(1.-.109*sin(t*3.4))-.096*sin(t*5.)*t)
        y = -length*t-dip
        z = width*(.104*crease*(.33+t)+.106*sin(t*6.4)*t+.091*t+.045)
        return p+V((x,y,z))
    def dye(u,v):
        selvedge = abs(abs(u-.5)-.449)<.019
        factor = .58+.28*v+.08*sin(11*u+2.5*v)+.06*sin(35*u+7*v)
        if selvedge:
            factor *= .71
        return tint('f7dcc4',factor)
    start = len(m.faces)
    m.grid(56,21,point,dye,CLOTH,weight=length_at,flip=True)
    # Unravelled holes near the tip, all in geometry for opaque depth and shadows.
    torn = [rand.randint(0,55) for _ in range(18)]
    m.faces[start:] = [q for i,q in enumerate(m.faces[start:])
                       if not (i//56 in (17,18,19) and i%56 in torn and rand.random()<.32)]


def waylight():
    """A lashed oak upright and a six-light, oil-burning storm lantern."""
    m = Form('waylight',(LENS,))
    # Chased foot, wedge-cut post, crossbeam, two half-laps and a brace.
    beam(m,(0.,-.027,0.),(-.012,2.686,.009),.258,.247,'92785a',bevel=.023)
    beam(m,(0.,-.061,0.),(0.,.397,0.),.297,.284,'635343',IRON,bevel=.021)
    beam(m,(0.,-.011,0.),(0.,.056,0.),.312,.302,'544637',IRON)
    # Broken ochre lichen patches creep onto the iron collar at the join.
    for j in range(4):
        n = X*cos(j*pi*.5)+Z*sin(j*pi*.5)
        t = Y.cross(n)
        for k in range(7):
            w = rng.uniform(.014,.068)
            p = n*.145+t*rng.uniform(-.119,.119)+Y*rng.uniform(.011,.078)
            m.orb(p,(w,rng.uniform(.017,.045),w*.62),
                  blend('9b8d44','685f2d',rng.random()),MOSS,6,3)
    beam(m,(-.087,2.371,0.),(.929,2.355,0.),.167,.181,'a79070',bevel=.019)
    beam(m,(.041,1.782,.007),(.526,2.332,.007),.107,.123,CUT)
    for i in range(4):
        t = tau*i/4
        normal = X*cos(t)+Z*sin(t)
        tangent = Y.cross(normal)
        for s in [-1,1]:
            for y in [.105,.322]:
                rivet = normal*.151 + Y*y + tangent*.082*s
                pin(m,rivet,normal,.026)
                m.orb(rivet+normal*.011,(.018,.018,.018),GOLD,IRON,6,4)
    for s in [-1,1]:
        for x,y in [(.19,1.962),(.416,2.2)]:
            pin(m,(x,y,.007+s*.063),Z*s,.024)
    # Rope lies flat over each face, leaving exposed grain at the corners.
    def turns(count):
        n = 32*count
        for i in range(n+1):
            u = i/n
            a = tau*count*u+.38
            def bend(q):
                return abs(q)**.48*(1. if q>=0 else -1.)
            yield bend(cos(a)),bend(sin(a)),u
    string(m,[V((x*.149-.009,2.284+u*.169+z*.043+x*.051,z*.151)) for x,z,u in turns(3)],.029,.205)
    string(m,[V((.153+u*.079-z*.041-x*.035,2.367+x*.104,z*.114)) for x,z,u in turns(2)],.024,.157)
    for j in range(12):
        t = rng.uniform(0.,1.)
        p = V((.117+.136*t,2.32+.074*t,.112))
        q = V((rng.uniform(-.063,.058),rng.uniform(-.157,-.058),rng.uniform(.016,.03)))
        m.vein((p,p+.42*q-X*.012,p+q),lambda v: .006-.0053*v,'aa865c',HEMP,4)
    storm_lamp(m)
    m.export((4.,0.,.0),contact_radius=.148)


def storm_lamp(m):
    # Bow shackle, two chain links, crown, flared chimney and flame.
    x = .79
    m.hoop(V((x,2.284,.0)),Z,.063,.016,STEEL,IRON,14,6)
    for i,axis in enumerate((X,Z,X)):
        m.hoop(V((x,2.192-i*.054,.0)),axis,.037,.010,STEEL,IRON,10,5)
    foot = V((x,1.584,.0))
    m.lathe(foot,[(.0,-.064),(.066,-.051),(.127,-.011),(.13,.024),(.112,.032)],
            TARNISH,IRON,6)
    m.lathe(foot,[(.174,.259),(.183,.269),(.183,.296),(.08,.36),(.065,.366),
                  (.065,.4),(.071,.403),(.068,.415),(.026,.441),(.0,.456)],STEEL,IRON,12)
    m.lathe(foot,[(.111,.024),(.161,.264)],'ffd176',LENS,6)
    m.lathe(foot,[(.0,-.061),(.024,-.061),(.024,-.078),(.01,-.093),(.0,-.093)],GOLD,IRON,9)
    m.orb(foot+Y*.448,(.022,.025,.022),GOLD,IRON,8,5)
    for i in range(12):
        a = i*tau/12
        d = cos(a)*X+sin(a)*Z
        m.orb(foot+Y*.382+d*.066,(.009,.011,.009),DARK,IRON,6,3)
    for i in range(6):
        a = i*tau/6
        d = cos(a)*X+sin(a)*Z
        beam(m,foot+d*.11+Y*.014,foot+d*.163+Y*.276,.019,.021,STEEL,IRON,d,low=True)
        beam(m,foot+d*.179+Y*.293,foot+d*.079+Y*.363,.009,.009,GOLD,IRON,d,low=True)
        for h,r in [(.286,.18),(.006,.129)]:
            m.orb(foot+Y*h+d*r,(.013,.014,.013),GOLD,IRON,7,4)


def tendril(m, start, end, bow, leaves, front=1.):
    """A winding runner of ivy with separately curled and folded leaves."""
    start, end, bow = V(start), V(end), V(bow)
    def axis(u):
        return start.lerp(end,u)+bow*sin(pi*u)+X*.028*sin(tau*1.41*u)
    m.vein([axis(i/16) for i in range(17)],lambda v:.012*(1.-.68*v),'6b6338',HEMP,4)
    for j in range(leaves):
        side = -1. if j%2 else 1.
        t = (j+.21)/leaves
        tip = axis(t)
        r = rng.uniform(.139,.215)*(1.-.38*t)
        a = rng.uniform(.36,1.13)
        dy = X*(side*sin(a))-Y*cos(a)
        dx = Y*(side*sin(a))+X*cos(a)
        stem = tip+r*(dy*.12+Z*.214*front)
        m.vein([tip,stem],.005,'7f783f',HEMP,3)
        c = blend('2a4318','7f8632',rng.random())
        widths = [.035,.324,.477,.264,.376,.157,.004]
        def leaf(u,v):
            w = u*2-1
            s = round(v*6)
            x = widths[s]*w
            y = v-abs(w)*.169*(1.-v)**3
            z = -.14*abs(w)+v*.31+v*v*.19+.084*w*sin(a*9.)
            return stem + r*(dx*x+dy*y+Z*(z*front))
        def hue(u,v):
            edge = .81 if u<.5 else 1.
            vein = .41 if u==.5 else .0
            return tint(c,(.41+v*.73)*edge+vein)
        m.grid(4,6,leaf,hue,IVY,lambda u,v:t*.52+v*.38,flip=front>.0)


def guard():
    # Fit the broken rail over two outer mooring posts on the five-metre landing.
    m = Form('guardrail',(IVY,))
    for i,x in enumerate((-.954,.954)):
        h = 1.091+i*.306
        beam(m,(x,-.041,.0),(x,h,.014),.291,.323,'907a66',bevel=.029)
        beam(m,(x,-.059,.0),(x,.243,.0),.329,.356,'655547',IRON)
        for s in [-1,1]:
            d = Z*s
            for y in [.043,.18]:
                for dx in [-.091,.091]:
                    c = V((x+dx,y,.183*s))
                    pin(m,c,d,.024)
                    m.orb(c+d*.01,(.015,.016,.015),GOLD,IRON,6,3)
        for j in range(13):
            p = V((x+rng.uniform(-.141,.141),.024,rng.choice([-1,1])*.161))
            m.orb(p,(.039,rng.uniform(.015,.052),.024),rng.choice([EARTH,LICHEN]),MOSS,6,3)
    beam(m,(-1.168,.814,.217),(1.1,1.115,.203),.235,.167,'947e60',bevel=.024)
    # Split the softer sapwood. Put pale flecks on the exposed side of the break.
    for k in range(34):
        x = rng.uniform(-1.154,.77)
        y = rng.uniform(-.075,.057)+(.041 if k%6==1 else .0)
        if k%4==0:
            y = rng.choice([-.101,.103])
        dx = min(rng.uniform(.081,.41),1.09-x)
        p = V((x,.969+x*.133+y,.295-.006*x))
        m.vein((p,p+X*dx*.63+Y*dx*.08,p+X*dx+Y*dx*.128),
               lambda t: .003+.004*(1.-t), rng.choice([DARK,'4d3218','c79a60']), ACROSS,4)
    for i,x in enumerate((-.954,.954)):
        h = 1.091+i*.306
        for j in range(5):
            start = V((x+rng.uniform(-.117,.117),h-.016,.174))
            m.vein((start,start-Y*.083,start-Y*rng.uniform(.141,.251)+X*.006),
                   lambda t:.005*(1.-t*.83),DARK,LONG,4)
    # One surviving brace and a shattered lower board.
    beam(m,(-.93,.319,.083),(-.342,.876,.077),.114,.169,'a99478')
    beam(m,(.95,.671,.091),(.598,1.041,.089),.098,.154,'937250')
    for x,y in [(-.622,.626),(-.767,.49),(.747,.902)]:
        pin(m,(x,y,.161),Z,.028)
    beam(m,(-.943,.439,.174),(-.513,.283,.192),.201,.087,'847460')
    pin(m,(-.772,.397,.221),Z,.034)
    # Thin tapered shards overlap on the torn leading edge.
    for j in range(12):
        source = V((-.622,.251+.0171*j,.194+rng.uniform(-.022,.022)))
        d = V((.982,-.39,.0))
        reach = rng.uniform(.162,.395)
        m.vein((source,source+d*.154,source+d*reach+Y*rng.uniform(-.035,.036)),
               lambda t: .034*(1.-.86*t),rng.choice([CUT,'a38c71','78604e']),ACROSS,5)
    beam(m,(-.948,.536,.327),(-.954,.941,.327),.081,.041,'74543e',IRON)
    for y in [.591,.833]:
        pin(m,(-.947,y,.353),Z,.033)
    # Lash both members. Only the right post is undamaged.
    def square(a):
        return abs(a)**.399*(1 if a>=0 else -1)
    rows = []
    for j in range(88):
        u = j/87.
        q = tau*u*3.17
        rows.append(V((.954+.174*square(cos(q)),1.017+.183*u+.028*cos(q),
                       .074+.251*square(sin(q)))))
    string(m,rows,.033,.21)
    rows = []
    for j in range(66):
        u = j/65.
        q = tau*u*2.24
        rows.append(V((.727+.113*u-.037*sin(q),1.074+.136*square(sin(q)),
                       .191+.141*square(cos(q)))))
    string(m,rows,.031,.182)
    # Lichen collecting on the shaded edges of the top rail.
    for k in range(23):
        x = rng.uniform(-1.,.902)
        m.orb((x,1.085+x*.133,.198+rng.uniform(-.061,.053)),
              (rng.uniform(.021,.095),.021,.039),rng.choice([EARTH,LICHEN]),MOSS,6,3)
    tendril(m,(.927,1.099,.279),(.51,-.156,.244),(.091,.046,.097),18)
    tendril(m,(1.019,1.186,.288),(1.031,.271,.241),(.104,.0,.088),14)
    tendril(m,(.872,1.006,.287),(.957,.475,.288),(-.113,.0,.086),8)
    tendril(m,(1.107,1.39,.021),(1.209,.084,-.319),(-.047,.0,-.14),17,-1.)
    tendril(m,(.83,.95,-.123),(.382,.127,-.073),(-.041,.0,-.084),12,-1.)
    m.export((6.,0.,.0),contact_radius=.179)


def watch():
    m = Form('watchtower',(CLOTH,FLAME,PANE))
    # The lower shaft narrows as the dressed corner stones go up.
    def width(y):
        return 2.92-y*.061
    height = 11.6
    normals = [Z,X,-Z,-X]
    for index,face in enumerate(normals):
        tangent = Y.cross(face)
        def at(x,y,bump=0.):
            return Y*y+face*(width(y)+bump)+tangent*x
        def wall(u,v):
            h = v*height
            return at((u*2-1)*width(h),h)
        def tint_plaster(u,v):
            wet = 1.-abs(v**.5-.55)*1.2
            return tint(PLASTER,(.62+wet*.33+.076*sin(7*u+3*sin(v*7)))*rng.uniform(.94,1.06))
        m.grid(7,16,wall,tint_plaster,STONE,.36)
        for j in range(16):
            y = j*.724+.017
            h = width(y)
            for sign in [-1,1]:
                w = .57+.19*((j+index)%2)+rng.uniform(-.053,.041)
                beam(m,at((h-w+.071)*sign,y+.351,.008),at((h+.14)*sign,y+.351,.008),
                     .69,.26,blend('aca38f','c7b098',rng.random()),STONE,face,.09, low=True)
            if j<=2:
                n = 6+j%2
                for k in range(n):
                    a = (k/n-.5)*(h-.467)*2
                    b = ((k+1)/n-.5)*(h-.467)*2
                    beam(m,at(a+.03,y+.34,.023),at(b-.03,y+.34,.023),
                        .679,.158,blend('96907c','cfbd9c',rng.random()),STONE,face,.061,low=True)
        for j, y in enumerate([3.69,6.39,9.22]):
            high = j==2 and index in (0,3)
            span = .46 if high else .132
            lintel = y+.69
            beam(m,at(0.,y-.54,.02),at(0.,lintel,.02),2.*span,.128,'130f0d',IRON,face,low=True)
            for sign in [-1,1]:
                x = sign*(span+.068)
                beam(m,at(x,y-.53,.063),at(x,lintel,.076),.148,.206,'aa9685',STONE,face,low=True)
            beam(m,at(-span-.202,y-.59,.052),at(span+.202,y-.59,.052),.17,.362,PLASTER,STONE,face)
            if high:
                def pane(u,v):
                    return at((u-.5)*2.*span, y-.517+v*1.216,.097)
                m.grid(4,4,pane,'4a2412',PANE,weight=lambda u,v:.27+.51*sin(pi*v))
                def glass(u,v):
                    return at((u-.5)*2.*span*(1.-v), lintel+span*1.36*v,.098)
                m.grid(2,1,glass,'32170f',PANE,.29)
                for sign in [-1,1]:
                    beam(m,at((span+.067)*sign,lintel,.074),at(0.,lintel+span*1.54,.074),.145,.219,PLASTER,STONE,face)
                beam(m,at(.0,y-.56,.11),at(.0,lintel+.654,.11),.073,.07,WOOD,None,face)
            else:
                beam(m,at(-span-.159,lintel,.068),at(span+.159,lintel,.068),.14,.25,PLASTER,STONE,face,low=True)
        def loft(x,y,z=2.84):
            return Y*y + face*z + tangent*x
        beam(m,loft(-3.044,11.57),loft(3.045,11.57),.381,.41,WOOD,None,face)
        for y in [12.039,12.75,14.32]:
            beam(m,loft(-2.924,y),loft(2.919,y),.21 if y!=14.32 else .37,.287,WOOD,None,face)
        for i in range(3):
            x = (i-1.)*1.85+.04
            beam(m,loft(x,10.41,2.17),loft(x,11.475,2.812),.269,.337,WOOD)
            beam(m,loft(x,11.53,1.834),loft(x,11.53,3.125),.304,.35,WOOD)
            pin(m, loft(x,11.526,3.12),face,.082)
        for j in range(3):
            x = (j-1.)*1.84-.92
            beam(m,loft(x,11.68),loft(x,14.48),.282,.282,WOOD,None,face)
            pin(m,loft(x,12.756,3.0),face,.051)
            if j==0:
                for sign in [-1,1]:
                    beam(m,loft(x*sign,13.17),loft((x+.897)*sign,14.29),.215,.229,WET,None,face)
        # Amber light through the shutters of the timber-framed lookout.
        for bay in [-1.,0.,1.]:
            def shutter(u,v):
                return loft(bay*1.84+1.79*(u-.5),12.69+1.642*v,2.61)
            def glasslight(u,v):
                return .044+(.524+.289*cos(index*2.41+bay*3.62))*sin(pi*v**.65)**.81*(.24+.76*sin(pi*u))
            m.grid(4,4,shutter,'361d12',PANE,glasslight)
            # Leaded panes recessed in a cedar frame under the overhang.
            for muntin in [-.45,.4]:
                x = bay*1.84+muntin
                beam(m,loft(x,12.731,2.704),loft(x,14.264,2.705),.071,.093,WET,None,face,low=True)
        beam(m,loft(-2.85,13.79,2.67),loft(2.85,13.79,2.66),.089,.074,WET,None,face,low=True)
        beam(m,loft(-2.85,12.84,2.67),loft(2.85,12.84,2.68),.124,.124,WOOD,None,face,low=True)
        # Flared eaves and individually raised shingle courses.
        for j in range(12):
            y = 14.6+.19*j
            r = 3.522*(1.-j/12.)**1.36
            r1 = 3.522*(1.-(j+1)/12.)**1.36
            def slope(u,v):
                a = r+v*(r1-r)
                return loft((u*2.-1.)*a,y+v*.207,a)
            def slate(u,v):
                return tint('84867e',(.74+v*.21+rng.random()*.39))
            m.grid(13,1,slope,slate,STONE)
            beam(m,loft(-r,y,r),loft(r,y,r),.081,.089,'675f55',STONE,face,low=True)
        path = [loft(-3.538*(1.-j/12.)**1.36,14.61+j*.195,3.538*(1.-j/12.)**1.36) for j in range(13)]
        m.vein(path,.071,'bba481',STONE,7)
        beam(m,loft(-3.54,14.545,3.476),loft(3.54,14.545,3.476),.28,.26,WOOD,None,face)
    # Solid ceiling, floor and cupola finial.
    beam(m,(-2.953,11.585,.0),(2.953,11.585,.0),.25,5.8,WET)
    beam(m,(-3.46,14.458,.0),(3.46,14.458,.0),.156,6.91,WET)
    m.lathe(Y*16.77,[(.23,.0),(.15,.177),(.051,.31),(.048,1.671),(.003,1.761)],GOLD,IRON,10)
    m.orb(Y*17.359,(.204,.217,.204),STEEL,IRON)
    beam(m,(-.956,18.,0.),(1.115,18.,0.),.059,.077,STEEL,IRON)
    def tail(u,v):
        return V((-.115-.866*u+.212*u*sin(pi*v),17.751+.51*v+.087*u*cos(7*u),.041))
    m.grid(10,4,tail,GOLD,IRON)
    m.lathe((1.071,18.,0.),[(.14,-.021),(.14,0.),(.002,.31)],STEEL,IRON,5,axis=X)
    beam(m,(2.73,11.4,1.5),(4.855,11.4,1.5),.153,.161,WET)
    beam(m,(2.18,10.37,1.5),(3.61,11.37,1.5),.151,.144,WOOD)
    banner(m,(4.,11.386,1.584),1.19,5.53)
    m.export((10,0,0),contact_radius=2.)


if __name__ == '__main__':
    begin()
    box = Form('supply_chest', ())
    chest(box,(0,0,0),coil=True)
    box.export((-3,0,0),contact_radius=.169)
    shelter()
    flag = Form('windrag',(CLOTH,))
    banner(flag,(0.,0.,0.),1.397,4.73,223)
    flag.export((-7,0,4.81))
    watch()
    waylight()
    guard()
    save('outpost')
