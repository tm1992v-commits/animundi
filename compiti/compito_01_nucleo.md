# Compito 1 – Nucleo della simulazione + esecutore di test

## Obiettivo
Creare le fondamenta di Animundi: un mondo che avanza a «tick», con orologio, numeri casuali col seme, coda dei
comandi, registro degli eventi e sistemi eseguiti in ordine fisso. Più un piccolo esecutore di test, nostro.
NIENTE grafica, niente terreno, niente persone: solo il nucleo.

## Informazioni tecniche
- Godot 4.7.2 (variabile d'ambiente `$GODOT` nei comandi). Progetto: cartella di lavoro attuale (`project.godot` esiste già, non modificarlo).
- Esegui Godot sempre con `nice` e `--headless`.
- GDScript con tipi statici ovunque (`var x: int = 0`, `func f(a: int) -> void`). Usa `class_name` per le classi.
- Tutte le classi di `sim/` estendono `RefCounted` (mai `Node`).

## File da creare (solo questi)
1. `sim/core/world_clock.gd` – `class_name WorldClock`
   - Costanti: `MINUTES_PER_TICK := 10`, `MINUTES_PER_HOUR := 60`, `HOURS_PER_DAY := 24`, `DAYS_PER_SEASON := 30`,
     `SEASONS_PER_YEAR := 4`. Ricava le altre (tick al giorno = 144, giorni all'anno = 120).
   - `var tick: int = 0`; `func advance() -> void` (tick += 1).
   - Getter calcolati dal solo `tick`: `minute_of_day()`, `hour()`, `day_of_season()` (0-29), `season()` (0-3: 0 primavera,
     1 estate, 2 autunno, 3 inverno), `day_of_year()`, `year()` (anno 0 = primo), `total_days()`.
   - `func is_new_day() -> bool` (vero quando il tick è il primo di un giorno), `is_new_season()`, `is_new_year()`.
   - `func season_name() -> String` ("Primavera", "Estate", "Autunno", "Inverno").
   - `func to_dict() -> Dictionary` / `func from_dict(d: Dictionary) -> void`.
2. `sim/core/world_rng.gd` – `class_name WorldRng`
   - Basato su `RandomNumberGenerator` di Godot. `func _init(world_seed: int)`.
   - Flussi separati per sistema: `func stream(name: String) -> RandomNumberGenerator` restituisce (creandolo la prima
     volta) un generatore il cui seme è derivato in modo deterministico da `world_seed` e da `name` (es. `hash()` di
     una stringa combinata: deve dare lo stesso risultato a ogni esecuzione). Così aggiungere un sistema nuovo non
     cambia i numeri degli altri.
   - `func to_dict() -> Dictionary` / `func from_dict(d: Dictionary) -> void`: salvano/ripristinano seme e lo `state`
     di ogni flusso (dopo il ripristino i numeri successivi devono essere identici).
3. `sim/core/command_queue.gd` – `class_name CommandQueue`
   - Un comando è un `Dictionary` con `type: String`, `args: Dictionary`, `issued_tick: int`, `id: int` (progressivo).
   - `func push(type: String, args: Dictionary, current_tick: int) -> int` restituisce l'id.
   - `func take_all() -> Array[Dictionary]` restituisce i comandi in ordine di arrivo e svuota la coda.
   - `func size() -> int`. `to_dict()` / `from_dict()`.
4. `sim/core/event_log.gd` – `class_name EventLog`
   - Un evento: `Dictionary` con `id: int`, `tick: int`, `type: String`, `subject: int` (-1 se nessuno), `data: Dictionary`.
   - `func add(tick: int, type: String, subject: int, data: Dictionary) -> int` (restituisce id).
   - `func count() -> int`, `func get_event(id: int) -> Dictionary`, `func by_subject(subject: int) -> Array[Dictionary]`
     (usa un indice `Dictionary` subject → Array di id, non una scansione), `func since_tick(tick: int) -> Array[Dictionary]`.
   - `to_dict()` / `from_dict()`.
5. `sim/core/sim_system.gd` – `class_name SimSystem`
   - Base dei sistemi: `var system_name: String`; `func tick(world: World) -> void` (vuota);
     `func apply_command(world: World, cmd: Dictionary) -> bool` (restituisce false = comando non suo);
     `func to_dict() -> Dictionary` / `func from_dict(d: Dictionary) -> void` (vuoti).
6. `sim/world.gd` – `class_name World`
   - Contiene `clock: WorldClock`, `rng: WorldRng`, `commands: CommandQueue`, `events: EventLog`,
     `systems: Array[SimSystem]`, `world_seed: int`.
   - `func _init(seed_value: int)`. `func add_system(s: SimSystem) -> void` (l'ordine di aggiunta = ordine di esecuzione).
   - `func step() -> void`: 1) prende tutti i comandi e li offre ai sistemi in ordine finché uno risponde true; se nessuno
     lo accetta, registra un evento `"command_rejected"`; se accettato, evento `"command_applied"` con `data.command_id`;
     2) chiama `tick()` di ogni sistema in ordine; 3) `clock.advance()`.
   - `func run(ticks: int) -> void`.
   - `func state_hash() -> int`: impronta deterministica dello stato (tick, stato dei generatori, numero e contenuto
     degli eventi, `to_dict()` dei sistemi). Serve a confrontare due mondi.
   - `func to_dict() -> Dictionary` / `static func from_dict(d: Dictionary, systems: Array[SimSystem]) -> World`.
