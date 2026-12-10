# Stato di Animundi
*Aggiornato: 10/12/2026*

## Fatto
- 10/12: analisi fase 1 (`ANALISI_FASE_1.md`), nome Animundi, icona `progetto/icon.svg` (disegnata da Claude in SVG),
  progetto Godot 4.7.2 vuoto con renderer Compatibility.
- 11/12: icona rifatta nello stile dell'esempio (Carmelo: «bellissimo»), generata da `esempi/genera_icona.py`.

- 11/12: compito 1 (DeepSeek, rivisto da Opus): nucleo `sim/` (orologio, seme a flussi, coda comandi, eventi,
  World con salva/riprendi) + esecutore di test nostro: **30/30 test passano** (rilanciati da Opus).
- 11/12: esempio di stile grafico `esempi/esempio_stile_01.png` (bozza in Python, non ancora in Godot).

- 11/12: licenza AGPL-3.0-or-later (testo ufficiale da gnu.org, sha256 0d96a4ff…abcb0).

- 11/12: compito 2 (DeepSeek, rivisto da Opus): banco di prova headless. Test 41/41. Risultati in
  `benchmark_risultati/LEGGIMI.md`: 1.000 abitanti a 330x, 5.000 a 66x, 20.000 a 17x (carico sintetico).

## PROSSIMA SESSIONE
- Compito 3c: tocco (un dito sposta, due dita zoom, tocco seleziona) e interfaccia adattabile 480×320 → 1920×1080.
- Quando c'è l'interfaccia: voce «Codice sorgente» nel menu (AGPL, sezione 13).
- Compito 3: terreno a chunk + grafica isometrica + scena da aprire in Godot (primo test per Carmelo).
- Da sapere: un Godot di prova appeso (PID 6659, dal 10/12 23:57) non è stato chiuso: chiuderlo con ok.
