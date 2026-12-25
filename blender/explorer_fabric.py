"""Tile one metre of unlit wear in bind space so it follows the garment.

RGBA stores canvas, scratched hide, sun wear with pores, and combed fibres.
"""
from pathlib import Path
from struct import pack
import zlib

import numpy as np

PATH = Path(__file__).resolve().parents[1] / "game/assets/explorer/wear.png"
N = 1024


def build():
    rng = np.random.default_rng(41966)
    x = np.arange(N, dtype=np.float32) / N
    y = x[:, None]

    def field(nx, ny=None):
        # Catmull-like ease on a wrapped grid. Long narrow cells produce
        # rubbing in the direction of the fibres.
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

    def smooth(a, b, val):
        f = np.clip((val-a) / (b-a), 0, 1)
        return f * f * (3 - 2 * f)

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
    # Embed freckles in cheek and nose colour so they cannot catch rim light.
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
    raw = b"".join(b"\0" + row.tobytes() for row in out)

    def block(name, data):
        return pack(">I", len(data)) + name + data + pack(">I", zlib.crc32(name+data))

    PATH.parent.mkdir(exist_ok=True, parents=True)
    header = pack(">IIBBBBB", N, N, 8, 6, 0, 0, 0)
    png = (b"\x89PNG\r\n\x1a\n" + block(b"IHDR", header) +
           block(b"IDAT", zlib.compress(raw)) + block(b"IEND", b""))
    if not PATH.exists() or PATH.read_bytes() != png:
        PATH.write_bytes(png)


if __name__ == "__main__":
    build()
