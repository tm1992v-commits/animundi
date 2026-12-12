# Compito S2b – Vedere e provare il furto (interfaccia)

Il blocco `social` ora sa del furto (compito S2a, Veloren): comando `LifeSystem.COMMAND_STEAL` (`life_steal`,
args `thief`, `victim`), eventi `theft` (subject = ladro; `victim`, `amount`, `x`, `y`) e `theft_witnessed`
(subject = ladro; `report`, `victim`, `witnesses`), funzioni `thefts_known_by(person)`, `thefts_seen(witness, thief)`,
causa `"theft_seen xN -20"` nei `relation_changed`. Leggi le funzioni pubbliche, non cambiare `sim/`.
Scopo: **Carmelo deve poter provare il furto nel gioco e vedere cosa succede.**

## Obiettivo
1. **Pulsante «Fai rubare» / «Make steal»** nella scheda persona, nella fila dei poteri (stesso stile e stesse regole
   di `Ferisci`/`Elimina`: spento per i morti, scritta in basso dopo l'uso come per gli altri poteri). Al tocco: fra
   le persone vive a distanza ≤ 1 casella (anche in diagonale, posizione da `person_info`) che portano cibo
   (`person_info` → campo del cibo portato: cercalo; se non c'è nella scheda, usa `life.population.carried_food`)
   sceglie quella con **id più basso** e manda `world.commands.push(LifeSystem.COMMAND_STEAL, {thief, victim}, tick)`.
   Se nessuno è vicino con del cibo il pulsante è spento e una riga piccola dice «Nessuno vicino con del cibo».
   Il pulsante deve restare visibile senza scorrere come gli altri poteri (`tests/check_power_click.gd` resta OK;
   aggiungi lì il nuovo pulsante se il test elenca i pulsanti).
2. **Cronaca** (`ui/text_format.gd`): `theft_witnessed` entra nella Cronaca: «Anna Rossi ha rubato 5 di cibo a Luca
   Bianchi; l'hanno vista in 4» (EN «Anna Rossi stole 5 food from Luca Bianchi; 4 people saw it»; con 1 testimone
   «l'ha vista una persona»; maschile/femminile del ladro con `UIText.gendered`). `amount` si prende dall'evento
   `theft` con id = `report`.
3. **Perché** (`relation_why`): la causa `theft_seen xN -20` diventa «dopo averlo visto rubare N volte» / «after
   seeing them steal N times» (N = 1: «una volta» / «once»).
4. **Libro degli interventi:** il furto chiesto dal dio va nel Libro come gli altri poteri (`BOOK_TYPES`), con testo
   «Hai fatto rubare Anna Rossi a Luca Bianchi».
5. Testi nuovi in `i18n/strings.csv` IT/EN e nel manifesto `ALL_KEYS`; rigenera le traduzioni con
   `godot --headless --path progetto --import`.

## File
Modificabili: "progetto/ui/person_card.gd", "progetto/ui/text_format.gd", "progetto/i18n/strings.csv",
"progetto/i18n/strings.it.translation", "progetto/i18n/strings.en.translation", "progetto/tests/test_theft_ui.gd"
(nuovo), "progetto/tests/check_power_click.gd" (solo per aggiungere il nuovo pulsante), "docs/screenshots/" (foto).
NON toccare: `sim/`, `render/`, `data/`, `project.godot`.

## Vincoli
Nessuna ricostruzione dei nodi a ogni aggiornamento (`_signature_of`: aggiungi lo stato del pulsante); funziona col
dito; da 480×320 a 1920×1080. SPDX AGPL-3.0-or-later; `nice` e `timeout`; niente commit. **Codice entro il passo 25,
rapporto con `fine` entro il passo 100.**

## Test e criteri di accettazione
1. `tests/test_theft_ui.gd`: con due persone vicine e cibo, il pulsante è acceso e il tocco manda il comando giusto
   (dopo un tick il cibo è passato); senza nessuno vicino è spento con la riga di spiegazione; per un morto è spento.
2. Testo della Cronaca IT/EN (1 e più testimoni, ladro uomo e donna); testo del «perché» con N = 1 e N = 3; voce nel
   Libro degli interventi.
3. Suite completa 0 falliti; `tests/check_power_click.gd` OK.
4. Foto del gioco vero con la scheda aperta e il pulsante visibile a 480×320 e 1280×720 in
   `docs/screenshots/furto_*.png`.
5. Rapporto onesto con cosa si vede e cosa no.
