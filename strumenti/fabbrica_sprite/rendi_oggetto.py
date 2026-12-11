# SPDX-License-Identifier: AGPL-3.0-or-later
# Fabbrica degli sprite di Animundi – oggetti fermi (case, alberi, rocce, arredi).
# Importa uno o più modelli .glb/.gltf e li rende da 1 o più direzioni, con la
# stessa camera, lo stesso motore e lo stesso contorno degli animali e la luce
# degli oggetti fermi (più chiara: `--luce studio` rifà la luce di un tempo):
# solo lo stile di `stile_animundi.py`, niente impostazioni copiate.
#
# Uso:
#   blender -b --factory-startup --disable-autoexec --python rendi_oggetto.py -- \
#       --out CARTELLA --name albero --dirs 4 [--size 128] [--colori auto] \
#       [--luce oggetti|studio] [--hide Icosphere] MODELLO.glb [ALTRO.glb ...]
#
# `--colori auto` prende la texture quando il modello ne ha una (le tavolozze
# Kenney: senza texture uscirebbero grigi) e altrimenti i colori dei materiali
# letti come sRGB (così si vedono i colori del pacchetto e non tinte slavate).
# Scrive i fotogrammi e un `meta.json` nello stesso formato di `rendi_animale.py`,
# così `monta_atlante.py` monta il foglio senza modifiche (una sola animazione,
# «still», con un fotogramma per direzione).
import bpy, json, os, sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import stile_animundi as stile

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opzioni: dict[str, str] = {}
modelli: list[str] = []
i = 0
while i < len(args):
    if args[i].startswith("--"):
        opzioni[args[i][2:]] = args[i + 1] if i + 1 < len(args) else ""
        i += 2
    else:
        modelli.append(args[i])
        i += 1
if not modelli:
    raise SystemExit("servono uno o più modelli .glb/.gltf")

OUT = opzioni.get("out", "/tmp/oggetto_out")
NAME = opzioni.get("name", "oggetto")
SIZE = int(opzioni.get("size", "128"))
DIRS = int(opzioni.get("dirs", "4"))
COLORI = opzioni.get("colori", "auto")
# Luce più chiara degli oggetti fermi: le case non sono più scure come con la
# luce di studio degli animali (vedi `stile_animundi.py`, modo `oggetti`).
LUCE = opzioni.get("luce", "oggetti")
# Una casella del gioco è larga 48 pixel: con `--cella` la scala scritta nel JSON
# fa cadere lo zoccolo dell'oggetto dentro quella misura (case e alberi).
CELLA = float(opzioni.get("cella", "48"))
NASCONDI = [n for n in opzioni.get("hide", "").split(",") if n]

stile.svuota_scena()
for percorso in modelli:
    stile.importa_modello(percorso)
if NASCONDI:
    print("TOLTI", stile.nascondi(NASCONDI))

if COLORI == "auto":
    COLORI = "texture" if stile.ha_texture() else "srgb"

scena = bpy.context.scene
stile.applica_stile(scena, SIZE, COLORI, LUCE)
mesh = [o for o in scena.objects if o.type == "MESH"]
lo, hi = stile.bounds(mesh)
centro, raggio = stile.centro_e_raggio(lo, hi)
stile.crea_camera(scena, centro, raggio)
larghezza_modulo = stile.larghezza_modulo_px(scena, SIZE)
stile.rendi_direzioni(scena, OUT, NAME, DIRS,
        {"modulo_px": round(larghezza_modulo, 2), "scale": round(CELLA / larghezza_modulo, 4)})
# `modulo_px` = larghezza in pixel del foglio dello zoccolo di una casella;
# `scale` = quanto va rimpicciolito lo sprite perché l'oggetto occupi la misura
# che gli spetta nel mondo (una casella per le case piccole, due per le grandi).
print("MISURA", json.dumps({
    "name": NAME, "lo": [round(v, 3) for v in lo], "hi": [round(v, 3) for v in hi],
    "modulo_px": round(larghezza_modulo, 2), "scale": round(CELLA / larghezza_modulo, 4),
    "colori": COLORI, "luce": LUCE, "dirs": DIRS, "size": SIZE}))
print("FATTO", NAME, DIRS, "fotogrammi")
