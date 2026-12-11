# Animundi – Analisi del sistema sociale (individui → villaggi → civiltà)
*11/12/2026 · Claude (Opus) · stato: **BOZZA DA APPROVARE**. Nessun codice scritto. Richiesta di Carmelo dell'11/12
(«come The Sims + Age of Empires + simulatori di civiltà»). [DATO] letto nel codice · [STIMA] · [IPOTESI] · [N.D.]*

Analisi fatta sul codice salvato fino a b369e42, più le modifiche del compito 7c che erano ancora in corso
(case solide, porte, strade). Ho letto `sim/core/`, `sim/world.gd`, `sim/life/` e `sim/belief/`, oltre a `life.json`,
`IDEE_MECCANICHE.md` e i benchmark.

---

## 0. In breve
- **La base c'è, ed è buona.** Il mondo è deterministico e si salva e ricarica identico. È fatto a blocchi, che
  comunicano con eventi e comandi. Le persone hanno già bisogni, una piccola personalità, famiglie, coppie, nascite
  e morti. Hanno già un «cervello» a punteggi (Utility AI: ogni azione riceve un voto e vince la più votata). Il
  blocco dei miracoli è già un **modello pronto di memoria selettiva**: ricordi con una forza, racconti passati di
  bocca in bocca, oblio, limite di ricordi per persona.
- **Manca tutto il «sociale» vero.** Non ci sono rapporti tra le persone (amici, nemici), né proprietà privata, né
  ruoli, né crimini. C'è un solo villaggio, e il codice lo dà per scontato.
- **Il mio giudizio critico:** la visione è giusta, ma nel suo insieme è il lavoro di anni. Giochi come RimWorld,
  Dwarf Fortress o Crusader Kings ci hanno messo anni, con squadre intere. Per noi due funziona solo così:
  1) fondamenta piccole e verificate (rapporti tra persone e memoria con il «perché»);
  2) **un pezzo alla volta**, ognuno con le sue prove;
  3) **mai un evento senza un motivo che si può leggere.**
