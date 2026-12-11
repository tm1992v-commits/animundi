# Compito 7e – seguito 2 (dal direttore Opus)

Bel rapporto, grazie. Ho verificato: **294/294 test**. Ho corretto io un difetto vecchio della modalità foto
(`scenes/main.gd`, `_apply_photo_time`: tornava al giorno 1 della stagione; ora tiene il giorno raggiunto con
`--days`). Non toccarlo.

Banco 60 anni sul tuo codice finale (3 semi in parallelo, ms gonfiati):
| seme | vivi | fame | case | cibo anno 60 | legna anno 60 | tagli (tutti gli anni) |
|---|---|---|---|---|---|---|
| 12345 | 50 | 0 | 21 | 561 | 80 | **0** |
| 777 | 50 | 0 | 22 | 413 | 40 | **0** |
| 2026 | 74 | **15** | 32 | **2** | 54 | **0** |

Le foto `lavori_*.png` erano al giorno 20: nessun cantiere ancora, legna ferma a 30, nessuna ascia visibile. Anche
a 250 giorni la legna è 30. Tre problemi, in quest'ordine:

1. **La colonna `tagli` è sempre 0** in tutti gli anni, eppure la legna del magazzino cambia (30 → 34 → 116 …) e
   le case si costruiscono (8 → 21). O il taglio non avviene davvero (e allora da dove arriva la legna? le case
   si fanno senza legna?) o il contatore non si aggiorna. **Scopri quale con una misura** (un test o una stampa
   temporanea che poi togli): quante volte si chiama `_chop_here`, quante volte `chop` restituisce più di 0, quanta
   legna consumano le case. Correggi la causa vera e aggiungi un test: «in 3 anni simulati sul seme 12345 almeno
   una casa si costruisce, e la legna tagliata è almeno quella consumata dai cantieri».
2. **Fame sul seme 2026** (15 morti, cibo 2 all'anno 60). Il cibo d'estate tocca il tetto `stock_capacity` 2600
   e d'inverno arriva a zero: con 70+ persone il magazzino fisso non basta per l'inverno. Proposta: la capienza
   cresce con il villaggio, per esempio `stock_capacity` + `stock_capacity_per_house` × case (numero in
   `data/life.json`, scegli tu misurando). Accettazione: 3 semi, anno 60, **0-3 morti di fame**, ≥ 35 vivi,
   ≥ 15 case, cibo all'anno 60 ≥ 300. Lancia i semi **uno alla volta** (in parallelo i tempi non valgono), con
   `nice`.
3. **Foto con il lavoro che si vede**: trova dal banco un anno con `lavoro_cantiere` > 0 e rifai
   `docs/screenshots/lavori_1280x720.png` e `lavori_480x320.png` con `--days=` di quell'anno (dentro un giorno
   in cui si lavora: ora 10), `--zoom=` più vicino se serve. Nel rapporto scrivi giorno e zoom usati.
4. **Rapporto con `fine` entro il passo 70**, con i numeri veri dei 3 semi.

## File
Modificabili: "progetto/sim/life/", "progetto/sim/nature/", "progetto/data/", "progetto/tests/",
"progetto/bench/run_life_sim.gd" (solo le tue colonne), "docs/screenshots/".
NON toccare `progetto/sim/persona/`, `progetto/sim/social/`, `progetto/game/simulation_runner.gd`,
`progetto/scenes/main.gd`, `progetto/project.godot`, `progetto/i18n/*.translation`.
