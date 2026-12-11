# Compito 5b – Fede, paura, racconti e oblio (blocco `sim/belief/`)

## Obiettivo
Il blocco «credenze» del compito 5a (già accettato, `sim/belief/belief_system.gd`) diventa vivo:
1. ogni persona ha **fede** e **paura** verso il giocatore;
2. chi ricorda un miracolo lo **racconta** in piazza, e chi ascolta riceve un ricordo più debole;
3. i ricordi **sbiadiscono** e muoiono con le persone: quando nessun vivo ricorda più un miracolo, il miracolo è
   **dimenticato** (evento nel registro);
4. le tabelle **non crescono più senza limite** (difetto noto del 5a: la tabella dei testimoni).
Piano: `../ANALISI_MIRACOLI_E_TERRE.md` (idea 3, punti 3-4). NON fare luoghi sacri (5c) né interfaccia (5d).

## Come è oggi (letto dal direttore)
- `BeliefSystem` (5a): a ogni tick legge gli eventi nuovi con `world.events.since_id`, dà ricordi ai testimoni
  (tabelle parallele `_memory_*`, `_witness_*`), tetto `max_memories_per_person`, evento `miracle_witnessed`.
  Funzioni pubbliche: `memories_of`, `witnesses_of`, `remembering_count`. Dati in `data/belief.json`.
- Socializzare (`sim/life/life_system.gd`, `_decide` e `_act`): chi ha bisogno di compagnia va alla **piazza del
  villaggio** (`village.plaza`) con azione `LifePopulation.ACTION_SOCIALIZE` e ci resta finché `social` arriva a 1.
- Orologio: 6 tick/ora, 144 tick/giorno, 120 giorni/anno (`sim/core/world_clock.gd`: `is_new_day()`).
- Casualità solo da `world.rng.stream("belief")` (deterministica).
- Regola: un blocco legge l'altro solo con funzioni pubbliche documentate; dati nei JSON, non nel codice.

## Cosa fare
1. **`LifeSystem.socializing_ids() -> PackedInt32Array`** (pubblica, documentata; base in `population.gd`):
   id dei vivi con azione SOCIALIZE **arrivati** sul loro obiettivo (non in cammino), ordine crescente. Test in
   `tests/test_life.gd`.
2. **Fede e paura** (tabelle `PackedFloat32Array` indicizzate per id persona, allungate quando serve):
   - ogni ricordo nuovo (visto o sentito) aggiunge a **fede** (dono) o a **paura** (punizione)
     `gain * forza_del_ricordo`, con tetto 1,0;
   - ogni nuovo giorno fede e paura calano di `*_decay_per_day` (minimo 0).
3. **Racconti** (una volta per ora di gioco, quando `world.clock.tick % TICKS_PER_HOUR == 0`):
   - prendi `socializing_ids()`; per ogni persona in ordine di id (il narratore) cerca l'**ascoltatore**: un'altra
     persona della lista entro `talk_radius`, la più vicina, a parità l'id minore;
   - con probabilità `tell_chance` (stream «belief») il narratore racconta il suo ricordo **più forte che
     l'ascoltatore non ha**, se la forza è almeno `min_strength_to_tell`;
   - l'ascoltatore riceve un ricordo con lo stesso evento/tipo/luogo, forza = forza del narratore × `story_factor`,
     fonte «heard», tick = ora; vale il tetto per persona; aggiorna fede/paura come al punto 2.
