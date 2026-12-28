from math import asin, cos, exp, pi, sin

from mathutils.bvhtree import BVHTree
from mathutils.geometry import delaunay_2d_cdt

from explorer_face import fur, mirror, panel_loops, point, sections, shell, temples
from explorer_mesh import EYE, SIDES, V, ease, mix, paint, spline


RADIUS = 155.
FUR, SHADE, DARK, LIGHT, CREAM, INK = map(fur, (
    '948a7a', '635d58', '413d44', 'c5b9a1', 'ffecc6', '2f2d38'))
SKULL = [
    (0,5,54,43,49,0,36), (5,64,98,-5,39,10,43), (16,125,134,-56,24,38,51),
    (39,200,143,-92,15,55,59), (64,239,153,-112,10,76,62),
    (74,244,152,-118,9,82,61), (91,237,150,-128,7,78,58),
    (123,220,146,-142,4,39,54), (159,198,144,-151,1,10,51),
    (203,169,139,-154,-5,0,45), (252,148,114,-137,-10,0,42),
    (287,119,77,-106,-16,0,41), (310,74,34,-67,-18,0,42),
    (319,36,6,-43,-19,0,43), (321,5,-15,-23,-19,0,44)
]
skull = sections(SKULL)


def cranium(a, h):
    width, forehead, rear, side, lift, spread = skull(h)
    x, c = width*sin(a), cos(a)
    if c<0:
        y = side+(side-rear)*c
    else:
        y = side+(forehead-side)*c + lift*exp(-(x/spread)**2)*c
    return point(x, y, h)


def fitted(x, h, depth=0):
    p = cranium(asin(x/skull(h)[0]), h)
    p.y += depth*.001
    return p


def guides():
    mask = mirror([(0,291),(3,284),(5,260),(7,230),(11,214),(19,209),
                   (31,206),(42,187),(48,163),(49,135),(44,114),(35,102),
                   (25,100),(16,109),(9,119),(4,121),(0,116)])
    cheeks = [(34,46),(36,81),(46,109),(60,131),(77,132),(97,117),(106,91),
              (101,61),(85,44),(62,33),(45,32)]
    muzzle = mirror([(0,113),(10,104),(16,86),(18,61),(21,37),(19,23),(11,14),(0,12)])
    markings = [(INK,mask),(CREAM,muzzle)]+[(CREAM,[(s*a,h) for a,h in cheeks]) for s,_ in SIDES]

    arch = [(9,239),(10,256),(17,266),(28,266),(39,252),(50,231),
            (57,211),(54,201),(44,201),(32,212),(23,221),(14,227)]
    return markings+[(CREAM,[(s*a,h) for a,h in arch]) for s,_ in SIDES]


def bands():
    bridge = mirror([(0,295),(3,279),(4.9,256),(7.1,242),(6.2,250),
                     (10.3,221),(16,210),(29,206),(42,194),(52,177),
                     (43,181),(61,154),(52,156),(63,137),(51,141),
                     (55,123),(42,113),(45,116),(33,100),(25,99),
                     (15,112),(9,118),(5,117),(0,111)])
    chin = mirror([(0,113),(6,110),(14,98),(19,80),(16,82),(22,63),(20,65),
                   (24,48),(20,27),(13,16),(0,12)])
    panels = [(INK,bridge),(CREAM,chin)]
    for s,_ in SIDES:
        def mark(tone,path):
            panels.append((tone,[(s*a,h) for a,h in path]))
        mark(mix(FUR,SHADE,.51),[(33,88),(49,119),(55,114),(81,137),(75,130),
                                 (95,141),(123,117),(103,111),(116,99),
                                 (106,100),(95,62),(70,30),(50,24),(32,38)])
        mark(CREAM,[(32,45),(35,75),(42,100),(40,92),(51,112),
                    (54,103),(72,134),(69,123),(96,126),(108,111),(96,109),
                    (107,101),(98,89),(101,87),(92,52),(60,34),(43,34)])
        mark(mix(CREAM,LIGHT,.63),[(38,48),(56,63),(54,57),(79,85),(74,75),
                                   (96,87),(91,64),(69,48),(56,42)])
        mark(mix(INK,fur('677380'),.175),[(11,198),(21,202),(33,196),(45,184),
                                         (40,183),(50,167),(35,177),(27,180)])
        mark(mix(DARK,LIGHT,.20),[(28,120),(36,131),(34,126),(44,137),
                                   (41,129),(48,132),(39,119),(35,116)])
        mark(mix(LIGHT,FUR,.46),[(5,287),(13,299),(24,301),(21,298),
                                 (37,289),(28,291),(33,286),(15,292)])
        mark(mix(FUR,SHADE,.61),[(34,216),(53,201),(67,181),(60,187),
                                  (84,169),(73,170),(93,154),(79,157),(61,169)])
        mark(mix(LIGHT,FUR,.16),[(57,207),(66,211),(84,201),(79,200),(98,179),
                                  (89,182),(93,175),(75,190)])
        brow = [(9,224),(11,244),(20,256),(31,252),(43,236),(56,211),(46,217),
                (49,211),(35,216),(25,219),(17,219)]
        mark(CREAM,[(a,h+s*(5.2-.15*(a-9))) for a,h in brow])
    return panels


