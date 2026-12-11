# Compito S1a – Blocco «persona»: il carattere di ogni abitante (8 assi)

Primo passo del sistema sociale approvato da Carmelo l'11/12 (`ANALISI_SOCIETA.md` §2.1 e §3). **Piccolo**: solo i
dati del carattere, nessuna decisione cambiata ancora (le useranno S1b «rapporti» e S2 «conflitti»).

## Obiettivo
Un nuovo blocco `PersonaSystem` (`progetto/sim/persona/persona_system.gd`, `system_name = "persona"`) che dà a ogni
persona 8 assi di carattere in −1…+1:
`altruism` (generoso + / egoista −) · `aggression` (violento + / pacifico −) · `courage` (coraggioso + / pauroso −) ·
`sociability` · `curiosity` · `ambition` · `loyalty` · `impulsivity`.

## Regole
1. **Chi riceve il carattere:** a ogni tick il blocco guarda SOLO gli eventi nuovi (`world.events.since_id`, come fa
   `sim/belief/belief_system.gd`: leggilo, è il modello da copiare) e gli id vivi di `LifeSystem.alive_ids()`.
   Ogni persona che non ha ancora un carattere lo riceve, in **ordine crescente di id** (determinismo).
   Così funziona anche con i fondatori (creati da `generate`) e con i **salvataggi vecchi** senza il blocco persona.
2. **Fondatori e persone senza genitori conosciuti:** valori casuali dal flusso `world.rng.stream("persona")`,
   distribuzione a campana (media di 2 numeri uniformi), poi:
   - `sociability` = mescolanza 50/50 fra il casuale e il tratto `sociable` della vita portato in −1…+1 (2·s−1);
   - `courage` = mescolanza 50/50 fra il casuale e `−(2·cautious−1)` (prudente = pauroso).
   Così il carattere nuovo è coerente con i 3 tratti che la vita usa già.
3. **Figli:** media degli assi dei due genitori (se uno manca: quello che c'è) + variazione casuale
   (`inherit_noise` nei dati), sempre in −1…+1. I genitori si leggono con `LifeSystem.person_info(id)` (`mother`, `father`).
4. **I morti tengono il loro carattere** (servirà per la storia e le faide).
5. Numeri in `progetto/data/persona.json` (pesi, rumore, mescolanze), non nel codice.

## Funzioni pubbliche (le useranno gli altri blocchi e la scheda)
`has_persona(id) -> bool` · `trait_of(id, axis: String) -> float` (0.0 se manca) · `traits_of(id) -> Dictionary` ·
`AXES: PackedStringArray` (gli 8 nomi, in ordine fisso).

## Dati e salvataggio
Tabelle compatte come in `sim/life/population.gd`: una `PackedFloat32Array` per asse (o una sola con 8 valori per
persona), indice = id della persona, più `PackedByteArray has`. `to_dict`/`from_dict` con tutte le tabelle e
l'ultimo id evento letto. Ricaricare deve dare lo stesso `state_hash`.

## Dove si aggiunge il blocco
Dopo `life` e prima di `belief` in `progetto/game/simulation_runner.gd` (`new_world` e il caricamento, se c'è un
elenco di blocchi da ricreare: cercalo) e in `progetto/bench/run_life_sim.gd`. Nient'altro.

## File
Modificabili: "progetto/sim/persona/" (nuovo), "progetto/data/persona.json" (nuovo), "progetto/tests/test_persona.gd" (nuovo),
"progetto/game/simulation_runner.gd" (solo l'aggiunta del blocco), "progetto/bench/run_life_sim.gd" (solo l'aggiunta del blocco).
NON toccare: `progetto/sim/life/`, `progetto/sim/core/`, `progetto/sim/belief/`, `progetto/render/`, `progetto/ui/`,
`progetto/project.godot` (se l'editor lo riscrive: `git show HEAD:progetto/project.godot > progetto/project.godot`).

## Vincoli
SPDX AGPL-3.0-or-later in ogni file; i blocchi non toccano gli array degli altri (solo funzioni pubbliche);
determinismo (niente ordine di Dictionary nelle scelte); `nice` e `timeout`; niente commit.
**Codice entro il passo 20, rapporto con `fine` entro il passo 80.** Dopo 2 tentativi falliti: fermati e scrivi cosa hai visto.

## Test (in `tests/test_persona.gd`) e criteri di accettazione
1. Dopo `generate` + 1 tick: tutti i fondatori hanno il carattere, ogni asse in −1…+1.
2. Un figlio nato nella simulazione (fai correre il mondo finché nasce, max 3 anni) ha assi vicini alla media dei
   genitori (scarto ≤ `inherit_noise` + 0,05).
3. `sociability` è correlata col tratto `sociable` della vita (su tutti i fondatori, correlazione > 0,3).
4. Determinismo: due mondi con lo stesso seme, 1 anno → stessi assi per tutti.
5. Salva/ricarica a metà strada → stesso `state_hash` alla fine; un salvataggio SENZA il blocco persona si carica
   e le persone ricevono il carattere.
6. Tutta la suite: `godot --headless --path progetto -s res://tests/run_tests.gd` → 0 falliti (oggi ~258 + i nuovi).
7. Costo: `bench/run_life_sim.gd -- --years=60 --seed=12345` prima e dopo, tempo entro +5 %.
8. Rapporto onesto: cosa è fatto, misure prima/dopo, cosa no.
