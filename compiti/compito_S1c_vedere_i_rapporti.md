# Compito S1c – Vedere carattere e rapporti (scheda persona e Cronaca)

Terzo passo del sistema sociale (`ANALISI_SOCIETA.md` §2.6: «una storia che non si vede non esiste»). Usa i
blocchi `persona` (S1a) e `social` (S1b): leggi le loro funzioni pubbliche, non cambiarli.

## Obiettivo
1. **Scheda persona** (`ui/person_card.gd`), nuova sezione «Carattere» sotto Fede/Paura (stesso stile della
   sezione credenze, `_build_belief` è il modello): i tratti della persona (blocco `persona`, `traits_of`) come
   etichette con il nome tradotto (es. «Compassionevole · Avventuroso · Calmo»), che vanno a capo sugli schermi piccoli.
2. **Sezione «Rapporti»**: fino a 5 righe ordinate per |opinione| (prima famiglia esclusa, la famiglia c'è già):
   nome, etichetta (Conoscente/Amico/Buon amico/Migliore amico/Antipatia/Rivale/Nemico, maschile/femminile con `UIText.gendered`), un
   pallino colorato (verde/grigio/rosso) e, se il rapporto NON è reciproco, una piccola nota «(non ricambiato)» /
   «(one-sided)». Toccare una riga seleziona quella persona (stesso comando/segnale usato oggi per selezionare,
   cercalo in `person_card.gd` o nel chiamante). Pulsanti e righe grandi abbastanza per il dito.
3. **Cronaca** (`ui/text_format.gd`, `is_chronicle_event` e `event_entry`): l'evento `relation_changed` entra nella
   Cronaca solo per `best_friend`, `enemy` (gli altri troppi): «Anna Rossi e Luca Bianchi sono diventati migliori
   amici» / «Anna Rossi considera Luca Bianchi un nemico» (a senso unico: si dice chi lo pensa). Più un «perché»
   corto dai dati `cause` (es. «dopo 14 incontri, caratteri simili»).
4. Tutti i testi nuovi in `i18n/strings.csv` IT/EN.

## File
Modificabili: "progetto/ui/person_card.gd", "progetto/ui/text_format.gd", "progetto/i18n/strings.csv",
"progetto/tests/test_social_ui.gd" (nuovo), "docs/screenshots/" (foto).
NON toccare: `sim/` (tutto), `render/`, `project.godot`.

## Vincoli
Interfaccia: nessuna ricostruzione dei nodi a ogni aggiornamento (oggi la scheda aggiorna i valori senza ricreare:
mantieni questo schema, `_signature_of`), funziona col dito, da 480×320 a 1920×1080. SPDX AGPL-3.0-or-later;
`nice` e `timeout`; niente commit. **Codice entro il passo 25, rapporto con `fine` entro il passo 100.**

## Test e criteri di accettazione
1. `tests/test_social_ui.gd`: la scheda di una persona con amici/rivali mostra le righe giuste e l'etichetta giusta;
   il testo della Cronaca per `best_friend` ed `enemy` in IT e EN; un rapporto non reciproco ha la nota.
2. Suite completa 0 falliti; `tests/check_power_click.gd` ancora OK (i pulsanti dei poteri non si spostano fuori vista).
3. Foto del gioco vero (`--days=400` o quanto serve perché nascano amici/rivali) con la scheda aperta a 480×320,
   800×480, 1280×720, 1920×1080 in `docs/screenshots/rapporti_*.png`.
4. Rapporto onesto con cosa si vede e cosa no.
