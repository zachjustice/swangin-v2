"""Use metres, Blender +Y forward, one skin and one material.
Vertex RGB stores linear colour. Alpha indexes the finish.
"""
import sys
from math import pi, sin, cos, copysign
from functools import lru_cache
from mathutils import Vector


# Each explorer has a tailored outfit. Both ranger variants use the green kit.
HUNTER = "--hunter" in sys.argv
SCOUT = "--scout" in sys.argv
IRIS = "--iris" in sys.argv
MALE = HUNTER or SCOUT
TITLE = next((key for key in ("hunter", "scout", "iris", "panda") if "--"+key in sys.argv), "ranger")
SPECIES = {"ranger": "raccoon", "scout": "bear", "hunter": "squirrel", "iris": "fox", "panda": "panda"}[TITLE]


def cut(ranger, hunter, scout, iris):
    """Select a pattern or measurement for the current sculpture."""
    return iris if IRIS else hunter if HUNTER else scout if SCOUT else ranger


SHOULDER = cut(.166, .184, .224, .159)
HIP = cut(.091, .088, .108, .101)

# Keep the finish indices in sync with explorer.gdshader.
(COTTON, SHIRT, NECK_FUR, SKIN, ARM_FUR, LEATHER, BRASS, EYE, GLINT, SILK, DENIM,
 LINEN, BAG, BLANKET, PAW_FUR, STITCH) = range(16)
V = Vector
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
SIDES = ((-1, "L"), (1, "R"))


@lru_cache(maxsize=None)
def paint(hex_code, finish=COTTON):
    def lin(i):
        t = int(hex_code[i:i + 2], 16) / 255
        return t / 12.92 if t <= .04045 else ((t + .055) / 1.055) ** 2.4
    return (lin(0), lin(2), lin(4), (finish + .5) / 16)


def shade(c, n):
    return c[0]*n, c[1]*n, c[2]*n, c[3]


def mix(a, b, t):
    return tuple(v + (w - v) * t for v, w in zip(a[:3], b[:3])) + (a[3],)


def ease(a, b, x):
    t = min(1, max(0, (x-a) / (b-a)))
    return t*t*(3 - 2*t)


def spow(x, p):
    return copysign(abs(x)**p, x)


def weights(a, b, t):
    if t <= 0:
        return a
    if t >= 1:
        return b
    return {a: 1-t, b: t}


def spline(keys, steps=2):
    """Interpolating cubic through tuples of section parameters."""
    if steps == 1:
        return list(keys)
    out = []
    for i in range(len(keys) - 1):
        a, b, c, d = (keys[max(0, min(j, len(keys)-1))] for j in (i-1, i, i+1, i+2))
        for k in range(steps):
            t = k / steps
            out.append(tuple(
                y + .5*t*(z-x + t*(2*x - 5*y + 4*z-w + t*(-x+3*y-3*z+w)))
                for x, y, z, w in zip(a,b,c,d)
            ))
    return out + [keys[-1]]


