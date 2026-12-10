# God Simulator – Analisi della fase 1
*10/12/2026 · Claude (Opus) come Project Architect · stato: **BOZZA DA APPROVARE**. Nessun file di progetto Godot
creato. Etichette: [DATO] verificato · [STIMA] numero ragionato da misurare · [IPOTESI] da provare · [N.D.] non disponibile.*

---

## 0. In breve (leggi solo questo se hai poco tempo)
- **Si può fare?** Il **prototipo** (un villaggio vivo con famiglie, animali, stagioni, salvataggio e poteri divini
  base) sì, sul tuo PC, con Godot 4.7.2 e GDScript. Il **pianeta completo** con 14 ere tecnologiche è un lavoro di
  anni: si costruisce a strati, senza promettere date.
- **La regola d'oro:** la simulazione è un programma a sé che gira anche **senza grafica**. La grafica guarda e basta.
- **Il rischio n. 1 non è tecnico:** è volere tutto subito. Per questo la prima fase è piccola e misurabile.
- **Il rischio n. 2:** GDScript è lento per migliaia di persone. Lo misuriamo subito; se serve, solo i pezzi pesanti
  passano in C++ (GDExtension) più avanti.
- **Raspberry:** si decide **dopo**, con gli stessi test girati sul PC. La RAM si sceglie con un calcolo dai dati misurati.
- **Priorità:** oggi l'unica priorità attiva è VPCommunity/MIB e il Kickstarter finisce il 18/12. God Simulator va
  dichiarato come seconda priorità (massimo 2) oppure come progetto da sera/weekend. Lo decidi tu.

---

## 1. Fattibilità generale

| Parte | Giudizio | Perché |
|---|---|---|
| Terreno procedurale (altezze, acqua, foreste, colline) | ✅ Fattibile | Rumore (`FastNoiseLite`, già dentro Godot [DATO]) + regole per i biomi |
| Persone con identità, famiglia, età, morte, genealogia | ✅ Fattibile | Sono dati: tabelle con ID, genitori, date. Il difficile è solo la quantità |
| Bisogni → azioni (non movimento a caso) | ✅ Fattibile | «Utility AI»: ogni azione ha un punteggio dato da bisogni, distanza, risorse; vince la migliore |
| Animali, predazione, riproduzione | ✅ Fattibile | Stesso sistema, comportamenti più semplici, specie descritte da file di dati |
| Stagioni, giorno/notte, crescita vegetazione | ✅ Fattibile | Orologio del mondo + regole periodiche |
| Salvataggio completo e libro degli interventi | ✅ Fattibile | Va progettato dal primo giorno (versione del formato) |
| Velocità 1x–1000x | 🧪 Sperimentazione | Possibile solo se un «giro» della simulazione costa pochi millisecondi: da misurare |
| Migliaia di persone dettagliate | 🧪 Sperimentazione | Serve il sistema a livelli di dettaglio (§2.4) |
| Civiltà che inventano tecnologie diverse | 🧪 Sperimentazione | Albero di scoperte guidato da bisogni e risorse; difficile da bilanciare |
| Economia, commercio, guerre, politica | ⏳ Rimandare | Ha senso solo quando esistono più villaggi stabili |
| Clima globale, erosione, inquinamento | ⏳ Rimandare | Prima un clima locale semplice |
| Industria → informatica → spazio | ⏳ Rimandare | Fase lontana; prima deve reggere il villaggio |

---

## 2. Architettura tecnica consigliata

### 2.1 Cinque strati separati (come chiedi tu)
```
 INTERFACCIA (pannelli, poteri, velocità)  ──comandi──▶  ┐
 RENDERING  (disegna il mondo)   ◀──legge lo stato───    │
                                                         ▼
 SIMULAZIONE (le regole: vita, natura, villaggio…)  ◀▶  DATI DEL MONDO (tabelle)
                                                         │
 PERSISTENZA (salva/carica i DATI, niente grafica)  ◀────┘
```
- La **simulazione** sono script GDScript «puri» (non nodi della scena). Si può lanciare con
  `godot --headless` per i test e i benchmark, senza finestra.
