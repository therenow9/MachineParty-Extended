"""xc_pirate_hat: a black, scuffed leather tricorne, its brim cocked up on three
sides into points at the front and the two back corners, a bone-white skull
and crossbones on the crown's front, and a plume of green, red and yellow
feathers tucked in at the back left.

  "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/cosmetics/xc_pirate_hat.py [-- --preview DIR]
  ... -- --out DIR --id <id>   # a review candidate

Blender axes in the top hat's mesh space: z up the hat, +x the face, +y the
character's left. The crown stands on the chef's hat's measured ellipse. The
brim runs out from the crown's foot to a rounded triangle: flat at the three
corners, turned up into a wall between them; it is a sheet THICK deep, so it
shows from either side. The skull is painted on the crown, seen from the face.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bmesh  # noqa: E402
import common  # noqa: E402
from mathutils import Vector  # noqa: E402

ID = "xc_pirate_hat"
LEATHER, CROWN_PAINT, RED, YELLOW, GREEN = range(5)
SEGMENTS = 36
CENTER = (-0.01, 0.0)
# (z, half-width along x, half-width along y): the crown's foot, then up to a low dome.
CROWN = [(-0.225, 0.292, 0.268), (-0.12, 0.291, 0.267), (-0.02, 0.281, 0.258), (0.06, 0.256, 0.235),
         (0.12, 0.208, 0.19), (0.158, 0.135, 0.124)]
CROWN_TOP = 0.176
FOOT = -0.225
REACH_MID, REACH_CORNER = 0.335, 0.455  # the brim's edge from the crown's middle, between corners and at them
WIDE = 1.15  # the brim's edge stretched across the face (y), so the hat reads as a tricorne from the front
WALL = 0.085  # the walls' top edge, between corners
# How far the two walls beside the front corner come down, at their middle, so the skull shows
# over them from either side of the face. Less toward the back; the back wall keeps WALL.
FRONT_DROP = 0.13
CORNER_Z = -0.19  # the corners' tips
THICK = 0.012
# Across the brim, crown to edge: (share of the way, out, up); "up" rises late, so it curls.
SECTION = [(0.0, 0.0, 0.0), (0.2, 0.3, 0.03), (0.45, 0.62, 0.2), (0.7, 0.86, 0.5), (0.88, 0.96, 0.8), (1.0, 1.0, 1.0)]
# The skull and crossbones, in (across toward the character's left, up) on the crown's front.
SKULL = (0.0, -0.03)
S = 1.25
# The plume: (degrees either side of PLUME_AT, length, widest half-width, colour).
PLUME_AT = 140
# The way each feather curls out, in degrees from the face toward the left, fanned by its lean.
CURL_AT, CURL_FAN = 110, 0.7
FEATHERS = [(-34, 0.44, 0.05, GREEN), (-14, 0.54, 0.06, RED), (4, 0.5, 0.056, YELLOW), (20, 0.44, 0.052, RED), (36, 0.36, 0.046, GREEN)]


def corner(theta):
    """1 at the three corners (the face and 120 degrees either side), 0 between."""
    return ((1 + math.cos(3 * theta)) / 2) ** 2


def crown_ring(z, ax, ay):
    return [(CENTER[0] + ax * math.cos(t), CENTER[1] + ay * math.sin(t), z)
            for t in (2 * math.pi * i / SEGMENTS for i in range(SEGMENTS))]


def crown():
    return common.rings_mesh("crown", [crown_ring(*r) for r in CROWN], [CROWN_PAINT] * (len(CROWN) - 1),
                             cap=(*CENTER, CROWN_TOP))


def brim_surface():
    """The brim's underside and outside, one row per SECTION entry, as Vectors."""
    rows = []
    for _, out, up in SECTION:
        row = []
        for i in range(SEGMENTS):
            t = 2 * math.pi * i / SEGMENTS
            c = corner(t)
            foot = Vector((CROWN[0][1] * math.cos(t), CROWN[0][2] * math.sin(t), 0.0))
            reach = REACH_MID + (REACH_CORNER - REACH_MID) * c
            edge = Vector((reach * math.cos(t), WIDE * reach * math.sin(t), 0.0))
            wall = WALL - FRONT_DROP * (1 + math.cos(t)) / 1.5
            top = wall + (CORNER_Z - wall) * c
            p = foot + (edge - foot) * out
            row.append(Vector((CENTER[0] + p.x, CENTER[1] + p.y, FOOT + (top - FOOT) * up)))
        rows.append(row)
    return rows


