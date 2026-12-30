import sys
from math import cos, sin, tau
from pathlib import Path

import bpy
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from canopy_mesh import begin, save, MODELS, V, X, Y, Z, paint

POLY, STEEL, PAINT, COPPER, TAPE, EDGE, LIGHT, CELL, BEVEL, BORE, SLIDE = range(11)
BLACK = ('131e26', POLY)
RUBBER = ('232e35', POLY)
IRON = ('45555f', STEEL)
CHROME = ('a9bac0', STEEL)
DARK = ('28353f', STEEL)
BRASS = ('ce8a46', COPPER)
GILT = ('ffc777', COPPER)
LACQUER = ('426964', PAINT)
GREEN = ('709787', PAINT)
ORANGE = ('ed692f', PAINT)
BLUE = ('345680', PAINT)
IVORY = ('e2d7bc', PAINT)
INK = ('090f15', BORE)
PLASMA = ('59f2fb', LIGHT)
LAMP = ('ffac43', LIGHT)
SILVER = ('d4e2dc', EDGE)
HIDE = ('834528', TAPE)
WELT = ('44251d', TAPE)
THREAD = ('ddaa73', TAPE)
SIDES = (-1, 1)


class Part:
    def __init__(self, name):
        self.name = name
        self.points = []
        self.faces = []
        self.dyes = []

    def row(self, positions):
        start = len(self.points)
        self.points.extend(positions)
        return list(range(start, len(self.points)))

    def face(self, corners, color):
        self.faces.append(tuple(corners))
        self.dyes.append(color)

    def bridge(self, a, b, dye):
        for i in range(len(a)):
            self.face((a[i-1], a[i], b[i], b[i-1]), dye)

    def plate(self, x, width, points, dye, edge=0.0):
        polygon = list(map(V, points))
        if sum(a.cross(b) for a, b in zip(polygon[-1:]+polygon[:-1], polygon)) < 0:
            polygon.reverse()
        inset = []
        edge = min(width*.46, edge)
        if edge:
            for i, p in enumerate(polygon):
                a = (p-polygon[i-1]).normalized()
                b = (polygon[(i+1) % len(polygon)]-p).normalized()
                t = (a+b) * (edge / max(.58, 1+a.dot(b)))
                inset.append(p + V((-t.y, t.x)))
        previous = None
        rim = (dye[0], BEVEL) if dye[1] in (PAINT, STEEL, COPPER) else dye
        rings = [(-width/2, polygon, dye), (width/2, polygon, dye)]
        if edge:
            rings = [(-width/2, inset, dye), (edge-width/2, polygon, rim),
                     (width/2-edge, polygon, dye), (width/2, inset, rim)]
        for offset, path, shade in rings:
            row = self.row([V((x+offset, y, z)) for y, z in path])
            if previous is None:
                self.face(row[::-1], dye)
            else:
                self.bridge(previous, row, shade)
            previous = row
        self.face(previous, dye)

    def block(self, x, y, z, w, d, h, dye, edge=0.0):
        self.plate(x, w, [(y+i*d*.5, z+j*h*.5) for i, j in
                         [(-1,-1),(1,-1),(1,1),(-1,1)]], dye, edge)

    def turn(self, center, axis, profile, dye, sides=12):
        n = axis.normalized()
        u = n.orthogonal().normalized()
        v = n.cross(u)
        rays = [u*cos(tau*j/sides)+v*sin(tau*j/sides) for j in range(sides)]
        prev = None
        for level in profile:
            length, radius = level[:2]
            row = self.row([V(center)+n*length+ray*radius for ray in rays])
            if prev is None:
                self.face(row[::-1], dye)
            else:
                self.bridge(prev, row, level[2] if len(level)>2 else dye)
            prev = row
        self.face(prev, level[2] if len(level)>2 else dye)

    def rod(self, a, b, r, dye, sides=10):
        self.turn(a, V(b)-V(a), [(0,r),((V(b)-V(a)).length,r)], dye, sides)

    def scatter(self, x, locations, r=5, dye=CHROME):
        for y, z in locations:
            for s in SIDES:
                self.turn((s*x,y,z), X*s, [(-2,r),(1,r),(2,r*.8),(2.15,r*.41,INK)], dye, 6)

    def export(self):
        tree = BVHTree.FromPolygons(self.points, self.faces)
        model = bpy.data.meshes.new(self.name)
        model.from_pydata([p*.001 for p in self.points], [], self.faces)
        model.update()
        if model.validate(verbose=True):
            raise ValueError(self.name)
        colors = model.color_attributes.new(name='Finish', type='FLOAT_COLOR', domain='CORNER')
        uv = model.uv_layers.new(name='Tooling')
        pigment = []
        mapping = []
        for face in model.polygons:
            dye, finish = self.dyes[face.index]
            n = face.normal
            u, v = max(((Y, Z), (Z, X), (X, Y)), key=lambda axes: abs(axes[0].cross(axes[1]).dot(n)))
            for i in face.vertices:
                p = self.points[i]
                mapping.extend((p.dot(u)/270, p.dot(v)/270))
                dark = 0
                if finish not in (LIGHT, CELL, BORE):
                    for direction in (n, n+u, n-u, n+v, n-v):
                        distance = tree.ray_cast(p+n*.65, direction, 42)[3]
                        if distance is not None:
                            dark += .124*(1-distance/42)
                pigment.extend(k*(1-dark) for k in paint(dye))
                pigment.append((finish+.5)/16)
        colors.data.foreach_set('color', pigment)
        uv.data.foreach_set('uv', mapping)
        obj = bpy.data.objects.new(self.name, model)
        bpy.context.scene.collection.objects.link(obj)
        model.calc_loop_triangles()
        print(self.name, len(model.loop_triangles), 'triangles')
        return obj


