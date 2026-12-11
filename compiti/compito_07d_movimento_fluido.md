# Compito 7d – Movimento fluido di persone (e in futuro animali)

## Il problema (Carmelo 11/12)
La simulazione muove una persona di **una casella per tick** (1 tick = 10 minuti di gioco; a 1x un tick al secondo
reale). Il disegno mette la persona direttamente sulla casella nuova, quindi la si vede **saltare** da una casella
all'altra. Carmelo vuole un movimento continuo. Chi accelera il tempo vede semplicemente le persone muoversi più in
fretta.

## Regola (la simulazione NON cambia)
Il movimento fluido è **solo disegno**: `progetto/sim/` resta a caselle e a tick, deterministico e headless. Il
renderer ricorda per ogni persona da dove parte e dove arriva, e disegna la posizione intermedia.

## Parti (una alla volta, ognuna verificata prima della successiva)
1. **Blocco riusabile** `progetto/render/smooth_motion.gd` (`class_name SmoothMotion`, RefCounted, niente nodi):
   array impacchettati indicizzati per id con posizione di partenza, posizione di arrivo (in coordinate mondo
   isometriche, **altezza della casella compresa**, così salite e discese sono morbide), avanzamento 0..1 e
   direzione (per gli sprite futuri: N/E/S/O). Funzioni: `set_target(id, world_pos)`, `advance(delta, seconds_per_tick)`,
   `position_of(id)`, `facing_of(id)`, `snap(id, world_pos)`. Lo useranno anche gli animali: niente riferimenti a
   `LifeSystem` dentro.
2. **Tempi.** Quando la simulazione fa un tick, ogni persona che ha cambiato casella riparte dalla posizione
   **disegnata in quel momento** (non dalla vecchia casella) verso la nuova, con durata = un tick reale
   (`1.0 / speed` secondi: leggi la variabile pubblica `speed` del runner, che esiste già; **non** modificare
   `simulation_runner.gd`, lo sta cambiando un altro compito in parallelo).
   - **Pausa:** si ferma dov'è e riparte da lì; niente salti all'indietro.
   - **Velocità alte (più tick per fotogramma):** la persona va dritta verso l'ultima casella in un fotogramma o
     due; nessun effetto strano. Se la distanza è più di 2 caselle (nascita, potere, teletrasporto, caricamento di
     un salvataggio, nuovo mondo) → `snap`, nessuna scivolata attraverso le case.
   - **Persone «dentro»** (dal compito 7c, `indoors`): spariscono arrivate alla porta e ricompaiono sulla porta.
3. **Collegamenti.** `render/people_renderer.gd` usa `SmoothMotion` per disegnare persone, selezione ed effetti dei
   poteri; l'ordine di profondità (`render/depth_order.gd`) usa la posizione disegnata; il tocco per selezionare
   (`ui/tap_target.gd` o dove si trova) prende la persona dove si vede, non nella casella di arrivo; «Segui» muove
   la camera in modo morbido insieme alla persona (`render/camera_controller.gd`).
4. **Piccolo dondolio di cammino** (facoltativo, se semplice): mentre si muove, la figura sale/scende di 1-2 px
   reali a ritmo di passo; ferma quando è ferma. Niente se è un costo in prestazioni.

## File
Modificabili: "progetto/render/", "progetto/ui/", "progetto/scenes/main.gd", "progetto/tests/", "docs/screenshots/".
NON toccare: `progetto/sim/`, `progetto/game/simulation_runner.gd`, `progetto/bench/` (li cambia un altro compito
in parallelo: S1a), `progetto/project.godot` (se l'editor lo riscrive:
`git show HEAD:progetto/project.godot > progetto/project.godot`), `strumenti/`, `COPYRIGHT.md`.

## Vincoli
Nessun nodo per persona; nessuna allocazione per persona a ogni fotogramma (array riusati). A 100x con il villaggio
dopo 30 anni il tempo del disegno persone non deve superare 1 ms per fotogramma in più rispetto a prima (misura e
scrivi i numeri). Renderer Compatibility. SPDX AGPL-3.0-or-later; `nice` e `timeout`; niente commit.
**Codice entro il passo 20, rapporto con `fine` entro il passo 100.** Dopo 2 tentativi falliti su una parte:
fermati, scrivi cosa hai visto, passa alla successiva.

## Criteri di accettazione
- Tutti i test passano + `tests/test_smooth_motion.gd`: a metà tick la posizione è a metà strada; in pausa non si
  muove; a 1000x arriva entro 2 fotogrammi; distanza > 2 caselle = salto immediato; la direzione è giusta nei 4 versi;
  salita di altezza interpolata.
- `godot --path progetto -s res://tests/check_power_click.gd` passa ancora (il clic sulla persona in movimento).
- Prova visiva: 6 fotogrammi consecutivi a 1x (intervallo 1/6 s) di una persona che cammina, messi in fila in
  `docs/screenshots/movimento_fluido_1280x720.png`, più una foto a 480×320. Nel rapporto: numeri di prestazione
  prima/dopo e cosa non hai potuto provare.
