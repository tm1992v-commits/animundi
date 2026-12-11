# SPDX-License-Identifier: AGPL-3.0-or-later
extends SceneTree
## PROTOTIPO (fuori dal gioco): foto «prima/dopo» del villaggio con gli sprite
## Kenney al posto di alcune case, alberi e persone.
##
## Uso (una finestra sola, per le foto):
##   godot --path . -s res://prototipi/sprite_kenney/prova_kenney.gd -- \
##     --screenshot=/dev/null --days=12 --size=1280x720 \
##     --prima=FOTO_PRIMA.png --dopo=FOTO_DOPO.png [--scala-case=1.0] [--attesa=1.5]
##
## `--screenshot=/dev/null` non serve a salvare niente: mette soltanto la scena
## del gioco in modalità foto (mondo in pausa, stesso stato a ogni esecuzione),
## poi la foto la fa questo script, che deve poterla fare due volte (prima e
## dopo) nella stessa esecuzione, con la stessa inquadratura.
##
## Gli sprite nuovi stanno in un solo Node2D ordinato per profondità (`y_sort`):
## chi ha i piedi più in basso sullo schermo si disegna dopo, cioè davanti. Le
## figure vecchie non si nascondono: gli sprite nuovi ci vanno sopra (le case
## Kenney coprono le case del gioco, le persone no).

## Cosa si sostituisce: 3 case, 6 alberi, 4 persone vicino alla piazza.
const CASE: int = 3
const ALBERI: int = 6
const PERSONE: int = 4
## Cartella dei fogli prodotti dalla fabbrica.
const CARTELLA: String = "res://prototipi/sprite_kenney/"
## Altezza in pixel del mondo della figurina di oggi (PeopleRenderer: testa a
## -12 più il raggio 2,5). Le persone Kenney si disegnano alte così.
const ALTEZZA_FIGURINA: float = 15.0
## Quanto sta in piedi un fotogramma prima di scattare (secondi): le mesh del
## terreno si costruiscono a pezzi, e le foto devono avere tutto.
const ATTESA_DEFAULT: float = 1.5
## Misura (in pixel di schermo) dell'etichetta «Prima»/«Dopo» e margine.
const Z_OVERLAY: int = 1000
## Quanti fotogrammi entrano nella misura degli FPS di una fase.
const FOTOGRAMMI_FPS: int = 90

var _main: Node2D = null
var _overlay: Node2D = null
var _args: Dictionary = {}
var _frames: int = 0
var _t0: int = 0
var _fase: int = 0
var _conta_fase: int = 0
var _tempo_fase: int = 0
var _fps: Dictionary = {}
## Istanti dei fotogrammi della fase in corso: gli FPS si misurano sugli ultimi
## (i primi servono alla scena per costruire le mesh del terreno).
var _istanti: Array[int] = []
var _sprite: int = 0

func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	# La scena si è già messa in modalità foto (`_ready`): il mondo è in pausa e
	# l'orologio è fermo. Da qui la foto la facciamo noi, quindi si toglie la
	# richiesta di scatto automatico (che altrimenti salverebbe e chiuderebbe).
	_main.set("_screenshot_path", "")
	_t0 = Time.get_ticks_msec()
	_tempo_fase = _t0

func _process(_delta: float) -> bool:
	_frames += 1
	_conta_fase += 1
	var adesso: int = Time.get_ticks_msec()
	_istanti.append(adesso)
	if _fase == 0 and _attesa_finita(adesso):
		_fps["prima"] = _fps_fase(adesso)
		_scatta("prima")
		_costruisci_overlay()
		_fase = 1
		_conta_fase = 0
		_tempo_fase = adesso
		_istanti.clear()
	elif _fase == 1 and _attesa_finita(adesso):
		_fps["dopo"] = _fps_fase(adesso)
		_scatta("dopo")
		print("RISULTATO sprite=%d fps_prima=%.1f fps_dopo=%.1f secondi=%.2f" % [
				_sprite, float(_fps.get("prima", 0.0)), float(_fps.get("dopo", 0.0)),
				float(adesso - _t0) / 1000.0])
		return true
	return false

