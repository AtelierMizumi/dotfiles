"""Models a white OnePlus 13 (Arctic Dawn) and writes it as a GLB with one named object per part.

Usage: blender -b --factory-startup -P make_oneplus13.py -- <out.glb>

440 units = 76.5 mm. The front looks at +z, up is +y. Positions on the back are measured on OnePlus' own pictures.
"""
import math
import sys

import bmesh
import bpy
import numpy as np

W, H, R = 440, 937, 43
Q = math.pi / 2
bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------- materials ----------
def material(name, color, metal=0.0, rough=0.5, coat=0.0, alpha=1.0, image=None, spec=0.5):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    rgb = [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb]
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Coat Roughness"].default_value = 0.03
    b.inputs["Alpha"].default_value = alpha
    b.inputs["Specular IOR Level"].default_value = spec
    if image is not None:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = image
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    return m


def picture(name, rgb):
    """rgb: H x W x 3 floats, top row first."""
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h)
    px = np.ones((h, w, 4), np.float32)
    px[..., :3] = np.clip(rgb[::-1], 0, 1)
    img.pixels.foreach_set(px.ravel())
    img.pack()
    return img


def steel():
    n = 768
    y, x = np.mgrid[0:n, 0:n] / (n - 1) * 2 - 1
    a = (np.degrees(np.arctan2(y, x)) + 360) % 360
    r = np.hypot(x, y)
    # brightness around the disc, clockwise from the right, read off the picture
    v = [205, 196, 214, 240, 232, 206, 192, 214, 236, 212, 190, 222, 246, 220, 200, 236, 205]
    g = np.interp(a, np.linspace(0, 360, len(v)), v) / 255
    g = 0.62 + (g - 0.86) * 1.9 + 0.2
    g = g + 0.020 * np.sin(r * n / 2 * 2 * math.pi / 5) * (r > 0.12)
    return np.stack([g * 0.985, g * 0.995, g * 1.0], -1)


def silk():
    rng = np.random.default_rng(13)
    g = rng.normal(0, 1, (1024, 512))
    g = (g + np.roll(g, 1, 0) + np.roll(g, 1, 1) + np.roll(g, -1, 0)) / 4
    g = 0.91 + 0.014 * g
    return np.stack([g, g, g * 1.004], -1)


MAT = {
    "metal": material("metal", "#f1f2f4", 1, 0.11),
    "polished": material("polished", "#f7f8f9", 1, 0.07),
    "satin": material("satin", "#e3e5e8", 1, 0.30),
    "back": material("back", "#ffffff", 0, 0.42, 0.12, image=picture("silk", silk())),
    "disc": material("disc", "#ffffff", 1, 0.34, image=picture("steel", steel())),
    "logo": material("logo", "#c3c6cb", 1, 0.22),
    "band": material("band", "#b4b7bc", 0, 0.5),
    "line_end": material("line_end", "#7a7d83", 0, 0.5),
    "dark": material("dark", "#0b0c0e", 0, 0.55, spec=0.15),
    "gap": material("gap", "#26282c", 0, 0.6),
    "glass": material("glass", "#050506", 0, 0.05, 1),
    "barrel": material("barrel", "#060708", 0, 0.4, spec=0.12),
    "ring": material("ring", "#4a5056", 1, 0.25),
    "element": material("element", "#16303a", 0.75, 0.05, 1),
    "element_uw": material("element_uw", "#1b2c3f", 0.72, 0.06, 1),
    "element2": material("element2", "#1d2346", 0.75, 0.05, 1),
    "cover": material("cover", "#000000", 0, 0.02, 0, alpha=0.10, spec=0.3),
    "flash": material("flash", "#f3e9cf", 0, 0.35, 0.6),
}


# ---------- shapes ----------
def outline(w, h, r, n=14):
    pts = []
    for cx, cy, a0 in [(1, 1, 0), (-1, 1, Q), (-1, -1, 2 * Q), (1, -1, 3 * Q)]:
        for i in range(n + 1):
            a = a0 + Q * i / n
            pts.append((cx * (w / 2 - r) + r * math.cos(a), cy * (h / 2 - r) + r * math.sin(a)))
    return pts


