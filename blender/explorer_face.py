from bisect import bisect_left
from functools import lru_cache
from math import pi, radians

from mathutils.geometry import delaunay_2d_cdt

from explorer_mesh import SKIN, SPECIES, V, ease, paint, spline, weights


def fur(code):
    return paint(code, SKIN)


FUR, INK, CREAM = map(fur, {
    'raccoon': ('928e80', '39383e', 'f7e3bd'),
    'panda': ('f3e7cd', '303139', 'fff0cf'),
    'squirrel': ('b36136', '733323', 'fce0ab'),
    'bear': ('915135', '4b2922', 'e4b578'),
    'fox': ('da6432', '442726', 'fff1ce'),
}[SPECIES])


def face(parts):
    if SPECIES in ('bear', 'squirrel'):
        from explorer_bristle import face as build
    else:
        from explorer_woodcut import face as build
    build(parts)


def expressions(expression):
    features = expression()
    features.morphs = {}
    for key in ('Blink', 'Joy', 'Effort', 'Alarm', 'Dazed'):
        features.morphs[key] = expression(**{key.lower(): 1.}).vertices
    for key,gaze in [('Left',(-1,0)), ('Right',(1,0)), ('Up',(0,1)), ('Down',(0,-1))]:
        features.morphs[key] = expression(gaze=gaze).vertices
    return features


def point(x, y, z):
    chin = (30 if SPECIES in ('bear', 'squirrel') else 26)*ease(165,0,z)
    nape = 12*ease(150,15,z)*ease(40,-85,y)
    return V((.001*x, .001*y, 1.550+.001*(z-chin-nape)))


def sections(profile):
    path = spline(profile, 4)
    heights = [row[0] for row in path]

    @lru_cache(maxsize=512)
    def section(h):
        i = min(max(1, bisect_left(heights, h)), len(path)-1)
        a, b = path[i-1], path[i]
        t = (h-a[0])/(b[0]-a[0])
        return tuple(p+(q-p)*t for p,q in zip(a[1:],b[1:]))

    return section


def mirror(path):
    return path+[(-a,h) for a,h in reversed(path[1:-1])]


def temples(x,y,z):
    if y<0:
        return 'Head'
    u = abs(x)-.076
    height = 1.796
    if SPECIES=='raccoon':
        height -= .40*u+3.0*u*u
        reach = .74*ease(.097,.062,abs(u))*ease(.012,.046,abs(x))
    else:
        reach = ease(.070,.040,abs(u))
        height -= .014
    band = ease(.055,.024,abs(z-height))
    return weights('Head','BrowR' if x>0 else 'BrowL',reach*band)


def panel_loops(grid, edges, panels, radius, steps, border):
    loops = []
    for _,path in panels:
        outline = spline([path[-1]]+path+path[:2], steps)[steps:-steps-1]
        points = [V((radians(a)*radius,h)) for a,h in outline]
        if sum(p.x*q.y-q.x*p.y for p,q in zip(points,points[1:]+points[:1]))<0:
            points.reverse()
        loops.append(list(range(len(grid),len(grid)+len(points))))
        grid.extend(points)
        outer = len(grid)
        for i,p in enumerate(points):
            tangent = (points[(i+1)%len(points)]-points[i-1]).normalized()
            grid.append(p+V((tangent.y,-tangent.x))*border)
            edges.append((outer+i,outer+(i+1)%len(points)))
    return loops


def panel_centers(grid, loops, coords, faces):
    outlines = []
    for ring in loops:
        path = [tuple(grid[v]) for v in ring]
        xs,ys = zip(*path)
        outlines.append((min(xs),max(xs),min(ys),max(ys),
                         [(x,y,b,(a-x)/(b-y)) for (x,y),(a,b)
                          in zip(path,path[1:]+path[:1]) if y!=b]))

    def ink(tri):
        u = sum(coords[v][0] for v in tri)/len(tri)
        h = sum(coords[v][1] for v in tri)/len(tri)
        for i in reversed(range(len(outlines))):
            lo,hi,bottom,top,edges = outlines[i]
            if lo<=u<=hi and bottom<=h<=top and sum(
                    (y>h)!=(b>h) and u<x+(h-y)*k for x,y,b,k in edges)%2:
                return (i,)
        return ()
    return map(ink,faces)


def shell(part, surface, heights, radii, panels, coat, skin=None, flip=False, tip=None, texture=None):
    radius, step = radii
    grid = [(radians(a)*radius,h) for h in heights for a in range(-180,181,step)]
    edges = []
    if tip is not None:
        count = 360//step
        for h in (tip-1,tip):
            start = heights.index(h)*(count+1)
            edges.extend((i,i+1) for i in range(start,start+count))
    loops = panel_loops(grid, edges, panels, radius, 4, 1.25)
    coords, _, faces, _, _, labels = delaunay_2d_cdt(grid, edges, loops, 0, .04)
    if texture:
        labels = panel_centers(grid, loops, coords, faces)
    motif = [-1]*len(coords)
    for tri,groups in zip(faces,labels):
        if groups:
            for v in tri:
                motif[v] = max(motif[v],*groups)
    indices, seam = [], {}
    caps = {heights[0]:[], heights[-1]:[]}
    for i,(u,h) in enumerate(coords):
        a = u/radius
        back = abs(abs(a)-pi)<.0001
        if back and h in seam:
            indices.append(seam[h])
            continue
        tone = panels[motif[i]][0] if motif[i]>=0 else coat(a,h)
        if texture:
            tone = texture(tone,a,h,radius)
        idx = part.point(surface(a,h),tone,skin)
        indices.append(idx)
        if back:
            seam[h] = idx
        if h in caps:
            caps[h].append((a,idx))
    for tri in faces:
        part.faces.append(tuple(indices[k] for k in (tri if flip else reversed(tri))))
    for h,end in caps.items():
        part.faces.append(tuple(i for _,i in sorted(end,reverse=(h==heights[-1])!=flip)))
