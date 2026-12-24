class_name GridPlacementPreview
extends Node3D
## Affichage du fantôme de placement : maillage semi-transparent aligné sur la grille,
## dalles d'empreinte (et de marge de sécurité), cellules d'accès (bleu) et couleur
## verte si valide, rouge sinon. Ce nœud ne décide de rien : il reçoit l'état calculé
## par le même validateur que le placement réel.
## Performance : le fantôme et le pool de dalles ne sont reconstruits que si le modèle,
## la rotation ou la taille de grille changent ; un déplacement de cellule réutilise
## les mêmes nœuds et ne met à jour que leur position et leur matériau.

const COLOR_VALID := Color(0.24, 1.0, 0.45, 0.68)
const COLOR_INVALID := Color(1.0, 0.25, 0.22, 0.66)
const COLOR_TILE_VALID := Color(0.22, 0.88, 0.42, 0.48)
const COLOR_TILE_INVALID := Color(0.95, 0.24, 0.22, 0.44)
const COLOR_TILE_MARGIN := Color(1.0, 0.72, 0.20, 0.32)
const COLOR_ACCESS_VALID := Color(0.30, 0.72, 1.0, 0.62)
const COLOR_ACCESS_INVALID := Color(1.0, 0.38, 0.22, 0.62)
const GHOST_SHADER_PATH := "res://shaders/placement_ghost.gdshader"
const GHOST_SHADER := preload("res://shaders/placement_ghost.gdshader")
const ARROW_Y_LIFT := 0.085

var grid: GridManager
var _visual_factory: Callable
var _active: bool = false
var _valid: bool = false
var _data: BuildingData
var _rotation: int = 0
var _anchor: Vector2i = Vector2i.ZERO
var _result: Dictionary = {}
var _ghost: Node3D
var _tiles_root: Node3D
var _ghost_mat: Material
var _ghost_color: Color = COLOR_VALID
var _arrow: Node3D
var _arrow_mat: StandardMaterial3D
var _tile_mesh: BoxMesh
var _mat_valid: StandardMaterial3D
var _mat_invalid: StandardMaterial3D
var _mat_margin: StandardMaterial3D
var _mat_access: StandardMaterial3D
var _mat_access_invalid: StandardMaterial3D
var _tile_layout_key: String = ""
var _tile_specs: Array[Dictionary] = []
var _tile_nodes: Array[MeshInstance3D] = []
var _tile_build_count: int = 0
var _access_tile_count: int = 0


func _init() -> void:
	name = "PlacementPreview"
	top_level = true
	visible = false


func setup(p_grid: GridManager, p_visual_factory: Callable) -> void:
	grid = p_grid
	_visual_factory = p_visual_factory
	if _tiles_root == null:
		_tiles_root = Node3D.new()
		_tiles_root.name = "FootprintTiles"
		add_child(_tiles_root)
	_ghost_mat = _make_ghost_material()
	_set_ghost_style(COLOR_VALID)
	_build_orientation_arrow()
	_mat_valid = _tile_material(COLOR_TILE_VALID)
	_mat_invalid = _tile_material(COLOR_TILE_INVALID)
	_mat_margin = _tile_material(COLOR_TILE_MARGIN)
	_mat_access = _tile_material(COLOR_ACCESS_VALID)
	_mat_access_invalid = _tile_material(COLOR_ACCESS_INVALID)
	_tile_mesh = BoxMesh.new()
	_tile_mesh.size = Vector3(0.92, 0.03, 0.92)


func _make_ghost_material() -> Material:
	# Shader dédié (teinte + contour Fresnel) préchargé ; repli StandardMaterial s'il manque.
	var shader := GHOST_SHADER as Shader
	if shader != null:
		var sm := ShaderMaterial.new()
		sm.shader = shader
		sm.render_priority = 1
		return sm
	var fallback := StandardMaterial3D.new()
	fallback.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fallback.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fallback.cull_mode = BaseMaterial3D.CULL_DISABLED
	fallback.albedo_color = COLOR_VALID
	return fallback


func _set_ghost_style(color: Color) -> void:
	_ghost_color = color
	if _ghost_mat is ShaderMaterial:
		var sm := _ghost_mat as ShaderMaterial
		# Base translucide douce + contour plus affirmé, même teinte pour rester lisible.
		sm.set_shader_parameter("base_color", Color(color.r, color.g, color.b, 0.34))
		sm.set_shader_parameter("outline_color", Color(color.r, color.g, color.b, 0.95))
	elif _ghost_mat is StandardMaterial3D:
		(_ghost_mat as StandardMaterial3D).albedo_color = color
	if _arrow_mat != null:
		_arrow_mat.albedo_color = Color(color.r, color.g, color.b, 0.90)