def pistol(m):
    m.plate(0, 38, [(273,-28),(332,-36),(294,-162),(251,-167),(246,-154)], RUBBER, 6)
    m.plate(0, 43, [(247,-146),(299,-151),(299,-166),(245,-170)], DARK, 3)
    for i in range(5):
        y, z = 288-i*4.7, -65-i*16
        m.plate(0, 41, [(y-17,z+4),(y+20,z-3),(y+18,z-9),(y-18,z-3)], BLACK, 1.8)
    m.plate(0, 16, [(301,-70),(354,-73),(363,-64),(362,-32),(369,-32),
                    (370,-68),(359,-81),(300,-78)], DARK, 1)
    m.plate(0, 10, [(334,-27),(345,-30),(333,-52),(341,-66),(331,-64),(325,-52)], BRASS, 1)
    m.plate(0, 36, [(482,-40),(533,-40),(545,-144),(505,-148),(486,-107)], RUBBER, 5)
    for i in range(4):
        m.block(0, 512+i*2, -71-18*i, 39, 39, 8, BLACK, 2)
    m.block(0, 523, -147, 41, 48, 9, IRON, 2)


def rifle():
    m = Part('Rifle')
    m.plate(0, 46, [(4,23),(37,24),(37,-72),(18,-112),(0,-107)], RUBBER, 5)
    m.plate(0, 53, [(16,29),(57,29),(49,-61),(27,-113),(13,-105)], IRON, 6)
    for j in range(7):
        m.block(0, 5+j*.55, -90+16*j, 48, 8, 6, BLACK, 1.7)
    m.plate(0, 63, [(-3,24),(7,34),(44,34),(58,18),(43,-8),(1,-12),(-3,1)], LACQUER, 4)
    m.block(0, -4, 15, 56, 6, 24, DARK, 2)
    m.block(0, -7, 15, 45, 4, 16, GILT, 1)
    m.block(0, -9, 15, 33, 4, 11, LAMP, 1)
    for side in SIDES:
        m.block(side*29, 12, 16, 8, 22, 17, BRASS, 2)
        m.block(side*21, -1, -3, 9, 9, 11, BLACK, 1)
    m.rod((0,31,4), (0,216,4), 16, DARK)
    m.rod((0,117,4), (0,194,4), 19, CHROME)
    m.rod((0,183,4), (0,194,4), 20, BRASS)
    m.plate(0, 35, [(36,-79),(120,-36),(210,-14),(213,-32),(126,-52),(31,-106)], LACQUER, 5)
    m.plate(0, 58, [(26,22),(54,32),(137,32),(158,23),(140,-16),
                    (91,-17),(74,-31),(32,-36)], LACQUER, 5)
    m.plate(0, 60, [(38,24),(52,36),(144,36),(157,29),(153,22)], RUBBER, 3)
    m.plate(0, 61, [(54,12),(146,12),(131,-6),(94,-6),(78,-18),(45,-18)], GREEN, 2)
    m.scatter(31, [(60,-3),(125,3)], 4)
    m.scatter(21, [(50,-83),(111,-47)], 3.5)
    m.plate(0, 50, [(188,20),(220,36),(455,35),(486,21),(470,-43),
                    (375,-50),(349,-32),(278,-34),(234,-23),(190,-22)], DARK, 6)
    m.plate(0, 60, [(211,-14),(464,-15),(463,-51),(381,-68),(353,-39),
                    (264,-42),(233,-27)], LACQUER, 4)
    m.plate(0, 62, [(222,20),(260,31),(443,31),(463,23),(463,12),
                    (292,12),(258,-12),(222,-12)], GREEN, 3)
    m.plate(0, 65, [(372,-53),(463,-46),(464,-57),(378,-70)], ('56666a',SLIDE), 2.4)
    m.block(30, 349, 2, 4, 103, 25, INK, 1.5)
    m.block(32, 349, -9, 4, 95, 3, ('788383',SLIDE), 1.)
    m.scatter(31, [(234,7),(280,-23),(365,-28),(437,-36),(445,20)], 4)
    m.scatter(32, [(251,13),(300,20)], 3, BRASS)
    for side in SIDES:
        m.block(side*30, 410, -32, 4, 24, 13, RUBBER, 1.6)
        m.block(side*33, 410, -32, 4, 17, 8, ORANGE, 1.3)
        m.turn((30*side,314,-24), side*X, [(0,8),(4,8),(5,6.5)], IRON)
        m.plate(side*35, 4, [(311,-20),(333,-9),(336,-15),(316,-28)], BRASS, 1)
        m.block(side*31, 271, 21, 3, 22, 4, IVORY)
    m.block(28, 355, 0, 4, 112, 25, INK)
    m.block(32, 359, -12, 8, 101, 5, IRON, 1.2)
    m.block(-29, 359, 0, 10, 125, 24, DARK, 3)
    m.block(-36, 359, 0, 6, 55, 16, BLACK, 2)
    m.block(-40, 362, 0, 4, 34, 9, ORANGE, 1)
    m.plate(0, 62, [(451,29),(648,29),(687,11),(686,-24),(645,-37),
                    (485,-43),(455,-20)], LACQUER, 6)
    m.plate(0, 65, [(459,22),(642,22),(678,6),(646,-2),(465,1)], GREEN, 3)
    for j in range(7):
        y = 473+26*j
        m.plate(0, 68, [(y,16),(y+18,16),(y+13,6),(y-5,6)], BLACK, 1.8)
        m.block(0, y+4, 11, 69, 9, 3.6, BRASS)
        m.plate(0, 65, [(y+9,-6),(y+23,-6),(y+17,-24),(y+3,-24)], RUBBER, 1.4)
    m.block(0, 514, -42, 49, 83, 16, DARK, 3)
    m.block(0, 432, 36, 27, 437, 9, BLACK, 2)
    for j in range(23):
        m.block(0, 222+19*j, 43, 33, 12, 7, IRON, 2)
    m.scatter(34, [(473,-26),(658,-12)], 5)
    m.rod((0,637,0), (0,783,0), 14, IRON)
    for start, end, r, dye in [(682,707,25,DARK),(704,711,25,BRASS),(713,734,19,DARK),
                                (755,770,18,CHROME),(770,792,23,DARK),(769,778,25,BRASS)]:
        m.rod((0,start,0), (0,end,0), r, dye, 14)
    m.turn((0,775,0), Y, [(0,21),(7,26),(56,26),(60,21),(60,14,CHROME),
                            (58,12,INK),(34,12,INK)], DARK, 18)
    for j in range(3):
        m.block(0, 791+14*j, 0, 54, 7, 23, BLACK, 1.6)
    m.plate(0, 19, [(650,17),(677,12),(676,72),(663,72)], IRON, 2)
    for s in SIDES:
        m.block(s*13, 670, 72, 6, 14, 27, DARK, 1.4)
    m.block(0, 670, 74, 4, 5, 10, LAMP, .5)
    m.block(0, 284, 50, 52, 73, 18, DARK, 4)
    for s in SIDES:
        m.plate(s*21, 9, [(259,51),(286,51),(301,93),(288,99),(276,97)], IRON, 2)
        m.block(s*21, 259, 69, 12, 10, 19, BRASS, 1.5)
        m.block(s*21, 254, 70, 9, 5, 15, LAMP, 1)
    m.block(0, 289, 95, 47, 18, 9, DARK, 2)
    m.block(0, 278, 95, 47, 6, 9, GILT, 1)
    m.block(0, 275, 61, 25, 18, 5, LAMP)
    m.scatter(27, [(270,51),(300,51)], 4, BRASS)
    pistol(m)
    m.export()

    mag = Part('Magazine')
    mag.plate(0, 44, [(378,-39),(448,-39),(455,-103),(485,-197),
                      (418,-219),(388,-133)], RUBBER, 5)
    mag.plate(0, 46, [(381,-48),(446,-47),(450,-76),(386,-88)], ('4b5350',SLIDE), 1.5)
    mag.plate(0, 47, [(386,-78),(452,-66),(460,-118),(484,-193),
                      (419,-211),(395,-144)], LACQUER, 3)
    for j in range(3):
        y = 398+17*j
        mag.plate(0, 49, [(y,-85),(y+8,-83),(y+16,-129),(y+35,-186),
                          (y+27,-189),(y+8,-132)], DARK, 1.6)
    mag.plate(0, 51, [(408,-178),(482,-156),(487,-171),(414,-194)], ORANGE, 3)
    mag.plate(0, 54, [(406,-204),(488,-183),(496,-204),(415,-229)], IRON, 3)
    mag.export()

    bolt = Part('Bolt')
    bolt.block(30, 353, 1, 7, 84, 19, ('a9bac0',SLIDE), 2)
    bolt.block(33, 325, 1, 5, 14, 17, BRASS, 1.3)
    bolt.block(37, 297, 3, 15, 20, 10, DARK, 2)
    bolt.export()


