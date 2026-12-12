# Animundi – Mappa dell'interfaccia in gioco
*Creato il 12/12/2026 su richiesta di Carmelo: «l'interfaccia di gioco che si adatti a tutte le funzioni del nostro
gioco, e che ordini e mostri tutte le funzioni». Ogni meccanica nuova sa già dove va. Il menu d'avvio sta in
`MENU_DA_FARE.md`; le fonti delle meccaniche in `FONTI_DA_TRADURRE.md`.*

## Da dove viene l'organizzazione (idee, non codice)
Struttura comune ai giochi aperti del genere, studiata il 12/12: **Unciv** (fatto per il telefono: barra in alto a
due righe sugli schermi stretti, «Panoramica» a schede, pulsanti grandi che compaiono solo quando servono, colonna di
notifiche raggruppate e cliccabili), **Widelands** (menu Statistiche, Messaggi col numero dei nuovi, Obiettivi,
Enciclopedia), **OpenTTD** (barra che si divide in due sugli schermi stretti), **0 A.D.** (pannello della selezione in
basso). Pezzi: quelli di Godot (TabContainer, Window, tooltip, SubViewport per la minimappa); in più, solo dopo aver
letto il file di licenza e provato col dito: **TauPlot** (grafici, BSD-3, Godot 4.5+ → da verificare con la nostra
4.7), **EasyNotify** (toast, MIT), **Tree Maps** (albero delle tecnologie, MIT), **Radial Menu Control** (MIT).
Esclusi: Tooltips Pro (licenza «anticapitalista»), Fake OS UI Kit (a pagamento).

## Le 7 zone (uguali su tutti gli schermi, cambia solo come si dispongono)
```
┌──────────────────────────────────────────────────────────────┐
│ ☰  Anno 4 · Primavera · 08:00 │ 👥31 🍞4225 🪵59 🐇42 │ ⏸ 1× 10× 100× │ 🔔3  📊 │  ← 1 barra in alto
├──────────────────────────────────────────────────────────────┤
│                                                  │ 4 notifiche│
│                    MONDO (isola)                 │  (colonna, │
│                                                  │  nascondi- │
│  7 minimappa (si apre/chiude)                    │  bile)     │
│                                                  ├────────────┤
│                                                  │ 5 scheda   │
│                                                  │ selezione  │
├──────────────────────────────────────────────────┴────────────┤
│  2 barra dei poteri:  ✚ Guarisci  ✖ Ferisci  🌧 Pioggia  … ⋯ │
└──────────────────────────────────────────────────────────────┘
   3 Panoramica a schede (📊)   6 Enciclopedia (tocca un nome)
```
Sul telefono / 480×320: barra in alto su due righe, notifiche = campanella col numero, scheda della selezione dal
basso a tutto schermo, Panoramica a tutto schermo, minimappa nascosta. Sul PC: notifiche e scheda a destra,
Panoramica come finestra al centro. Pulsanti ≥ 48 px, tutto col dito, scorrimento con trascinamento.

