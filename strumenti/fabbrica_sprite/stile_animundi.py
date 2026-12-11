# SPDX-License-Identifier: AGPL-3.0-or-later
# Fabbrica degli sprite di Animundi – lo stile in un posto solo.
# Camera isometrica 2:1, motore Workbench, luce di studio fissa, contorno scuro:
# quello che passa di qui esce uguale per animali, oggetti, case e persone.
# Lo usano `rendi_animale.py`, `rendi_oggetto.py` e `componi_casa.py`: le
# impostazioni stanno qui e non vengono copiate in ogni script.
import json
import math
import os

import bpy
from mathutils import Matrix, Vector

## Punto dell'immagine in cui cade l'ancora dell'oggetto (i piedi, la base), in
#  frazione dell'altezza: 0,5 = centro. Lo leggono anche `monta_atlante.py` e
#  i JSON prodotti (voce «anchor»).
SHIFT_Y: float = 0.18
## Quanto è larga l'inquadratura rispetto alla misura dell'oggetto.
ORTHO_MARGIN: float = 1.55
## Distanza della camera in raggi dell'oggetto (ortogonale: conta solo per i tagli).
CAM_DISTANCE: float = 6.0
## Alzo della camera dalla verticale: 60° = 30° sopra l'orizzonte, il taglio
#  isometrico 2:1 delle nostre caselle (48×24 pixel).
ELEVATION: float = math.radians(60.0)
## Rotazione attorno all'oggetto: guardiamo l'angolo della casella.
AZIMUTH: float = math.radians(45.0)
## Luce da nord-ovest, come le facce chiare del terreno del gioco.
LIGHT_DIRECTION = (0.45, -0.35, 0.82)
## Modi di colorare (`--colori`):
#  `material` i colori scritti nei materiali come sono (è quello della pecora);
#  `srgb`     gli stessi numeri ma letti come sRGB (i pacchetti Kenney senza
#             texture scrivono lì il colore che si vede sul sito);
#  `texture`  la texture del modello (i pacchetti Kenney con tavolozza: senza
#             questo le case uscirebbero tutte grigie).
COLORI = ("material", "srgb", "texture")
## Modi di illuminare (`--luce`):
#  `studio`  la luce di studio di sempre: è quella degli animali e delle
#            persone (Blender «Default», esposizione 1.0, così la pecora esce
#            identica);
#  `oggetti` la luce di studio «outdoor» di Blender (la stessa camera e lo
#            stesso motore, con più luce sulle facce verticali) e la scena un
#            po' più esposta: gli oggetti fermi hanno poche facce grandi e con
#            la luce di studio le due pareti visibili uscivano a ~0,35× del
#            colore della tavolozza, cioè troppo cupe.
#
# Misura del colore delle pareti (resa piatta = colori puri della tavolozza,
# quindi rapporto di luce per pixel; vedi il rapporto del compito 7b):
#   luce `studio`    pareti 0,41×   (legno; era il «0,35×» del compito)
#   luce `oggetti`   pareti 0,72× (legno), 0,56× (pietra), 0,60× (intonaco),
#                    tetti 0,88×, nessun pixel in saturazione.
LUCI = ("studio", "oggetti")
## Luce di studio di Blender, esposizione della scena (in stop) e intensità
#  delle ombre portate per ogni modo di illuminare. `studio` tiene i numeri di
#  sempre.
LUCE_DI_STUDIO: dict[str, str] = {"studio": "Default", "oggetti": "outdoor.sl"}
ESPOSIZIONE: dict[str, float] = {"studio": 1.0, "oggetti": 1.5}
OMBRE: dict[str, float] = {"studio": 0.35, "oggetti": 0.35}
## Modelli importabili.
ESTENSIONI_MODELLO = (".glb", ".gltf")

