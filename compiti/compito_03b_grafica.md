# Compito 3b – Grafica isometrica del terreno + scena da avviare con ▶️

## Obiettivo
La prima cosa che Carmelo vede premendo ▶️ in Godot: l'isola generata dal blocco terreno, disegnata in isometrico
low-poly come `../esempi/esempio_stile_01.png` (guardalo nel codice `../esempi/esempio_stile_01.py`: stessa geometria
dei quadretti, stessi colori, fianchi chiaro/scuro, alberi a triangolo con ombra, rocce). Con camera che si sposta e
zooma, orologio del mondo, pulsanti della velocità, giorno/notte e colori delle stagioni.

## Regole del progetto (leggi `../CLAUDE.md`)
- La grafica e l'interfaccia **leggono** il mondo e **non lo cambiano mai**. Unica eccezione: l'interfaccia manda
  comandi con `world.commands.push(...)` (in questo compito nessuno).
- **La grafica non usa MAI `world.rng`** (cambierebbe la simulazione). La posizione di alberi e rocce viene da una
  funzione hash pura di (x, y) (es. moltiplicazioni e xor su interi), così è sempre uguale.
- Blocchi separati: `render/` (disegno), `ui/` (pannelli), `game/` (chi fa girare il mondo), `scenes/`.
- Ogni file nuovo con `# SPDX-License-Identifier: AGPL-3.0-or-later`. Tipi statici. Nessun asset esterno: tutto
  geometria e colori da codice.
- Prima leggi: `sim/world.gd`, `sim/terrain/terrain_system.gd`, `sim/terrain/terrain_map.gd`, `sim/core/world_clock.gd`.

## Cosa fare
1. `game/simulation_runner.gd` – `class_name SimulationRunner extends Node`.
   - Crea `World` col seme (proprietà `world_seed`, predefinito 12345), aggiunge `TerrainSystem`, chiama `generate`.
   - Velocità: `speed` in {0 (pausa), 1, 10, 100, 1000}; **1x = 1 tick al secondo reale**.
   - In `_process(delta)`: accumula tick da eseguire = delta × speed; ne esegue quanti ne servono ma con un **budget di
     8 ms per fotogramma** (misurato con `Time.get_ticks_usec()`); se non bastano, scarta l'arretrato (niente
     valanga) e calcola la **velocità reale** ottenuta (media mobile) da mostrare.
   - `func new_world(seed_value: int)`: rifà tutto da capo con un nuovo seme ed emette un segnale `world_replaced`.
