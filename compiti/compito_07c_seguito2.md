# Compito 7c – seguito 2: riequilibrare il villaggio (dal direttore)

Ho controllato: 258/258 test, foto belle (case distanziate, porte davanti, strade). Il lavoro è salvato sul ramo
`compito-7c`. **Resta da fare l'equilibrio**: con le regole nuove il villaggio crolla (banco 60 anni seme 12345:
12 vivi, 48 morti di fame, 8 case contro 17). Inoltre, a `--days=12` il cibo in magazzino è 1253 contro 1753 di
prima: **la raccolta rende meno già nei primi giorni**, quindi la causa non sono solo le case.

## Ordine (fermati e verifica dopo ognuno; a ogni `fine` il progetto compila e i test passano)
1. **Banco adattato:** `bench/run_life_sim.gd`, percorsi di prova dalle porte (non più «0 percorsi»). Aggiungi una
   stampa per anno: vivi, case, cantieri, scorta di cibo, morti per fame, **coppie senza casa**, **cantieri
   rifiutati per mancanza di posto** (contatore nuovo, solo misura).
2. **Diagnosi prima di regolare** (scrivila nel rapporto con i numeri): perché il cibo cala nei primi 12 giorni?
   Candidati: viaggi più lunghi per la porta del magazzino, persone che si bloccano (obiettivi irraggiungibili
   ricordati per tutto il giorno), percorsi peggiori per il peso strada < 1, `indoors` che non si azzera, chi
   dorme alla porta e occupa. Misura, non indovinare: confronta con `git stash` o con un worktree di `main`
   in `/tmp` (poi toglilo con `git worktree remove`).
3. **Correggi la causa del cibo**, poi **il posto per le case**: le coppie devono trovare terra. Opzioni:
   allargare `house_max_distance` quando il villaggio cresce, rispetto solo sul lato porta, la piazza come centro
   ma non come unico ancoraggio (case anche vicino alle strade esistenti). Numeri in `data/life.json`.
4. **Peso strada:** passa alla forma ammissibile (caselle normali 1,6, strada 1,0, nessun peso < 1) se non
   peggiora il banco; scrivi i numeri.
5. **`structures_version`** al posto della scansione del cammino in `_route_usable`, come chiesto prima.

## Criteri di accettazione
- Banco 60 anni su **3 semi** (12345, 777, 2026): in ognuno a fine corsa ≥ 35 vivi, morti di fame ≤ 5,
  ≥ 12 case, case nuove anche dopo l'anno 30; tempo per anno non oltre 5500 ms (prima 5496).
- A `--days=12` seme 12345 il cibo in magazzino è almeno 1600.
- Tutti i test passano (compreso `test_village_paths.gd`, senza indebolirlo).
- Nuova foto `docs/screenshots/strade_1280x720.png` a `--days=60` (villaggio cresciuto) oltre a quella a 12 giorni.

## File
Gli stessi del compito 7c, più "progetto/bench/". NON toccare `progetto/sim/core/`, `progetto/sim/terrain/`,
`progetto/project.godot`, `strumenti/`, `COPYRIGHT.md`. Niente commit (il ramo lo gestisce il direttore).
**Codice entro il passo 25, rapporto con `fine` entro il passo 130.**
