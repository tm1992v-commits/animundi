# Compito 5a – Testimoni e ricordi dei miracoli (blocco nuovo `sim/belief/`)

## Obiettivo
Quando il giocatore usa un potere (guarire, ferire, uccidere) le persone vive vicine lo **vedono** e se lo
**ricordano**. Solo questo: fede, paura, racconti e oblio sono il compito 5b (NON farli ora).
Piano completo: `../ANALISI_MIRACOLI_E_TERRE.md` (idea 3, punti 1-2).

## Come è oggi (letto dal direttore)
- `sim/life/life_system.gd` `apply_command()`: i comandi `life_heal`, `life_harm`, `life_kill` scrivono un evento
  `divine_heal` / `divine_harm` / `divine_kill` in `world.events` con `subject` = persona colpita e
  `data.command_id`. `World.step()` applica i comandi PRIMA dei `tick()` dei sistemi.
- `sim/core/event_log.gd`: id degli eventi consecutivi da 1; oggi si legge solo per soggetto o con `since_tick()`
  (che scorre tutto il registro: troppo lento da chiamare a ogni tick).
- `sim/life/population.gd` ha `nearest_person()` (distanza di Manhattan); `LifeSystem.person_info(id)` dà `x`, `y`
  anche delle persone morte.
- Regola del progetto (`sim/core/sim_system.gd`): un blocco legge un altro SOLO con le sue funzioni pubbliche
  documentate (`world.get_system("life")`), mai i suoi array interni.

## Cosa fare
1. **`EventLog.since_id(last_id: int) -> Array[Dictionary]`** (pubblica, documentata): eventi con id > last_id, in
   ordine, copie staccate, costo proporzionale ai soli eventi nuovi (gli id sono consecutivi: usa `_by_id`).
   Più `last_id() -> int`. Test in `tests/test_event_log.gd`, anche dopo `to_dict`/`from_dict`.
2. **`LifeSystem.people_within(x: int, y: int, radius: int) -> PackedInt32Array`** (pubblica): id delle persone
   VIVE entro `radius` (stessa distanza di `nearest_person`), in ordine crescente di id. La funzione di base va in
   `population.gd`, `LifeSystem` la espone. Test in `tests/test_life.gd`.
3. **Blocco nuovo `sim/belief/belief_system.gd`** (`class_name BeliefSystem extends SimSystem`,
   `system_name = "belief"`), dati in **`data/belief.json`**:
   ```json
   { "witness_radius": 6, "initial_strength": 1.0, "max_memories_per_person": 8,
     "event_kinds": { "divine_heal": "gift", "divine_harm": "punishment", "divine_kill": "punishment" } }
   ```
   - A ogni `tick()` legge solo gli eventi nuovi (`since_id`, ricorda l'ultimo id visto). Per ogni evento il cui
     tipo è in `event_kinds`: luogo = posizione del colpito (`person_info`), testimoni = `people_within(luogo,
     witness_radius)`; il colpito, se è vivo, è sempre testimone. Ogni testimone riceve un **ricordo**:
     id evento, tipo («gift»/«punishment»), tick, x, y, forza = `initial_strength`, fonte = «seen».
   - Un nuovo tipo di potere si aggiunge solo con una riga in `event_kinds` (niente nomi di eventi nel codice
     tranne il caricamento dei dati con valori predefiniti, come fa `LifeSystem.merged_params`).
   - Tabelle compatte (`Packed*Array`), non un oggetto per ricordo. Oltre `max_memories_per_person` si toglie il
     ricordo più debole (a parità: il più vecchio).
   - Ogni evento elaborato registra in `world.events` un evento `miracle_witnessed`, `subject` = id evento divino,
     `data` = {"witnesses": numero, "kind": tipo}.
   - Funzioni pubbliche documentate: `memories_of(person_id) -> Array[Dictionary]`,
     `witnesses_of(event_id) -> PackedInt32Array`, `remembering_count(event_id) -> int` (solo vivi).
   - Nessun uso di casualità in questo compito. `to_dict`/`from_dict` completi (anche l'ultimo id visto).
4. **Registrazione:** in `game/simulation_runner.gd` `new_world()` aggiungere `BeliefSystem` DOPO `life`. Esporre
   `var belief: BeliefSystem`. Niente interfaccia grafica in questo compito (è il 5d).

## File che puoi cambiare
"progetto/sim/core/event_log.gd", "progetto/sim/life/population.gd", "progetto/sim/life/life_system.gd" (solo la
funzione pubblica nuova), "progetto/sim/belief/" (nuovo), "progetto/data/belief.json" (nuovo),
"progetto/game/simulation_runner.gd" (solo registrazione), "progetto/tests/" (test nuovi; i vecchi NON si indeboliscono).

## Vincoli
SPDX in ogni file nuovo, tipi statici, nessun warning, niente randi/Time. `sim/` senza nodi (gira `--headless`).
I test esistenti non si toccano se non per aggiungere. Comandi con `timeout` e `nice`. Non fare commit.
**Codice entro il passo 20-25, rapporto con `fine` entro il passo 100.** Se un punto è bloccato, scrivilo nel rapporto.

## Test richiesti (in `tests/test_belief.gd`, più quelli dei punti 1-2)
1. Una persona entro il raggio ricorda il miracolo, una fuori raggio no (posizioni messe a mano nel test).
2. Il colpito di `life_heal` ricorda sempre; quello di `life_kill` è morto e non conta in `remembering_count`.
3. Tipo giusto: heal → «gift», harm/kill → «punishment».
4. Tetto `max_memories_per_person` rispettato.
5. Salva/riprendi a metà: stesso `state_hash` alla fine rispetto a un mondo mai salvato.
6. Determinismo: due mondi con lo stesso seme e gli stessi comandi → stesso `state_hash`.
7. Un tipo nuovo aggiunto solo nei dati viene riconosciuto (dati passati al costruttore o in un file di prova in
   `/tmp`).

## Criteri di accettazione (li controlla il direttore)
- Tutti i test passano: i 187 di prima + i nuovi; uscita 0.
- `git diff --stat` tocca solo i file elencati.
- Il gioco si apre (`--headless --quit-after 300` sulla scena principale senza errori nuovi nel log).
- Rapporto onesto: file, test con output vero, cosa non è verificato.