- Il **rendering** legge i dati e disegna; **non cambia mai niente** del mondo.
- L'**interfaccia** non tocca i dati: manda **comandi** (es. «guarisci persona 1532»). I comandi entrano in una coda e la
  simulazione li applica all'inizio del giro successivo. Così ogni intervento divino è registrato e ripetibile.

### 2.2 I moduli: quali servono davvero
Dei 13 moduli proposti, **per il prototipo ne bastano 9**; gli altri nascono dentro questi e si separano quando crescono.

| Modulo | Nel prototipo | Cosa fa |
|---|---|---|
| World (orologio + seme) | ✅ | Tempo del mondo, calendario, stagioni, numeri casuali con seme, ordine dei sistemi |
| Terrain | ✅ | Mappa a quadretti divisa in **chunk** (blocchi da 32×32), altezza, acqua, bioma, fertilità |
| Nature | ✅ | Erba, bacche, alberi che crescono e vengono consumati; dopo: incendi, siccità |
| Life (umani) | ✅ | Identità, bisogni, azioni, famiglie, nascita, vecchiaia, morte |
| Animals | ✅ | Specie da file di dati, branchi, caccia, riproduzione |
| Settlement (embrione di Civiltà + Economia) | ✅ | Case, magazzino del cibo, campi, mestieri |
| History | ✅ | Cronaca degli eventi, biografie, albero genealogico |
| Divine | ✅ | Poteri come comandi + **Libro degli interventi** con le conseguenze |
| Save/Load + Benchmark | ✅ | Salvataggio a versioni; test di prestazioni automatici |
| Civilization, Economy, Technology | ⏳ | Si separano da Settlement quando ci sono più villaggi |
| Rendering / UI | ✅ | Strati a parte (non moduli della simulazione) |

### 2.3 Come comunicano
- Ogni giro (**tick**) la simulazione esegue i sistemi **sempre nello stesso ordine**: comandi → clima/stagione →
  natura → animali → persone → villaggio → storia.
- I sistemi non si chiamano a vicenda: scrivono **eventi** («nascita», «morte», «raccolto») in una lista. History li
  registra; Divine li usa per capire le conseguenze dei tuoi interventi.
- **Stesso seme + stessi comandi = stesso mondo.** È il test più importante: se cambia, c'è un errore.
  [IPOTESI] tra PC (x86) e Raspberry (ARM) i numeri decimali potrebbero dare piccole differenze: da verificare.
- **Dati in tabelle**, non un oggetto per persona: ogni proprietà è un array compatto (`PackedInt32Array`,
  `PackedFloat32Array`). È più veloce, usa meno RAM e si salva facilmente.

### 2.4 Livelli di dettaglio (il cuore delle prestazioni)
Distinguiamo sempre, come chiedi:

| | Chi | Ogni quanto si aggiorna | Identità |
|---|---|---|---|
| **1. Abitanti presenti nel mondo** | tutti | — | tutti hanno nome, genitori, storia |
| **2. Dettagliati** | vicino alla camera + chi segui | ogni ora di gioco | completa, si muovono sulla mappa |
| **3. Semplificati** | resto della regione attiva | ogni 6-24 ore di gioco, a turni | completa, ma «saltano» tra luoghi |
| **4. Aggregati** | regioni lontane (fase successiva) | ogni mese di gioco | statistiche (nascite/morti/cibo); chi conta resta con nome |

Nel prototipo usiamo i livelli 2 e 3. Il livello 4 arriva quando ci sono più regioni.
Il lavoro si **spalma**: in ogni giro si aggiorna solo una parte delle persone (es. un decimo), così il costo non
esplode con la popolazione.

### 2.5 Tempo, velocità e chiusura del programma
- 1 tick = 10 minuti di gioco [STIMA, da regolare]. A 1x un giorno di gioco dura qualche minuto reale (da decidere).
- A 10x, 100x, 1000x la simulazione fa più tick per fotogramma **con un budget di tempo** (es. 10 ms): se il PC non ce
  la fa, la velocità reale si mostra più bassa e non si blocca il programma.
