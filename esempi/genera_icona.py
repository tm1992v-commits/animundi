# SPDX-License-Identifier: AGPL-3.0-or-later
# Genera progetto/icon.svg nello stesso stile di esempio_stile_01 (isometrico low-poly, tutto da codice).
import sys

S = 256
TW, TH, STEP = 40, 20, 8
OX, OY = 128, 84
BG = "#18223f"
COL = {"a": (58, 128, 190), "s": (222, 206, 142), "p": (112, 178, 82), "f": (76, 146, 66), "c": (216, 190, 92)}
TERRA = (150, 112, 74)

# mappa 6x6: lettera = bioma, numero = altezza
MAPPA = [
    "a0 a0 s1 s1 a0 a0",
    "a0 s1 p2 p2 s1 a0",
    "s1 p2 f3 p2 p2 s1",
    "s1 p2 p2 c2 p2 s1",
    "a0 s1 p2 p2 s1 a0",
    "a0 a0 s1 s1 a0 a0",
]
G = [[(c[0], int(c[1])) for c in r.split()] for r in MAPPA]
N = len(G)

def hexc(c, k=1.0):
    return "#%02x%02x%02x" % tuple(max(0, min(255, int(v * k))) for v in c)

def iso(x, y, z):
    return (OX + (x - y) * TW / 2, OY + (x + y) * TH / 2 - z * STEP)

out = []
def poli(pts, c):
    out.append('<polygon points="%s" fill="%s"/>' % (" ".join("%.1f,%.1f" % p for p in pts), c))

out.append('<rect width="256" height="256" rx="52" fill="%s"/>' % BG)
# sole (occhio divino) con alone
out.append('<circle cx="128" cy="44" r="27" fill="#2a3866"/>')
out.append('<circle cx="128" cy="44" r="16" fill="#ffd36b"/>')
# mare: un unico rombo piatto con i due fianchi, sotto l'isola
poli([iso(0, N, 0.4), iso(N, N, 0.4), iso(N, N, -1.6), iso(0, N, -1.6)], hexc(COL["a"], 0.7))
poli([iso(N, 0, 0.4), iso(N, N, 0.4), iso(N, N, -1.6), iso(N, 0, -1.6)], hexc(COL["a"], 0.55))
poli([iso(0, 0, 0.4), iso(N, 0, 0.4), iso(N, N, 0.4), iso(0, N, 0.4)], hexc(COL["a"]))
for (wx, wy) in [(0.6, 0.8), (4.7, 0.6), (0.5, 4.6), (4.8, 4.9), (5.2, 2.9)]:
    a1, a2 = iso(wx, wy, 0.4), iso(wx + 0.4, wy, 0.4)
    out.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#8cc4ec" stroke-width="2"/>' % (*a1, *a2))

def h(x, y):
    return G[y][x][1] if 0 <= x < N and 0 <= y < N else 0

for s in range(2 * N - 1):
    for x in range(N):
        y = s - x
        if not (0 <= y < N): continue
        b, z = G[y][x]
        if b == "a": continue
        zt = 0.5 if b == "a" else z
        base_s = max(h(x, y + 1), 0.4)
        if zt > base_s:
            poli([iso(x, y + 1, zt), iso(x + 1, y + 1, zt), iso(x + 1, y + 1, base_s), iso(x, y + 1, base_s)],
                 hexc(COL["a"], 0.7) if b == "a" else hexc(TERRA, 0.85))
        base_e = max(h(x + 1, y), 0.4)
        if zt > base_e:
            poli([iso(x + 1, y, zt), iso(x + 1, y + 1, zt), iso(x + 1, y + 1, base_e), iso(x + 1, y, base_e)],
                 hexc(COL["a"], 0.55) if b == "a" else hexc(TERRA, 0.62))
        var = 0.96 + 0.08 * ((x * 7 + y * 13) % 5) / 4
        poli([iso(x, y, zt), iso(x + 1, y, zt), iso(x + 1, y + 1, zt), iso(x, y + 1, zt)], hexc(COL[b], var))
        if b == "a" and (x + y) % 2 == 0:
            a1, a2 = iso(x + 0.3, y + 0.5, zt), iso(x + 0.7, y + 0.5, zt)
            out.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="#8cc4ec" stroke-width="1.5"/>' % (*a1, *a2))
        if b == "c":
            for i in range(1, 4):
                p1, p2 = iso(x + i / 4, y + 0.12, zt), iso(x + i / 4, y + 0.88, zt)
                out.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="1.5"/>' % (*p1, *p2, hexc(COL["c"], 0.8)))

