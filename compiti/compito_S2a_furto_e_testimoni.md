# Compito S2a – Furto, testimoni e ricordo (TRADUZIONE di Veloren rtsim, GPL-3.0-or-later)

Primo pezzo di S2 (`ANALISI_SOCIETA.md` §4). **Regola di Carmelo: non inventare logica, tradurre quella che già
funziona.** Qui si traduce il sistema dei «rapporti» (reports) e delle opinioni (sentiments) di **Veloren**
(rtsim, GPL-3.0-or-later, compatibile con la nostra AGPL-3.0-or-later). Il direttore ha letto i sorgenti il
12/12/2026; qui sotto c'è la logica esatta (non serve aprire il repository). In testa ai file nuovi o modificati,
dopo la riga SPDX, scrivi:
`# Logica dei testimoni adattata da Veloren rtsim (c) Veloren contributors, GPL-3.0-or-later (vedi COPYRIGHT.md).`

**Cosa NON c'è in Veloren (e quindi NON si fa qui):** le persone che decidono da sole di rubare (in Veloren ruba solo
il giocatore), il pettegolezzo, la punizione del capo. In questo compito il furto avviene **solo con un comando**
(come il giocatore di Veloren: è la strada già prevista per «vivi un personaggio»). Non aggiungere scelte automatiche.

