# SPDX-License-Identifier: AGPL-3.0-or-later
"""Prova 9a (non nel gioco): un pezzo d'isola con i DISLIVELLI fatto coi pezzi Kenney Nature Kit.
Mare, riva di sabbia, prato, bosco di pini nostri, collina e roccia, fino a 7 gradini.
Ogni gradino del gioco = un quarto di blocco Kenney (`cliff_blockQuarter_*`, alto 0,25).
Le caselle sono una pila di quarti di blocco: è il modo in cui il gioco le comporrà con le piastrelle prerese.

Uso: blender -b --factory-startup --disable-autoexec --python prova_dislivelli_kenney.py -- OUT.png [lato_px] [morbido]

Con «morbido» (meno squadrato, idee di Carmelo 11/12): angoli esterni di terrazze e coste smussati coi blocchi
diagonali Kenney schiacciati a un quarto, terreno unito in un solo pezzo (niente righe fra le caselle), sentiero
di pietre curvo e decorazioni sparse fuori griglia, anche a cavallo dei bordi.
"""
import bpy, sys, os, math, random
from mathutils import Vector, Matrix

FAB = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, FAB)
import stile_animundi as stile

args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
LATO = int(args[1]) if len(args) > 1 else 1600
MORBIDO = len(args) > 2 and args[2] == "morbido"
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

def metti(nome, x, y, z=0.0, gradi=0.0, scala=1.0, materiale=None, scala_z=1.0, fianco=None):
    radici = importa(nome)
    m = (Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(gradi), 4, "Z") @ Matrix.Scale(scala, 4)
         @ Matrix.Diagonal((1.0, 1.0, scala_z, 1.0)))
    for r in radici:
        r.matrix_world = m @ r.matrix_world
        if materiale or fianco:
            for o in [r] + list(r.children_recursive):
                if o.type == "MESH":
                    o.data = o.data.copy()
                    for i, s in enumerate(o.data.materials):
                        if materiale and s and s.name.startswith("grass"):
                            o.data.materials[i] = materiale
                        elif fianco and s and (s.name.startswith("stone") or s.name.startswith("dirt")):
                            o.data.materials[i] = fianco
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
# Pietra (Carmelo 11/12): fianchi che scuriscono a ogni gradino verso il basso, fino al quasi nero, e contorno
# nero attorno a ogni terrazza di roccia (ogni terrazza è un oggetto a sé: il contorno segue la sua sagoma).
OMBRA_PIETRA = [materiale("pietra_ombra_%d" % d, (max(0.07, 0.50 - 0.085 * d),) * 3) for d in range(8)]
terrazze_roccia = {}

terreno = []
if MORBIDO:   # una sola lastra di mare sotto tutta l'isola: niente righe e niente buchi lungo le coste smussate
    bpy.ops.mesh.primitive_plane_add(size=1.0, location=(W / 2 - 0.5, H / 2 - 0.5, -0.08))
    bpy.context.object.scale = (W, H, 1)
    bpy.context.object.data.materials.append(ACQUA)
# angolo (dx, dy) da smussare -> rotazione del blocco diagonale Kenney (che taglia l'angolo +x +y)
ROT_ANGOLO = {(1, 1): 0, (-1, 1): 90, (-1, -1): 180, (1, -1): 270}
def quota_smusso(x, y, h):
    """Angolo esterno: i due vicini di lato e quello in diagonale sono più bassi -> (angolo, quota sotto cui non si taglia)."""
    for (dx, dy) in ROT_ANGOLO:
        a, b, c = alt.get((x + dx, y), -1), alt.get((x, y + dy), -1), alt.get((x + dx, y + dy), -1)
        if a < h and b < h and c < h:
            return (dx, dy), max(a, b, c, 0)
    return None, h
