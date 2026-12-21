class_name GridPlacementPreview
extends Node3D
## Affichage du fantôme de placement : maillage semi-transparent aligné sur la grille,
## dalles d'empreinte (et de marge de sécurité), couleur verte si valide, rouge sinon.
## Ce nœud ne décide de rien : il reçoit l'état calculé par le même validateur que le placement réel.

const COLOR_VALID := Color(0.24, 1.0, 0.45, 0.68)
const COLOR_INVALID := Color(1.0, 0.25, 0.22, 0.66)
const COLOR_TILE_VALID := Color(0.22, 0.88, 0.42, 0.48)
const COLOR_TILE_INVALID := Color(0.95, 0.24, 0.22, 0.44)
const COLOR_TILE_MARGIN := Color(1.0, 0.72, 0.20, 0.32)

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
var _ghost_mat: StandardMaterial3D
var _tile_mesh: BoxMesh
var _mat_valid: StandardMaterial3D
var _mat_invalid: StandardMaterial3D
var _mat_margin: StandardMaterial3D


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
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost_mat.albedo_color = COLOR_VALID
	_mat_valid = _tile_material(COLOR_TILE_VALID)
	_mat_invalid = _tile_material(COLOR_TILE_INVALID)
	_mat_margin = _tile_material(COLOR_TILE_MARGIN)
	_tile_mesh = BoxMesh.new()
	_tile_mesh.size = Vector3(0.92, 0.03, 0.92)


func _tile_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	return mat


func show_for(data: BuildingData, rotation_deg: int, anchor: Vector2i, result: Dictionary) -> void:
	## Met à jour le fantôme et son empreinte. Reconstruit le maillage seulement si le modèle
	## ou la rotation change ; sinon seule la position et la couleur sont mises à jour.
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
	_ghost_mat.albedo_color = COLOR_VALID if _valid else COLOR_INVALID
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.position = Vector3(center.x, floor_y, center.z)
		_ghost.visible = true
	_rebuild_tiles(data, normalized, anchor, floor_y)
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


func _rebuild_tiles(data: BuildingData, rotation_deg: int, anchor: Vector2i, floor_y: float) -> void:
	if _tiles_root == null:
		return
	for ch in _tiles_root.get_children():
		_tiles_root.remove_child(ch)
		ch.queue_free()
	if not _active or grid == null:
		return
	var base := data.footprint_rect(anchor, rotation_deg)
	var expanded := data.expanded_rect(anchor, rotation_deg, grid.cell_size)
	var base_mat := _mat_valid if _valid else _mat_invalid
	for z in range(expanded.position.y, expanded.end.y):
		for x in range(expanded.position.x, expanded.end.x):
			var coord := Vector2i(x, z)
			if grid.get_cell(coord) == null:
				continue
			var is_base := base.has_point(coord)
			var mat := base_mat if is_base else (_mat_margin if _valid else _mat_invalid)
			var mi := MeshInstance3D.new()
			mi.name = "Tile_%d_%d" % [x, z]
			mi.mesh = _tile_mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var center := grid.cell_to_world_center(coord)
			mi.position = Vector3(center.x, floor_y + 0.045, center.z)
			mi.scale = Vector3(grid.cell_size, 1.0, grid.cell_size)
			_tiles_root.add_child(mi)


func clear() -> void:
	_active = false
	_valid = false
	_data = null
	_result = {}
	visible = false
	if _ghost != null:
		if is_instance_valid(_ghost):
			_ghost.queue_free()
		_ghost = null
	if _tiles_root != null:
		for ch in _tiles_root.get_children():
			_tiles_root.remove_child(ch)
			ch.queue_free()


func is_active() -> bool:
	return _active


func is_showing_valid() -> bool:
	return _active and _valid


func get_last_result() -> Dictionary:
	return _result


func get_ghost_node() -> Node3D:
	return _ghost


func get_ghost_color() -> Color:
	return _ghost_mat.albedo_color if _ghost_mat != null else Color.WHITE


func get_tile_count() -> int:
	return _tiles_root.get_child_count() if _tiles_root != null else 0


func get_preview_rotation() -> int:
	return _rotation


func get_anchor() -> Vector2i:
	return _anchor


func get_data() -> BuildingData:
	return _data
