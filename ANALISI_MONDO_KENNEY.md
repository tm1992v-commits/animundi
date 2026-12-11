# Analisi: il mondo in stile Kenney · Analysis: a Kenney-style world
*Bozza di Opus, 11/12/2026 sera. Da approvare da Carmelo prima di scrivere codice.*

## Decisione di partenza (Carmelo, 11/12 sera)
Carmelo ha visto la prova Blender dell'altra sessione: un pezzo di mondo fatto solo con pezzi Kenney (prato a
piastrelle, strade, fiume, grano con staccionate, fiori, rocce, case del Fantasy Town Kit, Mini Characters, pecore
Quaternius, alberi a punta rifatti in 3D). La preferisce al disegno procedurale di oggi, anche se costa più lavoro.
Gli **alberi a punta restano nostri**, ma vanno rifatti nello stesso stile 3D. Tutto il resto (piante, persone,
animali, oggetti) viene da pacchetti già pronti con licenza compatibile.

## Che cosa cambia e che cosa no
- **Non cambia la simulazione.** `sim/terrain` continua a generare la stessa isola, con le stesse caselle, gli
  stessi 7 biomi (acqua, sabbia, prato, foresta, collina, roccia, neve) e le altezze da 0 a 9. Stesso seme, stessa
  isola: cambia solo come la si disegna.
- **Cambia il disegno del terreno** (`render/terrain_renderer.gd`, `terrain_palette.gd`, `plant_painter.gd`). Oggi
  ogni casella è fatta di triangoli colorati: una mesh per chunk (32×32 caselle, 16 chunk), una versione per
  stagione già pronta in memoria. Domani ogni casella sarà un pezzo di immagine preso da un atlante di piastrelle
  Kenney, preparato in anticipo dalla fabbrica degli sprite.
- **Resta l'impalcatura del disegno.** La divisione in chunk, la cache delle 4 stagioni (al cambio di stagione si
  scambia solo il riferimento), la preparazione distribuita nei fotogrammi e l'ordine di profondità restano. La mesh
  di un chunk passa da «triangoli con colore» a «quadrati con coordinate di texture», con un solo atlante per
  stagione. Il numero di chiamate di disegno non cambia: una per chunk.

## Cosa la prova non mostra ancora (foto `docs/prototipi/mondo_kenney_*.png`)
La prova è un pezzo **piatto** di pianura: prato, strade, fiume, campo, case, alberi. La nostra isola ha invece
coste, sabbia, colline fino a 9 gradini, rocce e neve. Sono proprio le parti più difficili da fare con le
piastrelle (fianchi, angoli, rive in salita), e l'aspetto Kenney lì non è ancora stato visto. Per questo il passo
9a include una foto 6×6 con un dislivello di 3 gradini, una riva e un angolo di scogliera, prima di scrivere codice
nel gioco. Va notato anche che nella prova le strade e il fiume sono larghi e curvi (pezzi Kenney fatti apposta),
mentre le nostre strade del 7c sono larghe una casella: si usano i pezzi `ground_path*` da una casella.

## Risultati della prova 9a (11/12 sera, `docs/prototipi/mondo_kenney_dislivelli.png`)
Script: `strumenti/fabbrica_sprite/prova_dislivelli_kenney.py` (isola 14×14, gradini da 0 a 7, mare, sabbia, prato,
bosco di pini nostri in 3D, collina, roccia).
- **Misure dei pezzi Kenney** (Nature Kit): la casella è 1×1. `cliff_block` è alto 1, `cliff_blockHalf` 0,5,
  `cliff_blockQuarter` 0,25. Il prato `ground_grass` è una lastra senza spessore a quota −0,05.
- **Un gradino del gioco = un quarto di blocco.** Con la camera 2:1 un quarto di blocco viene circa 7 px, contro i
  nostri 9 px (`HEIGHT_STEP`). Per il passo 9c ci sono due scelte: portare `HEIGHT_STEP` a circa 7,3 oppure
  stirare i fianchi in altezza di 1,23 volte. La prima è più pulita, e la simulazione non usa quel numero.
- **I fianchi a strati si leggono bene**, anche 7 gradini impilati: le colline sembrano terrazze, come nei giochi
  Kenney.
- **Il mare non c'è nel pacchetto:** `ground_riverTile` è una pozza sul prato. Il mare resta una lastra d'acqua
  nostra (con il riflesso di oggi). I pezzi `ground_river*` servono per i fiumi, quando la simulazione li avrà.
- **Colori da correggere nella fabbrica:** il prato Kenney è verde acqua (portato al nostro verde). I pezzi
  «stone» hanno fianchi e rocce azzurro ghiaccio (portati al grigio). I pezzi «rock» sono rossicci: vanno bene come
  terra sotto il prato.
- **Righe sottili fra le caselle:** si vedono i bordi di ogni piastrella. È un effetto «a scacchiera» gradevole, ma
  diverso dal gioco di oggi: da decidere se tenerlo.
- **Gli alberi a punta nostri in 3D** stanno bene accanto ai pezzi Kenney.