def brim():
    """The underside rows out to the edge, then the upper side back, THICK
    inside the underside's normal, so the section closes round the edge."""
    under = brim_surface()
    n_rows = len(under)
    upper = []
    for f in range(n_rows):
        row = []
        for i in range(SEGMENTS):
            p = under[f][i]
            along = under[f][(i + 1) % SEGMENTS] - under[f][i - 1]
            across = under[min(f + 1, n_rows - 1)][i] - under[max(f - 1, 0)][i]
            n = along.cross(across).normalized()
            radial = Vector((p.x - CENTER[0], p.y - CENTER[1], 0.0)).normalized()
            if n.dot(radial - Vector((0.0, 0.0, 1.0))) < 0:
                n = -n
            row.append(p - n * THICK)
        upper.append(row)
    rows = [[tuple(p) for p in r] for r in under + list(reversed(upper))]
    return common.rings_mesh("brim", rows, [LEATHER] * (len(rows) - 1))


def feather(lean, length, width, mat):
    """A plume feather from a narrow quill at the crown, up and then curling out
    over the hat's left side until its tip droops. It curls in its own broad
    plane, across the face's view, so the arc shows from the front; its edges
    are notched, so it reads as barbs and not a blade."""
    t = math.radians(PLUME_AT + lean)
    radial = Vector((math.cos(t), math.sin(t), 0.0))
    root = Vector((CENTER[0], CENTER[1], -0.12)) + Vector((CROWN[1][1] * math.cos(t), CROWN[1][2] * math.sin(t), 0.0)) * 1.02
    f = math.radians(CURL_AT + CURL_FAN * lean)
    out = Vector((math.cos(f), math.sin(f), 0.0))
    thin = Vector((-math.sin(f), math.cos(f), 0.0))
    up = Vector((0.0, 0.0, 1.0))
    n = 12
    p, path, radii = root.copy(), [], []
    for k in range(n):
        s = k / (n - 1)
        path.append(tuple(p))
        r = 0.004 + width * 2.2 * s ** 0.5 * (1 - s) ** 0.7
        radii.append(r * (0.86 if k % 2 and 1 < k < n - 2 else 1.0))
        a = 0.1 + 1.6 * s ** 1.6
        p = p + (up * math.cos(a) + out * math.sin(a)) * (length / (n - 1))
    return common.tube("feather", path, radii, 6, mat, flat=0.15, up=tuple(thin))


