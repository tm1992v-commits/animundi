# SPDX-License-Identifier: AGPL-3.0-or-later
# Esempio dello stile grafico di Animundi: isometrico low-poly, tutto generato da codice (nessuna immagine esterna).
import math, random, sys
from PIL import Image, ImageDraw

SEME = 7
N = 44            # quadretti per lato
TW, TH = 48, 24   # rombo del quadretto
STEP = 9          # altezza di un gradino
SS = 2            # sovracampionamento per bordi lisci
rnd = random.Random(SEME)

# --- rumore a valori, nostro ---
def rumore(scala, seme):
    r = random.Random(seme); g = {}
    def v(ix, iy):
        if (ix, iy) not in g: g[(ix, iy)] = r.random()
        return g[(ix, iy)]
    def f(x, y):
        x /= scala; y /= scala; ix, iy = math.floor(x), math.floor(y); fx, fy = x - ix, y - iy
        sx, sy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        a = v(ix, iy) + (v(ix + 1, iy) - v(ix, iy)) * sx
        b = v(ix, iy + 1) + (v(ix + 1, iy + 1) - v(ix, iy + 1)) * sx
        return a + (b - a) * sy
    return f

n1, n2, n3 = rumore(14, SEME), rumore(6, SEME + 1), rumore(9, SEME + 2)
H, BIOMA = {}, {}
for x in range(N):
    for y in range(N):
        d = math.hypot(x - N / 2, y - N / 2) / (N / 2)
        e = 0.65 * n1(x, y) + 0.35 * n2(x, y) - 0.45 * d * d + 0.12
        h = max(0, int(e * 9))
        H[x, y] = h
        umido = n3(x, y)
        if h == 0: b = "acqua"
        elif h == 1: b = "sabbia"
        elif h >= 6: b = "neve" if h >= 7 else "roccia"
        elif umido > 0.55: b = "foresta"
        else: b = "prato"
        BIOMA[x, y] = b

COL = {"acqua": (58, 128, 190), "sabbia": (222, 206, 142), "prato": (112, 178, 82), "foresta": (76, 146, 66),
       "roccia": (140, 134, 126), "neve": (236, 240, 246), "campo": (216, 190, 92), "terra": (150, 112, 74)}

# villaggio: zona di prato piana vicino all'acqua
cand = [(x, y) for (x, y), b in BIOMA.items() if b == "prato" and 10 < x < N - 10 and 10 < y < N - 10]
cx, cy = min(cand, key=lambda p: abs(H[p] - 2) * 10 + math.hypot(p[0] - N / 2, p[1] - N / 2))
case, campi = [], []
for dx, dy in [(0, 0), (2, 1), (-2, 1), (1, -2), (-1, 3), (3, -1)]:
    p = (cx + dx, cy + dy)
    if BIOMA.get(p) == "prato": case.append(p)
for dx in range(3, 7):
    for dy in range(2, 5):
        p = (cx + dx, cy + dy)
        if BIOMA.get(p) in ("prato", "foresta") and H[p] <= H[cx, cy] + 1: BIOMA[p] = "campo"; campi.append(p)

W = (N * TW) * SS; HH = (N * TH + 12 * STEP + 120) * SS
img = Image.new("RGB", (W, HH), (24, 34, 66))
dr = ImageDraw.Draw(img)
OX, OY = W // 2, (12 * STEP + 60) * SS

def iso(x, y, z):
    return (OX + (x - y) * TW / 2 * SS, OY + (x + y) * TH / 2 * SS - z * STEP * SS)

def tinta(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)

def poli(pts, c):
    dr.polygon(pts, fill=c)

