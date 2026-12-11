# SPDX-License-Identifier: AGPL-3.0-or-later
"""Prova visiva (non nel gioco): un pezzo di mondo di Animundi fatto con modelli pronti CC0
(Kenney Nature Kit, Fantasy Town Kit, Mini Characters; Quaternius Sheep) e i nostri alberi a punta.
Uso: blender -b --factory-startup --disable-autoexec --python mondo_kenney.py -- OUT.png [lato_px] [motore]
"""
import bpy, sys, os, math, random
from mathutils import Vector, Matrix

FAB = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, FAB)
import stile_animundi as stile

args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
LATO = int(args[1]) if len(args) > 1 else 1280
MOTORE = args[2] if len(args) > 2 else "workbench"
NAT = os.path.join(FAB, "sorgenti/kenney/kenney_nature-kit/Models/GLTF format")
MINI = os.path.join(FAB, "sorgenti/kenney/kenney_mini-characters/Models/GLB format")
QUAT = os.path.join(FAB, "sorgenti/quaternius_farm_animals")
rng = random.Random(7)

stile.svuota_scena()
scena = bpy.context.scene

def importa(percorso):
    prima = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=percorso)
    nuovi = [o for o in bpy.data.objects if o not in prima]
    radici = [o for o in nuovi if o.parent is None or o.parent not in nuovi]
    return nuovi, radici

def metti(radici, x, y, z=0.0, gradi=0.0, scala=1.0):
    m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(gradi), 4, "Z") @ Matrix.Scale(scala, 4)
    for r in radici:
        r.matrix_world = m @ r.matrix_world

def natura(nome, x, y, gradi=0.0, scala=1.0, z=0.0):
    _, r = importa(os.path.join(NAT, nome + ".glb"))
    metti(r, x, y, z, gradi, scala)

W, H = 18, 14
# --- terreno: prato, strade a croce verso la piazza, fiume, campo di grano
strada = set()
for x in range(W):
    strada.add((x, 6))
for y in range(H):
    strada.add((8, y))
piazza = {(x, y) for x in range(7, 10) for y in range(5, 8)}
fiume = {(x, 12) for x in range(W)}
campo = {(x, y) for x in range(12, 17) for y in range(1, 5)}
for x in range(W):
    for y in range(H):
        c = (x, y)
        if c in fiume:
            natura("ground_riverStraight", x, y, 90)
        elif c in piazza:
            natura("ground_pathOpen", x, y)
        elif c in strada:
            natura("ground_pathOpen", x, y)
        elif c in campo:
            natura("crops_dirtRow", x, y, 90)
            natura("crops_wheatStageB", x, y, 0)
        else:
            natura("ground_grass", x, y)
# staccionata attorno al campo
for x in range(12, 17):
    natura("fence_simple", x, 0.5, 0)
    natura("fence_simple", x, 4.5, 0)
for y in range(1, 5):
    natura("fence_simple", 11.5, y, 90)
# fiori, cespugli, rocce, funghi, tronchi (tutto Nature Kit)
liberi = [(x, y) for x in range(W) for y in range(H)
          if (x, y) not in strada | piazza | fiume | campo and not (11 <= x <= 17 and 0 <= y <= 5)]
case_posti = [(5, 4), (5, 8), (11, 8), (3, 2), (11, 9.9)]
occupati = {(round(a), round(b)) for a, b in case_posti}
decor = ["flower_redA", "flower_yellowB", "flower_purpleC", "plant_bush", "plant_bushSmall", "grass_large",
         "rock_smallA", "mushroom_redGroup", "plant_bushDetailed", "grass_leafs", "stump_round", "log"]
for (x, y) in liberi:
    if (x, y) in occupati:
        continue
    if rng.random() < 0.28:
        natura(rng.choice(decor), x + rng.uniform(-0.25, 0.25), y + rng.uniform(-0.25, 0.25), rng.uniform(0, 360))
natura("campfire_logs", 8, 6)
natura("rock_largeC", 1, 10, 30)
natura("rock_tallB", 16, 9, 0)
for o in bpy.data.materials:
    pass
for m in bpy.data.materials:   # prato Kenney (verde acqua) portato al verde del nostro terreno
    if m.name.startswith("grass"):
        m.diffuse_color = (0.42, 0.66, 0.27, 1)
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"); b.inputs[0].default_value = (0.42, 0.66, 0.27, 1)
stile.colori_srgb_a_lineare()   # Nature Kit: colori del .mtl letti come sRGB (vedi LEGGIMI della fabbrica)
mat_natura = set(bpy.data.materials)

# --- i NOSTRI alberi a punta (rifatti in 3D con la stessa forma: tronco + coni sovrapposti)
def materiale(nome, rgb):
    m = bpy.data.materials.new(nome)
    m.diffuse_color = (*rgb, 1.0)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs[0].default_value = (*rgb, 1.0)
    return m
