from math import cos, pi, sin, tau
from pathlib import Path
import random
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np

from explorer_fabric import save as save_png, smooth
from canopy_mesh import MODELS, Form, V, X, Y, Z, begin, blend, save, tint

rng = random.Random(87214)
foliage = random.Random(11479)
patterns = random.Random(92311)
STALK, LEAF, PETAL, POLLEN, CROZIER, CAP, GILL, PADDLE, BRACT, STAMEN, STRAP = range(11)
JADE = ('132d22','41662a')
OLIVE = ('253825','719032')
LAUREL = ('102821','355c33')
LIME = ('35471c','90ac39')


def leaf_skin():
    paint = np.random.default_rng(784120)
    t,u = (np.mgrid[:480,:480].astype(np.float32)+.5)/480
    def noise(w,h):
        x,y = u*w,t*h
        i,j = x.astype(int),y.astype(int)
        a,b = smooth(0,1,x-i),smooth(0,1,y-j)
        data = paint.standard_normal((h+1,w+1),dtype=np.float32)
        def row(y):
            return data[y,i]*(1-a)+data[y,i+1]*a
        return row(j)*(1-b)+row(j+1)*b
    def tile(kind,aspect):
        patch = noise(6,9)
        fine = noise(92,147)
        pores = noise(286,372)
        stain = .48*patch+.34*noise(19,37)+.19*fine+.14*pores
        dye = .468+.056*stain+.018*fine+.024*pores
        wet = .57+.096*stain+.067*fine-.021*pores
        height = .00021*noise(17,29)+.000064*fine+.000033*pores
        x = 2.*u-1.+.005*np.sin(13*t)+.0026*patch
        edge = np.abs(x)
        if kind==GILL:
            angle = u*38+.12*np.sin(21*u+4*t)+.056*patch+.038*stain
            crest = np.cos(tau*angle)
            short = np.cos(2*tau*angle+.31*patch)
            ribs = .5*crest+.17*smooth(.16,.69,t)*short
            dye += .42*ribs+.037*noise(182,13)
            wet += .19*ribs
            height += (.0068*ribs+.00012*noise(227,21))*(.24+.76*t)
        else:
            rib = np.exp(-(x/(.021-.012*t))**2)
            dye += .31*rib
            height += (.0021-.0014*t)*rib
            if kind==STRAP:
                flutes = u+.0065*patch+.0017*fine
                fibres = np.sin(154*flutes)+.49*np.cos(348*flutes)
                dye += .029*fibres+.038*noise(132,8)
                height += .00031*fibres+.00017*noise(37,6)
            else:
                broad = kind==PADDLE
                slope = (.125+.17*t) if broad else (.104+.06*t)
                curve = edge*(1.-.32*edge+.37*edge**3)
                base = t-slope*curve+.004*patch+.002*stain
                base += .022*np.sign(x)*smooth(.0,.14,edge)
                joints = [.016,.113,.241,.369,.485,.583,.686,.793,.887,.948]
                if not broad:
                    joints = [.04,.18,.319,.498,.663,.822,.928]
                branch = np.interp(base,joints,np.arange(len(joints)))
                gap = np.abs(branch-np.round(branch))
                reach = smooth(.0,.067,edge)*(1.-smooth(.78,1.,edge))
                reach *= smooth(.0,.036,base)*(1.-smooth(.84,joints[-1],base))
                primary = np.exp(-(gap/(.052-.028*edge))**2)*reach
                folds = np.exp(-(gap/.24)**2)*reach
                network = edge*19-gap*(1.4+.27*patch)+.4*stain
                veins = np.exp(-(np.sin(pi*network)/.35)**2)*reach
                dye += .223*primary-.054*folds+.052*veins
                height += .00079*primary-.0022*folds+.00012*veins
            rim = smooth(.935,1.,edge+.013*stain)
            dye += rim*.097
            wet -= rim*.16
            for j in range(166):
                rot = paint.uniform(.0,tau)
                y,x0 = paint.integers(22,458,2)
                yy,xx = np.mgrid[-21:22,-21:22]
                at = np.s_[y-21:y+22,x0-21:x0+22]
                radius = 1.07+paint.random()**3*6.3
                a = xx*cos(rot)+yy*sin(rot)*aspect
                b = yy*cos(rot)*aspect-xx*sin(rot)
                d = (a*a+b*b*.81)/(radius*radius)
                if j<57:
                    spread = d+.22*fine[at]+.19*stain[at]
                    spot = 1.-smooth(.52,1.2,spread)
                    dye[at] += .17*(1.-smooth(.7,2.1,spread))-.36*spot
                    wet[at] = wet[at]*(1.-spot)+.054*spot
                else:
                    bead = np.maximum(0.,1.-d)**.66
                    height[at] += .00084*radius*bead
                    wet[at] += (.99-wet[at])*smooth(.0,.45,bead)
                    dye[at] -= .068*bead
        dy,dx = np.gradient(height*480)
        dy /= aspect
        norm = np.sqrt(1.+dx*dx+dy*dy)
        rgba = np.stack((.5-.5*dx/norm,.5-.5*dy/norm,dye,wet),axis=-1)
        return np.pad(np.clip(rgba,.006,.997),((16,16),(16,16),(0,0)),mode='edge')
    rows = (np.hstack((tile(PADDLE,1.24),tile(LEAF,2.15))),
            np.hstack((tile(STRAP,3.17),tile(GILL,.63))))
    atlas = np.rint(np.vstack(rows)*255).astype(np.uint8)
    save_png(MODELS.parent/'forest/reach/leaf_skin.png',atlas)


