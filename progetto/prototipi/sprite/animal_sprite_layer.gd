# SPDX-License-Identifier: AGPL-3.0-or-later
extends Node2D
## PROTOTIPO (non fa parte del gioco): animali disegnati come sprite presi da un
## foglio unico (atlante) prodotto da strumenti/fabbrica_sprite. Tutti gli
## animali di una specie sono UN solo disegno (MultiMesh): costo per fotogramma
## = aggiornare posizione e fotogramma di ognuno, nessun nodo per animale.
## Il movimento qui è finto (passeggiate a caso): serve solo a misurare grafica
## e prestazioni. Nel gioco vero posizione e azione arriveranno dalla simulazione.

const SHADER_CODE: String = """
shader_type canvas_item;
// xy = grandezza del foglio, zw = grandezza del fotogramma (in pixel).
uniform vec4 sizes;
// Tutto in vertex(): nel renderer Compatibility (Godot 4.7) le «varying» lette
// in fragment() arrivavano sbagliate nelle MultiMesh 2D (foglio intero storto).
void vertex() {
	vec2 local_uv = UV;
	if (INSTANCE_CUSTOM.z > 0.5) { local_uv.x = 1.0 - local_uv.x; }
	UV = (INSTANCE_CUSTOM.xy + local_uv * sizes.zw) / sizes.xy;
}
"""
## Da angolo sullo schermo (0 = destra, a passi di 45° in senso orario) alla
## direzione resa da Blender (vedi rendi_animale.py: 7 = verso chi guarda).
const DIR_FROM_SCREEN_SECTOR: PackedInt32Array = [5, 6, 7, 0, 1, 2, 3, 4]

var terrain: TerrainSystem = null
var count: int = 300
var draw_scale: float = 0.36
var rng_seed: int = 4242

var _data: Dictionary = {}
var _mm: MultiMesh = null
var _pos: PackedVector2Array = PackedVector2Array()
var _target: PackedVector2Array = PackedVector2Array()
var _wait: PackedFloat32Array = PackedFloat32Array()
var _phase: PackedFloat32Array = PackedFloat32Array()
var _dir: PackedInt32Array = PackedInt32Array()
var _order: Array[int] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _anchor: Vector2 = Vector2.ZERO
var _frame: Vector2 = Vector2.ZERO
## Tempo speso per aggiornare gli animali nell'ultimo fotogramma (µs).
var last_update_usec: int = 0

func setup(atlas_json_path: String, terrain_system: TerrainSystem) -> void:
	terrain = terrain_system
	_data = JSON.parse_string(FileAccess.get_file_as_string(atlas_json_path))
	var image: Image = Image.load_from_file(atlas_json_path.get_basename() + ".png")
	image.generate_mipmaps()
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_frame = Vector2(float(_data["frame_w"]), float(_data["frame_h"]))
	_anchor = Vector2(float(_data["anchor"][0]), float(_data["anchor"][1]))
	# quadrato con i piedi dell'animale nell'origine
	var quad: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	var top_left: Vector2 = -_anchor
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([top_left, top_left + Vector2(_frame.x, 0.0),
			top_left + _frame, top_left, top_left + _frame, top_left + Vector2(0.0, _frame.y)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
			Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_custom_data = true
	_mm.mesh = quad
	_mm.instance_count = count
	var node: MultiMeshInstance2D = MultiMeshInstance2D.new()
	node.multimesh = _mm
	node.texture = texture
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var material: ShaderMaterial = ShaderMaterial.new()
	var shader: Shader = Shader.new()
	shader.code = SHADER_CODE
	material.shader = shader
	material.set_shader_parameter("sizes", Vector4(image.get_width(), image.get_height(), _frame.x, _frame.y))
	node.material = material
	add_child(node)
	_spawn()

func _spawn() -> void:
	_rng.seed = rng_seed
	var map: TerrainMap = terrain.map
	_pos.resize(count); _target.resize(count); _wait.resize(count); _phase.resize(count); _dir.resize(count)
	var placed: int = 0
	var guard: int = 0
	while placed < count and guard < 200000:
		guard += 1
		var x: int = _rng.randi_range(0, map.size - 1)
		var y: int = _rng.randi_range(0, map.size - 1)
		if not _grazing(x, y):
			continue
		_pos[placed] = Vector2(x + 0.5, y + 0.5)
		_target[placed] = _pos[placed]
		_wait[placed] = _rng.randf_range(0.0, 3.0)
		_phase[placed] = _rng.randf()
		_dir[placed] = _rng.randi_range(0, 7)
		placed += 1
	_order.resize(count)
	for i: int in count:
		_order[i] = i

func _grazing(x: int, y: int) -> bool:
	var map: TerrainMap = terrain.map
	if x < 0 or y < 0 or x >= map.size or y >= map.size:
		return false
	var b: int = map.get_biome(x, y)
	return b == TerrainMap.BIOME_GRASS or b == TerrainMap.BIOME_FOREST

func _process(delta: float) -> void:
	if _mm == null:
		return
	var t0: int = Time.get_ticks_usec()
	var map: TerrainMap = terrain.map
	var anims: Dictionary = _data["anims"]
	var walk: Dictionary = anims["walk"]
	var idle: Dictionary = anims["idle"]
	var speed: float = 0.9   # caselle al secondo
	for i: int in count:
		var p: Vector2 = _pos[i]
		var moving: bool = false
		if _wait[i] > 0.0:
			_wait[i] -= delta
		else:
			var to: Vector2 = _target[i] - p
			if to.length() < 0.05:
				_wait[i] = _rng.randf_range(1.5, 5.0)
				var nx: int = int(p.x) + _rng.randi_range(-4, 4)
				var ny: int = int(p.y) + _rng.randi_range(-4, 4)
				if _grazing(nx, ny):
					_target[i] = Vector2(nx + 0.5, ny + 0.5)
			else:
				var step: Vector2 = to.limit_length(speed * delta)
				var next: Vector2 = p + step
				if _grazing(int(next.x), int(next.y)):
					p = next
					moving = true
					var screen_step: Vector2 = Iso.tile_to_screen(step.x, step.y, 0.0)
					var sector: int = posmod(roundi(rad_to_deg(screen_step.angle()) / 45.0), 8)
					_dir[i] = DIR_FROM_SCREEN_SECTOR[sector]
				else:
					_target[i] = p
		_pos[i] = p
		var anim: Dictionary = walk if moving else idle
		var frames: int = int(anim["frames"])
		_phase[i] += delta * float(anim["fps"])
		var f: int = int(_phase[i]) % frames
		var cell_xy: Array = anim["cells"][_dir[i]][f]
		var h: float = float(map.get_height(int(p.x), int(p.y)))
		var screen: Vector2 = Iso.tile_to_screen(p.x, p.y, h)
		_mm.set_instance_transform_2d(i, Transform2D(0.0, Vector2(draw_scale, draw_scale), 0.0, screen))
		_mm.set_instance_custom_data(i, Color(float(cell_xy[0]), float(cell_xy[1]), 0.0, 0.0))
	last_update_usec = Time.get_ticks_usec() - t0
