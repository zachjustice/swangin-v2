from collections import defaultdict

from mathutils import Vector
from mathutils.bvhtree import BVHTree

from sunreach_foliage import Canopy, convert
from sunreach_shoots import Ramification, ShootMesh


def inside(tree,point):
    p = convert(point)
    nearest,normal,_,_ = tree.find_nearest(p)
    return (p-nearest).dot(normal)<0


def single_exit(tree,path):
    exited = False
    for p,q in zip(path,path[1:]):
        d = (q-p).normalized()
        hit,normal,_,_ = tree.ray_cast(p,d,(q-p).length)
        if hit is None:
            continue
        if exited or normal.dot(d)<=0:
            return False
        exited = True
        length = (q-hit).length-.0001
        if length>0 and tree.ray_cast(hit+d*.0001,d,length)[0] is not None:
            return False
    return exited


def surface(points,faces,start):
    return BVHTree.FromPolygons(points[start:],[tuple(k-start for k in f) for f in faces])


def grow_frame(wood,growth):
    limbs = {}
    for name,path,seed,sides in growth:
        base,first = len(wood.points),len(wood.faces)
        wood.grow(path,seed,sides)
        if name.startswith('Root'):
            continue
        limb = surface(wood.points,wood.faces[first:],base)
        if limbs:
            parent = name.removesuffix(' fork') if name.endswith(' fork') else 'Leader'
            hits = {label for label,other in limbs.items() if limb.overlap(other)}
            if hits!={parent} or not single_exit(limbs[parent],[convert(Vector(k[:3])) for k in path]):
                raise RuntimeError(f'{name} must join only {parent}, found {hits}')
        limbs[name] = limb


class Sprays(Ramification):
    def __init__(self):
        super().__init__()
        self.candidates = ShootMesh('Candidates')
        self.paths = []
        self.owners = []
        self.stack = []

    def attach(self,mesh,path,widths,sides,depth):
        if depth:
            widths[0] *= .62
        index = len(self.paths)
        base = len(self.candidates.points)
        start = len(self.candidates.faces)
        self.candidates.extend(path,widths,sides)
        self.owners.extend([index]*(len(self.candidates.faces)-start))
        parent = self.stack[depth-1] if depth else -1
        self.paths.append((mesh,path,widths,sides,parent,start,base))
        self.stack[depth:] = [index]

    def prune(self,bark):
        points = [v.co.copy() for v in bark.vertices]
        faces = [tuple(f.vertices) for f in bark.polygons]
        trunk = BVHTree.FromPolygons(points,faces,all_triangles=True)
        wood = BVHTree.FromPolygons(self.candidates.points,self.candidates.faces)
        contacts = defaultdict(lambda: defaultdict(set))
        for a,b in wood.overlap(wood):
            i,j = self.owners[a],self.owners[b]
            if i>j:
                contacts[i][j].add(a)
        for a,_ in wood.overlap(trunk):
            contacts[self.owners[a]][-1].add(a)
        ends = {}
        kept = {-1:trunk}
        for i,(mesh,path,widths,sides,parent,start,origin) in enumerate(self.paths):
            hits = contacts[i]
            if hits.keys() & kept.keys() != {parent}:
                continue
            rings = {max(0,f-start-1)//sides for f in hits[parent]}
            if len(rings)!=max(rings)-min(rings)+1 or max(rings)>=len(path)-2:
                continue
            if parent>=0 and inside(trunk,path[0]):
                continue
            if not single_exit(kept[parent],list(map(convert,path))):
                continue
            end = origin+sides*len(path)
            vertices = list(map(Vector,self.candidates.points[origin:end]))
            if not all(single_exit(kept[parent],vertices[j::sides]) for j in range(sides)):
                continue
            base = len(mesh.points)
            offset = len(points)-base
            first = len(mesh.faces)
            mesh.extend(path,widths,sides)
            mesh.tips[-1] += (i,)
            kept[i] = surface(mesh.points,mesh.faces[first:],base)
            points.extend(mesh.points[base:])
            faces.extend(tuple(k+offset for k in f) for f in mesh.faces[first:])
            for j in range(len(faces)-sides-1,len(faces)):
                ends[j] = i
        print('Shoots',len(kept)-1,'of',len(self.paths),flush=True)
        return self.arms,self.twigs,Crown(BVHTree.FromPolygons(points,faces),ends)


BOX = [(0,1,2,3),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]


class Crown(Canopy):
    def __init__(self,wood,ends):
        super().__init__(clear_fork=False)
        self.wood = wood
        self.ends = ends
        self.stem = -1
        self.bud = None

    def tips(self,shoots):
        for p,d,index in shoots.tips:
            self.stem = index
            self.bud = p
            yield p,d

    def volume_radius(self,spread):
        nearby = self.wood.find_nearest_range(convert(self.bud),spread)
        return .94*min((d for _,_,f,d in nearby if self.ends.get(f)!=self.stem),default=spread)

    def clear(self,p,x,y,pad):
        n = x.cross(y).normalized()
        spread = pad/x.normalized().cross(y.normalized()).length
        x = x+x.normalized()*spread
        y = y+y.normalized()*spread
        corners = [convert(p+d+n*z) for z in (-pad,pad) for d in (-x-y,x-y,x+y,y-x)]
        box = BVHTree.FromPolygons(corners,BOX)
        return all(self.ends.get(f)==self.stem for _,f in box.overlap(self.wood))

    def frond(self,center,right,up,normal,cell,warmth,wind,bend=.0):
        for size in (1.,.73,.48,.31):
            p = self.bud.lerp(center,size)
            x,y = right*size,up*size
            if self.clear(p,x,y,.22*wind*size+.01) and not inside(self.wood,p):
                super().frond(p,x,y,normal,cell,warmth,wind*size)
                return
