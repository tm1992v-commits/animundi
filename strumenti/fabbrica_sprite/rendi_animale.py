# SPDX-License-Identifier: AGPL-3.0-or-later
# Fabbrica degli sprite di Animundi – passo 1: Blender rende i fotogrammi di un animale
# (o di una persona) animato.
# Uso (Blender in background, senza eseguire gli script contenuti nel .blend):
#   blender -b --factory-startup --disable-autoexec MODELLO.blend --python rendi_animale.py -- \
#       --out CARTELLA --name sheep [--size 96] [--dirs 8]
#   blender -b --factory-startup --disable-autoexec --python rendi_animale.py -- \
#       --model character-male-a.glb --out CARTELLA --name uomo --colori texture \
#       --hide Icosphere --anims '{"idle":["idle",4,true],"walk":["walk",8,true]}'
# Stessa camera isometrica del gioco (rapporto 2:1), stessa luce, colori piatti: tutto ciò che passa
# di qui esce con lo stesso stile (le impostazioni stanno in `stile_animundi.py`).
# Il passo 2 (monta_atlante.py) monta i fotogrammi in un foglio unico.
import bpy, math, sys, os, json

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import stile_animundi as stile

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def arg(name, default):
    return args[args.index(name) + 1] if name in args else default
OUT = arg("--out", "/tmp/sprite_out")
NAME = arg("--name", "animal")
SIZE = int(arg("--size", "96"))           # lato del fotogramma in pixel (resa a 2x e poi ridotta)
DIRS = int(arg("--dirs", "8"))
# Modello da importare (un .glb/.gltf/.blend); senza, si usa quello già aperto da riga di comando.
MODELLO = arg("--model", "")
# Come si prendono i colori: `material` (come la pecora), `srgb`, `texture` (tavolozze Kenney).
COLORI = arg("--colori", "material")
# Oggetti da non rendere (per esempio l'ombra «Icosphere» delle Mini Characters).
NASCONDI = [n for n in arg("--hide", "").split(",") if n]
# animazione del modello -> (nome nel gioco, quanti fotogrammi tenere, ciclica)
ANIMS = json.loads(arg("--anims", json.dumps({
    "Idle": ["idle", 4, True], "Walk": ["walk", 8, True], "Run": ["run", 6, True], "Death": ["dead", 5, False]})))

if MODELLO:
    stile.svuota_scena()
    stile.importa_modello(MODELLO)
if NASCONDI:
    tolti = stile.nascondi(NASCONDI)
    print("TOLTI", tolti)

scene = bpy.context.scene
arm = next(o for o in scene.objects if o.type == "ARMATURE")
meshes = [o for o in scene.objects if o.type == "MESH"]

# --- Stile: motore Workbench, luce di studio fissa, contorno leggero (stile_animundi.py).
stile.applica_stile(scene, SIZE, COLORI)

# --- Grandezza del modello (posa di riposo), per inquadrarlo sempre uguale.
lo, hi = stile.bounds(meshes)
center, radius = stile.centro_e_raggio(lo, hi)

# --- Camera ortogonale isometrica 2:1 (alzo 60° dalla verticale = 30° sull'orizzonte).
stile.crea_camera(scene, center, radius)

# --- Pivot per girare l'animale nelle 8 direzioni.
pivot = bpy.data.objects.new("Pivot", None)
scene.collection.objects.link(pivot)
pivot.location = center
arm.parent = pivot
arm.location = arm.location - center
if arm.animation_data is None:
    arm.animation_data_create()

os.makedirs(OUT, exist_ok=True)
meta = {"name": NAME, "frame_size": SIZE, "dirs": DIRS, "anims": {}}
for action_name, (game_name, keep, loop) in ANIMS.items():
    act = bpy.data.actions.get(action_name)
    if act is None:
        print("MANCA", action_name)
        continue
    arm.animation_data.action = act
    f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
    span = f1 - f0
    frames = [f0 + round(i * span / (keep if loop else max(1, keep - 1))) for i in range(keep)]
    meta["anims"][game_name] = {"frames": keep, "loop": loop, "fps": 8 if game_name != "run" else 12}
    for d in range(DIRS):
        pivot.rotation_euler = (0.0, 0.0, -2 * math.pi * d / DIRS)
        for i, fr in enumerate(frames):
            scene.frame_set(min(fr, f1))
            scene.render.filepath = os.path.join(OUT, f"{game_name}_d{d}_f{i}.png")
            bpy.ops.render.render(write_still=True)
with open(os.path.join(OUT, "meta.json"), "w") as f:
    json.dump(meta, f, indent=1)
print("FATTO", NAME, sum(v["frames"] for v in meta["anims"].values()) * DIRS, "fotogrammi")
