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
	wrapper.set_meta("sculpta_source", model_name)
	wrapper.set_meta("model_size", bb.size)
	return wrapper
