# SPDX-License-Identifier: AGPL-3.0-or-later
# Fabbrica degli sprite di Animundi – ispezione dei modelli: stampa misure,
# materiali, texture e animazioni di uno o più file .glb/.gltf/.blend.
# Uso:
#   blender -b --factory-startup --disable-autoexec --python ispeziona_modelli.py -- FILE [FILE...]
import bpy, sys, os
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for path in args:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if path.lower().endswith(".blend"):
        bpy.ops.wm.open_mainfile(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
    objs = list(bpy.context.scene.objects)
    pts = []
    info = []
    dg = bpy.context.evaluated_depsgraph_get()
    for o in objs:
        if o.type == "MESH":
            ev = o.evaluated_get(dg)
            pts += [ev.matrix_world @ Vector(c) for c in ev.bound_box]
            info.append((o.name, tuple(round(v, 3) for v in o.dimensions)))
        else:
            info.append((o.type + ":" + o.name, ""))
    if pts:
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        print("FILE", os.path.basename(path), "lo", tuple(round(v, 3) for v in lo),
              "dim", tuple(round(hi[i] - lo[i], 3) for i in range(3)))
    print("  oggetti:", info[:8], "tot", len(objs))
    mats = set()
    for o in objs:
        if o.type != "MESH":
            continue
        for slot in o.material_slots:
            m = slot.material
            if m is None:
                continue
            vcol = m.use_nodes and any(n.type == "VERTEX_COLOR" for n in m.node_tree.nodes)
            tex = []
            if m.use_nodes:
                for n in m.node_tree.nodes:
                    if n.type == "TEX_IMAGE" and n.image:
                        tex.append((n.image.name, tuple(n.image.size)))
            mats.add((m.name, tuple(round(c, 3) for c in m.diffuse_color[:3]), vcol, tuple(tex)))
    # Vertici più alti: dicono dove corre il colmo di un tetto o la punta di un albero.
    for o in objs:
        if o.type != "MESH":
            continue
        vs = [o.matrix_world @ v.co for v in o.data.vertices]
        if not vs:
            continue
        zmax = max(v.z for v in vs)
        zmin = min(v.z for v in vs)
        top = [v for v in vs if v.z > zmax - (zmax - zmin) * 0.05]
        print("  %s: %d vertici, cima z=%.3f in x[%.2f,%.2f] y[%.2f,%.2f]" % (
            o.name, len(vs), zmax, min(v.x for v in top), max(v.x for v in top),
            min(v.y for v in top), max(v.y for v in top)))
    print("  materiali:", sorted(mats)[:4], "tot", len(mats))
    print("  immagini:", [(i.name, tuple(i.size), i.packed_file is not None) for i in bpy.data.images][:5])
    acts = [a.name for a in bpy.data.actions]
    print("  azioni:", len(acts), sorted(acts)[:24])