verdi = [materiale("pino_a", (0.10, 0.30, 0.10)), materiale("pino_b", (0.13, 0.36, 0.12)), materiale("pino_c", (0.08, 0.25, 0.09))]
legno = materiale("tronco", (0.22, 0.12, 0.06))
def pino(x, y, h):
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.06, depth=0.25 * h, location=(x, y, 0.125 * h))
    bpy.context.object.data.materials.append(legno)
    v = rng.choice(verdi)
    for i, (r, z0, alt) in enumerate([(0.38, 0.2, 0.55), (0.30, 0.48, 0.5), (0.2, 0.74, 0.45)]):
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=r * h, radius2=0.0, depth=alt * h,
                                        location=(x, y, (z0 + alt / 2) * h))
        bpy.context.object.data.materials.append(v)
        bpy.ops.object.shade_flat()
bosco = [(x, y) for (x, y) in liberi if (x <= 2 or y <= 1 or x >= 15) and (x, y) not in occupati]
for (x, y) in bosco:
    if rng.random() < 0.7:
        pino(x + rng.uniform(-0.2, 0.2), y + rng.uniform(-0.2, 0.2), rng.uniform(0.9, 1.35))

# --- case del Fantasy Town Kit montate con componi_casa.py (stesso codice della fabbrica, senza il render)
sorgente = open(os.path.join(FAB, "componi_casa.py")).read()
pezzo_montaggio = sorgente.split("scena = bpy.context.scene")[0].replace("stile.svuota_scena()", "pass  # non svuotare: la scena è il nostro mondo")
for i, (cx, cy) in enumerate(case_posti):
    tipo = ["legno", "pietra"][i % 2]
    prima = set(bpy.data.objects)
    vecchio_argv = sys.argv
    sys.argv = ["blender", "--", "--tipo", tipo]
    exec(compile(pezzo_montaggio, "componi_casa.py", "exec"), {"__name__": "casa", "__file__": os.path.join(FAB, "componi_casa.py")})
    sys.argv = vecchio_argv
    nuovi = [o for o in bpy.data.objects if o not in prima]
    radici = [o for o in nuovi if o.parent is None or o.parent not in nuovi]
    metti(radici, cx, cy, 0.0, [0, 90, 180, 270, 90][i], 0.85)

# --- persone (Mini Characters) e pecore (Quaternius)
persone = ["character-female-a", "character-male-b", "character-female-c", "character-male-d", "character-female-e",
           "character-male-a"]
posti = [(7.6, 6.3), (8.5, 5.5), (9.3, 6.8), (8.2, 9.5), (6.0, 6.1), (13.5, 2.5)]
for nome, (x, y) in zip(persone, posti):
    nuovi, r = importa(os.path.join(MINI, nome + ".glb"))
    for o in nuovi:
        if o.name.startswith("Icosphere"):
            o.hide_render = True
    metti(r, x, y, 0.0, rng.uniform(0, 360), 0.6)
for (x, y) in [(3.5, 9.5), (4.2, 10.3), (2.8, 10.6)]:
    with bpy.data.libraries.load(os.path.join(QUAT, "Sheep.blend")) as (src, dst):
        dst.objects = list(src.objects)
    nuovi = [o for o in dst.objects if o is not None]
    for o in nuovi:
        scena.collection.objects.link(o)
    radici = [o for o in nuovi if o.parent is None]
    lo, hi = stile.bounds(nuovi)
    s = 0.55 / max(hi.x - lo.x, hi.y - lo.y, 0.001)
    metti(radici, x, y, 0.0, rng.uniform(0, 360), s)

# --- stile: camera isometrica 2:1 come il gioco, luce della fabbrica
if MOTORE == "workbench":
    stile.applica_stile(scena, LATO // 2, "texture", "oggetti")
else:
    motori = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scena.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in motori else "BLENDER_EEVEE"
    sole = bpy.data.objects.new("Sole", bpy.data.lights.new("Sole", "SUN"))
    sole.data.energy = 3.2
    sole.data.angle = math.radians(8)
    sole.rotation_euler = (math.radians(50), 0, math.radians(35))
    scena.collection.objects.link(sole)
    w = bpy.data.worlds.new("Cielo"); scena.world = w
    w.use_nodes = True
    bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.55, 0.62, 0.75, 1); bg.inputs[1].default_value = 0.9
    scena.view_settings.view_transform = "Standard"
    scena.render.use_freestyle = False
    scena.render.line_thickness = 0.7
scena.render.film_transparent = False
scena.render.resolution_x = LATO
scena.render.resolution_y = int(LATO * 9 / 16)
lo, hi = stile.bounds([o for o in scena.objects if o.type == "MESH" and not o.hide_render])
centro, raggio = stile.centro_e_raggio(lo, hi)
centro = Vector((W / 2 - 0.5, H / 2 - 0.5, 0))
cam = stile.crea_camera(scena, centro, max(W, H))
cam.data.ortho_scale = max(W, H) * 1.05
cam.data.shift_y = 0.0
scena.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("FATTO", OUT)