def laser():
    m = Part('Laser')
    m.plate(0, 50, [(0,18),(32,34),(57,0),(31,-126),(4,-120)], RUBBER, 7)
    m.plate(0, 63, [(17,30),(188,29),(223,50),(268,50),(274,-2),(135,-10),
                    (68,-32),(42,-113),(21,-115)], BLUE, 7)
    m.plate(0, 64, [(32,31),(142,45),(179,37),(200,15),(97,5),(52,-19)], IVORY, 4)
    m.plate(0, 31, [(29,-110),(68,-99),(196,-23),(237,-18),(227,-41),
                    (73,-116),(33,-126)], BLUE, 4)
    m.plate(0, 44, [(69,-18),(116,10),(160,9),(77,-81),(48,-99)], DARK, 4)
    for i in range(4):
        m.plate(0, 49, [(73+16*i,-14),(83+16*i,-10),(69+11*i,-57),(57+11*i,-68)], BRASS, 2)
    m.scatter(34, [(55,12),(142,24)], 6)
    m.plate(0, 73, [(183,22),(239,52),(417,58),(466,26),(551,26),
                    (565,-50),(350,-49),(283,-29),(214,-43),(182,-20)], DARK, 8)
    m.plate(0, 87, [(179,13),(201,38),(236,54),(270,58),(260,17),(250,-41),
                    (219,-54),(188,-46)], IVORY, 7)
    m.plate(0, 70, [(269,46),(302,68),(428,69),(455,43)], BLUE, 3)
    m.block(0, 361, 69, 46, 123, 11, IRON, 3)
    for s in SIDES:
        x = 36*s
        m.rod((x,253,3), (x,440,3), 17, INK, 14)
        m.rod((x,264,3), (x,430,3), 22, ('57ecff',CELL), 14)
        for j in range(6):
            y = 267+j*26
            m.block(s*57, y, 3, 4, 6, 27, DARK, 1)
        for j in range(3):
            y = 288+j*56
            m.rod((x,y,3), (x,y+10,3), 26, BRASS, 14)
        m.rod((x,211,-29), (x,414,-29), 6.5, IRON)
        m.rod((x,311,31), (x,437,31), 6.5, IRON)
        m.turn((s*42,225,3),s*X,[(0,26),(8,26),(10,23),(10,16,BRASS),
                                   (12,15,INK),(12,9,PLASMA)], DARK, 16)
        for j in range(8):
            m.block(40*s, 303+16*j, 50, 12, 10, 13, ('81ffff',CELL), 2)
    m.plate(0, 107, [(423,56),(483,56),(506,28),(488,-49),(429,-46),(409,-18)], IVORY, 7)
    m.plate(0, 115, [(423,47),(458,48),(447,-1),(437,-44),(427,-44),(410,-15)], BLUE, 4)
    m.scatter(59, [(439,31),(428,-22)], 5)
    m.plate(0, 91, [(454,-26),(536,-29),(563,-67),(526,-70),(465,-50)], BLUE, 5)
    m.rod((0,473,1), (0,745,1), 47, IRON, 16)
    for j in range(7):
        y = 492+18*j
        m.rod((0,y,1), (0,y+12,1), 55, BRASS, 16)
        m.rod((0,y+12,1), (0,y+16,1), 52, PLASMA, 16)
    m.plate(0, 90, [(478,42),(548,70),(635,72),(667,48),(614,33)], RUBBER, 6)
    m.plate(0, 96, [(245,53),(260,89),(299,89),(338,55),(329,46),(274,49)], BLUE, 6)
    m.rod((0,249,72), (0,310,72), 21, IRON, 14)
    m.rod((0,244,72), (0,252,72), 14, PLASMA, 14)
    m.plate(0, 119, [(616,66),(681,81),(707,59),(715,-49),(693,-66),
                     (610,-66),(597,-33)], BLUE, 8)
    for s in SIDES:
        m.plate(s*61, 12, [(630,57),(674,74),(691,44),(703,-51),(654,-49),
                            (619,-4)], IVORY, 4)
        m.plate(s*68, 3, [(637,46),(649,49),(671,-42),(660,-41)], BLUE, 1)
        m.plate(s*68, 3, [(657,51),(662,53),(685,-45),(680,-42)], ORANGE)
    m.scatter(68, [(638,1),(674,41),(689,-36)], 5)
    m.turn((0,683,0), Y, [(0,65),(23,77),(29,77,BRASS),(40,69),(43,71,PLASMA),
                            (48,71,PLASMA),(50,75),(63,75),(67,70,CHROME),
                            (68,56),(63,54,INK),(49,46,INK)], IRON, 20)
    m.turn((0,730,0), Y, [(0,49),(17,45),(20,42,PLASMA),(21,33,PLASMA),
                            (16,30),(17,21),(22,13,PLASMA),(24,9,PLASMA)], DARK, 16)
    for s in SIDES:
        m.block(s*73, 716, 0, 15, 71, 24, DARK, 4)
        m.block(s*79, 732, 0, 5, 27, 10, PLASMA, 1)
    pistol(m)
    m.export()

    fins = Part('Vents')
    for s in SIDES:
        for i in range(4):
            y = 480+i*31
            fins.plate(s*55, 25, [(y,55),(y+25,65),(y+44,47),(y+23,27),
                                  (y+9,-16),(y-6,-12)], BLUE, 4)
            fins.plate(s*68, 5, [(y+5,43),(y+30,50),(y+14,30),(y,-5)], IVORY, 2)
    fins.export()


