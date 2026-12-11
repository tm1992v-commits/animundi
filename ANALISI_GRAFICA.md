# Analisi grafica – sprite 2D, modelli 3D o sistema misto? (bozza da approvare)
*11/12/2026. Richiesta di Carmelo: valutazione indipendente prima di cambiare la grafica. Nessun file scaricato e
nessun codice cambiato finché Carmelo non approva. [DATO] = misurato o letto su fonte; [STIMA]; [IPOTESI]; [N.D.].*

## 1. Com'è fatta oggi la grafica [DATO, misurato 11/12]
- È **già tutta 2D**: niente 3D, niente immagini caricate. Terreno, alberi, rocce e neve sono triangoli colorati
  disegnati dal codice, raggruppati in **16 blocchi** (uno per pezzo di mappa 32×32).
- Isola intera: **74.599 triangoli**, **16 MB di memoria video**, ~39 MB di RAM per il gioco.
- A 1000x: 56 FPS, ~2% della CPU del PC; gli scatti vengono solo dal ridisegno di tutta l'isola a ogni stagione
  (correzione O1 già in lavorazione).
- Stagioni e giorno/notte cambiano i colori senza nuove immagini.

**Conclusione onesta:** passare agli sprite **non fa risparmiare CPU** rispetto ad oggi: la grafica attuale è già molto
leggera. Gli sprite servono a una cosa diversa: **più bellezza, dettagli e animazioni** (animali credibili, edifici
ricchi). Hanno un costo: memoria per le immagini e lavoro della GPU sulle parti trasparenti sovrapposte, che sul
Raspberry Pi 4 è il punto debole [STIMA].

## 2. La mia proposta: sistema misto, scelto elemento per elemento
| Elemento | Soluzione consigliata | Perché |
|---|---|---|
| Terreno (rilievi, coste, acqua, neve) | **resta procedurale** (triangoli colorati) + in futuro un leggero shader per acqua e texture di dettaglio | infinite isole diverse, si modifica coi poteri divini, stagioni gratis, pochissima memoria |
| Alberi, piante, rocce | **sprite da un unico foglio di immagini (atlante)**, disegnati dentro il blocco del terreno (come oggi), con varianti | molto più belli; costo uguale a oggi perché restano statici |
| Edifici | **sprite** (più stadi: in costruzione, finito, rovinato, bruciato) | ricchezza di dettagli |
| Animali | **modelli 3D CC0 trasformati in sprite** con Blender (vedi §4) | animazioni credibili senza il costo del 3D in gioco |
| Persone | per ora figurine disegnate dal codice (piccole, tante); poi sprite come gli animali | le persone sono tante e piccole: il dettaglio si vede poco |
| Effetti (pioggia, neve, fumo, fuoco) | particelle 2D di Godot con poche piccole immagini | leggeri e belli |

**Perché non 3D in gioco:** sul Raspberry Pi 4 con il renderer Compatibility, centinaia di animali 3D animati
(ossa, ombre) costerebbero molto più di uno sprite [STIMA]. Il 3D si usa **solo per fabbricare le immagini**, non nel gioco.

## 3. Problemi e come si evitano
- **Memoria delle immagini.** Esempio: 12 animali × 8 direzioni × 6 animazioni × 6 fotogrammi a 64×64 px =
  ~56 MB non compressi [STIMA]. Soluzione: 4 direzioni disegnate + 4 a specchio (metà spazio), fotogrammi solo dove
  servono, compressione delle texture, fogli da massimo **4096 px** (limite del driver del Pi 4 [DATO]). Obiettivo:
  meno di 64 MB di immagini in tutto.
- **Sovrapposizioni trasparenti** (pesanti sulla GPU del Pi): niente strati inutili, sprite ritagliati stretti,
  ombre semplici.
- **Molti elementi insieme:** un solo disegno per tutti gli animali di una specie (MultiMesh) e solo quelli sullo schermo.
- **Profondità:** ordine per «x+y» della casella (già usato dal terreno); ogni sprite ha un «punto dei piedi».
- **Zoom:** due grandezze di ogni immagine (vicino/lontano); da lontano gli animali diventano puntini colorati.
- **Rotazione della visuale:** oggi non c'è. Consiglio di **non** fare la rotazione libera; se servirà, solo 4 scatti
  da 90° (e gli edifici avranno 4 lati disegnati).
