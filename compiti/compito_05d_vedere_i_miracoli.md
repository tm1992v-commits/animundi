# Compito 5d – Vedere nel gioco cosa pensano di te (interfaccia dei miracoli)

## Obiettivo
Tutto ciò che il blocco «credenze» calcola (5a-5c) oggi è invisibile. Il giocatore deve vedere: cosa pensa di lui
ogni persona, cosa pensa il villaggio, cosa è rimasto di ogni suo intervento, e la storia dei luoghi sacri.
Piano: `../ANALISI_MIRACOLI_E_TERRE.md` (idea 3, punto 6). Solo interfaccia: `sim/` NON si tocca.

## Cosa c'è già (letto dal direttore)
- `BeliefSystem` (in `runner.belief`), funzioni pubbliche: `memories_of(id)` (event_id, kind «gift»/«punishment»,
  tick, x, y, strength, source «seen»/«heard»), `faith_of(id)`, `fear_of(id)`, `village_mood()` (faith, fear,
  believers), `miracle_info(event_id)` (witnesses, remembering, forgotten, forgotten_tick…), `miracles()`,
  `places()`, `place_at(x, y)`. Eventi nel registro: `miracle_witnessed`, `miracle_forgotten`, `place_born`,
  `place_faded`.
- UI: `ui/person_card.gd` (scheda persona; dal 5e si aggiorna SENZA ricostruire i pulsanti: `_update_values`.
  NON rimettere `clear(_body)` nel refresh), `ui/chronicle_panel.gd` (Cronaca e Libro), `ui/text_format.gd`
  (`UIText`: `CHRONICLE_TYPES`, `BOOK_TYPES`, `event_entry`, `book_entry`), `ui/hud.gd`, testi in
  `i18n/strings.csv` (IT/EN, con `tr()`). Modalità foto di `scenes/main.gd`: `--select=nearest`,
  `--panel=chronicle|book`, `--lang=`, `--miracles=gift:N|punishment:N`, `--days=`, `--size=`.
- Prova del clic vero: `tests/check_power_click.gd` (deve restare 36/36, con finestra e headless).

## Cosa fare
1. **Scheda persona** (sezione nuova, SOTTO i poteri e sopra famiglia/biografia): due barre **Fede** e **Paura**
   (0-100 %, colori distinti dalle barre dei bisogni) e l'elenco dei suoi **ricordi** (max 8), dal più forte:
   «Ha visto: guarigione di Mara Lunga, anno 1» / «Ha sentito dire: …», con un indicatore della forza (es. ●●●○○).
   Nessun ricordo → «Non ha mai visto un tuo intervento». Aggiornamento solo dei valori (come 5e).
2. **Libro degli interventi:** a ogni voce aggiungi «visto da N · lo ricordano oggi M» oppure «dimenticato
   (anno X)», da `miracle_info`.
3. **Cronaca:** aggiungi `miracle_forgotten` («Nessuno ricorda più la guarigione di Mara Lunga»), `place_born`
   («Nasce un luogo sacro vicino alla piazza» / «… maledetto…»), `place_faded`. NON aggiungere `miracle_witnessed`
   (sarebbe un doppione del potere). Toccare la voce di un luogo nella Cronaca sposta la camera su quel luogo, se è
   facile con le funzioni che ci sono già; altrimenti scrivilo nel rapporto e non farlo.
4. **Umore del villaggio** nella HUD (riga informativa esistente in alto o una piccola riga sotto, che NON copra i
   pulsanti, anche a 480×320): una parola + percentuali, da `village_mood()`: per esempio «Il villaggio ti ama
   (fede 72 %, paura 10 %)», «ti teme», «ti venera e ti teme», «non ti conosce» (soglie in costanti nominate,
   documentate). In interfaccia compatta (sotto 800 px) solo un'icona/parola breve.
5. **Toccare un luogo** sulla mappa (sacro o maledetto) apre il pannello della casella esistente con una riga in
   più: «Luogo sacro, nato nell'anno X: qui si ricordano N doni». Se il pannello della casella non esiste in quella
   forma, scrivilo nel rapporto e salta questo punto.
6. Tutti i testi in `i18n/strings.csv` IT ed EN; rigenera le `.translation` (import), poi **ripristina
   `project.godot`** com'era (`git show HEAD:progetto/project.godot > project.godot`) prima del rapporto.

## File che puoi cambiare
"progetto/ui/person_card.gd", "progetto/ui/chronicle_panel.gd", "progetto/ui/text_format.gd", "progetto/ui/hud.gd",
"progetto/i18n/strings.csv" e le due `.translation`, "progetto/scenes/main.gd" (solo collegamenti e foto),
"progetto/tests/". NIENTE in `sim/` e `render/`.

## Vincoli
SPDX, tipi statici, nessun warning. Interfaccia usabile col dito, pulsanti grandi, da 480×320 a 1920×1080.
Comandi con `timeout` e `nice`; finestre solo per foto e per `check_power_click.gd`. Non fare commit.
**Codice entro il passo 30, rapporto con `fine` entro il passo 110.** Se ti blocchi, rapporto invece di consumare passi.

## Prove e foto
- `run_tests.gd`: 234 + nuovi, tutti verdi (test per: testi IT/EN delle voci nuove, scheda con e senza ricordi,
  umore con le soglie, Libro con «visto da/ricordano», Cronaca con le 3 voci nuove).
- `check_power_click.gd` 36/36 con finestra (2 giri) e headless.
- Foto in `/tmp/foto_5d/` con `--miracles=gift:3 --days=12 --hour=10`: scheda persona con ricordi
  (`--select=nearest`), Libro (`--panel=book`), Cronaca (`--panel=chronicle`), a **480×320, 800×480, 1280×720,
  1920×1080**, e la scheda anche in EN a 1280×720. Riporta per ogni foto se qualcosa esce dallo schermo o si
  sovrappone.

## Criteri di accettazione (li controlla il direttore, guardando le foto)
Tutto leggibile e dentro lo schermo alle 4 misure; nessun pulsante dei poteri spostato fuori vista; test verdi;
`git diff --stat` solo sui file elencati; `project.godot` non modificato; rapporto onesto.
