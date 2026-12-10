# Compito 2 – Banco di prova delle prestazioni (headless)

## Obiettivo
Misurare quanto regge GDScript su questo PC PRIMA di scrivere le persone vere: tempo per tick, velocità massima,
RAM per abitante, tempo di salvataggio e caricamento, con popolazioni crescenti. Il risultato è un file CSV.
Le persone ancora non esistono: si usa un **carico sintetico** che imita il lavoro futuro (bisogni, decisione a
punteggio, movimento). Non è il gioco: è un metro.

## Informazioni tecniche
- Il nucleo esiste già: `sim/world.gd` (World), `sim/core/*` (WorldClock: 1 tick = 10 minuti di gioco, 144 tick al
  giorno), `sim/core/sim_system.gd` (SimSystem). Leggili prima di iniziare. I test si lanciano con
  `timeout 300 nice $GODOT --headless --path . -s res://tests/run_tests.gd`.
- Definizione di velocità: **1x = 1 tick al secondo reale**. Quindi 1000x richiede 1000 tick al secondo = 1 ms per tick.
- Usa sempre `timeout` sui comandi Godot (un errore di parse lascia Godot appeso).

## File da creare (solo questi)
1. `bench/synthetic_population.gd` – `class_name SyntheticPopulation extends SimSystem` (system_name "synthetic_population").
   Dati in tabelle compatte, UNA voce per abitante (niente oggetto per abitante):
   `pos_x, pos_y, target_x, target_y, action` (PackedInt32Array), `hunger, energy, social` (PackedFloat32Array),
   `age_ticks` (PackedInt32Array). Mappa 128×128. 64 «punti risorsa» fissi di 3 tipi (cibo, riposo, piazza) generati
   col flusso casuale `rng.stream("synthetic_population")` del mondo.
   - `func populate(world: World, count: int) -> void`: crea `count` abitanti in posizioni casuali (stesso flusso).
   - `tick()`: per OGNI abitante: bisogni che calano (valori diversi per bisogno), `age_ticks += 1`, e se ha un
     obiettivo fa UN passo di una casella verso di esso (prima x poi y). **Decisione scaglionata**: solo gli abitanti
     con `(indice + tick) % 6 == 0` decidono (una volta ogni ora di gioco): calcolano il punteggio di 4 azioni
     (mangiare, dormire, socializzare, vagare) con curve di risposta (es. `1 - x*x`, logistica con `exp`), cercano il
     punto risorsa più vicino del tipo giusto (scansione dei 64 punti, distanza di Manhattan), penalizzano la distanza,
     scelgono il punteggio più alto e impostano l'obiettivo. Arrivati sul punto, il bisogno relativo risale.
     «Vagare» sceglie una casella casuale vicina.
   - `to_dict()` / `from_dict()` completi (tutti gli array e i punti risorsa).
2. `bench/pathfinding_bench.gd` – `class_name PathfindingBench extends RefCounted`: crea un `AStarGrid2D` 128×128
   con il 20% di caselle bloccate (seme fisso, `RandomNumberGenerator` locale con seme), poi
   `func measure(paths: int) -> Dictionary` calcola `paths` percorsi tra punti casuali liberi e restituisce
   `{"paths": n, "ms_total": x, "ms_per_path": y, "found": k}`.
