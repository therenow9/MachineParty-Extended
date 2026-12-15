"""xc_santa_hat: a red felt Christmas hat, a thick rolled white fur cuff round
the head, the cone flopping over to the character's left so the fur pompom at
its tip hangs against the cuff, where it shows from the front.

  "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/cosmetics/xc_santa_hat.py [-- --preview DIR]
  ... -- --out DIR --id <id>   # a review candidate

Blender axes in the top hat's mesh space: z up the hat, +x the face, -y the
character's right. The band sits on the chef's hat's measured ellipse. The cone
is rings swept along SPINE, each ring square to the spine, so it bends without
pinching; the rings shrink with the spine's k and crease where it bends.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import common  # noqa: E402
from mathutils import Vector  # noqa: E402

ID = "xc_santa_hat"
FELT, FUR = range(2)
SEGMENTS = 24
CUFF_SEGMENTS = 48
CENTER = (-0.01, 0.0)
HALF = (0.292, 0.268)  # the band's inside, as the chef's hat's
# The rolled fur cuff from bottom to top: (z, how far it stands out of HALF).
BAND = [(-0.25, 0.0), (-0.247, 0.024), (-0.232, 0.046), (-0.205, 0.06), (-0.172, 0.062),
        (-0.142, 0.054), (-0.118, 0.036), (-0.104, 0.014), (-0.1, 0.0)]
# The cone's middle from the band up, then over to the character's left (+y)
# and down beside the head: (x, y, z, k, the ring's size as a share of HALF).
# Its top stays above the head, which ends at z 0.027.
SPINE = [
    (-0.010, 0.000, -0.115, 1.00),
    (-0.012, 0.004, -0.040, 0.96),
    (-0.018, 0.015, 0.035, 0.86),
    (-0.025, 0.040, 0.100, 0.70),
    (-0.032, 0.090, 0.150, 0.54),
    (-0.040, 0.160, 0.172, 0.42),
    (-0.048, 0.238, 0.152, 0.32),
    (-0.055, 0.305, 0.098, 0.24),
    (-0.060, 0.352, 0.028, 0.17),
    (-0.063, 0.385, -0.045, 0.12),
    (-0.064, 0.402, -0.100, 0.08),
]
RINGS = 18
POMPOM = 0.078


def hash01(*v):
    """A repeatable 0..1 from numbers, for the fur's lumps."""
    s = math.sin(sum(x * k for x, k in zip(v, (12.9898, 78.233, 37.719)))) * 43758.5453
    return s - math.floor(s)


def catmull(points, n):
    """n points along a Catmull-Rom curve through points (tuples)."""
    pts = [Vector(p) for p in points]
    out = []
    for i in range(n):
        f = i / (n - 1) * (len(pts) - 1)
        j = min(int(f), len(pts) - 2)
        t = f - j
        p0, p1, p2, p3 = pts[max(j - 1, 0)], pts[j], pts[j + 1], pts[min(j + 2, len(pts) - 1)]
        out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                          + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t))
    return out


def clump(t, z):
    """How far the fur stands out at angle t and height z, in clumps."""
    return (0.011 * math.sin(7 * t + 0.5) + 0.008 * math.sin(11 * t + 2.1 + 40 * z)
            + 0.005 * math.sin(19 * t + 1.3 - 60 * z) + 0.006 * (hash01(t, z) - 0.5))


def band():
    rings = []
    top = max(out for _, out in BAND)
    for r, (z, out) in enumerate(BAND):
        ring = []
        for i in range(CUFF_SEGMENTS):
            t = 2 * math.pi * i / CUFF_SEGMENTS
            o = out + clump(t, z) * out / top
            # The cuff's top and bottom edges are ragged too.
            dz = 0.007 * math.sin(9 * t + 0.7) * (1 if r == len(BAND) - 2 else -1 if r == 1 else 0)
            ring.append((CENTER[0] + (HALF[0] + o) * math.cos(t), CENTER[1] + (HALF[1] + o) * math.sin(t), z + dz))
        rings.append(ring)
    return common.rings_mesh("band", rings, [FUR] * (len(BAND) - 1))


def cone():
    spine = catmull([s[:3] for s in SPINE], RINGS)
    ks = [k.x for k in catmull([(s[3], 0, 0) for s in SPINE], RINGS)]
    up = Vector((0.0, 0.0, 1.0))
    rings = []
    for i, (c, k) in enumerate(zip(spine, ks)):
        d = (spine[min(i + 1, RINGS - 1)] - spine[max(i - 1, 0)]).normalized()
        q = up.rotation_difference(d)
        ax, ay = q @ Vector((1.0, 0.0, 0.0)), q @ Vector((0.0, 1.0, 0.0))
        # The felt creases most where the cone bends over.
        fold = 0.025 + 0.06 * math.sin(math.pi * i / (RINGS - 1)) ** 2
        ring = []
        for j in range(SEGMENTS):
            t = 2 * math.pi * j / SEGMENTS
            w = 1 + (fold * math.sin(4 * t + i * 0.7) if 0 < i < RINGS - 1 else 0.0)
            ring.append(tuple(c + ax * (HALF[0] * k * w * math.cos(t)) + ay * (HALF[1] * k * w * math.sin(t))))
        rings.append(ring)
    tip = spine[-1] + (spine[-1] - spine[-2]).normalized() * 0.01
    return common.rings_mesh("cone", rings, [FELT] * (RINGS - 1), cap=tuple(tip)), spine


