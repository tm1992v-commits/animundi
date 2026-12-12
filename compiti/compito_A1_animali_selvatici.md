# Compito A1 – Blocco «fauna»: animali selvatici vivi (TRADUZIONE di Widelands `critter.cc`, GPL-2.0-or-later)

Punto 2 della scaletta di Carmelo (12/12). **Regola: non inventare logica, tradurre quella che funziona.** Si traduce
`Critter::roam_update` di **Widelands** (`src/logic/map_objects/world/critter.cc`, GPL-2.0-or-later, compatibile con
la nostra AGPL-3.0-or-later) e i dati delle specie (`data/world/critters/*/init.lua`). Il direttore ha letto il codice
il 12/12/2026: qui sotto c'è la logica esatta, non serve aprire il repository. In testa a ogni file nuovo, dopo SPDX:
`# Logica degli animali adattata da Widelands critter.cc (c) Widelands Development Team, GPL-2.0-or-later (vedi COPYRIGHT.md).`

## Logica di Widelands da tradurre (un «aggiornamento» = una chiamata di `roam_update`)
Costanti: `kMinReproductionAge` = 300 000 ms, `kMinCritterLifetime` = 1 200 000 ms, `kMaxCritterLifetime` =
36 000 000 ms. Ogni animale alterna **muoversi** e **stare fermo** (`state.ivar1`): un aggiornamento sì e uno no si
muove; negli aggiornamenti «fermi» fa, in quest'ordine, morte → mangiare → riproduzione.
1. **Muoversi.** `roaming_dist = 24`; se entro raggio 2 ci sono **più di 4** animali della stessa specie:
   `+= 3 × (stessa specie entro raggio 5)`; poi `+= 4 × (animali della stessa «classe» entro raggio 3)`; se NON è
   carnivoro `+= 6 × (carnivori entro raggio 4)`; poi `roaming_dist /= 12` (divisione intera, almeno 2). Prova una
   meta a caso entro `roaming_dist`; se non è raggiungibile riprova con `roaming_dist − 1`, fino a 1. (I conteggi
   includono l'animale stesso. «Classe» da noi = erbivoro o carnivoro.)
2. **Morte** (età = tempo dalla nascita in ms; `rr` = reproduction_rate):
   `r = rr² / 10 000 000`; `i1 = r / kMin`; `i2 = (1 − r) / (kMax − kMin)`;
   `d = i1·età + max(0, (i2 − i1)·età·rr / (kMax − kMin))`;
   muore se `rand() % kMin < d · kMin · n1² · n2`, con `n1` = animali (di ogni specie) entro raggio 2, `n2` = stessa
   specie entro raggio 7.
3. **Mangiare.** Erbivoro: può mangiare la pianta sulla sua casella se è del tipo giusto. Carnivoro: candidati =
   animali di **altre specie** sulla sua casella (altri carnivori solo se lì non ci sono erbivori). Finché ci sono
   candidati: ne sceglie uno a caso (la pianta conta come un candidato in più); con probabilità `appetite`/100 ci
   prova, altrimenti lo toglie dai candidati e passa al prossimo. Pianta: `delay_growth(size × 2000 ms)`. Animale:
   preda carnivora → forze 1 contro 1 (`attacco = size` mio, `difesa = size` sua); preda erbivora → `difesa` = somma
   delle size di tutti gli erbivori sulla casella (compresa la preda), `attacco` = somma delle size dei carnivori lì
   (me compreso). `S = attacco − difesa`, `N = difesa²`;
   `chance = 0 se S ≤ −N; 1 se S ≥ N; altrimenti −(ln(S²+1) − 2S·atan(S) − π·S − ln(N²+1) + N·(2·atan(N) − π)) / (2·N·π)`;
   riesce se `rand() % N < chance · N` → la preda muore. Se ha mangiato (pianta, o preda riuscita), l'aggiornamento
   finisce lì (niente riproduzione).
4. **Riproduzione** (solo se non ha mangiato): se `età > kMinReproductionAge` e `rand() % 100 < compagni × rr`
   (compagni = altri della stessa specie sulla sua casella): `p2`, `p5`, `p9` = stessa specie entro raggio 2, 5, 9;
   `pesata = (3·p2 + 2·p5 + p9) / 3` (intera); nasce un cucciolo sulla stessa casella se
   `(rand() % (rr²)) · 2^(pesata − compagni − 1) < rr² · pesata`.

## Specie (dati originali di Widelands, in `data/fauna.json`)
| specie | size | reproduction_rate | appetite | mangia |
|---|---|---|---|---|
| rabbit (bunny) | 1 | 100 | 100 | erbivoro |
| sheep | 3 | 40 | 90 | erbivoro |
| deer | 4 | 40 | 70 | erbivoro |
| wisent | 10 | 20 | 50 | erbivoro |
| fox | 4 | 80 | 70 | carnivoro |
| wolf | 5 | 80 | 100 | carnivoro |

## Ponti nostri (dichiarati nel codice e nel rapporto, minimi)
- **Tempo:** un aggiornamento di Widelands dura in media ~2 s (pausa 1000 + caso fino a 2000 ms, o un passo).
  Da noi **un tick = un aggiornamento** e l'età avanza di `ms_per_tick` = **2000** ms per tick (dati). Così le
  proporzioni restano quelle originali (adulto dopo 150 tick ≈ 25 ore; vita da ~4 a ~125 giorni).
- **Movimento:** la meta si sceglie a caso entro `roaming_dist` (distanza a quadrato, Chebyshev) tra le caselle
  calpestabili; poi l'animale avanza di **una casella per tick** verso la meta (8 direzioni, passo greedy che sceglie
  la casella vicina calpestabile più vicina alla meta; se bloccato cambia meta). Gli aggiornamenti in movimento
  non fanno morte/mangiare/riproduzione, come in Widelands. «Raggio R» = quadrato (2R+1)×(2R+1) (Widelands usa
  esagoni).
