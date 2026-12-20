class_name KenneyAssetLibrary
extends RefCounted
## Bibliothèque de vrais modèles 3D Kenney (packs CC0, licence Creative Commons Zero) :
## Nature Kit, Furniture Kit, City Kit (Commercial / Suburban / Roads) et Car Kit.
## Les GLB sont importés tels quels ; la palette de matériaux est harmonisée avec le jeu
## (verts pour la nature, bois/fabrics bleus pour le mobilier). En cas de fichier absent,
## les fonctions renvoient null : l'appelant garde son repli procédural.

const ROOT := "res://assets/kenney/"

## Dossier de chaque pack sous res://assets/kenney/.
const PACKS := {
	"nature": "nature",
	"furniture": "furniture",
	"commercial": "commercial",
	"suburban": "suburban",
	"roads": "roads",
	"cars": "cars",
}

## Nature Kit : feuillages verts, troncs bruns, pierres grises (la palette d'origine est turquoise/orange).
const NATURE_PALETTE := {
	"grass": Color(0.30, 0.60, 0.31),
	"leafsGreen": Color(0.27, 0.58, 0.33),
	"leafsDark": Color(0.19, 0.45, 0.28),
	"leafsFall": Color(0.86, 0.62, 0.28),
	"dirt": Color(0.54, 0.56, 0.60),
	"dirtDark": Color(0.40, 0.42, 0.47),
	"woodBark": Color(0.42, 0.30, 0.21),
	"woodBarkDark": Color(0.31, 0.22, 0.16),
	"wood": Color(0.62, 0.45, 0.29),
	"woodDark": Color(0.42, 0.30, 0.20),
	"woodBirch": Color(0.90, 0.84, 0.74),
	"woodInner": Color(0.84, 0.72, 0.56),
	"stone": Color(0.62, 0.65, 0.69),
	"stoneDark": Color(0.45, 0.48, 0.53),
	"colorRed": Color(0.92, 0.32, 0.34),
	"colorRedDark": Color(0.74, 0.24, 0.26),
	"colorPurple": Color(0.66, 0.52, 0.92),
	"colorYellow": Color(1.0, 0.78, 0.30),
	"colorTan": Color(0.95, 0.72, 0.46),
	"colorWhite": Color(0.96, 0.96, 0.94),
	"water": Color(0.40, 0.70, 0.90),
}

## Furniture Kit : bois chaleureux, tissus bleu marine/bleu clair, plantes vertes, lampes chaudes.
const FURNITURE_PALETTE := {
	"wood": Color(0.74, 0.55, 0.36),
	"woodDark": Color(0.50, 0.36, 0.24),
	"carpet": Color(0.24, 0.40, 0.58),
	"carpetDarker": Color(0.16, 0.28, 0.43),
	"carpetBlue": Color(0.28, 0.56, 0.82),
	"carpetWhite": Color(0.90, 0.93, 0.96),
	"plant": Color(0.27, 0.62, 0.35),
	"lamp": Color(1.0, 0.88, 0.62),
}

## Car Kit : hauteur finale (m) de chaque véhicule ; l'échelle uniforme garde les proportions réelles.
const VEHICLES := {
	"sedan": ["sedan", 1.30],
	"suv": ["suv", 1.45],
	"taxi": ["taxi", 1.45],
	"hatch": ["hatchback-sports", 1.15],
	"luxury": ["suv-luxury", 1.40],
	"van": ["van", 1.55],
	"delivery": ["delivery", 1.78],
	"ambulance": ["ambulance", 1.92],
}

## Bâtiments Kenney des pièces encore verrouillées (remplacent la dalle de chantier).
## Entrée : [pack, modèle, largeur max, profondeur max, hauteur max, lacet °, x, z].
const ROOM_LAYOUTS := {
	"default": [["commercial", "building-f", 9.2, 6.4, 5.0, 0.0, 0.0, 0.0]],
	"reception": [["commercial", "building-j", 10.4, 6.6, 5.0, 0.0, 0.0, 0.2]],
	"office": [["commercial", "building-i", 9.2, 6.4, 5.4, 0.0, 0.0, 0.0]],
	"break_room": [["suburban", "building-type-e", 9.6, 6.2, 5.2, 0.0, 0.0, 0.2]],
	"storage": [
		["commercial", "building-b", 5.4, 5.2, 4.4, 0.0, -3.3, 0.3],
		["commercial", "building-c", 5.4, 5.2, 4.2, 0.0, 3.1, -0.2],
	],
	"laboratory": [["commercial", "building-n", 9.6, 6.6, 6.0, 0.0, 0.0, 0.0]],
	"premium_lab": [["commercial", "building-l", 8.2, 6.4, 6.8, 0.0, -0.6, 0.0]],
	"showroom": [["commercial", "building-k", 10.6, 6.6, 5.4, 0.0, 0.0, 0.0]],
}