func _build_orientation_arrow() -> void:
	# Flèche d'orientation au sol, devant l'empreinte, alignée sur la rotation du modèle.
	if _arrow != null and is_instance_valid(_arrow):
		_arrow.queue_free()
	_arrow = Node3D.new()
	_arrow.name = "OrientationArrow"
	_arrow.visible = false
	add_child(_arrow)
	_arrow_mat = StandardMaterial3D.new()
	_arrow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_arrow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_arrow_mat.disable_receive_shadows = true
	_arrow_mat.albedo_color = Color(COLOR_VALID.r, COLOR_VALID.g, COLOR_VALID.b, 0.90)
	# Pointe de chevron (deux barres) + hampe, orientée vers -Z local (avant du modèle).
	# Passe par PropFactory : maillages primitifs mutualisés et matériau partagé.
	var arrow_color := Color(COLOR_VALID.r, COLOR_VALID.g, COLOR_VALID.b, 0.90)
	var shaft := PropFactory.box(_arrow, Vector3(0.10, 0.024, 0.34), Vector3(0.0, 0.0, 0.06), arrow_color, Vector3.ZERO, _arrow_mat, "Shaft")
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.0, 1.0]:
		var arm := PropFactory.box(_arrow, Vector3(0.34, 0.024, 0.085), Vector3(side * 0.115, 0.0, -0.235), arrow_color, Vector3(0.0, side * 40.0, 0.0), _arrow_mat, "ArmLeft" if side < 0.0 else "ArmRight")
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _tile_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	return mat


func show_for(data: BuildingData, rotation_deg: int, anchor: Vector2i, result: Dictionary) -> void:
	## Met à jour le fantôme et ses dalles. Reconstruit le modèle et le pool de dalles
	## seulement si le modèle, la rotation ou la grille changent ; un simple changement
	## de cellule réutilise les nœuds existants (mise à jour des cellules concernées).
	if data == null or grid == null:
		clear()
		return
	var normalized := posmod(rotation_deg, 360)
	var rebuild := (not _active) or _data != data or _rotation != normalized or _ghost == null
	_active = true
	_data = data
	_rotation = normalized
	_anchor = anchor
	_result = result.duplicate(true)
	_valid = bool(result.get("valid", false))
	if rebuild:
		_rebuild_ghost(data, normalized)
	var footprint := data.footprint_cells(normalized)
	var rect := Rect2i(anchor, footprint)
	var center := grid.rect_to_world_center(rect)
	var floor_y := 0.0
	var anchor_cell := grid.get_cell(anchor)
	if anchor_cell != null:
		floor_y = anchor_cell.floor_y
	_set_ghost_style(COLOR_VALID if _valid else COLOR_INVALID)
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.position = Vector3(center.x, floor_y, center.z)
		_ghost.visible = true
	if _arrow != null and is_instance_valid(_arrow):
		var yaw := Basis(Vector3.UP, deg_to_rad(float(normalized)))
		var forward: Vector3 = yaw * Vector3(0.0, 0.0, -1.0)
		var base_fp := data.footprint_cells(0)
		var half_depth := float(base_fp.y) * grid.cell_size * 0.5
		_arrow.position = Vector3(center.x, floor_y + ARROW_Y_LIFT, center.z) + forward * (half_depth + 0.42)
		_arrow.rotation_degrees = Vector3(0.0, float(normalized), 0.0)
		_arrow.visible = true
	_update_tiles(data, normalized, anchor, floor_y)
	visible = true


func _rebuild_ghost(data: BuildingData, rotation_deg: int) -> void:
	if _ghost != null:
		if is_instance_valid(_ghost):
			_ghost.queue_free()
		_ghost = null
	if not _visual_factory.is_valid():
		return
	var built = _visual_factory.call(data, rotation_deg, data.footprint_cells(rotation_deg))
	if not (built is Node3D):
		return
	_ghost = built as Node3D
	_ghost.name = "GhostModel"
	add_child(_ghost)
	const OFF_SHADOW := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for node in _ghost.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.material_override = _ghost_mat
		mi.cast_shadow = OFF_SHADOW
	if _ghost is MeshInstance3D:
		var root_mi := _ghost as MeshInstance3D
		root_mi.material_override = _ghost_mat
		root_mi.cast_shadow = OFF_SHADOW