- A velocità alte la grafica si aggiorna meno spesso.
- **Programma chiuso:** non può simulare. Alla riapertura propongo: «avanzamento offline» **facoltativo e con limite**
  (es. massimo 1 anno di gioco), fatto con il livello aggregato e con barra di avanzamento. Si può anche spegnere.

---

## 3. Struttura delle cartelle (proposta)
```
God_Simulator/
  ANALISI_FASE_1.md            ← questo file
  STATO.md                     ← stato e «PROSSIMA SESSIONE»
  CLAUDE.md                    ← regole del progetto (quando parte il codice)
  progetto/                    ← il progetto Godot
    project.godot
    sim/          (solo regole e dati, niente nodi grafici)
      core/       orologio, seme, coda comandi, eventi
      terrain/    nature/  life/  animals/  settlement/  history/  divine/
    data/         specie, mestieri, biomi (file .json/.tres scritti da noi)
    render/       disegno isometrico procedurale, shader
    ui/           pannelli, modalità Osservatore e Dio
    persistence/  salvataggio a versioni
    bench/        scene di benchmark, avvio headless, esporta CSV
    tests/        test automatici (nostro piccolo esecutore, nessuna libreria esterna)
  benchmark_risultati/         ← CSV e grafici delle misure (PC, Pi 4, Pi 5)
  docs/                        ← architettura, formato dei salvataggi, decisioni
```
Esperimenti e prove fuori da `progetto/` (cartella `prove/`, cancellata a fine lavoro).

---

## 4. Grafica isometrica procedurale senza immagini
**Si può fare** [DATO: Godot ha `Polygon2D`, disegno via codice `_draw()`, `MultiMeshInstance2D`, shader 2D].

Come:
- **Terreno:** ogni quadretto è un rombo; l'altezza alza il rombo e disegna i **due fianchi** (sinistro più scuro,
  destro più chiaro) → effetto «low-poly a gradini». Colore dal bioma, ombreggiatura da una direzione della luce.
- **Prestazioni:** un chunk 32×32 si disegna **una volta** in una mesh unica e si ridisegna solo se cambia (es.
  terremoto, foresta abbattuta). Chunk fuori schermo non si disegnano.
- **Alberi, rocce, case:** forme generate da regole (tronco + 2-3 poligoni per la chioma, con variazioni di seme).
  Tante copie uguali → `MultiMesh` (migliaia con un solo comando di disegno).
- **Persone e animali:** figurine geometriche (corpo + testa + colore del mestiere), animazione via codice
  (dondolio del passo). Da lontano diventano puntini.
- **Ombre:** poligono scurito e schiacciato a terra, spostato secondo l'ora del giorno.
- **Acqua:** shader semplice (onde e riflessi via codice).
- **Giorno/notte e stagioni:** `CanvasModulate` + colori dei biomi che cambiano (neve, foglie autunnali).

**Alternativa da provare una volta sola** [IPOTESI]: vero 3D low-poly con camera isometrica ortogonale. Dà ombre vere
più facilmente, ma pesa di più sul Raspberry. Nella fase 0 faccio **una prova di 1 giorno** delle due vie con lo
stesso terreno e misuro FPS; poi scegli tu guardandole.

---

## 5. Prestazioni attese sul PC (i7-7700HQ, 16 GB, GTX 1060)
Tutte **[STIMA]**: diventano dati solo dopo i benchmark della fase 0.

| Cosa | Stima | Collo di bottiglia |
|---|---|---|
| Disegno: terreno 256×256 + 5.000 figurine | 60 FPS | Nessuno serio sulla GTX 1060 con MultiMesh |
| Persone dettagliate a 1x, GDScript | 1.000–3.000 | Decisioni + ricerca del percorso |
| Persone totali con livelli di dettaglio | 5.000+ | RAM ok (pochi KB a persona); conta il tempo per giro |
| 1000x con 1.000 persone | da misurare | Probabile limite di GDScript |
| Salvataggio di 5.000 persone | meno di 1 s | Dati in tabelle compatte |

