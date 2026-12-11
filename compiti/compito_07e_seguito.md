# Compito 7e – seguito (dal direttore Opus)

Hai finito i passi senza rapporto. Ho controllato io: il codice c'è (legna nella natura, `chop`/`build`, pose,
scheda, HUD), il progetto compila e **283/283 test passano** dopo aver rigenerato le traduzioni
(`strings.*.translation`: il testo `hud_stats` ora ha 3 numeri, i file compilati erano vecchi; li ho rigenerati io,
non serve rifarlo). Manca ancora questo, in quest'ordine:

1. **Test nuovo `progetto/tests/test_wood_work.gd`** (passo 1-20), almeno:
   - una casella di foresta ha legna all'inizio; `chop` la toglie e la legna ricresce con le stagioni;
   - una persona che taglia porta la legna al magazzino e `wood_stock` sale;
   - un cantiere senza legna non avanza; con legna e lavoro alla porta avanza e diventa casa;
   - stessa storia con lo stesso seme (hash dello stato uguale ripetendo) e «salva e riprendi» uguale;
   - un salvataggio di prima del 7e (senza legna) si carica con valori di partenza;
   - le azioni `chop` e `build` passano dalla funzione unica che può ricevere un comando (`apply_command`).
2. **Banco** (`progetto/bench/run_life_sim.gd`): aggiungi **in fondo** alle colonne per anno `legna` (scorta del
   magazzino), `tagli` (legna tagliata nell'anno) e `lavoro_cantiere` (tick di costruzione nell'anno). Non toccare
   il resto del file: l'altra sessione ci aggiunge righe sue.
3. **Foto** in `docs/screenshots/`: `lavori_1280x720.png` e `lavori_480x320.png` con
   `godot --path progetto -- --screenshot=… --size=… --days=20 --hour=10 --zoom=6 --select=nearest` (la persona
   più vicina alla piazza con la scheda aperta). Devono vedersi almeno una persona con l'ascia vicino al bosco o
   una che costruisce al cantiere.
4. **Rapporto con `fine` entro il passo 70**: cosa fa ogni azione, i numeri del banco (te li do io sotto, non
   rifarlo se il tempo non basta), cosa non hai verificato.

Numeri del banco 60 anni misurati da Opus sul tuo codice (3 semi in parallelo, quindi i ms/anno sono gonfiati):
vedi in fondo, aggiunti dal direttore.

## File
Modificabili: "progetto/tests/", "progetto/bench/run_life_sim.gd" (solo colonne in fondo), "docs/screenshots/",
e piccole correzioni in "progetto/sim/life/", "progetto/sim/nature/", "progetto/render/", "progetto/ui/" se un
test trova un errore vero (scrivilo nel rapporto). NON toccare `progetto/sim/persona/`, `progetto/sim/social/`,
`progetto/game/simulation_runner.gd`, `progetto/project.godot`, `progetto/i18n/*.translation`.

## Numeri del banco (direttore)
| seme | vivi | fame | case | cibo anno 30 | cibo anno 60 |
|---|---|---|---|---|---|
| 12345 | 58 | 0 | 21 | 624 | 218 |
| 777 | 61 | 0 | 21 | 1066 | 68 |
| 2026 | 63 | 0 | 24 | 524 | **16** |
Prima del 7e: 64/57/67 vivi, 29/27/29 case. Il villaggio è vivo, ma **il cibo a fine corsa è quasi a zero**:
probabilmente troppi tagliano legna invece di raccogliere. Se resta tempo dopo i punti 1-3, prova ad abbassare
`chop_weight` o a far tagliare solo quando un cantiere aspetta legna, e riporta il cibo all'anno 60 (≥ 300 su
tutti e tre i semi) senza perdere case. Il punto 4 (rapporto) ha comunque la precedenza.
