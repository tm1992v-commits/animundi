# SPDX-License-Identifier: AGPL-3.0-or-later
"""Prova 9a (non nel gioco): un pezzo d'isola con i DISLIVELLI fatto coi pezzi Kenney Nature Kit.
Mare, riva di sabbia, prato, bosco di pini nostri, collina e roccia, fino a 7 gradini.
Ogni gradino del gioco = un quarto di blocco Kenney (`cliff_blockQuarter_*`, alto 0,25).
Le caselle sono una pila di quarti di blocco: è il modo in cui il gioco le comporrà con le piastrelle prerese.

Uso: blender -b --factory-startup --disable-autoexec --python prova_dislivelli_kenney.py -- OUT.png [lato_px]
"""
import bpy, sys, os, math, random
from mathutils import Vector, Matrix

FAB = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, FAB)
import stile_animundi as stile

args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
LATO = int(args[1]) if len(args) > 1 else 1600
NAT = os.path.join(FAB, "sorgenti/kenney/kenney_nature-kit/Models/GLTF format")
GRADINO = 0.25
rng = random.Random(9)

stile.svuota_scena()
scena = bpy.context.scene
_cache = {}

def importa(nome):
    """Importa una volta, poi copia (molto più veloce di un import per casella)."""
    if nome not in _cache:
        prima = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(NAT, nome + ".glb"))
        nuovi = [o for o in bpy.data.objects if o not in prima]
        for o in nuovi:
            o.hide_render = True
            for col in list(o.users_collection):
                col.objects.unlink(o)   # il modello resta in memoria come stampo, fuori dalla scena
        _cache[nome] = nuovi
    copie = []
    mappa = {}
    for o in _cache[nome]:
        c = o.copy()
        scena.collection.objects.link(c)
        c.hide_render = False
        mappa[o] = c
        copie.append(c)
    for o, c in mappa.items():
        if o.parent in mappa:
            c.parent = mappa[o.parent]
    return [c for o, c in mappa.items() if o.parent not in mappa]

def metti(nome, x, y, z=0.0, gradi=0.0, scala=1.0, materiale=None):
    radici = importa(nome)
    m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(gradi), 4, "Z") @ Matrix.Scale(scala, 4)
    for r in radici:
        r.matrix_world = m @ r.matrix_world
        if materiale:
            for o in [r] + list(r.children_recursive):
                if o.type == "MESH":
                    o.data = o.data.copy()
                    for i, s in enumerate(o.data.materials):
                        if s and s.name.startswith("grass"):
                            o.data.materials[i] = materiale
    return radici

# --- mappa delle altezze: un'isola che sale da sud-ovest (mare) a nord-est (roccia)
W = H = 14
def altezza(x, y):
    d = (x + y) / (W + H - 2)                       # 0 al mare, 1 in cima
    h = d * 9.5 - 1.6 + 0.9 * math.sin(x * 0.9) * math.cos(y * 0.7)
    return max(0, min(7, int(round(h))))
alt = {(x, y): altezza(x, y) for x in range(W) for y in range(H)}

def bioma(h):
    return ["acqua", "sabbia", "prato", "prato", "bosco", "collina", "roccia", "roccia"][h]

def materiale(nome, rgb):
    m = bpy.data.materials.new(nome)
    m.diffuse_color = (*rgb, 1.0)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs[0].default_value = (*rgb, 1.0)
    return m

# colori in sRGB, come il .mtl del Nature Kit (poi stile.colori_srgb_a_lineare li converte tutti)
SABBIA = materiale("grass_sabbia", (0.87, 0.81, 0.56))
COLLINA = materiale("grass_collina", (0.56, 0.67, 0.41))
ROCCIA = materiale("grass_roccia", (0.55, 0.53, 0.49))
ACQUA = materiale("acqua", (0.23, 0.50, 0.75))

for (x, y), h in alt.items():
    b = bioma(h)
    if b == "acqua":
        # `ground_riverTile` è una pozza sul prato, non mare aperto: il mare è una lastra d'acqua nostra
        bpy.ops.mesh.primitive_plane_add(size=1.0, location=(x, y, -0.08))
        bpy.context.object.data.materials.append(ACQUA)
        continue
    top_mat = {"sabbia": SABBIA, "collina": COLLINA, "roccia": ROCCIA}.get(b)
    # pila di quarti di blocco: terra rossiccia («rock») sotto il prato, pietra grigia («stone») in alto
    for livello in range(h):
        pezzo = "cliff_blockQuarter_stone" if h >= 6 else "cliff_blockQuarter_rock"
        metti(pezzo, x, y, livello * GRADINO, 0, 1.0, top_mat)

