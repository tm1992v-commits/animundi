# Compito 3c – Tocco e schermi di ogni misura

## Obiettivo
Animundi deve funzionare **col dito** (Raspberry con schermo touch, telefono) e su **schermi da 480×320 (3,5 pollici)
fino a 1920×1080**, oltre che con mouse e tastiera. Nessuna funzione deve richiedere la tastiera.

## Leggi prima
`../CLAUDE.md` (regole «Tocco e schermi diversi» e «a blocchi»), `render/camera_controller.gd`, `ui/hud.gd`,
`scenes/main.gd`, `game/simulation_runner.gd`, `tests/test_render.gd`. Foto attuale a 1280×720:
`../esempi/godot_3b_giorno.png` (descrizione: pannello in alto a sinistra con data, velocità e 5 pulsanti; in alto a
destra seme e «Nuovo mondo»; in basso a destra la casella sotto il mouse).

## Cosa fare
1. **Gesti** – nuovo file `ui/touch_gestures.gd`, `class_name TouchGestures extends RefCounted`, logica PURA e
   testabile (riceve eventi, restituisce risultati; non tocca nodi):
   - un dito che trascina → spostamento (pan) in pixel;
   - due dita → zoom (rapporto tra la distanza delle dita ora e prima) attorno al punto medio, più pan del punto medio;
   - tocco breve (meno di 300 ms e meno di 12 pixel·scala UI di movimento) → «tocco» in un punto (selezione);
   - quando le dita passano da 2 a 1 non deve esserci un salto di pan; un trascinamento non deve mai produrre anche un tocco.
   La camera usa TouchGestures per gli eventi `InputEventScreenTouch`/`InputEventScreenDrag`.
   **Niente doppie azioni**: Godot di serie emula il mouse dal tocco; scegli e spiega nel rapporto come eviti che uno
   stesso dito sposti la mappa due volte o selezioni due volte (es. ignorare gli eventi mouse emulati, oppure gestire
   tutto via tocco con `emulate_mouse_from_touch` attivo solo per i pulsanti). Il mouse resta: trascinamento col
   sinistro (se il movimento supera la soglia del tocco) o destro/centrale, rotella per lo zoom, clic = selezione.
2. **Selezione**: tocco/clic su una casella → pannello informativo (coordinate, bioma, altezza) con pulsante «×» per
   chiuderlo. Sostituisce l'etichetta fissa «casella sotto il mouse» in basso a destra (col mouse il passaggio sopra
   può restare come anteprima su schermi grandi).
3. **Interfaccia adattabile** in `ui/hud.gd` (puoi dividerlo in più file in `ui/` se diventa lungo):
   - `ui_scale` calcolato dal lato corto della finestra (es. 320 px → 1.0, 720 → 1.25, 1080 → 1.6; formula con
     costanti con nome), applicato a font, margini e pulsanti; pulsanti alti almeno **40 px ×  ui_scale** (dito).
   - **Modalità compatta** quando la larghezza è < 800 px: una sola barra in alto con data corta («A1 · Pri · g3 · 06:40»),
     un pulsante Pausa/Play e UN pulsante velocità che cicla 1x→10x→100x→1000x; un pulsante «☰» apre un menu con
     «Nuovo mondo», il seme e gli FPS. Modalità normale come ora sopra gli 800 px.
   - Si ricalcola quando la finestra cambia misura (`get_viewport().size_changed`).
   - Nessun pannello deve uscire dallo schermo a 480×320.
4. **Camera**: all'avvio e al «Nuovo mondo» mostra tutta la terraferma con un margine, a qualunque misura di
   finestra; zoom minimo abbastanza basso da riuscirci a 480×320, massimo invariato.
5. **Velocità iniziale**: premendo ▶️ il mondo parte a **1x** (non in pausa). Controlla perché nella modalità foto
   la prima foto mostrava «Pausa» e la seconda «1x», e rendilo coerente (in modalità foto va bene la pausa, purché
   sia sempre uguale).
6. **Modalità foto**: aggiungi `--size=LxA` (es. `--size=480x320`) che imposta la misura della finestra prima della
   foto, così il direttore fotografa le 4 misure.
7. **Progetto**: nelle impostazioni lascia lo stretch disattivato (il mondo mostra più spazio sugli schermi grandi,
   l'interfaccia scala da sola); `display/window/size/resizable=true`. Se servono impostazioni di input del tocco,
   aggiungile a `project.godot` e scrivile nel rapporto.
8. **Test** in `tests/test_touch.gd`: trascinamento di un dito = pan uguale al movimento; pinch che allontana le dita
   = zoom > 1 attorno al punto medio; tocco breve = un solo «tocco»; trascinamento lungo = nessun «tocco»; passaggio
   2→1 dita senza salto; `ui_scale` crescente col lato corto e mai sotto 1.0; modalità compatta sotto 800 px.

## Vincoli
- Scrivi solo in `ui/`, `render/camera_controller.gd`, `scenes/`, `game/simulation_runner.gd` (solo per la velocità
  iniziale), `tests/test_touch.gd`, `project.godot` (solo input/display). Non toccare `sim/`, `bench/`, `data/`,
  `render/` (tranne la camera) e i test esistenti (se uno va aggiornato perché cambia un comportamento richiesto,
  spiegalo nel rapporto).
- SPDX in ogni file nuovo; tipi statici; nessun asset esterno (le icone ☰ × ▶ ⏸ sono caratteri di testo).
- Comandi Godot con `timeout` e `nice`. Non aprire finestre (lo fa il direttore).

## Prove
1. `timeout 300 nice $GODOT --headless --path . -s res://tests/run_tests.gd 2>&1 | tail -20` → tutti passati (89 + nuovi).
2. `timeout 60 nice $GODOT --headless --path . --quit-after 120 2>&1 | grep -iE "error|warn"; echo fine` → nessuna riga.
3. Rapporto con: come eviti le doppie azioni, le formule di `ui_scale`, cosa non hai potuto verificare.
