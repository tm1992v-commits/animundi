# Compito 4a – Blocco «natura» (piante da mangiare) + accesso tra blocchi

## Obiettivo
Preparare il terreno per le persone: un blocco `nature` con piante commestibili (cespugli di bacche e alberi da
frutto) che crescono e ricrescono secondo le stagioni, e un modo pulito perché un blocco legga un altro.

## Leggi prima
`../CLAUDE.md`, `sim/world.gd`, `sim/core/*`, `sim/terrain/*`, `data/terrain.json`, `tests/test_terrain.gd`.

## Cosa fare
1. `sim/world.gd`: aggiungi `func get_system(name: String) -> SimSystem` (null se non c'è) e un test in
   `tests/test_world_systems.gd`. È l'unica modifica permessa al nucleo. **Regola di progetto** (scrivila come commento
   in testa a `sim_system.gd`, senza cambiare il codice): un blocco può LEGGERE un altro blocco e chiamarne le funzioni
   pubbliche documentate (quelle senza `_` davanti); non tocca mai i suoi array interni.
2. `data/nature.json`: densità delle piante per bioma (prato, foresta), quantità massima di cibo per pianta, ricrescita
   al giorno per stagione (primavera e estate alte, autunno media, inverno 0), cibo iniziale (es. 60% del massimo).
3. `sim/nature/nature_system.gd` – `class_name NatureSystem extends SimSystem`, `system_name = "nature"`:
   - `func generate(world: World) -> void`: legge la mappa da `world.get_system("terrain")` (deve esistere già, altrimenti
     `push_error` e niente piante); mette le piante sulle caselle adatte con `world.rng.stream("nature")` e la densità
     del JSON. Dati in tabelle: `plant_x, plant_y, plant_food` (Packed). Un indice per chunk (Dictionary chunk →
     PackedInt32Array di piante) per cercare in fretta.
   - `tick()`: una volta al giorno (`world.clock.is_new_day()`) fa ricrescere il cibo di tutte le piante secondo la
     stagione, fino al massimo. Niente lavoro negli altri tick.
   - `func find_nearest_food(x: int, y: int, max_radius: int) -> int`: indice della pianta con cibo > 0 più vicina
     (distanza di Manhattan) entro il raggio, -1 se nessuna; cerca solo nei chunk vicini, non in tutte le piante.
   - `func harvest(plant: int, amount: int) -> int`: toglie fino ad `amount` di cibo e restituisce quanto tolto.
   - `func plant_position(plant: int) -> Vector2i`, `func plant_count() -> int`, `func total_food() -> int`.
   - Comando `"nature_grow_forest"` (args x, y, radius): aggiunge piante sulle caselle di prato/foresta nel raggio che
     non ne hanno (servirà ai poteri divini); evento `"nature_changed"`.
   - `to_dict()/from_dict()`.
4. `tests/test_nature.gd`: determinismo; nessuna pianta sull'acqua, sabbia, roccia o neve; ricrescita solo al cambio di
   giorno; inverno = nessuna ricrescita, estate > autunno; `find_nearest_food` restituisce davvero la più vicina
   (confronto con una ricerca su tutte le piante in un test) e -1 se non c'è nulla nel raggio; `harvest` non va sotto
   zero; salva/ricarica identico; il comando funziona e un comando con valori sbagliati è rifiutato; aggiungere la
   natura non cambia i numeri del flusso del terreno.
5. `game/simulation_runner.gd`: dopo il terreno aggiunge e genera anche `NatureSystem` (solo queste righe).

## Vincoli
Scrivi solo in: `sim/world.gd` (solo `get_system`), commento in `sim/core/sim_system.gd`, `sim/nature/`,
`data/nature.json`, `tests/test_world_systems.gd`, `tests/test_nature.gd`, `game/simulation_runner.gd` (solo
l'aggiunta della natura). SPDX in ogni file nuovo. Tipi statici. Nessun numero magico: tutto nel JSON.
Comandi Godot con `timeout` e `nice`; se aggiungi classi nuove rigenera la cache con
`timeout 120 nice $GODOT --headless --path . --editor --quit`.

## Prove
1. Tutti i test passano (105 + nuovi), nessun ERROR/WARNING.
2. `timeout 60 nice $GODOT --headless --path . --quit-after 120 2>&1 | grep -iE "error|warn"; echo fine` → pulito.
3. Nel rapporto: numero di piante e cibo totale col seme 12345, e il tempo di `generate` e di un `find_nearest_food`
   medio (script in `/tmp/`).