func _update_tiles(data: BuildingData, rotation_deg: int, anchor: Vector2i, floor_y: float) -> void:
	if _tiles_root == null or grid == null:
		return
	# Clé de structure : modèle, rotation, configuration des cellules d'accès et grille.
	var signature := "%s|%d|%.3f|%d|%d|%d|%d" % [
		data.id, rotation_deg, grid.cell_size, grid.cols, grid.rows,
		data.width_cells, data.length_cells,
	]
	for ac in data.access_cells_for(Vector2i.ZERO, rotation_deg):
		signature += "|a%d,%d" % [ac.x, ac.y]
	if signature != _tile_layout_key:
		_build_tile_layout(data, rotation_deg, signature)
	if _tile_nodes.size() != _tile_specs.size():
		return
	for i in _tile_specs.size():
		var spec: Dictionary = _tile_specs[i]
		var mi: MeshInstance3D = _tile_nodes[i]
		var coord: Vector2i = anchor + (spec.offset as Vector2i)
		if grid.get_cell(coord) == null:
			mi.visible = false
			continue
		mi.visible = true
		var kind := str(spec.kind)
		var mat := _mat_valid
		if kind == "margin":
			mat = _mat_margin if _valid else _mat_invalid
		elif kind == "access":
			mat = _mat_access if _valid else _mat_access_invalid
		elif not _valid:
			mat = _mat_invalid
		mi.material_override = mat
		var center := grid.cell_to_world_center(coord)
		mi.position = Vector3(center.x, floor_y + 0.045, center.z)
		mi.scale = Vector3(grid.cell_size, 1.0, grid.cell_size)


func _build_tile_layout(data: BuildingData, rotation_deg: int, signature: String) -> void:
	_tile_layout_key = signature
	_tile_specs.clear()
	if _tiles_root == null or grid == null:
		return
	for ch in _tiles_root.get_children():
		_tiles_root.remove_child(ch)
		ch.queue_free()
	_tile_nodes.clear()
	_access_tile_count = 0
	var base := data.footprint_rect(Vector2i.ZERO, rotation_deg)
	var expanded := data.expanded_rect(Vector2i.ZERO, rotation_deg, grid.cell_size)
	var access_coords := data.access_cells_for(Vector2i.ZERO, rotation_deg)
	var access_set: Dictionary = {}
	for c in access_coords:
		access_set[c] = true
	var added: Dictionary = {}
	for z in range(expanded.position.y, expanded.end.y):
		for x in range(expanded.position.x, expanded.end.x):
			var coord := Vector2i(x, z)
			if access_set.has(coord):
				continue
			var is_base := base.has_point(coord)
			_tile_specs.append({"offset": coord, "kind": "footprint" if is_base else "margin"})
			added[coord] = true
	for c in access_coords:
		if added.has(c):
			continue
		_tile_specs.append({"offset": c, "kind": "access"})
		added[c] = true
		_access_tile_count += 1
	for spec in _tile_specs:
		var mi := MeshInstance3D.new()
		var coord2: Vector2i = spec.offset
		mi.name = "Tile_%s_%d_%d" % [str(spec.kind), coord2.x, coord2.y]
		mi.mesh = _tile_mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tiles_root.add_child(mi)
		_tile_nodes.append(mi)
	_tile_build_count += 1


func clear() -> void:
	_active = false
	_valid = false
	_data = null
	_result = {}
	visible = false
	_tile_layout_key = ""
	_tile_specs.clear()
	_tile_nodes.clear()
	_access_tile_count = 0
	if _ghost != null:
		if is_instance_valid(_ghost):
			_ghost.queue_free()
		_ghost = null
	if _arrow != null and is_instance_valid(_arrow):
		_arrow.visible = false
	if _tiles_root != null:
		for ch in _tiles_root.get_children():
			_tiles_root.remove_child(ch)
			ch.queue_free()


func is_active() -> bool:
	return _active


func is_showing_valid() -> bool:
	return _active and _valid


func get_ghost_node() -> Node3D:
	return _ghost


func get_ghost_color() -> Color:
	return _ghost_color if _ghost_mat != null else Color.WHITE


func get_tile_count() -> int:
	return _tiles_root.get_child_count() if _tiles_root != null else 0


func get_access_tile_count() -> int:
	return _access_tile_count


func get_tile_build_count() -> int:
	## Nombre cumulé de constructions du pool de dalles (doit rester stable lors d'un
	## simple déplacement de cellule ; il augmente au changement de rotation/modèle).
	return _tile_build_count


func get_preview_rotation() -> int:
	return _rotation
