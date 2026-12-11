# Ottimizzazioni e rifiniture · Optimizations and polish
*Creata l'11/12/2026 · Created on 11 Dec 2026. Ogni voce ha una misura prima/dopo · Every item has a before/after
measurement. [DATO]/[MEASURED] = misurato · measured; [STIMA]/[ESTIMATE] = da misurare · to be measured.*

## Prestazioni · Performance
| # | Italiano | English | Stato · Status |
|---|---|---|---|
| O1 | **Cambio di stagione senza scatti**: 4 mesh di stagione preparate in anticipo per ogni chunk e solo scambiate (compito 4d). [DATO] a 1000x scatti in 20 s: 6 (solo terreno) → 42 (con villaggio) → **10-11**; foto identica al pixel. Restano ~2-3 scatti per stagione (70-85 ms), forse lavoro della simulazione a inizio stagione: da profilare (O1c) | **Stutter-free season change**: 4 pre-built season meshes per chunk, swapped (task 4d). [MEASURED] stutters in 20 s at 1000×: 6 → 42 (with village) → **10-11**; pixel-identical. ~2-3 stutters per season remain (70-85 ms), probably simulation work at season start: to profile (O1c) | quasi fatto · mostly done |
| O2 | Avvio senza blocco: primo disegno dell'isola su più fotogrammi ([DATO] ~220 ms) | Startup without freezing: first island build spread over several frames ([MEASURED] ~220 ms) | da fare · to do |
| O3 | Modalità risparmio: FPS limitati e `low_processor_usage_mode` in pausa o con la finestra in secondo piano (Raspberry) | Power saving: capped FPS and `low_processor_usage_mode` when paused or unfocused (Raspberry) | da fare · to do |
| O4 | Persone: bisogni aggiornati solo quando decidono; movimento dettagliato solo vicino alla camera ([DATO] ~3 µs per abitante per tick) | People: needs updated only when deciding; detailed movement only near the camera ([MEASURED] ~3 µs per inhabitant per tick) | dopo le persone · after people |
| O5 | Percorsi: cache o mappe di flusso verso i luoghi comuni invece di A* per ogni viaggio ([DATO] 0,3 ms a percorso) | Paths: cache or flow fields towards common places instead of A* per trip ([MEASURED] 0.3 ms per path) | da fare · to do |
| O6 | Dettaglio grafico: niente alberi e rocce a zoom molto lontano | Graphic LOD: no trees/rocks when zoomed far out | da fare · to do |
| O7 | `state_hash()` costoso con mondi grandi: solo nei test | `state_hash()` is costly on big worlds: tests only | da controllare · to watch |
| O8 | Interfaccia: aggiornare i testi solo quando cambiano | UI: update labels only when they change | da fare · to do |
| O9 | **Benchmark grafico separato** (FPS, CPU, RAM con la finestra) | **Separate graphics benchmark** (FPS, CPU, RAM with a window) | da fare · to do |
| O11 | Animali: aggiornare solo quelli sullo schermo e scrivere tutti i dati della MultiMesh in un colpo (`buffer`). [DATO] 3000 pecore = 9,9 ms per fotogramma sul PC | Animals: update only on-screen ones and write the MultiMesh `buffer` in one go. [MEASURED] 3000 sheep = 9.9 ms/frame on the PC | da fare · to do |
| O12 | Animali: cambiare fotogramma 8 volte al secondo, non a ogni fotogramma | Animals: advance animation frames at 8 Hz, not every frame | da fare · to do |
| O10 | Valori del terreno scritti due volte (JSON + codice, tenuti uguali da un test) | Terrain defaults written twice (JSON + code, kept equal by a test) | da decidere · to decide |

## Rifiniture · Polish
| # | Italiano | English | Stato · Status |
|---|---|---|---|
| R1 | Acqua animata (shader semplice) | Animated water (simple shader) | da fare · to do |
| R2 | Ombre che girano con l'ora | Shadows that follow the time of day | da fare · to do |
| R3 | Più varietà di alberi, fiori in primavera | More tree variety, spring flowers | da fare · to do |
| R4 | Coste più morbide, spiagge e scogli | Softer coasts, beaches and cliffs | da fare · to do |
| R5 | Tema grafico unico per l'interfaccia | Unified UI theme | da fare · to do |
| R6 | Autunno meno arancione uniforme | Less uniformly orange autumn | da fare · to do |
| R7 | Passaggio morbido dei colori tra stagioni | Smooth colour transition between seasons | da fare · to do |
| R8 | **Gioco in italiano e inglese** (scelta nel menu, predefinita dalla lingua del sistema) | **Game in Italian and English** (menu choice, default from system language) | in corso · in progress (4c) |
| R9 | Piante nello stile approvato (`esempi/esempio_piante.png`), disegnate nella mesh dei chunk | Plants in the approved style, drawn inside chunk meshes | in corso · in progress (4c) |

## Obiettivo Raspberry · Raspberry target
Regola fissa / Fixed rule: niente nodi per persona, pianta o albero; disegno solo di ciò che è sullo schermo; nessun
lavoro per fotogramma su ciò che non si muove; tetto di 8 ms per la simulazione. Prima prova vera su Pi 4/5 appena
c'è il villaggio. · No node per person/plant/tree; draw only what is on screen; no per-frame work for static things;
8 ms simulation cap. First real Pi 4/5 test once the village exists.
