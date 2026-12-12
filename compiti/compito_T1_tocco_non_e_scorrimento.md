# Compito T1 – Un dito che scorre non deve cliccare (pulsanti nei pannelli)

**Difetto segnalato da Carmelo (12/12):** se il dito parte su un pulsante dentro un pannello che scorre (scheda della
persona: poteri, righe dei rapporti, parenti; Cronaca; Libro) e poi si muove per scorrere, al rilascio il pulsante
scatta lo stesso. Con «Elimina» o «Fai rubare» è grave. Sulla mappa invece va già bene: `ui/touch_gestures.gd`
considera tocco solo un dito che si è mosso meno di `TAP_MAX_DISTANCE` (12 px × scala) e in meno di 300 ms.

## Obiettivo
Correzione **generale, una volta sola**, nel componente base dei pulsanti (`ui/ui_panel.gd`, `make_button` /
`make_square_button`, e quindi anche `_action_button` della scheda, che li usa — verifica). Regola:
1. Alla pressione (tocco o clic) si ricorda il punto.
2. Se prima del rilascio il dito/mouse si sposta oltre `TouchGestures.TAP_MAX_DISTANCE × scala` dal punto di partenza,
   la pressione è annullata: al rilascio **nessun** `pressed`, e il pulsante torna non premuto.
3. Lo spostamento deve **far scorrere** il `ScrollContainer` che contiene il pulsante (se c'è): trascinare sopra un
   pulsante deve scorrere come trascinare sullo spazio vuoto. Usa quello che offre Godot 4.7 (`ScrollContainer`
   `scroll_deadzone`, propagazione degli eventi, `follow_focus`…) se basta; altrimenti scorri a mano il contenitore
   più vicino. Prima prova e descrivi cosa fa Godot da solo (senza modifiche) con un test, poi correggi.
4. Il tocco breve e fermo resta un clic normale; i pulsanti spenti restano spenti; tastiera/joypad invariati.
Scrivi la soglia una volta sola (riusa la costante di `touch_gestures.gd`, non un numero nuovo).

## File
Modificabili: "progetto/ui/ui_panel.gd", "progetto/ui/person_card.gd" (solo se serve per usare il componente base),
"progetto/ui/chronicle_panel.gd" (idem), "progetto/ui/hud.gd" (idem), "progetto/tests/test_touch_scroll.gd" (nuovo),
"progetto/tests/check_power_click.gd" (aggiungi il controllo con l'input vero).
NON toccare: `sim/`, `render/`, `data/`, `i18n/`, `project.godot`.

## Vincoli
Niente toppe per un solo pulsante; SPDX AGPL-3.0-or-later; `nice` e `timeout`; niente commit. **Codice entro il passo
25, `fine` entro il passo 100.**

## Test e criteri di accettazione
1. `tests/test_touch_scroll.gd`, con eventi veri (`InputEventScreenTouch`/`InputEventScreenDrag` e anche mouse
   `InputEventMouseButton`/`InputEventMouseMotion`, inviati con `Input.parse_input_event` o `push_input` sulla
   finestra, nella scena vera della scheda): (a) tocco fermo su «Guarisci» → il comando parte; (b) premi su «Elimina»
   → trascina 40 px in basso → rilascia → **nessun** comando, nessuna domanda di conferma; (c) lo stesso trascinamento
   fa scorrere la scheda (`scroll_vertical` cambia); (d) premi su una riga dei rapporti → trascina → rilascia → la
   scheda NON cambia persona; (e) movimento piccolo (5 px) → è ancora un clic.
2. Prima della correzione il test (b) deve **fallire** (dimostra il difetto); scrivilo nel rapporto.
3. Suite completa 0 falliti; `tests/check_power_click.gd` OK (anche a 480×320).
4. Rapporto onesto: cosa faceva Godot da solo, cosa hai cambiato, cosa non è provato su un telefono vero.
