"""Bell, vane and windlass in Godot metres. Match the waylight's lamp,
post, arm and foot positions. Keep one painted surface per object.
"""
import sys
from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

sys.path.insert(0, str(Path(__file__).resolve().parent))
from canopy_mesh import Form, V, X, Y, Z, begin, save, blend, tint
from outpost import (beam, storm_lamp, string, LONG, ACROSS, IRON, LENS, HEMP,
                     WOOD, CUT, WET, STEEL, TARNISH, GOLD)

BLACK = '483a31'
BRONZE = 'c0884e'
BRIGHT = 'eeb865'
ROPE = 'aa855b'
MARK = 'd69b49'
SIDES = (-1, 1)
rng = Random(8024)


def bolt(m, p, normal, r=.031):
    """A hammered head with a little brass showing through."""
    m.lathe(p, [(r, -.011), (r, .006), (.68*r, .48*r), (.12*r, .53*r)],
            lambda u, v: blend(STEEL, BRIGHT, v*v), IRON, 7, normal)


def stroke(m, a, b, normal, width):
    """Thin uneven stripes of ochre. Fade the paint along the cut edges."""
    side = normal.cross(b-a).normalized()
    def paint(u, v):
        uneven = .86+.15*cos(v*15.1+u*2.8+a.x*11.)
        return a.lerp(b, v) + side*((u-.5)*width*(.43+.6*sin(pi*v))*uneven)
    def pigment(u,v):
        return tint(MARK, .79+.3*cos(v*19.5+u*7.+a.z*6.))
    m.grid(1, 6, paint, pigment, HEMP, flip=True)


def stain(m):
    """Rain splash and tannin collecting around the foot of each object."""
    for i, (x,z,y) in enumerate(m.points):
        if y < .248:
            wet = max(0.,min(1.,y*4.03+.053*cos(z*37.)+.046*sin(x*21.-z*15.)))
            r,g,b,_ = m.colors[i]
            m.colors[i] = (r*(.29+.71*wet),g*(.27+.73*wet),b*(.3+.7*wet),1.)


def sprig(m, foot, normal, height):
    """Carpenter's mark shared by the bell tower and weather post."""
    side = Y.cross(normal)
    stroke(m, foot, foot+Y*height, normal, height*.07)
    for i in range(3):
        p = foot+Y*height*(.27+.234*i)
        for sign in SIDES:
            end = p+(side*sign+Y)*height*(.194-.032*i)
            stroke(m, p, end, normal, height*.066)


def upright(m):
    """Keep one face flat for the painted mark. Fit iron sleeves separately."""
    rows = [.137,.409,.49,.723,1.15,1.54,1.89,2.154,2.331,2.647]
    profile = [(1.,.79),(1.,-.79),(.98,-.89),(.92,-.97)]
    for i in range(3):
        profile += [(z,-x) for x,z in profile[-4:]]
    def trunk(u,v):
        x,z = profile[round(16*u)]
        i = round(v*(len(rows)-1))
        hewn = .998+.018*sin(i*2.12+u*41.)-.05*(i==3 and x<-.8)
        return V((x*.129*hewn,rows[i],z*.123*hewn))
    def grain(u,v):
        edge = .21 if round(16*u)%4==2 else .0
        weight = .73+.29*v+edge+.049*sin(u*tau*6.+17.*v)
        return tint('ac865f',weight)
    m.grid(16,len(rows)-1,trunk,grain,LONG,.324,loop_u=True)


