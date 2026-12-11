# SPDX-License-Identifier: AGPL-3.0-or-later
# Fabbrica degli sprite di Animundi – passo 2: monta i fotogrammi resi da Blender in un foglio unico.
# Uso: python3 monta_atlante.py CARTELLA_FOTOGRAMMI USCITA_SENZA_ESTENSIONE [--scale 0.5]
# Ritaglia tutti i fotogrammi con lo STESSO riquadro (così i piedi restano fermi), li dimezza (resa a 2x =
# bordi morbidi) e scrive USCITA.png + USCITA.json (posizione di ogni fotogramma e punto dei piedi).
import json, sys, glob, os
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
scale = float(sys.argv[sys.argv.index("--scale") + 1]) if "--scale" in sys.argv else 0.5
# Chi ha reso i fotogrammi: finisce nel JSON (voce «source»).
SOURCE = (sys.argv[sys.argv.index("--source") + 1] if "--source" in sys.argv
          else "Quaternius – LowPoly Animated Animals (CC0 1.0), resa con strumenti/fabbrica_sprite")
meta = json.load(open(os.path.join(src, "meta.json")))
files = {}
box = None
for anim, info in meta["anims"].items():
    for d in range(meta["dirs"]):
        for i in range(info["frames"]):
            f = os.path.join(src, f"{anim}_d{d}_f{i}.png")
            im = Image.open(f).convert("RGBA")
            files[(anim, d, i)] = im
            b = im.getbbox()
            if b:
                box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
full = next(iter(files.values())).size
# punto dei piedi: centro orizzontale dell'immagine, a (0.5 + shift_y) dell'altezza (vedi rendi_animale.py)
foot = (full[0] / 2.0, full[1] * (0.5 + 0.18))
cw, ch = box[2] - box[0], box[3] - box[1]
fw, fh = max(1, round(cw * scale)), max(1, round(ch * scale))
cols = max(1, min(4096 // fw, 16))
n = len(files)
rows = (n + cols - 1) // cols
sheet = Image.new("RGBA", (cols * fw, rows * fh), (0, 0, 0, 0))
frames = {}
from PIL import ImageDraw
def with_shadow(im):
    # ombra morbida sotto i piedi, disegnata DIETRO l'animale (costo zero nel gioco)
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(sh)
    rx, ry = (box[2] - box[0]) * 0.36, (box[2] - box[0]) * 0.13
    d.ellipse([foot[0] - rx, foot[1] - ry, foot[0] + rx, foot[1] + ry], fill=(20, 40, 20, 70))
    sh.alpha_composite(im)
    return sh
for k, ((anim, d, i), im) in enumerate(files.items()):
    tile = with_shadow(im).crop(box).resize((fw, fh), Image.LANCZOS)
    x, y = (k % cols) * fw, (k // cols) * fh
    sheet.paste(tile, (x, y))
    frames.setdefault(anim, [[] for _ in range(meta["dirs"])])[d].append([x, y])
assert sheet.size[0] <= 4096 and sheet.size[1] <= 4096, "foglio oltre 4096 px (limite del Raspberry Pi 4)"
sheet.save(out + ".png", optimize=True)
data = {"name": meta["name"], "frame_w": fw, "frame_h": fh, "dirs": meta["dirs"],
        "anchor": [round((foot[0] - box[0]) * scale, 1), round((foot[1] - box[1]) * scale, 1)],
        "anims": {a: dict(meta["anims"][a], cells=frames[a]) for a in frames},
        "source": SOURCE}
# Se chi ha reso gli oggetti ha misurato quanto è grande un modulo (una casella
# del gioco) e con che scala va disegnato, il foglio se lo porta dietro.
for extra in ("modulo_px", "scale"):
    if extra in meta:
        data[extra] = meta[extra]
json.dump(data, open(out + ".json", "w"), indent=1)
print("atlante", sheet.size, "fotogrammi", n, "riquadro", fw, "x", fh, "KB", os.path.getsize(out + ".png") // 1024)
