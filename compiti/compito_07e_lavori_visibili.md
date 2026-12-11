# Compito 7e – Lavori veri e visibili: legna, cantiere, raccolta

## Obiettivo (Carmelo 11/12)
«I personaggi devono fare le proprie cose: camminare, raccogliere la legna, costruire…» Oggi le azioni sono
mangiare, raccogliere cibo, dormire, stare in piazza, girare; il cantiere di una casa è solo un conto alla rovescia
e nessuno ci lavora. Serve un villaggio dove **si vede** chi lavora e a cosa.

Prerequisiti già fatti: 7c (strutture solide, porte, strade) e 7d (movimento fluido, `SmoothMotion` con direzione).

## Parti (una alla volta, ognuna verificata prima della successiva)
1. **Legna nella natura** (`sim/nature/`, numeri in `data/nature.json`): le caselle di foresta hanno una scorta di
   legna che ricresce piano (più in primavera/estate, ferma in inverno). Funzioni sullo stesso modello di
   `find_nearest_food` / `harvest` per le piante: `find_nearest_wood(x, y, ...)`, `chop(cell, amount)`. Un bosco
   tagliato troppo si dirada (evento, e il renderer del terreno ne disegna meno alberi: se troppo difficile, solo il
   dato e un'annotazione nel rapporto).
2. **Magazzino della legna** (`sim/life/village.gd`): `wood_stock` accanto a `stock` (cibo), salvato.
3. **Nuove azioni** in `sim/life/` (`ACTION_KEYS`, IA a utilità come le altre, pesi in `data/life.json`):
   - `chop` (tagliare legna): va al bosco più vicino raggiungibile, lavora N tick, porta la legna al magazzino
     (`carried_wood`, come `carried_food`);
   - `build` (costruire): il cantiere ha bisogno di legna (numero nei dati) e di ore di lavoro. Chi costruisce va alla
     **porta** del cantiere (7c) e lavora; i giorni del cantiere scendono solo se qualcuno ci lavora e c'è legna.
     Lavorano i due futuri abitanti e, se il villaggio sta bene, qualche vicino;
   - le azioni si scelgono di giorno; di notte si dorme. Niente lavoro per bambini piccoli (età minima nei dati).
   - **Bilanciamento:** il villaggio non deve morire né esplodere in 60 anni (`bench/run_life_sim.gd`); le case
     devono continuare a nascere (meno in fretta va bene: scrivi i numeri prima/dopo).
4. **Vedere il lavoro** (`render/people_renderer.gd`, con la direzione di `SmoothMotion`): una posa o un piccolo
   oggetto disegnato per azione: ascia che si alza e scende (`chop`), martello (`build`), cesto (`collect`), ciocco
   sulle spalle mentre porta la legna, «zzz» quando dorme fuori casa. Disegno unico, niente nodi per persona. Il
   cantiere si vede crescere (fondamenta → pareti → casa) in base al lavoro fatto (`village_renderer.gd`; se le case
   Kenney hanno pezzi utili in `strumenti/fabbrica_sprite/`, usali, altrimenti disegno a codice).
5. **Leggere il lavoro**: scheda della persona «Taglia legna» / «Costruisce la casa di X» / «Porta legna al
   magazzino» (IT/EN in `i18n/strings.csv`); HUD: legna accanto al cibo; Cronaca: casa finita «costruita da …».

## File
Modificabili: "progetto/sim/life/", "progetto/sim/nature/", "progetto/data/", "progetto/render/", "progetto/ui/",
"progetto/i18n/strings.csv", "progetto/tests/", "progetto/bench/", "docs/screenshots/".
NON toccare: `progetto/sim/core/`, `progetto/sim/terrain/`, `progetto/sim/belief/`, `progetto/sim/persona/`,
`progetto/sim/social/` e `progetto/game/simulation_runner.gd` (li cambia l'altra sessione in parallelo: S1b), `progetto/project.godot` (se
l'editor lo riscrive: `git show HEAD:progetto/project.godot > progetto/project.godot`), `strumenti/`, `COPYRIGHT.md`.

## Vincoli
**Novità dopo la scrittura del compito (11/12 sera):**
- Il 7d è fatto: `render/smooth_motion.gd` (`SmoothMotion`) dà posizione disegnata e direzione di ogni persona;
  pose e oggetti in mano si disegnano lì, non sulla casella.
- S1a è fatto: `sim/persona/` (tratti di carattere). Non serve per il 7e, non toccarlo.
- In `bench/run_life_sim.gd` aggiungi solo colonne nuove in fondo (legna, tagli, lavoro di cantiere): l'altra
  sessione ci aggiunge 2 righe per il blocco sociale e uniremo a mano.
- **Regola nuova in CLAUDE.md (futuro giocatore e multiplayer):** le azioni nuove (`chop`, `build`) vengono scelte
  in un punto solo, che può ricevere anche un comando dall'esterno (`apply_command`) al posto della decisione
  automatica. Basta che la scelta passi da una funzione unica con l'azione come dato; non serve il giocatore ora.
Blocchi separati: vita e natura parlano come già fanno per le piante (stesso schema), nessun accesso nuovo diretto.
Determinismo e salvataggi (anche quelli vecchi: legna e azioni nuove con valori di partenza). Regole di `CLAUDE.md`
su caselle (strutture solide, porte, strade) e movimento fluido. Prestazioni: niente ricerca su tutta la mappa per
persona a ogni tick (cache come `_food_cache`). SPDX AGPL-3.0-or-later; `nice` e `timeout`; niente commit.
**Codice entro il passo 25, rapporto con `fine` entro il passo 120.** Dopo 2 tentativi falliti su una parte:
fermati, scrivi cosa hai visto, passa alla successiva.

## Criteri di accettazione
- Tutti i test passano + test nuovi: taglio e ricrescita della legna; la legna arriva al magazzino; un cantiere
  senza legna o senza lavoratori non avanza; con legna e lavoratori finisce; nessun bambino sotto l'età minima
  lavora; salvataggio vecchio caricabile; determinismo.
- `bench/run_life_sim.gd` 60 anni su 3 semi: villaggio vivo, case nuove, tempo entro +20 % (numeri prima/dopo).
- Foto del gioco vero con `--days=12` a 480×320 e 1280×720 in `docs/screenshots/lavori_*.png` dove si vedono
  qualcuno che taglia legna, qualcuno che costruisce, un cantiere a metà.
- Rapporto: azioni nuove e pesi, bilanciamento, cosa non sei riuscito a fare.