def post(m, alarm):
    upright(m)
    beam(m, (.0,-.032,.0), (.0,.394,.0), .302,.296,'725d4b',IRON,bevel=.02)
    beam(m, (.0,-.023,.0), (.0,.089,.0), .364,.362,BLACK,IRON)
    beam(m, (.0,.363,.0), (.0,.405,.0), .309,.301,STEEL,IRON,low=True)
    for n in (X,-X,Z,-Z):
        for sign in SIDES:
            bolt(m, n*.151+Y*.307+Y.cross(n)*.083*sign, n)
            bolt(m, n*.152+Y*.108+Y.cross(n)*.107*sign, Y,.022)
    for sign in SIDES:
        d = sign*Z
        sprig(m, d*.127+Y*1.17, d, .419)
        if alarm or sign==1:
            beam(m, (.045*sign,1.847,.0), (.509*sign,2.342,.0), .102,.136,CUT)
    beam(m, (-1.042 if alarm else -.102,2.373,.0), (1.046 if alarm else .947,2.365,.0),
         .171,.184, WOOD, bevel=.018)
    for sign in SIDES:
        if not alarm and sign < 0:
            continue
        for d in (Z,-Z):
            bolt(m, X*(.207*sign)+Y*2.021+d*.07,d,.023)
            bolt(m, X*(.395*sign)+Y*2.224+d*.07,d,.023)
    storm_lamp(m)


def belfry(m):
    """Overlap three rows of copper shingles per slope and vary the patina."""
    for sign in SIDES:
        beam(m, (.936*sign,2.37,.0), (.996*sign,2.37,.0), .199,.217,STEEL,IRON)
        beam(m, (.817*sign,2.494,-.424), (.817*sign,2.494,.424), .127,.117, WET)
        beam(m, (.0,2.253,.128*sign), (.0,2.508,.128*sign), .223,.039, STEEL,IRON)
        for x, y in [(.0,2.386),(.955,2.365),(-.955,2.37),(.288,2.37),(-.288,2.37)]:
            p = V((x,y,(.148 if x==.0 else .11 if abs(x)>.9 else .093)*sign))
            bolt(m, p, Z*sign,.037)
        for i in range(3):
            width = .75-.223*i
            beam(m, (-width,2.687+i*.134,.212*sign), (width,2.687+i*.134,.212*sign),
                 .133,.088,'896745',low=True)
        sprig(m, Z*(.26*sign)+Y*2.651, Z*sign, .306)
        for d in SIDES:
            p = V((.051*d,2.661,.26*sign))
            stroke(m,p,p+X*d*.244+Y*.132,Z*sign,.021)
            stroke(m,p+X*d*.143+Y*.078,p+X*d*.36+Y*.08,Z*sign,.015)
        beam(m, (-.798,2.54,.256*sign),(.798,2.54,.256*sign),.162,.103,CUT)
        for d in SIDES:
            beam(m, (d*.783,2.514,.288*sign), (.0,3.039,.288*sign),.109,.101,WOOD)
    for side in SIDES:
        def slope(t,z,h):
            return V((side*t,3.032-.539*t+h,z))
        for z in [-.345,.0,.345]:
            beam(m, slope(-.027,z,.0),slope(1.029,z,.0), .105,.112,'896b50')
        for row in range(3):
            bottom = 1.098-.358*row
            top = max(.0,bottom-.409)
            edges = [-.458,-.166,.143,.457] if row%2==0 else [-.46,-.268,.019,.324,.459]
            for i in range(len(edges)-1):
                u, v = edges[i]+.002, edges[i+1]-.002
                h = .083+.017*row+rng.uniform(-.004,.004)
                end = bottom+rng.uniform(-.015,.016)
                metal = blend('33504a','846f52',rng.random()**2)
                beam(m, slope(top,(u+v)*.5,h), slope(end,(u+v)*.5,h),
                     .049,v-u,metal,IRON,bevel=.008,low=True)
                beam(m, slope(end,u,h), slope(end,v,h), .029,.053,'9f8057',IRON,low=True)
                if i>0:
                    beam(m, slope(top,u,h+.022), slope(end,u,h+.022),
                         .021,.015,'497365',IRON,low=True)
    # Weather cap folded over the joint, pinned through the gable ends.
    beam(m, (.0,3.147,-.482), (.0,3.147,.482), .135,.104,'87734c',IRON, bevel=.028)
    for sign in SIDES:
        bolt(m, Z*(.48*sign)+Y*3.148,Z*sign,.045)


