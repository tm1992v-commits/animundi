# SPDX-License-Identifier: AGPL-3.0-or-later
# Fabbrica degli sprite di Animundi – ispezione dei materiali di un modello:
# stampa, per ogni materiale, il colore di base del nodo Principled, il colore
# mostrato dalla vista (diffuse_color), i nodi (texture) e il colore dei vertici.
# Serve a scegliere fra color_type MATERIAL e TEXTURE senza andare a occhio.
# Uso: blender -b --factory-startup --disable-autoexec --python ispeziona_materiali.py -- FILE
import bpy, sys, os

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for path in args:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    print("FILE", os.path.basename(path))
    for m in bpy.data.materials:
        base = None
        nodes = []
        if m.use_nodes:
            for n in m.node_tree.nodes:
                nodes.append(n.type)
                if n.type == "BSDF_PRINCIPLED":
                    base = tuple(round(c, 3) for c in n.inputs["Base Color"].default_value)
        print("  %-16s diffuse=%s principled=%s nodi=%s" % (
            m.name, tuple(round(c, 3) for c in m.diffuse_color), base, nodes))
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            cols = sorted({tuple(round(c, 2) for c in d.color)
                           for d in o.data.color_attributes}) if o.data.color_attributes else []
            print("  MESH %-14s materiali=%s colori_vertici=%s" % (
                o.name, [s.material.name if s.material else None for s in o.material_slots],
                cols[:4]))