7. `tests/test_case.gd` – `class_name TestCase` (estende RefCounted): `assert_eq(a, b, msg)`, `assert_true(c, msg)`,
   `assert_false`, che registrano i fallimenti in un array `failures: Array[String]`.
8. `tests/run_tests.gd` – script `extends SceneTree` lanciato con
   `$GODOT --headless --path . -s res://tests/run_tests.gd`:
   trova tutti i file `res://tests/test_*.gd`, istanzia ognuno (estendono TestCase), chiama ogni metodo che inizia per
   `test_`, stampa `PASS nome` / `FAIL nome: motivo`, alla fine `RISULTATO: N passati, M falliti` e chiude con
   `quit(0)` se tutto ok, `quit(1)` altrimenti.
9. Test (`tests/test_world_clock.gd`, `tests/test_world_rng.gd`, `tests/test_command_queue.gd`, `tests/test_event_log.gd`,
   `tests/test_world.gd`). Minimo richiesto:
   - Orologio: tick 0 = anno 0, primavera, giorno 0, ore 0; dopo 144 tick è il giorno 1 e `is_new_day()` vero;
     dopo 144*30 tick è estate; dopo 144*120 tick è l'anno 1 e primavera; to_dict/from_dict conserva tutto.
   - Rng: due WorldRng con lo stesso seme danno la stessa sequenza (100 numeri) sullo stesso flusso; flussi con nomi
     diversi danno sequenze diverse; creare il flusso "b" non cambia i numeri del flusso "a"; ripristino da to_dict
     continua la stessa sequenza.
   - Coda: ordine di arrivo, id progressivi, `take_all` svuota.
   - Eventi: `by_subject` corretto, `since_tick` corretto, to_dict/from_dict.
   - World: con un sistema di prova definito NEL file di test (es. un contatore che a ogni tick usa il proprio flusso
     casuale e ogni tanto aggiunge un evento, e accetta il comando `"add"`), due mondi con lo stesso seme e gli stessi
     comandi dopo 10.000 tick hanno lo stesso `state_hash()`; con seme diverso hash diverso; un comando sconosciuto
     produce `"command_rejected"`; salvare con to_dict a metà (5.000 tick), ricaricare con from_dict e proseguire
     fino a 10.000 dà lo stesso hash del mondo mai interrotto.

## Vincoli
- Scrivi SOLO dentro `sim/` e `tests/`. Non toccare `project.godot` né `icon.svg`.
- Vietato `randi()`, `randf()`, `randomize()` globali e qualsiasi uso di `Time`/`OS` dentro `sim/`.
- Niente librerie esterne, niente plugin (non usare GUT o simili: l'esecutore è nostro).
- Niente codice morto, niente stampe di debug in `sim/`.
- Prima di eseguire i test la prima volta, esegui `$GODOT --headless --path . --import` così Godot registra le `class_name`.

## Approccio consigliato
Classi piccole e separate come sopra; le dipendenze vanno solo verso `sim/core`. `World` è l'unico punto che conosce tutti.
Per `state_hash()` costruisci un Dictionary con i pezzi deterministici e usa `var_to_str(...)` + `.hash()` (o
`hash()`), assicurandoti che l'ordine delle chiavi sia stabile.

## Risultato atteso e prova
Comando: `nice $GODOT --headless --path . -s res://tests/run_tests.gd 2>&1 | tail -40`
- Uscita con codice 0, riga `RISULTATO: N passati, 0 falliti`, nessun errore o warning di script nell'output.

## Criteri di accettazione (li controlla il direttore)
- Tutti i test passano e i test controllano davvero quanto richiesto (niente test vuoti o indeboliti).
- `grep -rnE "randi\(|randf\(|randomize\(|Time\.|OS\." sim/` non trova niente.
- Nessuna classe di `sim/` estende Node.
- Rapporto finale con l'output vero dei test.
