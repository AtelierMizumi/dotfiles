"""Turns any phone model into a folder Mizu can show: phone.json and its pictures. Run by scripts/phone/add-phone.sh.

Usage: blender -b --factory-startup -P import_phone.py -- <model> <out dir> [key=value ...]

  name=Text       what Settings calls it
  up=x|y|z        the model's long axis (default: the longest)
  front=+z|-z|..  the side its display is on (default: the thinnest axis, + side)
  display=W,H,R   the lit area and its corner radius in units, where the phone is 937 units tall (default: the outline - 10)
  finish=A:#rrggbb,B:#..  colours to choose from; they tint the material called "back"
  keep=yes        the file is already 937 tall, upright and centred in glTF axes (our own model)
  faces=N         most triangles to keep (default 60000)

Objects called key_power, key_volume and key_slider become keys the shell moves; without them it uses places on the side.
"""
import json
import math
import os
import re
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import qssg_mesh  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]
opt = dict(a.split("=", 1) for a in args[2:])
TALL = 937.0

bpy.ops.wm.read_factory_settings(use_empty=True)
ext = os.path.splitext(src)[1].lower()
if ext in (".glb", ".gltf"):
    bpy.ops.import_scene.gltf(filepath=src)
elif ext == ".obj":
    bpy.ops.wm.obj_import(filepath=src)
elif ext == ".fbx":
    bpy.ops.import_scene.fbx(filepath=src)
elif ext == ".stl":
    bpy.ops.wm.stl_import(filepath=src)
elif ext in (".usd", ".usdz", ".usdc"):
    bpy.ops.wm.usd_import(filepath=src)
else:
    sys.exit(f"import_phone: cannot read {ext or 'a file without an extension'}")

objects = [o for o in bpy.context.scene.objects if o.type == "MESH"]
if not objects:
    sys.exit("import_phone: there is no mesh in this file")
dg = bpy.context.evaluated_depsgraph_get()
corners = [o.matrix_world @ Vector(c) for o in objects for c in o.bound_box]
lo = Vector([min(c[i] for c in corners) for i in range(3)])
hi = Vector([max(c[i] for c in corners) for i in range(3)])
size = hi - lo
if min(size) <= 0 and max(size) <= 0:
    sys.exit("import_phone: the model has no size")

# turn it so that it stands along +y and its display looks at +z
axes = "xyz"
up = axes.index(opt["up"][-1]) if "up" in opt else max(range(3), key=lambda i: size[i])
up_sign = -1 if opt.get("up", "").startswith("-") else 1
rest = [i for i in range(3) if i != up]
front = axes.index(opt["front"][-1]) if "front" in opt else min(rest, key=lambda i: size[i])
front_sign = -1 if opt.get("front", "").startswith("-") else 1
if front == up:
    sys.exit("import_phone: up and front cannot be the same axis")
y = Vector([up_sign if i == up else 0 for i in range(3)])
z = Vector([front_sign if i == front else 0 for i in range(3)])
x = y.cross(z)
turn = Matrix((x, y, z)).to_4x4() @ Matrix.Translation(-(lo + hi) / 2)
k = TALL / size[up]
place = Matrix.Rotation(-math.pi / 2, 4, "X") if opt.get("keep") == "yes" else Matrix.Scale(k, 4) @ turn

total = sum(len(p.vertices) - 2 for o in objects for p in o.data.polygons)
limit = int(opt.get("faces", 60000))
if total > limit:
    for o in objects:
        o.modifiers.new("fewer", "DECIMATE").ratio = limit / total
    dg = bpy.context.evaluated_depsgraph_get()

os.makedirs(out, exist_ok=True)
saved = {}


def save_picture(node_input, tag, mat):
    """The image behind a material's input, saved at most 2048 wide; '' if there is none."""
    if not node_input or not node_input.is_linked:
        return ""
    todo, seen = [node_input.links[0].from_node], set()
    while todo:
        n = todo.pop(0)
        if n in seen:
            continue
        seen.add(n)
        if n.type == "TEX_IMAGE" and n.image:
            if n.image.name in saved:
                return saved[n.image.name]
            name = re.sub(r"[^a-z0-9]+", "-", f"{mat.name}-{tag}".lower()).strip("-") + ".jpg"
            img = n.image.copy()
            w, h = img.size
            if max(w, h) > 2048:
                s = 2048 / max(w, h)
                img.scale(int(w * s), int(h * s))
            img.file_format = "JPEG"
            img.save(filepath=os.path.join(out, name), quality=90)
            saved[n.image.name] = name
            return name
        todo += [link.from_node for i in n.inputs for link in i.links]
    return ""


def srgb(c):
    return "#" + "".join(f"{round(255 * min(1, max(0, 12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055))):02x}" for v in c[:3])