## Vero quando la fase in corso ha aspettato abbastanza.
func _attesa_finita(adesso: int) -> bool:
	var attesa: float = float(_args.get("attesa", str(ATTESA_DEFAULT)))
	return float(adesso - _tempo_fase) / 1000.0 >= attesa

## Fotogrammi al secondo della fase appena finita, misurati sugli ultimi
## fotogrammi (la prima parte della fase serve al terreno per costruirsi).
func _fps_fase(_adesso: int) -> float:
	var quanti: int = mini(_istanti.size(), FOTOGRAMMI_FPS)
	if quanti < 2:
		return 0.0
	var primo: int = _istanti[_istanti.size() - quanti]
	var ultimo: int = _istanti[_istanti.size() - 1]
	var secondi: float = float(ultimo - primo) / 1000.0
	if secondi <= 0.0:
		return 0.0
	return float(quanti - 1) / secondi

## Salva la finestra in `--prima` o `--dopo`.
func _scatta(quale: String) -> void:
	if not _args.has(quale):
		return
	var texture: ViewportTexture = root.get_viewport().get_texture()
	var image: Image = null if texture == null else texture.get_image()
	if image == null:
		push_error("foto %s: la finestra non ha dato un'immagine" % quale)
		return
	var salvato: int = image.save_png(_args[quale])
	print("FOTO %s %s %dx%d esito=%d" % [quale, _args[quale], image.get_width(),
			image.get_height(), salvato])

# --- Gli sprite nuovi -------------------------------------------------------

## Legge un foglio: JSON della fabbrica + PNG (letto dal disco, senza il sistema
## di importazione: la foto non deve dipendere dai file `.import`).
func _foglio(nome: String) -> Dictionary:
	var percorso: String = ProjectSettings.globalize_path(CARTELLA + nome)
	var dati: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
			CARTELLA + nome + ".json"))
	var immagine: Image = Image.load_from_file(percorso + ".png")
	if immagine == null:
		push_error("foglio mancante: %s.png" % percorso)
		return {}
	return {"dati": dati, "texture": ImageTexture.create_from_image(immagine)}

## Fotogramma `direzione` dell'animazione `anim` del foglio: (larghezza, altezza,
## ancora, AtlasTexture).
func _fotogramma(foglio: Dictionary, anim: String, direzione: int) -> Dictionary:
	var dati: Dictionary = foglio["dati"]
	var cella: Array = dati["anims"][anim]["cells"][direzione][0]
	var atlante: AtlasTexture = AtlasTexture.new()
	atlante.atlas = foglio["texture"]
	atlante.region = Rect2(float(cella[0]), float(cella[1]), float(dati["frame_w"]),
			float(dati["frame_h"]))
	atlante.filter_clip = true
	return {"atlante": atlante, "ancora": Vector2(float(dati["anchor"][0]),
			float(dati["anchor"][1])), "h": float(dati["frame_h"]),
			"scala": float(dati.get("scale", 1.0))}

## Mette uno sprite nuovo con i piedi in `pos` (coordinate del mondo).
func _metti(foglio: Dictionary, anim: String, direzione: int, pos: Vector2,
		scala: float) -> void:
	if _overlay == null or foglio.is_empty():
		return
	var pezzo: Dictionary = _fotogramma(foglio, anim, direzione)
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = pezzo["atlante"]
	sprite.centered = false
	# L'ancora del foglio (i piedi) cade nell'origine dello sprite.
	sprite.offset = -Vector2(pezzo["ancora"])
	sprite.position = pos
	sprite.scale = Vector2.ONE * scala
	_overlay.add_child(sprite)
	_sprite += 1