def mist(path):
    n = 512
    rng = np.random.default_rng(96407)
    f = np.fft.fftfreq(n)*n
    freq = np.hypot(f[:, None], f[None, :])

    def normalized(data):
        return (data-data.mean())/data.std()

    def field(scale, slope):
        spectrum = np.fft.fft2(rng.standard_normal((n, n)))
        profile = (scale*scale+freq*freq)**(-.5*slope)
        return normalized(np.fft.ifft2(spectrum*profile).real)

    broad = field(3., 2.26)
    curls = field(11., 1.82)
    spray = field(32., 1.57)
    y, x = np.indices((n, n))
    u = np.rint(x+9.*field(4., 2.07)+1.4*curls).astype(int)%n
    v = np.rint(y+8.*field(5., 2.14)+1.3*spray).astype(int)%n
    bank = normalized((broad+.51*curls)[v, u]+.13*spray)
    light = sum((bank-np.roll(bank, (dy, dx), (0, 1)))*w
                for dy, dx, w in ((4, 3, .39), (11, 7, .33), (25, 16, .28)))
    packed = np.stack((bank, normalized(light), curls), axis=2)
    save_png(path, np.clip(np.rint(127.5+45.*packed), 0, 255).astype(np.uint8))


def radial(a):
    return X*sin(a)+Z*cos(a)


def surface(m,cols,rows,point,color,kind,flip=False):
    reverse = kind in (PADDLE,LEAF,STRAP) and patterns.random()<.5
    def channel(u,t):
        return kind+.01+.98*(1.-u if reverse else u)
    m.grid(cols,rows,point,color,channel,lambda u,t:t,flip=flip)


def stalk(m,path,radius,ink='536330',sides=4,kind=STALK):
    m.vein(path,radius,ink,kind+.5,sides,lambda u,t:t)


def blade(m,root,d,length,width,lift,curl,ink,roll=.0,steps=6,cols=4,kind=LEAF):
    side = d.cross(Y)
    shear = foliage.uniform(-.13,.13)
    scar = foliage.choice((-1.,1.))
    row = foliage.randrange(1,steps)
    wound = foliage.choice((.0,.0,.0,.041,.09,.16))
    phase = foliage.uniform(0.,tau)
    def point(u,t):
        x = 2.*u-1.
        fan = max(.003,sin(pi*t**.89))**.76*(1.+.08*x*cos(6.*t+phase))
        if x==scar and row==round(t*steps):
            fan *= 1.-wound
        z = t+fan*x*x*(.086*t-.044)
        center = root+length*(d*z+Y*(lift*z+curl*sin(pi*z))+side*(shear*t*t))
        normal = (Y-d*(lift+pi*curl*cos(pi*t))).normalized()
        twist = roll*x*(t-.13)+.051*sin(17.*t+phase)*x*x
        pleat = .36*abs(x)-.57*x*x
        return center+width*fan*(side*x+normal*(pleat+twist))
    def color(u,t):
        shade = .83+.26*sin(pi*t)+.18*u-.21*abs(2.*u-1.)
        return tint(blend(*ink,t**.66),shade)
    surface(m,cols,steps,point,color,kind)


def spray():
    m = Form('reach_spray')
    for i in range(6):
        d = radial(i*2.4)
        length = rng.uniform(.66,1.14)
        lift = rng.uniform(-.81,.57)
        root = Y*.034*i
        blade(m,root,d,length,length*rng.uniform(.19,.295),lift,.245,
              [JADE,LAUREL,OLIVE][i%3],rng.uniform(-.61,.65),5,2)
    stalk(m,[Y*-.038,Y*.17],lambda t:.024-.018*t)
    m.export((0,0,0),.28)


def pinnate(m,spine,d,span,ink,pairs,radius):
    count = pairs+2
    ribs = [spine(i/count) for i in range(count+1)]
    stalk(m,ribs,lambda t:radius*(1.-.87*t),lambda u,t:blend('674525','b0c35b',t),3)
    large = pairs>8
    side = d.cross(Y)
    for i in range(2,count):
        t = i/count
        tangent = (ribs[i+1]-ribs[i-1]).normalized()
        for sign in [-1.,1.]:
            node = ribs[i].lerp(ribs[i+1],.17 if sign>0. else .0)
            reach = span*(.034+(.34 if large else .203)*sin(pi*t)**.76)
            length = reach*foliage.uniform(.89,1.07)
            sweep = .17+.89*t+foliage.uniform(-.11,.13)
            aim = (side*sign+d*sweep).normalized()
            width = span*(.039 if large else .054)*sin(pi*t)**.67
            arch = .065+.04*sin(19.*t+sign)
            tilt = .49*tangent.y-.23*t+foliage.uniform(-.084,.084)
            roll = sign*(.27+.46*tangent.y)
            blade(m,node,aim,length,width,tilt,arch,ink,roll,4 if large else 3,2)
    blade(m,ribs[-2],d,.17*span,.028*span,tangent.y,.046,ink,.26,3,2)


def fern():
    m = Form('reach_fern')
    for j in range(4):
        d = radial(2.4*j)
        side = d.cross(Y)
        span = rng.uniform(.72,1.23)
        rise = rng.uniform(.27,.67)
        def spine(t):
            p = d*(.49*t+.51*t*t)+Y*(rise*sin(2.69*t)+.08*t)
            return span*(p+side*.081*t*sin(4.*t+j))
        pinnate(m,spine,d,span,[OLIVE,LIME,JADE,OLIVE][j],8,.012)
    m.export((2,0,0),.19)