- **Calpestabile:** come le persone (niente acqua, niente lingue di terra strette, niente strutture solide). Aggiungi in
  `sim/life/life_system.gd` SOLO una funzione pubblica `is_walkable(x, y) -> bool` che chiama `_walkable`.
- **Piante:** gli erbivori mangiano le piante di cibo del blocco natura (`NatureSystem.find_nearest_food(x, y, 0)` per
  quella sulla casella, poi `harvest(plant, size)`): da noi una pianta non ha un ritardo di crescita, quindi «ritarda
  la crescita di size×2000 ms» diventa «toglie `size` unità di cibo» (ponte dichiarato). Tutti gli erbivori mangiano
  le stesse piante (Widelands distingue «field» e «tree_sapling»: da noi c'è un solo tipo).
- **Popolazione iniziale** (Widelands la mette chi disegna la mappa): `initial` per specie nei dati (rabbit 16,
  sheep 8, deer 8, wisent 3, fox 4, wolf 3), su caselle calpestabili a caso a più di `village_clearance` (12)
  caselle dalla piazza, col flusso casuale «fauna». Tetto di sicurezza `max_total` (600): oltre, niente nascite (ponte).
- **Casualità:** `world.rng.stream("fauna")`, ordine per id crescente, mai ordine di Dictionary.

## Struttura
Nuovo blocco `progetto/sim/fauna/fauna_system.gd` (`class_name FaunaSystem extends SimSystem`, `SYSTEM_NAME = "fauna"`),
tabelle compatte (Packed*Array): id, specie, x, y, meta x/y, nascita (tick), stato (muove/fermo), vivo. Indice
spaziale: una griglia di conteggi per specie (o una lista di id per casella) aggiornata a ogni passo, così i
conteggi entro raggio non scorrono tutti gli animali. Eventi: `animal_born` (subject = id cucciolo, dati specie,
x, y), `animal_died` (subject = id, dati specie, `cause` = "age_crowding" / "eaten", `by` = id del predatore).
Funzioni pubbliche: `animal_ids() -> PackedInt32Array` (vivi), `animal_info(id) -> Dictionary` (specie, x, y, età in
giorni, stato), `count_by_species() -> Dictionary`, `stats()`. `to_dict`/`from_dict` (salvataggio con `version`).
Aggiungi il blocco in "progetto/game/simulation_runner.gd" dopo `nature` e `life` (serve `life` per
`is_walkable`) e nel bench "progetto/bench/run_life_sim.gd" una riga di statistiche (animali per specie) alla fine.

## File
Modificabili: "progetto/sim/fauna/" (nuovo), "progetto/data/fauna.json" (nuovo), "progetto/tests/test_fauna.gd" (nuovo),
"progetto/game/simulation_runner.gd" (solo aggiunta del blocco), "progetto/bench/run_life_sim.gd" (solo la riga),
"progetto/sim/life/life_system.gd" (solo `is_walkable`).
NON toccare: `ui/`, `render/`, `i18n/`, `sim/core/`, `sim/nature/`, `sim/social/`, `project.godot`, `COPYRIGHT.md`.
(Il disegno degli animali è un compito a parte.)

## Vincoli
SPDX AGPL-3.0-or-later + riga dei crediti; deterministico; i salvataggi vecchi senza fauna si caricano (fauna vuota o
generata? → **vuota**, dichiaralo); `nice` e `timeout`; niente commit. **Prestazioni:** misura i ms per tick col bench
prima/dopo (10 anni) e scrivili nel rapporto. **Codice entro il passo 25, `fine` entro il passo 100.** Dopo 2
tentativi falliti: fermati e scrivi.

## Test (`tests/test_fauna.gd`) e criteri di accettazione
1. Formula della morte: con `rr = 100`, età 0 → mai; con età = kMax e affollamento alto → quasi sempre (controlla `d`
   a mano su 2-3 valori).
2. Formula della lotta: `S ≥ N` → 1, `S ≤ −N` → 0, un valore intermedio confrontato con il calcolo a mano.
3. Riproduzione: senza compagni sulla casella nessuna nascita; due conigli adulti soli sulla stessa casella → nasce
   un cucciolo entro pochi aggiornamenti; affollamento alto → nascite rare.
4. Un carnivoro sulla stessa casella di un coniglio può mangiarlo (evento `animal_died` con `cause = "eaten"`).
5. Gli animali non stanno mai su acqua né su caselle solide.
6. Con 3 semi e 2 anni di gioco: la fauna non si estingue tutta e non esplode oltre `max_total` (scrivi i numeri per
   specie nel rapporto: è il dato che il direttore guarda).
7. Determinismo, salva/ricarica a metà → stesso hash; salvataggio senza fauna → si carica.
8. Suite completa 0 falliti (`godot --headless --path progetto -s res://tests/run_tests.gd`).
9. Rapporto onesto: cosa è tradotto, cosa è ponte nostro, cosa manca.
