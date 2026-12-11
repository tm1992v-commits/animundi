# SPDX-License-Identifier: AGPL-3.0-or-later
# Fabbrica degli sprite di Animundi – case montate dai pezzi modulari Kenney.
# Il Fantasy Town Kit dà muri, tetti e comignoli da 1 modulo (1 × 1 × 1): qui si
# misurano i riquadri dei pezzi (bounding box, mai a occhio) e si compongono le
# case del villaggio, poi si rendono con lo stile comune (`stile_animundi.py`) e
# la luce degli oggetti fermi (più chiara: le pareti visibili escono vicine al
# colore della tavolozza, non più a 0,35×).
#
# Uso:
#   blender -b --factory-startup --disable-autoexec --python componi_casa.py -- \
#       --out CARTELLA --name casa_legno --tipo legno [--dirs 4] [--size 192] \
#       [--colori texture] [--luce oggetti|studio]
#
# Tipi: `legno` (una casella), `pietra` (due caselle), `intonaco` (una casella
# con le imposte), `cantiere` (due muri senza tetto: la casa non finita che il
# villaggio disegna come mucchio di terra e pali).
import bpy, json, math, os, sys
from mathutils import Matrix

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import stile_animundi as stile

QUI = os.path.dirname(os.path.abspath(__file__))
KIT = os.path.join(QUI, "sorgenti", "kenney", "kenney_fantasy-town-kit", "Models", "GLB format")

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
opzioni: dict[str, str] = {}
i = 0
while i < len(args):
    if args[i].startswith("--"):
        opzioni[args[i][2:]] = args[i + 1] if i + 1 < len(args) else ""
        i += 2
    else:
        i += 1
OUT = opzioni.get("out", "/tmp/casa_out")
NAME = opzioni.get("name", "casa")
TIPO = opzioni.get("tipo", "legno")
DIRS = int(opzioni.get("dirs", "4"))
SIZE = int(opzioni.get("size", "192"))
COLORI = opzioni.get("colori", "texture")
# Luce degli oggetti fermi (vedi `stile_animundi.py`): `studio` rifà le case di
# prima della prova 7b, `oggetti` è quella scelta da Carmelo.
LUCE = opzioni.get("luce", "oggetti")
CELLA = float(opzioni.get("cella", "48"))

# --- Come si montano le due case -------------------------------------------
# `muri`: (pezzo, casella x, casella y, gradi). Il pezzo del kit ha lo zoccolo
#   sul lato +x della sua cella: girandolo di 0°/90°/180°/270° il muro finisce
#   sul lato +x/+y/-x/-y. La camera guarda da +x e da -y, quindi porta e
#   finestra vanno sui lati a 0° e 270°.
# `tetti`: (pezzo, casella x, casella y, gradi) appoggiati in cima ai muri.
# `comignolo`: (casella x, casella y) — i pezzi del comignolo si centrano da soli
#   sul loro zoccolo misurato e si impilano fino a sfondare il tetto.
CASE: dict[str, dict] = {
    "legno": {
        "muri": [("wall-wood", 0, 0, 0), ("wall-wood", 0, 0, 90),
                 ("wall-wood-window-small", 0, 0, 180), ("wall-wood-door", 0, 0, 270)],
        "tetti": [("roof-gable", 0, 0, 0)],
        "comignolo": (-0.1, -0.35),
        "caselle": 1,
    },
    "pietra": {
        "muri": [("wall", 0, 0, 0), ("wall-window-glass", 1, 0, 0),
                 ("wall", 0, 0, 90), ("wall", 1, 0, 90),
                 ("wall", 0, 0, 180),
                 ("wall-window-small", 0, 0, 270), ("wall-door", 1, 0, 270)],
        "tetti": [("roof-gable", 0, 0, 0), ("roof-gable-end", 1, 0, 0)],
        "comignolo": (0.7, -0.35),
        "caselle": 2,
    },
    "intonaco": {
        "muri": [("wall-window-shutters", 0, 0, 0), ("wall", 0, 0, 90),
                 ("wall-window-round", 0, 0, 180), ("wall-door", 0, 0, 270)],
        "tetti": [("roof-gable", 0, 0, 0)],
        "comignolo": None,
        "caselle": 1,
    },
    "cantiere": {
        "muri": [("wall-wood", 0, 0, 0), ("wall-wood", 0, 0, 90)],
        "tetti": [],
        "comignolo": None,
        "caselle": 1,
    },
}

stile.svuota_scena()
misure: dict[str, tuple] = {}

