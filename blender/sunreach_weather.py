from math import cos, sin, sqrt, tau
from pathlib import Path
from random import Random

import numpy as np

from explorer_fabric import save, smooth

ROOT = Path(__file__).resolve().parents[1]/'game/assets/sunreach'
SUN = np.array((.67,.48,-.70),dtype=np.float32)
SUN /= np.linalg.norm(SUN)


def periodic(seed, w, h, x, y):
    rng = np.random.default_rng(seed)
    values = rng.random((h,w),dtype=np.float32)-.5
    u,v = x*w,y*h
    i,j = np.floor(u).astype(np.int32),np.floor(v).astype(np.int32)
    a,b = smooth(0.,1.,u-i.astype(np.float32)),smooth(0.,1.,v-j.astype(np.float32))
    def row(k):
        return values[k%h,i%w]*(1.-a)+values[k%h,(i+1)%w]*a
    return row(j)*(1.-b)+row(j+1)*b


def blur(data, step=1):
    for axis in (0,1):
        data = .5*data+.25*(np.roll(data,step,axis)+np.roll(data,-step,axis))
    return data


def rgba(*fields):
    return np.rint(np.clip(np.stack(fields,axis=2),.0,1.)*255).astype(np.uint8)


def weather(path=ROOT/'breakers.png', n=2048):
    rng = Random(16285)
    u = rng.uniform
    metres = 660.
    grid = (np.arange(n,dtype=np.float32)+.5)/n
    def noise(seed,count):
        return periodic(seed,count,count,grid,grid[:,None])
    x = np.zeros((n,n),np.float32)
    z = np.zeros_like(x)
    lumps = np.zeros_like(x)
    for i in range(6):
        x += noise(31+i,18*2**i)*(.48**i)
        z += noise(45+i,18*2**i)*(.48**i)
        lumps += noise(29-i,39*2**i)*(.55**i)
    x *= 8.4
    z *= 8.4
    layer = 9.+7.*noise(7,9)+5.*noise(10,15)
    def dome(cx,cz,y,r,depth=0):
        radius = r/metres*n
        pad = int(radius*1.22+n*7./metres)+1
        dx = np.arange(-pad,pad+1)+round(cx*n/metres)
        dz = np.arange(-pad,pad+1)+round(cz*n/metres)
        region = np.ix_(dz%n,dx%n)
        stretch = u(.80,1.18)
        a = (((dx.astype(np.float32)+.5)*(metres/n)-cx)+x[region]*.55)/r
        b = (((dz.astype(np.float32)[:,None]+.5)*(metres/n)-cz)+z[region]*.55)/(r*stretch)
        distance = 1.-a*a-b*b
        sphere = y+min(16.,r*.68)*np.sqrt(np.maximum(0.,distance))+np.minimum(0.,distance)*r*1.75
        existing = layer[region]
        softness = max(.64,r*.10)
        layer[region] = np.maximum(existing,sphere)+np.maximum(0.,softness-np.abs(sphere-existing))**2/(4*softness)
        if depth<3 and r>5.:
            phi = u(0.,tau)
            for _ in range(rng.randint(4,7)):
                phi += u(.71,1.43)
                extent = u(.32,.94)
                h = y+min(16.,r*.68)*(sqrt(1.-extent**2)-u(.18,.40))
                dome(cx+r*extent*cos(phi),cz+r*extent*stretch*sin(phi),h,r*u(.24,.53),depth+1)
    for i in range(128):
        r = u(22.,53.)
        dome(u(0.,metres),u(0.,metres),u(1.,13.)+.13*r,r)
    layer += 3.9*lumps+7.*noise(433,5)
    layer = blur(layer)
    print('Cloud height range',float(layer.min()),float(layer.max()),flush=True)
    def light(field,step):
        def grad(axis):
            return (np.roll(field,-step,axis)-np.roll(field,step,axis))*(.5*n/(metres*step))
        a,b = grad(1),grad(0)
        return (SUN[1]-SUN[0]*a-SUN[2]*b)/np.sqrt(1.+a*a+b*b)
    lit = light(layer,2)*.33+light(blur(layer,4),6)*.49+light(blur(layer,11),16)*.18
    visibility = np.ones_like(x)
    ambient = np.zeros_like(x)
    for d in (1.1,2.6,4.,6.5,9.,12.5,16.,21.,27.,34.,43.,54.,70.):
        shift = (-round(d*SUN[2]*n/metres),-round(d*SUN[0]*n/metres))
        above = np.roll(layer,shift,(0,1))-(layer+d*SUN[1])
        scatter = 2.9+d*.25
        visibility = np.minimum(visibility,1.-smooth(-scatter,scatter,above))
    for d in (4,10,18,32,60,105):
        for axis in (0,1):
            valley = .5*(np.roll(layer,d,axis)+np.roll(layer,-d,axis))-layer
            ambient += np.clip(.5-valley*(1.5*n/metres/d),0.,1.)/12.
    soft = blur(blur(visibility,3),4)
    glow = lit*.46+.44
    luster = .6*ambient+.4*soft
    ink = .5+noise(740,6)*.75+noise(323,19)*.48+noise(248,37)*.29+noise(48,85)*.14
    save(path,rgba(layer/60.,glow,luster,ink))


