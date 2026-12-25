"""Red kite in metres, -Z forward. In kite.gdshader, U selects rigid body,
wings or tail. V weights tail motion.
"""
from pathlib import Path
from math import pi, tau, cos, sin, sqrt
import random
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from canopy_mesh import Form, V, begin, save, X, Y, Z, tint, blend

rng = random.Random(461)
DARK, TIP = '321e15', '241e23'
BROWN, RED, GOLD = '533121', '8b3e19', 'bb6b23'
HEAD, CREAM, SHINE = 'b1a896', 'ceaf85', 'f9ebb2'
RIGID, ARM, TAIL = 0, 1, 2


def loft(m, rings, palette, steps):
    def shell(u, v):
        z, height, width, depth = rings[round(v*(len(rings)-1))]
        a = tau*u
        return V((cos(a)*width,height+sin(a)*depth,z))
    m.grid(steps,len(rings)-1,shell,palette,RIGID,loop_u=True)


def feather(m, p, q, width, tone, kind, arch=.008, twist=.0, spans=5, finger=False):
    along = q-p
    side = Y.cross(along).normalized()
    def vane(u, t):
        s = u*2.-1.
        span = width*(.44+.56*sin(t*pi*.83)**.7)
        if finger:
            span *= 1.-.74*max(.0,min(1.,(t-.47)*4.71))
        bend = .13*twist*t*t*along.length
        fall = width*.251*abs(s)*(.23+t)
        tip = 1.-max(.0,(t-.58)/.42)**2*(.008 if finger else .038)*s*s
        if t==1.:
            span *= .33 if finger else .76
        lift = -.013*abs(t-.6) if finger else .0
        sweep = .035*sin(t*pi) if finger else .0
        return p+along*(t*tip)+side*(s*span+bend)+Y*(
            arch*sin(t*pi)-fall+.017*twist*s*t+lift)+sweep*Z
    def color(u, t):
        return tint(tone(t),1.07 if u==.5 else (.84 if u==0 else .52))
    m.grid(2,spans,vane,color,kind,lambda u,v:v,flip=True)


def body(m):
    torso = [
        (-.238,.042,.033,.039),(-.183,.025,.054,.067),
        (-.104,.007,.078,.082),(-.032,.0,.085,.087),
        (.027,-.004,.079,.076),(.086,-.003,.063,.056),
        (.167,.009,.037,.029),(.211,.012,.008,.011)]
    def warm(u, v):
        back = .5+.5*sin(tau*u)
        bar = .5+.5*sin(6*pi*v+u*58.)
        copper = blend(DARK, RED, .22+.73*bar)
        cream = blend('593629',HEAD,.16+.67*bar)
        return tint(blend(cream,copper,min(1.,back+.31)),.76+.21*back)
    loft(m,torso,warm,28)
    head = [
        (-.283,.061,.015,.019),(-.266,.066,.041,.037),
        (-.237,.066,.045,.048),(-.203,.056,.047,.051),
        (-.154,.038,.057,.052),(-.098,.029,.053,.024)]
    def streak(u,v):
        a = tau*u
        c = blend(HEAD, '382f2c', .44+.43*cos(a*11.+4.*v))
        if v>.59:
            c = blend(c,BROWN,min(1.,(v-.59)*2.19))
        return tint(c,1.+.23*sin(a))
    loft(m,head,streak,26)
    nose = [(-.288,.06,.009,.012),(-.278,.065,.018,.014),(-.263,.065,.018,.012)]
    loft(m,nose,'e4ae3d',10)
    m.vein([(0.,.062,-.281),(0.,.059,-.293),(0.,.053,-.301),(0.,.039,-.303)],
           lambda v:.011*(1.-v*.94),'403330',RIGID,8)
    for s in [-1,1]:
        e = V((s*.04,.067,-.251))
        m.orb(e,(.007,.011,.018),'483329',steps=8,rings=5)
        m.orb(e+X*(s*.0047),(.004,.007,.008),'e4a238',steps=8,rings=4)
        m.orb(e+V((s*.007,.001,-.003)),(.003,.006,.005),'171414',steps=7,rings=4)
        m.orb(e+V((s*.009,.004,-.005)),(.0015,.002,.0016),SHINE,steps=6,rings=3)
        ankle = V((s*.023,-.058,.052))
        m.orb(ankle,(.019,.025,.043),BROWN,steps=8,rings=6)
        m.vein([ankle,ankle+Z*.038-Y*.01,ankle+Z*.061],.007,'e8a936',sides=6)
        for k in range(3):
            claw = ankle+Z*.054+Y*.001+X*((k-1)*.007)
            m.vein([claw,claw+Z*.009-Y*.005,claw+Z*.006-Y*.012],
                   lambda v:.004*(1.-.87*v),DARK,sides=4)
        for j in range(6):
            p = V((s*(.039-.006*j),.084,-.173))
            q = V((s*(.061-.011*j),.072,-.107+.009*j))
            feather(m,p,q,.008,lambda t:blend(HEAD,BROWN,.2+t*.75),RIGID,.002,.0,3)
        for j in range(7):
            p = V((s*(.052-.007*j),.064,.0))
            q = V((s*(.063-.009*j),.027+.002*j,.13+.009*j))
            feather(m,p,q,.017,lambda t:blend(BROWN,RED,t),RIGID,.008,.0,3)
        for j in range(9):
            angle = (j+.2)*.15
            def belly(z):
                return V((s*.079*sin(angle),-.081*cos(angle),z))
            p = belly(-.163)+Y*.027
            q = belly(-.009-.023*cos(angle*5.))
            feather(m,p,q,.008,lambda t:blend(HEAD,DARK,t**.63),RIGID,-.013,.0,4)


