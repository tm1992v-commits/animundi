# Compito 7c – Case solide, porte e strade (le persone non attraversano più le case)

## Il difetto (segnalato da Carmelo 11/12)
Con le case Kenney nel gioco si vede bene: le persone camminano **attraverso** le case. Oggi una casa è solo un punto
(`village.house_x/house_y`): l'A* (`_astar` in `sim/life/life_system.gd`, `_build_astar`) la considera libera, e
«andare a casa» punta proprio alla casella della casa. Anche magazzino e cantieri sono caselle normali.

## Regola da introdurre: tre tipi di casella
- **Struttura** (casa, cantiere, magazzino): casella **solida** per l'A*, nessuno ci cammina sopra.
- **Porta**: una casella calpestabile accanto (4 direzioni) a ogni struttura. È lì che si «entra»: gli obiettivi
  «casa», «magazzino», «costruire» puntano alla porta, non alla struttura.
- **Strada**: caselle calpestabili che collegano le porte alla piazza. Costano meno all'A*
  (`AStarGrid2D.set_point_weight_scale`, peso più basso, numero in `data/life.json`), così le persone le preferiscono
  e si formano vie riconoscibili. La piazza resta calpestabile.

## Cosa si vede oggi (dopo il 7b, `docs/screenshots/case_kenney_1920x1080.png`)
Le case sono **ammucchiate**, attaccate e sovrapposte in un blocco unico. Il tipo di casa (legno, pietra, intonaco,
cantiere) e la direzione li sceglie oggi il **renderer** con `TerrainPalette.hash01`. Ma la casa di pietra è lunga
**2 caselle** (vedi `progetto/assets/sprite/case/*.json`), quindi l'ingombro deve stare nella simulazione: il tipo e la
direzione si scelgono in `sim/life/` (in modo deterministico, ingombro per tipo in `data/life.json`) e si salvano
nel villaggio. Il renderer **legge** tipo e direzione invece di sceglierli, e la porta sta sul lato giusto dello
sprite (guarda dove sta la porta nei modelli di `componi_casa.py`). Il test `tests/test_house_sprites.gd` va
adattato, non indebolito.

## Parti (una alla volta, ognuna verificata prima della successiva)
1. **Dati nel villaggio** (`sim/life/village.gd`): porta di ogni casa, cantiere e magazzino (`door_x/door_y` o
   simile) e l'elenco delle caselle strada; tutto in `to_dict`/`from_dict`. **Salvataggi vecchi**: se mancano porte
   e strade, si ricalcolano al caricamento in modo deterministico.
2. **Scelta del posto** (`_find_free_cell` e la fondazione): una struttura va bene solo se ha una porta libera
   calpestabile, non sta su piazza/strada/porta altrui e **non chiude il passaggio**: dopo averla messa, tutte le
   porte e la piazza devono restare raggiungibili tra loro (visita in ampiezza locale attorno al villaggio, non su
   tutta la mappa). Lascia almeno una casella libera tra case vicine sul lato della porta.
3. **Navigazione**: quando nasce un cantiere/una casa → casella solida nell'A* (anche nel cantiere: i muratori
   lavorano dalla porta); quando si costruisce, traccia la strada porta→piazza (A* una volta sola) e segnala le
   caselle come strada. Le persone che hanno già un percorso che passa per la nuova struttura lo ricalcolano
   (`_route_usable` deve dire falso se il percorso tocca una casella solida). Nessuna persona deve restare chiusa
   dentro una struttura: chi si trova su quella casella va spostata sulla porta.
4. **Dormire a casa**: la persona arriva alla porta e risulta «dentro» (un dato in `population`, es. `indoors`,
   salvato). Il renderer delle persone non la disegna mentre è dentro (`render/` può leggere il dato, non deciderlo).
   Toccare la casa in futuro potrà mostrare chi c'è dentro: per ora basta che la scheda della persona dica
   «In casa» / «At home» (righe IT/EN in `i18n/strings.csv`).
5. **Disegno delle strade** (`render/village_renderer.gd`): caselle strada come terra battuta chiara sotto tutto
   il resto, coerenti con lo stile delle caselle della piazza; nessun nodo per casella (disegno unico o MultiMesh).

## File
Modificabili: "progetto/sim/life/", "progetto/data/life.json", "progetto/render/village_renderer.gd", "progetto/tests/test_house_sprites.gd",
"progetto/render/people_renderer.gd" (o il file che disegna le persone), "progetto/ui/person_card.gd",
"progetto/i18n/strings.csv", "progetto/tests/", "progetto/bench/", "docs/screenshots/".
NON toccare: `progetto/sim/core/`, `progetto/sim/terrain/`, altri blocchi in `progetto/sim/`, `progetto/project.godot`
(se l'editor lo riscrive: `git show HEAD:progetto/project.godot > progetto/project.godot`), `strumenti/`, `COPYRIGHT.md`.

## Vincoli
I blocchi non si chiamano tra loro (eventi e comandi). Determinismo: stesso seme + stessi comandi = stesso mondo
(niente ordine di Dictionary non ordinato nelle scelte). Prestazioni: niente A* per ogni persona a ogni tick; il
banco `bench/run_life_sim.gd -- --years=60 --seed=12345` non deve rallentare più del 15 % (misura prima e dopo).
SPDX AGPL-3.0-or-later; `nice` e `timeout`; niente commit. **Codice entro il passo 25, rapporto con `fine` entro il
passo 110.** Dopo 2 tentativi falliti su una parte: fermati, scrivi cosa hai visto, passa alla successiva.

## Criteri di accettazione
- Tutti i test passano (+ test nuovi in `tests/test_life.gd` o `tests/test_village_paths.gd`):
  1. in 5 anni simulati (seme 12345 e altri 2 semi) **nessuna persona sta mai su una casella struttura** (controllo
     a ogni tick);
  2. ogni porta è raggiungibile dalla piazza; nessuna struttura chiude il passaggio;
  3. «a casa» porta alla porta e mette `indoors`; uscendo `indoors` torna falso;
  4. un salvataggio vecchio (senza porte) si carica e ottiene porte e strade;
  5. determinismo: due corse uguali danno lo stesso mondo.
- `bench/run_life_sim.gd` 60 anni: il villaggio non muore e non esplode (come prima), tempo entro +15 %.
- Foto del gioco vero con `--days=12` a 480×320, 1280×720, 1920×1080 in `docs/screenshots/strade_*.png` (strade
  visibili, nessuno sopra le case).
- Rapporto: regola della porta e delle strade, numeri del banco prima/dopo, cosa non sei riuscito a fare.
