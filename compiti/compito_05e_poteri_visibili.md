# Compito 5e – I poteri si devono vedere (difetto segnalato da Carmelo)

## Problema (parole di Carmelo, 11/12)
«Se clicco Elimina, Ferisci, Guarisci… sembra che al personaggio non succeda assolutamente niente, non si capisce se
l'evento è avvenuto oppure no.»

## Cosa sa il direttore [DATO]
- `ui/person_card.gd` `use_power()` / `confirm_kill()` mandano i comandi `life_heal`, `life_harm` (0,35), `life_kill`.
  Chiamando `pressed.emit()` sul pulsante «Ferisci» la salute passa davvero da 1,00 a 0,65.
- Nessun segno visibile: la persona non cambia aspetto, nessuna scritta. «Guarisci» su chi è già in salute non
  cambia nessun numero.
- I test UI esistenti (`tests/test_people_ui.gd`) chiamano le funzioni, **mai un clic vero**.
- Il direttore ha provato a mandare un clic con `root.push_input(InputEventMouseButton)` dentro uno script
  `extends SceneTree` (scena `main.tscn` istanziata, finestra 1280×720): `gui_get_hovered_control()` restava null e il
  potere NON partiva. Non si sa se è il metodo di prova a essere sbagliato o se **i clic davvero non arrivano ai
  pulsanti della scheda** (sarebbe un secondo difetto). Va scoperto.
- La scheda (`PersonCard`, figlia di `HUD` che è un `CanvasLayer`) si ricostruisce da capo (`clear(_body)`) quando
  cambia la sua firma (fame, energia, numero di eventi…), al massimo ogni 0,5 s o a ogni evento nuovo.

## Parte 1 – Il clic vero arriva? (diagnosi PRIMA del codice nuovo)
1. Trova un modo affidabile di mandare un clic del mouse dentro Godot (mai strumenti esterni al gioco, mai
   xdotool/XTest): per esempio `Input.parse_input_event`, `get_viewport().push_input`, con movimento prima del clic,
   attesa di fotogrammi tra pressione e rilascio, coordinate giuste. Dimostra che il metodo funziona su un pulsante
   semplice (per esempio «Pausa» o «Cronaca» della HUD).
2. Con quel metodo prova «Ferisci» nella scheda aperta, gioco in pausa e gioco a 10x. Riporta se arriva.
3. Se NON arriva: trova la causa (qualcosa sopra la scheda? la scheda si ricostruisce tra pressione e rilascio?
   camera o tocco che si prendono l'evento?) e correggila **alla radice** (niente toppe). Se la causa è la
   ricostruzione, la scheda deve aggiornare i valori senza distruggere i pulsanti.
4. Scrivi il test `tests/test_power_click.gd` (o simile) che fa il clic VERO e controlla che il potere sia partito.
   Se in `--headless` il clic non si può fare, dillo e fai il test eseguibile con finestra
   (`godot --path . -s res://tests/...`), documentato; il direttore lo lancerà.

## Parte 2 – Effetto visibile
1. **Sulla persona** (`render/people_renderer.gd`), per ~1,5 s di tempo reale (non di gioco: si vede anche in pausa):
   - Guarisci: alone/lampo **verde-dorato** che pulsa attorno alla figurina e piccole scintille che salgono;
   - Ferisci: lampo **rosso** e figurina che trema un attimo;
   - Elimina: lampo **bianco-grigio**, la figurina sfuma via (poi sparisce come già fa una persona morta).
   Disegnato con i poligoni già usati dal progetto, nessuna immagine esterna. Leggibile a 480×320.
   Il disegno legge gli eventi `divine_*` nuovi del registro (`world.events.since_id`), non riceve chiamate dall'UI:
   così l'effetto parte anche per comandi arrivati da altrove.
2. **Scritta** (in `ui/hud.gd`, una riga che compare in basso al centro per ~3 s, poi sparisce; non copre i
   pulsanti, adatta a 480×320): «Hai guarito Mara Lunga: salute 40 % → 100 %», «Hai ferito …: salute 100 % → 65 %»,
   «Hai eliminato …». Se la guarigione non cambia la salute: «Mara Lunga stava già bene: fame, sonno e compagnia
   ripristinati». Testi in `i18n/strings.csv` IT ed EN con `tr()`.
3. Pausa: se il gioco è in pausa il comando aspetta il prossimo tick e non succede niente. Correggi così: quando un
   potere viene usato a gioco fermo, il mondo esegue **un solo** `world.step()` (stessa regola deterministica: un
   tick in più come se il tempo andasse avanti di 10 minuti) così l'effetto è immediato. Scrivilo nel rapporto.

## File che puoi cambiare
"progetto/ui/person_card.gd", "progetto/ui/hud.gd", "progetto/ui/text_format.gd", "progetto/i18n/strings.csv",
"progetto/render/people_renderer.gd", "progetto/game/simulation_runner.gd" (solo per il punto 3 della parte 2),
"progetto/scenes/main.gd" (solo collegamenti), "progetto/tests/". NIENTE in `sim/`.

## Vincoli
SPDX, tipi statici, nessun warning. `sim/` non si tocca. Nessun asset esterno. Comandi con `timeout` e `nice`;
le prove con finestra sono permesse per la parte 1 e per le foto (max 10 aperture). Non fare commit.
**Diagnosi della parte 1 entro il passo 25, codice entro il passo 45, rapporto con `fine` entro il passo 110.**
Se ti blocchi, fermati e scrivi il rapporto invece di consumare i passi.

## Prove e foto
- Tutti i test passano (219 + nuovi), uscita 0.
- Foto in `/tmp/foto_5e/` (script tuo in `/tmp`): figurina durante l'effetto di Guarisci, Ferisci ed Elimina, e la
  scritta, a 480×320 e 1280×720.

## Criteri di accettazione (li controlla il direttore)
- Un clic VERO su «Ferisci» (metodo documentato) fa partire il potere, in pausa e in corsa.
- Si vede l'effetto sulla persona e la scritta, in IT e in EN.
- 219 + nuovi test verdi; `git diff --stat` solo sui file elencati; rapporto onesto con cosa non è verificato.