def fiddle():
    m = Form('reach_fiddle')
    for j in range(3):
        d = radial(.47+j*2.78)
        side = d.cross(Y)
        reach = [.82,1.18,.61][j]
        size = .126+.022*cos(j*3.)
        center = d*.33+Y*.714
        join = center+size*(-.976*d+.218*Y)
        curl = [Y*.0,join*.21-d*.024,join*.47-d*.03,join*.71-d*.023,join*.89-d*.011]
        for i in range(22):
            t = i/21
            a = 2.92-t*2.73*pi
            radius = size*(1.-.807*t)
            curl.append(center+(d*cos(a)+Y*sin(a))*radius+side*(.022*sin(a)))
        path = [p*reach for p in curl]
        stalk(m,path,lambda t:.021*reach*(1.-.54*t),lambda u,t:blend('3e4921','9db647',t**.67),4,CROZIER)
        for i in range(2,10):
            sign = (-1.)**i
            f = (side*sign+d*(.69-.083*i)).normalized()
            length = reach*(.183-.014*i)
            blade(m,path[i],f,length,.207*length,.48,.27,OLIVE,.37*sign,3,2)
        blade(m,path[1],d,.36,.046,.46,.18,JADE,.35,5,2)
    m.export((4,0,0),.14)


def flower(m,base,axis,size):
    across = axis.cross(Y).normalized()
    lift = across.cross(axis)
    for k in range(6):
        lip = k==5
        a = [0.,2.08,-2.08,1.17,-1.17,pi][k]
        d = lift*cos(a)+across*sin(a)
        side = d.cross(axis)
        width = [.28,.29,.29,.48,.48,.37][k]
        def petal(u,t):
            x = 2.*u-1.
            r = max(.002,sin(pi*t**1.29))**.39
            bow = (.52 if lip else .12 if k<3 else .29)*t
            cup = .31*x*x*r if lip else .096*x*x*r+.04*sin(8.*t)*x
            edge = .91+.089*cos(6.*x) if lip else 1.-.077*x*x*t*t
            return base+size*(d*(t*(.66 if lip else 1.)*edge)+side*(x*width*r)+axis*(cup+bow))
        def pigment(u,t):
            if lip:
                return blend('d69528','8c325a',.17+.76*t)
            blush = .052*cos(u*23.+k)*sin(t*pi)
            return blend('914168','e3cdda',max(.0,t**.72+blush))
        surface(m,4 if k>=3 else 2,4,petal,pigment,PETAL)
    m.orb(base+axis*(size*.109),(.129*size,.14*size,.135*size),'fbc55f',POLLEN+.5,5,3,.8)


def orchid():
    m = Form('reach_orchid')
    for i in range(7):
        d = radial(2.4*i)
        length = rng.uniform(.45,.71)*(1.-i*.032)
        blade(m,Y*.007*i,d,length,length*.185,.04+.091*i,.195,
              [LAUREL,JADE,OLIVE][i%3],rng.uniform(-.27,.35))
    for j,count in enumerate((4,3)):
        d = radial(.83+j*3.19)
        side = d.cross(Y)
        height = .743-.16*j
        def spike(t):
            return d*(.36*t*t)+Y*height*(t+.15*sin(pi*t))
        stalk(m,[spike(k/8) for k in range(9)],lambda t:.012-.008*t,'6d5433')
        for i in range(count):
            t = (i-count+9)/8
            size = rng.uniform(.081,.121)*(1.-i*.082)
            axis = (d+side*((-1.)**i*.97)+Y*rng.uniform(.09,.66)).normalized()
            base = spike(t)+axis*(size*.67)
            stalk(m,[spike(t),base+axis*.011],.004,'846639',3)
            flower(m,base,axis,size)
    m.export((6,0,0),.17)


def rosette_leaf(m,base,d,span,rise,arch,width,roll,ink,steps):
    side = d.cross(Y)
    phase = foliage.uniform(0.,tau)
    long = steps>9
    split = foliage.choice((-1.,1.))
    row = foliage.randint(3,steps-1)
    notch = foliage.choice((.0,.0,.093,.144,.31))
    def ribbon(u,t):
        x = 2.*u-1.
        rise_ratio = .47-.26*min(1.,rise)
        reach = span*(rise_ratio*t+(1.-rise_ratio)*t*t)
        center = base+d*reach+Y*(rise*t+arch*sin(pi*t))
        center += side*(span*roll*.16*sin(3.9*t)*t)
        up = (Y*span*(rise_ratio+2.*(1.-rise_ratio)*t)-d*(rise+pi*arch*cos(pi*t))).normalized()
        margin = (.123 if long else .052)*sin(28.*t+phase+x)*t
        trough = .43*abs(x)-.32*x*x
        fold = trough+x*roll*(t-.12)+x*x*margin
        belly = (.21+.79*max(.001,sin(pi*t**1.01))**.51)*(1.-.98*t**9)
        if x==split and row==round(t*steps):
            belly *= 1.-notch
        return center+width*belly*(side*x+up*fold)
    def pigment(u,t):
        shade = .7+.47*sin(pi*t)+.18*u-.15*abs(2.*u-1.)
        if long:
            shade += .096*sin(31.*t+phase)
        return tint(blend(*ink,t**.75),shade)
    surface(m,4,steps,ribbon,pigment,STRAP)