def _srgb_a_lineare(c: float) -> float:
	"""Da un numero di colore sRGB (quello che si vede) al lineare di Blender."""
	if c <= 0.04045:
		return c / 12.92
	return ((c + 0.055) / 1.055) ** 2.4

def colori_srgb_a_lineare() -> int:
	"""Riscrive il colore di ogni materiale da sRGB a lineare; torna quanti ne ha toccati."""
	toccati: int = 0
	for materiale in bpy.data.materials:
		if not materiale.use_nodes:
			continue
		nodi = [n for n in materiale.node_tree.nodes if n.type == "TEX_IMAGE" and n.image]
		if nodi:
			continue   # con la texture il colore del materiale non si usa
		rosso, verde, blu, alfa = materiale.diffuse_color
		materiale.diffuse_color = (_srgb_a_lineare(rosso), _srgb_a_lineare(verde),
				_srgb_a_lineare(blu), alfa)
		for nodo in materiale.node_tree.nodes:
			if nodo.type == "BSDF_PRINCIPLED":
				vecchio = nodo.inputs["Base Color"].default_value
				nodo.inputs["Base Color"].default_value = (_srgb_a_lineare(vecchio[0]),
						_srgb_a_lineare(vecchio[1]), _srgb_a_lineare(vecchio[2]), vecchio[3])
				break
		toccati += 1
	return toccati

def ha_texture() -> bool:
	"""Vero se almeno un materiale porta un'immagine (tavolozza Kenney)."""
	for materiale in bpy.data.materials:
		if not materiale.use_nodes:
			continue
		for nodo in materiale.node_tree.nodes:
			if nodo.type == "TEX_IMAGE" and nodo.image:
				return True
	return False

def imposta_luce_di_studio(shading, nome: str) -> None:
	"""Sceglie una delle luci di studio di Blender per nome.

	Le luci di studio arrivano con Blender (nessun file di terzi): «Default» è
	quella di sempre, «outdoor.sl» ha più luce ambiente sulle facce verticali.
	Se il nome non c'è si ferma con un errore chiaro invece di rendere con la
	luce sbagliata.
	"""
	for luce in bpy.context.preferences.studio_lights:
		if luce.name == nome and luce.type == "STUDIO":
			shading.studio_light = nome
			return
	raise SystemExit("luce di studio %r non disponibile in questo Blender" % nome)

def applica_stile(scena: bpy.types.Scene, lato: int, colori: str = "material",
		luce: str = "studio") -> None:
	"""Motore, colori, luce, contorno, trasparenza e misura del fotogramma.

	`lato` è il lato del fotogramma in pixel: si rende al doppio e si riduce a
	metà (bordi morbidi, come la pecora). `luce` sceglie fra la luce di studio
	di sempre (`studio`, gli animali e le persone) e quella più chiara degli
	oggetti fermi (`oggetti`: case, alberi, rocce).
	"""
	if colori not in COLORI:
		raise SystemExit("--colori vuole uno di %s, non %r" % (", ".join(COLORI), colori))
	if luce not in LUCI:
		raise SystemExit("--luce vuole uno di %s, non %r" % (", ".join(LUCI), luce))
	scena.render.engine = "BLENDER_WORKBENCH"
	shading = scena.display.shading
	shading.light = "STUDIO"
	imposta_luce_di_studio(shading, LUCE_DI_STUDIO[luce])
	shading.color_type = "TEXTURE" if colori == "texture" else "MATERIAL"
	shading.show_shadows = True
	shading.shadow_intensity = OMBRE[luce]
	shading.show_cavity = False
	shading.show_object_outline = True
	shading.object_outline_color = (0.10, 0.08, 0.06)
	scena.display.light_direction = LIGHT_DIRECTION
	scena.render.film_transparent = True
	scena.render.resolution_x = lato * 2
	scena.render.resolution_y = lato * 2
	scena.render.resolution_percentage = 100
	scena.render.image_settings.file_format = "PNG"
	scena.render.image_settings.color_mode = "RGBA"
	scena.view_settings.view_transform = "Standard"
	scena.view_settings.exposure = ESPOSIZIONE[luce]
	if colori == "srgb":
		colori_srgb_a_lineare()