Il percorso (pathfinding) userà `AStarGrid2D`, già dentro Godot e scritto in C++ [DATO]. Se GDScript non basta, si
spostano in C++ (GDExtension) **solo** le parti misurate come lente, non tutto.

---

## 6. Strategia Raspberry Pi 4 contro Pi 5
- **Stesso test, stessa scena, stesso seme** su PC, Pi 4, Pi 5: la «scena benchmark» esegue da sola gli scenari
  100 → 250 → 500 → 1.000 → 2.500 → 5.000 abitanti e scrive un file CSV.
- Ogni scenario gira in 4 modi: **con grafica** e **senza grafica (headless)**, a **1x** e a **velocità massima**.
- Si misura: FPS, tempo per tick (media e peggiore 5%), RAM (del processo e di Godot), CPU (da `/proc`), temperatura
  e rallentamento per calore (`vcgencmd`), tempo di caricamento e salvataggio, numero di edifici/animali/eventi.
  GPU sul Pi: [N.D.] — si misura solo se un comando affidabile esiste.
- Durata minima di ogni prova: 10 minuti (il Pi rallenta quando scalda).
- **Nota dal calendario:** in arrivo c'è un **Pi 4 da 1 GB**. Per Godot con grafica 1 GB è probabilmente poco
  [STIMA]: lo useremo per la prova senza grafica e per capire il limite, non come scelta finale.
- (Fonti ufficiali su renderer e Vulkan del Pi: vedi §11.)

## 7. Come scegliere la RAM (con i dati, non a occhio)
1. Sul PC misuro la RAM con 100, 250, 500… abitanti.
2. Ricavo una retta: **RAM = base + (KB per abitante × abitanti) + (KB per animale × animali) + salvataggi**.
3. Aggiungo il sistema operativo del Pi (misurato sul Pi stesso, a vuoto) e un margine del 30%.
4. Scelgo il taglio di RAM più piccolo che ci sta per l'obiettivo che decidi tu (es. «3.000 abitanti a 60 FPS»).
5. Lo confermo con una prova vera sul Pi.

---

## 8. Rischi principali
| Rischio | Quanto | Cosa facciamo |
|---|---|---|
| Progetto troppo grande, non finisce mai | 🔴 alto | Fasi piccole con un «fatto» misurabile; niente ere tecnologiche prima di un villaggio stabile |
| Toglie tempo a VPCommunity e Kickstarter | 🔴 alto | Decidere la priorità adesso (massimo 2) |
| GDScript troppo lento | 🟡 medio | Benchmark dalla fase 0; C++ solo dove misurato |
| Comportamenti strani difficili da capire | 🟡 medio | Mondo ripetibile col seme + registro degli eventi + pannello «perché ha fatto questo» |
| Salvataggi vecchi che non si aprono più | 🟡 medio | Numero di versione nel file + convertitore |
| Codice di DeepSeek scritto male in sistemi grandi | 🟡 medio | Compiti piccoli, test automatici, mia revisione riga per riga |
| Grafica brutta senza immagini | 🟡 medio | Prova delle due vie (§4) e tua scelta su schermate vere |
| Raspberry insufficiente | 🟢 basso ora | Si decide alla fine, coi dati |
| Licenze | 🟢 basso | Tutto scritto da noi; progetti open source solo studiati, non copiati (§11) |

---

## 9. Roadmap a fasi (nessuna data promessa)
| Fase | Contenuto | «Fatto» quando… |
|---|---|---|
| **0. Fondamenta** | Progetto Godot, orologio, seme, coda comandi, eventi, esecutore di test, scena benchmark headless, prova grafica 2D contro 3D | I test passano; il benchmark scrive il CSV; stesso seme = stesso risultato |
| **1. Il mondo** | Terreno a chunk, acqua, biomi, rendering isometrico, camera con zoom, giorno/notte, stagioni | Mappa generata in meno di X s, 60 FPS sul PC |
| **2. Le persone** | Identità, bisogni, azioni, famiglie, nascita, vecchiaia, morte, genealogia, cronaca | 100 anni di gioco senza estinzioni assurde né crescita infinita |
| **3. La natura** | Vegetazione, 3 specie animali, caccia, riproduzione, prima agricoltura | Popolazioni che oscillano in modo credibile |
| **4. Il Dio** | Osservatore (seleziona, segui, schede, albero, cronaca, velocità) + primi poteri + Libro degli interventi | Ogni potere registrato con conseguenze |
| **5. Salvataggio e misure** | Salva/carica completo, campagna di benchmark PC | Mondo salvato = mondo ricaricato (test di confronto) |
| 6. Raspberry | Stessi benchmark su Pi 4 e Pi 5 | Scelta della scheda e della RAM coi dati |
| 7+. Civiltà | Più villaggi, scoperte, commercio, conflitti, livello aggregato, catastrofi | Da definire dopo la fase 6 |

