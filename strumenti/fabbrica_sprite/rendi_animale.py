# SPDX-License-Identifier: AGPL-3.0-or-later
# Fabbrica degli sprite di Animundi – passo 1: Blender rende i fotogrammi di un animale.
# Uso (Blender in background, senza eseguire gli script contenuti nel .blend):
#   blender -b --factory-startup --disable-autoexec MODELLO.blend --python rendi_animale.py -- \
#       --out CARTELLA --name sheep [--size 96] [--dirs 8]
# Stessa camera isometrica del gioco (rapporto 2:1), stessa luce, colori piatti: tutto ciò che passa
# di qui esce con lo stesso stile. Il passo 2 (monta_atlante.py) monta i fotogrammi in un foglio unico.
import bpy, math, sys, os, json
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
def arg(name, default):
    return args[args.index(name) + 1] if name in args else default
OUT = arg("--out", "/tmp/sprite_out")
NAME = arg("--name", "animal")
SIZE = int(arg("--size", "96"))           # lato del fotogramma in pixel (resa a 2x e poi ridotta)
DIRS = int(arg("--dirs", "8"))
# animazione del modello -> (nome nel gioco, quanti fotogrammi tenere, ciclica)
ANIMS = json.loads(arg("--anims", json.dumps({
    "Idle": ["idle", 4, True], "Walk": ["walk", 8, True], "Run": ["run", 6, True], "Death": ["dead", 5, False]})))

scene = bpy.context.scene
arm = next(o for o in scene.objects if o.type == "ARMATURE")
meshes = [o for o in scene.objects if o.type == "MESH"]

# --- Stile: motore Workbench, colori piatti del materiale, luce di studio fissa, contorno leggero.
scene.render.engine = "BLENDER_WORKBENCH"
sh = scene.display.shading
sh.light = "STUDIO"
sh.color_type = "MATERIAL"
sh.show_shadows = True
sh.shadow_intensity = 0.35
sh.show_cavity = False
sh.show_object_outline = True
sh.object_outline_color = (0.10, 0.08, 0.06)
scene.display.light_direction = (0.45, -0.35, 0.82)   # luce da nord-ovest, come le facce chiare del terreno
scene.render.film_transparent = True
scene.render.resolution_x = SIZE * 2
scene.render.resolution_y = SIZE * 2
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.view_settings.view_transform = "Standard"
scene.view_settings.exposure = 1.0

# --- Grandezza del modello (posa di riposo), per inquadrarlo sempre uguale.
def bounds():
    pts = []
    dg = bpy.context.evaluated_depsgraph_get()
    for m in meshes:
        ev = m.evaluated_get(dg)
        pts += [ev.matrix_world @ Vector(c) for c in ev.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return lo, hi
lo, hi = bounds()
center = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, 0.0))
radius = max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)

# --- Camera ortogonale isometrica 2:1 (alzo 60° dalla verticale = asin(0.5) sull'orizzonte).
cam_data = bpy.data.cameras.new("IsoCam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = radius * 1.55
cam = bpy.data.objects.new("IsoCam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
elev = math.radians(60.0)
azim = math.radians(45.0)
dist = radius * 6
cam.location = center + Vector((math.sin(azim) * math.sin(elev) * dist,
                                -math.cos(azim) * math.sin(elev) * dist,
                                math.cos(elev) * dist))
cam.rotation_euler = (elev, 0.0, azim)
# i piedi (z=0 al centro) cadono a questo punto dell'immagine: lo salva il JSON come «ancora»
cam.data.shift_y = 0.18

# --- Pivot per girare l'animale nelle 8 direzioni.
pivot = bpy.data.objects.new("Pivot", None)
scene.collection.objects.link(pivot)
pivot.location = center
arm.parent = pivot
arm.location = arm.location - center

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