def misura(pezzo: str) -> tuple:
    """Riquadro del pezzo (lo, hi) in unità del kit, misurato una volta sola.

    Il pezzo si importa da solo, si misura e si toglie di nuovo: se restasse
    nella scena il riquadro sarebbe quello di tutta la casa montata finora.
    """
    if pezzo not in misure:
        nuovi = aggiungi(pezzo)
        misure[pezzo] = stile.bounds(nuovi)
        for oggetto in nuovi:
            bpy.data.objects.remove(oggetto, do_unlink=True)
        bpy.context.view_layer.update()
    return misure[pezzo]

def aggiungi(pezzo: str):
    """Aggiunge una copia del pezzo alla scena (una mesh per ogni pezzo del kit)."""
    prima = set(bpy.context.scene.objects)
    stile.importa_modello(os.path.join(KIT, pezzo + ".glb"))
    bpy.context.view_layer.update()
    return [o for o in bpy.context.scene.objects if o not in prima]

def sposta(oggetti, matrice: Matrix) -> None:
    """Applica una trasformazione agli oggetti appena importati."""
    for oggetto in oggetti:
        oggetto.matrix_world = matrice @ oggetto.matrix_world

def metti_nel_modulo(pezzo: str, casella_x: float, casella_y: float, gradi: float, z: float,
        centro_cella: tuple[float, float]) -> list:
    """Mette il pezzo con l'origine sulla cella `casella` (girato di `gradi`), base a z."""
    lo, hi = misura(pezzo)
    # Lo zoccolo del muro arriva all'ascissa `hi.x` dall'origine del pezzo (0,5):
    # la cella è larga `hi.y - lo.y` (1,0), quindi lo scarto da correggere è
    # quanto l'origine del pezzo sta fuori dal centro della sua cella.
    scarto = hi.x - (hi.y - lo.y) * 0.5
    x = centro_cella[0] + casella_x + scarto
    y = centro_cella[1] + casella_y
    matrice = (Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(gradi), 4, "Z"))
    oggetti = aggiungi(pezzo)
    sposta(oggetti, matrice)
    return oggetti

def metti_col_centro(pezzo: str, x: float, y: float, z: float) -> list:
    """Mette il pezzo con il centro del suo zoccolo in (x, y) e la base a z."""
    lo, hi = misura(pezzo)
    centro_x = (lo.x + hi.x) * 0.5
    centro_y = (lo.y + hi.y) * 0.5
    matrice = Matrix.Translation((x - centro_x, y - centro_y, z - lo.z))
    oggetti = aggiungi(pezzo)
    sposta(oggetti, matrice)
    return oggetti

descrizione = CASE[TIPO]
# Il centro della casa: la piccola sta su una casella centrata in (0, 0), la
# grande su due caselle, quindi il suo centro è mezza casella più avanti in x.
centro_cella = (0.5 * (descrizione["caselle"] - 1), 0.0)
# Altezza dei muri: misurata, non scelta (il tetto si appoggia lì).
muro_lo, muro_hi = misura(descrizione["muri"][0][0])
altezza_muri = muro_hi.z - muro_lo.z

for pezzo, casella_x, casella_y, gradi in descrizione["muri"]:
    metti_nel_modulo(pezzo, casella_x, casella_y, gradi, -muro_lo.z, centro_cella)
for pezzo, casella_x, casella_y, gradi in descrizione["tetti"]:
    metti_nel_modulo(pezzo, casella_x, casella_y, gradi, altezza_muri, centro_cella)
if descrizione["comignolo"] is not None:
    comignolo_x, comignolo_y = descrizione["comignolo"]
    # Comignolo: base a terra (attraversa la casa e il tetto) e cappello in cima.
    metti_col_centro("chimney-base", comignolo_x, comignolo_y, 0.0)
    comignolo_lo, comignolo_hi = misura("chimney-base")
    metti_col_centro("chimney-top", comignolo_x, comignolo_y, comignolo_hi.z - comignolo_lo.z)

scena = bpy.context.scene
stile.applica_stile(scena, SIZE, COLORI, LUCE)
lo, hi = stile.bounds([o for o in scena.objects if o.type == "MESH"])
centro, raggio = stile.centro_e_raggio(lo, hi)
stile.crea_camera(scena, centro, raggio)
larghezza_modulo = stile.larghezza_modulo_px(scena, SIZE)
stile.rendi_direzioni(scena, OUT, NAME, DIRS,
        {"modulo_px": round(larghezza_modulo, 2), "scale": round(CELLA / larghezza_modulo, 4)})
print("MISURA", json.dumps({
    "name": NAME, "tipo": TIPO, "lo": [round(v, 3) for v in lo],
    "hi": [round(v, 3) for v in hi], "altezza_muri": round(altezza_muri, 3),
    "modulo_px": round(larghezza_modulo, 2), "scale": round(CELLA / larghezza_modulo, 4),
    "dirs": DIRS, "size": SIZE, "luce": LUCE, "pezzi": len([o for o in scena.objects if o.type == "MESH"])}))
print("FATTO", NAME, DIRS, "fotogrammi")
