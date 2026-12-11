# Compito 8a – Primi suoni: interfaccia (Kenney Interface Sounds, CC0)

## Obiettivo
Il gioco oggi è muto. Primo passo: suoni brevi e discreti per l'interfaccia, con un pulsante per spegnerli.
Sorgente: `strumenti/audio/sorgenti/kenney/kenney_interface-sounds.zip` (CC0, già in `COPYRIGHT.md`). La cartella
estratta `kenney_interface-sounds/Audio/` contiene 100 file `.ogg` (click, select, open, close, confirmation,
error, toggle, switch…). Se non c'è: `cd strumenti/audio/sorgenti/kenney && unzip -o kenney_interface-sounds.zip -d kenney_interface-sounds`.

## Parti (una alla volta, ognuna verificata prima della successiva)
1. **Scelta dei suoni.** Ascolto non possibile: scegli dai nomi e dalla durata (`ffprobe`) 6-8 file brevi
   (< 0,5 s se possibile) e copiali in `progetto/assets/audio/ui/` con nomi chiari:
   `click.ogg` (pulsante), `open.ogg` / `close.ogg` (pannello), `select.ogg` (tocco su persona/casella),
   `confirm.ogg` (potere riuscito), `error.ogg` (potere rifiutato), `toggle.ogg` (velocità/pausa).
   Scrivi in `progetto/assets/audio/ui/FONTI.txt` quale file originale è diventato quale.
2. **Blocco audio.** Nuovo `progetto/audio/ui_sounds.gd` (`class_name UiSounds`, nodo con pochi
   `AudioStreamPlayer` riusati, bus "UI"): `play(name: String)`, volume, `muted`. Niente audio in `progetto/sim/`.
   Il blocco non deve rompere nulla se un file manca o se gira `--headless` (nessun errore, nessun suono).
   Volume e silenzio in `user://settings.cfg` sezione `[audio]` (stesso stile di `ui/locale_settings.gd`).
3. **Collegamenti.** Clic sui pulsanti: in `ui/ui_panel.gd` `make_button` e in `ui/hud.gd` `_make_button`
   (un punto solo ciascuno, non ogni pulsante a mano). Apertura/chiusura scheda e pannelli, selezione di una persona,
   esito dei poteri (riuscito/rifiutato), cambio velocità. Niente raffiche: al massimo un suono uguale ogni 80 ms.
4. **Pulsante silenzio** nel HUD vicino a Italiano/English: «Suoni sì/no» (testi con `tr()`, righe IT/EN in
   `progetto/i18n/strings.csv`), grande abbastanza per il dito, visibile anche a 480×320.

## File
Modificabili: "progetto/audio/", "progetto/assets/audio/", "progetto/ui/", "progetto/scenes/main.gd",
"progetto/i18n/strings.csv", "progetto/tests/".
NON toccare: `progetto/sim/`, `progetto/render/`, `progetto/project.godot` (se serve il bus "UI", crealo da codice
con `AudioServer`; se l'editor riscrive il file: `git show HEAD:progetto/project.godot > progetto/project.godot`),
`strumenti/audio/sorgenti/`, `COPYRIGHT.md`.

## Vincoli
SPDX AGPL-3.0-or-later in ogni file nuovo; `nice` e `timeout`; niente commit. **Codice entro il passo 20, rapporto
con `fine` entro il passo 90.** Dopo 2 tentativi falliti su una parte: fermati, scrivi cosa hai visto, passa oltre.

## Criteri di accettazione
- `godot --headless --path progetto -s res://tests/run_tests.gd` → tutti i test passano (prima erano 245), più un
  test nuovo `test_ui_sounds.gd`: carica tutti i suoni, `muted` blocca `play`, la scelta si salva e si rilegge da un
  file di prova (non dal vero `user://settings.cfg`), il limite di 80 ms funziona, nessun errore in headless.
- `godot --path progetto -s res://tests/check_power_click.gd` passa ancora.
- Foto del HUD col pulsante suoni a 480×320 e 1280×720 in `docs/screenshots/suoni_hud_*.png`.
- Rapporto: suoni scelti e perché, dove sono collegati, cosa non hai potuto provare.
