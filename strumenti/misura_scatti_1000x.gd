# SPDX-License-Identifier: AGPL-3.0-or-later
# Misura: scena vera a 1000x per 20 s; stampa ogni fotogramma oltre 33 ms. Uso: godot --path progetto -s ../strumenti/misura_scatti_1000x.gd
extends SceneTree
var _main: Node2D
var f: int = 0
var t0: int
var last: int
var slow: int = 0
var worst: int = 0
func _initialize() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
func _process(_d: float) -> bool:
	f += 1
	var now: int = Time.get_ticks_usec()
	if f == 30:
		_main.runner.speed = 1000
		t0 = Time.get_ticks_msec()
	elif f > 30:
		var dt: int = now - last
		if dt > 33000:
			slow += 1
			print("LENTO %.1f ms ora %d:%02d tick_frame %d chunk %d" % [dt / 1000.0, _main.runner.world.clock.hour(), _main.runner.world.clock.minute_of_day() % 60, _main.runner.ticks_last_frame, _main.renderer.rebuilt_chunks_last_frame])
		worst = maxi(worst, dt)
		if Time.get_ticks_msec() - t0 > 20000:
			var secs: float = float(Time.get_ticks_msec() - t0) / 1000.0
			print("RISULTATO fps=%.1f lenti=%d peggiore_ms=%.1f vivi=%d tick=%d" % [(f - 30) / secs, slow, worst / 1000.0, _main.runner.life.alive_count(), _main.runner.world.clock.tick])
			return true
	last = now
	return false
