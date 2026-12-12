# Animundi – Fonti di codice aperto da tradurre (registro)
*Creato il 12/12/2026 su richiesta di Carmelo: «segna tutto e poi implementiamo man mano, così non dimentichiamo».*
Regola: niente logica inventata, si traduce codice aperto che funziona, coi suoi numeri e i crediti in `COPYRIGHT.md`.
Prima di tradurre: si rilegge il file vero e la licenza. Stato: ✅ fatto · 🔧 in corso · ⏳ da fare.

| Meccanica | Fonte (licenza) | File e funzioni | Passo della scaletta | Stato |
|---|---|---|---|---|
| Carattere (tratti) | Neighborly (MIT) | `plugins/data/traits.json` | S1a | ✅ |
| Rapporti, amici, rivali | Neighborly + TDRS (MIT) | `MeetNewPeopleSystem`, `PassiveReputationChange`, `RelationshipStatusSystem.cs` | S1b, S1c | ✅ |
| Furto, testimoni, ricordo | Veloren rtsim (GPL-3.0+) | `rule/report.rs` `on_theft`, `npc_ai/mod.rs` `check_inbox`, `data/report.rs`, `data/sentiment.rs` | S2a, S2b | ✅ |
| Decidere da soli di rubare; guardie che arrestano | Mesa, Epstein Civil Violence (Apache-2.0) | `mesa/examples/advanced/epstein_civil_violence/agents.py` (`Citizen.step`, `update_estimated_arrest_probability`, `Cop.step`), `model.py` | S2c | ⏳ approvato 12/12 |
| Il capo punisce (prestigio −50, condanna) | Minerva (BSD-3) | `src/minerva/systems.py` `CoupSchemeUpdateSystem`, `actions/actions.py`, `actions/base_types.py` `get_proclivity_score` | S2c | ⏳ approvato 12/12 |
| Animali selvatici (vita, cibo, nascite, morte) | Widelands (GPL-2.0+) | `src/logic/map_objects/world/critter.cc` `Critter::roam_update`, `data/world/critters/*/init.lua` | A1 | 🔧 |
| Caccia, pesca, allevamento, guardiacaccia | Widelands (GPL-2.0+) | `data/tribes/workers/*/hunter|fisher|fishbreeder|gamekeeper/init.lua`, `worker_programs/findobject.cc|mine.cc|breed.cc`, `buildings/.../reindeer_farm|cattlefarm/init.lua` | A2 | ⏳ |
| Fame, pascolo, gravidanza, prodotti degli animali (uova, latte, lana) | Ingnomia (AGPL-3.0) | `src/game/animal.cpp`, `pasture.cpp`, `creaturemanager.cpp` (numeri anche in un database, da leggere) | A2-A3 | ⏳ |
| Prede e predatori con erba che ricresce | Mesa `wolf_sheep` (Apache-2.0) | `mesa/examples/advanced/wolf_sheep/` | confronto con A1 | ⏳ |
| Epidemie e voci (pettegolezzo) | Mesa `virus_on_network` (Apache-2.0) | `mesa/examples/basic/virus_on_network/` | S2 (voci), disastri | ⏳ |
| Economia: raccolta, commercio, ricchi e poveri | Mesa `sugarscape_g1mt` (Apache-2.0); BazaarBot (licenza da verificare); Doran-Parberry 2010 (articolo) | `mesa/examples/advanced/sugarscape_g1mt/` | E1 | ⏳ |
| Distribuzione della ricchezza | Mesa `boltzmann_wealth_model` (Apache-2.0) | `mesa/examples/basic/boltzmann_wealth_model/` | E1 | ⏳ |
| Quartieri che nascono da soli | Mesa `schelling` (Apache-2.0) | `mesa/examples/basic/schelling/` | villaggi grandi | ⏳ |
| Branchi, stormi, banchi di pesci | Mesa `boid_flockers` (Apache-2.0) | `mesa/examples/basic/boid_flockers/` | animali (aspetto) | ⏳ |
| Alleanze tra gruppi | Mesa `alliance_formation` (Apache-2.0); Minerva | `mesa/examples/advanced/alliance_formation/`; Minerva `StartAllianceSchemeBehavior`, `JoinAllianceSchemeBehavior` | S3 | ⏳ |
| Re e regni: tasse, rivolte, colpi di stato, guerre, doni, aiuti, estorsioni, trono, territori | Minerva (BSD-3) | `src/minerva/actions/behaviors.py` (`TaxTerritories`, `QuellRevolt`, `PlanCoupBehavior`, `DeclareWarBehavior`, `SendGiftBehavior`, `SendAidBehavior`, `ExtortLocalFamiliesBehavior`, `ClaimThroneBehavior`, `SeizeControlOfTerritory`…) | S3 e dopo | ⏳ |
| Diplomazia con memoria dei motivi | Unciv (MPL-2.0) | da cercare nel codice | S3 | ⏳ |
| Tecnologie che sbloccano edifici, armi, mezzi | Unciv (MPL-2.0) | da cercare nel codice (albero delle tecnologie) | punto 5 | ⏳ |
| Catene di produzione, strade, trasporti, soldati, navi e spedizioni | Widelands (GPL-2.0+) | da cercare nel codice | economia, punto 7 (pirati) | ⏳ |
| Villaggi lontani simulati «a numeri» | Veloren (GPL-3.0+) | rtsim (da leggere) | S3 | ⏳ |
| Pirati che fanno incursioni | Veloren (GPL-3.0+) | `rtsim/src/rule/npc_ai/mod.rs` `pirate` (oggi è un segnaposto nel loro codice) | punto 7 | ⏳ |
| Omicidio ricordato 15 giorni (−0,75); rancore che passa (`DECAY_TIME_FACTOR` 2500); reazione ai nemici entro 24; guardie in piazza (0,7) | Veloren (GPL-3.0+) | `data/report.rs`, `data/sentiment.rs`, `npc_ai/mod.rs` | da provare come interruttori (Carmelo 12/12); il rancore ha un dubbio sull'unità di tempo | ⏳ |
| Rapporti tra persone (più complessi): simpatia, odio | Talk of the Town (MIT) | `person.py`, `config/social_sim_config.py` (amicizia 15, inimicizia −10, odio −20) | confronto con S1 | ⏳ |

**Escluse (licenza non adatta):** Rogue Survivor Revived (richiesta non commerciale), Angband (GPL-2 o licenza propria,
senza «o successive»), Sebastian Lague Ecosystem (senza licenza), Ensemble/CiF (BSD a 4 clausole), Felt (senza
licenza), Cataclysm DDA e grafica 0 A.D. (CC BY-SA 3.0). **Non hanno la meccanica cercata:** Neighborly (nessun crimine
in nessuna versione), Talk of the Town pubblico (niente sistema di conoscenza/pettegolezzo). Brogue CE (AGPL-3.0):
mostri che rubano sempre (non per scelta), utile solo come idea per «ruba e scappa».
**Grafica esclusa dal repository (12/12):** ITHappy «Free» (ithappystudios.com/free, es. Animals Free 3D): uso
commerciale sì, ma vietato distribuire i file «così come sono»: non possono stare nel nostro GitHub pubblico AGPL.
Solo se un giorno si fa una build chiusa con file separati, e dopo aver chiesto a ITHappy.