## Costruisce il livello degli sprite nuovi sopra il villaggio.
func _costruisci_overlay() -> void:
	_overlay = Node2D.new()
	_overlay.name = "Kenney"
	_overlay.y_sort_enabled = true
	_overlay.z_index = Z_OVERLAY
	_main.add_child(_overlay)
	var runner: SimulationRunner = _main.runner
	var info: Dictionary = runner.life.village_info()
	var mappa: TerrainMap = runner.terrain.map
	var piazza: Vector2i = Vector2i(int(info["plaza_x"]), int(info["plaza_y"]))
	var centro: Vector2 = Iso.cell_center_to_screen(piazza.x, piazza.y,
			float(mappa.get_height(piazza.x, piazza.y)))
	var scala_case: float = float(_args.get("scala-case", "1.0"))
	# --- Case: le più vicine alla piazza, a partire da quella del centro.
	var foglio_casa: Dictionary = _foglio("casa_legno")
	var case_vicine: Array[Dictionary] = []
	for casa: Dictionary in runner.life.houses():
		if bool(casa["building"]):
			continue
		var x: int = int(casa["x"])
		var y: int = int(casa["y"])
		if not mappa.in_bounds(x, y):
			continue
		var punto: Vector2 = Iso.cell_center_to_screen(x, y, float(mappa.get_height(x, y)))
		case_vicine.append({"pos": punto, "dist": punto.distance_to(centro)})
	case_vicine.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) < float(b["dist"]))
	for i: int in mini(CASE, case_vicine.size()):
		_metti(foglio_casa, "still", 0, Vector2(case_vicine[i]["pos"]),
				float(foglio_casa["dati"]["scale"]) * scala_case)
	# --- Alberi: le caselle con un albero più vicine alla piazza (stessa regola
	# del disegno del terreno: hash della casella, non il caso).
	var foglio_albero: Dictionary = _foglio("albero_latifoglia")
	var raggiata: int = 1
	var alberi: Array[Dictionary] = []
	while alberi.size() < ALBERI and raggiata < mappa.size:
		for dy: int in range(-raggiata, raggiata + 1):
			for dx: int in range(-raggiata, raggiata + 1):
				if maxi(absi(dx), absi(dy)) != raggiata:
					continue
				var x: int = piazza.x + dx
				var y: int = piazza.y + dy
				if _ha_albero(mappa, x, y):
					alberi.append({"x": x, "y": y})
		raggiata += 1
	for albero: Dictionary in alberi.slice(0, ALBERI):
		var x: int = int(albero["x"])
		var y: int = int(albero["y"])
		_metti(foglio_albero, "still", 0,
				Iso.cell_center_to_screen(x, y, float(mappa.get_height(x, y))),
				float(foglio_albero["dati"]["scale"]))
	# --- Persone: le quattro più vicine alla piazza, rette sulla figurina di oggi.
	var foglio_persona: Dictionary = _foglio("uomo")
	var persone: Array[Dictionary] = []
	for voce: Dictionary in _main.people.entries_snapshot():
		var punto: Vector2 = Vector2(float(voce["x"]), float(voce["y"]))
		persone.append({"pos": punto, "dist": punto.distance_to(centro)})
	persone.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) < float(b["dist"]))
	var altezza: float = float(_fotogramma(foglio_persona, "idle", 0)["h"])
	var scala_persona: float = ALTEZZA_FIGURINA / maxf(1.0, altezza)
	for i: int in mini(PERSONE, persone.size()):
		_metti(foglio_persona, "idle", 0, Vector2(persone[i]["pos"]), scala_persona)

## Vero se la casella (x, y) ha un albero nel disegno del terreno.
func _ha_albero(mappa: TerrainMap, x: int, y: int) -> bool:
	if not mappa.in_bounds(x, y):
		return false
	var bioma: int = mappa.get_biome(x, y)
	var probabilita: float = 0.0
	if bioma == TerrainMap.BIOME_FOREST:
		probabilita = TerrainRenderer.TREE_CHANCE_FOREST
	elif bioma == TerrainMap.BIOME_GRASS:
		probabilita = TerrainRenderer.TREE_CHANCE_GRASS
	if probabilita <= 0.0:
		return false
	return TerrainPalette.hash01(x, y, TerrainPalette.SALT_TREE) < probabilita
