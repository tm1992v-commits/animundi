# SPDX-License-Identifier: AGPL-3.0-or-later
extends SceneTree
## PROTOTIPO: il gioco vero + N pecore sprite. Misura FPS, fotogrammi lenti,
## tempo di aggiornamento degli animali e memoria video; salva una foto.
## Uso: godot --path progetto -s res://prototipi/sprite/prova_sprite.gd -- \
##        --count=300 --seconds=15 --photo="PERCORSO.png" [--zoom=2.0]
## Nota: senza ordinamento sui rilievi gli animali stanno sempre sopra il terreno
## (anche dietro una collina): da risolvere prima di usarlo nel gioco.

var _main: Node2D
var _layer: Node2D
var _t0: int
var _frames: int = 0
var _slow: int = 0
var _last: int
var _update_sum: int = 0
var _args: Dictionary = {}

func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_t0 = Time.get_ticks_msec()
	_last = Time.get_ticks_usec()

func _process(_delta: float) -> bool:
	_frames += 1
	var n: int = int(_args.get("count", "300"))
	if _frames == 2 and n > 0:
		_layer = load("res://prototipi/sprite/animal_sprite_layer.gd").new()
		_layer.count = n
		_layer.z_index = 100
		_main.add_child(_layer)
		_layer.setup("res://prototipi/sprite/sheep.json", _main.runner.terrain)
	if _frames == 3 and _args.has("zoom"):
		var cam: Camera2D = _main.camera
		cam.zoom = Vector2.ONE * float(_args["zoom"])
		cam.position = Iso.cell_center_to_screen(70, 92, 4.0)
	var now: int = Time.get_ticks_usec()
	if _frames > 10 and now - _last > 33000:
		_slow += 1
	_last = now
	if _layer != null:
		_update_sum += int(_layer.last_update_usec)
	var secs: float = float(Time.get_ticks_msec() - _t0) / 1000.0
	if secs > float(_args.get("seconds", "15")):
		if _args.has("photo"):
			root.get_viewport().get_texture().get_image().save_png(_args["photo"])
		print("RISULTATO animali=%s fps=%.1f lenti=%d agg_animali_ms=%.3f vram_MB=%.1f" % [
				_args.get("count", "300"), _frames / secs, _slow,
				float(_update_sum) / float(_frames) / 1000.0,
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
		return true
	return false
