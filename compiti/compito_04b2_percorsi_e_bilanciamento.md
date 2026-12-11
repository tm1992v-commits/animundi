# Compito 4b2 – Percorsi veri e bilanciamento del villaggio

## Problema (diagnosi del direttore, misurata)
Con il seme 12345 muoiono di fame 11 persone su 24 nel primo anno **con il magazzino pieno** (stock > 1800).
Traccia giornaliera (`/tmp/claude-1000/s/977559829075/scratchpad/dbg_fame.gd`): chi va a raccogliere verso
(78,111)-(78,112) resta lì con azione EAT, fame 0 e salute che scende fino alla morte. Il movimento attuale
(`_take_step`: prima asse x, poi y, poi «costeggia») porta fuori ma non riporta indietro: il magazzino (68,96) è
nella stessa componente di terra, ma il passo greedy non trova la strada; `_note_blocked` azzera l'obiettivo, la
decisione successiva sceglie di nuovo il magazzino e così via fino alla morte. Le regole di sopravvivenza (es. «dormi
dove sei se la casa è irraggiungibile») erano toppe allo stesso difetto.

## Obiettivo
1. **Percorsi veri**: chi ha un obiettivo raggiungibile ci arriva sempre.
2. **Bilanciamento**: il villaggio non si estingue e non esplode (criteri sotto).

## Approccio richiesto (scelto dal direttore)
- Usa **`AStarGrid2D`** di Godot (classe nativa, RefCounted, niente nodi, va bene in `sim/`): regione = mappa,
  `diagonal_mode = DIAGONAL_MODE_NEVER`, celle solide = non `_walkable`. Costruita in `_build_navigation()` e
  aggiornata se il terreno cambia (evento o generazione); `update()` una volta sola.
- Quando si fissa un obiettivo (`_set_goal`) si calcola il percorso **una volta** (`get_id_path`) e si salva per la
  persona (es. `Dictionary` id → `PackedInt32Array` di celle `y*size+x`, più l'indice del passo). Ogni tick la persona
  fa un passo lungo il percorso. Nessun A* per tick.
- Percorso vuoto (obiettivo irraggiungibile): l'obiettivo è scartato **e ricordato** per quella persona per la giornata
  (anche magazzino, piazza, casa, non solo le piante), così la decisione sceglie altro. Per le piante si usa già la
  componente: tienila.
- **Togli** il costeggiamento (`detour`) e i ripieghi non più necessari; spiega nel rapporto cosa hai tolto e perché.
- I percorsi vanno in `to_dict/from_dict` (salvataggio a metà = stesso hash).
- Costo: misura e riporta ms per `get_id_path` medio e ms per anno simulato prima/dopo (prima: ~1000 ms/anno con ~15
  persone sul PC).

## Bilanciamento (solo numeri in `data/life.json` e, se serve, `data/nature.json`)
`bench/run_life_sim.gd --years=60` con i semi **12345, 777, 2024**. Criteri, per ogni seme:
- nessuna morte di fame nei primi 2 anni con scorta > 100;
- dopo 60 anni tra **20 e 400** vivi, con nascite in quasi ogni decennio;
- morti per varie cause, con molte persone oltre i 50 anni;
- la scorta non resta per decenni al massimo (deve servire: inverni più magri).
Riporta le tabelle complete (una riga ogni 5 anni) dei tre semi.

## Test nuovi in `tests/test_life.gd`
- Da 20 celle camminabili scelte in modo deterministico nella componente del villaggio, una persona con obiettivo
  «magazzino» ci arriva entro (lunghezza del percorso + 1) tick.
- Nessuna morte per fame nei primi 2 anni con i 3 semi (con scorta > 100).
- Salva/ricarica a metà percorso = stesso hash dopo altri 500 tick.
- I test esistenti restano tutti verdi; nessun test indebolito.

## Vincoli
Scrivi solo in `sim/life/`, `data/life.json`, `data/nature.json` (solo numeri, i test della natura restano verdi),
`tests/test_life.gd`, `bench/run_life_sim.gd`. SPDX, tipi statici, niente `randi()/randf()` globali né Time/OS in
`sim/`. Comandi Godot con `timeout` e `nice`. **Codice entro il passo 20; rapporto finale entro il passo 110**
(la volta scorsa i passi sono finiti senza rapporto: se stai per finirli, fermati e scrivi il rapporto).

## Prove
1. `run_tests.gd` → tutti passati, nessun ERROR/WARNING.
2. `--quit-after 120` pulito.
3. Tabelle dei 3 semi e misure dei tempi nel rapporto.
