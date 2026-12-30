from math import cos, pi, sin, tau
from pathlib import Path
from random import Random

import numpy as np

from explorer_fabric import save, smooth

ROOT = Path(__file__).resolve().parents[1]/'game/assets/sunreach'


class Plate:
    def __init__(self,seed,n):
        self.rng = Random(seed)
        self.n = n
        self.data = np.zeros((n,n,4),np.float32)
        self.data[:,:,:3] = (.45,.50,.50)

    def stroke(self,x,y,a,length,width,shade,stem=False):
        u = self.rng.uniform
        margin = round(self.n*(width*1.62))+2
        dx,dy = length*cos(a),length*sin(a)
        lo = lambda v: max(0,int(v*self.n)-margin)
        hi = lambda v: min(self.n,int(v*self.n)+margin)
        xs = slice(lo(min(x,x+dx)),hi(max(x,x+dx)))
        ys = slice(lo(min(y,y+dy)),hi(max(y,y+dy)))
        if xs.stop<=xs.start or ys.stop<=ys.start:
            return
        px = (np.arange(xs.start,xs.stop,dtype=np.float32)+.5)/self.n-x
        py = (np.arange(ys.start,ys.stop,dtype=np.float32)[:,None]+.5)/self.n-y
        axis = (px*cos(a)+py*sin(a))/length
        t = np.clip(axis,.0,1.)
        across = (-px*sin(a)+py*cos(a))/width
        if stem:
            edge = 1.-.66*t
            value = shade+.108*across
            side = .4*across
            tilt = .0
        else:
            arc = np.sin(pi*t)
            across += arc*u(-.36,.36)
            edge = (arc.clip(.0)**u(.48,.82))*(.78+.31*t)
            edge *= 1.+.023*np.sin(t*35.+u(0.,pi))+.012*np.sin(t*83.)
            tilt = u(-.59,.42)+(t-.55)*.8
            side = .28*across+.12*np.tanh(across*14.)+u(-.47,.47)
            rib = 1.-smooth(.0,.049,np.abs(across))
            stripe = t*7.-np.abs(across)*1.21
            vein = (1.-smooth(.0,.083,np.abs(stripe-np.rint(stripe))))*(1.-np.abs(across))
            seam = smooth(.0,.096,edge-np.abs(across))
            shine = .063*vein+.115*rib+.051*(1.-seam)
            value = shade+.21*(t-.53)+shine+.061*np.tanh(across*14.)
        width_px = max(.7,self.n*width)
        coverage = smooth(-.56,.56,(edge-np.abs(across))*width_px)
        coverage *= smooth(-.62,.62,np.minimum(axis,1.-axis)*self.n*length)
        page = self.data[ys,xs]
        nx = .5+.5*(cos(a)*tilt-sin(a)*side)
        ny = .5-.5*(sin(a)*tilt+cos(a)*side)
        for i,c in enumerate([value,nx,ny]):
            page[:,:,i] += (c-page[:,:,i])*coverage
        page[:,:,3] += coverage*(1.-page[:,:,3])

    def tuft(self,small):
        u = self.rng.uniform
        leaves = []
        lift = u(-.18,.18)
        for _ in range(36 if small else 11):
            x = u(-.37,.37) if small else u(-.29,.29)
            row = u(.0,1.)
            y = .30+.21*(x/.36)**2+lift*x+.26*row
            strength = .87-.39*row-.11*abs(x)
            for i in range(7 if small else 6):
                a = i*2.39996+u(-.42,.42)+x*6.1
                span = u(.076,.155) if small else u(.13,.233)
                end_x = .50+x+cos(a)*span
                end_y = y+sin(a)*span*.68+span*(row*.68-.18)
                if not (.04<end_x<.96 and .04<end_y<.94):
                    continue
                dx,dy = end_x-x-.50,end_y-y
                length = np.hypot(dx,dy)
                leaves.append((y+u(-.046,.046),x+.5,y,np.arctan2(dy,dx),length,
                               span*u(.23,.42),strength+u(-.15,.08)))
        for _,*params in sorted(leaves,reverse=True):
            self.stroke(*params)

    def spray(self,spread):
        u = self.rng.uniform
        spine = u(-.14,.14)
        length = u(.51,.66)
        self.stroke(.5,.93,-pi*.5+spine,length,.012,.26,True)
        rows = 7 if spread else 4
        for i in range(rows):
            t = .15+.76*i/rows
            for sign in [-1,1]:
                off = t+u(.0,.065)
                x,y = .50+sin(spine)*off*length,.93-cos(spine)*off*length
                a = -pi*.5+spine+sign*(1.91-t*1.27+u(-.32,.17))
                span = u(.27,.40)*(1.15-t*.46)
                self.stroke(x,y,a,span,span*u(.17,.29),.24+.48*t+u(-.057,.113))
        self.stroke(.50+sin(spine)*length*.87,.93-cos(spine)*length*.87,
                    -pi*.5+spine,.866-length*.87,.086,.77)

    def pixels(self):
        edge = smooth(.0,.035,np.linspace(.0,1.,self.n))
        self.data[:,:,3] *= (edge*edge[::-1])*(edge*edge[::-1])[:,None]
        return np.rint(np.clip(self.data,0.,1.)*255).astype(np.uint8)


def build(path=ROOT/'sprays.png',n=384):
    pages = []
    for i in range(16):
        tile = Plate(418+i*125,n)
        if i<8:
            tile.tuft(i<4)
        elif i<15:
            tile.spray(i<12)
        else:
            tile.stroke(.5,.98,-pi*.5,.95,.372,.54)
        pages.append(tile.pixels())
    save(path,np.vstack([np.hstack(pages[i:i+4]) for i in range(0,len(pages),4)]))


if __name__=='__main__':
    build()