def bell():
    m = Form('alarm_bell',(LENS,))
    post(m, True)
    belfry(m)
    base = V((-.686,1.46,.0))
    # Extend the clapper and line into the recessed lip for views from below.
    profile = [(.071,.494),(.169,.443),(.202,.31),(.214,.204),(.254,.092),
               (.315,.008),(.356,-.009),(.374,-.004),(.374,.019),
               (.361,.046),(.302,.095),(.271,.158),(.232,.369),
               (.226,.441),(.211,.483),(.163,.516),(.087,.533),(.082,.557),(.0,.563)]
    def patina(u,v):
        i = round(v*(len(profile)-1))
        if i < 6:
            return tint(TARNISH,.46)
        if i in (6,7,8,9,14,15,16):
            return tint(BRIGHT,.43+rng.random()*.28)
        return blend('8f6031','34463f',rng.random()**1.45)
    m.lathe(base, profile,patina,IRON,26)
    for y, r, w in [(.063,.337,.012), (.116,.296,.009), (.15,.273,.008),
                    (.393,.231,.009), (.421,.232,.01), (.514,.164,.006)]:
        m.hoop(base+Y*y, Y,r,w,BRIGHT,IRON,24,4)
    # An interlacing band, in relief just proud of the bell's waist.
    for sign in SIDES:
        def emboss(u,v):
            h = .271+.073*sign*cos(8*tau*u)+.015*(v-.5)
            r = .279-.185*(h-.158)
            return base+Y*h+(X*cos(tau*u)+Z*sin(tau*u))*r
        m.grid(104,1,emboss,BRIGHT,IRON,loop_u=True,flip=True)
    for i in range(8):
        d = cos(tau*i/8)*X+sin(tau*i/8)*Z
        bolt(m,base+Y*.273+d*.252,d,.023)
    m.lathe(base,[(.069,.545),(.074,.581),(.054,.611),(.0,.616)],GOLD,IRON,12)
    m.hoop(base+Y*.656, Z, .079,.021,STEEL,IRON,14,6)
    m.hoop(base+Y*.77, X, .079,.021,STEEL,IRON,14,6)
    m.lathe(base,[(.019,-.115),(.061,-.071),(.074,-.036),(.039,.021),(.037,.39)],
            STEEL,IRON,10)
    # A frayed bell-pull with a stopper knot.
    end = base+V((-.024,-.782,.061))
    path = [base.lerp(end,i/29)+X*.009*sin(i*.32) for i in range(30)]
    string(m,path,.026,.139)
    for j in range(3):
        m.hoop(end+Y*(.026*j),Y,.034,.018,ROPE,HEMP,10,5)
    for i in range(12):
        d = X*cos(tau*i/12)+Z*sin(tau*i/12)
        m.vein((end+d*.012,end+d*.014-Y*.048,end+d*.045-Y*rng.uniform(.097,.156)),
               lambda v:.013-.01*v,ROPE,HEMP,4)
    stain(m)
    m.export((-2.56,0.,.0),contact_radius=.156)