static var _scene_cache: Dictionary = {}
static var _palette_cache: Dictionary = {}
static var _missing: Dictionary = {}
## Diagnostic : chemins effectivement demandés pendant la partie → nombre de chargements
## (vérification de l'export sélectif).
static var requested_paths: Dictionary = {}

static func model_path(pack: String, model_name: String) -> String:
	if not PACKS.has(pack):
		return ""
	return ROOT + str(PACKS[pack]) + "/" + model_name + ".glb"

static func _scene(pack: String, model_name: String) -> PackedScene:
	var key := pack + "/" + model_name
	if _scene_cache.has(key):
		return _scene_cache[key] as PackedScene
	if _missing.has(key):
		return null
	var path := model_path(pack, model_name)
	if path == "":
		_missing[key] = true
		_scene_cache[key] = null
		return null
	requested_paths[path] = int(requested_paths.get(path, 0)) + 1
	if not ResourceLoader.exists(path):
		_missing[key] = true
		_scene_cache[key] = null
		return null
	var res = load(path)
	if not (res is PackedScene):
		_missing[key] = true
		_scene_cache[key] = null
		return null
	_scene_cache[key] = res
	return res as PackedScene

static func _palette_for(pack: String) -> Dictionary:
	match pack:
		"nature":
			return NATURE_PALETTE
		"furniture":
			return FURNITURE_PALETTE
	return {}

static func _remap_materials(root: Node, pack: String, palette: Dictionary) -> void:
	if palette.is_empty():
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			if mi.mesh != null:
				for s in mi.mesh.get_surface_count():
					var mat: Material = mi.get_active_material(s)
					if mat == null or not (mat is BaseMaterial3D):
						continue
					var mname := str(mat.resource_name)
					if not palette.has(mname):
						continue
					var key := pack + ":" + mname
					if not _palette_cache.has(key):
						var src := mat as BaseMaterial3D
						var nm := StandardMaterial3D.new()
						nm.resource_name = mname
						var col: Color = palette[mname]
						nm.albedo_color = col
						nm.roughness = clampf(src.roughness, 0.25, 1.0)
						nm.metallic = src.metallic
						nm.metallic_specular = src.metallic_specular
						if src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
							nm.transparency = src.transparency
						if mname == "lamp":
							nm.emission_enabled = true
							nm.emission = col
							nm.emission_energy_multiplier = 1.4
						_palette_cache[key] = nm
					mi.set_surface_override_material(s, _palette_cache[key])
		for child in node.get_children():
			stack.append(child)

static func _instantiate(pack: String, model_name: String, yaw_deg: float) -> Node3D:
	var scene := _scene(pack, model_name)
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	inst.rotation_degrees.y = yaw_deg
	_remap_materials(inst, pack, _palette_for(pack))
	return inst

