# Compito 4b – Blocco «vita»: persone, famiglie, villaggio

## Obiettivo
Il cuore del gioco: un villaggio di persone con identità, famiglia e bisogni, che fanno cose **con uno scopo**
(mangiare, raccogliere cibo, dormire, stare insieme), si innamorano, hanno figli, invecchiano e muoiono. Tutto
headless, deterministico, salvabile. Niente grafica in questo compito (arriva nel 4c).

## Leggi prima
`../CLAUDE.md`, `../STUDIO_PROGETTI_SIMILI.md` (Utility AI, crescita col cibo), `sim/world.gd` (`get_system`),
`sim/terrain/*`, `sim/nature/*`, `bench/synthetic_population.gd` (stesso stile: tabelle Packed, decisione scaglionata
con curve di risposta), `data/*.json`.

## Regole di modellazione (tutti i numeri in `data/life.json`, niente numeri magici nel codice)
- **Tempo**: 1 anno = 120 giorni (WorldClock). Età in anni = giorni vissuti / 120.
- **Inizio**: un villaggio fondato su un prato vicino all'acqua, il più vicino al centro della mappa (scelta
  deterministica). 8 coppie adulte (20–35 anni) e 8 figli (0–12 anni) distribuiti tra le coppie, una casa per coppia
  attorno alla piazza del villaggio, magazzino del cibo con una scorta iniziale.
- **Nomi**: generati da sillabe scritte da noi in `data/names.json` (finali maschili e femminili, cognomi di famiglia);
  i figli prendono il cognome del padre. Nessun nome di persone reali.
- **Persona** (tabelle Packed, una voce per persona, i morti restano per la genealogia): id, nome, cognome, sesso,
  tick di nascita, madre, padre, partner (-1 se nessuno), casa, vivo, causa di morte, tick di morte, posizione,
  obiettivo, azione, bisogni (`hunger`, `energy`, `social`: soddisfazione 0..1), `health` 0..1, cibo trasportato,
  personalità con 3 tratti 0..1 (laborioso, socievole, prudente) che pesano sui punteggi.
- **Azioni** (decisione ogni ora di gioco, scaglionata come nel carico sintetico; curve di risposta):
  - MANGIARE: dal magazzino se ha cibo (va al magazzino), altrimenti alla pianta più vicina (`find_nearest_food`).
  - RACCOGLIERE (adulti e ragazzi dai 12 anni, meno gli anziani): va alla pianta, prende fino alla capacità, porta al
    magazzino. Punteggio più alto se la scorta è bassa rispetto alla popolazione e col tratto laborioso.
  - DORMIRE: a casa; punteggio molto più alto di notte (21:00–6:00).
  - STARE INSIEME: alla piazza, soprattutto la sera, col tratto socievole.
  - RIPOSARE/GIRONZOLARE vicino a casa quando tutto è a posto. I bambini piccoli restano vicino a casa o alla madre.
- **Movimento**: una casella per tick verso l'obiettivo; mai sull'acqua (se il passo è acqua prova l'altro asse; se è
  bloccato rinuncia e decide di nuovo). Niente A* per ora.
