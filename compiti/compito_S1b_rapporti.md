# Compito S1b – Blocco «social»: rapporti tra le persone (TRADUZIONE di Neighborly + TDRS, MIT)

Secondo passo del sistema sociale (`ANALISI_SOCIETA.md`). **Regola di Carmelo (11/12): non inventare logica nuova:
tradurre in GDScript la logica che già funziona nei progetti aperti.** Qui si traduce il modello dei rapporti di
**Neighborly** (Shi Johnson-Bey, MIT) e le soglie delle etichette della demo di **TDRS** (stesso autore, MIT).
Il direttore ha letto i sorgenti; qui sotto c'è la logica esatta da riprodurre (non serve aprire i repository).
In testa a `social_system.gd`, dopo la riga SPDX, scrivi:
`# Logica adattata da Neighborly e TDRS (c) 2022-2025 Shi Johnson-Bey, licenza MIT (vedi COPYRIGHT.md).`

## La logica di Neighborly da tradurre
- Un rapporto è **A→B** (a senso unico) con 5 valori: `reputation` (−100…100, è l'opinione di A su B), `romance`
  (−100…100), `compatibility`, `romantic_compatibility` (somme di modificatori), `interaction_score` (0…10).
- **Tratti → regole sociali.** I tratti vengono dal blocco `persona` (compito S1a, `traits_of`). In Neighborly ogni
  tratto di A aggiunge modificatori fissi a TUTTI i rapporti IN USCITA di A (`outgoing` vale vero di default), cioè a
  come A vede gli altri. Valori originali (`traits.json` di Neighborly), da copiare in `data/social.json`:
  | tratto di A | effetto sui rapporti A→chiunque |
  |---|---|
  | gullible | reputation +5, compatibility +3 |
  | flirtatious | romance +30, romantic_compatibility +4 |
  | loyal | compatibility +3 |
  | traitorous | reputation −5, compatibility −5, romantic_compatibility −3 |
  | introverted | reputation −2 |
  | extroverted | reputation +4, compatibility +3 |
  | compassionate | reputation +5, compatibility +4 |
  | callous | reputation −10, compatibility −3 |
  | adventurous | compatibility +2 |
  | cautious | compatibility −2 |
  | charismatic | reputation +15 |
  | awkward | reputation −2 |
  | friendly | reputation +20 |
  (`betraying` nell'originale ha una condizione che sui rapporti non si avvera mai: non tradurla.)
  Attrazione: nell'originale `attracted_to_men/women` dà romance +15/+5 e romantic_compatibility +5 verso il sesso
  giusto; da noi vale «attratto dall'altro sesso» per tutti (la vita oggi forma solo coppie uomo-donna): romance +10,
  romantic_compatibility +5 verso l'altro sesso, solo tra adulti (età di coppia della vita).
  I modificatori NON cambiano il valore di base: `valore = base + somma dei modificatori` (limitato −100…100).
- **Conoscere gente** (`MeetNewPeopleSystem` di Neighborly, che gira una volta per passo = un mese): per ogni persona
  viva, con probabilità = socievolezza normalizzata 0…1 (da noi: il tratto `sociable` della vita, già 0…1), sceglie a caso, **pesato per il numero di
  luoghi in comune**, uno che frequenta gli stessi luoghi e che non conosce ancora; crea il rapporto nei DUE sensi e
  somma i luoghi in comune a `interaction_score` di entrambi. Da noi «luoghi frequentati» = le caselle dove la
  persona ha socializzato o lavorato nell'ultimo mese: tienine al massimo `max_places` (dati, 4) per persona come
  blocchi 8×8 (indice di blocco), aggiornati una volta all'ora da `socializing_ids()` e da chi raccoglie
  (`person_info().action == "collect"`, letto solo per chi è in `alive_ids()`, una volta all'ora).
- **Cambiamento lento** (`PassiveReputationChange` e `PassiveRomanceChange` di Neighborly, ogni passo = mese): per ogni
  rapporto, probabilità `0,05 · (1 + max(1, interaction_score/10))` che `reputation.base += compatibility` (e
  `romance.base += romantic_compatibility`). Così chi è compatibile diventa amico col tempo, chi no diventa rivale.
- **Il passo:** da noi = una volta ogni `step_days` giorni (dati, 30), nel primo tick della giornata.
- **Famiglia:** Neighborly crea i rapporti di famiglia alla nascita; da noi all'evento `birth` e `couple` (e per i
  fondatori la prima volta): rapporto nei due sensi con `reputation.base = family_start` (dati, 20) e
  `interaction_score = 5`; tra partner anche `romance.base = 30`.

## Etichette (soglie della demo TDRS, `RelationshipStatusSystem.cs`, su `reputation`)
0…<10 conoscente · 10…<30 amico · 30…<40 buon amico · ≥40 migliore amico. Parte negativa (simmetrica, nostra):
−10…>−30 antipatia · −30…>−40 rivale · ≤−40 nemico. `family` se parenti stretti (via `person_info`).

## Eventi con causa
Al passaggio di etichetta di A→B (solo quando cambia): evento `relation_changed`, `subject` = A, dati
`{other, label, reputation, cause: [...]}`; `cause` = elenco delle regole sociali attive su quel rapporto con il loro
valore (es. `["callous -10", "friendly +20"]`) + `compatibility` e numero di passi passivi applicati. È il
«Perché?» che vedrà Carmelo.

## Limiti e prestazioni
Al massimo `max_relations` (dati, 24) rapporti per persona: se serve spazio si toglie quello con |reputation| più
bassa (a parità il più vecchio). Tabelle compatte (Packed*Array) + indice owner→righe ricostruito al caricamento.
Niente giro su tutte le coppie: solo i rapporti esistenti, una volta ogni `step_days`.

## Funzioni pubbliche
`opinion(a, b)` (= reputation) · `romance(a, b)` · `label(a, b)` · `relations_of(a)` (ordinate per reputation, con
`reciprocal_opinion`) · `friends_of(a)` · `rivals_of(a)` · `traits_of(a) -> PackedStringArray` (i tratti a parole) ·
`why(a, b) -> Array[String]` (le cause) · `stats()`.

## File
Modificabili: "progetto/sim/social/" (nuovo), "progetto/data/social.json" (nuovo), "progetto/tests/test_social.gd" (nuovo),
"progetto/game/simulation_runner.gd" e "progetto/bench/run_life_sim.gd" (solo aggiunta del blocco dopo `persona` e,
nel bench, una riga di statistiche sociali alla fine).
NON toccare: `sim/life/`, `sim/core/`, `sim/belief/`, `sim/persona/`, `render/`, `ui/`, `project.godot`, `COPYRIGHT.md`.

## Vincoli
SPDX AGPL-3.0-or-later + riga dei crediti; determinismo (flusso `world.rng.stream("social")`, ordine per id, mai
ordine di Dictionary); `nice` e `timeout`; niente commit. **Codice entro il passo 25, rapporto con `fine` entro il
passo 100.** Dopo 2 tentativi falliti: fermati e scrivi.

## Test (`tests/test_social.gd`) e criteri di accettazione
1. Tabella tratti→regole: un A `callous` verso chiunque ha reputation = base −10 e compatibility −3; un A
   `friendly` +20.
2. Formula passiva: con compatibility +4 e interaction 10, in molti passi la reputation sale; con −3 scende.
3. Famiglia: partner e genitori/figli partono da `family_start`.
4. Con 3 semi e 3 anni: esistono amici **e** rivali e almeno un rapporto non reciproco (A→B ≥ 10, B→A < 0).
5. Ogni `relation_changed` ha `cause` non vuota.
6. Nessuno supera `max_relations`.
7. Determinismo, salva/ricarica a metà → stesso hash, salvataggio senza blocco social → si carica.
8. Suite completa 0 falliti; `bench/run_life_sim.gd -- --years=60 --seed=12345` prima/dopo entro +15 %.
9. Rapporto onesto con i numeri (amici/rivali/nemici per seme, costo).
