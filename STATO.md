# Stato di Animundi
*Aggiornato: 11/12/2026 mattina*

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

- 11/12 notte: compiti 3a (terreno), 3b (grafica isometrica, giorno/notte, stagioni, HUD), 3c (tocco: un dito sposta,
  due dita zoom, tocco seleziona; interfaccia compatta sotto 800 px) — **105/105 test**, foto a 480×320, 800×480,
  1280×720, 1920×1080 in `docs/screenshots/`. Analisi AI in bozza: `ANALISI_AI.md` (da approvare).
- 11/12: pubblicato su GitHub (pubblico, AGPL), README in inglese.

- 11/12 notte (Carmelo dorme, autorizzazione piena): `OTTIMIZZAZIONI.md` (IT/EN); compito 4a natura (380 piante
  commestibili, ricrescita per stagione); 4b persone e villaggio (24 fondatori, famiglie, bisogni, nascite, morti);
  4b2 percorsi veri con AStarGrid2D (prima 11 su 24 morivano di fame bloccate) + bilanciamento (60 anni, 3 semi:
  48-71 vivi); 4c disegno di villaggio/persone/piante (stile approvato) e interfaccia (scheda persona, Segui,
  Cronaca, Libro degli interventi, Guarisci/Ferisci/Elimina, italiano/inglese, camera sul villaggio). **182/182 test.**
- 11/12 notte: analisi grafica (`ANALISI_GRAFICA.md`) + prototipo sprite approvato: fabbrica Blender
  (`strumenti/fabbrica_sprite/`), pecora CC0 Quaternius, 300 pecore = ~1 ms per fotogramma (`progetto/prototipi/sprite/RISULTATI.md`).

- 11/12 mattina: compito 5a (DeepSeek Flash, rivisto da Opus): blocco `sim/belief/` — chi è entro 6 caselle da
  un miracolo se lo ricorda (dono/punizione dai dati `data/belief.json`), `EventLog.since_id`, `LifeSystem.people_within`.
  **198/198 test**; prova di Opus: guarigione nel villaggio con 3 semi → 24 testimoni, stessa storia ripetendo.
- 11/12 mattina: compito 5b (DeepSeek Flash, rivisto da Opus): fede e paura per persona, racconti in piazza (ricordo
  «sentito dire» più debole), ricordi che sbiadiscono (~2 anni) e muoiono coi morti, evento `miracle_forgotten`,
  una riga per miracolo (tabelle limitate). **208/208 test**. Prova di Opus: 10 anni con 40 miracoli, 2 semi ripetuti
  → stessa storia; i racconti avvengono (fino a 10 ricordi «sentiti»). Costo misurato da DeepSeek: ~+9 % di CPU.
- 11/12: compito 5d (DeepSeek ha finito i passi senza rapporto; verificato da Opus): scheda persona con Fede/Paura e
  ricordi, Libro con «visto da N · lo ricordano oggi M», Cronaca con oblio e luoghi, umore del villaggio in alto.
  **245/245 test**, clic vero 36/36 ×2, foto controllate a 480×320/800×480/1280×720.
- 11/12: compito 5e: poteri visibili e cliccabili (vedi sotto). **234/234 test**.
- 11/12: compito 5c (DeepSeek Flash, rivisto da Opus): luoghi sacri (pietre chiare + fiamma) e maledetti (macchia
  viola + pietre scure), nascono con ≥2 miracoli vicini e svaniscono col ricordo; comando `life_avoid_area`: si
  evita di gironzolare e di cercare cibo nei maledetti. Foto `--miracles=gift:3 --days=10`. **219/219 test** (2 giri).