def weathercock(m):
    """Point the vane into the valley breeze independently of the lamp arm."""
    m.lathe(Y*2.565,[(.177,.0),(.187,.006),(.187,.099),(.164,.119),(.103,.16),
                     (.063,.203),(.052,.296),(.043,.486),(.013,.665)],STEEL,IRON,8)
    for y,r in [(2.615,.183),(2.682,.164),(2.828,.064),(3.151,.055)]:
        m.hoop(Y*y,Y,r,.012,GOLD,IRON,12,5)
    m.orb(Y*3.238,(.092,.096,.092),BRIGHT,IRON,12,8)
    axis = (X*.752+Z*.659).normalized()
    normal = axis.cross(Y)
    p = Y*3.031
    m.lathe(p,[(.063,-.151),(.101,-.127),(.096,.097),(.051,.124),(.036,.202)],
            TARNISH,IRON,10)
    m.lathe(p,[(.038,-.729),(.032,.743),(.006,.772)],STEEL,IRON,8,axis)
    for side in SIDES:
        bolt(m,p+normal*.093*side,normal*side,.033)
        for a in [.114,.332,.582]:
            m.hoop(p+axis*(a*side),axis,.036,.011,BRIGHT,IRON,9,5)
    def point(x,y,z):
        return p+axis*x+Y*y+normal*z
    for s in SIDES:
        # Each fin is folded down the spine to catch a moving highlight.
        tip = point(-1.098,.0,.0)
        corner = point(-.566,.188*s,.0)
        for side in SIDES:
            def head(u,v):
                root = point(-.657+.091*v,.188*s*v,.062*side*(1.-v))
                return tip.lerp(root,.001+.999*u)
            def brass(u,v):
                return BRIGHT if v==1. else blend('825125','534739',u)
            m.grid(2,5,head,brass,IRON,flip=s*side<0)
        beam(m,tip,corner,.016,.014,BRIGHT,IRON,normal,low=True)
        # Overlap red copper plates like fletching and edge the fin in worn gold.
        for k in range(3):
            start = .322+.15*k
            shade = blend('7b2c16','ae522b',.16+.25*k)
            def feather(u,v):
                return point(start+.151*u+.163*v,s*(.011+v*(.155+.021*k)),.01*(1.-u))
            m.grid(3,2,feather,lambda u,v: blend(shade,GOLD,.19*v+.13*u),IRON,flip=s<0)
            beam(m,feather(.0,.0),feather(.0,1.),.012,.012,GOLD,IRON,normal,low=True)
            beam(m,feather(.0,1.),feather(1.,1.),.013,.013,BRIGHT,IRON,normal,low=True)
            if k==2:
                beam(m,feather(1.,.0),feather(1.,1.),.021,.024,BRONZE,IRON,normal,low=True)


def vane():
    m = Form('wind_vane',(LENS,))
    post(m,False)
    weathercock(m)
    # Slip a few turns on the forged peg to give the coil an uneven bottom.
    peg = V((-.136,1.433,.011))
    m.lathe(peg,[(.062,-.018),(.052,.016),(.029,.024),(.025,.185),
                 (.054,.196),(.042,.223),(.0,.223)],STEEL,IRON,9,-X)
    path = []
    for i in range(145):
        u = i/144
        t = tau*4*u
        s = sin(t)
        x = -.175-.119*u+.087*s-.107*sin(.5*t)**2
        y = 1.474-(.406+.029*cos(.25*t))*(1.-cos(t))
        z = .02+s*(.151+.064*sin(.5*t)**2)+.027*cos(t)
        path.append(V((x,y,z)))
    string(m,path,.031,.199)
    string(m,[path[-1],V((-.349,1.409,.063)),V((-.369,1.315,.101)),
              V((-.365,1.217,.127)),V((-.371,1.132,.102))],.029)
    # Lash the joint and brace together. Wrap the end grain separately at the lamp hook.
    def bend(q):
        return abs(q)**.49*(1 if q>0 else -1)
    for k in range(3):
        points = []
        for i in range(47):
            u = i/46
            a = u*tau*2
            x = bend(cos(a))
            z = bend(sin(a))
            if k==0:
                points.append(V((x*.144,2.176+.098*u+.038*x,.141*z)))
            else:
                x0 = .278 if k==1 else .768
                points.append(V((x0+.085*u-.029*x,2.369+.102*x,.108*z)))
        string(m,points,.024,.148)
    for sign in SIDES:
        string(m,[V((.12,2.214,.088*sign)),V((.12,2.214,.131*sign)),
                  V((.184,2.247,.132*sign)),V((.235,2.284,.123*sign)),
                  V((.298,2.318,.11*sign)),V((.31,2.386,.078*sign))],.022,.142)
    stain(m)
    m.export((.0,.0,.0),contact_radius=.141)