class Piece:
    """One named, editable part of the outfit in the source .blend."""

    def __init__(self, label, joint):
        self.label = label
        self.joint = joint
        self.vertices = []
        self.colors = []
        self.binding = []
        self.faces = []
        self.texcoord = []

    def point(self, p, color, skin, uv=None):
        idx = len(self.vertices)
        self.vertices.append(tuple(p))
        if callable(color):
            color = color(*p)
        self.colors.append(color)
        if skin is None:
            skin = self.joint
        if callable(skin):
            skin = skin(*p)
        self.binding.append(skin)
        if uv is None:
            uv = (p[0] + .47*p[1], p[2] - .43*p[1])
        self.texcoord.append(uv)
        return idx

    def bridge(self, lo, hi, wrap=True, flip=False):
        n = len(lo)
        for j in range(n if wrap else n-1):
            k = (j+1) % n
            face = lo[j], lo[k], hi[k], hi[j]
            self.faces.append(face[::-1] if flip else face)

    def patch(self, cols, rows, fn, color, skin=None, flip=False):
        """Rectangular parametric surface. Normal follows d/du cross d/dv."""
        prev = None
        for j in range(rows+1):
            line = []
            for i in range(cols+1):
                u, v = i/cols, j/rows
                c = color(u, v) if callable(color) else color
                line.append(self.point(fn(u,v), c, skin, (u, v)))
            if prev:
                self.bridge(prev, line, False, flip)
            prev = line

    def loft(self, rings, n, color, skin=None, warp=None, caps=True):
        """Join (origin, width axis, depth axis, roundness) sections.
        Optional warp(point, section_fraction, angle) reshapes each ring.
        """
        prev = None
        along = 0
        for i, (center, u, v, power) in enumerate(rings):
            if i:
                along += (V(rings[i-1][0])-V(center)).length
            center, u, v = V(center), V(u), V(v)
            sec = []
            for j in range(n):
                a = 2*pi*j/n
                p = center + u*spow(cos(a), power) + v*spow(sin(a), power)
                if warp:
                    p = warp(p, i/(len(rings)-1), a)
                c = color[i] if isinstance(color, list) else color
                uv = (along, 0) if not callable(c) and int(c[3]*16)==STITCH else None
                sec.append(self.point(p, c, skin, uv))
            if not prev:
                if caps:
                    self.faces.append(tuple(reversed(sec)))
            else:
                self.bridge(prev, sec)
            prev = sec
        if caps:
            self.faces.append(tuple(prev))

    def stack(self, path, color, n=16, skin=None, power=1, x=0, y=0, steps=1, warp=None, caps=True):
        """Vertical profile specified by (height, width, depth, y offset, x offset)."""
        rings = []
        for z, rx, ry, *offset in spline(path, steps):
            dy, dx = (offset + [0, 0])[:2]
            rings.append(((x+dx, y+dy, z), (rx,0,0), (0,ry,0), power))
        self.loft(rings, n, color, skin, warp, caps)

    def puff(self, center, radii, color, n=12, rows=7, power=1, skin=None,
             axes=(X,Y,Z), warp=None):
        """Soft box or ellipsoid in a local frame."""
        a, b, c = (axis*r for axis, r in zip(axes, radii))
        rings = []
        for i in range(rows+1):
            t = pi*(i/rows - .5)
            r, z = max(spow(cos(t), power), .014), spow(sin(t), power)
            rings.append((V(center) + c*z, a*r, b*r, power))
        self.loft(rings, n, color, skin, warp)

    def sweep(self, path, r, color, n=7, steps=1, skin=None, guide=None,
              power=1, warp=None, twist=0):
        """Parallel-transport a section along the path. Each knot takes a radius
        or (width, depth). The guide sets the initial width axis.
        """
        keys = []
        for i, p in enumerate(path):
            size = r[i] if isinstance(r, list) else r
            dims = size if isinstance(size, tuple) else (size, size)
            keys.append(tuple(p)+dims)
        data = spline(keys, steps)
        points = [V(k[:3]) for k in data]
        rings = []
        u = guide
        for i, p in enumerate(points):
            direction = (points[min(i+1,len(points)-1)] - points[max(0,i-1)]).normalized()
            if u is None or abs(u.dot(direction)) > .998:
                u = X if abs(direction.x) < .92 else Y
            u = (u-direction*direction.dot(u)).normalized()
            v = direction.cross(u)
            t = i/(len(points)-1)
            a = twist*t
            ru, rv = max(.00004,data[i][3]), max(.00004,data[i][4])
            rings.append((p, (u*cos(a)+v*sin(a))*ru, (v*cos(a)-u*sin(a))*rv, power))
        self.loft(rings, n, color, skin, warp)

    def loop(self, center, half, radius, color, axes=(X,Z), power=.36, n=16,
             skin=None, segments=5):
        """A continuous buckle, seam or cord around a plane."""
        u, v = axes
        normal = u.cross(v).normalized()
        line = [V(center) + half[0]*u*spow(cos(2*pi*j/n),power) +
                half[1]*v*spow(sin(2*pi*j/n),power) for j in range(n)]
        first = last = None
        along = 0
        for i, p in enumerate(line):
            if i:
                along += (p-line[i-1]).length
            tangent = (line[(i+1)%n] - line[(i-1)%n]).normalized()
            ortho = tangent.cross(normal)
            sec = []
            for j in range(segments):
                a = j*2*pi/segments
                q = p + radius*(normal*cos(a)+ortho*sin(a))
                uv = (along, 0) if int(color[3]*16)==STITCH else None
                sec.append(self.point(q,color,skin,uv))
            if first:
                self.bridge(last, sec)
            else:
                first = sec
            last = sec
        self.bridge(last, first)
