# Compito 7a – Prova grafica: casa, albero e persona Kenney nello stile di Animundi

## Obiettivo
Carmelo vuole un gioco bello ma leggero, usando materiale già pronto con licenza commerciale. Abbiamo scaricato 3
pacchetti **CC0 di Kenney** (licenza in `License.txt` di ogni pacchetto, registrati in `COPYRIGHT.md`). Questa è una
**PROVA**: si producono pochi sprite e una foto di confronto. NON si cambia ancora il gioco vero (`render/`,
`scenes/`, `sim/` non si toccano).

## Materiale (già estratto)
`strumenti/fabbrica_sprite/sorgenti/kenney/`:
- `kenney_fantasy-town-kit/Models/GLB format/`: pezzi MODULARI di case medievali (`wall*.glb`, `wall-wood*.glb`,
  `wall-door.glb`, `wall-window-*.glb`, `roof*.glb`, `chimney*.glb`, `fence*.glb`, `cart.glb`, `lantern.glb`…) e
  `Textures/` (tavolozza colori). Una casa va **montata** da pezzi (4 muri + porta + finestre + tetto).
- `kenney_nature-kit/Models/GLTF format/` (alberi `tree_*`, rocce `rock_*`, piante…). Nel pacchetto ci sono anche
  immagini già pronte in `Isometric/` (4 direzioni, 512×512): **non usarle nel gioco** (angolo e luce diversi dai
  nostri), al massimo come confronto.
- `kenney_mini-characters/Models/GLB format/`: `character-male-a…g.glb`, `character-female-a…f.glb`,
  `character-worker.glb` (persone animate; controlla quali animazioni contengono e stampale nel rapporto).
- La fabbrica esistente: `strumenti/fabbrica_sprite/rendi_animale.py` (Blender, camera ortogonale 2:1 come il gioco,
  motore Workbench, luce fissa, contorno) e `monta_atlante.py`. Leggi `LEGGIMI.md`. Esempio di uscita accettata:
  `progetto/prototipi/sprite/sheep.png/.json` + `animal_sprite_layer.gd` + `prova_sprite.gd`.
- Blender: `blender` (nel PATH). Usa SEMPRE `-b --factory-startup --disable-autoexec`.

## Cosa fare
1. **Fabbrica, oggetti fermi:** `strumenti/fabbrica_sprite/rendi_oggetto.py` (stessa camera, luce e stile di
   `rendi_animale.py`, riusa le sue impostazioni senza copiarle se possibile): importa uno o più `.glb/.gltf`, li
   rende in 1 o 4 direzioni, PNG trasparente. **I colori Kenney stanno in una texture** (tavolozza): con
   `color_type = MATERIAL` uscirebbero grigi → usa `TEXTURE` (o il colore giusto) e verifica nel rapporto che i
   colori siano quelli del pacchetto.
2. **Casa montata:** `strumenti/fabbrica_sprite/componi_casa.py` (o funzione in `rendi_oggetto.py`) che monta in
   Blender **2 case diverse** da pezzi del Fantasy Town Kit: una piccola in legno (1×1 modulo, tetto a capanna,
   porta, una finestra, comignolo) e una in pietra/intonaco più grande (2×1). Misura le dimensioni dei pezzi
   leggendo i loro bounding box, non a occhio. Le case devono occupare **circa una casella** del gioco (la piccola) e
   due (la grande), alla scala delle case attuali.
3. **Albero:** 2-3 alberi del Nature Kit adatti al nostro bosco (un pino, una latifoglia, un albero d'autunno).
4. **Persona:** con `rendi_animale.py` (adattato, senza rompere la pecora: rilancia la pecora e controlla che il
   foglio esca uguale) un uomo e una donna di Mini Characters, 8 direzioni, animazioni «ferma» e «cammina» (i nomi
   dentro i .glb possono essere diversi: mappali). Dimensione: la persona alta come le figurine di oggi.
5. **Foto di confronto** (script in `progetto/prototipi/sprite_kenney/`, NON nel gioco): la scena del villaggio del
   gioco (`--days=12`, seme 12345, zoom d'apertura, 1280×720 e 480×320) con **sopra** gli sprite nuovi messi su
   alcune case, alberi e persone esistenti, in ordine di profondità corretto (più in basso sullo schermo = davanti).
   Due foto: «prima» (gioco attuale) e «dopo» (con gli sprite Kenney), stessa inquadratura. Salvale anche in
   `docs/prototipi/kenney_prima_dopo_1280.png` (prima e dopo affiancati) e `..._480.png`.
6. **Misure:** dimensione dei fogli PNG (KB e pixel, ≤ 4096 px), memoria video in più, FPS della foto prima/dopo.

## Dove scrivere
"strumenti/fabbrica_sprite/" (script nuovi, adattamenti, LEGGIMI.md aggiornato con le nuove sorgenti),
"progetto/prototipi/sprite_kenney/" (fogli prodotti, `.json`, scena di prova), "docs/prototipi/" (foto).
NON toccare: `progetto/sim/`, `progetto/render/`, `progetto/scenes/`, `progetto/ui/`, `progetto/project.godot`,
`sorgenti/` (i pacchetti originali), `COPYRIGHT.md`.

## Vincoli
SPDX AGPL-3.0-or-later negli script nostri; nessun file di terzi nuovo oltre ai 3 pacchetti già registrati.
Comandi con `timeout` e `nice`; un solo Blender alla volta. Finestre di Godot solo per le foto. Non fare commit.
**Prime prove di Blender entro il passo 15, codice entro il passo 35, rapporto con `fine` entro il passo 110.**
Se un punto non riesce dopo 2 tentativi, fermati su quel punto, scrivi cosa hai visto e passa al successivo.

## Criteri di accettazione (li controlla il direttore guardando le foto)
- Case, alberi e persone con i **colori veri** del pacchetto, contorno e luce come la pecora, scala giusta.
- Foto prima/dopo alla stessa inquadratura, ordine di profondità giusto.
- La pecora rifatta esce uguale (stesso foglio o differenza spiegata).
- Gioco e test intatti: `run_tests.gd` 245/245.
- Rapporto onesto: animazioni trovate, cosa non riuscito, misure.
