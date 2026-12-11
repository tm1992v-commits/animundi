# Animundi – A Living World

![Animundi](esempi/icona_anteprima.png)

*English below · [Italiano più in basso](#italiano)*

**Animundi** is an open-source *god game* / living-world simulator made with **Godot 4** and **GDScript**.
You are not a character and you do not manage a city: you are an outside observer – a god – watching an autonomous
world that lives, grows and changes on its own. You can watch, follow a single person for a whole life, speed up time
by centuries, and intervene (heal, harm, change the land, unleash storms…) whenever you want. Every intervention is
written in the **Book of Divine Interventions**, together with its consequences over the generations.

> Status: **early prototype (pre-alpha)**. A procedural island with a living village: people with families, needs,
> births and deaths, a chronicle and the first divine powers. Animals and many villages are next. See the roadmap.

| The village (person card) | Chronicle (English UI) |
|---|---|
| ![Village](docs/screenshots/village_person_card_1280x720.png) | ![Chronicle](docs/screenshots/village_chronicle_en_1280x720.png) |

| Whole island, spring | Night, winter |
|---|---|
| ![Day](docs/screenshots/day_1280x720.png) | ![Night](docs/screenshots/night_winter_1280x720.png) |

| Small touch screen (480×320, 3.5") | Sprite prototype (CC0 animals, not in the game yet) |
|---|---|
| ![480x320](docs/screenshots/person_card_480x320.png) | ![Sprites](docs/prototipi/sprite_prima_dopo.png) |

## What works today
- **Deterministic world core** – world clock (10 in-game minutes per tick, 4 seasons, 120-day years), seeded random
  streams per system, command queue, event log, save & resume. Same seed + same commands = same world.
- **Procedural island** – heightmap from noise; water, sand, grass, forest, hills, rock, snow; 32×32 chunks.
- **Nature** – edible berry bushes and fruit trees that regrow by season (nothing in winter).
- **People and village** – 24 founders; names, sex, age, parents, partner, children, personality traits; needs
  (hunger, energy, social life, health) and *utility AI* choices (eat, gather food for the storehouse, sleep, meet at
  the square, wander); real path-finding (A*); couples (never between close relatives), pregnancies, births, new
  houses, old age, illness and starvation. Balanced so that a village neither dies out nor explodes over 60 years.
- **Observer tools** – tap a person to open their card (bars, what they are doing, family as buttons, life story),
  *Follow* to keep the camera on them, the **Chronicle** of the world and the **Book of Divine Interventions**.
- **First divine powers** – Heal, Harm, Kill (with confirmation), all recorded in the Book with their direct effects.
- **Isometric low-poly graphics made from code**, day/night, seasonal colours.
- **Two languages** – Italian and English (chosen from the system language, switchable in the game).
- **Mouse, keyboard and touch**, interface from a 3.5" 480×320 screen up to 1920×1080.
- **Time speeds** – pause, 1×, 10×, 100×, 1000×, with a per-frame time budget.
- **Tests and benchmarks** – the simulation runs headless; 180+ automated tests.

## Roadmap
1. ✅ Foundations: core, tests, benchmark.
2. ✅ The world: terrain, isometric rendering, camera, day/night, seasons, touch & small screens.
3. ✅ People (first version): identity, needs, families, birth, ageing, death, life stories, chronicle.
4. ⏳ Polish of the first village: performance on season changes, Raspberry Pi tests, more jobs and buildings.
5. ⏳ Animals: species in data files, sprites made from CC0 3D models (`strumenti/fabbrica_sprite/`), hunting, seasons.
6. ⏳ More divine powers (land, weather, miracles) and long-term consequences in the Book.
7. ⏳ Optional AI: each user can connect **their own** provider and API key (DeepSeek Flash suggested, OpenAI,
   Anthropic, Ollama/local, OpenAI-compatible). AI only *proposes*: everything is validated and approved, and **the
   world never needs AI to live**.
8. Later: many villages, cultures and technologies that evolve from needs and resources, trade, wars, climate.
Optimisation and polish list (IT/EN): `OTTIMIZZAZIONI.md`.

## Try it
1. Install **Godot 4.7** (standard version, not .NET) from https://godotengine.org/download
2. Clone or download this repository.
3. In Godot: *Import* → choose `progetto/project.godot` → press ▶ (F5).

Controls: drag (right/middle mouse or one finger) to move · wheel or two fingers to zoom · click/tap a person or a
tile · Space and 1–4 for speed · *Whole island* to see everything · *New world* for a new seed.

```bash
godot --headless --path progetto -s res://tests/run_tests.gd          # tests
godot --headless --path progetto -s res://bench/run_life_sim.gd -- --years=60 --seed=12345   # 60 years of a village
```

## Project layout
```
progetto/        Godot project
  sim/           simulation only (no nodes, runs headless) – one folder per module (core, terrain, nature, life)
  data/          numbers and rules in data files (terrain, nature, life, names)
  render/        isometric drawing     ui/  interface     i18n/  translations (it, en)
  game/          runs the world        bench/  benchmarks  tests/  test runner and tests
  prototipi/     experiments not used by the game (sprite prototype)
strumenti/       tools (Blender sprite factory, measurements)
docs/            screenshots
```
Design documents (Italian): `ANALISI_FASE_1.md`, `ANALISI_AI.md`, `ANALISI_GRAFICA.md`, `STUDIO_PROGETTI_SIMILI.md`,
`IDEE_MECCANICHE.md`, `STATO.md`, tasks in `compiti/`.

## Principles
- **Modular**: every system is an independent block with its own tests and data files.
- **Simulation first**: the world runs without graphics and without AI.
- **Clean licences only**: third-party code or assets only if AGPL-compatible and listed in `COPYRIGHT.md`
  (today: Quaternius CC0 farm animals, used only by the sprite prototype).

## Contributing
Issues and pull requests are welcome – please read **[CONTRIBUTING.md](CONTRIBUTING.md)** (English and Italian). Keep the simulation independent from rendering, add tests, put tunable numbers
in `progetto/data/`, add both Italian and English for new texts (`progetto/i18n/strings.csv`). By contributing you
agree that your contribution is licensed under AGPL-3.0-or-later.

## License
Copyright © 2026 TheMelooh. **AGPL-3.0-or-later** – see `COPYING` and `COPYRIGHT.md`. You may use, study, modify,
share and even sell Animundi, but any distributed or network-served version must stay free and provide its complete
source code under the same licence. The name “Animundi” and the icon are not licensed as trademarks.

Made with Godot Engine (MIT). Code written by DeepSeek under the supervision of Claude (Anthropic), directed by TheMelooh.

---

## Italiano
**Animundi** è un simulatore di mondo vivente (*god game*) open source, fatto con **Godot 4**. Non sei un personaggio:
sei un dio che osserva un mondo che vive da solo. Puoi seguire una persona per tutta la vita, accelerare il tempo e
intervenire (guarire, ferire, cambiare la terra…); ogni intervento finisce nel **Libro degli interventi divini**.

**Cosa c'è oggi:** isola procedurale isometrica con giorno/notte e stagioni; piante da mangiare che ricrescono; un
villaggio di 24 fondatori con nomi, famiglie, bisogni, lavoro (raccolta per il magazzino), percorsi veri, coppie,
nascite, case nuove, vecchiaia e morte; scheda della persona con biografia, «Segui», Cronaca, Libro degli interventi e
primi poteri (Guarisci, Ferisci, Elimina); italiano e inglese; mouse, tastiera e tocco da 480×320 a 1920×1080.

**Prossimi passi:** rifiniture e prestazioni del villaggio, prove su Raspberry Pi, animali (sprite da modelli 3D CC0),
più poteri e conseguenze a lungo termine, AI opzionale con la chiave di ogni utente, poi più villaggi e civiltà.

**Contribuire:** leggi [CONTRIBUTING.md](CONTRIBUTING.md) (italiano e inglese).

**Provarlo:** Godot 4.7 standard → *Importa* `progetto/project.godot` → ▶. **Licenza:** AGPL-3.0-or-later: si può
usare, modificare e vendere, ma il codice deve restare libero anche se il gioco gira online.