def ratchet(m,hub):
    """Six forged spokes, a directional toothed rim and a keeper pawl."""
    axis = -X
    center = hub+axis*.482
    m.lathe(center,[(.145,-.022),(.169,-.022),(.178,-.017),(.178,.013),
                    (.173,.02),(.145,.02),(.139,.017),(.139,-.021)],
            STEEL,IRON,28,axis)
    for k in range(6):
        d = Y*cos(tau*k/6)+Z*sin(tau*k/6)
        beam(m,center,center+d*.151,.034,.028,'745949',IRON,X,low=True)
        bolt(m,center+d*.153+axis*.018,axis,.011)
    for k in range(16):
        angle = tau*k/16
        d = Y*cos(angle)+Z*sin(angle)
        t = X.cross(d)
        beam(m,center+d*.174,center+d*.202+t*.008,.029,.036,'916845',IRON,X,low=True)
    # Stopper lands between teeth on a short pivot through the back stay.
    beam(m,center+V((.0,-.164,-.193)),center+V((.0,-.042,-.176)),
         .042,.048,STEEL,IRON,X,low=True)
    m.lathe(center-Y*.144-Z*.19,[(.018,-.125),(.018,.023),(.024,.034),(.0,.036)],GOLD,IRON,7,axis)
    m.lathe(center,[(.056,-.036),(.061,.004),(.058,.029),(.033,.042),
                    (.03,.081),(.015,.094)],STEEL,IRON,12,axis)
    for h in [.012,.068]:
        m.hoop(center+axis*h,axis,.058 if h==.012 else .039,.007,BRIGHT,IRON,12,4)
    # The free-spinning grip and the axle are both held with brass caps.
    start = center+axis*.071
    hand = start+V((.0,-.149,.153))
    beam(m,start,hand,.062,.044,'77543b',IRON,X)
    bolt(m,start+axis*.02,axis,.036)
    m.lathe(hand,[(.021,-.026),(.039,-.018),(.037,.035),(.022,.042),
                  (.031,.137),(.04,.142),(.033,.159),(.0,.161)],GOLD,IRON,10,axis)
    m.lathe(hand,[(.028,.035),(.034,.041),(.029,.069),(.035,.132),(.032,.14)],
            CUT,ACROSS,10,axis)