def bank(seed):
    rng = Random(seed)
    u = rng.uniform
    height,width,depth = 256,640,96
    body = np.full((depth,height,width),-14.,dtype=np.float32)
    def puff(x,y,z,r,order):
        xw,yw,zw = r*u(.89,1.19),r*u(.73,1.06),r*u(.87,1.23)*.44
        def box(at,w,size):
            return slice(max(0,int(at-1.45*w-2)),min(size,int(at+1.45*w+3)))
        sx,sy,sz = box(x,xw,width),box(y,yw,height),box(z,zw,depth)
        dx = (np.arange(sx.start,sx.stop,dtype=np.float32)-x)/xw
        dy = (np.arange(sy.start,sy.stop,dtype=np.float32)-y)/yw
        dz = (np.arange(sz.start,sz.stop,dtype=np.float32)-z)/zw
        if min(len(dx),len(dy),len(dz))<1:
            return
        field = body[sz,sy,sx]
        local = r*(1.-np.sqrt(dx*dx+(dy*dy)[:,None]+(dz*dz)[:,None,None]))
        k = r*.39
        field[:] = np.maximum(field,local)+np.maximum(.0,k-np.abs(field-local))**2/(4*k)
        if order<3 and r>8.:
            phi = u(0,tau)
            for i in range(rng.randint(7,11)):
                phi += u(.32,.98)
                towards = u(-.91,.69)
                distance = u(.58,.93)*sqrt(1.-towards**2)
                puff(x+cos(phi)*xw*distance,y+sin(phi)*yw*distance,z+zw*towards,r*u(.21,.47),order+1)
    shift = u(-70.,70.)
    for cx in np.linspace(79.,width-79.,10):
        scale = 1.-abs(cx-width/2-shift)/380.
        y = u(119.,148.)-scale*u(5.,28.)
        thick = u(34.,47.)+max(0.,scale)*u(14.,43.)
        puff(cx+u(-9.,9.),y,u(38.,58.),thick,0)
    x = np.linspace(.0,1.,width,dtype=np.float32)
    y = np.linspace(.0,1.,height,dtype=np.float32)
    z = np.linspace(.0,1.,depth,dtype=np.float32)
    for i in range(5):
        pitch = 14*2**i
        power = 7.5*.57**i
        body += power*periodic(seed+i,pitch,2*pitch//5,x,y[:,None])
        body += .63*power*periodic(seed+i+10,pitch,pitch//3,x,z[:,None])[:,None,:]
        body += .49*power*periodic(seed+i+20,2*pitch//5,pitch//3,y,z[:,None])[:,:,None]
    edge = smooth(0.,.11,x)*smooth(1.,.89,x)
    rim = smooth(0.,.115,y)*smooth(1.,.66,y)
    body += (edge*rim[:,None]-1.)*52.
    density = smooth(-7.,12.,body)
    del body
    density *= (edge*rim[:,None])**1.5
    density *= (smooth(0.,.08,z)*smooth(1.,.94,z))[:,None,None]
    visible = np.exp(-density*.37)
    light = np.sqrt(visible)
    transmittance = np.cumprod(visible,axis=0)
    opacity = 1.-transmittance[-1]
    contribution = (1.-visible)*np.concatenate([np.ones_like(transmittance[:1]),transmittance[:-1]],axis=0)
    del transmittance,visible,density
    def scatter(axis,other,step,after=False):
        law = light.swapaxes(axis,0)
        power = contribution.swapaxes(axis,0)
        lum = np.zeros_like(law)
        sunshine = np.ones_like(law[0])
        indices = range(len(law)-1,-1,-1) if after else range(len(law))
        for i in indices:
            sunshine = np.roll(sunshine,step,other)
            sunshine *= law[i]
            lum[i] = sunshine*power[i]
        image = lum.swapaxes(axis,0).sum(axis=0)
        diffuse = blur(blur(blur(image,2),4),8)
        return np.sqrt((image*.81+diffuse*.19)/np.maximum(.01,opacity))
    front = scatter(0,0,1)
    back = scatter(0,0,1,True)
    side = scatter(1,1,-2)
    alpha = blur(opacity)
    return rgba(front,side,back,alpha)


def banks(path=ROOT/'cumulus.png'):
    atlas = [bank(seed) for seed in (275,1881,629,721,3834,9720,471,1441)]
    save(path,np.vstack([np.hstack(atlas[i:i+2]) for i in range(0,len(atlas),2)]))


def build():
    weather()
    banks()


if __name__=='__main__':
    build()