def rhizome(m,base,size):
    profile = [(.004,.0),(.043,.032),(.061,.074),(.032,.146),(.002,.171)]
    m.lathe(base,[(size*r,size*h) for r,h in profile],lambda u,t:blend('332018','26371a',t),
            STALK+.5,6,weight=lambda u,t:t)
    for j in range(4):
        blade(m,base+Y*.047*size,radial(2.4*j),size*(.22-.027*j),.033*size,
              .29+.16*j,.24,('472d17','6a621d'),.74*cos(j),4,2)


def anemone():
    m = Form('reach_anemone')
    for j in range(10):
        d = radial(2.4*j)
        scale = rng.uniform(.76,1.06)
        width = rng.uniform(.098,.175)
        spread = scale*(.97-.059*j)
        height = scale*(.035+.099*j)
        arch = scale*(.43-.011*j)
        rosette_leaf(m,Y*.007*j,d,spread,height,arch,width,.72*sin(j*5.),[LAUREL,JADE,OLIVE][j%3],18)
    for j in range(4):
        rosette_leaf(m,Y*.051,radial(2.4*j+.8),.19,.97-.11*j,.12,.078,.72,LIME,11)
    rhizome(m,Y*-.054,.86)
    m.export((8,0,0),.37)


def bells():
    m = Form('reach_bells')
    for j in range(9):
        d = radial(j*2.4)
        height = rng.uniform(.29,.77)
        bend = rng.uniform(.18,.46)
        def sweep(t):
            a = t*pi*.585
            return d*(bend*(1.-cos(a))*.79)+Y*(height*sin(a)-.079*t**7)
        path = [sweep(i/10) for i in range(11)]
        stalk(m,path,lambda t:.008-.004*t,'667933',3)
        blade(m,path[1],d,bend*.71,.039,.61,.29,JADE,.46,4,2)
        def bell(u,t):
            a = tau*u
            r = .004+.032*sin(2.47*t)**.8+.013*t**6
            lobe = .009*cos(4.*a)*t**4
            return path[-1]+radial(a)*r+d*.013*t-Y*(.086*t+lobe)
        surface(m,12,3,bell,lambda u,t:blend('768147','ece1ca',t**.71),PETAL,True)
        stalk(m,[path[-1],path[-1]-Y*.098],.005,'d9a342',3,STAMEN)
    m.export((10,0,0),.13)


def shelf():
    m = Form('reach_shelf')
    rays = 55
    def ray(u):
        a = (u-.5)*3.43
        undulation = .019*cos(14.27*a+.74*sin(4.*a))+.01*sin(22.*a)
        r = .977+.047*cos(7.39*a)+.067*sin(3.74*a-.28)+undulation
        return V((sin(a)*1.19,0.,cos(a)))*r
    def brim(u):
        return .238+.051*sin(12.7*u+.68)+.019*cos(34.81*u+sin(19.*u))+.012*sin(79.*u)
    def thickness(u):
        return .051+.007*sin(29.*u)+.013*cos(7.*u)
    def hat(u,t):
        ridges = .016*cos(20.*u+3.*t)+.019*sin(22.*t+sin(17.*u))
        return ray(u)*(.019+.981*t)+Y*(brim(u)*t+.424*(1.-t*t)+ridges*sin(pi*t))
    def gill(u,t):
        f = .032+.968*t**1.16
        return ray(u)*f+Y*((brim(u)-thickness(u))*f-.59*(1.-t)**3-.051*sin(t*pi))
    def edge(u,t):
        return ray(u)*(1.+.012*sin(t*pi))+Y*(brim(u)-thickness(u)*t)
    surface(m,rays,5,hat,lambda u,t:blend('251b22','58415c',t**1.76),CAP,True)
    m.grid(rays,2,edge,lambda u,t:blend('58415c','ba9acf',t),lambda u,t:CAP+.01+.98*u,1.,flip=True)
    surface(m,rays,6,gill,lambda u,t:blend('483249','a384b4',t**1.33),GILL)
    for i in range(8):
        u = rng.uniform(.05,.95)
        t = rng.uniform(.36,.97)
        r = rng.uniform(.009,.027)
        m.orb(hat(round(u*rays)/rays,round(t*5)/5),(r,.56*r,r),'725368',CAP+.5,4,2,t)
    for i in range(5):
        root = gill(round(rays*rng.uniform(.16,.85))/rays,round(6*rng.uniform(.11,.38))/6)
        drop = rng.uniform(.34,1.18)
        stalk(m,[root,root+.02*Z-Y*.36*drop,root+.037*Z-Y*drop],
              lambda t:.01*(1.-.89*t),'624c45',3)
    m.export((12,0,0),.33)


def heart(m,base,d,length,width,lift,rise,roll,ink,steps):
    side = d.cross(Y)
    phase = foliage.uniform(0.,tau)
    bite = foliage.choice((.0,.09,.11,.14,.2))
    wound = foliage.choice((-1.,1.))
    row = foliage.randint(2,steps-1)
    def ear(u,t):
        x = 2.*u-1.
        e = abs(x)
        fan = max(.002,sin(pi*t**.63))**.69*(1.-.47*t**6)
        fan *= 1.+.062*x*sin(8.*t+phase)+.019*cos(26.*t+x)
        flare = .31*e*(t-.66)*fan
        reach = t+flare-.071*(1.-e)*sin(pi*t)+.046*t**11
        if x==wound and row==round(t*steps):
            fan *= 1.-bite
        belly = width*fan
        normal = (Y-d*(lift+pi*rise*cos(pi*reach))).normalized()
        mid = base+length*(d*reach+Y*(lift*reach+rise*sin(pi*reach)))
        bend = .49*e-.69*x*x+roll*x*(t-.04)
        wave = .062*e*e*sin(21.*t+phase+x)
        return mid+belly*(side*x+normal*(bend+wave))+side*(length*.11*roll*t*t)
    def pigment(u,t):
        shade = .73+.36*sin(pi*t)+.19*u-.16*abs(2.*u-1.)
        return tint(blend(*ink,.26+.73*t),shade)
    surface(m,4 if steps>5 else 2,steps,ear,pigment,PADDLE)