def rope_drum(m,hub):
    """Wind one helix around the drum and secure the end to the front cleat."""
    m.lathe(hub,[(.052,-.488),(.059,-.344),(.193,-.317),(.202,-.257),(.202,.257),
                 (.193,.317),(.059,.344),(.059,.483),(.046,.497),(.0,.501)],
            WET,ACROSS,22,X)
    for sign in SIDES:
        m.lathe(hub,[(.195,.252),(.232,.256),(.247,.265),(.247,.295),
                     (.235,.302),(.074,.302),(.067,.327)],STEEL,IRON,24,X*sign)
        m.hoop(hub+X*(.282*sign),X,.244,.006,GOLD,IRON,24,4)
        for k in range(8):
            d = Y*cos(tau*k/8)+Z*sin(tau*k/8)
            bolt(m,hub+X*(.304*sign)+d*.207,X*sign,.012)
    m.lathe(hub,[(.06,.412),(.08,.426),(.08,.447),(.056,.46),(.046,.48),
                 (.023,.494),(.0,.495)],STEEL,IRON,8,X)
    bolt(m,hub+X*.482,X,.033)
    m.hoop(hub+X*.454,X,.062,.009,BRONZE,IRON,14,4)
    # Adjacent strands nest in one another. Darken the occluded roots.
    def turn(u,v):
        a = tau*12*v+1.52
        d = Y*cos(a)+Z*sin(a)
        t = (u*1.2-.1)*pi
        lay = tau*(1.05*u+v*124)
        radius = .025+.002*cos(lay)
        center = (v-.5)*.545+.0023*sin(28.*v)
        packing = .219+.003*sin(32.*v)+.0015*cos(21.*a)
        return hub+X*(center+radius*cos(t))+d*(packing+radius*sin(t))
    def flax(u,v):
        wear = .83+.17*cos(v*16.)+.081*cos(v*43.)
        light = .26+.68*sin(u*pi)+.27*cos(tau*(1.05*u+v*124))
        return tint(ROPE,max(.12,light*wear*rng.uniform(.89,1.18)))
    m.grid(5,480,turn,flax,HEMP)
    # Belaying cleat with two through-bolts on the front stretcher.
    for s in SIDES:
        m.lathe((s*.077,.16,.398),[(.025,.0),(.022,.083),(.019,.105)],
                TARNISH,IRON,7,Z)
        bolt(m,V((s*.077,.16,.494)),Z,.019)
    m.vein([(-.158,.171,.524),(-.129,.166,.497),(-.073,.16,.485),
            (.073,.16,.485),(.129,.166,.497),(.158,.171,.524)],.02,BRONZE,IRON,8)
    end = [V((.0,.538,.191)),V((.0,.485,.224)),V((.0,.417,.267)),
           V((.0,.368,.306)),V((.0,.312,.344)),V((.0,.251,.405)),
           V((.0,.208,.454)),V((.04,.193,.486)),V((.082,.197,.474)),
           V((.113,.178,.456)),V((.113,.139,.451)),V((.066,.117,.456)),
           V((.021,.145,.49)),V((-.025,.163,.525)),V((-.054,.121,.512)),
           V((-.061,.069,.515)),V((-.059,.011,.539))]
    string(m,end,.021,.125)


def winch():
    m = Form('rope_winch',())
    hub = V((.0,.574,-.031))
    # Fit both A-frames and hardwood skids to the existing supply box footprint.
    for side in SIDES:
        x = side*.366
        beam(m,(x,.065,-.443),(x,.065,.443),.165,.135,'98704f',bevel=.019)
        beam(m,(x,.121,-.322),(x,.121,.325),.152,.19,CUT)
        for end in SIDES:
            f = V((x,.111,.333*end))
            top = V((x,.733,-.031))
            beam(m, f,top,.154,.137,WOOD,forward=X,bevel=.018)
            beam(m,f.lerp(top,.017),f.lerp(top,.248),.172,.152,STEEL,IRON,X)
            d = V((.0,abs((top-f).z),end*(top.y-f.y))).normalized()
            bolt(m, f.lerp(top,.155)+d*.086, d)
        beam(m,(x,.574,-.204),(x,.574,.153),.079,.164,STEEL,IRON,X)
        for z in [-.204,.153]:
            bolt(m,V((x,.574,z)),Z*(1 if z>0 else -1),.031)
        z = side*.311
        beam(m,(-.509,.121,z),(.509,.121,z),.172,.208,WOOD,bevel=.018)
        for s in SIDES:
            bolt(m,X*.242*s+Y*.138+Z*.416*side,Z*side)
            p = X*.027*s+Y*.116+Z*.419*side
            stroke(m,p,p+X*.145*s,Z*side,.015)
            for dy in SIDES:
                stroke(m,p,p+X*.059*s+Y*.037*dy,Z*side,.016)
    for x in (-.191,.0,.192):
        beam(m,(x,.147,-.312),(x,.147,.312),.187,.102,'936f54')
    rope_drum(m,hub)
    ratchet(m,hub)
    stain(m)
    m.export((2.48,.0,.0),contact_radius=.107)


if __name__ == '__main__':
    begin()
    bell()
    vane()
    winch()
    save('lookouts')
