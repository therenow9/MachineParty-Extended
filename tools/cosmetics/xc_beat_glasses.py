"""xc_beat_glasses: chunky white oval frames, a thin dark ring behind each so
they stand off pale skin, with yellow-green lenses and a black beat line drawn
across each lens.

  "C:/Program Files/Blender Foundation/Blender 5.2/blender.exe" -b --factory-startup --python tools/cosmetics/xc_beat_glasses.py [-- --preview DIR]
  ... -- --out DIR --id <id>   # a review candidate

Built in Godot axes in the sunglasses' mesh space (up is -x, the face looks
along +y, z is across, +z the character's right) and converted for export. The
lenses are drawn flat (u across, v up), sliced into columns and laid on a
shallow curve across the face, pushed out only where the head's measured
surface would cut it, as the 3D glasses' card. The rims and the beat line are
tubes on that curve, the rims round the lenses' edges, the line just in front.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import bmesh  # noqa: E402
import bpy  # noqa: E402
import common  # noqa: E402
from mathutils import Vector  # noqa: E402

ID = "xc_beat_glasses"
FRAME, LENS, LINE, OUTLINE = range(4)
EYE_V = 0.016  # the eyes' centre, about 0.02 above the sunglasses' lens centre
LENS_U = 0.098
LENS_HALF = (0.064, 0.044)
RIM, RIM_OUT = 0.0125, 0.01  # the rim's tube radius, and its middle's distance outside the lens
FRONT, CURVE = 0.055, 1.4  # the front at the middle, and its curve back (y = FRONT - CURVE u^2)
GAP = 0.016
LENS_HEX = ("c8de1c", "6e7c08")
BEAT_R = 0.005
# A dark ring just behind and outside each white rim, so the frames stand off pale skin.
OUTLINE_R = 0.0042
COLUMN = 0.014
END = 0.17
POINTS = 24
ARM_X = -0.045  # above the ears, whose tops are near x -0.035
# Behind the ear, then down it: (x, y, |z|), as the 3D glasses' arms.
EAR = [(ARM_X, -0.36, 0.218), (-0.02, -0.385, 0.212), (0.012, -0.392, 0.2)]
# The beat line across a lens, (u from the lens centre, v from the eyes' centre):
# flat, a small bump, the spike up and down, a small bump, flat.
BEAT = [(-0.058, 0.0), (-0.03, 0.0), (-0.022, 0.007), (-0.015, 0.0), (-0.009, 0.0), (-0.002, 0.03),
        (0.007, -0.028), (0.014, 0.0), (0.023, 0.0), (0.031, 0.008), (0.039, 0.0), (0.058, 0.0)]


def g(v):
    return common.to_blender(*v)


def head_front(x, z):
    """The y of the head's surface at height x, z across, on the face's side."""
    r = 0.24
    for _ in range(4):
        if abs(z) >= r:
            return None
        r = common.head_radius(common.HEAD_RADIUS_IN_SUNGLASSES, x, math.asin(z / r))
    return common.HEAD_AXIS_Y + math.sqrt(max(0.0, r * r - z * z))


def front_y(u):
    y = FRONT - CURVE * u * u
    top, low = EYE_V + LENS_HALF[1] + RIM_OUT + RIM, EYE_V - LENS_HALF[1] - RIM_OUT - RIM
    for k in range(7):
        h = head_front(-(top + (low - top) * k / 6), u)
        if h is not None:
            y = max(y, h + GAP)
    return y


def on_front(u, v, out=0.0):
    return Vector((-v, front_y(u) + out, u))


def oval(side, grow=0.0):
    cu = side * LENS_U
    return [(cu + (LENS_HALF[0] + grow) * math.cos(2 * math.pi * k / POINTS),
             EYE_V + (LENS_HALF[1] + grow) * math.sin(2 * math.pi * k / POINTS)) for k in range(POINTS)]


def sheet(name, loops, mat):
    """loops filled flat (inner loops are holes), sliced into columns COLUMN
    wide and laid on the front."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "2D"
    cu.fill_mode = "BOTH"
    for loop in loops:
        sp = cu.splines.new("POLY")
        sp.points.add(len(loop) - 1)
        for p, (u, v) in zip(sp.points, loop):
            p.co = (u, v, 0.0, 1.0)
        sp.use_cyclic_u = True
    flat = bpy.data.objects.new(name + "_flat", cu)
    bpy.context.scene.collection.objects.link(flat)
    me = bpy.data.meshes.new_from_object(flat.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(flat)
    bm = bmesh.new()
    bm.from_mesh(me)
    n = int(END * 2 / COLUMN)
    for k in range(1, n):
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-7, plane_co=(-END + k * COLUMN, 0.0, 0.0), plane_no=(1.0, 0.0, 0.0))
    for vert in bm.verts:
        vert.co = Vector(g(on_front(vert.co.x, vert.co.y)))
    bm.normal_update()
    # Facing out, along +y in Godot (Blender +z), for the bake's normals.
    if sum(f.normal.z for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
    bm.to_mesh(me)
    bm.free()
    me.polygons.foreach_set("material_index", [mat] * len(me.polygons))
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def rim(side):
    path = [g(on_front(u, v, 0.002)) for u, v in oval(side, RIM_OUT)]
    return common.tube("rim", path, RIM, 6, FRAME, closed=True, up=g((0.0, 1.0, 0.0)))


def bridge():
    inner = LENS_U - LENS_HALF[0] - RIM_OUT
    path = [g(on_front(u, EYE_V + 0.012 + 0.006 * (1 - (u / inner) ** 2), 0.002)) for u in (inner * (2 * k / 6 - 1) for k in range(7))]
    return common.tube("bridge", path, 0.008, 6, FRAME, up=g((0.0, 1.0, 0.0)))


def beat(side):
    path = [g(on_front(side * LENS_U + u, EYE_V + v, 0.004)) for u, v in BEAT]
    return common.tube("beat", path, BEAT_R, 4, LINE, up=g((0.0, 1.0, 0.0)))


def outline(side):
    """12 points and 4 sides, to stay inside the triangle budget."""
    path = [g(on_front(u, v, -0.001)) for u, v in oval(side, RIM_OUT + RIM - OUTLINE_R + 0.004)[::2]]
    return common.tube("outline", path, OUTLINE_R, 4, OUTLINE, closed=True, up=g((0.0, 1.0, 0.0)))


def arm(side):
    """From the rim's outer side straight back above the ear, sampled so any
    point the head would cut is pushed just outside it, then the hook down
    behind the ear."""
    u0 = side * (LENS_U + LENS_HALF[0] + RIM_OUT)
    start = on_front(u0, EYE_V + 0.012, 0.002)
    end = Vector((EAR[0][0], EAR[0][1], side * EAR[0][2]))
    path = []
    for i in range(8):
        p = start.lerp(end, i / 7)
        t = math.atan2(p.z, p.y - common.HEAD_AXIS_Y)
        r = math.hypot(p.y - common.HEAD_AXIS_Y, p.z)
        r = max(r, common.head_radius(common.HEAD_RADIUS_IN_SUNGLASSES, p.x, t) + 0.008)
        path.append(Vector((p.x, common.HEAD_AXIS_Y + r * math.cos(t), r * math.sin(t))))
    path += [Vector((x, y, side * z)) for x, y, z in EAR[1:]]
    return common.tube("arm", [g(p) for p in path], 0.0075, 6, FRAME, flat=0.55, up=g((0.0, 0.0, side)))


def main():
    opts = common.args()
    item_id = opts.get("id", ID)
    common.reset()
    parts = [sheet("lens_l", [oval(-1, RIM_OUT * 0.5)], LENS), sheet("lens_r", [oval(1, RIM_OUT * 0.5)], LENS),
             rim(-1), rim(1), bridge(), beat(-1), beat(1), arm(-1), arm(1), outline(-1), outline(1)]
    materials = [
        common.worn("frame", "eeede6", "8c8a80", grime=0.25, grime_scale=6.0, grain=0.06, edge_hex="ffffff", edge=0.3),
        common.worn("lens", LENS_HEX[0], LENS_HEX[1], grime=0.15, grime_scale=3.0, grain=0.02),
        common.worn("line", "141414", "000000", grime=0.1, grain=0.02),
        common.worn("outline", "2a2a2e", "101012", grime=0.1, grain=0.02),
    ]
    ob = common.assemble(item_id, parts, materials)
    n = common.check_budget(ob, item_id)
    print(item_id, n, "triangles")
    print("wrote", common.bake(ob, item_id, ao_floor=0.75, ao_distance=0.03))
    print("wrote", common.export(ob, item_id))
    if opts["preview"]:
        common.preview(ob, item_id, opts["preview"], "sunglasses", "sunglasses", common.UP_IN_SUNGLASSES, common.FACE_IN_SUNGLASSES)


main()