def aroid():
    m = Form('reach_aroid')
    for j in range(6):
        d = radial(j*2.4)
        reach = rng.uniform(.86,1.42)
        petiole = d*.31+Y*(.11+.12*j)
        elbow = petiole*.53+Y*.048-d*.076
        stalk(m,[Y*-.03,elbow,petiole],lambda t:.023-.012*t,
              lambda u,t:blend('26371c','6e813e',t))
        ink = [LAUREL,JADE,OLIVE,JADE,LAUREL,OLIVE][j]
        heart(m,petiole,d,reach,reach*rng.uniform(.36,.48),
              -.63+.118*j,.17,.62*cos(j*1.67),ink,13)
    m.export((0,4,0),.54)


def laurels():
    m = Form('reach_laurels')
    for j in range(3):
        d = radial((j-1)*1.08)
        side = d.cross(Y)
        length = 1.27 if j==1 else .91
        def tip(t):
            return length*(d*t+Y*(.27*sin(2.4*t)+(.27-.18*j)*t)+side*(.24*t**2))
        path = [tip(.0)]+[tip(.32+.17*k) for k in range(5)]
        stalk(m,path,lambda t:.032-.028*t,'553928')
        for k,node in enumerate(path[1:]):
            spread = side*((1. if k%2 else -1.)*(1.17-.16*k))
            leaf = (d*.63+spread).normalized()
            span = rng.uniform(.59,1.03)
            ink = [LAUREL,JADE,LAUREL,OLIVE,JADE][(k+2*j)%5]
            blade(m,node,leaf,span,span*.241,rng.uniform(-.7,.16),.19,ink,rng.uniform(-.72,.68))
    m.export((3,4,0),.36)


def frond():
    m = Form('reach_frond')
    for j in range(3):
        d = radial((j-1)*.96)
        side = d.cross(Y)
        extent = [1.44,2.11,1.65][j]
        def rib(t):
            y = sin(2.84*t)*(.27+.093*j)-(.26-.05*j)*t
            return extent*(d*(.51*t+.49*t*t)+Y*y+side*(.12*sin(4.*t+j)*t))
        pinnate(m,rib,d,extent,[JADE,OLIVE,LAUREL][j],11,.022)
    m.export((7,4,0),.31)


def torch():
    m = Form('reach_torch')
    for j in range(3):
        d = radial(j*2.4)
        side = d.cross(Y)
        size = [1.22,.86,.63][j]
        def stem(t):
            return size*(d*(.08*t+.23*t*t)+Y*t+side*(.04*sin(t*6.)))
        path = [stem(.0),stem(.17),stem(.31)]+[stem(.47+.087*k) for k in range(7)]
        stalk(m,path,lambda t:.019-.012*t,lambda u,t:blend('385427','8c542f',t))
        for i in range(3):
            heading = radial(2.4*j+(-1.)**i*(.33+.51*i))
            span = (.77-.093*i)*(.66+.34*size)
            blade(m,path[i],heading,span,.18*span,.18+.42*i,.24,[LAUREL,JADE,OLIVE][i],.65*cos(i+j))
        for k,root in enumerate(path[3:]):
            reach = size*(.209-.016*k)
            fan = (d*.38+side*(1. if k%2 else -1.)).normalized()
            bend = fan.cross(Y)
            def cup(u,t):
                lip = max(.001,sin(t*pi))**.64
                a = (u-.5)*pi*1.61
                arc = bend*(.29*sin(a)+.13*t*t)-Y*.22*cos(a)
                return root+reach*(fan*(t+.19*sin(pi*t))+Y*(.16*t+1.04*t*t)+lip*arc)
            def pigment(u,t):
                base = blend('5c221d','b44122',min(1.,t*1.55))
                return blend(base,'c89538',.86*t**4+.11*abs(2.*u-1.))
            surface(m,4,5,cup,pigment,BRACT)
            if k<5:
                bud = root+fan*reach*.59+Y*reach*.54
                stalk(m,[root,bud,bud+Y*reach*.31],lambda t:.017-.009*t,'ad8b3b',3,STAMEN)
    m.export((11,4,0),.21)