3. `bench/run_bench.gd` – `extends SceneTree`, lanciato con
   `$GODOT --headless --path . -s res://bench/run_bench.gd -- --out=PERCORSO.csv [--quick]`.
   Per ogni scenario di popolazione **100, 250, 500, 1000, 2500, 5000, 10000, 20000** (con `--quick`: solo 100 e 1000):
   - mondo nuovo con seme 12345, SyntheticPopulation popolata;
   - RAM: memoria residente del processo letta da `/proc/self/status` (riga `VmRSS`, in KB) prima e dopo la
     popolazione, e `Performance.get_monitor(Performance.MEMORY_STATIC)`;
   - 50 tick di riscaldamento, poi misura di ogni tick con `Time.get_ticks_usec()` per 1440 tick (10 giorni di gioco)
     **oppure** finché sono passati 20 secondi reali (quello che arriva prima);
   - salvataggio: `world.to_dict()` → `var_to_bytes()` → scrittura su file temporaneo accanto al CSV; tempo e
     dimensione del file. Caricamento: lettura → `bytes_to_var()` → `World.from_dict()` con un SyntheticPopulation
     nuovo; tempo. Verifica: `state_hash()` del mondo ricaricato == quello originale (colonna `reload_ok`).
     Cancella il file temporaneo alla fine.
   Colonne del CSV (una riga per scenario, separatore virgola, punto decimale):
   `agents,ticks_measured,ms_tick_mean,ms_tick_p50,ms_tick_p95,ms_tick_max,ticks_per_sec,max_speed_x,`
   `rss_before_kb,rss_after_kb,kb_per_agent,mem_static_kb,save_ms,save_kb,load_ms,reload_ok`
   (`max_speed_x` = ticks_per_sec, perché 1x = 1 tick/s).
   In fondo, una misura di percorso: `PathfindingBench.measure(1000)` → righe extra in un secondo file
   `PERCORSO_percorsi.csv` (colonne `paths,ms_total,ms_per_path,found`).
   Stampa anche a schermo un riepilogo leggibile e, all'inizio, le informazioni della macchina
   (`OS.get_processor_name()`, `OS.get_processor_count()`, `Engine.get_version_info()`, `OS.get_name()`), scritte
   anche come righe di commento `# ...` in cima al CSV.
4. `tests/test_synthetic_population.gd`: stesso seme e stessi tick → stesso `state_hash()`; dopo 144 tick con 50
   abitanti almeno un abitante ha cambiato posizione; tutti restano dentro la mappa 0..127; to_dict/from_dict a metà
   e prosecuzione = stesso hash del mondo mai interrotto; i bisogni restano tra 0 e 1.

## Vincoli
- Scrivi SOLO in `bench/` e `tests/`. Non toccare `sim/` (se pensi che il nucleo abbia un difetto, scrivilo nel
  rapporto senza correggerlo), né `project.godot`, né i test esistenti.
- Ogni file nuovo inizia con `# SPDX-License-Identifier: AGPL-3.0-or-later`.
- In `bench/synthetic_population.gd` niente `Time`, `OS`, `randi()/randf()` globali: solo il flusso del mondo.
  In `run_bench.gd` `Time` e `OS` sono permessi (servono per misurare).
- Per provarlo usa `--quick` e un percorso in `/tmp/animundi_bench/` (crealo). NON lanciare lo scenario completo:
  lo esegue il direttore.
- Niente ottimizzazioni premature che rendono il codice illeggibile; però usa le tabelle Packed e niente oggetti per
  abitante.

## Risultato atteso e prove
1. `timeout 300 nice $GODOT --headless --path . -s res://tests/run_tests.gd 2>&1 | tail -15` → `RISULTATO: N passati, 0 falliti`
   (i 30 vecchi + i nuovi), nessun ERROR/WARNING.
2. `mkdir -p /tmp/animundi_bench && timeout 300 nice $GODOT --headless --path . -s res://bench/run_bench.gd -- --out=/tmp/animundi_bench/quick.csv --quick`
   → codice di uscita 0, CSV con 2 righe di dati, `reload_ok` vero in entrambe, file dei percorsi presente.
3. Nel rapporto: l'output vero di entrambi i comandi e il contenuto dei due CSV.

## Criteri di accettazione
- Test tutti verdi, test nuovi che controllano davvero.
- `grep -nE "randi\(|randf\(|randomize\(|Time\.|OS\." bench/synthetic_population.gd` vuoto.
- Il carico sintetico fa davvero il lavoro descritto (lo leggo riga per riga).