def look(mat):
    m = {"name": "plain", "color": "#c8cacd", "metal": 0, "rough": 0.5, "coat": 0, "spec": 0.5, "alpha": 1}
    if mat is None:
        return m
    m["name"] = mat.name
    b = next((n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None) if mat.node_tree else None
    if b is None:
        return m
    get = lambda key: b.inputs[key]                                  # noqa: E731
    m["map"] = save_picture(get("Base Color"), "color", mat)
    m["color"] = "#ffffff" if m["map"] else srgb(get("Base Color").default_value)
    m["roughMap"] = save_picture(get("Roughness"), "rough", mat)
    m["metalMap"] = save_picture(get("Metallic"), "metal", mat)
    m["metal"] = 1 if m["metalMap"] else round(get("Metallic").default_value, 3)
    m["rough"] = 1 if m["roughMap"] else round(get("Roughness").default_value, 3)
    m["coat"] = round(get("Coat Weight").default_value, 3)
    m["spec"] = round(get("Specular IOR Level").default_value, 3)
    m["alpha"] = round(get("Alpha").default_value, 3)
    return {key: v for key, v in m.items() if v != ""}


looks, parts, box = [], {}, [1e9, -1e9, 1e9, -1e9, 1e9, -1e9]
for o in sorted(objects, key=lambda ob: ob.name):
    me = o.evaluated_get(dg).to_mesh()
    me.calc_loop_triangles()
    to = place @ o.matrix_world
    nm = to.to_3x3().inverted_safe().transposed()
    flip = to.determinant() < 0
    uv = me.uv_layers.active.data if me.uv_layers.active else None
    key = re.match(r"key_(power|volume|slider)", o.name)
    for t in me.loop_triangles:
        mat = me.materials[t.material_index] if me.materials and t.material_index < len(me.materials) else None
        m = look(mat) if mat is None or mat.name not in [e["name"] for e in looks] else None
        if m and m["name"] not in [e["name"] for e in looks]:
            looks.append(m)
        mi = [e["name"] for e in looks].index(mat.name if mat else "plain")
        # one part per material, so few things have to be drawn; a key stays on its own
        part = parts.setdefault((key.group(1) if key else "", mi), {"p": [], "n": [], "t": [], "i": [], "seen": {}})
        idx = []
        for li in (reversed(t.loops) if flip else t.loops):
            p = to @ me.vertices[me.loops[li].vertex_index].co
            n = (nm @ Vector(me.corner_normals[li].vector)).normalized()
            q = (round(uv[li].uv[0], 4), round(uv[li].uv[1], 4)) if uv else (0, 0)
            row = (*(round(c, 2) for c in p), *(round(c, 3) for c in n), *q)
            if row not in part["seen"]:
                part["seen"][row] = len(part["seen"])
                part["p"] += row[:3]
                part["n"] += row[3:6]
                part["t"] += row[6:]
                for a in range(3):
                    box[2 * a] = min(box[2 * a], row[a])
                    box[2 * a + 1] = max(box[2 * a + 1], row[a])
            idx.append(part["seen"][row])
        part["i"] += idx

meshes_dir = os.path.join(out, "meshes")
os.makedirs(meshes_dir, exist_ok=True)
# Remove stale meshes from a prior build so orphans don't linger.
for old in os.listdir(meshes_dir):
    if old.endswith(".mesh"):
        os.remove(os.path.join(meshes_dir, old))

# see-through parts last
items = sorted(parts.items(), key=lambda kv: looks[kv[0][1]].get("alpha", 1) < 1)
rows = []
total_verts = 0
total_tris = 0
for idx, ((key, mi), p) in enumerate(items):
    pos = p["p"]
    has_uv = bool(looks[mi].get("map") or looks[mi].get("roughMap"))
    mesh_rel = f"meshes/part-{idx:02d}.mesh"
    mesh_name = key if key else looks[mi]["name"]
    qssg_mesh.write_mesh(
        os.path.join(out, mesh_rel),
        pos,
        p["n"],
        p["i"],
        p["t"] if has_uv else None,
        name=mesh_name,
    )
    n_v = len(pos) // 3
    xs, ys, zs = pos[0::3], pos[1::3], pos[2::3]
    total_verts += n_v
    total_tris += len(p["i"]) // 3
    row = {
        "key": key,
        "look": mi,
        "mesh": mesh_rel,
        "bounds": {
            "x": round(sum(xs) / n_v, 2),
            "y": round((min(ys) + max(ys)) / 2, 2),
            "z": round((min(zs) + max(zs)) / 2, 2),
            "tall": round(max(ys) - min(ys), 2),
        },
    }
    rows.append(row)

w = box[1] - box[0]
d = [float(v) for v in opt["display"].split(",")] if "display" in opt else [round(w - 20, 1), TALL - 20, 30]
if len(d) != 3 or d[0] > w or d[1] > TALL:
    sys.exit("import_phone: display must be W,H,R and fit on the phone")
data = {"format": 2, "name": opt.get("name", os.path.splitext(os.path.basename(src))[0]), "size": [round(w, 2), TALL, round(box[5] - box[4], 2)],
        "front": round(float(opt.get("glass", box[5])), 2), "display": d, "looks": looks, "parts": rows}
if "finish" in opt:
    data["finishes"] = [dict(zip(("name", "color"), f.rsplit(":", 1))) for f in opt["finish"].split(",")]
with open(os.path.join(out, "phone.json"), "w", encoding="utf-8") as f:
    json.dump(data, f, separators=(",", ":"))
print(f"OK {data['name']}: {len(rows)} parts, {total_verts} vertices, {total_tris} triangles, {data['size']}")
