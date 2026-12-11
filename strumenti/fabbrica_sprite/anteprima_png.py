# SPDX-License-Identifier: AGPL-3.0-or-later
# Fabbrica degli sprite di Animundi – guardare un PNG senza aprire una finestra.
# Stampa la sagoma (caratteri a intensità), le misure del disegno e i colori più
# usati: serve a controllare che uno sprite sia venuto con la forma e i colori
# giusti quando si lavora da terminale.
# Uso: python3 anteprima_png.py IMMAGINE.png [--cols 60] [--colors 12]
import sys
from collections import Counter
from PIL import Image

percorso = sys.argv[1]
colonne = int(sys.argv[sys.argv.index("--cols") + 1]) if "--cols" in sys.argv else 60
quanti = int(sys.argv[sys.argv.index("--colors") + 1]) if "--colors" in sys.argv else 12

immagine = Image.open(percorso).convert("RGBA")
larghezza, altezza = immagine.size
riquadro = immagine.getbbox()
print("FILE %s %dx%d, disegno %s (%.0f%% largo, %.0f%% alto)" % (
    percorso, larghezza, altezza, riquadro,
    100.0 * (riquadro[2] - riquadro[0]) / larghezza if riquadro else 0.0,
    100.0 * (riquadro[3] - riquadro[1]) / altezza if riquadro else 0.0))

passo = max(1, larghezza // colonne)
righe = max(1, round(larghezza / passo * altezza / larghezza / 2.0))
ridotta = immagine.resize((max(1, larghezza // passo), max(1, round(altezza / passo / 2.0))),
        Image.BOX)
# Un carattere per pixel ridotto: vuoto, chiaro, medio, scuro secondo la copertura
# e la luminanza (così la sagoma si legge anche su uno sfondo trasparente).
scala = " .:-=+*#%@"
for y in range(ridotta.size[1]):
    riga = ""
    for x in range(ridotta.size[0]):
        r, g, b, a = ridotta.getpixel((x, y))
        if a < 40:
            riga += " "
            continue
        luce = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
        indice = 1 + int((1.0 - luce) * (len(scala) - 2))
        riga += scala[min(len(scala) - 1, indice)]
    print("|" + riga + "|")
colori = Counter(p for p in immagine.getdata() if p[3] > 160)
print("COLORI più usati (opachi):")
for colore, n in colori.most_common(quanti):
    print("  #%02X%02X%02X  %9d pixel" % (colore[0], colore[1], colore[2], n))