def skull_paint(name):
    """Black leather on the crown, and on its front a bone-white skull over two
    crossed bones, drawn from distances in the (across, up) plane."""
    mat, nodes, links, color = common.diffuse_material(name)
    coord = nodes.new("ShaderNodeTexCoord")
    xyz = nodes.new("ShaderNodeSeparateXYZ")
    links.new(coord.outputs["Object"], xyz.inputs["Vector"])

    def op(kind, a, b=None):
        m = nodes.new("ShaderNodeMath")
        m.operation = kind
        for i, v in enumerate((a, b)):
            if v is None:
                continue
            if isinstance(v, float):
                m.inputs[i].default_value = v
            else:
                links.new(v, m.inputs[i])
        return m.outputs[0]

    def band(v, lo, hi):
        r = nodes.new("ShaderNodeMapRange")
        r.inputs["From Min"].default_value = lo
        r.inputs["From Max"].default_value = hi
        links.new(v, r.inputs["Value"])
        return r.outputs["Result"]

    def paint(src, fac, hex_rgb):
        m = nodes.new("ShaderNodeMix")
        m.data_type = "RGBA"
        links.new(fac, m.inputs["Factor"])
        if isinstance(src, tuple):
            m.inputs["A"].default_value = src
        else:
            links.new(src, m.inputs["A"])
        m.inputs["B"].default_value = common.srgb(hex_rgb)
        return m.outputs["Result"]

    u = op("SUBTRACT", xyz.outputs["Y"], SKULL[0])
    v = op("SUBTRACT", xyz.outputs["Z"], SKULL[1])

    def dist(cu, cv):
        du, dv = op("SUBTRACT", u, cu * S), op("SUBTRACT", v, cv * S)
        return op("SQRT", op("ADD", op("MULTIPLY", du, du), op("MULTIPLY", dv, dv)))

    def disc(cu, cv, r):
        return band(dist(cu, cv), r * S, r * S - 0.003)

    def bone(sign):
        """A bone along a diagonal through the skull's chin, knobbed at each end."""
        a = math.radians(32) * sign
        along = op("ADD", op("MULTIPLY", u, math.cos(a)), op("MULTIPLY", op("SUBTRACT", v, -0.06 * S), math.sin(a)))
        off = op("SUBTRACT", op("MULTIPLY", op("SUBTRACT", v, -0.06 * S), math.cos(a)), op("MULTIPLY", u, math.sin(a)))
        shaft = op("MULTIPLY", band(op("ABSOLUTE", off), 0.009 * S, 0.006 * S), band(op("ABSOLUTE", along), 0.092 * S, 0.088 * S))
        out = shaft
        for end in (-1, 1):
            for side in (-1, 1):
                cu = end * 0.09 * math.cos(a) - side * 0.01 * math.sin(a)
                cv = -0.06 + end * 0.09 * math.sin(a) + side * 0.01 * math.cos(a)
                out = op("MAXIMUM", out, disc(cu, cv, 0.013))
        return out

    bones = op("MAXIMUM", bone(1), bone(-1))
    cranium = disc(0.0, 0.0, 0.048)
    ju, jv = op("ABSOLUTE", u), op("ABSOLUTE", op("SUBTRACT", v, -0.045 * S))
    jaw = op("MULTIPLY", band(ju, 0.028 * S, 0.025 * S), band(jv, 0.021 * S, 0.018 * S))
    skull = op("MAXIMUM", cranium, jaw)
    holes = op("MAXIMUM", op("MAXIMUM", disc(-0.019, -0.006, 0.014), disc(0.019, -0.006, 0.014)), disc(0.0, -0.028, 0.006))
    # The gaps between the teeth, in one row across the jaw.
    row = op("MULTIPLY", band(v, -0.034 * S, -0.037 * S), band(v, -0.06 * S, -0.057 * S))
    gaps = op("MULTIPLY", band(op("ABSOLUTE", op("SUBTRACT", op("FRACT", op("MULTIPLY", u, 1 / (0.012 * S))), 0.5)), 0.38, 0.45), row)
    # Only the crown's front: the plane would print through to the back.
    front = band(xyz.outputs["X"], 0.12, 0.2)
    out = common.srgb("1d1916")
    bone_hex = "e6dcc2"
    out = paint(out, op("MULTIPLY", bones, front), bone_hex)
    # A black outline round the skull, so it stands off the bones behind it.
    out = paint(out, op("MULTIPLY", band(dist(0.0, 0.0), 0.054 * S, 0.051 * S), front), "1d1916")
    out = paint(out, op("MULTIPLY", skull, front), bone_hex)
    out = paint(out, op("MULTIPLY", op("MULTIPLY", skull, op("MAXIMUM", holes, gaps)), front), "1d1916")
    # Scuffs: worn leather.
    for scale, lo, hi, amount, hexs in ((5.0, 0.45, 0.75, 0.35, "0a0908"), (70.0, 0.62, 0.68, 0.45, "5a4a3c")):
        nz = nodes.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = scale
        nz.inputs["Detail"].default_value = 6.0
        links.new(coord.outputs["Object"], nz.inputs["Vector"])
        out = paint(out, op("MULTIPLY", band(nz.outputs["Fac"], lo, hi), amount), hexs)
    links.new(out, color)
    return mat


def consistent(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def main():
    opts = common.args()
    item_id = opts.get("id", ID)
    common.reset()
    parts = [consistent(crown()), consistent(brim())] + [consistent(feather(*f)) for f in FEATHERS]
    materials = [
        common.worn("leather", "1d1916", "0a0908", grime=0.35, grime_scale=5.0, grain=0.15, edge_hex="6a5846", edge=0.6, scratches=0.35),
        skull_paint("crown"),
        common.worn("red", "b01818", "4a0808", grime=0.25, grime_scale=8.0, grain=0.12, pattern=("e04a30", 40.0, "WAVE")),
        common.worn("yellow", "e0b020", "6a4c08", grime=0.25, grime_scale=8.0, grain=0.12, pattern=("f4d870", 40.0, "WAVE")),
        common.worn("green", "1e7a2c", "08300e", grime=0.25, grime_scale=8.0, grain=0.12, pattern=("48a850", 40.0, "WAVE")),
    ]
    ob = common.assemble(item_id, parts, materials)
    n = common.check_budget(ob, item_id)
    print(item_id, n, "triangles")
    print("wrote", common.bake(ob, item_id, ao_floor=0.5, ao_distance=0.08))
    print("wrote", common.export(ob, item_id))
    if opts["preview"]:
        common.preview(ob, item_id, opts["preview"], "tophat", "tophat", common.UP_IN_TOPHAT, common.FACE_IN_TOPHAT)


main()