---

## 10. Il primo prototipo (fasi 0–5)
- Mappa **128×128** quadretti [STIMA]: pianura, foresta, colline, lago, fiume.
- **1 villaggio** iniziale: 20-30 persone, 5-8 case, un magazzino, campi.
- **3 specie:** cervo (erbivoro), lupo (predatore), coniglio (piccolo, si riproduce in fretta).
- **Bisogni umani:** fame, sonno, riparo, socialità, salute. **Mestieri:** raccoglitore, cacciatore, contadino, costruttore.
- Coppie, figli, invecchiamento, malattia semplice, morte; ogni persona con biografia.
- Giorno/notte e 4 stagioni (l'inverno toglie bacche e ferma i campi).
- Prima agricoltura: semina in primavera, raccolto in estate/autunno.
- **Modalità Osservatore:** zoom, seleziona, segui, scheda persona, albero genealogico, cronaca, velocità 1x-1000x.
- **Modalità Dio (primi poteri):** guarisci, ferisci, elimina, pioggia/siccità, fai crescere una foresta, aggiungi
  animali. Tutti nel **Libro degli interventi** con le conseguenze (es. «siccità → raccolto −40% → 3 morti di fame»).
- Salvataggio e caricamento.
- Benchmark automatico 100 → 5.000.

**Cosa verificherai tu:** guardi il villaggio per 10 minuti e dici se le persone sembrano avere uno scopo; segui una
persona dalla nascita alla morte; usi un potere e leggi il Libro.

---

## 11. Fonti, Raspberry e progetti simili
*Fonti lette il 10/12/2026 dall'agente `ricercatore-fonti`.*

**Godot**
- [DATO] Oggi è uscita **Godot 4.8-stable**; sul PC c'è la 4.7.2 (18/08/2026). C'è anche l'editor per Linux arm64.
  https://godotengine.org/download/archive/
- [DATO, forum] Il 04/12/2026 un utente segnala che la 4.7.2 non parte più sul Pi 5 dopo un aggiornamento di Mesa;
  con la 4.8 funzionava. https://forum.godotengine.org/t/godot-4-7-2-stopped-working-on-raspberry-pi-5-after-standard-pi-software-updates/148084
  → **Proposta:** si parte sul PC con la 4.7.2 (già installata); prima delle prove Raspberry si passa alla 4.8
  (scaricarla richiede il tuo ok).
- [DATO] Misure disponibili in Godot: FPS, tempo per fotogramma, memoria statica, numero di oggetti, draw calls,
  memoria video. **La memoria statica non funziona nelle build finali**: nei benchmark useremo anche la RAM letta dal
  sistema (`/proc`). https://docs.godotengine.org/en/stable/classes/class_performance.html
- [DATO] `--headless` avvia senza finestra; `--quit-after N` chiude da solo. https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html
- [DATO] `WorkerThreadPool` divide un lavoro su più thread; l'albero della scena non è sicuro con i thread → conferma
  che la simulazione deve stare **fuori** dai nodi. https://docs.godotengine.org/en/stable/classes/class_workerthreadpool.html
- [DATO] Il C++ (GDExtension, `godot-cpp`) ha licenza MIT; si userebbe solo per le parti lente. [IPOTESI] va compilato
  a parte per il Raspberry (arm64).

**Raspberry Pi**
- [DATO] Renderer **Compatibility** (OpenGL 3.3 / ES 3) = il consigliato per hardware debole.
  https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- [DATO] Pi 4 e Pi 5: OpenGL ES 3.1 conforme (Mesa). Vulkan 1.2 conforme sul Pi 4 (fonte Raspberry, 2022). Vulkan
  sul Pi 5: [N.D.] da fonte ufficiale (solo fonti di terzi dicono 1.3).
  https://docs.mesa3d.org/drivers/v3d.html · https://www.raspberrypi.com/news/vulkan-update-version-1-2-conformance-for-raspberry-pi-4/
- [DATO, forum] Sul Pi il 2D va bene, il 3D è debole. Misure affidabili di FPS: [N.D.] → le faremo noi.
  → Conferma la scelta **2D** e rende la prova 3D (§4) solo un confronto.

**Progetti simili (si studiano, non si copia niente)**
| Progetto | Licenza codice | Cosa impariamo |
|---|---|---|
| Thrive (Godot, evoluzione/ecosistema) | GPL-3.0+ (asset CC BY-SA 3.0) | Il più vicino in Godot: ecosistemi e specie |
| Unciv (Civ, Java) | MPL-2.0 | Regole guidate da file di dati |
| Freeciv | GPL-2.0 | Civiltà e IA |
| OpenTTD | GPL-2.0 | Simulazione economica su mappe grandi |
| WorldEngine (Python) | MIT | Generazione di mondi: placche, erosione, piogge, biomi |
| Veloren (Rust) | GPL-3.0 | Mondo e villaggi che vanno avanti da soli |
- [DATO] WorldBox: Unity, a pagamento su Steam; codice pubblico non trovato ([IPOTESI] chiuso).
- GPL e CC BY-SA obbligano chi copia a pubblicare con la stessa licenza: **noi non copiamo**, leggiamo solo le idee.

---

## 12. Come lavoriamo (Opus + DeepSeek)
- Io scrivo a DeepSeek Flash **incarichi piccoli**: obiettivo, file, vincoli, test, criteri di accettazione.
- DeepSeek scrive il codice; io lo **leggo tutto**, eseguo i test (headless) e il benchmark; se non va, correggo l'incarico.
- Dopo 2 tentativi falliti con lo stesso approccio, cambio strategia.
- Ogni passo: stato dichiarato (verificato / non verificato / parziale) e commit.
- Nessuna libreria o asset esterno: tutto codice nostro.

## 13. Proposta concreta per la fase 1 di sviluppo (la «fase 0» della roadmap)
1. Tu scegli **nome** (§14) e **priorità**.
2. Creo la cartella del progetto Godot 4.7.2 + icona.
3. DeepSeek scrive, sotto la mia supervisione: orologio del mondo, seme, coda comandi, eventi, esecutore di test,
   benchmark headless con CSV.
4. Prova grafica: stesso terreno in 2D isometrico e in 3D ortogonale; tu scegli guardando.
5. Ti consegno: test che passano, primo CSV di misure, due schermate da confrontare.

## 14. Nome del progetto
Controllo del 10/12 su Steam, Google Play, itch.io. **Marchi registrati (EUIPO/TMview): [N.D.]**, il sito non si legge
in automatico: va controllato a mano prima di pubblicare qualsiasi cosa.

| Nome | Significato | Esito |
|---|---|---|
| **Animundi** (consigliato) | *anima mundi* = «l'anima del mondo»: un mondo vivo | Nessun gioco o app. ⚠️ Esiste Animundi S.r.l., studio di animazione a Roma (altro settore, ma italiano) |
| Theogonia | «nascita degli dei» (Esiodo) | Nessun gioco su Steam/Play. ⚠️ Su itch.io c'è «Theogony», un god game: nome simile |
| ~~AEVUM~~ | — | Già usato su Steam e Google Play |
| ~~Primordia~~ | — | Gioco famoso su Steam dal 2012 |
| ~~Genius Loci~~ | — | Vari giochi da game jam su itch.io |

Sottotitolo che resta: **«A Living World»**.