def albero(x, y, z, k=1.0, verde=(46, 120, 58)):
    gx, gy = iso(x, y, z)
    out.append('<ellipse cx="%.1f" cy="%.1f" rx="%.1f" ry="%.1f" fill="%s"/>' % (gx + 8 * k, gy, 8 * k, 3 * k, hexc(COL["f"], 0.68)))
    out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#5c4028"/>' % (gx - 1.5 * k, gy - 8 * k, 3 * k, 8 * k))
    poli([(gx, gy - 30 * k), (gx + 10 * k, gy - 6 * k), (gx - 10 * k, gy - 6 * k)], hexc(verde))
    poli([(gx, gy - 30 * k), (gx + 10 * k, gy - 6 * k), (gx + 2 * k, gy - 8 * k)], hexc(verde, 0.75))

def casa(x, y, z, k=1.0):
    gx, gy = iso(x, y, z)
    poli([(gx + 2 * k, gy), (gx + 24 * k, gy - 2 * k), (gx + 28 * k, gy + 4 * k), (gx + 6 * k, gy + 6 * k)], hexc(COL["p"], 0.68))
    poli([(gx - 12 * k, gy - 6 * k), (gx, gy), (gx, gy - 14 * k), (gx - 12 * k, gy - 20 * k)], "#e8dcc2")
    poli([(gx, gy), (gx + 12 * k, gy - 6 * k), (gx + 12 * k, gy - 20 * k), (gx, gy - 14 * k)], "#c4b698")
    poli([(gx - 13 * k, gy - 19 * k), (gx, gy - 32 * k), (gx, gy - 13 * k)], "#ba563e")
    poli([(gx, gy - 32 * k), (gx + 13 * k, gy - 19 * k), (gx, gy - 13 * k)], "#96402e")
    out.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" fill="#ffd678"/>' % (gx + 4 * k, gy - 10 * k, 3 * k, 6 * k))

def persona(x, y, z, colore):
    gx, gy = iso(x, y, z)
    out.append('<ellipse cx="%.1f" cy="%.1f" rx="4" ry="1.5" fill="#3c6432"/>' % (gx + 3, gy))
    out.append('<rect x="%.1f" y="%.1f" width="5" height="9" rx="2" fill="%s"/>' % (gx - 2.5, gy - 9, colore))
    out.append('<circle cx="%.1f" cy="%.1f" r="2.6" fill="#ffe0b8"/>' % (gx, gy - 11.5))

# oggetti in ordine di profondità (dal fondo)
albero(2.5, 2.3, 3, 1.15)
albero(2.2, 2.9, 3, 0.9, (64, 142, 60))
albero(1.4, 3.4, 2, 0.8)
casa(3.6, 1.7, 2, 1.05)
persona(3.0, 3.0, 2, "#d1495b")
persona(4.4, 2.6, 2, "#4070c8")
albero(4.3, 4.3, 2, 0.75, (64, 142, 60))

svg = ('<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256">\n'
       '<!-- Animundi: icona generata da esempi/genera_icona.py (nessun asset esterno). -->\n<!-- SPDX-License-Identifier: AGPL-3.0-or-later -->\n' + "\n".join(out) + "\n</svg>\n")
open(sys.argv[1], "w").write(svg)
print("ok", len(out), "forme")
