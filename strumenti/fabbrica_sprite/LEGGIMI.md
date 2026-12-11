# Fabbrica degli sprite · Sprite factory
Trasforma modelli 3D (anche di terzi, solo con licenza compatibile) in fogli di sprite isometrici con lo stile di
Animundi. · Turns 3D models into isometric sprite sheets in Animundi's style.

```bash
# Animali e persone animate (un fotogramma per direzione e per istante)
blender -b --factory-startup --disable-autoexec MODEL.blend --python rendi_animale.py -- --out OUT --name sheep --dirs 8
blender -b --factory-startup --disable-autoexec --python rendi_animale.py -- \
    --model character-male-a.glb --out OUT --name uomo --colori texture --hide Icosphere \
    --anims '{"idle":["idle",4,true],"walk":["walk",8,true]}' --dirs 8 --size 64
# Oggetti fermi (alberi, rocce, arredi): 1 o più modelli, 1 o più direzioni
blender -b --factory-startup --disable-autoexec --python rendi_oggetto.py -- \
    --out OUT --name albero_latifoglia --dirs 4 --size 128 "…/tree_default.glb"
# Case montate dai pezzi modulari del Fantasy Town Kit
blender -b --factory-startup --disable-autoexec --python componi_casa.py -- \
    --out OUT --name casa_legno --tipo legno --dirs 4 --size 192   # oppure --tipo pietra
# Foglio unico + JSON (fotogrammi, ancora dei piedi, scala)
python3 monta_atlante.py OUT USCITA [--scale 0.5] [--source "autore e licenza"]
# Guardare un PNG da terminale (sagoma e colori) e misurare un modello
python3 anteprima_png.py IMMAGINE.png --cols 44 --colors 8
blender -b --factory-startup --disable-autoexec --python ispeziona_modelli.py -- FILE.glb …
blender -b --factory-startup --disable-autoexec --python ispeziona_materiali.py -- FILE.glb
```
- Camera ortogonale 2:1 come il gioco, luce fissa, contorno; impostazioni in un posto solo (`stile_animundi.py`), così
  animali, oggetti, case e persone escono con lo stesso stile. Le direzioni si ottengono girando l'oggetto, non la
  camera (la luce resta ferma rispetto a chi guarda). · One place for the style: `stile_animundi.py`.
- Fogli ≤ 4096 px (limite del driver del Raspberry Pi 4). · Sheets ≤ 4096 px (Raspberry Pi 4 driver limit).
- `--disable-autoexec`: gli script dentro i file .blend scaricati non vengono eseguiti.
- **Quale `--colori` per quale pacchetto** (verificato sui pixel, non a occhio):
  | Pacchetto | `--colori` | Perché |
  |---|---|---|
  | Quaternius (pecora) | `material` (predefinito) | i colori sono già lineari nei materiali del .blend |
  | Kenney Nature Kit | `srgb` | niente texture, i numeri del `.mtl` vanno letti come sRGB (con `material` uscivano slavati) |
  | Kenney Fantasy Town Kit, Mini Characters | `texture` (o `auto`) | i colori stanno nella tavolozza `colormap.png`: con `material` uscirebbero grigi |
  Le due facce visibili degli edifici escono a ~0,35× del colore della tavolozza: è la luce di studio, la stessa
  della pecora.
- `rendi_oggetto.py` e `componi_casa.py` stampano `MISURA` con `modulo_px` (pixel di foglio di una casella) e
  `scale` = 48 / `modulo_px`, cioè la scala da usare nel gioco perché l'oggetto occupi la misura che gli spetta
  (una casella per la casa piccola, due per la grande). La scala finisce nel JSON prodotto da `monta_atlante.py`.
- `componi_casa.py` misura i bounding box dei pezzi (muro = lastra 0,1 × 1 × 1 con lo zoccolo sul lato +x, tetto
  `roof-gable` 1,1 × 1,07 × 0,571 col colmo lungo x, comignolo `chimney-base` + `chimney-top`) e li posa da lì.
- Persone: le Mini Characters contengono una mesh `Icosphere` (ombra/segnaposto) da togliere con `--hide Icosphere`,
  altrimenti l'inquadratura è sbagliata. Azioni utili: `idle` (ferma), `walk` (cammina), più `sprint`, `sit`, `die`,
  `pick-up`, `crouch`, `jump`, `emote-yes/no`, `attack-*`, `holding-*`, `wheelchair-*`.

## Sorgenti · Sources
| Cartella | Autore | Licenza | Link |
|---|---|---|---|
| `sorgenti/quaternius_farm_animals/` (Cow, Horse, Llama, Pig, Pug, Sheep, Zebra + Preview.gif) | Quaternius | CC0 1.0 (scritta sulla pagina ufficiale, letta l'11/12/2026) | https://quaternius.itch.io/lowpoly-animated-animals |
| `sorgenti/kenney/kenney_fantasy-town-kit/` (muri, tetti, comignoli, strade, fontane modulari + `Models/Textures/variation-a.png`) | Kenney | CC0 1.0 (`License.txt` del pacchetto) | https://kenney.nl/assets/fantasy-town-kit |
| `sorgenti/kenney/kenney_nature-kit/` (alberi, rocce, piante, cespugli) | Kenney | CC0 1.0 (`License.txt` del pacchetto) | https://kenney.nl/assets/nature-kit |
| `sorgenti/kenney/kenney_mini-characters/` (persone animate, 32 animazioni) | Kenney | CC0 1.0 (`License.txt` del pacchetto) | https://kenney.nl/assets/mini-characters-1 |
Zip originali scaricati l'11/12/2026, tenuti accanto alle cartelle estratte.

Zip Quaternius originale, sha256 `b4bc5f209368cafc21962934e7d676cf1cfb1f746a363086cd9f45c4385db70e`.

## Prove · Prototypes
`progetto/prototipi/sprite/` (pecora) e `progetto/prototipi/sprite_kenney/` (case, alberi, persone e le foto
«prima/dopo»): `prova_kenney.gd` è lo script che apre la scena del gioco, mette il mondo in pausa e sovrappone gli
sprite nuovi in un `Node2D` ordinato per profondità.
```bash
godot --path progetto -s res://prototipi/sprite_kenney/prova_kenney.gd -- \
    --days=12 --size=1280x720 --scala-case=1.0 --prima=PRIMA.png --dopo=DOPO.png
```