def fireworks():
    m = Form('reach_star')
    for j in range(9):
        d = radial(j*2.4)
        length = .58-.026*j
        blade(m,Y*.0,d,length,.096,.076+.127*j,.22,[LAUREL,JADE,OLIVE][j%3],.48*cos(4.*j))
    for j,count in enumerate((10,7,6)):
        d = radial(.57+2.4*j)
        height = [1.32,.92,.73][j]
        def stem(t):
            return d*(.29*t*t)+Y*(height*t+.043*sin(6.*t))
        nodes = [stem(.0),stem(.26)]+[stem(.47+.51*k/(count-1)) for k in range(count)]
        stalk(m,nodes,lambda t:.012*(1.-.69*t),'6c6728',3)
        for i,p in enumerate(nodes[2:]):
            heading = radial((j+i)*2.4)
            size = rng.uniform(.027,.052)*(1.-.31*i/count)
            span = rng.uniform(.13,.33)*(1.-.58*i/count)
            rise = rng.uniform(.057,.19)*(1.-.76*i/count)
            axis = (heading+Y*rng.uniform(.19,1.26)).normalized()
            base = p+heading*span+Y*rise
            curve = [p.lerp(base,k/4)+Y*(.031*sin(k*pi/4)) for k in range(5)]
            curve[-1] += axis*.006
            stalk(m,curve,lambda t:.005-.002*t,'838038',3)
            side = axis.cross(Y).normalized()
            up = side.cross(axis)
            for k in range(5):
                angle = k*tau/5
                ray = side*cos(angle)+up*sin(angle)
                def bloom(u,t):
                    r = .009+.31*sin(pi*t)+.21*t
                    rim = ray.cross(axis)*r*(u*2.-1.)
                    return base+size*(ray*t+rim+axis*(.31*t+.19*sin(pi*t)))
                surface(m,1,2,bloom,lambda u,t:blend('d6a64e','f0e4ce',t),PETAL)
            m.orb(base+axis*size*.21,(.008,.011,.008),'e1aa3e',POLLEN+.5,4,2,.75)
    m.export((14,4,0),.23)


def ivy():
    m = Form('reach_ivy')
    for j in range(2):
        d = radial(j*2.51+.9)
        side = d.cross(Y)
        extent = 1.17-.51*j
        def strand(t):
            return extent*(d*(.087*sin(t*7.)+.23*t)-Y*t+side*.069*sin(t*4.6))
        nodes = [strand(.0)]+[strand(.09+i*.136) for i in range(7-j)]+[strand(1.)]
        stalk(m,nodes,lambda t:.018-.015*t,'54562c',3)
        for i,root in enumerate(nodes[1:-1]):
            t = .09+i*.136
            sign = (-1.)**i
            lead = (side*sign+d*(.69+t)).normalized()
            span = .322-.154*t
            joint = root+span*(lead*.21+Y*.066)
            stalk(m,[root,joint],.009-.005*t,'658041',3)
            ink = [JADE,LAUREL,OLIVE][(i+j)%3]
            heart(m,joint,lead,span,.47*span,-.84,.12,sign*.46,ink,5)
        blade(m,nodes[-1].lerp(nodes[-2],.047),d,.053,.021,-1.23,.12,LIME,.43,3,2)
    m.export((18,4,0),.16)


def cloud(m, center, scale, quality, sparse=False):
    phase = rng.uniform(0.,tau)
    spokes = 12 if quality else 7
    def point(u,t):
        a = tau*u
        r = .67+.066*cos(5.*a+phase)+.08*sin(3.*a)+.076*sin(7.*a+phase*t)
        offset = radial(a)*r*max(.0001,sin(t*pi))**.39
        height = (t-.5)*.32+.056*cos(7.*a+phase)+.07*sin(3.*a)
        return center+(offset+Y*height)*scale
    def tint_leaf(u,t):
        return tint(blend('081635','17658c',t),.61+.39*sin(u*24+phase)*sin(t*7))
    if not sparse and (quality or scale>5.4):
        m.grid(spokes,4 if quality else 3,point,tint_leaf,LEAF,lambda u,t:t,loop_u=True)
    count = (9 if scale>.9 else 6) if sparse else 11 if quality else 8
    for j in range(count):
        d = radial(j*tau/count+phase)
        across = d.cross(Y)
        base = center+scale*(.073*d-.12*Y)
        def edge(u,t):
            a = phase+j*1.74
            lift = .39+.32*sin(a)
            if sparse:
                lift += .13*cos(phase*3.1+j)-.04
            off = d*t*(.91+.17*cos(j*3.1))
            off += (across*(1.36 if sparse else 1.15)+Y*(.37*cos(a)))*(u-.5)
            return base+scale*(off+Y*(lift*t+.19*sin(pi*t)))
        m.grid(1,2 if quality or scale>5.4 else 1,edge,lambda u,t:blend('0a142f','1c7088',t),
               lambda u,t:2.+.98*u,lambda u,t:t)


def crown(distant=False):
    m = Form('reach_high_crown' if distant else 'reach_crown')
    cloud(m,Y*.13,.93,True,distant)
    for j in range(11):
        d = radial(j*2.4)
        p = d*rng.uniform(.48,1.04)+Y*rng.uniform(-.095,.237)
        size = rng.uniform(.28,.58)
        cloud(m,p,size,True,distant)
        for k in range(j%2 if distant else 0,6,2 if distant else 1):
            direction = radial(2.4*k)+d*.42
            root = p+direction*(.36*size)
            def fringe(u,t):
                arch = .086*sin(t*pi)-.23*(u-.5)**2-.16*t*t
                if distant:
                    arch += (.33*sin(j*2.73+k*1.18)+.088)*t+.54*cos(k*2.1+j)*(u-.5)
                return root+size*(direction*t+direction.cross(Y)*(u-.5)*1.36+Y*arch)
            steps = 1 if distant else 2
            m.grid(steps,2,fringe,'24576a',lambda u,t:2.+.98*u,lambda u,t:t)
    m.export((16,4,0) if distant else (16,0,0))