for (x, y), h in alt.items():
    b = bioma(h)
    if b == "acqua":
        # `ground_riverTile` è una pozza sul prato, non mare aperto: il mare è una lastra d'acqua nostra
        if not MORBIDO:
            bpy.ops.mesh.primitive_plane_add(size=1.0, location=(x, y, -0.08))
            bpy.context.object.data.materials.append(ACQUA)
        continue
    top_mat = {"sabbia": SABBIA, "collina": COLLINA, "roccia": ROCCIA}.get(b)
    # pila di quarti di blocco: terra rossiccia («rock») sotto il prato, pietra grigia («stone») in alto
    angolo, sotto = quota_smusso(x, y, h) if MORBIDO else (None, h)
    for livello in range(h):
        tipo = "stone" if h >= 6 else "rock"
        # quanti gradini sotto la cima: 0 = il più chiaro
        fianco = OMBRA_PIETRA[min(7, h - 1 - livello)] if (MORBIDO and tipo == "stone") else None
        if angolo and livello >= sotto:
            # blocco diagonale alto 1 schiacciato a un quarto: da -0,05..0,95 a -0,05..0,20
            nuovi = metti("cliff_blockDiagonal_" + tipo, x, y, livello * GRADINO - 0.0375,
                          ROT_ANGOLO[angolo], 1.0, top_mat, 0.25, fianco)
        else:
            nuovi = metti("cliff_blockQuarter_" + tipo, x, y, livello * GRADINO, 0, 1.0, top_mat, 1.0, fianco)
        if fianco:
            terrazze_roccia.setdefault(h, []).extend(nuovi)
        else:
            terreno += nuovi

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
    sp = 0.45 if MORBIDO else 0.15
    j = (rng.uniform(-sp, sp), rng.uniform(-sp, sp))
    if MORBIDO and b in ("prato", "bosco", "collina") and rng.random() < 0.5:
        # ciuffi d'erba e cespugli in più, anche a cavallo del bordo fra due caselle
        metti(rng.choice(["grass_large", "grass_leafs", "grass_leafsLarge", "plant_bushSmall", "grass"]),
              x + rng.uniform(-0.5, 0.5), y + rng.uniform(-0.5, 0.5), z, rng.uniform(0, 360), rng.uniform(0.7, 1.2))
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

if MORBIDO:
    # sentiero di pietre che sale curvo dalla spiaggia al bosco (pezzi liberi, non legati alla griglia)
    t = 0.0
    while t < 1.0:
        px = 2.5 + t * 8.5 + 1.4 * math.sin(t * 5.0)
        py = 3.0 + t * 7.0 - 1.0 * math.sin(t * 4.0)
        h = alt.get((int(round(px)), int(round(py))), 0)
        if h > 0:
            metti(rng.choice(["path_stone", "stone_smallFlatA", "stone_smallFlatB"]), px, py, h * GRADINO - 0.04,
                  rng.uniform(0, 360), 0.55)
        t += 0.028
    # un solo pezzo di terreno: il contorno segue la sagoma dell'isola e non ogni casella
    def unisci(radici):
        bpy.ops.object.select_all(action="DESELECT")
        pezzi = [o for r in radici for o in [r] + list(r.children_recursive) if o.type == "MESH"]
        for o in pezzi:
            o.select_set(True)
        bpy.context.view_layer.objects.active = pezzi[0]
        bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
        bpy.ops.object.join()
    unisci(terreno)
    NERO = materiale("contorno_nero", (0.02, 0.02, 0.02))
    NERO.use_backface_culling = True
    for radici in terrazze_roccia.values():
        unisci(radici)
        # contorno nero spesso: guscio rovesciato un po' più grande (si vedono solo le sue facce posteriori)
        o = bpy.context.view_layer.objects.active
        o.data.materials.append(NERO)
        mod = o.modifiers.new("contorno", "SOLIDIFY")
        mod.thickness = 0.035
        mod.offset = 1.0
        mod.use_flip_normals = True
        mod.use_rim = False
        mod.material_offset = len(o.data.materials) - 1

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
if MORBIDO:
    scena.display.shading.show_backface_culling = True   # serve al guscio del contorno nero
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