4. **Oblio** (a ogni nuovo giorno):
   - la forza di ogni ricordo cala di `memory_decay_per_day`; sotto `forget_below` il ricordo si toglie;
   - i ricordi delle persone **morte** si tolgono (i morti non raccontano);
   - per ogni miracolo che nessun vivo ricorda più: evento `miracle_forgotten` (`subject` = id dell'evento divino,
     `data` = {"witnesses": quanti l'avevano visto, "days": giorni passati dal miracolo}), una volta sola.
5. **Tabelle limitate:** sostituisci la tabella dei testimoni con una tabella **per miracolo** (`_miracle_event`,
   `_miracle_kind`, `_miracle_tick`, `_miracle_x`, `_miracle_y`, `_miracle_witnesses` = quanti l'hanno visto,
   `_miracle_forgotten_tick` = -1 finché è ricordato). Una riga per miracolo, mai una per testimone.
   - `witnesses_of(event_id)` diventa `witness_count(event_id) -> int` (aggiorna i test del 5a che la usano: è un
     cambio di funzione richiesto, NON un indebolimento: il test deve controllare lo stesso numero di prima).
   - Nuove funzioni pubbliche documentate: `miracle_info(event_id) -> Dictionary` (tipo, tick, luogo, testimoni,
     quanti ricordano oggi, dimenticato sì/no e quando), `miracles() -> Array[Dictionary]` (tutti, in ordine di
     tick), `faith_of(id) -> float`, `fear_of(id) -> float`, `village_mood() -> Dictionary`
     (`faith` e `fear` medi fra i vivi, `believers` = vivi con almeno un ricordo).
   - Per sapere chi è vivo usa solo `LifeSystem.alive_ids()` / `person_info()`.
6. **Dati** in `data/belief.json` (e gli stessi valori in `DEFAULT_PARAMS`, il test di allineamento esiste già):
   ```json
   "faith_gain": 0.3, "fear_gain": 0.3, "faith_decay_per_day": 0.002, "fear_decay_per_day": 0.003,
   "talk_radius": 2, "tell_chance": 0.5, "min_strength_to_tell": 0.2, "story_factor": 0.6,
   "memory_decay_per_day": 0.004, "forget_below": 0.1
   ```
   (Con questi numeri un ricordo visto dura ~225 giorni ≈ 2 anni se nessuno lo racconta. Sono da regolare dopo.)
7. `to_dict`/`from_dict` completi per tutto ciò che è nuovo; un salvataggio del 5a (senza le chiavi nuove) deve
   caricarsi senza errori (tabelle vuote o ricostruite).

## File che puoi cambiare
"progetto/sim/belief/belief_system.gd", "progetto/data/belief.json", "progetto/sim/life/population.gd" e
"progetto/sim/life/life_system.gd" (SOLO la funzione pubblica `socializing_ids`), "progetto/tests/test_belief.gd",
"progetto/tests/test_life.gd" (solo aggiunte). Nient'altro (niente `ui/`, niente `render/`).

## Vincoli
SPDX, tipi statici, nessun warning, nessun `randi/randf` globale né `Time`. Il registro eventi non deve riempirsi:
niente eventi per ogni racconto (solo `miracle_witnessed` e `miracle_forgotten`). Comandi con `timeout` e `nice`.
Non fare commit. **Codice entro il passo 25, rapporto con `fine` entro il passo 100-110.** Se un punto è
bloccato, scrivilo nel rapporto invece di inventare.

## Test richiesti (in `tests/test_belief.gd`)
1. Un dono alza la fede, una punizione la paura; tetto 1,0; calo giornaliero.
2. Racconto: due persone messe in piazza a mano con azione socialize, una ricorda → dopo qualche ora l'altra ha un
   ricordo «heard» più debole (forza = forza × story_factor). Con `tell_chance` 0 nei dati di prova: nessun racconto.
3. Un ricordo sotto `forget_below` sparisce; i ricordi di un morto spariscono.
4. Quando muore l'ultimo che ricorda → un solo `miracle_forgotten`, con i testimoni giusti; `miracle_info` dice
   dimenticato.
5. Tabelle limitate: mondo vero (terreno+natura+vita+credenze), **5 anni** con una guarigione ogni stagione su un vivo
   → righe dei miracoli = numero di miracoli; ricordi totali ≤ vivi × `max_memories_per_person`; almeno un ricordo
   «heard» esiste in qualche momento (i racconti avvengono davvero).
6. Salva/riprendi a metà e determinismo (stesso seme e comandi → stesso `state_hash`), anche con racconti avvenuti.
7. Un salvataggio senza le chiavi nuove (formato 5a) si carica.

## Misura richiesta (script in `/tmp`, non nel progetto)
Tempo di 10 anni di simulazione con un miracolo a stagione, con e senza `BeliefSystem`, seme 1: riporta i due tempi
e la differenza in %.

## Criteri di accettazione (li controlla il direttore)
- Tutti i test passano: i 198 di prima + i nuovi; uscita 0, nessun warning.
- `git diff --stat` tocca solo i file elencati.
- Gioco senza finestra (`--headless --quit-after 300`) senza errori.
- Rapporto onesto con output veri, misura, cosa NON è verificato.