def sword():
    m = Part('Sword')
    m.turn((0,0,0), Y, [(-216,24),(-206,32),(-183,32),(-178,23),(-160,23),
                          (-153,18),(53,18),(79,29),(90,29)], IRON, 12)
    m.rod((0,-201,0), (0,-191,0), 33, BRASS, 12)
    m.rod((0,-185,0), (0,-166,0), 26, ('75352b', TAPE), 12)
    for i in range(16):
        y = -161+i*14
        m.turn((0,y,0), Y, [(0,18),(2,21),(12,21),(15,18)],
               ('54322d' if i%2 else '733f32', TAPE), 9)
    for s in SIDES:
        for j in range(8):
            a = -166+j*28
            m.plate(19*s, 5, [(a,-14),(a+12,0),(a,14),(a+7,14),
                              (a+21,0),(a+7,-14)], ('c58b57',TAPE))
    m.rod((0,54,0), (0,72,0), 28, GILT, 12)
    m.plate(0, 45, [(91,32),(60,65),(35,98),(53,111),(116,63),
                    (144,-44),(188,-118),(177,-138),(123,-98),(65,-37)], DARK, 6)
    m.plate(0, 51, [(71,30),(42,82),(44,100),(106,46),(139,-34),
                    (169,-106),(166,-114),(142,-86),(85,-38)], BRASS, 4)
    m.plate(0, 26, [(-176,-14),(-139,-61),(-44,-90),(88,-86),(153,-93),
                    (151,-111),(40,-104),(-54,-107),(-148,-76),(-193,-19)], IRON, 4)
    m.plate(0, 39, [(-70,-95),(-41,-84),(73,-83),(130,-92),(123,-105),(-33,-111)],
            ('743b32',TAPE), 4)
    m.scatter(21, [(-41,-98),(31,-95),(95,-94)], 5, BRASS)
    m.turn((0,100,0), X, [(-30,26),(30,26)], IRON, 12)
    for s in SIDES:
        m.turn((30*s,100,0), X*s, [(0,21),(2,19),(2,11,GILT),(3,9,INK),(4,6,LAMP)], BRASS, 8)
    path = [
        (100,    25,  -26, 13),
        (182,    50,  -43, 16),
        (285,    41,  -48, 15),
        (440,    33,  -53, 13),
        (650,    29,  -57, 12),
        (896,    38,  -62, 12),
        (1080,   52,  -60, 11),
        (1220,   71,  -47, 10),
        (1320,   92,  -19, 9),
        (1410,  114,   26, 7),
        (1470,  140,   79, 4),
        (1530,  172,  170, .8),
    ]
    for side in SIDES:
        prev = None
        cross = [(0,1),(.68,1),(.95,.9),(1,.73),(.84,.59),(.89,.29),(.52,.12),(0,0)]
        for y, top, bottom, width in path:
            row = m.row([V((side*width*rx,y,bottom+(top-bottom)*t)) for rx,t in cross])
            if prev is not None:
                for j, dye in enumerate([IRON, BRASS, DARK, LACQUER, IRON, CHROME, SILVER]):
                    face = (prev[j],row[j],row[j+1],prev[j+1])
                    m.face(face[::-1] if side==1 else face, dye)
            else:
                m.face(row[::-1] if side==1 else row, IRON)
            prev = row
        m.face(prev if side==1 else prev[::-1], SILVER)
        prev = None
        for y, top, bottom, width in path[1:-2]:
            row = m.row([V((side*width*.934,y,bottom+(top-bottom)*t)) for t in (.46,.51)])
            if prev:
                face = (prev[0],row[0],row[1],prev[1])
                m.face(face[::-1] if side==1 else face, GILT)
            prev = row
    m.plate(0, 33, [(91,28),(165,68),(247,76),(220,56),(352,43),
                    (297,12),(236,-8),(137,-24)], LACQUER, 5)
    m.plate(0, 34, [(133,36),(178,56),(230,62),(183,41),(310,36),
                    (275,24),(178,14)], BRASS, 2)
    m.scatter(18, [(153,17),(210,30),(264,27)], 5, DARK)
    m.export()