# luce da sinistra-alto: fianco sinistro chiaro-medio, destro scuro; leggera variazione per quadretto (low-poly)
for s in range(2 * N - 1):
    for x in range(N):
        y = s - x
        if not (0 <= y < N): continue
        h = H[x, y]; b = BIOMA[x, y]
        z = max(h, 0.6) if b == "acqua" else h
        c = COL[b]; var = 0.94 + 0.12 * rnd.random()
        top = [iso(x, y, z), iso(x + 1, y, z), iso(x + 1, y + 1, z), iso(x, y + 1, z)]
        # fianchi verso lo spettatore
        hs = H.get((x, y + 1), -2) if y + 1 < N else -2
        if b != "acqua" and z > max(hs, 0) or y + 1 == N:
            base = max(hs, 0) if y + 1 < N else -2
            poli([iso(x, y + 1, z), iso(x + 1, y + 1, z), iso(x + 1, y + 1, base), iso(x, y + 1, base)],
                 tinta(COL["terra"] if b not in ("roccia", "neve") else COL["roccia"], 0.85))
        he = H.get((x + 1, y), -2) if x + 1 < N else -2
        if b != "acqua" and z > max(he, 0) or x + 1 == N:
            base = max(he, 0) if x + 1 < N else -2
            poli([iso(x + 1, y, z), iso(x + 1, y + 1, z), iso(x + 1, y + 1, base), iso(x + 1, y, base)],
                 tinta(COL["terra"] if b not in ("roccia", "neve") else COL["roccia"], 0.62))
        poli(top, tinta(c, var))
        if b == "acqua" and rnd.random() < 0.25:  # riflessi
            a = iso(x + 0.3, y + 0.5, z); bb = iso(x + 0.7, y + 0.5, z)
            dr.line([a, bb], fill=(140, 196, 236), width=SS)
        if b == "campo":
            for i in range(1, 4):
                dr.line([iso(x + i / 4, y + 0.1, z), iso(x + i / 4, y + 0.9, z)], fill=tinta(c, 0.8), width=SS)

        cxp, cyp = x + 0.5, y + 0.5
        # alberi low-poly con ombra
        if b == "foresta" and rnd.random() < 0.75 or b == "prato" and rnd.random() < 0.06:
            ox, oy = rnd.uniform(-0.2, 0.2), rnd.uniform(-0.2, 0.2)
            gx, gy = iso(cxp + ox, cyp + oy, z)
            k = rnd.uniform(0.8, 1.2) * SS
            dr.ellipse([gx - 2 * k + 9 * k, gy - 3 * k, gx + 12 * k + 9 * k, gy + 3 * k], fill=tinta(COL[b], 0.68))
            dr.rectangle([gx - 1.5 * k, gy - 8 * k, gx + 1.5 * k, gy], fill=(92, 64, 40))
            verde = (46, 120, 58) if rnd.random() < 0.6 else (64, 142, 60)
            poli([(gx, gy - 30 * k), (gx + 10 * k, gy - 6 * k), (gx - 10 * k, gy - 6 * k)], verde)
            poli([(gx, gy - 30 * k), (gx + 10 * k, gy - 6 * k), (gx + 2 * k, gy - 8 * k)], tinta(verde, 0.75))
        # rocce
        if b == "roccia" and rnd.random() < 0.3:
            gx, gy = iso(cxp, cyp, z); k = SS
            poli([(gx - 7 * k, gy), (gx - 3 * k, gy - 8 * k), (gx + 6 * k, gy - 5 * k), (gx + 8 * k, gy)], (120, 116, 110))
            poli([(gx - 3 * k, gy - 8 * k), (gx + 6 * k, gy - 5 * k), (gx + 1 * k, gy - 1 * k)], (160, 156, 150))
        # case
        if (x, y) in case:
            gx, gy = iso(cxp, cyp, z); k = SS
            dr.polygon([(gx + 2 * k, gy), (gx + 26 * k, gy - 2 * k), (gx + 30 * k, gy + 4 * k), (gx + 6 * k, gy + 6 * k)], fill=tinta(COL["prato"], 0.68))
            poli([(gx - 12 * k, gy - 6 * k), (gx, gy), (gx, gy - 14 * k), (gx - 12 * k, gy - 20 * k)], (232, 220, 194))
            poli([(gx, gy), (gx + 12 * k, gy - 6 * k), (gx + 12 * k, gy - 20 * k), (gx, gy - 14 * k)], (196, 182, 152))
            poli([(gx - 13 * k, gy - 19 * k), (gx, gy - 32 * k), (gx, gy - 13 * k)], (186, 86, 62))
            poli([(gx, gy - 32 * k), (gx + 13 * k, gy - 19 * k), (gx, gy - 13 * k)], (150, 64, 46))
            dr.rectangle([gx + 4 * k, gy - 10 * k, gx + 7 * k, gy - 4 * k], fill=(255, 214, 120))

# abitanti e animali (figurine geometriche)
colori_mestiere = [(209, 73, 91), (64, 112, 200), (232, 180, 60), (120, 80, 160)]
for i in range(14):
    x, y = cx + rnd.uniform(-3, 6), cy + rnd.uniform(-3, 5)
    tx, ty = int(x), int(y)
    if BIOMA.get((tx, ty)) in (None, "acqua"): continue
    gx, gy = iso(x, y, H[tx, ty]); k = SS
    dr.ellipse([gx - 1 * k, gy - 1.5 * k, gx + 7 * k, gy + 1.5 * k], fill=(60, 100, 50))
    dr.rounded_rectangle([gx - 2.5 * k, gy - 9 * k, gx + 2.5 * k, gy], radius=2 * k, fill=rnd.choice(colori_mestiere))
    dr.ellipse([gx - 2.5 * k, gy - 14 * k, gx + 2.5 * k, gy - 9 * k], fill=(255, 224, 184))
for i in range(7):  # cervi
    p = rnd.choice([q for q, b in BIOMA.items() if b in ("prato", "foresta") and abs(q[0] - cx) > 8])
    gx, gy = iso(p[0] + 0.5, p[1] + 0.5, H[p]); k = SS
    dr.rectangle([gx - 5 * k, gy - 8 * k, gx + 5 * k, gy - 4 * k], fill=(150, 98, 56))
    dr.rectangle([gx + 4 * k, gy - 12 * k, gx + 7 * k, gy - 7 * k], fill=(150, 98, 56))
    for lx in (-4, 3): dr.line([(gx + lx * k, gy - 4 * k), (gx + lx * k, gy)], fill=(110, 70, 40), width=SS)

# leggera luce di tramonto
img = img.resize((W // SS, HH // SS), Image.LANCZOS)
bbox = img.getbbox()
img.save(sys.argv[1])
print("ok", img.size, "villaggio", (cx, cy), "case", len(case), "campi", len(campi))