def tint(a,h):
    width = abs(sin(a))
    back = ease(.04,-.72,cos(a))
    mantle = .32*back+.44*ease(.19,.96,width)*ease(240,82,h)+.44*ease(106,8,h)
    high = .13*ease(212,320,h)+.094*(.5+.5*cos(a*6+h*.024))
    return mix(mix(FUR,SHADE,min(.94,mantle)),LIGHT,high)


def interpolate(part, triangle, domain, uv):
    ia,ib,ic = triangle
    a,b,c = domain[ia],domain[ib],domain[ic]
    area = (b-a).cross(c-a)
    u = (uv-a).cross(c-a)/area
    v = (b-a).cross(uv-a)/area
    wa,wb,wc = 1-u-v,u,v
    p = V(part.vertices[ia])*wa+V(part.vertices[ib])*wb+V(part.vertices[ic])*wc
    binding = {}
    for index,weight in zip(triangle,(wa,wb,wc)):
        links = part.binding[index]
        if isinstance(links,str):
            links = {links:1.}
        for name,influence in links.items():
            binding[name] = binding.get(name,0.)+weight*influence
    return part.point(p,FUR,binding)


def inlay(part, domain, panels):
    grid = domain[:]
    seam, shell_faces = [], []
    for face in part.faces:
        if len(face)!=3 or max(domain[k].x for k in face)-min(domain[k].x for k in face)>RADIUS*pi:
            seam.append(face)
        else:
            shell_faces.append(tuple(reversed(face)))
    edges = []
    loops = panel_loops(grid, edges, panels, RADIUS, 3, 1.08)
    uv,_,tris,sources,_,labels = delaunay_2d_cdt(grid, edges, shell_faces+loops, 0, .003)
    motif = [-1]*len(uv)
    mapping = {i:k for i,source in enumerate(sources) for k in source if k<len(domain)}
    if len(mapping)!=len(domain):
        raise ValueError('Lost raccoon skull vertices while cutting the mask')
    part.faces = seam
    for tri,groups in zip(tris,labels):
        if not groups or min(groups)>=len(shell_faces):
            continue
        original = shell_faces[min(groups)]
        tag = max(groups)-len(shell_faces)
        for k in tri:
            motif[k] = max(motif[k],tag)
            if k not in mapping:
                mapping[k] = interpolate(part, original, domain, uv[k])
        part.faces.append(tuple(mapping[k] for k in reversed(tri)))
    for k,index in mapping.items():
        a,h = uv[k]
        part.colors[index] = panels[motif[k]][0] if motif[k]>=0 else tint(a/RADIUS,h)


def mask(head):
    domain = []

    def surface(angle,height):
        domain.append(V((angle*RADIUS,height)))
        return cranium(angle,height)

    heights = [h for h,*_ in spline(SKULL,3)]
    shell(head, surface, heights, (RADIUS,4), guides(), lambda a,h:FUR, temples)
    tree = BVHTree.FromPolygons(head.vertices, head.faces)
    inlay(head, domain, bands())
    return tree


def contact(tree, p, depth):
    nearest = tree.ray_cast((p.x,.38,p.z),(0,-1,0))[0]
    nearest.y += depth*.001
    return nearest


def ear_tint(part, side, cap, base):
    for i,((x,y,z),color) in enumerate(zip(part.vertices,part.colors)):
        h = 1000*(z-1.550)
        if color==cap:
            tone = mix(INK,DARK,.2*ease(367,392,h))
        elif color==base:
            tone = mix(FUR,LIGHT,.54*ease(294,367,h))
        else:
            tone = mix(fur('af8067'),fur('ebc298'),ease(359,306,h+110*x*side))
        part.colors[i] = tone


def nose(head):
    first = len(head.vertices)
    y = fitted(0,93,3).y*1000

    def taper(p,t,a):
        return point(31*p.x*(1+.23*p.z), y+20*p.y, 93+22*p.z)

    floor = paint('1d171c',EYE)
    high = paint('755047',EYE)
    warm = paint('3c2929',EYE)
    head.puff((0,0,0),(1,1,1),floor,24,13,.91,warp=taper)
    for i in range(first,len(head.vertices)):
        x,_,z = head.vertices[i]
        dz = (z-1.55)*1000
        tone = mix(floor,warm,ease(61,94,dz))
        head.colors[i] = mix(tone,high,.97*ease(90,112,dz-x*162))
    tip = BVHTree.FromPolygons(head.vertices,head.faces)
    for s,_ in SIDES:
        def rim(u,v):
            x = s*(.0127+.011*u)
            z = 1.625+.0078*u+.0055*(v-.5)*max(.001,sin(pi*u))**.63
            p = tip.ray_cast((x,.38,z),(0,-1,0))[0]
            return p+V((0,.00037,0))
        head.patch(10,3,rim,paint('1a1015',EYE),flip=s>0)


def check_groove(features, tree):
    for weight in (0.,.25,.41,.5,.75,1.):
        points = [V(p).lerp(V(q),weight) for p,q in zip(features.vertices,features.morphs['Alarm'])]
        ink = BVHTree.FromPolygons(points,features.faces)
        for height in range(1590,1606):
            ray = (0,.38,height*.001),(0,-1,0)
            muzzle = tree.ray_cast(*ray)[0]
            groove = ink.ray_cast(*ray)[0]
            if groove is None or muzzle is None or groove.y<=muzzle.y:
                raise ValueError(f'Raccoon mouth line hidden at Alarm {weight}, height {height} mm')
