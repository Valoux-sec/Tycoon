class_name SculptaAssetLibrary
extends RefCounted
## Bibliothèque des modèles 3D générés avec Sculta (Sculta-Pipe ; sources dans sculpta/).
## Les GLB exportés vivent dans res://assets/sculpta/ ; en cas de fichier absent ou
## illisible, les fonctions renvoient null : l'appelant garde son repli procédural.

const ROOT := "res://assets/sculpta/"

static var _scene_cache: Dictionary = {}
static var _missing: Dictionary = {}
## Diagnostic : modèles effectivement demandés pendant la partie (contrôle de l'export).
static var requested_paths: Dictionary = {}

static func model_path(model_name: String) -> String:
	return ROOT + model_name + ".glb"

static func _scene(model_name: String) -> PackedScene:
	if _scene_cache.has(model_name):
		return _scene_cache[model_name] as PackedScene
	if _missing.has(model_name):
		return null
	var path := model_path(model_name)
	requested_paths[path] = int(requested_paths.get(path, 0)) + 1
	if not ResourceLoader.exists(path):
		_missing[model_name] = true
		_scene_cache[model_name] = null
		return null
	var res := load(path)
	if not (res is PackedScene):
		_missing[model_name] = true
		_scene_cache[model_name] = null
		return null
	_scene_cache[model_name] = res
	return res as PackedScene

## Instancie un GLB Sculta, l'oriente (lacet) puis l'agrandit uniformément pour tenir dans
## (max_w, max_d, max_h) — 0 = non borné — et le centre au sol (bas à y = 0).
## Méta "model_size" : dimensions finales (x, y, z) dans le repère du wrapper.
static func fitted(model_name: String, max_w: float = 0.0, max_d: float = 0.0, max_h: float = 1.0, yaw_deg: float = 0.0) -> Node3D:
	var scene := _scene(model_name)
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	inst.rotation_degrees.y = yaw_deg
	var wrapper := Node3D.new()
	wrapper.name = "SculptaFitted"
	wrapper.add_child(inst)
	if not GlbFit.fit_grounded(inst, max_w, max_d, max_h):
		wrapper.free()
		return null
	wrapper.set_meta("sculpta_source", model_name)
	wrapper.set_meta("model_size", GlbFit.aabb_in_parent(inst).size)
	return wrapper

## Instancie un GLB Sculta tel quel, sans echelle ni recentrage. Pour les couches de carte
## (map_ground, map_shop...) deja exprimees dans le repere du monde ou de la parcelle.
static func raw(model_name: String) -> Node3D:
	var scene := _scene(model_name)
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	inst.set_meta("sculpta_source", model_name)
	return inst

## Recolore les materiaux du GLB dont le nom figure dans palette :
##   "nom": Color -> albedo seul (metallic/roughness du modele conserves)
##   "nom": {"color": Color, "metallic": f, "roughness": f, "emission": Color, "emission_energy": f}
##   "nom": Material -> materiau impose
## Renvoie le nombre de surfaces recolorees.
static func apply_palette(root: Node3D, palette: Dictionary) -> int:
	if root == null:
		return 0
	var made: Dictionary = {}
	var seen: Dictionary = {}
	var applied := 0
	var stack: Array = [root]
	while not stack.is_empty():
		var node := stack.pop_back() as Node
		for child in node.get_children():
			stack.append(child)
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(si)
			if src == null:
				continue
			var mname := str(src.resource_name)
			if not palette.has(mname):
				continue
			seen[mname] = true
			if not made.has(mname):
				var spec: Variant = palette[mname]
				var mat: Material = null
				if spec is Material:
					mat = spec as Material
				elif src is StandardMaterial3D:
					var nm := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					nm.resource_name = mname + "_palette"
					if spec is Color:
						nm.albedo_color = spec as Color
					elif spec is Dictionary:
						var d: Dictionary = spec as Dictionary
						if d.has("color"):
							nm.albedo_color = d["color"] as Color
						if d.has("metallic"):
							nm.metallic = float(d["metallic"])
						if d.has("roughness"):
							nm.roughness = float(d["roughness"])
						if d.has("emission"):
							nm.emission_enabled = true
							nm.emission = d["emission"] as Color
						if d.has("emission_energy"):
							nm.emission_energy_multiplier = float(d["emission_energy"])
					mat = nm
				if mat != null:
					made[mname] = mat
			if made.has(mname):
				mi.set_surface_override_material(si, made[mname] as Material)
				applied += 1
	# Une cle sans materiau correspondant signale un .sculta renomme : on alerte au lieu d'echouer en silence.
	for key in palette.keys():
		if not seen.has(str(key)):
			push_warning("SculptaAssetLibrary.apply_palette : materiau '%s' introuvable dans %s" % [str(key), str(root.name)])
	return applied
