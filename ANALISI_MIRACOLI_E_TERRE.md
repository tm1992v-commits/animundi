# Analisi: miracoli ricordati (idea 3) e terre sconosciute (idea 1)
*11/12/2026 — scelte da Carmelo («procedi» sul consiglio). Solo analisi e piano: nessun codice finché Carmelo non dà l'ok.*

## Come è oggi [DATO, letto nel codice]
- Poteri: solo `life_heal`, `life_harm`, `life_kill` (in `sim/life/life_system.gd`). Ognuno scrive un evento
  `divine_*` nel registro eventi, con la persona colpita come soggetto. Nessuno «vede» il miracolo.
- Persone: tabelle compatte in `sim/life/population.gd` (posizione, bisogni, famiglia), nessuna memoria.
- Mappa: un'isola 128×128 (`data/terrain.json`), tutta visibile, nessuna nozione di «conosciuto».
- Regola del progetto: ogni sistema è un blocco a sé (`SimSystem`), dati in `data/*.json`, parla con eventi e comandi,
  legge gli altri blocchi solo con le loro funzioni pubbliche. Tutto deve girare `--headless`.

## Idea 3 — Le persone notano i miracoli (blocco nuovo `sim/belief/`)
1. **Testimoni:** a ogni evento `divine_*` il blocco guarda chi è vivo entro un raggio (es. 6 caselle, in `data/belief.json`)
   e gli dà un **ricordo**: chi, cosa, dove, quando, forza 1,0. Il colpito ricorda sempre.
2. **Buono o cattivo:** una tabella nei dati dice se un evento è un dono (guarire) o una punizione (ferire, uccidere).
   I poteri futuri (pioggia, siccità…) si aggiungono solo con una riga nei dati.
3. **Fede e paura:** ogni persona ha due valori 0..1 verso di te. Un dono alza la fede, una punizione la paura.
   Col tempo calano piano se non succede niente.
4. **Racconti:** quando due persone socializzano, chi ricorda racconta: l'altro riceve il ricordo più debole
   («l'ha sentito dire»). Quando muore l'ultimo che ricorda, il miracolo è dimenticato → evento in Cronaca.
5. **Luoghi sacri:** se in un punto ci sono abbastanza ricordi forti di doni → nasce un luogo sacro (evento, segno
   sulla mappa). Con le punizioni → luogo maledetto, che le persone evitano un po'.
6. **Cosa vedi tu:** nel Libro degli interventi, per ogni intervento: testimoni, quanti lo ricordano oggi.
   Nella scheda persona: fede, paura, ricordi. In alto: «il villaggio ti ama / ti teme».

Cosa serve agli altri blocchi: solo una funzione pubblica nuova in LifeSystem, «persone vive entro un raggio»,
e un evento quando due persone socializzano. Costo [STIMA]: pochi ricordi per persona, trascurabile anche sul Raspberry.

## Idea 1 — Terre sconosciute (blocco nuovo `sim/explore/`)
1. **Nebbia:** ogni villaggio ha una mappa di ciò che conosce (1 byte per casella: 64 KB a 256×256). Una casella
   diventa conosciuta quando una persona la vede (raggio di vista nei dati).
2. **Scoperte con un nome:** la mappa viene divisa in **regioni** (lago, bosco, monte, altra isola). Il primo che ne
   vede una la scopre: «Mara Lunga scopre il Bosco Grande, anno 12» → Cronaca e scheda persona.
3. **Esploratori:** le persone curiose (tratto già presente) a volte vanno verso il bordo del conosciuto.
4. **Tu vedi tutto:** pulsante «vista del popolo» per mostrare la nebbia come la vede il villaggio.
5. **Mondo più grande:** generatore ad **arcipelago** (isola di partenza + altre isole), mappa da 128 a 256.
   Da misurare prima: avvio, percorsi, disegno, Raspberry (oggi l'isola intera si disegna in ~220 ms [DATO]).
6. **Barche:** solo dopo, quando ci saranno le tecnologie (idea 6). Prima di allora le altre isole si vedono
   dalla costa ma non si raggiungono.

## Ordine di lavoro proposto (piccoli passi, ognuno con test)
| Passo | Cosa | Prova di fine |
|---|---|---|
| 5a | Testimoni e ricordi | test: chi è nel raggio ricorda, chi è fuori no; salva/riprendi; stesso seme = stessa storia |
| 5b | Fede, paura, racconti, oblio | test: il ricordo passa parlando e sparisce con l'ultimo testimone |
| 5c | Luoghi sacri e maledetti | test di soglia + foto a 480×320 e 1920×1080 |
| 5d | Libro degli interventi e scheda persona | foto alle 4 risoluzioni, IT/EN |
| 6a | Nebbia e regioni con scoperte, sull'isola di oggi | test + partita di 60 anni: tutto scoperto? da chi? |
| 6b | Arcipelago 256×256 | misure prima/dopo (avvio, FPS, memoria); si fa solo se restano buone |
| 6c | Barche | dopo le tecnologie |

## Rischi e limiti
- **DeepSeek:** il codice lo scrive DeepSeek Flash. Se la ricarica resta rifiutata, i passi si fermano, a meno che
  Carmelo non autorizzi Opus a scriverli.
- 6b è il passo più pesante (raddoppia il lato della mappa = 4 volte le caselle). Se le misure peggiorano troppo,
  si resta a 128 con più isolette piccole.
- Non verificato: come si comportano fede e paura in partite lunghe (si regola nei dati dopo le prove).
