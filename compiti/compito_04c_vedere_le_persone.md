# Compito 4c – Vedere e seguire le persone, primi poteri, due lingue, stagioni senza scatti

## Divisione in due parti (direttore)
- **PARTE 1 (questa sessione)**: punti 1 (disegno: case, piazza, magazzino, piante nello stile approvato, persone), 2
  (stagioni senza scatti, O1) e 5 solo per `--days=N` e `--select=nearest` (senza scheda: basta evidenziare la persona).
  Test della parte 1 in `tests/test_people_render.gd`. **Codice entro il passo 25, rapporto entro il passo 110.**
- **PARTE 2**: punti 3, 4, il resto del 5 e il 6. La parte 1 è FATTA e verificata dal direttore (167 test): non
  rifarla. In più: (a) all'avvio la camera parte **centrata sulla piazza del villaggio** con uno zoom in cui le persone
  si vedono (circa 2.5 su 1280×720, adattato alla finestra); il pulsante «Isola intera» la riporta alla vista
  d'insieme; (b) modalità foto `--zoom=Z`. Test in `tests/test_people_ui.gd`. **Codice entro il passo 25, rapporto
  entro il passo 110.**
Nota: le API di `LifeSystem` sono `alive_ids, alive_count, person_info, person_at, nearest_person, houses,
village_info, stats`; la natura ha `plant_count, plant_position, plant_food` (tabella) e `max_food`.

## Obiettivo
Domattina Carmelo fa la prima partita di prova: deve **vedere** il villaggio vivere, toccare una persona e leggerne
la vita, seguirla, usare i primi poteri divini e leggere la cronaca e il Libro degli interventi. In italiano o inglese.

## Leggi prima
`../CLAUDE.md`, `../OTTIMIZZAZIONI.md` (O1, R8), `sim/life/*` (API pubbliche di LifeSystem), `sim/nature/*`,
`render/*`, `ui/*`, `scenes/main.gd`, `../esempi/esempio_stile_01.py` (figurine delle persone, case con tetto rosso e
ombra, cervi: stesso stile).

## Cosa fare
1. **Disegno** (`render/`):
   - `render/village_renderer.gd`: case (come l'esempio: pareti chiara/scura, tetto a due falde, finestra gialla che
     si accende di notte), piazza (lastricato chiaro), magazzino (con un mucchio che cresce con la scorta), cespugli
     di bacche della natura (pallini rossi quando hanno cibo, niente in inverno).
   - `render/people_renderer.gd`: figurine come l'esempio (corpo col colore dell'azione o del ruolo, testa color
     pelle, ombra), bambini più piccoli, anziani un po' più chiari; dondolio quando camminano (animazione da codice,
     con un hash puro per variare). Le posizioni si leggono ogni fotogramma con interpolazione morbida tra un tick e
     l'altro. Disegno efficiente (una `MultiMeshInstance2D` o un `_draw` per gruppo); ordine di profondità coerente
     col terreno (le persone dietro una collina non devono apparire davanti). Spiega nel rapporto come lo garantisci.
   - Persona selezionata evidenziata (anello o freccia sopra la testa).
2. **Stagioni senza scatti (O1)**: al cambio di stagione `terrain_renderer` ricostruisce **al massimo 2 chunk per
   fotogramma** finché non ha finito (prima i chunk visibili). Misura prima/dopo con uno script in `/tmp/` che avvia la
   scena a 1000x per 20 s (fotogrammi oltre 33 ms) e riporta i numeri.