- **Salute**: scende se fame o energia sono a 0, risale piano se sono sopra metà; a 0 la persona muore («fame» o
  «sfinimento»). **Vecchiaia e malattia**: una volta al giorno probabilità di morte per età (tabella per fasce d'età
  nel JSON: bassa da giovani, alta dopo i 60; ispirata all'andamento delle tavole di mortalità, numeri nostri).
- **Coppie**: una volta al giorno, adulti liberi (dai 16 anni) dello stesso villaggio di sesso diverso possono
  formare una coppia con una probabilità che cresce con la socialità; **mai** tra parenti stretti (genitori, figli,
  fratelli e fratellastri, nonni, nipoti, zii, cugini primi). La coppia va in una casa libera; se non c'è, una nuova
  casa viene costruita vicino alla piazza (su prato libero; costo: tempo di costruzione nel JSON, durante il quale la
  coppia vive con i genitori).
- **Figli**: donne in coppia tra 18 e 40 anni; probabilità giornaliera ridotta se il cibo per persona è scarso e se
  hanno già molti figli; gravidanza di 90 giorni; il neonato nasce in casa.
- **Vedovi**: alla morte del partner tornano liberi.
- **Eventi** (EventLog, `subject` = id della persona): `birth`, `couple`, `house_built`, `death` (con causa ed età),
  `village_founded`. Sono la biografia e la cronaca.
- **Poteri divini** (comandi): `life_heal` (id → salute e bisogni al massimo), `life_harm` (id, amount), `life_kill`
  (id). Gli eventi si chiamano `divine_heal`, `divine_harm`, `divine_kill` con `data.command_id`: sono la base del
  Libro degli interventi. Comandi con id sbagliati o persone morte → rifiutati.

## File
1. `data/life.json`, `data/names.json`.
2. `sim/life/population.gd` (tabelle e funzioni sulle persone, parentela), `sim/life/village.gd` (case, piazza,
   magazzino), `sim/life/life_system.gd` – `class_name LifeSystem extends SimSystem`, `system_name = "life"`, con
   `generate(world)`. Dividi in più file se serve, sempre in `sim/life/`.
3. **API pubbliche per l'interfaccia** (documentate, solo lettura): `alive_ids() -> PackedInt32Array`,
   `alive_count()`, `person_info(id) -> Dictionary` (nome completo, età in anni e giorni, sesso, genitori, partner,
   figli, fratelli, casa, salute, bisogni, azione corrente come chiave di testo, posizione, vivo, causa e data di
   morte, tratti), `person_at(x, y) -> int` (-1 se nessuno), `nearest_person(x, y, radius) -> int`,
   `houses() -> Array[Dictionary]` (posizione, abitanti), `village_info() -> Dictionary` (piazza, magazzino, scorta,
   popolazione), `stats() -> Dictionary` (nascite, morti per causa, coppie).
4. `game/simulation_runner.gd`: aggiunge e genera `LifeSystem` dopo la natura (solo queste righe).
5. `tests/test_life.gd`: determinismo (stesso seme → stesso hash dopo 30 giorni); villaggio su prato non sull'acqua;
   popolazione iniziale 24 con genitori coerenti; nessuno cammina sull'acqua (controllo per 10 giorni); dopo 5 anni:
   almeno una nascita, i neonati hanno madre e padre vivi alla nascita, nessuna coppia tra parenti stretti (controllo
   su tutte le coppie), età coerenti; la fame a 0 riduce la salute; i comandi divini funzionano e sono registrati;
   salva/ricarica a metà = stesso hash.
6. `bench/run_life_sim.gd` (extends SceneTree): simula N anni (argomento `--years=`, predefinito 50) col seme dato e
   stampa una riga per anno: anno, vivi, nascite, morti per causa, coppie, case, scorta di cibo, ms per anno.
   Nessun limite per la popolazione massima nel codice: deve emergere da cibo e regole.

## Bilanciamento (importante)
Esegui `bench/run_life_sim.gd --years=60` con almeno 3 semi diversi. Obiettivo: il villaggio **non si estingue e non
esplode**: dopo 60 anni tra 20 e 400 persone, con nascite e morti per varie cause, e persone che arrivano spesso a
50-70 anni. Regola i numeri del JSON (non il codice) fino a ottenerlo, e riporta le tabelle finali nel rapporto.

## Vincoli
Scrivi solo in `sim/life/`, `data/life.json`, `data/names.json`, `data/nature.json` (solo i numeri, per il bilanciamento; i test della natura devono restare verdi), `tests/test_life.gd`, `bench/run_life_sim.gd`,
`game/simulation_runner.gd` (solo l'aggiunta). Non toccare gli altri blocchi (se serve una funzione nuova in un altro
blocco, scrivilo nel rapporto). SPDX, tipi statici, nessun `randi()/randf()` globale né Time/OS in `sim/`.
Comandi Godot con `timeout` e `nice`; dopo classi nuove: `timeout 120 nice $GODOT --headless --path . --editor --quit`.

## Prove
1. Tutti i test passano, nessun ERROR/WARNING.
2. `timeout 60 nice $GODOT --headless --path . --quit-after 120 2>&1 | grep -iE "error|warn"; echo fine` → pulito.
3. Le tabelle di 60 anni per 3 semi nel rapporto, con il tempo di calcolo.
