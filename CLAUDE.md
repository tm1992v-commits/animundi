# Animundi – A Living World (God Simulator)
Progetto «a tempo perso» (deciso da Carmelo il 10/12/2026): non è una priorità, non toglie tempo a VPCommunity e Kickstarter.

- Analisi approvata: `ANALISI_FASE_1.md`. Stato e ripartenza: `STATO.md` («PROSSIMA SESSIONE»).
- Godot 4.7.2 (`98_STRUMENTI/`), GDScript, renderer Compatibility (anche per il Raspberry).
- Codice: lo scrive DeepSeek Flash con `98_STRUMENTI/deepseek/agente_animundi.py`; Opus scrive i compiti in `compiti/`,
  legge tutto il codice, esegue i test e decide. Skill `sviluppo-codice`.
- Regola d'oro: `progetto/sim/` = solo regole e dati, nessun nodo; deve girare con `--headless`.
- Test: `godot --headless --path progetto -s res://tests/run_tests.gd` (uscita 0 = tutto ok).
- Licenza **GPL-3.0-or-later** (decisione di Carmelo 11/12): `COPYING`, `COPYRIGHT.md`; riga SPDX in ogni file.
  Si può vendere (le copie compilate). Regole e algoritmi di altri: liberi da riusare riscritti. Codice o dati di terzi:
  solo se la licenza è compatibile con GPL-3.0 (attenzione: GPL-2.0 «only» NON lo è), con ok di Carmelo e riga in
  `COPYRIGHT.md`. Nome e icona restano nostri (non concessi come marchio).
- Repository git locale (questa cartella); GitHub solo se lo dice Carmelo.
