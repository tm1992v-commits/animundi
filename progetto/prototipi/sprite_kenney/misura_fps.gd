# SPDX-License-Identifier: AGPL-3.0-or-later
extends SceneTree
## Metro degli FPS del gioco vero (NON è il gioco): apre la scena come farebbe
## il giocatore, lascia al terreno il tempo di costruirsi, poi conta i fotogrammi
## per qualche secondo e stampa FPS medi e minimo. Serve a confrontare il disegno
## di prima e di dopo con la stessa finestra, lo stesso seme e gli stessi giorni.
##
## Uso:
##   godot --path . -s res://prototipi/sprite_kenney/misura_fps.gd -- \
##     --size=1280x720 --days=12 [--attesa=2.0] [--secondi=3.0]

## Quanto si aspetta prima di misurare: il terreno si costruisce a pezzi.
const ATTESA_DEFAULT: float = 2.0
## Quanto dura la misura.
const SECONDI_DEFAULT: float = 3.0

var _main: Node2D = null
var _args: Dictionary = {}
var _inizio: int = 0
var _misura_da: int = 0
var _fotogrammi: int = 0
var _minimo: float = 10000.0

func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	# Senza vsync si misura il costo vero del disegno, non il tetto dei 60 Hz.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_inizio = Time.get_ticks_msec()

func _process(_delta: float) -> bool:
	var adesso: int = Time.get_ticks_msec()
	var attesa: float = float(_args.get("attesa", str(ATTESA_DEFAULT)))
	var secondi: float = float(_args.get("secondi", str(SECONDI_DEFAULT)))
	if _misura_da == 0:
		if float(adesso - _inizio) / 1000.0 < attesa:
			return false
		_misura_da = adesso
		return false
	var durata: float = float(adesso - _misura_da) / 1000.0
	# I primi fotogrammi dopo l'attesa contano: il costo per fotogramma è quello.
	_fotogrammi += 1
	_minimo = minf(_minimo, Engine.get_frames_per_second())
	if durata < secondi:
		return false
	print("FPS finestra=%s giorni=%s media=%.1f minimo=%.1f fotogrammi=%d secondi=%.2f" % [
			str(_args.get("size", "?")), str(_args.get("days", "?")),
			float(_fotogrammi) / maxf(0.001, durata), _minimo, _fotogrammi, durata])
	return true