## Meno squadrato (Carmelo 11/12: «mi sembra tutto troppo quadrato»)
Il quadrato viene dalla disposizione, non dai modelli. Provato in `prova_dislivelli_kenney.py … morbido`, foto
`docs/prototipi/mondo_kenney_dislivelli_morbido.png` e confronto `mondo_kenney_prima_dopo_morbido.png`:
1. **Angoli esterni smussati.** Dove i due vicini di lato e quello in diagonale sono più bassi, la casella usa il
   blocco diagonale Kenney (`cliff_blockDiagonal_*`, che taglia l'angolo +x +y; ruotato di 90° per gli altri tre)
   schiacciato a un quarto d'altezza. Coste e terrazze diventano frastagliate e oblique. Nel catalogo sono 4
   rotazioni per tipo di fianco, prerese come le altre piastrelle.
2. **Niente righe fra le caselle.** Le piastrelle si rendono senza contorno sui lati interni; il contorno resta
   solo sulla sagoma dei fianchi. Nella prova il terreno è unito in un solo pezzo. Effetto collaterale: le terrazze
   si leggono un po' meno, dai fianchi ma non più da una linea sul bordo. Nel 9b si può provare una linea chiara
   solo sul bordo in cima ai fianchi.
3. **Decorazioni fuori griglia.** Erba alta, cespugli, fiori e rocce sono spostati fino a mezza casella, anche a
   cavallo dei bordi. Nel gioco la posizione esce dall'hash della casella, come oggi.
4. **Sentieri e strade curvi.** Nella prova c'è un sentiero di pietre libere lungo una curva. Nel gioco le strade
   del 7c seguono già i cammini: con i pezzi `ground_pathBend/Corner/Split` scelti dalla maschera dei 4 vicini
   vengono curve. Lo stesso vale per i fiumi (`ground_riverBend/Corner`).
5. **Roccia con profondità (Carmelo 11/12: «contorni di nero e sfumature di grigio più scuro e nero»).** I fianchi
   della pietra scuriscono di circa l'8 % a ogni gradino sotto la cima, fino al quasi nero. Ogni terrazza di
   roccia ha un contorno nero spesso (nella prova è un guscio rovesciato). Nel 9b la sfumatura si ottiene con un
   fianco preresso per profondità (0-7) e il contorno con una linea nera sulla sagoma della piastrella di roccia.
6. **Ancora da provare:** case con direzioni diverse (il 7c le orienta già verso la strada) e campi di misure
   diverse, quando la simulazione avrà i campi. Una parte di blocchi resta: è lo stile Kenney.

## Tre strade possibili, e quale consiglio
| Strada | Com'è | Pro | Contro |
|---|---|---|---|
| **A. Piastrelle prerese (consigliata)** | La fabbrica rende in Blender ogni pezzo Kenney (cima della casella e fianchi) con la camera del gioco. Il gioco le compone in 2D come oggi. | Stessa architettura 2D, stessa profondità con persone e case. Su Raspberry costa come oggi: un atlante e una mesh per chunk. Luce e contorno uguali alle case e alle persone, perché escono dalla stessa fabbrica. | Bisogna scegliere bene il catalogo dei pezzi (bordi, angoli, fianchi) e fare l'auto-piastrellatura. |
| B. Mondo 3D vero in Godot | Pezzi .glb messi in una scena 3D con camera ortogonale; persone e case restano in 2D sopra. | È identico alla prova Blender, senza prerendering. | Persone 2D dietro alberi 3D: l'ordine di profondità si rompe. Due mondi da tenere allineati, ombre e luci 3D su Raspberry, molto lavoro su `render/` e sul tocco. |
| C. Prerendere il mondo intero | Un'immagine grande per seme. | La più bella. | L'isola cambia (poteri, case, stagioni) ed è diversa per ogni seme: non si può. |

**Consiglio la strada A.** Si ottiene l'aspetto della prova senza cambiare il modo in cui gioco, tocco e
profondità funzionano oggi.

## Il catalogo delle piastrelle (dai pacchetti già scaricati)
| Nel gioco | Pezzo Kenney (Nature Kit salvo nota) | Note |
|---|---|---|
| Prato, foresta | `ground_grass` (più 2-3 varianti di luce) | Il prato originale è verde acqua (0,17/0,85/0,72): la fabbrica lo porta al nostro verde, come nella seconda foto della prova. |
| Strade del villaggio (7c) | `ground_path*` (dritta, curva, incrocio, a T, fine, piastrella) | Le varianti si scelgono guardando le 4 caselle vicine (maschera a 4 bit). |
| Sabbia | `platform_beach` oppure `ground_grass` ricolorato | Da provare. |
| Acqua, riva | `ground_river*` per i fiumi e le rive; mare = piastrella d'acqua piatta e animata | Il riflesso di oggi resta come effetto a parte. |
| Dislivelli | `cliff_block*_rock/_stone` (blocco, mezzo, quarto, angoli, angoli interni) | Il salto di una casella (oggi 9 px) va fatto coincidere con un pezzo Kenney, probabilmente il quarto di blocco: **da misurare** con la fabbrica. |
| Collina, roccia | `cliff_*_rock` per i fianchi, `stone_*` e `rock_*` sopra | |
| Neve | pezzi `_stone` ricolorati di bianco nell'atlante «inverno» e nelle alte quote | |
| Alberi a punta | **nostri, rifatti in 3D** (low-poly a cono come oggi) e resi dalla fabbrica | Come nella prova dell'altra sessione. |
| Alberi tondi, cespugli, fiori, funghi, grano, zucche, ceppi | `tree_*`, `plant_bush*`, `flower_*`, `mushroom_*`, `crop*`, `stump_*` | Verde adattato al nostro (foto `docs/prototipi/kenney_persone_piante_confronto.png`). |
| Staccionate, ponti | `fence_*`, `bridge_*` | Per i campi e i fiumi, quando la simulazione li avrà. |

## Altezze
- Oggi un gradino è 9 px su una casella larga 48 px. Se il quarto di blocco Kenney, reso dalla fabbrica, misura
  circa così, si tiene `HEIGHT_STEP`. Altrimenti si cambia la costante e si rifà la foto (il gioco non dipende da
  quel numero, solo il disegno).
- Ogni casella più alta della vicina davanti mostra i suoi fianchi: 1 pezzo di fianco per gradino, scelto fra
  roccia e terra a seconda del bioma. Oggi i gradini arrivano a 9, quindi al massimo 9 pezzi impilati: nella mesh
  sono solo quadrati in più, non costano niente di speciale.

## Stagioni
Quattro atlanti (primavera, estate, autunno, inverno) prodotti dalla fabbrica con colori diversi: lo stesso
`stile_animundi.py` più una tabella di tinte per stagione. Al cambio di stagione si scambia la texture, come oggi
si scambia la mesh: nessun costo nel fotogramma. Gli alberi tondi usano già le versioni `_fall` e `_dark` del
pacchetto.

## Peso su Raspberry Pi 4 (stime da verificare con una misura)
- **Atlante:** circa 80 pezzi × 4 stagioni, ciascuno di 96×96 px (il doppio della casella, per lo zoom), sono
  circa 12 MB non compressi. Ogni foglio resta sotto i 4096 px (limite del driver). Con la compressione ETC2/VRAM
  scende a circa 3 MB.
- **Disegno:** 16 384 caselle in 16 chunk, una chiamata per chunk, come oggi. La mesh con le UV pesa poco più di
  quella a colori. Da misurare con `strumenti/misura_scatti_1000x.gd` e con il banco del terreno, prima e dopo.
- **Preparazione:** oggi un chunk costa circa 15 ms (calcolo dei triangoli). Con le piastrelle è solo una ricerca
  in una tabella, quindi dovrebbe costare meno.

## Ordine di lavoro proposto (un compito per volta, ognuno con foto e test)
1. **9a – Misure e catalogo (Opus, senza codice di gioco).** La fabbrica rende 10-15 pezzi chiave con la camera del
   gioco e misura casella, gradino e fianchi. Una foto 3×3 fuori dal gioco per controllare che i pezzi combacino.
2. **9b – Fabbrica delle piastrelle.** Un nuovo `rendi_piastrelle.py` produce atlante e JSON (nome del pezzo,
   rettangolo, ancora) per le 4 stagioni, con il verde adattato. Test: ogni pezzo del catalogo è presente.
3. **9c – Terreno a piastrelle nel gioco.** `terrain_renderer` disegna quadrati con UV invece dei triangoli; si
   tiene il disegno vecchio dietro un'opzione finché le foto non convincono. Test: stessa isola, stesso numero di
   caselle, cache delle stagioni ancora gratuita.
4. **9d – Bordi.** Rive, sabbia e strade con la maschera dei vicini; fianchi delle scogliere.
5. **9e – Alberi e piante come sprite.** I nostri alberi a punta in 3D e i pezzi Kenney nello strato delle piante.
6. **9f – Persone e animali Kenney.** Le Mini Characters alla misura che sceglie Carmelo (1,5x o 2x).
7. Ogni passo: misura a 1000x su PC e una prova su Raspberry quando possibile.

## Da decidere con Carmelo
- **Roccia:** la versione con contorno nero e fianchi sfumati va bene per ora («si avvicina a quello che avevo in
  mente»), da rivedere più avanti, possibilmente con un'immagine di riferimento.
- La sabbia: piastrella da spiaggia Kenney o prato ricolorato?
- Quale verde, se le due foto della prova non bastano a sceglierlo.
- Misura delle persone (foto di confronto: 1,5x o 2x).
- Tenere il vecchio disegno come opzione «leggera» per macchine deboli, o toglierlo del tutto alla fine?

## Licenze
Tutti i pezzi elencati sono Kenney CC0, già scaricati e già scritti in `COPYRIGHT.md`. Gli alberi a punta rifatti
sono nostri: AGPL-3.0-or-later come tutto il progetto (`COPYRIGHT.md`).
