# Contributing to Animundi

*English below · [Italiano più in basso](#italiano)*

Thank you for wanting to help! Animundi is a hobby project, so answers may take a few days. Small, focused pull
requests are the easiest to accept.

## Ways to help
- **Play and report bugs** – open an issue with what you did, what you expected, what happened, your OS, Godot
  version and screen size (and a screenshot if you can).
- **Graphics** – remake a model in `strumenti/fabbrica_sprite/sorgenti/` or change the style in
  `strumenti/fabbrica_sprite/stile_animundi.py`; the sprite factory turns 3D models into sprite sheets.
- **Sounds and music** – see the licence rules below.
- **Translations** – every text is in `progetto/i18n/strings.csv` (Italian and English today).
- **Code** – look for issues labelled `good first issue`.

## Before you open a pull request
1. **Run the tests** (exit code 0 = everything passes):
   ```bash
   godot --headless --path progetto -s res://tests/run_tests.gd
   ```
   New behaviour needs a new test: a file `progetto/tests/test_*.gd` that extends `TestCase` with `test_*` methods
   is found automatically.
2. **Keep the blocks separate.** Every system (people, nature, belief…) is a `SimSystem` in its own folder under
   `progetto/sim/`. Blocks do not call each other: they talk only through events and commands.
   `progetto/sim/` contains rules and data only – no nodes – and must run with `--headless`.
3. **Numbers in data files.** Tunable values (species, jobs, curves) go in `progetto/data/*.json`, not in the code.
4. **Two languages.** Use `tr()` for every visible text and add both the Italian and the English line to
   `progetto/i18n/strings.csv`.
5. **Touch and small screens.** Everything must work with a finger (drag to move, pinch to zoom, tap to select, big
   buttons) and from a 480×320 screen up to 1920×1080. Please check at least 480×320 and 1280×720.
6. **Licence line.** Every new source file starts with `# SPDX-License-Identifier: AGPL-3.0-or-later`.
7. Do not commit `progetto/project.godot` changes made only by the editor.

## Third-party assets and code – the licence rule
Only material whose licence **allows commercial use** and is **compatible with AGPL-3.0-or-later**:
CC0, CC BY 4.0, CC BY-SA 4.0 (content), MIT, BSD, Apache-2.0, MPL-2.0, LGPL-3.0, GPL-3.0, AGPL-3.0,
GPL-2.0-or-later.
**Not accepted:** "non-commercial" (NC) licences, "no derivatives" (ND), GPL-2.0-only, CC BY-SA 3.0, "free for
personal use", or anything with an unknown licence. Recommended sources: Kenney (CC0), Quaternius (CC0), Freesound
(CC0 files only), OpenGameArt (check every file).

Every third-party file needs **one line in `COPYRIGHT.md`**: what it is, where it lives, author, licence, link.
Include the original licence file of the pack when there is one.

## Licence of your contribution
By contributing you agree that your contribution is licensed under **AGPL-3.0-or-later**, like the rest of the
project. The name "Animundi" and the icon are not licensed as trademarks.

---

## Italiano

Grazie per voler dare una mano! Animundi è un progetto fatto nel tempo libero: le risposte possono arrivare dopo
qualche giorno. Le pull request piccole e mirate sono le più facili da accettare.

### Come aiutare
- **Giocare e segnalare difetti**: apri una issue con cosa hai fatto, cosa ti aspettavi, cosa è successo, sistema
  operativo, versione di Godot e misura dello schermo (meglio con una foto dello schermo).
- **Grafica**: rifai un modello in `strumenti/fabbrica_sprite/sorgenti/` o cambia lo stile in
  `strumenti/fabbrica_sprite/stile_animundi.py`; la fabbrica di sprite trasforma i modelli 3D in fogli di sprite.
- **Suoni e musica**: vedi la regola delle licenze qui sotto.
- **Traduzioni**: tutti i testi sono in `progetto/i18n/strings.csv` (oggi italiano e inglese).
- **Codice**: cerca le issue con l'etichetta `good first issue`.

### Prima di aprire una pull request
1. **Esegui i test** (uscita 0 = tutto ok):
   ```bash
   godot --headless --path progetto -s res://tests/run_tests.gd
   ```
   Un comportamento nuovo vuole un test nuovo: un file `progetto/tests/test_*.gd` che estende `TestCase` con
   metodi `test_*` viene trovato da solo.
2. **I blocchi restano separati.** Ogni sistema (persone, natura, credenze…) è un `SimSystem` nella sua cartella in
   `progetto/sim/`. I blocchi non si chiamano tra loro: parlano solo con eventi e comandi. `progetto/sim/` contiene
   solo regole e dati, nessun nodo, e deve girare con `--headless`.
3. **Numeri nei file di dati.** I valori da regolare (specie, mestieri, curve) vanno in `progetto/data/*.json`, non
   nel codice.
4. **Due lingue.** Usa `tr()` per ogni testo visibile e aggiungi la riga in italiano e in inglese in
   `progetto/i18n/strings.csv`.
5. **Tocco e schermi piccoli.** Tutto si usa col dito (trascinare per spostare, due dita per lo zoom, tocco per
   selezionare, pulsanti grandi) da uno schermo 480×320 fino a 1920×1080. Prova almeno 480×320 e 1280×720.
6. **Riga della licenza.** Ogni file sorgente nuovo comincia con `# SPDX-License-Identifier: AGPL-3.0-or-later`.
7. Non includere modifiche a `progetto/project.godot` fatte solo dall'editor.

### Materiale e codice di altri: la regola delle licenze
Solo materiale con una licenza che **permette l'uso commerciale** ed è **compatibile con AGPL-3.0-or-later**:
CC0, CC BY 4.0, CC BY-SA 4.0 (contenuti), MIT, BSD, Apache-2.0, MPL-2.0, LGPL-3.0, GPL-3.0, AGPL-3.0,
GPL-2.0-or-later.
**Non accettate:** licenze «non commerciali» (NC), «non opere derivate» (ND), GPL-2.0 «only», CC BY-SA 3.0, «gratis
per uso personale», o licenza sconosciuta. Fonti consigliate: Kenney (CC0), Quaternius (CC0), Freesound (solo file
CC0), OpenGameArt (controllare file per file).

Ogni file di altri vuole **una riga in `COPYRIGHT.md`**: cos'è, dove sta, autore, licenza, link. Se il pacchetto ha
un file di licenza originale, va incluso.

### Licenza del tuo contributo
Contribuendo accetti che il tuo contributo sia rilasciato con licenza **AGPL-3.0-or-later**, come il resto del
progetto. Il nome «Animundi» e l'icona non sono concessi come marchio.