## Dove va ogni funzione
| Funzione | Zona | Come si apre | Stato |
|---|---|---|---|
| Data, stagione, ora | 1 barra in alto | sempre visibile | ✅ |
| Persone, cibo, legna | 1 barra in alto | tocco → Panoramica · Statistiche | ✅ (tocco ⏳) |
| Animali | 1 barra in alto (🐇) | tocco → Panoramica · Natura | ⏳ A1 |
| Velocità (Pausa 1× 10× 100× 1000×) | 1 barra in alto | sempre | ✅ |
| Menu ☰: Salva, Carica, Opzioni, Lingua, Enciclopedia, Menu principale, Esci | 1 barra in alto | tocco su ☰ | ⏳ M1 |
| «Il villaggio ti conosce / non ti conosce» (fede) | 1 barra in alto | tocco → Panoramica · Fede | ✅ (tocco ⏳) |
| Poteri sulla persona (Guarisci, Ferisci, Elimina, Fai rubare) | 5 scheda della persona | tocco sulla persona | ✅ |
| Poteri sul mondo (pioggia, siccità, foresta, animali…) | 2 barra dei poteri | tocco sul potere, poi sul mondo; «⋯» = menu radiale con gli altri | ⏳ clima |
| Scheda della persona: bisogni, credenze, carattere, rapporti, famiglia, biografia | 5 scheda della selezione | tocco sulla persona | ✅ |
| Scheda dell'animale: specie, età, cosa fa | 5 scheda della selezione | tocco sull'animale | ⏳ A1b |
| Scheda dell'edificio: chi ci vive/lavora, scorte, produzione | 5 scheda della selezione | tocco sull'edificio | ⏳ |
| Cronaca (cosa succede nel villaggio) | 4 notifiche + Panoramica · Cronaca | campanella / voce cliccabile → porta sul punto | ✅ come pannello (⏳ come notifiche) |
| Libro degli interventi (cosa hai fatto tu) | 3 Panoramica · Libro | 📊 | ✅ come pannello |
| Isola intera | 7 minimappa | tocco sulla minimappa / pulsante | ✅ come pulsante |
| Statistiche e grafici (popolazione, nascite/morti, cibo, legna, animali, furti, amicizie) | 3 Panoramica · Statistiche | 📊 | ⏳ (TauPlot) |
| Popolazione: elenco delle persone, filtri (età, mestiere, carattere) | 3 Panoramica · Popolazione | 📊 | ⏳ |
| Rapporti: amicizie e inimicizie del villaggio | 3 Panoramica · Società | 📊 | ⏳ |
| Giustizia: furti, colpevoli, punizioni, prigione | 3 Panoramica · Giustizia | 📊 (scheda spenta finché non succede niente) | ⏳ S2c |
| Natura e animali: specie, quanti, caccia, pesca, allevamenti | 3 Panoramica · Natura | 📊 | ⏳ A1-A2 |
| Economia: mercato, prezzi, ricchi e poveri, scambi | 3 Panoramica · Economia | 📊 | ⏳ E1 |
| Edifici e magazzino | 3 Panoramica · Villaggio | 📊 | ⏳ |
| Tecnologie (albero) | pulsante grande accanto a 📊, compare quando c'è la prima tecnologia | tocco | ⏳ punto 5 |
| Popoli e diplomazia | pulsante grande, compare quando si conosce un altro popolo | tocco | ⏳ S3 |
| Re e regno: tasse, rivolte, trono, territori | 3 Panoramica · Regno | 📊 (compare col primo re) | ⏳ Minerva |
| Clima e disastri | 4 notifiche (avviso) + 2 poteri pioggia/siccità | automatico | ⏳ |
| Obiettivi, missioni, eventi di stagione | pulsante grande «Obiettivi» + 4 notifiche | tocco | ⏳ dopo la versione giocabile |
| Gioca un personaggio (re, abitante, pirata) | 5 scheda della persona: pulsante «Gioca lui» → barra delle sue azioni al posto della 2 | tocco | ⏳ |
| Enciclopedia: specie, edifici, tratti, regole, fonti | 6 | tocco su un nome o un'icona, o dal menu ☰ | ⏳ |
| Filtri della mappa (fede, rapporti, cibo, animali) | 7 minimappa / pulsante | tocco | ⏳ |

## Regole dell'interfaccia (da Unciv, adattate)
1. Un pulsante compare solo quando la sua funzione esiste nella partita (niente pulsanti vuoti).
2. Una scheda della Panoramica senza contenuto si vede ma è spenta.
3. Ogni notifica e ogni nome sono toccabili e portano al punto o alla scheda.
4. Stessa struttura su tutti gli schermi; cambia solo la disposizione (prove a 480×320, 800×480, 1280×720, 1920×1080).
5. Ogni meccanica nuova porta con sé la sua voce in questa tabella e la sua scheda/notifica.

## Ordine proposto
M1: menu d'avvio + ☰ (vedi `MENU_DA_FARE.md`). **M2: le 7 zone** con quello che c'è già (barra in alto toccabile,
Panoramica con Cronaca, Libro, Statistiche, Popolazione; notifiche con campanella; minimappa). Poi ogni meccanica
aggiunge la sua scheda.
