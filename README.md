# Animundi – A Living World

![Animundi](esempi/icona_anteprima.png)

**Animundi** is an open-source *god game* / living-world simulator made with **Godot 4** and **GDScript**.
You are not a character and you do not manage a city: you are an outside observer – a god – watching an autonomous
world that lives, grows and changes on its own. You can watch, follow a single person for a whole life, speed up time
by centuries, and intervene (heal, harm, change the land, unleash storms…) whenever you want. Every intervention is
written in the **Book of Divine Interventions**, together with its consequences over the generations.

> Status: **early prototype (pre-alpha)**. The foundations and the procedural world are done; people, animals and
> divine powers are the next steps. See the roadmap below.

| Day, spring | Night, winter |
|---|---|
| ![Day](docs/screenshots/day_1280x720.png) | ![Night](docs/screenshots/night_winter_1280x720.png) |

| Autumn evening | Small touch screen (480×320, 3.5") |
|---|---|
| ![Autumn](docs/screenshots/autumn_evening_1280x720.png) | ![480x320](docs/screenshots/day_480x320.png) |

## What works today
- **Deterministic world core** – world clock (10 in-game minutes per tick, days, 4 seasons, years), seeded random
  streams per system, command queue, event log, save & resume. Same seed + same commands = same world.
- **Procedural island** – heightmap from noise with an island falloff; water, sand, grass, forest, hills, rock, snow;
  split in 32×32 chunks; all thresholds in `progetto/data/terrain.json`.
- **Isometric low-poly graphics made only from code** – no image assets: every tile, side, tree and rock is geometry
  with vertex colours; day/night cycle; seasonal colours; only changed chunks are rebuilt.
- **Controls for mouse, keyboard and touch** – drag to pan, wheel or pinch to zoom, tap/click to inspect a tile;
  the interface adapts from a 3.5" 480×320 touch screen up to 1920×1080.
- **Time speeds** – pause, 1×, 10×, 100×, 1000× (1× = one tick per real second), with a per-frame time budget so the
  game never freezes.
- **Headless benchmark** – measures time per tick, max speed, RAM and save/load time with 100 → 20,000 synthetic
  inhabitants (first results on an i7-7700HQ: 1,000 inhabitants at 330×, 20,000 at 17×; see `benchmark_risultati/`).
- **Automated tests** – the simulation runs without graphics; all modules have tests.

## Roadmap
1. ✅ Foundations: core, tests, benchmark.
2. ✅ The world: terrain, isometric rendering, camera, day/night, seasons, touch & small screens.
3. ⏳ People: identity, needs-driven actions (utility AI), families and genealogy, birth, ageing, death, life stories.
4. ⏳ Nature: vegetation, animal species defined in data files, hunting, reproduction by season, first farming.
5. ⏳ The god: Observer mode (follow a person, family tree, chronicle) and God mode (powers) + Book of Divine Interventions.
6. ⏳ Full save/load and a benchmark campaign on PC, then **Raspberry Pi 4 vs Pi 5** (the target device will be chosen
   from measurements, including how much RAM is really needed).
7. ⏳ Optional AI: each user can connect **their own** AI provider and API key (DeepSeek Flash suggested, OpenAI,
   Anthropic, Ollama/local and OpenAI-compatible endpoints) to generate species, cultures and rules. AI only
   *proposes*: everything is validated, previewed and approved, and **the world never needs AI to live**.
8. Later: many villages, civilisations and technologies that evolve from needs and resources, trade, wars, climate.

## Try it
1. Install **Godot 4.7** (standard version, not .NET) from https://godotengine.org/download
2. Clone or download this repository.
3. In Godot: *Import* → choose `progetto/project.godot` → press ▶ (F5).

Controls: drag (right/middle mouse or one finger) to move · wheel or two fingers to zoom · click/tap a tile to inspect
it · Space and 1–4 for speed · *New world* for a new seed.

Run the tests (no window needed):
```bash
godot --headless --path progetto -s res://tests/run_tests.gd
```
Run the benchmark:
```bash
godot --headless --path progetto -s res://bench/run_bench.gd -- --out="results.csv"
```

## Project layout
```
progetto/        Godot project
  sim/           simulation only (no nodes, runs headless) – one folder per module
  data/          numbers and rules in data files (e.g. terrain.json)
  render/        procedural isometric drawing
  ui/            interface (adaptive, touch-friendly)
  game/          runs the world in real time
  bench/         performance benchmark
  tests/         our own small test runner and the tests
benchmark_risultati/  measured results
docs/screenshots/     screenshots
```
Design documents (Italian): `ANALISI_FASE_1.md` (architecture, performance, Raspberry plan, roadmap),
`ANALISI_AI.md` (optional multi-provider AI design), `STUDIO_PROGETTI_SIMILI.md` (similar open-source projects and
their licences), `IDEE_MECCANICHE.md` (ideas), `STATO.md` (current status).

## Principles
- **Modular**: every system is an independent block with its own tests; blocks talk only through events and commands.
- **Simulation first**: the world runs without graphics and without AI.
- **Everything procedural**, no external image packs.
- **Clean code only**: no third-party code or assets unless the licence is AGPL-compatible and it is listed in
  `COPYRIGHT.md`. Rules and ideas from other games are studied and rewritten, never copied.

## Contributing
Issues and pull requests are welcome. Please keep the simulation independent from rendering, add tests for new
functions and put tunable numbers in `progetto/data/`. By contributing you agree that your contribution is licensed
under AGPL-3.0-or-later.

## License
Copyright © 2026 TheMelooh. **AGPL-3.0-or-later** – see `COPYING` and `COPYRIGHT.md`.
You may use, study, modify, share and even sell Animundi, but any distributed or network-served version must stay
free and provide its complete source code under the same licence. The name “Animundi” and the icon are not licensed
as trademarks: forks must use a different name.

Made with Godot Engine (MIT licence). Code written by DeepSeek under the supervision of Claude (Anthropic), directed by
TheMelooh.