## La logica di Veloren da tradurre
File originali: `rtsim/src/rule/report.rs` (`on_theft`), `rtsim/src/data/report.rs` (`remember_for`, `cleanup`),
`rtsim/src/rule/npc_ai/mod.rs` (`check_inbox`, ramo `ReportKind::Theft`), `rtsim/src/data/sentiment.rs`
(`change_by`, soglie).
1. **Evento di furto** (`on_theft`): si prendono TUTTI gli attori entro un raggio di **24** dal punto del furto
   (distanza in linea d'aria, niente linea di vista, niente probabilità). Se ce n'è almeno uno si crea un
   **rapporto** `Theft {thief, site, sprite}` con l'ora; ognuno dei vicini lo riceve.
2. **Reazione del testimone** (`check_inbox`): un rapporto già conosciuto si ignora (`known_reports`). Se il furto è
   avvenuto nel villaggio dove il testimone abita (`ctx.actor.home == site`), la sua opinione sul ladro cambia con
   `change_by(-0.2, ENEMY)` dove `ENEMY = -0.6`; il rapporto entra in `known_reports`. Se dal furto sono passati
   meno di 300 secondi di gioco, il testimone dice una frase al ladro («witness_theft»).
3. **`change_by(change, cap)`:** opinione = opinione + change, ma non oltre `cap` (per un cambio negativo: non
   sotto `-|cap|`). Scala dell'originale −1…1.
4. **Ricordo** (`remember_for`): un rapporto di furto si ricorda **1,5 giorni di gioco**, poi `cleanup` lo cancella.

## Ponti nostri (dichiarati, minimi)
- **Scala:** la nostra opinione è `reputation` del blocco `social` (−100…100), quindi −0,2 → **−20** e −0,6 →
  **−60**. Il cambio va sulla **base** della reputation del rapporto testimone→ladro (se il rapporto non c'è, si
  crea, solo in quel senso, con `interaction_score` 0). Ponte: se la base è già sotto −60 **non viene alzata**
  (in Veloren il `max` la alzerebbe: è chiaramente un effetto non voluto, lo dichiariamo).
- **Raggio:** 24 caselle (`witness_radius` in `data/social.json`), distanza euclidea fra caselle.
- **Testimoni:** tutte le persone vive entro il raggio, tranne il ladro (in Veloren il ladro riceve il suo
  rapporto: non ha senso, lo escludiamo). La vittima conta come testimone se è nel raggio (lo è sempre: è vicina).
- **Villaggio:** oggi c'è un solo villaggio, quindi la condizione «stesso villaggio» vale per tutti; scrivila
  comunque come funzione (`_same_home(witness, report)` che oggi dà vero) con un commento.
- **Ora:** 1,5 giorni = `1.5 * WorldClock.TICKS_PER_DAY` tick (`theft_memory_days` nei dati). I 300 secondi sono meno
  di un tick (un tick = 10 minuti): da noi la frase c'è sempre, perché il blocco reagisce nello stesso passo.
- **Il furto (comando `life_steal`, nel blocco vita):** `args {thief, victim}`. Valido solo se entrambi vivi,
  diversi, a distanza ≤ 1 casella (anche in diagonale) e se la vittima porta cibo (`carried_food > 0`). Il ladro
  prende `min(cibo della vittima, posto libero = carry_capacity − suo cibo)`; se il posto libero è 0 il comando è
  falso. Evento `theft` con `subject` = ladro e dati `{command_id, victim, amount, x, y}` (x, y = casella del ladro).
  Segui lo schema di `COMMAND_HEAL/HARM/KILL` in `apply_command`.

## Cosa scrive il blocco social
- Legge gli eventi `theft` come già legge `birth` e `couple` (`events.since_id`).
- Tabella compatta dei rapporti di furto: id, ladro, vittima, tick, x, y (Packed*Array), salvata; cancellata dopo
  `theft_memory_days`. Per ogni persona l'elenco dei rapporti conosciuti (`known_reports`) per non contarli due volte.
- Per ogni rapporto di testimone→ladro un contatore `thefts_seen` (tabella parallela come `_rel_passive`, salvata)
  che entra nelle cause: `cause` del `relation_changed` aggiunge `"theft_seen xN -20"`.
- Un evento `theft_witnessed` con `subject` = ladro e dati `{report, victim, witnesses: [id…] (per id crescente)}`.
- Funzioni pubbliche nuove: `thefts_known_by(person) -> Array[Dictionary]` (rapporti ancora ricordati che la
  persona conosce: `{report, thief, victim, tick}`), `thefts_seen(witness, thief) -> int`.

## File
Modificabili: "progetto/sim/social/social_system.gd", "progetto/data/social.json",
"progetto/sim/life/life_system.gd" (SOLO il comando `life_steal` e la sua costante; niente altro),
"progetto/tests/test_theft.gd" (nuovo).
NON toccare: `ui/`, `i18n/`, `render/`, `sim/core/`, `sim/persona/`, `sim/belief/`, `project.godot`, `COPYRIGHT.md`.
(Un'altra persona lavora in `ui/` e `i18n/` nello stesso momento.)

## Vincoli
SPDX AGPL-3.0-or-later + riga dei crediti di Veloren; determinismo (niente casualità nuova: questo compito non ne
usa; ordine per id, mai ordine di Dictionary); salvataggi vecchi senza le tabelle nuove si caricano; `nice` e
`timeout`; niente commit. **Codice entro il passo 25, rapporto con `fine` entro il passo 100.** Dopo 2 tentativi
falliti: fermati e scrivi.

## Test (`tests/test_theft.gd`) e criteri di accettazione
1. Comando: valido tra vicini con cibo; falso se lontani (> 1), se la vittima non ha cibo, se ladro = vittima, se
   il ladro è pieno; la quantità passa dalla vittima al ladro.
2. Testimoni: una persona a 24 caselle vede, una a 25 no; il ladro non è fra i testimoni; la vittima sì.
3. Opinione: un testimone senza rapporto passa a −20 verso il ladro; tre furti → −60, il quarto resta −60; una
   base già a −80 non sale.
4. Lo stesso rapporto non si conta due volte (rielaborare gli eventi non cambia niente).
5. Dopo 1,5 giorni il rapporto sparisce da `thefts_known_by`; prima c'è.
6. `relation_changed` con la causa del furto quando l'etichetta cambia (es. conoscente → antipatia).
7. Determinismo, salva/ricarica a metà → stesso hash; salvataggio senza le tabelle nuove → si carica.
8. Suite completa 0 falliti (`godot --headless --path progetto -s res://tests/run_tests.gd`).
9. Rapporto onesto: cosa è tradotto, cosa è ponte nostro, cosa manca.
