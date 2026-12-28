from pathlib import Path
from struct import pack
import zlib

import numpy as np

PATH = Path(__file__).resolve().parents[1] / "game/assets/explorer/wear.png"
BRUSHES = PATH.with_name("woodcut.png")
N = 1024


def unwrap(piece, mesh, coords):
    points = np.asarray(piece.vertices)
    for start, face, rows, cols in piece.strips:
        grid = points[start:start+rows*cols].reshape(rows,cols,3)
        steps = np.linalg.norm(np.roll(grid,-1,axis=1)-grid,axis=2).mean(axis=0)
        if steps.sum()<.105:
            continue
        seam = 3*cols//4
        across = np.r_[0.,np.cumsum(np.roll(steps,-seam))]
        rise = np.linalg.norm(np.diff(grid,axis=0),axis=2).mean(axis=1)
        along = np.r_[0.,np.cumsum(rise)]
        for i in range((rows-1)*cols):
            quad = mesh.polygons[face+i]
            end = (i+1)%cols == seam
            for loop in quad.loop_indices:
                row, col = divmod(mesh.loops[loop].vertex_index-start,cols)
                u = cols if end and col==seam else (col-seam)%cols
                coords[loop] = (across[u],along[row])


def smooth(a, b, val):
    f = np.clip((val-a) / (b-a), 0, 1)
    return f * f * (3 - 2 * f)


def woodcut():
    width, height = 1024, 768
    def fract(x):
        return x-np.floor(x)
    def dab(x,y):
        a,b,c = fract(x*.1031),fract(y*.1030),fract(x*.0973)
        k = a*(b+33.33)+b*(c+33.33)+c*(a+33.33)
        return fract((a+k+b+k)*(c+k))
    def grain(x,y):
        u,v = np.floor(x),np.floor(y)
        s,t = smooth(0,1,x-u),smooth(0,1,y-v)
        def row(d):
            return (1-s)*dab(u,v+d)+s*dab(u+1,v+d)
        return (1-t)*row(0)+t*row(1)
    def tile(x,y):
        shadow = grain(x*13,y*23)
        tilt = .31-.90*smooth(.12,.22,y)
        tilt = tilt+(1.37-tilt)*smooth(.27,.33,y)
        tilt = tilt+.42*(shadow-.5)-.23*np.sin(29*np.abs(x))
        a,b = np.sign(x)*np.cos(tilt),np.sin(tilt)
        def strokes(scale,offset,weight):
            u,v = x*scale+offset,y*scale+offset
            result = 0.
            for j in (-1,0,1):
                for i in (-1,0,1):
                    m,n = np.floor(u)+i,np.floor(v)+j
                    g,k = dab(m,n),dab(m+77,n+77)
                    dx,dy = u-m-g,v-n-k
                    t = dx*a+dy*b
                    d = dx*b-dy*a+.38*t*(k-.5)
                    w = weight*(.42+.91*g)*(1-.65*t)
                    cut = smooth(0,.47,.78-np.abs(t)-np.abs(d)/np.maximum(.01,w))
                    result = result+cut*(dab(m-28,n-28)-.47)
            return result
        broad = (smooth(.33,.76,shadow)-.5)*.136+(grain(x*52,y*57)-.5)*.115
        broken = .51*strokes(25,0,.156)+.49*strokes(44,7.1,.095)
        fine = .39*strokes(69,-62.37,.14)
        return np.stack((.5+3.8*broad,.5+.75*broken,.5+1.3*fine),axis=2)
    x = (np.arange(width,dtype=np.float32)+.5)*(.72/width)-.36
    y = (np.arange(height,dtype=np.float32)+.5)*(.54/height)-.06
    values = np.vstack([tile(x,v[:,None]) for v in np.array_split(y,8)])
    return np.rint(np.clip(values,0,1)*255).astype(np.uint8)


def build():
    rng = np.random.default_rng(41966)
    x = np.arange(N, dtype=np.float32) / N
    y = x[:, None]

    def field(nx, ny=None):
        ny = ny or nx
        random = rng.standard_normal((ny, nx), dtype=np.float32)

        def fill(data, scale, axis):
            t = x * scale
            i = t.astype(np.int32)
            f = t - i
            u = (f * f * (3 - 2 * f)).astype(np.float32)
            if axis == 0:
                u = u[:, None]
            return (np.take(data, i, axis) * (1-u) +
                    np.take(data, (i+1) % scale, axis) * u)
        return fill(fill(random, nx, 1), ny, 0)

    def norm(val):
        return np.clip((val - np.mean(val)) / np.std(val), -3.45, 3.45)

    grain = rng.standard_normal((N,N), dtype=np.float32)
    patches = (.28 * field(5) + .32 * field(13) + .37 * field(27) +
               .28 * field(63) + .26 * field(167) + .18 * field(321))
    threads = norm(.55 * field(289, 29) + .3 * field(71, 411) + .25 * grain)
    uneven = patches + .16 * threads
    worn = smooth(.51, .91, uneven)
    weave = (np.sin(np.pi*2*(x*210 + field(17)*.27)) *
             np.sin(np.pi*2*(y*268 + field(27)*.22)))
    cotton = norm(.65 * uneven + worn*.56 + .21 * threads + .32 * weave)
    scratch = smooth(1.5,2.28,field(27,474) + .71*field(21,9))
    patina = norm(.77 * patches + .23 * field(206) + .28*grain)
    leather = norm(.57 * patina + 1.2 * scratch + smooth(1.,2.5,patina))
    pores = norm(.47 * field(28) + .39 * field(152) + .36 * field(502) + .36 * grain)
    pores *= .65
    for s in (-1,1):
        for k in range(91):
            a = rng.uniform(.009,.065)
            h = .004*np.sin(a*78.)+rng.normal(0,.0068)
            u = int(N*(.5+s*a*4.03))
            v = int(N*(.5-4.03*h))
            rx = rng.uniform(1.28,4.5)
            ry = rx*rng.uniform(.69,1.13)
            y0,x0 = np.ogrid[-9:10,-9:10]
            d2 = x0*x0/(rx*rx)+y0*y0/(ry*ry)
            mark = (1.-smooth(.36,2.18,d2))*rng.uniform(1.13,3.68)
            pores[v-9:v+10,u-9:u+10] -= mark
    pores = np.maximum(pores,-3.43)
    fibres = norm(.49*field(26,4)+.57*field(63,5)+.62*field(153,7)+
                  .45*field(324,16)+.20*field(414,51))
    pixels = np.stack((cotton, leather, pores, fibres), axis=2)
    out = np.rint(127.5 + pixels * 36.7).astype(np.uint8)
    save(PATH,out)
    save(BRUSHES,woodcut())


def save(path,out):
    height,width,channels = out.shape
    raw = b"".join(b"\0" + row.tobytes() for row in out)

    def block(name, data):
        return pack(">I", len(data)) + name + data + pack(">I", zlib.crc32(name+data))

    path.parent.mkdir(exist_ok=True, parents=True)
    header = pack(">IIBBBBB", width, height, 8, 6 if channels==4 else 2, 0, 0, 0)
    png = (b"\x89PNG\r\n\x1a\n" + block(b"IHDR", header) +
           block(b"IDAT", zlib.compress(raw)) + block(b"IEND", b""))
    if not path.exists() or path.read_bytes() != png:
        path.write_bytes(png)


if __name__ == "__main__":
    build()