def pompom(spine):
    c = spine[-1] + (spine[-1] - spine[-2]).normalized() * (POMPOM * 0.7)
    ob = common.ellipsoid("pompom", tuple(c), (POMPOM, POMPOM, POMPOM * 0.92), segments=14, rings=8, mat=FUR)
    # Tufts, so it reads as fur and not a ball.
    for v in ob.data.vertices:
        d = (v.co - c).normalized()
        tuft = 0.11 * math.sin(5 * d.x + 1.0) * math.sin(5 * d.y + 0.4) * math.sin(5 * d.z + 2.2)
        v.co = c + (v.co - c) * (1 + tuft + 0.1 * (hash01(*v.co) - 0.5))
    return ob


def felt():
    """Deep red felt, its nap a little lighter and darker in soft patches."""
    mat, nodes, links, color = common.diffuse_material("felt")
    coord = nodes.new("ShaderNodeTexCoord")
    out = common.srgb("c0102a")
    for scale, hexs, lo, hi, amount in ((6.0, "d8304a", 0.5, 0.75, 0.55), (3.0, "6a0614", 0.48, 0.72, 0.5),
                                        (90.0, "8e0a20", 0.3, 0.7, 0.3)):
        nz = nodes.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = scale
        nz.inputs["Detail"].default_value = 6.0
        links.new(coord.outputs["Object"], nz.inputs["Vector"])
        r = nodes.new("ShaderNodeMapRange")
        r.inputs["From Min"].default_value = lo
        r.inputs["From Max"].default_value = hi
        r.inputs["To Max"].default_value = amount
        links.new(nz.outputs["Fac"], r.inputs["Value"])
        m = nodes.new("ShaderNodeMix")
        m.data_type = "RGBA"
        links.new(r.outputs["Result"], m.inputs["Factor"])
        if isinstance(out, tuple):
            m.inputs["A"].default_value = out
        else:
            links.new(out, m.inputs["A"])
        m.inputs["B"].default_value = common.srgb(hexs)
        out = m.outputs["Result"]
    links.new(out, color)
    return mat


def fur():
    """White fur: each tuft greyer toward its edge, and a fine fluff."""
    mat, nodes, links, color = common.diffuse_material("fur")
    coord = nodes.new("ShaderNodeTexCoord")
    cells = nodes.new("ShaderNodeTexVoronoi")
    cells.inputs["Scale"].default_value = 22.0
    links.new(coord.outputs["Object"], cells.inputs["Vector"])
    fluff = nodes.new("ShaderNodeTexNoise")
    fluff.inputs["Scale"].default_value = 140.0
    fluff.inputs["Detail"].default_value = 8.0
    links.new(coord.outputs["Object"], fluff.inputs["Vector"])
    out = common.srgb("f6f2ea")
    for src, lo, hi, amount, hexs in ((cells.outputs["Distance"], 0.35, 0.9, 0.5, "b4ac9c"),
                                      (fluff.outputs["Fac"], 0.45, 0.75, 0.45, "cfc8b8")):
        r = nodes.new("ShaderNodeMapRange")
        r.inputs["From Min"].default_value = lo
        r.inputs["From Max"].default_value = hi
        r.inputs["To Max"].default_value = amount
        links.new(src, r.inputs["Value"])
        m = nodes.new("ShaderNodeMix")
        m.data_type = "RGBA"
        links.new(r.outputs["Result"], m.inputs["Factor"])
        if isinstance(out, tuple):
            m.inputs["A"].default_value = out
        else:
            links.new(out, m.inputs["A"])
        m.inputs["B"].default_value = common.srgb(hexs)
        out = m.outputs["Result"]
    links.new(out, color)
    return mat


def main():
    opts = common.args()
    item_id = opts.get("id", ID)
    common.reset()
    shell, spine = cone()
    parts = [shell, band(), pompom(spine)]
    materials = [felt(), fur()]
    ob = common.assemble(item_id, parts, materials)
    n = common.check_budget(ob, item_id)
    print(item_id, n, "triangles")
    print("wrote", common.bake(ob, item_id, ao_floor=0.62, ao_distance=0.08))
    print("wrote", common.export(ob, item_id))
    if opts["preview"]:
        common.preview(ob, item_id, opts["preview"], "tophat", "tophat", common.UP_IN_TOPHAT, common.FACE_IN_TOPHAT)


main()
