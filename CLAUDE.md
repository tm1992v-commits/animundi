# Animundi – A Living World (God Simulator)
Progetto «a tempo perso» (deciso da Carmelo il 10/12/2026): non è una priorità, non toglie tempo a VPCommunity e Kickstarter.

- Analisi approvata: `ANALISI_FASE_1.md`. Stato e ripartenza: `STATO.md` («PROSSIMA SESSIONE»).
- Godot 4.7.2 (`98_STRUMENTI/`), GDScript, renderer Compatibility (anche per il Raspberry).
- Codice: lo scrive DeepSeek Flash con `98_STRUMENTI/deepseek/agente_animundi.py`; Opus scrive i compiti in `compiti/`,
  legge tutto il codice, esegue i test e decide. Skill `sviluppo-codice`.
- Regola d'oro: `progetto/sim/` = solo regole e dati, nessun nodo; deve girare con `--headless`.
- **Manutenzione facile (richiesta di Carmelo 11/12):** il gioco è fatto a BLOCCHI. Ogni sistema (persone, animali,
  natura, villaggio, storia, poteri…) è un `SimSystem` nella sua cartella, con i suoi test; i blocchi non si chiamano
  tra loro ma parlano solo con eventi e comandi. Numeri e regole (specie, mestieri, curve) in file di dati, non nel codice.
  Un blocco si corregge o si sostituisce senza toccare gli altri.
- **Tocco e schermi diversi (richiesta di Carmelo 11/12):** tutto si usa anche col dito (trascinare = spostare,
  due dita = zoom, tocco = selezionare, pulsanti grandi), senza tastiera. L'interfaccia si adatta da uno schermo
  Raspberry da 3,5" (480×320, quello delle prove di Carmelo) fino al monitor del PC. Si prova sempre almeno a
  480×320, 800×480, 1280×720, 1920×1080.
- **Tocco contro scorrimento (Carmelo 12/12):** se il dito parte su un pulsante e si muove oltre la soglia
  (come sulla mappa: `TAP_MAX_DISTANCE`, 12 px × scala), è uno scorrimento: al rilascio il pulsante NON scatta.
  Vale per tutti i pulsanti dentro pannelli che scorrono; correzione generale (una volta sola), con una prova
  «premi → trascina → rilascia = nessun clic».
- **Caselle (Carmelo 11/12):** ogni struttura (casa, cantiere, magazzino, in futuro stalle, mulini…) occupa caselle
  **solide**: nessuno ci cammina sopra. Ha una **porta** (casella calpestabile accanto): obiettivi «casa», «lavoro»,
  «magazzino» puntano alla porta, e chi entra risulta «dentro» (non disegnato). Le **strade** collegano porte e piazza
  e costano meno al cammino. Una struttura nuova non può chiudere il passaggio. Vale anche per gli animali.
- **Movimento fluido (Carmelo 11/12):** la simulazione resta a caselle e a tick (deterministica); il disegno fa
  scorrere persone e animali da una casella all'altra (`render/smooth_motion.gd`), così a velocità alte si vedono
  solo muoversi più in fretta. Salti solo per distanze > 2 caselle (nascita, poteri, caricamento).
- **Vita visibile (Carmelo 11/12):** le persone fanno lavori veri che si vedono (camminare, tagliare legna, portarla,
  costruire, raccogliere…): ogni azione nuova ha una posa o un oggetto disegnato e una riga nella scheda.
- **Due lingue (Carmelo 11/12):** il gioco in italiano e inglese (testi con `tr()`, scelta nel menu); documenti per
  il pubblico in inglese e italiano.
- Test: `godot --headless --path progetto -s res://tests/run_tests.gd` (uscita 0 = tutto ok).
- Licenza **AGPL-3.0-or-later** (decisione di Carmelo 11/12, «evitare quanti più buchi possibili»; prima era GPL-3.0):
  `COPYING`, `COPYRIGHT.md`; riga SPDX in ogni file. Il codice resta libero anche se usato online. Si può vendere. Regole e algoritmi di altri: liberi da riusare riscritti. Codice o dati di terzi:
  solo se la licenza è compatibile con AGPL-3.0 (elenco in `COPYRIGHT.md`; GPL-2.0 «only» e CC BY-SA 3.0 NON lo sono), con ok di Carmelo e riga in
  `COPYRIGHT.md`. Nome e icona restano nostri (non concessi come marchio).
- Repository git locale (questa cartella) + **GitHub pubblico `tm1992v-commits/animundi` = il backup del progetto**
  (decisione di Carmelo 11/12: niente disco esterno). A fine di ogni compito verificato: commit + push, senza chiedere,
  dopo i controlli di `prima-di-pubblicare` (dati personali, segreti, licenze). Mai `deepseek_log/`. Prima del commit
  controllare che `progetto/project.godot` non sia stato riscritto dall'editor (`git diff`).
- **Piattaforme (Carmelo 11/12):** prima il PC; progettare pensando al Raspberry; in futuro Unity Spark e Google Playground (giochi web; Spark in beta chiusa, vendita forse non ammessa: da verificare; secondo Carmelo si possono caricare asset, scrivere codice ed esportarlo — da confermare sui documenti ufficiali). Niente estensioni compilate in `sim/`: solo GDScript portabile e leggero; estensioni solo per un bisogno concreto e dopo una prova.
- **Futuro giocatore e multiplayer (Carmelo 11/12):** un giorno il giocatore potrà guidare un abitante (e più giocatori
  online nello stesso mondo). Da subito: ogni scelta di una persona passa da una funzione che può ricevere anche un
  comando (`apply_command`) al posto della decisione automatica; la simulazione resta deterministica.
