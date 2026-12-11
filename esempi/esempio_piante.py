# SPDX-License-Identifier: AGPL-3.0-or-later
# Proposta grafica delle piante commestibili di Animundi, in primo piano e nelle 4 stagioni.
# Stesso stile di esempio_stile_01.py: isometrico low-poly, tutto disegnato da codice.
import math, random, sys
from PIL import Image, ImageDraw, ImageFont

TW, TH, STEP, SS = 96, 48, 18, 2      # quadretto grande: primo piano
N = 6
STAGIONI = [
    ("Primavera / Spring", (112, 178, 82), (76, 146, 66), "fiori"),
    ("Estate / Summer", (124, 180, 76), (70, 140, 60), "bacche"),
    ("Autunno / Autumn", (168, 160, 80), (150, 110, 50), "poche"),
    ("Inverno / Winter", (226, 232, 240), (200, 210, 222), "spoglio"),
]
ALTEZZE = [[1, 1, 1, 1, 2, 2], [1, 1, 1, 2, 2, 2], [1, 1, 1, 1, 2, 2], [0, 1, 1, 1, 1, 2], [0, 0, 1, 1, 1, 1], [0, 0, 0, 1, 1, 1]]

def tinta(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)

def pannello(nome, prato, foresta, stato, seme):
    rnd = random.Random(seme)
    W, H = 520 * SS, 400 * SS
    img = Image.new("RGB", (W, H), (24, 34, 66))
    dr = ImageDraw.Draw(img)
    OX, OY = W // 2, 70 * SS
    def iso(x, y, z):
        return (OX + (x - y) * TW / 2 * SS, OY + (x + y) * TH / 2 * SS - z * STEP * SS)
    def poli(p, c):
        dr.polygon(p, fill=c)
    oggetti = []
    for s in range(2 * N - 1):
        for x in range(N):
            y = s - x
            if not (0 <= y < N):
                continue
            h = ALTEZZE[y][x]
            acqua = h == 0
            z = 0.4 if acqua else h
            top_c = (58, 128, 190) if acqua else (prato if (x + y) % 3 else foresta)
            if stato == "spoglio" and acqua:
                top_c = (90, 130, 170)
            hs = ALTEZZE[y + 1][x] if y + 1 < N else -2
            he = ALTEZZE[y][x + 1] if x + 1 < N else -2
            terra = (150, 112, 74)
            if not acqua and z > max(hs, 0.4) or y + 1 == N:
                b = max(hs, 0.4) if y + 1 < N else -1
                poli([iso(x, y + 1, z), iso(x + 1, y + 1, z), iso(x + 1, y + 1, b), iso(x, y + 1, b)], tinta(terra, 0.85))
            if not acqua and z > max(he, 0.4) or x + 1 == N:
                b = max(he, 0.4) if x + 1 < N else -1
                poli([iso(x + 1, y, z), iso(x + 1, y + 1, z), iso(x + 1, y + 1, b), iso(x + 1, y, b)], tinta(terra, 0.62))
            poli([iso(x, y, z), iso(x + 1, y, z), iso(x + 1, y + 1, z), iso(x, y + 1, z)], tinta(top_c, 0.96 + 0.08 * rnd.random()))
            if acqua:
                continue
            # piante in questa casella (stesso ordine di profondità della casella)
            if (x, y) in [(1, 1), (3, 2), (2, 4), (4, 3)]:
                cespuglio(dr, iso(x + 0.5, y + 0.5, z), stato, rnd)
            if (x, y) in [(4, 1), (2, 2)]:
                albero_frutto(dr, iso(x + 0.5, y + 0.5, z), stato, rnd)
    img = img.resize((W // SS, H // SS), Image.LANCZOS)
    d2 = ImageDraw.Draw(img)
    try:
        f = ImageFont.truetype("DejaVuSans-Bold.ttf", 20)
    except OSError:
        f = ImageFont.load_default()
    d2.text((16, 12), nome, fill=(240, 240, 240), font=f)
    return img

def cespuglio(dr, p, stato, rnd):
    gx, gy = p
    k = SS * 1.6
    dr.ellipse([gx - 6 * k, gy - 3 * k, gx + 16 * k, gy + 4 * k], fill=(50, 90, 45))           # ombra
    foglie = {"fiori": (70, 150, 70), "bacche": (52, 128, 58), "poche": (150, 120, 50), "spoglio": (120, 100, 80)}[stato]
    # tre «sfere» low-poly (ottagoni) per il cespuglio
    for (dx, dy, r) in [(-6, -7, 8), (6, -8, 8), (0, -14, 9)]:
        cx, cy = gx + dx * k, gy + dy * k
        pts = [(cx + r * k * math.cos(a), cy + r * k * 0.8 * math.sin(a)) for a in [i * math.pi / 4 for i in range(8)]]
        dr.polygon(pts, fill=foglie if stato != "spoglio" else None, outline=None if stato != "spoglio" else foglie)
        if stato != "spoglio":
            dr.polygon([pts[5], pts[6], pts[7], (cx, cy)], fill=tinta(foglie, 1.18))   # lato illuminato
            dr.polygon([pts[1], pts[2], pts[3], (cx, cy)], fill=tinta(foglie, 0.78))   # lato in ombra
    if stato == "spoglio":   # rametti
        for a in (-0.9, -0.3, 0.3, 0.9):
            dr.line([(gx, gy), (gx + 14 * k * math.sin(a), gy - 16 * k * math.cos(a))], fill=(110, 85, 60), width=int(2 * SS))
    puntini = {"fiori": ((255, 245, 250), 7), "bacche": ((214, 40, 60), 10), "poche": ((170, 40, 50), 3), "spoglio": None}[stato]
    if puntini:
        col, n = puntini
        for _ in range(n):
            bx, by = gx + rnd.uniform(-12, 12) * k, gy + rnd.uniform(-20, -3) * k
            dr.ellipse([bx - 1.8 * k, by - 1.8 * k, bx + 1.8 * k, by + 1.8 * k], fill=col)
    if stato == "spoglio":   # neve sopra
        dr.ellipse([gx - 9 * k, gy - 22 * k, gx + 9 * k, gy - 16 * k], fill=(240, 244, 250))

def albero_frutto(dr, p, stato, rnd):
    gx, gy = p
    k = SS * 1.6
    dr.ellipse([gx, gy - 3 * k, gx + 26 * k, gy + 5 * k], fill=(50, 90, 45))
    dr.rectangle([gx - 2.5 * k, gy - 16 * k, gx + 2.5 * k, gy], fill=(100, 70, 44))
    chioma = {"fiori": (90, 160, 80), "bacche": (60, 140, 60), "poche": (196, 120, 40), "spoglio": None}[stato]
    if chioma:
        cx, cy, r = gx, gy - 28 * k, 15
        pts = [(cx + r * k * math.cos(a), cy + r * k * 0.85 * math.sin(a)) for a in [i * math.pi / 3 + 0.3 for i in range(6)]]
        dr.polygon(pts, fill=chioma)
        dr.polygon([pts[3], pts[4], pts[5], (cx, cy)], fill=tinta(chioma, 1.18))
        dr.polygon([pts[0], pts[1], pts[2], (cx, cy)], fill=tinta(chioma, 0.78))
        frutti = {"fiori": ((250, 200, 220), 9), "bacche": ((236, 150, 40), 7), "poche": ((200, 90, 30), 3)}[stato]
        col, n = frutti
        for _ in range(n):
            bx, by = cx + rnd.uniform(-11, 11) * k, cy + rnd.uniform(-9, 9) * k
            dr.ellipse([bx - 2.2 * k, by - 2.2 * k, bx + 2.2 * k, by + 2.2 * k], fill=col)
    else:
        for a in (-0.8, -0.2, 0.4, 0.9):
            dr.line([(gx, gy - 14 * k), (gx + 16 * k * math.sin(a), gy - 14 * k - 18 * k * math.cos(a))], fill=(100, 70, 44), width=int(2.5 * SS))
        dr.ellipse([gx - 12 * k, gy - 36 * k, gx + 12 * k, gy - 28 * k], fill=(240, 244, 250))

pannelli = [pannello(n, p, f, s, i + 3) for i, (n, p, f, s) in enumerate(STAGIONI)]
w, h = pannelli[0].size
tot = Image.new("RGB", (w * 2, h * 2))
for i, im in enumerate(pannelli):
    tot.paste(im, ((i % 2) * w, (i // 2) * h))
tot.save(sys.argv[1])
print("ok", tot.size)
