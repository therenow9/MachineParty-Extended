"""xc_clown_afro: a big round wig of light blue curls, wider than the head,
over the ears and down the back, with a short fringe of curls on the forehead.

  "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/cosmetics/xc_clown_afro.py [-- --preview DIR]
  ... -- --out DIR --id <id>   # a review candidate

Blender axes in the top hat's mesh space: z up the hat, +x the face, -y the
character's right. One shell round the head's axis: an ellipsoid above WAIST,
and below it a curve in from the widest ring to the head's measured surface at
the hairline (EDGE), so the wig closes on the head with no gap. The curls are
lumps in the shell and its edge; the bake's occlusion shades between them.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import common  # noqa: E402

ID = "xc_clown_afro"
AX = common.HEAD_AXIS_X_IN_TOPHAT
SEGMENTS = 40
UPPER, LOWER = 11, 8  # rows above and below the widest ring
WAIST, TOP = -0.07, 0.235  # the widest ring's height and the wig's top
FRONT, BACK, SIDE = 0.34, 0.40, 0.41  # the widest ring's reach from the head's axis
LUMP = 0.10
CURLS, CURL_WIDTH = 72, 0.21  # round curls spread evenly over the wig, and their width in radians
# The hairline round the head, (degrees from the face toward the character's
# right, height): above the brow in front, below the ears at the sides, the
# nape at the back. Mirrored for the left.
EDGE = [(0, -0.16), (35, -0.18), (65, -0.25), (90, -0.40), (130, -0.43), (180, -0.43)]
FRINGE = 0.022  # the curls along the hairline hang this far below it


def edge(t):
    a = abs(math.degrees(math.atan2(math.sin(t), math.cos(t))))
    for (a0, h0), (a1, h1) in zip(EDGE, EDGE[1:]):
        if a <= a1:
            f = (a - a0) / (a1 - a0)
            f = 0.5 - 0.5 * math.cos(math.pi * f)
            return h0 + (h1 - h0) * f - FRINGE * max(0.0, math.sin(9 * t)) ** 2
    return EDGE[-1][1]


def reach(t):
    a = FRONT if math.cos(t) > 0 else BACK
    return 1 / math.sqrt((math.cos(t) / a) ** 2 + (math.sin(t) / SIDE) ** 2)


def _curls():
    """Unit directions, evenly over the sphere (a Fibonacci spiral)."""
    golden = math.pi * (3 - math.sqrt(5))
    out = []
    for i in range(CURLS):
        z = 1 - 2 * (i + 0.5) / CURLS
        r = math.sqrt(1 - z * z)
        out.append((r * math.cos(golden * i), r * math.sin(golden * i), z))
    return out


CURL_AT = _curls()


def lump(t, p):
    """The nearest curl's height here, -0.5..0.5; t round the axis, p down from the top."""
    d = (math.sin(p) * math.cos(t), math.sin(p) * math.sin(t), math.cos(p))
    near = max(sum(a * b for a, b in zip(d, c)) for c in CURL_AT)
    return math.exp(-(math.acos(min(1.0, near)) / CURL_WIDTH) ** 2) - 0.5


def point(t, r, z):
    return (AX + r * math.cos(t), -r * math.sin(t), z)


def shell():
    """Rows from the hairline up to the top, each anticlockwise seen from above
    (t falls), so the faces point out."""
    ts = [-2 * math.pi * i / SEGMENTS for i in range(SEGMENTS)]
    rings = []
    for k in range(LOWER, 0, -1):
        u = k / LOWER  # 1 at the hairline, 0 at the waist
        ring = []
        for t in ts:
            h = edge(t)
            inner = max(common.head_radius(common.HEAD_RADIUS_IN_TOPHAT, h, t + d) for d in (-0.26, 0.0, 0.26)) + 0.008
            # Rounded under: mostly full width, curling in near the hairline.
            r = inner + (reach(t) - inner) * math.cos(math.pi / 2 * u) ** 0.6
            z = WAIST + (h - WAIST) * u ** 0.8
            r *= 1 + LUMP * (1 - u) * lump(t, math.pi / 2 + 0.8 * u)
            ring.append(point(t, r, z))
        rings.append(ring)
    for k in range(UPPER):
        p = math.pi / 2 * (1 - k / UPPER)
        ring = []
        for t in ts:
            s = 1 + LUMP * lump(t, p)
            ring.append(point(t, reach(t) * math.sin(p) * s, WAIST + (TOP - WAIST) * math.cos(p) * s))
        rings.append(ring)
    cap = (AX, 0.0, WAIST + (TOP - WAIST) * (1 + LUMP * lump(0.0, 0.0)))
    return common.rings_mesh("wig", rings, cap=cap)


def curls(name):
    """Light curl tops, dark blue between them, in two sizes of cell."""
    mat, nodes, links, color = common.diffuse_material(name)
    coord = nodes.new("ShaderNodeTexCoord")

    def cells(scale):
        v = nodes.new("ShaderNodeTexVoronoi")
        v.inputs["Scale"].default_value = scale
        links.new(coord.outputs["Object"], v.inputs["Vector"])
        r = nodes.new("ShaderNodeMapRange")
        r.inputs["From Min"].default_value = 0.4
        r.inputs["From Max"].default_value = 0.75
        links.new(v.outputs["Distance"], r.inputs["Value"])
        return r.outputs["Result"]

    def mix(a, b, fac, blend="MIX"):
        m = nodes.new("ShaderNodeMix")
        m.data_type = "RGBA"
        m.blend_type = blend
        for sock, v in (("A", a), ("B", b)):
            if isinstance(v, tuple):
                m.inputs[sock].default_value = v
            else:
                links.new(v, m.inputs[sock])
        links.new(fac, m.inputs["Factor"])
        return m.outputs["Result"]

    out = mix(common.srgb("4cb0ee"), common.srgb("1f6cb0"), cells(18.0))
    out = mix(out, common.srgb("b4c8d8"), cells(55.0), "MULTIPLY")
    grime = nodes.new("ShaderNodeTexNoise")
    grime.inputs["Scale"].default_value = 6.0
    grime.inputs["Detail"].default_value = 8.0
    links.new(coord.outputs["Object"], grime.inputs["Vector"])
    g = nodes.new("ShaderNodeMapRange")
    g.inputs["From Min"].default_value = 0.45
    g.inputs["From Max"].default_value = 0.75
    g.inputs["To Max"].default_value = 0.3
    links.new(grime.outputs["Fac"], g.inputs["Value"])
    out = mix(out, common.srgb("174f80"), g.outputs["Result"])
    links.new(out, color)
    return mat


def main():
    opts = common.args()
    item_id = opts.get("id", ID)
    common.reset()
    materials = [curls("curls")]
    ob = common.assemble(item_id, [shell()], materials)
    n = common.check_budget(ob, item_id)
    print(item_id, n, "triangles")
    print("wrote", common.bake(ob, item_id, ao_floor=0.55, ao_distance=0.06))
    print("wrote", common.export(ob, item_id))
    if opts["preview"]:
        common.preview(ob, item_id, opts["preview"], "tophat", "tophat", common.UP_IN_TOPHAT, common.FACE_IN_TOPHAT)


main()
