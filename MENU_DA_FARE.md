# Animundi – Menu e schermate (scaletta)
*Creato il 12/12/2026 su richiesta di Carmelo: partire da un menu già pronto e aggiungere tutto quello che serve alle
meccaniche che traduciamo. Collegato a `FONTI_DA_TRADURRE.md`. Stato: ✅ c'è · 🧩 dal template · ⏳ da fare.*

## Base: Maaack «Godot Game Template» (MIT)
https://github.com/Maaack/Godot-Game-Template · v1.8.1 (10/12/2026) · Godot 4.4+ (noi 4.7.2) · licenza MIT letta da
Opus il 12/12 (`LICENSE.txt`), icone dei tasti Kenney CC0. **Da togliere:** logo di Godot (CC BY 4.0) e logo di Git
(CC BY 3.0), non servono. Avviso MIT nei crediti e riga in `COPYRIGHT.md`. Tutto in `addons/`, nessun addon di altri.
Da adattare: tocco e schermi piccoli (480×320, regola di Carmelo 11/12), italiano e inglese (il template ha EN, FR,
ZH: si aggiungono le nostre chiavi), scelta della lingua nel menu (manca).
Grafica dei menu: Kenney UI Pack (CC0, da scaricare col browser; Carmelo clicca Salva).

## Schermate generali
| Schermata | Da dove | Stato |
|---|---|---|
| Apertura col logo di Animundi | 🧩 template | ⏳ |
| Menu principale: Nuova partita, Continua, Carica, Opzioni, Crediti, Esci | 🧩 template (+ Carica nostro) | ⏳ |
| Schermata di caricamento | 🧩 template | ⏳ |
| Pausa: Riprendi, Salva, Menu principale, Esci | 🧩 template (+ Salva nostro) | ⏳ |
| Opzioni audio (generale, musica, effetti, muto) | 🧩 template | ⏳ |
| Opzioni video (schermo intero, risoluzione, V-Sync) | 🧩 template | ⏳ |
| Opzioni comandi (rimappatura tasti; su telefono nascosta) | 🧩 template | ⏳ |
| **Lingua** italiano / inglese | nostro (`locale_settings.gd` c'è già) | ⏳ |
| **Dimensione dell'interfaccia** (`ui_scale.gd` c'è già), salvataggio automatico ogni N minuti, pausa automatica sugli eventi importanti | nostro | ⏳ |
| Crediti (da `COPYRIGHT.md`: Kenney, Quaternius, Neighborly, TDRS, Veloren, Widelands, Mesa, Minerva…) | 🧩 template (file Markdown) | ⏳ |
| Tutorial (3 finestre nel template) | 🧩 template | ⏳ |

## Schermate da god game (mancano nel template)
| Schermata | A cosa serve / meccanica | Stato |
|---|---|---|
| **Crea il mondo**: seme, grandezza dell'isola, clima, quanti animali, difficoltà, modalità libera | terreno, natura, fauna (A1), clima | ⏳ |
| **Mondi salvati** a slot: anteprima, data, anno del mondo, rinomina, elimina | il salvataggio deterministico c'è già | ⏳ |
| Barra in alto: data, persone, cibo, legna, velocità (Pausa 1× 10× 100× 1000×) | ✅ c'è (HUD) | ✅ |
| Scheda della persona: bisogni, poteri, credenze, carattere, rapporti, famiglia, biografia | ✅ S1c, S2b | ✅ |
| Cronaca e Libro degli interventi | ✅ | ✅ |
| Isola intera (vista dall'alto) | ✅ | ✅ |
| **Scheda dell'animale**: specie, età, cosa fa; poi caccia/allevamento | A1, A2 | ⏳ |
| **Scheda dell'edificio**: chi ci vive o lavora, cosa produce, scorte | villaggio, economia | ⏳ |
| **Statistiche e grafici**: popolazione, nascite e morti, cibo, legna, animali per specie, furti, amicizie | tutti i blocchi | ⏳ |
| **Giustizia**: furti scoperti, colpevoli, punizioni del capo, prigione | S2c (Mesa, Minerva) | ⏳ |
| **Mercato ed economia**: prezzi, ricchi e poveri, scambi | E1 (Sugarscape, Boltzmann) | ⏳ |
| **Tecnologie**: albero che sblocca edifici, armi, mezzi | punto 5 (Unciv) | ⏳ |
| **Popoli e diplomazia**: alleati, nemici, motivi, trattati, guerre | S3 (Minerva, Unciv, Mesa alleanze) | ⏳ |
| **Re e regno**: tasse, rivolte, trono, territori | Minerva | ⏳ |
| **Clima e disastri**: avvisi, poteri pioggia/siccità | clima (punto 2b) | ⏳ |
| **Enciclopedia** in gioco: specie, edifici, tratti, regole (con le fonti) | tutti | ⏳ |
| **Obiettivi, missioni, eventi di stagione** (Natale, Halloween…) | dopo la versione giocabile | ⏳ |
| **Gioca un personaggio** (re, singolo abitante, pirata): comandi diretti | `apply_command` (c'è già la porta) | ⏳ |
| Filtri della mappa (fede, rapporti, cibo, animali…) | tutti | ⏳ |

## Ordine proposto
M1 (dopo A1 e il disegno degli animali): template di Maaack integrato + lingua + tocco + Crea il mondo + Mondi salvati.
Le altre schermate nascono insieme alla loro meccanica (ogni compito di meccanica porta la sua schermata).