def distant():
    m = Form('reach_emergent')
    trunk = [V((6,-261,2)),V((4,-122,-4)),V((-5,-63,-1)),V((-3,-36,3)),
             V((-4,-28,4)),V((-2,-20,2)),V((1,-15,1)),V((1,-12,-1)),
             V((-2,-8,-2)),V((-1,-5,-2)),V((1,-2,0)),V((0,0,0))]
    sizes = [10.,7.6,5.4,4.3,4.,3.1,3.,2.8,2.13,1.74,1.44,.32]
    m.vein(trunk,lambda t:sizes[round(t*(len(sizes)-1))],'0b1432',STALK,8)
    cloud(m,Y*2.,11.7,False)
    for i in range(7):
        d = radial(2.4*i)
        side = d.cross(Y)
        root = trunk[4+i%4]
        span = rng.uniform(14.,29.)
        tip = d*span+Y*rng.uniform(-9.,5.)
        reach = tip-root
        elbow = root+d*span*.24+side*3.6+Y*(.54*reach.y)
        bend = root.lerp(tip,.73)-side*1.44+Y*2.11
        main = [root,root.lerp(elbow,.43)-d*.94,elbow,
                elbow.lerp(bend,.35)+Y*.96,bend,bend.lerp(tip,.59)-Y*1.83,tip]
        m.vein(main,lambda t:2.44-2.17*t**.78,'0a1332',STALK,5)
        for j in range(3):
            ray = (d+side*(j-1)*1.4).normalized()
            p = tip if j==1 else bend+ray*span*.4+Y*2.7
            if j!=1:
                source = main[j+2]
                shoot = [source,source.lerp(p,.37)+ray*.82-Y*1.38,
                         source.lerp(p,.71)-side*.86+Y*.35,p]
                m.vein(shoot,lambda t:1.5-1.22*t,'101737',STALK,4)
            cloud(m,p,rng.uniform(7.,12.),False)
            cloud(m,p+ray*6.7-Y*1.28,rng.uniform(3.4,6.),False)
    m.export((59,0,0))


def mantle(m, crown, size, heading):
    cloud(m,crown+Y*size*.23,size,False)
    for j in range(7):
        d = radial(heading+j*2.4)
        span = size*rng.uniform(.29,.63)
        p = crown+size*(d*rng.uniform(.38,.78)+Y*rng.uniform(-.21,.56))
        phase = heading+1.76*j
        def spray_point(u,t):
            a = tau*u
            lobe = .73+.086*sin(3.*a+phase)+.126*sin(6.*a+.72*phase)
            ray = radial(a)*lobe*max(.001,sin(t*pi))**.48
            height = t-.52+.09*sin(7.*a+phase)+.085*sin(3.*a+phase)
            return p+span*(ray+Y*height+d*.3*t)
        m.grid(8,4,spray_point,lambda u,t:blend('04112b','246b71',t),LEAF,lambda u,t:t,loop_u=True)
        for k in range(5):
            f = radial(tau*k/5.+phase)
            base = p+span*f*.19
            reach = span*rng.uniform(.62,1.16)
            dip = rng.uniform(-.79,1.22)
            def spray_edge(u,t):
                arc = (.35+.14*sin(phase))*sin(pi*t)+dip*t
                return base+reach*(f*t+f.cross(Y)*(u-.5)*1.58+Y*arc)
            m.grid(1,2,spray_edge,lambda u,t:blend('05233a','257368',t),
                   lambda u,t:2.+.99*u,lambda u,t:t)
        if j%3==0:
            for k in range(4):
                start = p+d.cross(Y)*span*(k-1.5)*.21
                length = rng.uniform(.74,2.34)*size
                sweep = radial(phase+k*3.21)
                end = start-Y*length+sweep*size*.061
                path = [start,start.lerp(end,.33)+sweep*.68,start.lerp(end,.66)-sweep*.71,end]
                width = rng.uniform(.016,.061)*size
                m.vein(path,lambda t:width*(1.-.94*t),'08343d',STALK,3)
                if k%2:
                    def drape(u,t):
                        return start.lerp(end,t*.78)+span*(sweep*(u-.5)*.82+d*.16*sin(pi*t))
                    m.grid(1,2,drape,'0c423f',lambda u,t:2.+.99*u,lambda u,t:t)


def strangler():
    m = Form('reach_strangler')
    heights = [-366,-221,-168,-124,-96,-72,-59,-49,-37,-26,-14,-6,6]
    path = [V((4.2*sin(h*.058)-.031*h,h,3.*cos(h*.11))) for h in heights]
    widths = [16.,13.,10.,9.4,8.8,8.5,7.4,6.1,5.7,4.9,4.2,3.1,.36]
    m.vein(path,lambda t:widths[round(t*12)],'0d162e',STALK,12)
    for i in range(8):
        d = radial(i*2.4)
        side = d.cross(Y)
        phase = rng.uniform(.0,tau)
        start = 8+i%4
        edge = []
        for k in range(start,0,-1):
            multiplier = 1.-1.2*(k==start)+.26*sin(k+phase)
            reach = max(0.,8.-k)*(.74+.34*sin(phase))
            lateral = d*(widths[k]*multiplier+reach)+side*3.85*sin(k*1.27+phase)
            edge.append(path[k]+lateral)
        m.vein(edge,lambda t:1.6+3.2*t,'0e1f28',STALK,6)
    for i in range(12):
        j = 11-i%7
        root = path[j]
        d = radial(i*2.4)
        side = d.cross(Y)
        reach = rng.uniform(13.,32.)
        h = rng.uniform(3.,26.)
        bend = root+d*reach*.42+Y*h*.73+side*6.8
        elbow = root+d*reach*.81+Y*h*.68-side*4.1
        top = root+d*reach+Y*h
        limb = [root,root.lerp(bend,.66)+Y*1.7,bend,bend.lerp(elbow,.62)-Y*1.34,elbow,top]
        m.vein(limb,lambda t:3.42-3.09*t,'0b1936',STALK,6)
        span = rng.uniform(9.,17.)
        mantle(m,top,span,2.4*i)
        if i%3!=1:
            crown = bend+side*9.+Y*11.
            m.vein([bend,bend.lerp(crown,.55)+2.*d,crown],lambda t:2.23-1.94*t,'0c1635',STALK,5)
            cloud(m,crown,span*.68,False)
        if i%3==1:
            for k in range(5):
                start = limb[2+k%3]+side*(k-2)
                step = start-Y*reach*.86+side*3.1
                far = step-Y*rng.uniform(36.,79.)-d*3.67
                end = far-Y*rng.uniform(67.,144.)+side*rng.uniform(-8.,8.)
                phase = 3.1*k+i*1.6
                strand = []
                for n in range(13):
                    t = n/12.
                    arc = start.lerp(end,t)
                    bow = (side*sin(t*12.34+phase)+d*sin(t*18.71+i))*(1.3+.16*k)
                    strand.append(arc+bow*sin(pi*t))
                r = rng.uniform(.16,.93)
                m.vein(strand,lambda t:r*(1.16-.93*t+.21*sin(t*17.+phase)),'172238',STALK,4)
                for n in (1,2,4,7):
                    w = rng.uniform(.47,2.01)
                    leaf = strand[n]
                    def trailing(u,t):
                        v = side*(u-.5)+d*.28*sin(3.*t)
                        return leaf+(v-Y*1.7*t)*w
                    m.grid(1,1,trailing,'143b4b',lambda u,t:2.+.98*u,lambda u,t:t)
    mantle(m,path[-1],19.,1.3)
    m.export((129,0,0))


