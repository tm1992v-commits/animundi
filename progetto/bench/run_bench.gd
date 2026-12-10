# SPDX-License-Identifier: AGPL-3.0-or-later
extends SceneTree
## Banco di prova delle prestazioni (headless):
##   $GODOT --headless --path . -s res://bench/run_bench.gd -- --out=PERCORSO.csv [--quick]
## Per ogni scenario di popolazione misura tempo per tick, velocità massima,
## RAM, salvataggio e caricamento, e scrive una riga di CSV. In fondo misura il
## costo di AStarGrid2D e lo scrive in PERCORSO_percorsi.csv.
## Non è il gioco: è il metro con cui decidiamo cosa possiamo permetterci.

## 1x = 1 tick al secondo reale, quindi i tick al secondo sono anche la
## velocità massima in multipli di 1x.
const SCENARIOS: Array[int] = [100, 250, 500, 1000, 2500, 5000, 10000, 20000]
const QUICK_SCENARIOS: Array[int] = [100, 1000]
const WORLD_SEED: int = 12345
const WARMUP_TICKS: int = 50
## 1440 tick = 10 giorni di gioco.
const MAX_MEASURED_TICKS: int = 1440
const TIME_BUDGET_USEC: int = 20_000_000
const PATH_MEASURE_COUNT: int = 1000
const SAVE_TEMP_NAME: String = "animundi_bench_save_tmp.bin"
const STATUS_FILE: String = "/proc/self/status"
const CSV_COLUMNS: String = ("agents,ticks_measured,ms_tick_mean,ms_tick_p50,ms_tick_p95,"
		+ "ms_tick_max,ticks_per_sec,max_speed_x,rss_before_kb,rss_after_kb,kb_per_agent,"
		+ "mem_static_kb,save_ms,save_kb,load_ms,reload_ok")
const PATHS_COLUMNS: String = "paths,ms_total,ms_per_path,found"

func _init() -> void:
	quit(_run())

func _run() -> int:
	var out_path: String = ""
	var quick: bool = false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out_path = argument.substr("--out=".length())
		elif argument == "--quick":
			quick = true
	if out_path.is_empty():
		printerr("Manca --out=PERCORSO.csv")
		return 2
	var out_dir: String = out_path.get_base_dir()
	if not out_dir.is_empty() and DirAccess.make_dir_recursive_absolute(out_dir) != OK:
		printerr("Cartella di uscita non creabile: %s" % out_dir)
		return 2

	var header: PackedStringArray = _machine_info_lines()
	for line: String in header:
		print(line)
	print("scenari: %s" % str(QUICK_SCENARIOS if quick else SCENARIOS))

	var rows: PackedStringArray = PackedStringArray()
	for agents: int in (QUICK_SCENARIOS if quick else SCENARIOS):
		rows.append(_measure_scenario(agents, out_path))
	if not _write_text(out_path, _csv_text(header, CSV_COLUMNS, rows)):
		return 2
	print("CSV scritto: %s" % out_path)

	var paths_path: String = out_path.get_basename() + "_percorsi.csv"
	var path_rows: PackedStringArray = PackedStringArray()
	path_rows.append(_measure_paths())
	if not _write_text(paths_path, _csv_text(header, PATHS_COLUMNS, path_rows)):
		return 2
	print("CSV percorsi scritto: %s" % paths_path)
	return 0

## Informazioni della macchina: a schermo e come righe di commento nel CSV.
func _machine_info_lines() -> PackedStringArray:
	var version: Dictionary = Engine.get_version_info()
	var lines: PackedStringArray = PackedStringArray()
	lines.append("# Animundi - banco di prova prestazioni")
	lines.append("# cpu: %s" % OS.get_processor_name())
	lines.append("# cpu_count: %d" % OS.get_processor_count())
	lines.append("# godot: %s (build %s)" % [
			str(version.get("string", "?")), str(version.get("hash", "?"))])
	lines.append("# os: %s" % OS.get_name())
	return lines

func _csv_text(header: PackedStringArray, columns: String, rows: PackedStringArray) -> String:
	var lines: PackedStringArray = header.duplicate()
	lines.append(columns)
	lines.append_array(rows)
	return "\n".join(lines) + "\n"