2. `render/iso.gd` – `class_name Iso`: funzioni statiche pure: da (x, y, altezza) a punto sullo schermo
   (quadretto 48×24 pixel, gradino di altezza 9 pixel, come l'esempio), e l'inverso approssimato da punto schermo a
   casella (serve per sapere su che casella è il mouse: prova le altezze dalla più alta alla più bassa).
3. `render/terrain_palette.gd` – `class_name TerrainPalette`: colore di ogni bioma (quelli dell'esempio), tinta dei
   fianchi (0.85 e 0.62 come l'esempio), piccola variazione per casella da hash puro, **colori per stagione**
   (primavera normale, estate un po' più gialla, autunno prato e foresta verso arancio/marrone, inverno prato e
   foresta coperti di bianco-azzurro, acqua più scura). Tutti i numeri come costanti con nome in questo file.
4. `render/terrain_renderer.gd` – `class_name TerrainRenderer extends Node2D`.
   - Un figlio `MeshInstance2D` per chunk, con un `ArrayMesh` costruito da triangoli con colori ai vertici
     (`Mesh.ARRAY_VERTEX` + `Mesh.ARRAY_COLOR`), contenente nell'ordine giusto (dal fondo verso lo spettatore, per
     `x + y` crescente dentro il chunk): per ogni casella i fianchi visibili, poi la cima, poi le decorazioni
     (alberi con ombra sulle foreste e qualche albero sui prati, rocce su roccia, riflessi sull'acqua, neve sulle cime).
     L'acqua sta piatta poco sopra il livello del mare, come nell'esempio. Fianchi esterni anche sul bordo della mappa.
   - Ordine tra i chunk: `z_index = cx + cy` (chunk più lontani disegnati prima).
   - Ogni fotogramma prende `terrain.take_dirty_chunks()` e ricostruisce SOLO quei chunk. Al cambio di stagione
     ricostruisce tutti i chunk (colori nuovi).
   - Proprietà/metodi minimi testabili: `build_chunk_arrays(chunk: int, season: int) -> Array` (gli array della mesh,
     senza toccare la scena) e `rebuilt_chunks_last_frame: int`.
5. `render/day_night.gd` – `class_name DayNight extends CanvasModulate`: colore dall'ora del `WorldClock`
   (notte blu scuro ma leggibile, alba e tramonto aranciati, giorno bianco), con passaggi morbidi; funzione statica pura
   `color_for_minute(minute_of_day: int) -> Color` testabile.
6. `render/camera_controller.gd` – `extends Camera2D`: frecce/WASD e trascinamento col tasto destro o centrale per
   spostarsi, rotella per lo zoom (limiti 0.25 – 3), parte centrata sull'isola con lo zoom che la mostra intera.
7. `ui/hud.gd` – `extends CanvasLayer`, costruito da codice (niente file di tema esterni): in alto a sinistra la data
   («Anno 1 · Primavera · giorno 3 · 06:40»: anni e giorni contati da 1 per Carmelo), velocità scelta e velocità
   reale, FPS; pulsanti Pausa, 1x, 10x, 100x, 1000x (anche tasti Spazio, 1, 2, 3, 4); a destra in basso
   «Casella (x, y) · Prato · altezza 3» per la casella sotto il mouse; pulsante «Nuovo mondo» (nuovo seme: qui è
   permesso un seme casuale con `randi()`, perché è l'interfaccia, non la simulazione) che mostra anche il seme.
8. `scenes/main.tscn` + `scenes/main.gd`: scena minima (un nodo radice con lo script) che crea da codice
   SimulationRunner, TerrainRenderer, DayNight, Camera e HUD e li collega. In `project.godot` imposta SOLO
   `run/main_scene` su questa scena e una finestra 1280×720 ridimensionabile (`display/window/...`). Sfondo del
   cielo: colore come l'esempio (`RenderingServer.set_default_clear_color`).
9. **Modalità foto** per il direttore: se tra gli argomenti dopo `--` c'è `--screenshot=PERCORSO.png`, dopo 30
   fotogrammi salva l'immagine della finestra (`get_viewport().get_texture().get_image().save_png`) e chiude. Con
   `--hour=H` imposta l'ora di partenza (spostando l'orologio PRIMA di disegnare, solo in questa modalità) e con
   `--season=S` la stagione, così si possono fotografare notte e inverno.
10. Test (`tests/test_render.gd`), headless:
    - `Iso`: andata e ritorno casella → schermo → casella per molte caselle e altezze;
    - `TerrainPalette`: colori validi per ogni bioma e stagione; inverno diverso da estate per il prato;
    - `DayNight.color_for_minute`: mezzogiorno più chiaro di mezzanotte; continuità (nessun salto grande tra minuti
      vicini);
    - `build_chunk_arrays`: vertici multipli di 3, stesso numero di colori, chunk identico chiamato due volte = stessi
      array (determinismo), e **costruire tutti i chunk non cambia `world.state_hash()`**;
    - `SimulationRunner` (aggiunto all'albero del test se serve, oppure provando la logica dei tick con una funzione
      pura): a velocità 10 con delta 1.0 avanza di 10 tick; in pausa non avanza.

## Vincoli
- Scrivi solo in `game/`, `render/`, `ui/`, `scenes/`, `tests/test_render.gd` e in `project.godot` (solo le chiavi
  indicate al punto 8). Non toccare `sim/`, `bench/`, `data/` e i test esistenti.
- Comandi Godot sempre con `timeout` e `nice`; dopo aver creato le classi: `timeout 120 nice $GODOT --headless --path . --import`.
- Non puoi vedere la finestra: NON aprire Godot con finestra. La foto la fa il direttore.

## Prove
1. `timeout 300 nice $GODOT --headless --path . -s res://tests/run_tests.gd 2>&1 | tail -20` → tutti passati
   (i 63 vecchi + i nuovi), nessun ERROR/WARNING.
2. `timeout 60 nice $GODOT --headless --path . --quit-after 120 2>&1 | grep -iE "error|warn" ; echo fine` → la scena
   principale parte e gira 120 fotogrammi senza errori di script (in headless non disegna, ma esegue tutto il codice).
3. Nel rapporto: quanti vertici ha la mesh di tutta l'isola (seme 12345) e quanto tempo serve a costruirla tutta
   (misurato in uno script in `/tmp/`).

## Criteri di accettazione
- Test verdi e significativi; la grafica non tocca `world.rng` né lo stato del mondo; colori e misure come costanti con
  nome; la foto (che farà il direttore) somiglia all'esempio.
