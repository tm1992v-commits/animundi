# Compito 3a – Blocco «terreno» (solo dati e regole, niente grafica)

## Obiettivo
Il primo blocco vero del mondo: una mappa a quadretti generata dal seme, con altezza e bioma (acqua, sabbia, prato,
foresta, collina, roccia, neve), divisa in chunk da 32×32, salvabile, modificabile con comandi (serviranno ai poteri
divini) e che segnala quali chunk sono cambiati (servirà alla grafica). Gira headless.

## Regole del progetto da rispettare (leggi `../CLAUDE.md`)
- Blocco separato: tutto in `sim/terrain/`; parla con il resto solo tramite World, comandi ed eventi.
- Numeri e soglie in un file di dati, non nel codice.
- Ogni file nuovo inizia con `# SPDX-License-Identifier: AGPL-3.0-or-later`. Tipi statici ovunque.
- Determinismo: casualità solo da `world.rng.stream("terrain")`; niente `randi()/randf()` globali, niente Time/OS.
- Leggi prima `sim/world.gd`, `sim/core/sim_system.gd`, `sim/core/world_rng.gd` e un test esistente.

## File da creare (solo questi)
1. `data/terrain.json` – parametri: `size` (128), `chunk_size` (32), `max_height` (9), scale del rumore (due ottave:
   grande e piccola, con i loro pesi), forza del bordo «isola», `sea_level`, soglie dei biomi per altezza
   (sabbia = livello del mare + 1, collina, roccia, neve) e soglia di umidità per la foresta. Scegli valori che
   diano un'isola come `../esempi/esempio_stile_01.png` (puoi leggere `../esempi/esempio_stile_01.py` per l'idea:
   rumore + attenuazione verso il bordo; NON copiarlo, è Python e usa un rumore suo).
2. `sim/terrain/terrain_map.gd` – `class_name TerrainMap extends RefCounted`.
   - Costanti dei biomi: `BIOME_WATER=0, BIOME_SAND=1, BIOME_GRASS=2, BIOME_FOREST=3, BIOME_HILL=4, BIOME_ROCK=5, BIOME_SNOW=6`
     e `static func biome_name(id) -> String` (nomi italiani).
   - `size`, `chunk_size`, `height: PackedByteArray`, `biome: PackedByteArray`, `moisture: PackedByteArray` (0..255).
   - `func index(x, y) -> int`, `in_bounds(x, y)`, `get_height/set_height`, `get_biome/set_biome`, `chunk_of(x, y) -> int`,
     `chunk_count() -> int` (per lato al quadrato), `chunk_origin(chunk) -> Vector2i`.
   - `to_dict()/from_dict()`.
3. `sim/terrain/terrain_generator.gd` – `class_name TerrainGenerator extends RefCounted`:
   `static func generate(params: Dictionary, stream: RandomNumberGenerator) -> TerrainMap`.
   Usa `FastNoiseLite` (è una classe di Godot, ok) con semi presi da `stream.randi()`; altezza = rumore pesato −
   attenuazione dal centro verso il bordo; umidità = un secondo rumore; bioma da altezza + umidità con le soglie del
   JSON. Il bordo esterno della mappa (almeno 1 casella) deve essere acqua.
4. `sim/terrain/terrain_system.gd` – `class_name TerrainSystem extends SimSystem`, `system_name = "terrain"`.
   - `func _init(params_path: String = "res://data/terrain.json")`: legge il JSON (con `FileAccess` e `JSON`; se manca
     o è rotto, `push_error` e usa valori predefiniti uguali al JSON).
   - `func generate(world: World) -> void`: crea la mappa con `world.rng.stream("terrain")`, segna tutti i chunk come
     «sporchi», aggiunge l'evento `"terrain_generated"` con size e conteggio dei biomi.
   - `var map: TerrainMap`. `func take_dirty_chunks() -> PackedInt32Array` restituisce i chunk cambiati (ordinati,
     senza doppioni) e svuota l'elenco.
   - `apply_command`: accetta `"terrain_set_height"` (args x, y, height) e `"terrain_set_biome"` (args x, y, biome);
     controlla i valori (fuori mappa o fuori intervallo = comando rifiutato, cioè return false); se applicato segna
     sporco il chunk della casella e, se la casella è sul bordo di un chunk, anche i chunk vicini (servono i fianchi);
     aggiunge l'evento `"terrain_changed"` con x, y e i valori vecchio/nuovo.
   - `tick()`: per ora niente (l'erosione arriverà dopo).
   - `to_dict()/from_dict()` (i chunk sporchi NON si salvano: dopo un caricamento sono tutti sporchi).
   - `func biome_counts() -> Dictionary` (nome bioma → numero di caselle).
5. `tests/test_terrain.gd`:
   - stesso seme → mappe identiche (height, biome, moisture); seme diverso → diverse;
   - dimensioni giuste (128×128, 16 chunk); tutti i valori validi (altezza 0..max_height, bioma 0..6);
   - bordo esterno tutto acqua; acqua tra il 15% e il 65% delle caselle; esistono almeno prato, foresta e sabbia;
   - nessuna casella d'acqua sopra il livello del mare; nessun prato/foresta al livello del mare;
   - `chunk_of`, `chunk_origin` coerenti;
   - comando valido cambia la casella, produce `terrain_changed` e segna il chunk giusto (e i vicini se sul bordo);
     comando fuori mappa → `command_rejected`;
   - to_dict/from_dict → mappa identica e tutti i chunk sporchi;
   - generare non cambia i numeri del flusso di un altro sistema (es. `world.rng.stream("altro")`).

## Vincoli
- Scrivi SOLO in `sim/terrain/`, `data/`, `tests/test_terrain.gd`. Non toccare nient'altro (se trovi un difetto nel
  nucleo, scrivilo nel rapporto).
- Comandi Godot sempre con `timeout` e `nice`. Prima esecuzione: `timeout 120 nice $GODOT --headless --path . --import`.

## Prove
1. `timeout 300 nice $GODOT --headless --path . -s res://tests/run_tests.gd 2>&1 | tail -20` → `RISULTATO: N passati, 0 falliti`
   (i 41 vecchi + i nuovi), nessun ERROR/WARNING.
2. Nel rapporto: conteggio dei biomi della mappa col seme 12345, e il tempo di generazione per 128×128 e 256×256
   misurato con un piccolo script temporaneo in `/tmp/` (non nel progetto).
3. Nel rapporto: una «mappa ASCII» 64×32 (una lettera per bioma, campionando la mappa 128×128 col seme 12345) così il
   direttore vede la forma dell'isola.

## Criteri di accettazione
- Test verdi e significativi; nessun numero magico nel codice (soglie nel JSON); blocco separato; rapporto onesto.