## PROSSIMA SESSIONE
- **SCALETTA APPROVATA (Carmelo 12/12, notte):** 1) finire S2 (furto, testimoni, capo) → 2) animali vivi (caccia,
  pesca, allevamento, cura; base dei mostri) → 3) ambienti nuovi (deserti, giungle, montagne) → 4) miniere e grotte →
  5) tecnologie che sbloccano edifici, armi, mezzi (tradurre Unciv, MPL-2.0) → 6) combattimenti → 7) altri villaggi,
  diplomazia, guerre, barche e pirati (S3) → 8) mostri e zombie. Re / un solo personaggio / pirata = modi di giocare
  che si aprono man mano (`apply_command`). Futuristico molto dopo. Consiglio di Opus: versione giocabile piccola dopo
  il punto 2. Visione di Carmelo: «un mondo dove puoi fare tutto quello che vuoi».
  **Dopo la versione giocabile (Carmelo 12/12):** missioni e obiettivi generati a caso nel mondo, eventi di stagione
  (Natale, Halloween…) legati al calendario (stagioni e anni esistono già in `world_clock.gd`). Fonte da cercare prima.
  Regola di Carmelo: «in piccolo, prima far funzionare qualcosa».
  **Clima e disastri (già decisi: idea 8 di `IDEE_MECCANICHE.md`, `ANALISI_FASE_1.md` incendi/siccità, poteri
  pioggia/siccità):** nel codice non ci sono ancora; vanno **dopo gli animali (punto 2b)**, prima degli ambienti nuovi.
  Attacchi di mostri al punto 8. Carmelo: «devono accadere cose incredibili, altrimenti diventa ripetitivo».
- **Regole extra di Veloren da provare (Carmelo 12/12):** omicidio ricordato 15 giorni (−0,75), rancore che torna
  verso zero (`DECAY_TIME_FACTOR` 2500), reazione ai nemici entro 24, guardie in piazza (0,7). Si mettono come
  interruttori nei dati, spenti o accesi per provarle. Fonte già letta: Veloren rtsim (GPL-3.0+), file in
  `compiti/compito_S2a_furto_e_testimoni.md`.