- **Ripetitività:** 3-4 varianti per tipo + piccole differenze di colore, grandezza e specchio scelte da un hash della
  casella; **stagioni con uno shader che cambia la tavolozza** (un'immagine sola, colori di stagione), così non servono
  4 immagini per ogni pianta.
- **Stili mescolati:** il rischio più grande. Pacchetti diversi (Kenney, Quaternius, Gemini) hanno stili diversi e il
  mondo sembrerebbe un collage. Soluzione: **un'unica «fabbrica» di immagini** in Blender con la stessa camera
  isometrica, la stessa luce e la nostra tavolozza: tutto ciò che entra passa da lì e esce con lo stesso stile.

## 4. La «fabbrica» degli sprite (proposta)
1. Modello 3D CC0 (Quaternius, Poly Haven) o fatto da noi.
2. Script Blender nostro (`strumenti/fabbrica_sprite/`): camera ortogonale isometrica (stesso angolo del gioco), luce
   fissa, colori piatti con la nostra tavolozza, contorno leggero, render di ogni animazione in N direzioni.
3. Le immagini vengono montate in fogli (atlanti) con un file JSON che dice dove sta ogni fotogramma.
4. Blender è già installato sul PC [DATO].
Vantaggio: per aggiungere un animale basta un modello e una riga di dati; lo stile resta identico.

## 5. Elementi guidati dai dati (il motore grafico non cambia mai)
`data/visuals/<elemento>.json`, per esempio `deer.json`: foglio di immagini, grandezza, punto dei piedi, varianti,
direzioni, animazioni (`idle`, `walk`, `run`, `eat`, `sleep`, `flee`, `dead`), e la **tabella stato → aspetto**
(es. azione della simulazione `flee` → animazione `run`; salute bassa → colore più spento; bruciato → variante
`burnt`), più provenienza e licenza. La simulazione non sa nulla della grafica: la grafica legge lo stato con le
funzioni pubbliche dei blocchi (regola già in vigore).

## 6. Fonti degli asset (licenze verificate online l'11/12)
| Fonte | Licenza | Uso commerciale / modifica / repository pubblico | Attribuzione | Utile per |
|---|---|---|---|---|
| Quaternius – Ultimate Animated Animal Pack | CC0 [DATO] | sì / sì / sì | non obbligatoria | 12 animali animati (FBX, OBJ, Blend, glTF; walk, attack, death, jump…) → sprite |
| Quaternius – Stylized Nature MegaKit (parte gratuita) | CC0 [DATO] | sì / sì / sì | no | 40 alberi, 35 piante/fiori, 27 rocce → sprite |
| Kenney (pacchetti isometrici: Landscape, Miniature Farm, Buildings…) | CC0 [DATO] | sì / sì / sì | no | edifici e oggetti; stile diverso dal nostro, da usare come base o riferimento |
| Poly Haven, ambientCG | CC0 [DATO] | sì / sì / sì | no | texture e materiali per la fabbrica in Blender |
| OpenGameArt | dipende dall'asset | solo CC0, CC-BY 3.0/4.0, OGA-BY, CC-BY-SA 4.0, GPL3 [IPOTESI ragionata] | sì se BY | da controllare **uno per uno**, solo se caricati dall'autore; mai NC né GPL2-solo |
Compatibilità con AGPL [DATO, FSF e Creative Commons]: CC0 e CC BY 4.0 sì; CC BY-SA 4.0 solo verso GPLv3;
CC BY-SA 3.0 no. Ogni asset avrà la sua riga in `COPYRIGHT.md` e in `assets/LICENZE.md` con link e licenza.

## 7. Gemini (solo per ciò che manca)
- [DATO] Google non rivendica la proprietà delle immagini, ma può dare immagini uguali o simili ad altri; chi le usa
  risponde di eventuali somiglianze con opere protette. [DATO, US Copyright Office 01/2025] immagini fatte solo col
  prompt in genere **non** hanno diritto d'autore.
- Quindi: Gemini **solo** per elementi statici e per bozzetti di stile, mai per i fotogrammi delle animazioni (non
  resterebbero coerenti tra loro); ogni immagine ritoccata e passata dalla nostra tavolozza; dichiarata come «generata
  con AI» nel repository. Prima si fissa una **scheda di stile** (angolo, luce, tavolozza, contorno, misure) e si
  usano sempre gli stessi prompt salvati in `strumenti/prompt_gemini/`.

## 8. Piano proposto (ogni passo con ok)
1. **Ok di Carmelo** a questa analisi e al **download** del pacchetto animali Quaternius (CC0, sito ufficiale).
2. Prototipo piccolo: **1 animale** (es. cervo) e **1 tipo di albero** fatti con la fabbrica di Blender, messi in
   gioco accanto alla grafica attuale; 300 cervi in movimento.
3. Confronto prima/dopo: FPS, CPU, memoria video, scatti, e foto affiancate. Prova sul Raspberry quando disponibile.
4. Solo se il risultato piace e i numeri reggono: estendere ad animali e piante, poi edifici.
La grafica attuale resta come ripiego (si sceglie nelle impostazioni) finché la nuova non è verificata; git conserva
tutto. Il compito di stanotte (persone e piante disegnate dal codice) **non cambia**: serve per la partita di domani.

## 9. Esito del prototipo (11/12, approvato da Carmelo il prototipo)
Fatto: fabbrica in Blender (`strumenti/fabbrica_sprite/`), pecora CC0 in 8 direzioni e 4 animazioni, scena di prova
con 300 e 3000 pecore. Risultati in `progetto/prototipi/sprite/RISULTATI.md`: 300 animali costano ~1 ms per
fotogramma sul PC e +7 MB di memoria video; la GPU non è il limite. Da risolvere prima del gioco vero: profondità
rispetto agli alberi, stile un po' più piatto, animazioni mangiare/dormire. Il gioco non è stato toccato.