# --- decorazioni: pini nostri (3D, come la prova piatta), rocce Kenney, cespugli e fiori
verdi = [materiale("pino_a", (0.10, 0.30, 0.10)), materiale("pino_b", (0.13, 0.36, 0.12)),
         materiale("pino_c", (0.08, 0.25, 0.09))]
legno = materiale("tronco", (0.22, 0.12, 0.06))
def pino(x, y, z, h):
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.06, depth=0.25 * h, location=(x, y, z + 0.125 * h))
    bpy.context.object.data.materials.append(legno)
    v = rng.choice(verdi)
    for r, z0, a in [(0.38, 0.2, 0.55), (0.30, 0.48, 0.5), (0.2, 0.74, 0.45)]:
        bpy.ops.mesh.primitive_cone_add(vertices=7, radius1=r * h, radius2=0.0, depth=a * h,
                                        location=(x, y, z + (z0 + a / 2) * h))
        bpy.context.object.data.materials.append(v)
        bpy.ops.object.shade_flat()
for (x, y), h in alt.items():
    b = bioma(h)
    z = h * GRADINO - 0.05
    j = (rng.uniform(-0.15, 0.15), rng.uniform(-0.15, 0.15))
    if b == "bosco" and rng.random() < 0.75:
        pino(x + j[0], y + j[1], z, rng.uniform(0.8, 1.1))
    elif b == "prato" and rng.random() < 0.3:
        metti(rng.choice(["plant_bush", "flower_redA", "flower_yellowB", "grass_large", "mushroom_redGroup"]),
              x + j[0], y + j[1], z, rng.uniform(0, 360))
    elif b == "collina" and rng.random() < 0.3:
        metti(rng.choice(["rock_smallA", "stone_smallB", "plant_bushSmall"]), x + j[0], y + j[1], z, rng.uniform(0, 360))
    elif b == "roccia" and rng.random() < 0.35:
        metti(rng.choice(["rock_tallB", "rock_largeC", "stone_tallA"]), x, y, z, rng.uniform(0, 360), 0.7)
    elif b == "sabbia" and rng.random() < 0.12:
        metti("stone_smallFlatA", x + j[0], y + j[1], z, rng.uniform(0, 360))

for m in bpy.data.materials:   # prato Kenney (verde acqua) portato al nostro verde
    if m.name.startswith("grass") and m.name not in ("grass_sabbia", "grass_collina", "grass_roccia"):
        m.diffuse_color = (0.42, 0.66, 0.27, 1)
        if m.use_nodes:
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            b.inputs[0].default_value = (0.42, 0.66, 0.27, 1)
for m in bpy.data.materials:   # «stone» Kenney è azzurro ghiaccio: portato al grigio delle nostre rocce
    if m.name.lower().startswith("stone") and m.use_nodes:
        b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        r, g, bb, a = b.inputs[0].default_value
        v = (r + g + bb) / 3
        b.inputs[0].default_value = (v * 1.02, v, v * 0.95, 1); m.diffuse_color = (v * 1.02, v, v * 0.95, 1)
print("MATERIALI", sorted({m.name for m in bpy.data.materials}))
stile.colori_srgb_a_lineare()

stile.applica_stile(scena, LATO // 2, "texture", "oggetti")
scena.render.film_transparent = False
scena.render.resolution_x = LATO
scena.render.resolution_y = int(LATO * 9 / 16)
centro = Vector((W / 2 - 0.5, H / 2 - 0.5, 0.6))
cam = stile.crea_camera(scena, centro, max(W, H))
cam.data.ortho_scale = max(W, H) * 1.55
cam.data.shift_y = 0.0
mondo = bpy.data.worlds.new("Sfondo"); scena.world = mondo
mondo.color = (0.13, 0.15, 0.2)
scena.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("ALTEZZE", sorted(set(alt.values())), "FATTO", OUT)