def circle(r, n=96):
    return [(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def arc(c, r, a0, a1, n):
    """Points (d, z) on an arc; angles in degrees."""
    return [(c[0] + r[0] * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             c[1] + r[1] * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


def add(name, verts, faces, mat, at=(0, 0, 0), sharp=32, uv=None, weighted=True, back=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata([(v[0] + at[0], v[1] + at[1], v[2] + at[2]) for v in verts], [], faces)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if back and sum(f.normal.z * f.calc_area() for f in bm.faces) > 0:      # an open surface that has to be seen from behind
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(MAT[mat])
    finish(ob, sharp, uv, weighted)
    return ob


def finish(ob, sharp=32, uv=None, weighted=True):
    me = ob.data
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(sharp))
    if uv:
        cx, cy, w, h = uv
        layer = me.uv_layers.new(name="uv") if not me.uv_layers else me.uv_layers[0]
        for loop in me.loops:
            p = me.vertices[loop.vertex_index].co
            layer.data[loop.index].uv = (0.5 - (p.x - cx) / w, 0.5 + (p.y - cy) / h)     # as seen from behind
    if weighted and not ob.modifiers:
        m = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
        m.keep_sharp = True
        m.weight = 100


def loft(rings, first=False, last=False):
    """rings: lists of (x, y, z), all the same length."""
    n = len(rings[0])
    v = [p for r in rings for p in r]
    f = [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i)
         for k in range(len(rings) - 1) for i in range(n)]
    if first:
        f.append(tuple(range(n)))
    if last:
        f.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
    return v, f


def slab(name, profile, mat, first=False, last=False, **kw):
    """The phone's outline drawn in by d at height z, for each (d, z)."""
    rings = [[(x, y, z) for x, y in outline(W - 2 * d, H - 2 * d, max(R - d, 6))] for d, z in profile]
    return add(name, *loft(rings, first, last), mat, **kw)


def turned(name, profile, mat, at=(0, 0, 0), first=False, last=False, n=96, **kw):
    rings = [[(x, y, z) for x, y in circle(r, n)] for r, z in profile]
    return add(name, *loft(rings, first, last), mat, at=at, **kw)


def solid(name, poly, z0, z1, mat, at=(0, 0, 0), **kw):
    return add(name, *loft([[(x, y, z0) for x, y in poly], [(x, y, z1) for x, y in poly]], True, True), mat, at=at, **kw)


def cut(ob, cutters):
    for c in cutters:
        m = ob.modifiers.new("cut", "BOOLEAN")
        m.object = c
        m.operation = "DIFFERENCE"
        m.solver = "EXACT"
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.clear()
    ob.data = me
    for c in cutters:
        bpy.data.objects.remove(c)


def side(profile, s, y, z):
    """Capsule rings standing on the frame's side s: (grow, out) for each ring; returns a builder."""
    def build(name, length, wide, mat, first=False, last=True, at_y=y, **kw):
        rings = []
        for g, out in profile:
            pts = outline(wide + 2 * g, length + 2 * g, (wide + 2 * g) / 2 - 0.01, 10)
            rings.append([(s * (W / 2 + out), py + at_y, px * -s + z) for px, py in pts])
        return add(name, *loft(rings, first, last), mat, **kw)
    return build


# ---------- frame ----------
FRONT, BACK = 22.0, -19.0
frame_profile = ([(7, BACK)] + arc((3.4, BACK + 3.4), (3.4, 3.4), 270, 180, 6)
                 + arc((3.8, FRONT - 3.8), (3.8, 3.8), 180, 90, 6) + [(7, FRONT)])
frame = slab("frame", frame_profile, "metal", sharp=40)


def cutter(name, *a, **k):
    ob = solid(name, *a, "dark", weighted=False, **k)
    return ob


def side_cutter(s, y, z, length, wide, depth):
    b = side([(0, -depth), (0, 6)], s, y, z)
    return b("cut", length, wide, "dark", first=True, last=True, weighted=False)


def bottom_cutter(x, w, h, depth, sign=-1):
    pts = outline(w, h, h / 2 - 0.01, 8)
    rings = [[(px + x, sign * (H / 2 - depth), pz + 1) for px, pz in pts], [(px + x, sign * (H / 2 + 6), pz + 1) for px, pz in pts]]
    return add("cut", *loft(rings, True, True), "dark", weighted=False)


holes = [(0, 52, 18, 14), (118, 74, 8, 6), (-86, 8, 8, 6)]
cutters = [side_cutter(-1, 232, 1, 64, 19, 4.6), side_cutter(1, 170, 1, 120.4, 17.4, 3), side_cutter(1, 58, 1, 62.4, 17.4, 3)]
cutters += [bottom_cutter(*h) for h in holes] + [bottom_cutter(-60, 7, 7, 6, 1)]
cut(frame, cutters)
frame.data.materials.clear()
frame.data.materials.append(MAT["metal"])
for p in frame.data.polygons:
    p.material_index = 0
finish(frame, 40)
slab("inside", [(5.4, BACK + 1.2), (5.4, FRONT - 1.2)], "dark", True, True)      # what is seen through the cuts
slab("seam", [(3.2, BACK + 0.35), (6.5, BACK - 0.1)], "gap", weighted=False)

# USB's tongue, the SIM tray's outline
solid("usb_tongue", [(-19, -2.2), (19, -2.2), (19, 2.2), (-19, 2.2)], 0, 9, "gap")
o = bpy.data.objects["usb_tongue"]
for v in o.data.vertices:
    x, y, z = v.co
    v.co = (x, -H / 2 + 3 + z, y + 1)
o.data.update()

# antenna lines around the sides, a hair above the metal
for s in (-1, 1):
    for y in (300, -232):
        ring = [(s * (W / 2 - d + 0.12), z) for d, z in frame_profile[1:-1]]
        v = [(x, y - 1.9, z) for x, z in ring] + [(x, y + 1.9, z) for x, z in ring]
        n = len(ring)
        add(f"band_{s}_{y}", v, [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)], "band", weighted=False)

# ---------- front ----------
# Micro quad-curved glass: smoothly wraps down over all 4 edges & corners to meet the frame while keeping the central plateau at z=24.5
glass_curve = [(3.5, FRONT - 0.8), (3.6, FRONT - 0.2)]
for i in range(13):
    t = i / 12
    d = 3.6 + 7.6 * (1 - math.cos(t * Q))
    z = (FRONT - 0.2) + 2.7 * math.sin(t * Q)
    glass_curve.append((d, z))
slab("glass", glass_curve, "glass", False, True, sharp=58)
solid("earpiece", outline(64, 2.4, 1.19, 6), 24.3, 24.56, "gap", at=(0, 461.6, 0), weighted=False)

# ---------- back ----------
FLAT = -24.6


def back_z(d):
    """How high the back glass is at d units from the edge."""
    t = min(1.0, max(0.0, (d - 4.2) / 30))
    return BACK - 0.3 + (FLAT - BACK + 0.3) * math.sqrt(1 - (1 - t) ** 2.4)


ds = [4.2 + 30 * (i / 16) ** 1.8 for i in range(17)]
slab("back", [(4.2, BACK + 1)] + [(d, back_z(d)) for d in ds], "back", False, True, sharp=60, uv=(0, 0, W, H))

CX, CY = 46, 272
at = (CX, CY, 0)


def strip(name, x0, x1, mat, y=CY, w=7.2):
    xs = np.linspace(x0, x1, 24)
    top = [(x, y + w / 2 * s, back_z(W / 2 - abs(x)) - 0.35) for s in (-1, 1) for x in xs]
    n = len(xs)
    add(name, top, [(i, i + 1, n + i + 1, n + i) for i in range(n - 1)], mat, weighted=False, back=True)


strip("line_long", -207, CX - 146, "polished")
strip("line_short", CX + 146, 207, "polished")
strip("line_gap_l", -214.5, -207, "line_end")
strip("line_gap_r", 207, 214.5, "line_end")

# the camera: a soft foot, a polished chamfer, a brushed disc
turned("cam_foot", [(149.8, -22), (149.8, -26.4)] + arc((146.4, -26.4), (3.4, 3.6), 0, -90, 6) + [(141.6, -30.2), (140.9, -31.2)], "satin", at, sharp=50, back=True)
turned("cam_wall", [(140.9, -30), (140.7, -40.6)] + arc((135.6, -40.6), (5.1, 6.8), 0, -78, 8) + [(131.4, -47.5)], "polished", at, sharp=60, back=True)
turned("cam_lip", [(131.6, -46.8), (131.4, -48.3), (130.2, -48.9), (128.8, -48.3), (128.6, -46.6)], "polished", at, sharp=70, back=True)
disc = turned("cam_disc", [(129, -40), (129, -47.3)], "disc", at, True, True, weighted=False)
LENSES = [(53, 53, "wide"), (-53, 53, "ultra"), (53, -53, "tele"), (-53, -53, "flash")]
holes = [turned("cut", [(41.6, -36), (41.6, -60)], "dark", (CX + x, CY + y, 0), True, True, n=72, weighted=False) for x, y, _ in LENSES]
holes.append(turned("cut", [(2.6, -44), (2.6, -60)], "dark", (CX - 111, CY, 0), True, True, n=20, weighted=False))
cut(disc, holes)
disc.data.materials.clear()
disc.data.materials.append(MAT["disc"])
for p in disc.data.polygons:
    p.material_index = 0
finish(disc, 30, uv=(CX, CY, 258, 258), weighted=False)
turned("cam_mic", [(2.6, -45.6)], "dark", (CX - 111, CY, 0), True, n=20, weighted=False, back=True)

for x, y, kind in LENSES:
    c = (CX + x, CY + y, 0)
    turned(f"{kind}_rim", [(41.7, -46.6), (43.2, -47.2), (42.9, -48.5), (41.4, -48.7), (40.4, -47.6)], "polished", c, n=72, sharp=70, back=True)
    if kind == "flash":
        turned("flash_well", [(40.8, -47.4), (23, -46.4), (20, -43.6)], "barrel", c, n=72, sharp=20, back=True)
        turned("flash_lamp", [(20.4, -43.0), (19.4, -45.2), (14, -46.4), (6, -46.9), (0.4, -47)], "flash", c, False, True, n=48, back=True)
        for a in (0, 1):
            poly = [(-19, -0.55), (19, -0.55), (19, 0.55), (-19, 0.55)]
            solid(f"flash_cross{a}", [(p[a], p[1 - a]) for p in poly], -46.6, -47.05, "band", c, weighted=False)
    elif kind == "wide":
        # Top-left (seen from behind): smallest circular inner lens opening, deep dark bezel
        turned("wide_barrel", [(40.8, -47.4), (39.4, -45.2), (31.0, -44.6), (28.0, -42.8), (19.6, -42.2), (16.0, -40.8)], "barrel", c, n=72, sharp=20, back=True)
        turned("wide_ring", [(16.2, -41.0), (15.3, -41.7), (14.2, -41.0), (13.8, -39.4)], "ring", c, n=72, sharp=50, back=True)
        turned("wide_inner", [(14.0, -39.8), (13.2, -38.6), (12.8, -37.0)], "barrel", c, n=72, sharp=20, back=True)
        dome = [(12.6 * math.cos(math.radians(a)), -37.6 - 3.6 * math.sin(math.radians(a))) for a in range(0, 90, 10)] + [(0.3, -41.2)]
        turned("wide_element", dome, "element", c, False, True, n=48, sharp=60, back=True)
    elif kind == "ultra":
        # Top-right (seen from behind): medium circular inner lens opening
        turned("ultra_barrel", [(40.8, -47.4), (39.5, -45.1), (32.2, -44.4), (29.6, -42.6), (22.0, -42.0), (19.2, -40.6)], "barrel", c, n=72, sharp=20, back=True)
        turned("ultra_ring", [(19.4, -40.8), (18.4, -41.6), (17.2, -40.8), (16.8, -39.2)], "ring", c, n=72, sharp=50, back=True)
        turned("ultra_inner", [(17.0, -39.6), (16.1, -38.4), (15.7, -36.8)], "barrel", c, n=72, sharp=20, back=True)
        dome = [(15.5 * math.cos(math.radians(a)), -37.4 - 4.0 * math.sin(math.radians(a))) for a in range(0, 90, 10)] + [(0.3, -41.4)]
        turned("ultra_element", dome, "element_uw", c, False, True, n=48, sharp=60, back=True)
    else:
        # Bottom-left (seen from behind): telephoto — largest circular optic of the three, restrained to match real photos
        turned("tele_barrel", [(40.8, -47.4), (39.6, -44.9), (33.8, -44.2), (32.0, -42.5), (24.8, -41.8)], "barrel", c, n=72, sharp=20, back=True)
        turned("tele_ring", [(25.0, -42.0), (24.0, -42.8), (22.6, -42.0), (22.1, -40.2)], "ring", c, n=72, sharp=50, back=True)
        turned("tele_inner", [(22.3, -40.6), (21.2, -39.2), (20.7, -37.4)], "barrel", c, n=72, sharp=20, back=True)
        dome = [(20.4 * math.cos(math.radians(a)), -38.0 - 4.8 * math.sin(math.radians(a))) for a in range(0, 90, 10)] + [(0.3, -42.8)]
        turned("tele_element", dome, "element2", c, False, True, n=56, sharp=60, back=True)
    turned(f"{kind}_cover", [(40.6, -48.0)], "cover", c, True, n=72, weighted=False, back=True)


def print_on_back(name, poly, mat="logo"):
    """poly in pixels of the back's own picture, 440 x 937 from its top left corner."""
    solid(name, [(W / 2 - px, H / 2 - py) for px, py in poly], FLAT + 0.2, FLAT - 0.42, mat, sharp=20, weighted=False)


def box(x, y, w, h):
    return [(x, y), (x + w, y), (x + w, y + h), (x, y + h)]


for i, b in enumerate([(187.4, 468.5, 6.2, 57), (193.6, 519.3, 51.2, 6.2), (238.6, 492.5, 6.2, 26.8), (193.6, 468.5, 26.6, 6.2),
                       (238.4, 457.5, 6.2, 28), (227.5, 468.4, 10.9, 6.2), (244.6, 468.4, 10.9, 6.2)]):
    print_on_back(f"logo_{i}", box(*b))
print_on_back("logo_1", [(213.9, 510.9), (213.9, 490.5), (208, 492.5), (208, 487.4), (216, 482.6), (220.2, 482.6), (220.2, 510.9)])
print_on_back("h_0", [(366, 131), (374.3, 131), (367, 162.2), (359.4, 162.2)])
print_on_back("h_1", [(386.6, 131), (394.8, 131), (385.9, 162.2), (377.1, 162.2)])
print_on_back("h_2", box(354.2, 145.6, 27.6, 3.4))

# ---------- keys (named, so the shell can move them) ----------
key_profile = [(0, -2.4), (0, 1.9)] + [(-1.5 + 1.5 * math.cos(math.radians(a)), 1.9 + 1.5 * math.sin(math.radians(a))) for a in (30, 60, 90)]
side(key_profile, 1, 170, 1)("key_volume", 118, 15, "satin", sharp=50)
side(key_profile, 1, 58, 1)("key_power", 60, 15, "satin", sharp=50)
side([(0, -4.7), (0, -1.9)], -1, 232, 1)("slider_floor", 63.4, 18.4, "dark", True, True, weighted=False)
knob = side([(0, -4.2), (0, -0.4), (-0.8, 0.5)], -1, 232, 1)("key_slider", 40, 14.5, "satin", sharp=40)
v, f = [], []
for i in range(5):                                     # its knurled top
    for j in range(15):
        z, y = 1 + (i - 2) * 2.3 + (0.0), 232 + (j - 7) * 2.3
        k = len(v)
        v += [(-W / 2 - 0.45, y - 1.15, z), (-W / 2 - 0.45, y, z - 1.15), (-W / 2 - 0.45, y + 1.15, z), (-W / 2 - 0.45, y, z + 1.15), (-W / 2 - 1.5, y, z)]
        f += [(k, k + 1, k + 4), (k + 1, k + 2, k + 4), (k + 2, k + 3, k + 4), (k + 3, k, k + 4)]
add("key_slider_grip", v, f, "polished", sharp=5, weighted=False)

bpy.ops.export_scene.gltf(filepath=sys.argv[-1], export_yup=False, export_apply=True)
print("OK", sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH"), "vertices")
