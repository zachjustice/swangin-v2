"""Skin a continuous brush to the same three pivots on every outfit."""
from math import pi, sin

from explorer_face import CREAM, FUR, INK
from explorer_mesh import Piece, SPECIES, V, X, ease, mix, spline, weights


def joints():
    return [
        ('Tail', (0, -.110, .945), 'Hip'),
        ('Brush', (.111, -.451, .908), 'Tail'),
        ('Tip', (.247, -.702, 1.134), 'Brush'),
    ]


# Centre, half-width and half-depth along the curve. The long tails turn
# slightly right, leaving the scarf and the pack visible in the chase camera.
ROOT = [(0, -.090, .949, .036, .033), (.009, -.181, .932, .052, .047)]


def _profile():
    if SPECIES == 'raccoon':
        return ROOT + [
            (.041, -.286, .907, .071, .065),
            (.074, -.377, .897, .085, .079),
            (.113, -.465, .903, .096, .095),
            (.154, -.541, .928, .109, .107),
            (.192, -.607, .966, .120, .119),
            (.226, -.660, 1.023, .126, .124),
            (.252, -.697, 1.093, .124, .123),
            (.271, -.722, 1.170, .114, .115),
            (.285, -.738, 1.250, .098, .101),
            (.291, -.746, 1.330, .077, .079),
            (.292, -.745, 1.379, .059, .061),
            (.289, -.743, 1.410, .038, .039),
            (.287, -.741, 1.423, .008, .008),
        ], {i: INK if i % 2 else FUR for i in range(3, 12)}
    if SPECIES == 'fox':
        return ROOT + [
            (.047, -.319, .897, .069, .069),
            (.105, -.446, .884, .094, .086),
            (.157, -.545, .887, .121, .117),
            (.217, -.648, .912, .141, .137),
            (.270, -.730, .959, .144, .139),
            (.317, -.792, 1.025, .126, .125),
            (.358, -.842, 1.104, .092, .097),
            (.396, -.884, 1.169, .050, .058),
            (.429, -.921, 1.215, .019, .020),
            (.441, -.940, 1.232, .003, .003),
        ], {7: CREAM}
    if SPECIES == 'squirrel':
        return ROOT + [
            (.048, -.314, .902, .062, .061),
            (.110, -.455, .915, .083, .079),
            (.184, -.598, .984, .108, .106),
            (.242, -.702, 1.106, .134, .142),
            (.278, -.744, 1.256, .155, .163),
            (.316, -.735, 1.410, .151, .155),
            (.370, -.664, 1.535, .133, .132),
            (.445, -.563, 1.590, .107, .105),
            (.514, -.467, 1.553, .075, .078),
            (.563, -.412, 1.475, .044, .048),
            (.583, -.392, 1.406, .016, .020),
            (.581, -.390, 1.380, .004, .004),
        ], {}
    # A panda's short white tail is fuller than the bear's cinnamon bob.
    size = 1. if SPECIES == 'panda' else .84
    return [(0, y, z, r*size, r*size*.95) for y,z,r in [
        (-.095, .943, .028), (-.148, .932, .049), (-.183, .929, .070),
        (-.216, .931, .078), (-.248, .937, .070), (-.271, .942, .050),
        (-.284, .945, .026), (-.287, .946, .006),
    ]], {}


def _binding(distance):
    if distance < .20:
        # Keep the root seated in the opening until it clears the cloth.
        return weights('Hip', 'Tail', ease(.037, .18, distance))
    if distance < .54:
        return weights('Tail', 'Brush', ease(.20, .51, distance))
    return weights('Brush', 'Tip', ease(.54, .89, distance))


def tail(parts):
    piece = Piece('Tail · '+SPECIES, 'Tail')
    parts.append(piece)
    profile, bands = _profile()
    steps, sides = 4, 28
    curve = spline(profile, steps)
    centers = [V(row[:3]) for row in curve]
    rings, colors, bindings = [], [], []
    distance = 0.
    color = FUR
    for i, center in enumerate(centers):
        previous = centers[max(0, i-1)]
        tangent = (centers[min(i+1, len(curve)-1)]-previous).normalized()
        u = (X-tangent*tangent.x).normalized()
        v = tangent.cross(u)
        width, depth = curve[i][3:]
        ring = center, u*width, v*depth
        distance += (center-previous).length
        if i % steps == 0 and i//steps in bands:
            # A narrow shared strip gives a crisp dye boundary with continuous
            # normals. Interpolate the frame as well to avoid folding the curl.
            seam = tuple(a.lerp(b, .93) for a,b in zip(rings[-1], ring))
            rings.append(seam)
            colors.append(color)
            bindings.append(_binding(distance))
            color = bands[i//steps]
        rings.append(ring)
        colors.append(color)
        bindings.append(_binding(distance))

    piece.loft([(p,u,v,1.) for p,u,v in rings], sides, colors)
    piece.binding = [links for links in bindings for _ in range(sides)]
    if SPECIES == 'squirrel':
        # A warm underside traces the inside of the curl all the way around.
        for i in range(len(rings)):
            t = i/(len(rings)-1)
            light = .52*ease(.13, .48, t)*ease(.975, .75, t)
            for j in range(sides):
                inner = ease(.43, .79, sin(2*pi*j/sides))
                piece.colors[i*sides+j] = mix(FUR, CREAM, light*inner)