- **Fonti verificate 12/12:** Talk of the Town pubblico NON ha il sistema di conoscenza/pettegolezzo (solo
  nell'articolo); Neighborly non ha furti; nessun codice aperto trovato per «decidere di rubare» e per il capo che
  punisce: per ora il furto parte solo con un comando (`life_steal`).
- **RIPARTIRE DA QUI (12/12 mattina presto, sessione notturna da solo con ok di Carmelo):** su main e GitHub
  **S1c** (scheda: carattere al femminile/maschile, 5 rapporti con pallino e «non ricambiato» per tono, Cronaca di
  migliori amici e nemici col perché), **S2a** (furto col comando `life_steal`, testimoni entro 24, −20 fino a −60,
  ricordo 1,5 giorni: Veloren rtsim GPL-3.0+, crediti in COPYRIGHT.md), **S2b** (pulsante «Fai rubare» nella scheda,
  furto in Cronaca e Libro; misurato: in ogni momento ~12 persone su 31 possono rubare). **340/340 test.**
  **IN CORSO: A1 animali selvatici** (Widelands `critter.cc`, GPL-2.0+) nel ramo `compito-A1` (worktree nella
  cartella temporanea di Claude): formule tradotte e verificate da Opus sul sorgente; problema trovato = con 42
  animali sparsi si estinguono in 4 mesi (effetto Allee) → si passa a branchi (`herd`/`herds`). Poi: disegno degli
  animali (A1b), caccia/pesca/allevamento (Widelands: hunter, fisher, fishbreeder, gamekeeper, reindeer_farm).
- **Interfaccia in gioco: `INTERFACCIA.md`** (7 zone sul modello di Unciv/Widelands; dove va ogni funzione; M2).
- **Menu e schermate: `MENU_DA_FARE.md`** (base Maaack Godot Game Template, MIT, + schermate da god game; M1 dopo A1).
- **Registro delle fonti da tradurre: `FONTI_DA_TRADURRE.md`** (tutte le meccaniche trovate, con file e stato).
- **S2c approvato (Carmelo 12/12):** le persone decidono da sole di rubare con la regola di Mesa «Epstein Civil
  Violence» (Apache-2.0, `mesa/examples/advanced/epstein_civil_violence/agents.py`: agisce se
  `bisogno − paura·P(arresto) > 0,1`, `P = 1 − exp(−2,3·round(guardie/attivi visti))`, guardie che arrestano con
  prigione 0…max); la punizione del capo da Minerva (BSD-3, `systems.py`/`actions.py`: −50 prestigio, condanna).
  Ponte nostro dichiarato: ribellione → furto di cibo (bisogno = fame × egoismo). Dopo A1.
  Altre fonti utili viste: Mesa `sugarscape_g1mt` (economia e commercio → E1), `wolf_sheep` (prede e predatori),
  `alliance_formation` (S3), `virus_on_network` (epidemie/voci); Minerva (alleanze, guerre, tasse, rivolte,
  colpi di stato, doni e aiuti, eredità del trono).
- **Grafica degli animali (Carmelo 12/12):** «metti tutto quello che abbiamo già pronto, se poi vogliamo sistemare
  sistemiamo»: Kenney Cube Pets (coniglio, cervo, volpe; cane → lupo, mucca → bisonte) e Quaternius (pecora).
  Solo se uno stile diverso crea problemi tecnici: immagine procedurale per quel solo animale/oggetto/persona.
- **Prima (12/12 notte):** S1a carattere (aa1fcc6), S1b rapporti (822de82), 7d fluido, 7e lavori visibili.
- **Prossimi passi:** S1c `compiti/compito_S1c_vedere_i_rapporti.md` (scheda: carattere + rapporti, cronaca; nomi
  dei tratti IT/EN in `i18n/strings.csv`, oggi `trait_name` dà chiavi senza traduzione) → S2 (primo furto, testimoni,
  capo: tradurre Talk of the Town / Space Station 14 / Tracery) → **E1 economia col denaro** (Doran-Parberry,
  BazaarBot: licenza da verificare) → S3 (secondo popolo, diplomazia: Unciv / Veloren). Analisi: `ANALISI_SOCIETA.md`.
- **Grafica:** tutto in stile Kenney (decisione 11/12), piano in `ANALISI_MONDO_KENNEY.md` (strada A, passo 9b
  fabbrica delle piastrelle, «meno squadrato», roccia da rivedere). La segue l'altra sessione; poi 8a suoni.
- **Regola d'oro (Carmelo, ripetuta):** mai logica inventata, tradurre codice aperto coi suoi numeri e crediti in
  `COPYRIGHT.md`; i ponti nostri vanno dichiarati. Fonti Neighborly/TDRS: github.com/ShiJbey (MIT).
- **Due DeepSeek in parallelo** (prova 11/12): ognuno nella sua worktree (`ANIMUNDI_DIR=…`), file diversi; chi
  finisce dopo unisce e rilancia i test. Note S1b: test `test_render.test_runner_speed_multiplies_ticks` misura il
  tempo reale, può fallire sotto carico; bench 10 anni S1b +6,6 %, 60 anni +10 %.
- **Visione (Carmelo 11/12):** The Sims + Age of Empires + GTA 6; villaggi medievali e città futuristiche, isole,
  pirati, polizia, guerre; in futuro «vivi un personaggio» e multiplayer (regola in CLAUDE.md sui comandi).
  Prima un villaggio piccolo che funziona, poi si aggiunge.
- **Regole nuove (Carmelo 11/12, in CLAUDE.md):** caselle solide per le strutture con porta, strade; movimento
  fluido nel disegno; lavori visibili. `data/life.json`: `road_weight` = `ground_weight` = 1.0 (1.6/1.0 costava +22 %).
- **Difetti grafici aperti:** sugli sprite delle case la faccia illuminata è a destra mentre il terreno è illuminato
  da sinistra (asse specchiato nel render Blender); le finestre accese di notte sono sparite col 7b (ora tinta calda).
- **Download Kenney (nuova procedura):** curl verso kenney.nl è bloccato: si usa il browser integrato (pagina
  asset → Download → «Continue without donating»), poi **Carmelo clicca Salva** nella finestra di sistema; i file
  arrivano in `~/Scaricati`. Controllare lì prima di riscaricare. Già presi (CC0, in COPYRIGHT.md): 4 pacchetti audio
  in `strumenti/audio/sorgenti/kenney/`, 16 kit 3D in `strumenti/fabbrica_sprite/sorgenti/kenney/`.
- **Grafica (decisioni di Carmelo 11/12):** case Kenney (Fantasy Town Kit) a **scala 0,6**; alberi: restano i nostri;
  persone Kenney: da decidere dopo una foto più grande/chiara. Materiale pronto con licenza commerciale prima di
  disegnare cose nostre; chi vuole migliora la grafica (rifà i modelli in `sorgenti/` o cambia `stile_animundi.py`).
- **Prova 7a fatta (11/12):** fabbrica estesa (`stile_animundi.py`, `rendi_oggetto.py`, `componi_casa.py`, `--colori`
  material/srgb/texture), 2 case, 3 alberi, uomo e donna (Mini Characters: 32 animazioni, usate idle/walk), foto in
  `docs/prototipi/kenney_*`. Pecora identica (md5), 245/245 test. GitHub fino a e5e0ae8.
- **Pacchetti scaricati (CC0, in COPYRIGHT.md):** Fantasy Town Kit, Nature Kit, Mini Characters in
  `strumenti/fabbrica_sprite/sorgenti/kenney/` (zip su GitHub, cartelle estratte ignorate da git: si rifanno con unzip).
- **Da fare dopo:** suoni e musica (Kenney Audio, Freesound solo CC0, OpenGameArt controllato uno per uno);
  `CONTRIBUTING.md` IT/EN (regola: solo licenze che permettono l'uso commerciale, riga in `COPYRIGHT.md`); issue facili;
  GIF nel README. Conversione a C#/Unity: non ora (Carmelo 11/12).
- **Difetto poteri (Carmelo 11/12) CORRETTO (compito 5e):** i pulsanti stavano in fondo alla scheda, tagliati dallo
  scorrimento → ora sotto le barre, scheda aggiornata senza ricostruire i pulsanti; scritta in basso («Hai ferito…
  salute 100 % → 65 %»), effetti grandi in pixel di schermo, un tick solo se in pausa. Prova con clic vero:
  `godot --path progetto -s res://tests/check_power_click.gd` (36 controlli, finestra e headless). Da vedere con
  Carmelo: Elimina a 1280×720 è ancora poco visibile; Ferisci forse troppo pieno.
- **Miracoli ricordati: 5a-5d fatti (11/12).** Da controllare: in modalità foto la data in alto resta «giorno 1» dopo
  `--days=12` (forse `--hour` riporta l'orologio al giorno 1); un bimbo di 2 anni ha fede 87 % (età minima?).
  Dopo: `CONTRIBUTING.md` + issue facili + GIF nel README (Carmelo 11/12), prova sprite di una persona (da
  confermare). Vecchia nota sul 5d
  (scheda persona con fede/paura/ricordi, Libro degli interventi con testimoni e «quanti ricordano», Cronaca con
  `miracle_witnessed`/`miracle_forgotten`, umore del villaggio). Da regolare dopo le prove: fede e paura salgono
  in fretta (3 doni ≈ 0,9) e calano piano. Funzioni pronte per il 5d: `miracle_info`, `miracles`, `faith_of`,
  `fear_of`, `village_mood`. Il luogo del miracolo si legge al tick del blocco (la persona può essersi mossa di 1 casella).
- **Partita di prova di Carmelo**: ▶️ in Godot. La camera parte sul villaggio; toccare/cliccare una persona apre la
  scheda; «Cronaca», «Libro degli interventi», «Isola intera»; Italiano/English in alto a destra.
- Prestazioni: a 1000x il cambio di stagione dava 42 fotogrammi lenti in 20 s (ogni chunk ~17-20 ms): compito 4d in
  corso/fatto (vedi sotto). A velocità normali non si nota.
- Da approvare da Carmelo: `ANALISI_AI.md`, `ANALISI_GRAFICA.md` §9 (estendere gli sprite?), idee in `IDEE_MECCANICHE.md`.
- Non verificato: tocco su un vero touchscreen, Raspberry Pi, salvataggio della lingua dopo il riavvio.
- Quando c'è il menu: voce «Codice sorgente» (AGPL, sezione 13).
- Prossimi lavori possibili (in ordine): O1c (2-3 scatti per stagione a 1000x), estendere gli sprite se Carmelo
  approva (prima: profondità rispetto agli alberi, stile più piatto, animazioni mangiare/dormire; riprovare il
  pacchetto «Ultimate» col cervo, Google Drive di Quaternius era bloccato per troppi download), animali nella
  simulazione, più poteri, voce «Codice sorgente».
- Lezioni della notte 11/12 (per Opus):
  - DeepSeek esaurisce spesso i passi senza rapporto con compiti grandi: dividere in parti, «codice entro il
    passo 20-25, rapporto entro il passo 100-110»; verificare sempre da sé (test, foto, misure).
  - Mentre DeepSeek modifica il gioco le prove di Opus si rompono: usare una `git worktree` temporanea del
    commit stabile in scratchpad e toglierla dopo.
  - Godot 4.7 Compatibility: nelle MultiMesh 2D le `varying` vertex→fragment arrivano sbagliate; calcolare l'UV in vertex().
  - Misura degli scatti: `godot --path progetto -s ../strumenti/misura_scatti_1000x.gd` (apre una finestra).
- Da sapere: un Godot di prova appeso (PID 6659, dal 10/12 23:57) non è stato chiuso: chiuderlo con ok.