- **Le priorità:** Animundi resta «a tempo perso» (`PRIORITA.md`: l'unica priorità è VPCommunity/MIB). Questo
  piano non cambia la regola: va avanti a piccoli compiti, quando c'è tempo.

---

## 1. Cosa esiste già (Fase A)
| Richiesta | Nel codice oggi | Stato |
|---|---|---|
| Persone distinte | `LifePopulation`: una tabella compatta per persona, nessun oggetto. I morti restano nella tabella (genealogia) | ✅ base solida |
| Personalità | 3 tratti: `industrious` (laborioso), `sociable` (socievole), `cautious` (prudente). **`cautious` non è usato da nessuna decisione** [DATO]: oggi è solo una decorazione | ⚠️ parziale |
| Bisogni | fame, energia, socialità, salute. Mancano sicurezza, benessere e appartenenza | ⚠️ parziale |
| Decisioni | Utility AI con curve scritte nei dati (`life.json` → `actions`). Le azioni sono: mangiare, raccogliere, dormire, socializzare, gironzolare | ✅ modello giusto, da estendere |
| Famiglie | madre, padre, partner, figli, fratelli, parenti stretti (`kin_set`), coppie, gravidanze, case di famiglia | ✅ base |
| Obiettivi personali | nessuno | ❌ |
| Rapporti tra persone | nessuno (c'è solo «partner») | ❌ |
| Memoria individuale | sì, ma **solo dei miracoli** (`sim/belief/`): forza, decadimento, racconti, limite per persona | ✅ modello da riusare |
| Cronologia | `EventLog`: tutti gli eventi, indice per soggetto. **Cresce per sempre e si salva tutto** [DATO] | ⚠️ da compattare |
| Proprietà, ricchezza | magazzino **comune** del villaggio (`stock`); privato è solo il cibo che uno ha in mano | ❌ |
| Ruoli, capo, guardie | nessuno | ❌ |
| Crimini, giustizia | nessuno | ❌ |
| Più villaggi | **uno solo**: `LifeSystem.village` è una variabile singola, e 2.762 righe di `life_system.gd` lo danno per scontato | ❌ grosso |
| Diplomazia, commercio, guerre | nessuno | ❌ |
| Livelli di dettaglio | non ancora; un'idea c'era in `ANALISI_FASE_1.md` §2.4 | ❌ |
| Interfaccia | scheda persona (bisogni, fede, paura, ricordi), Cronaca, Libro degli interventi, umore del villaggio | ✅ base |

**Rischi tecnici trovati:**
1. **`life_system.gd` è troppo grande (2.762 righe).** Va contro la regola dei blocchi. Le funzioni sociali
   **non devono finirci dentro**: vanno in blocchi nuovi, che leggono la vita con le sue funzioni pubbliche e la
   cambiano solo con comandi.
2. **Molte ricerche girano su TUTTE le persone mai vissute** (`person_at`, `children_of`, `people_within`). Con
   24-200 persone va bene. Con migliaia, e con i morti che restano, il costo cresce. Prima di popolazioni grandi
   serve una griglia di posizione e un indice dei figli.
3. **I salvataggi non hanno un numero di versione.** Ogni blocco nuovo aggiunge dati. Senza il numero di versione,
   un salvataggio vecchio si carica «a fortuna». DeepSeek l'ha provato solo con un salvataggio simulato.
4. **Il registro eventi senza limite** finirà per pesare: dopo secoli di gioco, salvataggi enormi.

---

## 2. Valutazione critica della richiesta (dove propongo di cambiare)
> **Correzione dell'11/12 sera (Carmelo):** niente logica inventata. Gli «8 assi» del punto 1 e le formule nostre
> sono SOSTITUITI dalla traduzione di Neighborly/TDRS (MIT): tratti con nome, frequenze e conflitti; regole sociali
> coi loro numeri; incontri e cambiamento lento dei rapporti come l'originale. Vedi `compiti/compito_S1a_carattere.md`
> e `compiti/compito_S1b_rapporti.md`.
1. **Da 12 tratti a 8 assi.** Diversi tratti della lista sono la stessa cosa vista dai due lati: generosità ed
   egoismo, aggressività e pacifismo, coraggio e paura. Due numeri opposti possono contraddirsi («generoso al 90 %
   ed egoista al 90 %»). Propongo **8 assi** da −1 a +1:
   `altruismo` (generoso ↔ egoista) · `aggressività` (violento ↔ pacifico) · `coraggio` (coraggioso ↔ pauroso; prende il
   posto di `cautious`) · `socievolezza` (già c'è) · `curiosità` · `ambizione` · `lealtà` · `impulsività`.
   **L'intelligenza la metterei tra le abilità, non nella personalità**: si impara, e serve per mestieri e invenzioni.
   La laboriosità (`industrious`) resta com'è.
   **Regola:** ogni asse deve cambiare almeno una decisione, e un test lo dimostra. Niente numeri decorativi (oggi
   `cautious` lo è).
2. **Rapporti «a matrice» impossibili:** con 1.000 persone, tutte le coppie sarebbero 1 milione di rapporti. Ogni
   persona tiene **al massimo 16-24 rapporti**, quelli più forti. Gli sconosciuti non occupano spazio. I rapporti
   sono **a senso unico** (A→B e B→A sono due voci diverse), come chiedi tu.
3. **Senza proprietà non c'è furto.** Oggi il cibo è del villaggio. Il primo «crimine» possibile, senza riscrivere
   l'economia, è **rubare il cibo che un altro ha in mano** oppure **prendere dal magazzino più della propria parte
   durante la fame**. La proprietà vera (case, terreni, beni) arriva dopo, con l'idea 12 «Ricchezza e proprietà».
4. **Due villaggi nel prototipo: in modo intelligente, non con la forza.** Rendere il blocco vita «a più villaggi»
   è il lavoro più grosso e rischioso di tutti. Per il prototipo propongo un **secondo popolo «aggregato»** (livello 3
   della tua architettura): ha popolazione, cibo, umore e un capo con un carattere, ma non ha persone disegnate.
   Così proviamo subito la diplomazia **e** i livelli di dettaglio. Il villaggio dettagliato n. 2 arriva con le
   migrazioni (idea 14) e le terre sconosciute (6a-6c), già in programma.
5. **Ogni evento negativo deve avere un motivo scritto.** Ogni crimine, lite, vendetta o dichiarazione di guerra
   registra la sua **catena di cause**, per esempio: «fame 12 % + altruismo −0,6 + opinione −40 verso la vittima +
   nessun testimone vicino». È la prova che il conflitto non è casuale (tuo punto D), e la scheda mostra il
   «**Perché?**».
6. **Una storia che non si vede non esiste.** Metà del lavoro è far capire cosa succede: la riga nella Cronaca, il
   «Perché?», la rete di amici e nemici. Ogni pezzo nuovo arriva **insieme** alla sua interfaccia, non dopo.
7. **Memoria della storia a due livelli.** Ogni persona tiene pochi ricordi forti (come per i miracoli). Il mondo
   tiene una **Cronaca dei fatti importanti** (fondazioni, matrimoni, crimini scoperti, capi, alleanze, guerre).
   Gli eventi minori dopo un po' si compattano: per esempio, «nel 34 il villaggio ha avuto 12 liti».
8. **AI generativa:** d'accordo con te. Il mondo funziona solo con regole e numeri, offline e gratis. L'AI, più
   avanti, solo per racconti e dialoghi (vedi `ANALISI_AI.md`, mai dentro `sim/`).
9. **Il tono è un rischio.** Omicidi e vendette vanno bene in un simulatore, ma la Cronaca va scritta in modo
   sobrio, senza dettagli crudi. Anche per i video del canale.

---

## 3. Architettura proposta (Fase B)
Blocchi nuovi, ognuno con la sua cartella in `sim/`, i suoi dati JSON e i suoi test. Nessuno tocca le tabelle degli
altri.

| Blocco | Cosa fa | Legge | Scrive |
|---|---|---|---|
| `sim/persona/` | Gli 8 assi della personalità, le abilità, l'umore. Crea gli assi alla nascita (in parte dai genitori) | evento `birth` | i suoi dati; li espone con `trait_of(id, asse)` |
| `sim/social/` | Rapporti A→B (opinione −100…+100, familiarità, etichetta: conoscente, amico, migliore amico, innamorato, rivale, nemico) e **memoria sociale** (chi mi ha aiutato, derubato, ferito…), con forza e oblio come i miracoli | `socializing_ids`, `people_within`, eventi | eventi `friendship_formed`, `rivalry_formed`… |
| `sim/goals/` (dopo) | Obiettivi che cambiano: partner, ricchezza, prestigio, vendetta, partire | persona, social | voti extra per le azioni (tramite comandi o «bonus» letti dalla vita) |
| `sim/conflict/` | Atti contro qualcuno: furto, lite, rissa, aggressione; poi omicidio, truffa, sabotaggio. Ognuno con condizioni, motivo, testimoni, scoperta | persona, social, vita | comandi alla vita (`life_take_food`, `life_harm`…), eventi con la catena di cause |
| `sim/community/` | Il villaggio come «persona collettiva»: capo, prestigio delle famiglie, livello delle istituzioni (capo → consiglio → guardie → tribunale), leggi | social, conflict | sentenze (multa, perdita di prestigio, esilio) come comandi |
| `sim/diplomacy/` | Rapporti tra popoli, con memoria (aiuto nella carestia, incursione, tradimento) e stato: amicizia … guerra | community, eventi | eventi diplomatici |
| `sim/aggregate/` | Popoli lontani simulati «a numeri» (popolazione, cibo, umore, forza) una volta al giorno | — | eventi del popolo |
| `sim/chronicle/` | Cronaca degli eventi importanti, storia per persona, famiglia e villaggio; compattazione dei minori | EventLog | la sua cronaca compatta |

**Come comunicano:** come oggi. Si legge con le funzioni pubbliche (`world.get_system("social").opinion(a, b)`) e si
cambia con comandi ed eventi. Ogni evento sociale porta `cause: [...]`.

**Quando calcolano (prestazioni):**
- Le persone non «pensano» a ogni tick. Gli incontri nascono solo quando qualcuno socializza o lavora vicino a un
  altro (si riusa ciò che c'è già).
- Le opinioni calano **una volta al giorno**. I crimini si valutano **solo** quando c'è un bisogno forte e
  un'occasione (fame, rancore, ricchezza vicina), non per tutti, sempre.
- I popoli aggregati si aggiornano una volta al giorno, la diplomazia una volta a settimana, la Cronaca si compatta
  una volta all'anno.

**RAM [STIMA]:** 24 rapporti × circa 8 byte, più 8 ricordi × circa 16 byte, più 8 assi × 4 byte = **circa 350 byte
a persona**. Con 10.000 persone sono ~3,5 MB, quindi sta bene anche sul Raspberry (oggi una persona pesa ~36 byte).
**CPU [STIMA]:** gli incontri sono pochi a ogni ora di gioco, quindi il costo atteso è sotto il +10-15 % per tick.
Si misura prima e dopo con `bench/`.

**Salvataggi:** ogni blocco salva le sue tabelle. Si aggiunge **subito** un numero di versione del salvataggio, con
la conversione dai salvataggi vecchi e un test con un vero file vecchio.

---

## 4. Prototipo (Fase C): 3 compiti piccoli, ciascuno verificato
| Compito | Contenuto | Prova che dice sì/no |
|---|---|---|
| **S1 – Persone e rapporti** | blocco `persona` (8 assi, ereditati in parte dai genitori); blocco `social`: incontri durante la socialità → l'opinione sale o scende secondo i caratteri compatibili; amici, migliori amici, rivali; rapporti a senso unico; scheda persona con «Amici / Rivali»; numero di versione nei salvataggi | dopo 2 anni di gioco, con 3 semi: nascono amicizie **e** rivalità, con almeno un rapporto non reciproco; stessa storia ripetendo con lo stesso seme; salva/ricarica con l'hash identico; test di oggi tutti verdi; costo misurato |
| **S2 – Primo conflitto vero** | furto di cibo (in mano a un altro, o dal magazzino durante la carestia), solo con un motivo (fame + egoismo + occasione); i testimoni possono vedere; la vittima può accorgersene; l'opinione cala, nasce il ricordo «mi ha derubato»; gli amici della vittima prendono le distanze; il **capo** (scelto per età e prestigio) può punire (perdita di prestigio); «Perché?» nella scheda e nella Cronaca | test che **nessun furto avvenga senza motivo** (fame bassa ed egoismo sopra la soglia); furti scoperti e non scoperti; reazioni misurate; determinismo e salvataggio |
| **S3 – Un secondo popolo e la diplomazia** | popolo aggregato oltre il mare o la nebbia, con un capo e un carattere; stato diplomatico con memoria: aiuto durante una carestia → amicizia, incursione → ostilità; pannello «Popoli» con alleati e nemici | due mondi con storie diverse danno stati diversi, **con il motivo scritto**; nessuna guerra senza causa |

Ognuno è diviso in parti piccole per DeepSeek Flash («codice entro il passo 20-25»). Opus verifica ogni parte con
test, misure e foto prima di passare alla successiva.

## 5. Espansione (Fase E), solo dopo il prototipo approvato
0. **Economia col denaro (E1, approvata da Carmelo l'11/12, subito dopo S2):** ognuno guadagna dalle sue attività,
   vende e compra al mercato, i prezzi seguono domanda e offerta. Da tradurre, non inventare: «Emergent Economies for
   Role Playing Games» (Doran e Parberry, 2010) e la sua versione aperta BazaarBot (Lars Doucet; licenza da verificare
   prima dell'uso). Serve a ladri, ricchi e poveri, pirati, commercio e guerre.
1. **Proprietà ed eredità** (idea 12): beni di famiglia, case, eredità alla morte → ricchezza, famiglie influenti.
2. **Obiettivi personali** (`goals`) e prestigio.
3. **Giustizia a livelli:** il capo, poi le guardie, le indagini, la prigione, l'esilio. Il livello dipende dalla
   grandezza del villaggio.
4. **Migrazioni e nuovi villaggi dettagliati** (idee 14 e 1): qui il blocco vita diventa «a più villaggi» (lavoro
   grosso, con una sua analisi).
5. **Famiglie e faide tra generazioni** (memoria familiare ereditata in forma più debole), dinastie, successione.
6. **Commercio e carovane** tra popoli; furti durante i trasporti; embargo.
7. **Eserciti, assedi, saccheggi, trattati.** Per ultimi: costano di più e hanno bisogno di tutto quello che c'è
   prima.

## 6. Verifica (Fase D), uguale per ogni compito
- Test automatici: determinismo (stesso seme → stessa storia), salva/ricarica (hash), **«nessun conflitto senza
  causa»**, e tutti i test di oggi verdi.
- «Diario di prova»: 3 storie vere generate dal gioco, raccontate con la loro catena di cause, da far leggere a te.
- Prestazioni: ms per tick a 24, 200 e 1.000 persone, prima e dopo; RAM del salvataggio.
- Foto della scheda e della Cronaca a 480×320 e a 1280×720.

## 7. Come si inserisce nei compiti già pronti
In coda ci sono il 7c (in chiusura in un'altra sessione), il 7d (movimento fluido), il 7e (lavori visibili),
l'8a (suoni) e il 6a-6c (terre sconosciute). **Il mio consiglio:** prima si chiude il 7c, poi **S1** (è il cuore
«alla The Sims» che chiedi), poi il 7d e il 7e, poi S2 e S3. Il 6a-6c prepara il terreno ai villaggi multipli.

**Stima [STIMA]:** il prototipo S1-S3 è fatto di circa 8-12 compiti piccoli di DeepSeek, cioè alcune sessioni. Tutta
la visione (fino alle guerre) richiede mesi di lavoro a tempo perso.

## 8. Cosa ti chiedo di decidere
1. Approvi la strategia: prototipo S1 → S2 → S3, poi l'espansione in quell'ordine?
2. Gli 8 assi della personalità al posto dei 12 tratti?
3. Il secondo popolo «aggregato» nel prototipo, invece di un secondo villaggio completo?

---

## 9. Codice aperto trovato (ricerca dell'11/12, agente `ricercatore-fonti`) e proposta
Le licenze vengono dall'API di GitHub: prima di copiare anche una sola riga, si legge il file LICENSE vero e si
aggiunge una riga in `COPYRIGHT.md`.

| Progetto | Licenza | Uso proposto | Per quale passo |
|---|---|---|---|
| [TDRS](https://github.com/ShiJbey/TDRS) (C#) | MIT | **studiare**: rapporti guidati dai tratti, il più vicino a ciò che serve | S1b |
| [Neighborly](https://github.com/ShiJbey/neighborly) (Python) | MIT | studiare: eventi di vita, tratti, storie emergenti | S1b, S2 |
| [Talk of the Town](https://github.com/james-owen-ryan/talktown) (Python) | MIT | studiare: memoria imperfetta, voci, pettegolezzi (simile ai nostri racconti dei miracoli) | S2 (testimoni) |
| [Minerva](https://github.com/ShiJbey/minerva) (Python) | BSD-3 (dal README) | studiare: dinastie, matrimoni, famiglie e territori | espansione |
| [Unciv](https://github.com/yairm210/Unciv) (Kotlin) | MPL-2.0 | studiare: opinioni tra civiltà fatte di «motivi» che calano col tempo | S3 |
| [Freeciv](https://github.com/freeciv/freeciv) (C) | GPL-2.0-or-later | studiare: trattati | dopo S3 |
| [Tracery](https://github.com/galaxykate/tracery) (JS) | Apache-2.0 | **portare in GDScript**: frasi varie per la Cronaca (IT/EN) | S2 |
| [Praxish](https://github.com/mkremins/praxish), [RePraxis](https://github.com/ShiJbey/RePraxis) | MIT | studiare: «pratiche sociali» (come in Versu) | più avanti |
| Beehave (MIT), LimboAI (MIT), Utility AI Pennycook (MIT) | MIT | **non usare in `sim/`**: lavorano con un nodo per personaggio, mentre la nostra simulazione è a tabelle, senza nodi, e deve girare `--headless` con migliaia di persone; LimboAI è un binario C++ (problemi su Raspberry). Il nostro Utility AI c'è già | — |
| Ensemble/CiF (BSD a 4 clausole), Felt (senza licenza), Versu (codice mai pubblicato), Cataclysm DDA (CC BY-SA 3.0), Relationship Web Lite (proprietario), grafica di 0 A.D. (CC BY-SA 3.0) | — | **esclusi** (si possono leggere solo i loro articoli scientifici) | — |

**Conclusione:** non esiste un addon Godot già pronto per la simulazione sociale. La strada migliore è riscrivere in
GDScript, nel nostro formato a tabelle, le idee migliori di TDRS, Neighborly, Talk of the Town e Unciv, e portare
Tracery per i testi. Così il codice resta leggero, deterministico e tutto AGPL.

## 10. Giochi open source, itch.io e Asset Library di Godot (seconda ricerca, 11/12)
Non esiste un god sim o un colony sim in Godot 4 completo e con una licenza adatta da riusare così com'è [N.D.].

| Progetto | Licenza | Uso proposto | Per quale passo |
|---|---|---|---|
| [colony-sim-tutorial](https://github.com/davisbrandon02/colony-sim-tutorial) (Godot 4) | MIT | studiare, poi eventualmente copiare pezzi: lavori e spostamenti dei coloni | 7e (lavori visibili) |
| [Ingnomia](https://github.com/rschurade/Ingnomia) (C++) | **AGPL-3.0 come noi**: il codice si può anche copiare (con i crediti); la grafica NO (è di Gnomoria, un gioco commerciale) | studiare: lavori, colonie grandi | 7e, espansione |
| [Serfdom](https://github.com/joshmitcho/Serfdom) (Godot 4) | GPL-3.0 | studiare: rapporti coi paesani, rivolta contro il re | S2, politica |
| [Space Station 14](https://github.com/space-wizards/space-station-14) (C#) | codice MIT; grafica CC BY-SA 3.0 e in parte NC (esclusa) | studiare: ruoli, sicurezza, arresti, crimini | S2, giustizia |
| [Widelands](https://github.com/widelands/widelands) (C++) | GPL-2.0-or-later | studiare: lavoratori, filiere, strade | economia |
| [Veloren](https://gitlab.com/veloren/veloren) (Rust) | GPL-3.0-or-later | studiare: villaggi simulati «a numeri» lontano dal giocatore | S3 (popolo aggregato) |
| [Microverse](https://github.com/KsanaDock/Microverse) (Godot 4) | codice MIT; grafica esclusa | studiare solo come salva la memoria; dipende da un'API di IA a pagamento: non è il nostro modello | — |
| Dialogue Manager (MIT) | MIT | forse più avanti, per i dialoghi nell'interfaccia | dopo |
| LimboAI, State Charts, plugin di salvataggio (MIT) | MIT | **non usare**: lavorano a nodi; il nostro salvataggio deterministico c'è già e funziona | — |
| Grafica LPC | CC BY-SA 3.0 oppure GPL-3.0 (si può scegliere GPL-3.0) | **non usare per ora**: è pixel art vista dall'alto e stonerebbe con il nostro stile (sprite isometrici da modelli 3D Kenney) | — |
| OpenTTD (GPL-2.0-only), Simutrans (Artistic), Breakpoint (senza licenza), Mindustry e Gaia Maker (fuori tema) | — | esclusi | — |

**Conclusione:** nessun download a mano serve. Per i lavori visibili (7e) e per la giustizia (S2) studiamo il codice di
colony-sim-tutorial, Ingnomia, Serfdom e Space Station 14; per S3 Veloren e Unciv.