def bounds(oggetti, depsgraph=None) -> tuple[Vector, Vector]:
	"""Riquadro (min, max) in coordinate del mondo degli oggetti di tipo MESH."""
	if depsgraph is None:
		depsgraph = bpy.context.evaluated_depsgraph_get()
	punti: list[Vector] = []
	for oggetto in oggetti:
		if oggetto.type != "MESH":
			continue
		valutato = oggetto.evaluated_get(depsgraph)
		punti += [valutato.matrix_world @ Vector(c) for c in valutato.bound_box]
	if not punti:
		raise SystemExit("nessuna mesh da inquadrare")
	lo = Vector((min(p.x for p in punti), min(p.y for p in punti), min(p.z for p in punti)))
	hi = Vector((max(p.x for p in punti), max(p.y for p in punti), max(p.z for p in punti)))
	return lo, hi

def centro_e_raggio(lo: Vector, hi: Vector) -> tuple[Vector, float]:
	"""Centro a terra (z = 0: la base dell'oggetto) e misura dell'oggetto.

	Il centro sta a z = 0 perché l'ancora dello sprite sono i piedi: così tutti
	finiscono nello stesso punto dell'immagine qualunque sia la loro altezza.
	"""
	centro = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, 0.0))
	raggio = max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
	return centro, raggio

def crea_camera(scena: bpy.types.Scene, centro: Vector, raggio: float):
	"""Camera ortogonale isometrica 2:1 puntata su `centro`."""
	dati = bpy.data.cameras.new("IsoCam")
	dati.type = "ORTHO"
	dati.ortho_scale = raggio * ORTHO_MARGIN
	camera = bpy.data.objects.new("IsoCam", dati)
	scena.collection.objects.link(camera)
	scena.camera = camera
	distanza = raggio * CAM_DISTANCE
	camera.location = centro + Vector((math.sin(AZIMUTH) * math.sin(ELEVATION) * distanza,
			-math.cos(AZIMUTH) * math.sin(ELEVATION) * distanza,
			math.cos(ELEVATION) * distanza))
	camera.rotation_euler = (ELEVATION, 0.0, AZIMUTH)
	camera.data.shift_y = SHIFT_Y
	bpy.context.view_layer.update()   # `matrix_world` resta vecchio finché non si aggiorna
	return camera

def ruota_attorno(oggetti, centro: Vector, angolo: float, matrici: dict) -> None:
	"""Gira gli oggetti attorno alla verticale per `centro` (le direzioni dello sprite).

	`matrici` tiene la posa di partenza di ogni oggetto: si riparte sempre da lì,
	così le direzioni non si sommano fra loro. Funziona anche con gli oggetti
	figli (basta passare le sole radici).
	"""
	gira = Matrix.Translation(centro) @ Matrix.Rotation(angolo, 4, "Z") \
			@ Matrix.Translation(-centro)
	for oggetto, posa in matrici.items():
		oggetto.matrix_world = gira @ posa

def svuota_scena() -> None:
	"""Toglie tutto (cubo, camera e luce di partenza): resta solo ciò che importiamo."""
	bpy.ops.wm.read_factory_settings(use_empty=True)

def importa_modello(percorso: str) -> None:
	"""Aggiunge alla scena un .glb/.gltf (o apre un .blend già pronto)."""
	if percorso.lower().endswith(ESTENSIONI_MODELLO):
		bpy.ops.import_scene.gltf(filepath=percorso)
	else:
		bpy.ops.wm.open_mainfile(filepath=percorso)