def keepers():
    pocket = Part('Keeper')
    pocket.plate(44, 36, [(376,-68),(457,-68),(465,-147),(415,-164),(387,-135)], WELT, 4)
    pocket.block(59, 421, -112, 47, 67, 56, HIDE, 4)
    for y in (384,465):
        pocket.block(0, y, -119, 61, 12, 40, WELT, 3)
        pocket.block(0, y, -119, 65, 13, 28, HIDE, 2)
    pocket.plate(-28, 9, [(379,-99),(470,-91),(474,-128),(383,-145)], WELT, 3)
    pocket.plate(-33, 7, [(379,-103),(470,-94),(472,-125),(383,-141)], HIDE, 2)
    for j in range(7):
        y = 388+j*11
        for z in (-108+j*1.05,-134+j*1.85):
            pocket.rod((-37,y,z),(-37,y+6,z+1),1.1,THREAD,5)
    pocket.turn((-36,426,-114),-X,[(0,9),(2,9),(4,7,BRASS),(5,4,GILT)], BRASS, 10)
    pocket.export()
    catch = Part('Scabbard')
    catch.block(27, 360, -12, 29, 72, 115, RUBBER, 4)
    for h in (-63,38):
        catch.block(0, 360, h, 46, 64, 17, WELT, 4)
        catch.block(0, 360, h, 53, 48, 10, BRASS, 2)
    catch.block(-18, 360, -12, 11, 68, 122, WELT, 4)
    catch.block(-24, 360, -12, 9, 55, 119, HIDE, 3)
    for y in (339,381):
        for j in range(7):
            z = j*13-58
            catch.rod((-29,y,z),(-29,y,z+7),1.6,THREAD,5)
    catch.block(-30, 360, -12, 9, 28, 61, BRASS, 3)
    catch.block(-35, 360, -12, 6, 17, 48, DARK, 2)
    catch.block(-38, 360, -12, 5, 11, 18, ORANGE, 1)
    catch.export()