def fork(m):
    for j in range(12):
        spread = (j-5.5)/5.5
        outset = abs(spread)
        p = V((spread*.039,.016-outset*.011,.098))
        q = V((spread*.168,.008-outset*.013,.292+.134*outset**1.23))
        def bars(t):
            hue = blend('70311d','c3712c', t**1.65)
            return tint(hue,.81+.18*cos(7*pi*t+.72*j)+t*.19)
        feather(m,p,q,.022,bars,TAIL,.01,spread*.09,6)


def arm(s,t):
    return V((s*(.029+t*.626),
              .025+.043*sin(pi*t*.87),
              -.132-.048*sin(t*pi*.691)))


def wing(m,s):
    # The airfoil is continuous from the upper arm out to the carpal joint.
    def foil(u,v):
        a = u*pi*2.
        w = (.111-.058*v**1.68)
        leading = arm(s,v)
        return leading+Z*w*(1.-cos(a))+Y*(sin(a)*(.036-.016*v)-.021*(1.-cos(a)))
    def lining(u,v):
        crest = .5+.5*cos(5*pi*u+v*22.)
        if .08<u<.51:
            return blend(BROWN,RED,crest*.85)
        return blend(DARK,BROWN,crest)
    m.grid(12,12,foil,lining,ARM,loop_u=True,flip=s<0)
    # Slotted primaries with a pale interior window and dark finger tips.
    primaries = [(.868,-.206),(.979,-.188),(1.012,-.141),(1.021,-.076),
                 (1.009,-.007),(.974,.052),(.913,.099),(.847,.131),
                 (.769,.157),(.71,.151)]
    for n,(x,z) in enumerate(primaries):
        p = arm(s,1.-n*.013)+Z*(.016+n*.009)
        q = V((s*x,.118-.011*n+.01*cos(n+.11),z))
        def ink(t):
            whiten = min(1.,n*.17)*min(1.,t*2.53)*(1. if n<8 else .42)
            c = blend(DARK,CREAM,whiten)
            c = blend(c,TIP,min(1.,max(.0,(t-.326)*3.14)))
            return tint(c,.71+.25*cos(3.4*t*pi))
        feather(m,p,q,.045 if n<8 else .049,ink,ARM,
                -.031+.005*n,-.18*s if n<6 else -.078*s,9,n<7)
    for j in range(16):
        t = .008+.972*j/15
        p = arm(s,t)+Z*.041
        q = V((s*(.04+t*.608+.094*t**1.4),-.037+.023*sin(t*pi)+.054*t**6,
               .167+.027*sin(t*pi)-.038*t-.014*sin(7.*t)+rng.uniform(-.009,.009)))
        def secondaries(u):
            base = blend(BROWN,'432d24',u)
            if t>.903:
                base = blend(base,CREAM,(1.-u)*.67)
            return tint(base,rng.uniform(.87,1.06)+.19*cos(5.*pi*u))
        feather(m,p,q,.041,secondaries,ARM,-.04+.02*t**6,-s*.26)
    for j in range(19):
        t = .018+.967*j/18
        p = arm(s,t)+Y*.016+Z*.018
        q = arm(s,t)+X*s*(.03+.084*t)+Z*(.22-.124*t**1.78)+Y*(-.002-.034*(1.-t))
        shade = blend(RED,BROWN,.24+.51*t+.16*sin(59*t))
        feather(m,p,q,.037,lambda d:blend(shade,DARK,d*.54),ARM,.026,-s*.14,5)
        low = p-Y*.028
        feather(m,low,q-Y*.026,.038,lambda d:blend(DARK,BROWN,d*.74),ARM,-.047,-s*.14,4)
    for j in range(21):
        t = .018+.964*j/20
        p = arm(s,t)+Z*.009+Y*.012
        q = p+X*s*(.023+.044*t)+Z*(.112-.052*t)+Y*.029
        shade = blend(RED,BROWN,.41+.39*sin(j*4.))
        feather(m,p,q,.026,lambda d:blend(shade,GOLD,d*.24),ARM,.011,-s*.234,3)


begin()
bird = Form('red_kite')
fork(bird)
wing(bird,1)
wing(bird,-1)
body(bird)
bird.export()
save('raptor')