func _write_text(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Non riesco a scrivere %s (errore %d)" % [path, FileAccess.get_open_error()])
		return false
	file.store_string(text)
	file.close()
	return true

## Uno scenario: mondo nuovo con la popolazione sintetica popolata, tick
## misurati, salvataggio e ricarica.
func _measure_scenario(agents: int, out_path: String) -> String:
	var rss_before_kb: int = _rss_kb()
	var world: World = World.new(WORLD_SEED)
	var population: SyntheticPopulation = SyntheticPopulation.new()
	world.add_system(population)
	population.populate(world, agents)
	var rss_after_kb: int = _rss_kb()
	var mem_static_kb: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1024.0
	var kb_per_agent: float = float(rss_after_kb - rss_before_kb) / float(agents)

	world.run(WARMUP_TICKS)
	var tick_usec: PackedInt64Array = PackedInt64Array()
	tick_usec.resize(MAX_MEASURED_TICKS)
	var measured: int = 0
	var budget_start: int = Time.get_ticks_usec()
	for _i: int in range(MAX_MEASURED_TICKS):
		var tick_start: int = Time.get_ticks_usec()
		world.step()
		tick_usec[measured] = Time.get_ticks_usec() - tick_start
		measured += 1
		if Time.get_ticks_usec() - budget_start >= TIME_BUDGET_USEC:
			break
	tick_usec.resize(measured)
	tick_usec.sort()

	var total_ms: float = 0.0
	for usec: int in tick_usec:
		total_ms += float(usec) / 1000.0
	var mean_ms: float = total_ms / float(measured)
	var p50_ms: float = _percentile_ms(tick_usec, 0.5)
	var p95_ms: float = _percentile_ms(tick_usec, 0.95)
	var max_ms: float = _percentile_ms(tick_usec, 1.0)
	var ticks_per_sec: float = 0.0 if mean_ms <= 0.0 else 1000.0 / mean_ms

	var save_temp_path: String = out_path.get_base_dir().path_join(SAVE_TEMP_NAME)
	var save_started: int = Time.get_ticks_usec()
	var state: Dictionary = world.to_dict()
	var bytes: PackedByteArray = var_to_bytes(state)
	var save_kb: float = float(bytes.size()) / 1024.0
	_write_bytes(save_temp_path, bytes)
	var save_ms: float = float(Time.get_ticks_usec() - save_started) / 1000.0
	# Il caricamento riparte da zero: byte letti da disco, bytes_to_var e un
	# SyntheticPopulation nuovo agganciato al mondo ricostruito. La verifica
	# dell'hash sta fuori dal tempo misurato: è un controllo, non un caricamento.
	var load_started: int = Time.get_ticks_usec()
	var read: PackedByteArray = _read_bytes(save_temp_path)
	var restored_state: Variant = bytes_to_var(read) if not read.is_empty() else null
	var reloaded: World = null
	if restored_state is Dictionary:
		var fresh_systems: Array[SimSystem] = [SyntheticPopulation.new()]
		reloaded = World.from_dict(restored_state as Dictionary, fresh_systems)
	var load_ms: float = float(Time.get_ticks_usec() - load_started) / 1000.0
	var reload_ok: bool = reloaded != null and reloaded.state_hash() == world.state_hash()
	if DirAccess.remove_absolute(save_temp_path) != OK:
		printerr("file temporaneo non cancellato: %s" % save_temp_path)

	print("abitanti %6d | tick misurati %4d | media %8.4f ms | p95 %8.4f ms | %8.2f tick/s | salva %6.2f ms (%7.1f KB) | carica %6.2f ms | ricarica %s"
			% [agents, measured, mean_ms, p95_ms, ticks_per_sec, save_ms, save_kb, load_ms, str(reload_ok)])
	return "%d,%d,%.4f,%.4f,%.4f,%.4f,%.2f,%.2f,%d,%d,%.2f,%.1f,%.3f,%.1f,%.3f,%s" % [
		agents,
		measured,
		mean_ms,
		p50_ms,
		p95_ms,
		max_ms,
		ticks_per_sec,
		ticks_per_sec,
		rss_before_kb,
		rss_after_kb,
		kb_per_agent,
		mem_static_kb,
		save_ms,
		save_kb,
		load_ms,
		str(reload_ok),
	]

## Costo di 1000 percorsi AStarGrid2D, come riga del CSV dei percorsi.
func _measure_paths() -> String:
	var path_bench: PathfindingBench = PathfindingBench.new()
	var result: Dictionary = path_bench.measure(PATH_MEASURE_COUNT)
	print("percorsi: %d richiesti, %d trovati, %.3f ms totali, %.4f ms ciascuno (griglia %dx%d, %d caselle libere, %d bloccate)"
			% [int(result["paths"]), int(result["found"]), float(result["ms_total"]),
			float(result["ms_per_path"]), PathfindingBench.MAP_SIZE, PathfindingBench.MAP_SIZE,
			path_bench.free_cell_count(), path_bench.blocked_count()])
	return "%d,%.3f,%.4f,%d" % [
		int(result["paths"]),
		float(result["ms_total"]),
		float(result["ms_per_path"]),
		int(result["found"]),
	]

## Percentile "rango più vicino" in millisecondi su un array già ordinato.
func _percentile_ms(sorted_usec: PackedInt64Array, fraction: float) -> float:
	if sorted_usec.is_empty():
		return 0.0
	var index: int = int(ceil(fraction * float(sorted_usec.size()))) - 1
	index = clampi(index, 0, sorted_usec.size() - 1)
	return float(sorted_usec[index]) / 1000.0

## Memoria residente del processo in KB, letta da /proc/self/status.
func _rss_kb() -> int:
	var file: FileAccess = FileAccess.open(STATUS_FILE, FileAccess.READ)
	if file == null:
		return -1
	while not file.eof_reached():
		var line: String = file.get_line()
		if line.begins_with("VmRSS:"):
			file.close()
			var parts: PackedStringArray = line.split(" ", false)
			for part: String in parts:
				if part.is_valid_int():
					return part.to_int()
			return -1
	file.close()
	return -1

func _write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("Non riesco a scrivere %s (errore %d)" % [path, FileAccess.get_open_error()])
		return false
	file.store_buffer(bytes)
	file.close()
	return true

func _read_bytes(path: String) -> PackedByteArray:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		printerr("Non riesco a leggere %s (errore %d)" % [path, FileAccess.get_open_error()])
		return PackedByteArray()
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	return bytes