def harness():
    rack = Part('Rack')
    for s in SIDES:
        rack.block(0, 75, 75*s, 380, 10, 45, WELT, 3)
        rack.block(0, 59, 75*s, 376, 30, 34, DARK, 4)
        rack.block(0, 43, 75*s, 168, 11, 24, LACQUER, 3)
        rack.block(0, 38, 75*s, 39, 6, 26, BRASS, 2)
        rack.plate(s*172, 43, [(-16,-66), (21,-89), (68,-89), (75,-39),
                              (75,40), (69,90), (29,90), (-18,60)], RUBBER, 5)
        rack.block(s*173, -12, 0, 56, 10, 104, IRON, 3)
        rack.block(s*172, -21, 0, 33, 14, 48, BRASS, 2)
        rack.block(s*172, -30, 0, 20, 7, 26, DARK, 1)
        rack.block(s*172, -34, 0, 8, 3, 16, ORANGE, 1)
        for h in SIDES:
            rack.rod((s*173,-24,36*h), (s*173,-12,36*h), 6, CHROME, 6)
            rack.block(s*185, 14, 57*h, 49, 43, 17, DARK, 4)
            rack.block(s*209, 6, 57*h, 10, 42, 18, BRASS, 2)
            rack.block(s*204, -11, 57*h, 18, 12, 18, RUBBER, 2)
    rack.block(-138, -56, -62, 57, 23, 53, DARK, 5)
    rack.block(-138, -81, -57, 49, 38, 42, RUBBER, 5)
    rack.rod((0,58,0), (0,-28,0), 63, DARK, 12)
    rack.rod((0,-18,0), (0,-47,0), 48, BRASS, 12)
    rack.rod((0,-41,0), (0,-103,0), 30, IRON, 12)
    rack.rod((0,-90,0), (0,-106,0), 44, RUBBER, 12)
    rack.export()
    saddle = Part('Saddle')
    saddle.plate(0, 77, [(-96,-33),(-73,32),(-30,61),(12,67),(59,73),
                         (91,64),(122,33),(114,8),(74,45),(23,48),
                         (-22,42),(-48,17),(-65,-41)], WELT, 5)
    saddle.plate(0, 66, [(-93,-30),(-73,37),(-30,69),(10,76),(56,81),
                          (87,72),(119,37),(112,14),(76,50),(25,54),
                          (-21,49),(-52,22),(-69,-36)], ('5e372a',TAPE), 4)
    saddle.plate(-6, 55, [(-72,18),(-57,56),(-28,79),(18,82),(48,75),
                            (41,62),(11,58),(-28,50),(-48,23)], IRON, 4)
    saddle.block(-5, 61, 77, 42, 24, 9, BRASS, 2)
    saddle.block(-5, 62, 82, 17, 9, 5, BLACK, 1)
    saddle.plate(-11, 53, [(76,57),(88,68),(117,33),(116,15),(104,23)], LACQUER, 2)
    saddle.turn((-18,-16,67),X,[(-30,16),(-26,22,BRASS),(1,22),(10,17,IRON),
                                  (13,12,BRASS),(14,6,INK)], DARK, 12)
    for y,z in [(-47,43),(92,50)]:
        saddle.turn((-38,y,z),-X,[(-5,7),(2,7),(3,5,CHROME),(4,2,INK)], BRASS, 8)
    saddle.export()

    strut = Part('Strut')
    strut.turn((0,0,0),Y,[(0,15),(12,18),(24,18,BRASS),(30,14),(52,14),
                            (58,16,BRASS),(62,16),(66,11,CHROME),(92,11,CHROME),
                            (97,14,BRASS),(100,14)], DARK, 12)
    for s in SIDES:
        strut.block(16*s,39,0,6,37,15,LACQUER,1.8)
        strut.block(19*s,41,0,2,13,8,ORANGE,.8)
    strut.export()

    reel = Part('Reel')
    reel.turn((0,0,0),Y,[(-52,34),(-38,44),(-22,44),(-17,48,BRASS),
                          (-8,47,BRASS),(0,41),(16,41),(19,37,CHROME),
                          (20,27),(21,23,BRASS),(20,17,INK)], DARK, 14)
    for s in SIDES:
        reel.block(40*s, -16, 0, 21, 41, 34, LACQUER, 4)
    reel.scatter(51, [(-17,0)], 7, BRASS)
    reel.export()


begin()
rifle()
laser()
sword()
keepers()
harness()
result = bpy.ops.export_scene.gltf(
    filepath=str(MODELS / 'armory.glb'), export_format='GLB', export_yup=True,
    export_vertex_color='ACTIVE', export_materials='NONE')
if 'FINISHED' not in result:
    raise RuntimeError('Armory export failed')
for name, x in [('Rifle',-1),('Magazine',-1),('Bolt',-1),('Laser',0),('Vents',0),
                ('Sword',1),('Scabbard',1),('Keeper',1.5),('Rack',2),('Reel',2.4),('Saddle',2.6),('Strut',2.8)]:
    bpy.data.objects[name].location.x = x
save('armory')
