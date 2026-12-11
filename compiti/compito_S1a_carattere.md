# Compito S1a – Blocco «persona»: i tratti di carattere (TRADUZIONE di Neighborly, MIT)

Primo passo del sistema sociale. **Regola di Carmelo (11/12): niente logica inventata: si traduce in GDScript
quella che già funziona nei progetti aperti.** Qui si traduce il sistema dei tratti di **Neighborly**
(Shi Johnson-Bey, MIT: `traits.json`, `defs/defaults.py → initialize_traits`, `helpers/traits.py → add_trait`).
Il direttore ha letto i sorgenti: la logica esatta è qui sotto. In testa a `persona_system.gd`, dopo SPDX:
`# Logica adattata da Neighborly (c) 2022-2024 Shi Johnson-Bey, licenza MIT (vedi COPYRIGHT.md).`

## La logica di Neighborly da tradurre
- Un tratto ha: `id`, nome mostrato, `spawn_frequency` (peso di estrazione; 0 = mai estratto a caso),
  `conflicts_with` (tratti incompatibili). Una persona non può avere due tratti in conflitto: `add_trait` rifiuta il
  secondo.
- Alla creazione di un personaggio, per ogni «posto tratto» della sua definizione si estrae UN tratto a caso tra
  quelli con `spawn_frequency ≥ 1`, pesato con `spawn_frequency` (`rng.choices`), e si prova ad aggiungerlo
  (se è in conflitto o già presente, quel posto resta vuoto: comportamento originale).
- Da noi: `trait_slots` posti per persona (dati, 3), per i fondatori e per ogni nato. Neighborly NON ha ereditarietà
  dai genitori: non aggiungerla.

## Tabella dei tratti (dati originali di Neighborly, in `data/persona.json`)
Solo i tratti di carattere (niente lavori, sesso, stati come `deceased`):
skeptical↔gullible · loyal↔traitorous · introverted↔extroverted · compassionate↔callous · adventurous↔cautious ·
charismatic↔awkward · ambitious↔lazy · hot-headed↔calm · optimistic↔pessimistic · energetic(2)↔lethargic ·
genius↔simpleminded · intelligent · charitable · selfish · confident · insecure · friendly · flirtatious ·
drinks_too_much · betraying. Frequenza 1 per tutti tranne `energetic` = 2 (come l'originale). Nomi mostrati IT/EN
nei dati (es. compassionate = «Compassionevole» / «Compassionate»).

## Collegamento coi 3 tratti che la vita usa già (unico ponte, nessuna logica nuova)
La vita ha già `industrious`, `sociable`, `cautious` (numeri 0…1) che cambiano le sue decisioni: **non si toccano**.
Il blocco persona li legge (`person_info().traits`) solo per escludere contraddizioni evidenti: se `sociable ≥ 0,75`
non si estrae `introverted`; se `≤ 0,25` non si estrae `extroverted`; se `cautious ≥ 0,75` non si estrae
`adventurous`; se `≤ 0,25` non si estrae `cautious`. (Si tolgono dalla lista prima dell'estrazione.)

## Regole del blocco
`PersonaSystem` (`progetto/sim/persona/persona_system.gd`, `system_name = "persona"`). A ogni tick legge solo gli
eventi nuovi (`world.events.since_id`, come `sim/belief/belief_system.gd`, che è il modello) e gli id vivi di
`LifeSystem.alive_ids()`: ogni persona senza tratti li riceve, in ordine crescente di id (funziona coi fondatori e
coi salvataggi vecchi). Flusso casuale `world.rng.stream("persona")`. I morti tengono i tratti.

## Funzioni pubbliche
`has_persona(id)` · `traits_of(id) -> PackedStringArray` · `has_trait(id, trait_id) -> bool` ·
`trait_name(trait_id) -> String` (chiave di traduzione) · `all_traits() -> PackedStringArray`.

## Dati e salvataggio
Tabelle compatte: per persona un piccolo elenco di indici di tratto (es. `PackedInt32Array` con `trait_slots` voci,
−1 = vuoto) + `PackedByteArray has`. `to_dict`/`from_dict`; ricaricare → stesso `state_hash`.

## Dove si aggiunge il blocco
Dopo `life` e prima di `belief` in `progetto/game/simulation_runner.gd` (`new_world`) e in
`progetto/bench/run_life_sim.gd`. Nient'altro.

## File
Modificabili: "progetto/sim/persona/" (nuovo), "progetto/data/persona.json" (nuovo), "progetto/tests/test_persona.gd" (nuovo),
"progetto/game/simulation_runner.gd" e "progetto/bench/run_life_sim.gd" (solo l'aggiunta del blocco).
NON toccare: `sim/life/`, `sim/core/`, `sim/belief/`, `render/`, `ui/`, `project.godot`, `COPYRIGHT.md`.

## Vincoli
SPDX AGPL-3.0-or-later + riga dei crediti; i blocchi non toccano gli array degli altri; determinismo; `nice` e
`timeout`; niente commit. **Codice entro il passo 20, rapporto con `fine` entro il passo 80.**

## Test (`tests/test_persona.gd`) e criteri di accettazione
1. Dopo `generate` + 1 tick tutti i fondatori hanno da 1 a `trait_slots` tratti, mai due in conflitto, mai doppi.
2. Su 2.000 estrazioni di prova `energetic` esce circa il doppio di `lethargic` (frequenza 2 contro 1).
3. Esclusioni: una persona con `sociable ≥ 0,75` non è mai `introverted`.
4. Un nato riceve i tratti (corri il mondo finché nasce qualcuno, max 3 anni).
5. Determinismo (stesso seme → stessi tratti), salva/ricarica → stesso hash, salvataggio senza il blocco → si carica.
6. Suite completa 0 falliti; `bench/run_life_sim.gd -- --years=60 --seed=12345` prima/dopo entro +5 %.
7. Rapporto onesto.