3. **Interfaccia** (`ui/`), sempre adattiva e utilizzabile col dito (regole del progetto):
   - Tocco/clic: prima cerca una persona vicina al punto (`nearest_person`), altrimenti la casella.
   - **Scheda persona**: nome, età, sesso, salute e bisogni come barre, cosa sta facendo, casa; famiglia (genitori,
     partner, figli, fratelli) come **pulsanti** che aprono la scheda di quel parente; **biografia** (eventi della
     persona dall'EventLog, in parole: «Nata in primavera dell'anno 1», «Si è unita a …», «Ha avuto un figlio: …»,
     «Morta di vecchiaia a 63 anni»). Per i morti la scheda resta consultabile.
   - Pulsante **Segui**: la camera segue la persona (si interrompe trascinando la mappa).
   - **Poteri** nella scheda: Guarisci, Ferisci, Elimina (quest'ultimo chiede conferma). Mandano i comandi
     `life_heal`, `life_harm`, `life_kill` con `world.commands.push(...)`.
   - **Cronaca**: pannello apribile con gli ultimi eventi del mondo in parole (nascite, morti, coppie, case), i più
     recenti in alto; toccando un evento con una persona si apre la sua scheda.
   - **Libro degli interventi**: pannello apribile con gli interventi divini (eventi `divine_*` e comandi applicati):
     cosa, quando (data di gioco), su chi, e le conseguenze dirette (es. dopo «Elimina» la morte; dopo «Guarisci» la
     salute prima/dopo). Le conseguenze lontane arriveranno in futuro: lascia una sezione «Conseguenze successive»
     vuota con la nota «in arrivo» / «coming soon».
   - Barra in alto: popolazione viva e scorta di cibo accanto alla data.
   - In modalità compatta (< 800 px) le schede occupano tutto lo schermo con un pulsante «×» grande.
4. **Due lingue (R8)**: tutti i testi dell'interfaccia passano da `tr()`; traduzioni in `i18n/strings.csv` (formato
   CSV di Godot: `keys,it,en`) registrate in `project.godot`; lingua predefinita dalla lingua del sistema (italiano se
   è italiano, altrimenti inglese); scelta Italiano/English nel menu, ricordata in `user://settings.cfg`. Anche i nomi
   delle stagioni, dei biomi, delle azioni, delle cause di morte e le frasi della biografia/cronaca.
5. **Modalità foto**: aggiungi `--select=nearest` (seleziona la persona più vicina alla piazza e apre la scheda),
   `--panel=chronicle|book` (apre il pannello) e `--lang=it|en`, `--days=N` (fa avanzare il mondo di N giorni prima della
   foto, senza disegnare), così il direttore fotografa la scheda e i pannelli.
6. **Test** (`tests/test_people_ui.gd`): le frasi della biografia per ogni tipo di evento esistono in it ed en; ogni
   chiave usata con `tr()` esiste nel CSV (scansione dei file `ui/` e `render/`); la selezione preferisce la persona
   alla casella; i poteri mandano il comando giusto; la ricostruzione graduale delle stagioni finisce entro
   `ceil(16/2)` fotogrammi e non cambia lo stato del mondo.

## Piante (stile approvato da Carmelo 11/12: `../esempi/esempio_piante.py` e `.png`)
Cespugli di bacche e alberi da frutto come nell'esempio, nelle 4 stagioni (fiori in primavera, frutti in estate,
pochi in autunno, spogli con neve in inverno); una pianta senza cibo non mostra frutti.

## Carico leggero (obbligatorio: il gioco deve girare su Raspberry Pi)
- Le piante si disegnano **dentro la mesh del loro chunk** (come gli alberi del terreno), non come nodi: si ridisegna
  un chunk solo quando cambia la stagione o il cibo di una sua pianta passa da «con frutti» a «senza» (chunk sporco),
  al massimo 2 chunk per fotogramma.
- Case, piazza e magazzino: anche loro statici, ridisegnati solo quando cambiano.
- Persone: un solo disegno per tutte (MultiMesh o un `_draw`), e **solo quelle dentro lo schermo**; nessun nodo per persona.
- Nessun lavoro a ogni fotogramma per ciò che non si muove.
- Misura nel rapporto (script in `/tmp/`, scena a 1000x per 20 s, con persone): FPS medi, fotogrammi oltre 33 ms,
  ms medi del disegno delle persone. Confronta con la misura senza persone di prima (56 FPS, 6 scatti).

## Vincoli
Scrivi solo in `render/`, `ui/`, `scenes/`, `i18n/`, `tests/test_people_ui.gd`, `project.godot` (solo
localizzazione). Non toccare `sim/`, `data/`, `bench/` (se serve una funzione in `sim/life`, scrivilo nel rapporto e
arrangiati con le API esistenti). SPDX, tipi statici, nessun asset esterno. Comandi Godot con `timeout` e `nice`;
dopo classi nuove: `timeout 120 nice $GODOT --headless --path . --editor --quit`. Non aprire finestre.

## Prove
1. Tutti i test passano, nessun ERROR/WARNING. 2. `--quit-after 300` pulito. 3. Misura O1 prima/dopo nel rapporto.