def radici() -> list[bpy.types.Object]:
	"""Gli oggetti della scena senza padre (quelli da girare per le direzioni).

	Camera e luci restano fuori: si girano i modelli, non chi li guarda.
	"""
	bpy.context.view_layer.update()
	return [o for o in bpy.context.scene.objects
			if o.parent is None and o.type in ("MESH", "EMPTY", "ARMATURE")]

def nascondi(nomi: list[str]) -> list[str]:
	"""Toglie dalla scena gli oggetti elencati (per nome o per inizio del nome).

	Serve ai pacchetti che si portano dietro un'ombra o un segnaposto da non
	rendere (per esempio la sfera «Icosphere» delle Mini Characters).
	"""
	tolti: list[str] = []
	for oggetto in list(bpy.context.scene.objects):
		base = oggetto.name.split(".")[0]
		if oggetto.name in nomi or base in nomi:
			tolti.append(oggetto.name)
			bpy.data.objects.remove(oggetto, do_unlink=True)
	return tolti

def larghezza_modulo_px(scena: bpy.types.Scene, lato: int) -> float:
	"""Quanti pixel del foglio occupa lo zoccolo di un modulo (una casella) 1×1.

	Serve a dire al gioco quanto è grande l'oggetto: una casella del gioco sono
	48 pixel, quindi la scala da usare è 48 / questo numero. Si ricava dall'asse
	orizzontale della camera (quanta parte di un'unità del mondo finisce in un
	pixel), senza guardare l'immagine resa.
	"""
	camera = scena.camera
	destra = camera.matrix_world.to_3x3() @ Vector((1.0, 0.0, 0.0))
	# Lo zoccolo quadrato diventa un rombo largo (|x| + |y|) proiettati sull'asse
	# orizzontale della camera; `lato` è già la misura del foglio (resa a metà).
	return (abs(destra.x) + abs(destra.y)) * float(lato) / max(1e-6, camera.data.ortho_scale)

def rendi_direzioni(scena: bpy.types.Scene, out: str, nome: str, direzioni: int,
		extra: dict | None = None) -> None:
	"""Rende l'oggetto fermo da `direzioni` lati e scrive i fotogrammi + meta.json.

	Lo stile e la camera devono essere già stati messi (`applica_stile`,
	`crea_camera`). I nomi dei file sono quelli che `monta_atlante.py` si aspetta.
	"""
	os.makedirs(out, exist_ok=True)
	centro, _ = centro_e_raggio(*bounds([o for o in scena.objects if o.type == "MESH"]))
	matrici = {o: o.matrix_world.copy() for o in radici()}
	for d in range(direzioni):
		ruota_attorno(matrici.keys(), centro, -2.0 * math.pi * d / direzioni, matrici)
		scena.render.filepath = os.path.join(out, "still_d%d_f0.png" % d)
		bpy.ops.render.render(write_still=True)
		print("RESO", scena.render.filepath, "pixel pieni",
				_quanti_pixel_pieni(scena.render.filepath), "su",
				scena.render.resolution_x * scena.render.resolution_y)
	ruota_attorno(matrici.keys(), centro, 0.0, matrici)
	meta = {"name": nome, "frame_size": scena.render.resolution_x // 2, "dirs": direzioni,
			"anims": {"still": {"frames": 1, "loop": True, "fps": 8}}}
	if extra:
		meta.update(extra)
	with open(os.path.join(out, "meta.json"), "w") as f:
		json.dump(meta, f, indent=1)

def _quanti_pixel_pieni(percorso: str) -> int:
	"""Conta i pixel non trasparenti di un PNG appena reso (0 = fotogramma vuoto)."""
	immagine = bpy.data.images.load(percorso, check_existing=False)
	pieni = 0
	pixel = list(immagine.pixels)
	for i in range(3, len(pixel), 4):
		if pixel[i] > 0.5:
			pieni += 1
	bpy.data.images.remove(immagine)
	if not pieni:
		raise SystemExit("fotogramma vuoto: %s (niente inquadrato?)" % percorso)
	return pieni