def sail():
    m = Form('reach_sail')
    for i in range(5):
        d = radial(.86*(i-2))
        side = d.cross(Y)
        length = [1.14,1.63,1.88,1.36,1.25][i]
        rise = [.37,.73,1.12,.91,.31][i]
        tilt = rng.uniform(-.86,.93)
        def spine(t):
            forward = t**1.53+.076*sin(4.16*t)
            high = rise*sin(2.43*t)+.058*sin(8.1*t)-.31*t*t
            sideways = tilt*t*sin(3.6*t)*.28
            return length*(d*forward+Y*high+side*sideways)
        path = [spine(k*.05) for k in range(6)]+[spine(.302)]
        stalk(m,path,lambda t:.034-.029*t,
              lambda u,t:blend('342c19','627538',t),5)
        ink = [LAUREL,JADE,OLIVE,JADE,LAUREL][i]
        cuts = {}
        for sign in [-1.,1.]:
            row = foliage.randint(3,6)
            while row<25:
                cuts[(sign,row)] = foliage.uniform(.41,.78)
                row += foliage.randint(4,7)
        def lobe(u,t):
            s = .25+.75*t
            x = u*2.-1.
            e = abs(x)
            sign = 1. if x>.0 else -1.
            notch = cuts.get((sign,round(27*t)),.0)
            belly = max(.003,sin(pi*t**.84))**.71
            wear = .046*sin(28.*t+4.*x+i)+.027*cos(61.*t+5.*x-i)
            breadth = .292*length*belly*(1.-notch*e**3+wear*e*e)
            tangent = (spine(s+.003)-spine(s-.003)).normalized()
            up = side.cross(tangent).normalized()
            fold = .33*e-.57*x*x+.54*tilt*x*(t-.07)
            wave = .081*sin(31.*t+1.68*i+x)*x*x
            lobes = side*x+tangent*(e*(.32+.52*t))+up*(fold+wave)
            return spine(s)+breadth*lobes
        def pigment(u,t):
            shade = .73+.29*sin(pi*t)+.22*u-.17*abs(2.*u-1.)
            return tint(blend(*ink,.17+.82*t),shade)
        surface(m,6,27,lobe,pigment,PADDLE)
    m.export((19,4,0),.53)


def lanterns():
    m = Form('reach_lanterns')
    roots = [Y*-.056,Z*.41-X*.15-Y*.06,X*.39-Z*.16-Y*.059]
    sizes = [1.,.59,.47]
    for root,size in zip(roots,sizes):
        rhizome(m,root,size)
    for root in roots[1:]:
        stalk(m,[roots[0]+Y*.041,root*.48-Y*.028,root+Y*.02],.016,'3d3618')
    for i in range(13):
        turn = rng.uniform(-.18,.18)
        width = rng.uniform(.052,.089)
        roll = rng.uniform(-.81,.81)
        rise = rng.uniform(.65,.93)
        reach = rng.uniform(.52,.78)
        for j,count in enumerate((13,10,8)):
            if i>=count:
                continue
            root = roots[j]
            size = sizes[j]
            d = radial(i*2.4+j*1.68+turn)
            t = i/count
            span = size*reach*(1.-.84*t)
            height = size*(.047+.91*rise*t)
            arch = size*(.26-.18*t)
            ink = LAUREL if t<.31 else JADE if t<.62 else OLIVE if t<.82 else LIME
            rosette_leaf(m,root+Y*(.088*t*size),d,span,height,arch,width*size,roll,ink,8)
    m.export((23,4,0),.28)


begin()
leaf_skin()
mist(MODELS.parent/'forest/reach/mist.png')
spray()
fern()
fiddle()
orchid()
anemone()
bells()
shelf()
crown_state = rng.getstate()
crown(True)
rng.setstate(crown_state)
crown()
distant()
aroid()
laurels()
frond()
torch()
fireworks()
ivy()
strangler()
sail()
lanterns()
save("violet")