static func _aabb_in_parent(root: Node3D) -> AABB:
	# Emprise des maillages dans le repère du parent de root (racine GLB incluse).
	var out := AABB()
	var has_box := false
	var stack: Array = [[root, root.transform]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node3D = item[0] as Node3D
		var xf: Transform3D = item[1] as Transform3D
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var box: AABB = xf * (node as MeshInstance3D).get_aabb()
			if has_box:
				out = out.merge(box)
			else:
				out = box
				has_box = true
		for child in node.get_children():
			if child is Node3D:
				stack.append([child, xf * (child as Node3D).transform])
	return out

## Instancie un GLB Kenney, l'oriente (lacet) puis l'agrandit uniformément pour tenir dans
## (max_w, max_d, max_h) — 0 = non borné — et le centre au sol (bas à y = 0).
## Méta "model_size" : dimensions finales (x, y, z) dans le repère du wrapper.
static func fitted(pack: String, model_name: String, max_w: float = 0.0, max_d: float = 0.0, max_h: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	var inst := _instantiate(pack, model_name, yaw_deg)
	if inst == null:
		return null
	var wrapper := Node3D.new()
	wrapper.name = "KenneyFitted"
	wrapper.add_child(inst)
	var bb := _aabb_in_parent(inst)
	if bb.size.y < 0.0001 or bb.size.x < 0.0001 or bb.size.z < 0.0001:
		wrapper.free()
		return null
	var sc := max_h / bb.size.y
	if max_w > 0.0:
		sc = minf(sc, max_w / bb.size.x)
	if max_d > 0.0:
		sc = minf(sc, max_d / bb.size.z)
	inst.scale = inst.scale * sc
	bb = _aabb_in_parent(inst)
	var center := bb.get_center()
	inst.position -= Vector3(center.x, bb.position.y, center.z)
	bb = _aabb_in_parent(inst)
	wrapper.set_meta("kenney_source", model_name)
	wrapper.set_meta("model_size", bb.size)
	return wrapper

## Variante à emprise imposée : étire le modèle sur X, Y, Z pour occuper exactement
## target_w × target_d × target_h (mètres), centré au sol ; yaw 90/270 échange largeur et profondeur.
static func boxed(pack: String, model_name: String, target_w: float, target_d: float, target_h: float, yaw_deg: float = 0.0) -> Node3D:
	var inst := _instantiate(pack, model_name, yaw_deg)
	if inst == null:
		return null
	var wrapper := Node3D.new()
	wrapper.name = "KenneyBoxed"
	wrapper.add_child(inst)
	var bb := _aabb_in_parent(inst)
	if bb.size.y < 0.0001 or bb.size.x < 0.0001 or bb.size.z < 0.0001:
		wrapper.free()
		return null
	var quarter := absf(fposmod(yaw_deg, 180.0) - 90.0) < 1.0
	var sx := (target_d if quarter else target_w) / bb.size.x
	var sz := (target_w if quarter else target_d) / bb.size.z
	var sy := target_h / bb.size.y
	inst.scale = Vector3(inst.scale.x * sx, inst.scale.y * sy, inst.scale.z * sz)
	bb = _aabb_in_parent(inst)
	var center := bb.get_center()
	inst.position -= Vector3(center.x, bb.position.y, center.z)
	bb = _aabb_in_parent(inst)
	wrapper.set_meta("kenney_source", model_name)
	wrapper.set_meta("model_size", bb.size)
	return wrapper

## Véhicule Kenney (Car Kit), longueur le long de +X (avant vers +X). kind : clé de VEHICLES.
## Méta "wheels" : liste [nœud de roue, rayon final] pour faire tourner les roues.
static func vehicle_model(kind: String, height_scale: float = 1.0, yaw_deg: float = 90.0) -> Node3D:
	if not VEHICLES.has(kind):
		return null
	var spec: Array = VEHICLES[kind]
	var wrapper := fitted("cars", str(spec[0]), 0.0, 0.0, float(spec[1]) * height_scale, yaw_deg)
	if wrapper == null:
		return null
	wrapper.set_meta("wheels", _collect_wheels(wrapper))
	return wrapper

static func _collect_wheels(wrapper: Node3D) -> Array:
	## Les GLB du Car Kit ont des nœuds de roue séparés ("wheel-front-left"…) centrés
	## sur l'essieu X local ; leur maillage est centré en y/z sur le moyeu.
	var out: Array = []
	var stack: Array = [wrapper]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var nname := str(mi.name)
			if mi.mesh != null and nname.begins_with("wheel") and (nname.ends_with("left") or nname.ends_with("right")):
				# Les 4 roues roulantes ("wheel-front-left"…) ; la roue de secours "wheel-back" reste fixe.
				var radius := mi.mesh.get_aabb().size.y * 0.5
				var s := 1.0
				var p: Node = mi
				while p != null and p != wrapper:
					if p is Node3D:
						s *= (p as Node3D).scale.y
					p = p.get_parent()
				out.append([mi, radius * s])
		for child in node.get_children():
			stack.append(child)
	return out

static func room_building_layout(room_id: String) -> Array:
	if ROOM_LAYOUTS.has(room_id):
		return ROOM_LAYOUTS[room_id] as Array
	return ROOM_LAYOUTS["default"] as Array
