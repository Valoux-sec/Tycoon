class_name GridDebugOverlay
extends Node3D
## Overlay de debug de la GRILLE LOGIQUE : dessine par-dessus la scène les cases de
## GridManager (bordures, remplissages d'état, limite extérieure) à partir de ses
## seules données `cell_size`, `origin`, `cols`, `rows` et de l'état des cellules.
## Ne lit jamais le décor, les maillages, les tuiles ou les textures du sol.
## Le quadrillage de base est un quad unique rendu par shaders/build_grid.gdshader ;
## les remplissages et les bordures d'état restent un ArrayMesh au-dessus.
## Masqué par défaut ; activable uniquement par F9 (aucune option dans le menu SYSTÈME).

const COLOR_LOCKED := Color(0.48, 0.62, 0.86, 0.30)
const COLOR_OBSTACLE := Color(1.0, 0.56, 0.12, 0.95)
const COLOR_FORBIDDEN := Color(1.0, 0.28, 0.28, 0.85)
const COLOR_OCCUPIED := Color(0.35, 1.0, 0.62, 0.95)
const COLOR_ACCESS := Color(0.95, 0.55, 1.0, 0.95)
const COLOR_BOUNDARY := Color(1.0, 0.90, 0.55, 0.95)
const FILL_LOCKED := Color(0.35, 0.55, 0.85, 0.05)
const FILL_OBSTACLE := Color(1.0, 0.55, 0.12, 0.38)
const FILL_FORBIDDEN := Color(1.0, 0.25, 0.25, 0.28)
const FILL_OCCUPIED := Color(0.25, 0.95, 0.55, 0.28)
const FILL_ACCESS := Color(0.85, 0.40, 1.0, 0.28)
const LINE_WIDTH_RATIO := 0.055
const MIN_LINE_WIDTH := 0.02
const MAX_LINE_WIDTH := 0.16
const FLOOR_LIFT := 0.006
const BASE_LIFT := 0.002
const GRID_SHADER := preload("res://shaders/build_grid.gdshader")

var drawn_cell_count: int = 0
var drawn_occupied_cells: int = 0
var drawn_obstacle_cells: int = 0
var drawn_locked_cells: int = 0
var drawn_forbidden_cells: int = 0
var drawn_free_cells: int = 0
var drawn_access_cells: int = 0
var drawn_line_segments: int = 0
var drawn_fill_quads: int = 0
var drawn_origin: Vector2 = Vector2.ZERO
var drawn_cell_size: float = 0.0
var drawn_cols: int = 0
var drawn_rows: int = 0
var drawn_y_min: float = 0.0
var drawn_y_max: float = 0.0

var _mesh_instance: MeshInstance3D
var _base_plane: MeshInstance3D
var _base_mesh: PlaneMesh
var _base_material: ShaderMaterial
var _fill_material: StandardMaterial3D
var _line_material: StandardMaterial3D
var _fill_verts := PackedVector3Array()
var _fill_cols := PackedColorArray()
var _line_verts := PackedVector3Array()
var _line_cols := PackedColorArray()


func _init() -> void:
	visible = false


func set_shown(shown: bool) -> void:
	visible = shown


func is_shown() -> bool:
	return visible


func toggle_shown() -> bool:
	visible = not visible
	return visible


func rebuild(grid: GridManager) -> void:
	_ensure_base_plane()
	_ensure_mesh_instance()
	_reset_geometry()
	if grid == null or grid.cols <= 0 or grid.rows <= 0 or grid.cells.is_empty():
		_mesh_instance.mesh = null
		_base_plane.visible = false
		return
	drawn_origin = grid.origin
	drawn_cell_size = grid.cell_size
	drawn_cols = grid.cols
	drawn_rows = grid.rows
	var cs := grid.cell_size
	var line_w := clampf(cs * LINE_WIDTH_RATIO, MIN_LINE_WIDTH, MAX_LINE_WIDTH)
	var outer_w := line_w * 2.0
	var first_y := true
	var state_line: Dictionary = {}
	for z in grid.rows:
		for x in grid.cols:
			var coord := Vector2i(x, z)
			var cell := grid.get_cell(coord)
			if cell == null:
				continue
			drawn_cell_count += 1
			if first_y:
				drawn_y_min = cell.floor_y
				drawn_y_max = cell.floor_y
				first_y = false
			else:
				drawn_y_min = minf(drawn_y_min, cell.floor_y)
				drawn_y_max = maxf(drawn_y_max, cell.floor_y)
			var x0 := grid.origin.x + float(x) * cs
			var x1 := x0 + cs
			var z0 := grid.origin.y + float(z) * cs
			var z1 := z0 + cs
			var y := cell.floor_y + FLOOR_LIFT
			var line_col := Color(0, 0, 0, 0)
			var fill_col := Color(0, 0, 0, 0)
			var has_fill := false
			if cell.state == GridManager.STATE_OCCUPIED:
				drawn_occupied_cells += 1
				line_col = COLOR_OCCUPIED
				fill_col = FILL_OCCUPIED
				has_fill = true
			elif cell.state == GridManager.STATE_RESERVED:
				if cell.occupant_kind == GridManager.KIND_OBSTACLE:
					drawn_obstacle_cells += 1
					line_col = COLOR_OBSTACLE
					fill_col = FILL_OBSTACLE
					has_fill = true
				elif cell.occupant_kind == GridManager.KIND_FORBIDDEN:
					drawn_forbidden_cells += 1
					line_col = COLOR_FORBIDDEN
					fill_col = FILL_FORBIDDEN
					has_fill = true
				else:
					drawn_locked_cells += 1
					line_col = COLOR_LOCKED
					fill_col = FILL_LOCKED
					has_fill = true
			else:
				drawn_free_cells += 1
				if grid.get_access_claims().has(coord):
					drawn_access_cells += 1
					line_col = COLOR_ACCESS
					fill_col = FILL_ACCESS
					has_fill = true
			if has_fill:
				_add_fill_quad(x0, z0, x1, z1, y, fill_col)
				state_line[coord] = line_col
			# Une seule émission par arête : la limite extérieure est dorée, une case avec
			# état colore son bord gauche et son bord haut, sinon l'arête reprend la couleur
			# de la case à état voisine (gauche ou haut, déjà traitée). Les cases libres sans
			# voisin à état laissent le quadrillage de base au shader build_grid.
			if x == 0:
				_add_bar(Vector2(x0, z0), Vector2(x0, z1), y, outer_w, COLOR_BOUNDARY)
			elif has_fill:
				_add_bar(Vector2(x0, z0), Vector2(x0, z1), y, line_w, line_col)
			else:
				var left_col: Color = state_line.get(Vector2i(x - 1, z), Color(0, 0, 0, 0))
				if left_col.a > 0.0:
					_add_bar(Vector2(x0, z0), Vector2(x0, z1), y, line_w, left_col)
			if z == 0:
				_add_bar(Vector2(x0, z0), Vector2(x1, z0), y, outer_w, COLOR_BOUNDARY)
			elif has_fill:
				_add_bar(Vector2(x0, z0), Vector2(x1, z0), y, line_w, line_col)
			else:
				var top_col: Color = state_line.get(Vector2i(x, z - 1), Color(0, 0, 0, 0))
				if top_col.a > 0.0:
					_add_bar(Vector2(x0, z0), Vector2(x1, z0), y, line_w, top_col)
			if x == grid.cols - 1:
				_add_bar(Vector2(x1, z0), Vector2(x1, z1), y, outer_w, COLOR_BOUNDARY)
			if z == grid.rows - 1:
				_add_bar(Vector2(x0, z1), Vector2(x1, z1), y, outer_w, COLOR_BOUNDARY)
	_configure_base_plane(grid)
	_apply_mesh()


func get_config_snapshot() -> Dictionary:
	return {
		"cell_size": drawn_cell_size,
		"origin": drawn_origin,
		"cols": drawn_cols,
		"rows": drawn_rows,
		"bounds": get_bounds_world(),
		"cells": drawn_cell_count,
		"occupied_cells": drawn_occupied_cells,
		"obstacle_cells": drawn_obstacle_cells,
		"locked_cells": drawn_locked_cells,
		"forbidden_cells": drawn_forbidden_cells,
		"free_cells": drawn_free_cells,
		"access_cells": drawn_access_cells,
		"line_segments": drawn_line_segments,
		"fill_quads": drawn_fill_quads,
		"y_min": drawn_y_min,
		"y_max": drawn_y_max,
	}


func get_bounds_world() -> Rect2:
	return Rect2(drawn_origin, Vector2(float(drawn_cols), float(drawn_rows)) * drawn_cell_size)


func get_mesh_instance() -> MeshInstance3D:
	return _mesh_instance


func get_base_plane() -> MeshInstance3D:
	return _base_plane


func _ensure_base_plane() -> void:
	if _base_plane != null and is_instance_valid(_base_plane):
		return
	_base_plane = MeshInstance3D.new()
	_base_plane.name = "GridBasePlane"
	_base_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_base_plane.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_base_mesh = PlaneMesh.new()
	_base_mesh.orientation = PlaneMesh.FACE_Y
	_base_material = ShaderMaterial.new()
	_base_material.shader = GRID_SHADER
	_base_material.render_priority = -1
	_base_plane.material_override = _base_material
	_base_plane.mesh = _base_mesh
	_base_plane.visible = false
	add_child(_base_plane)


func _configure_base_plane(grid: GridManager) -> void:
	if _base_plane == null or _base_material == null or _base_mesh == null:
		return
	var cs := grid.cell_size
	_base_mesh.size = Vector2(float(grid.cols) * cs, float(grid.rows) * cs)
	_base_plane.position = Vector3(
		grid.origin.x + float(grid.cols) * cs * 0.5,
		drawn_y_min + BASE_LIFT,
		grid.origin.y + float(grid.rows) * cs * 0.5
	)
	_base_material.set_shader_parameter("cells", Vector2(float(grid.cols), float(grid.rows)))
	_base_plane.visible = true


func _ensure_mesh_instance() -> void:
	if _mesh_instance != null and is_instance_valid(_mesh_instance):
		return
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "LogicalGridMesh"
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_instance.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_mesh_instance)


func _reset_geometry() -> void:
	drawn_cell_count = 0
	drawn_occupied_cells = 0
	drawn_obstacle_cells = 0
	drawn_locked_cells = 0
	drawn_forbidden_cells = 0
	drawn_free_cells = 0
	drawn_access_cells = 0
	drawn_line_segments = 0
	drawn_fill_quads = 0
	drawn_origin = Vector2.ZERO
	drawn_cell_size = 0.0
	drawn_cols = 0
	drawn_rows = 0
	drawn_y_min = 0.0
	drawn_y_max = 0.0
	_fill_verts = PackedVector3Array()
	_fill_cols = PackedColorArray()
	_line_verts = PackedVector3Array()
	_line_cols = PackedColorArray()


func _add_fill_quad(x0: float, z0: float, x1: float, z1: float, y: float, color: Color) -> void:
	var p0 := Vector3(x0, y, z0)
	var p1 := Vector3(x1, y, z0)
	var p2 := Vector3(x1, y, z1)
	var p3 := Vector3(x0, y, z1)
	for v in [p0, p1, p2, p0, p2, p3]:
		_fill_verts.append(v)
		_fill_cols.append(color)
	drawn_fill_quads += 1


func _add_bar(a: Vector2, b: Vector2, y: float, width: float, color: Color) -> void:
	var d := b - a
	if d.length() < 0.0001:
		return
	var n := Vector2(-d.y, d.x).normalized() * width * 0.5
	var p0 := a - n
	var p1 := b - n
	var p2 := b + n
	var p3 := a + n
	var v0 := Vector3(p0.x, y, p0.y)
	var v1 := Vector3(p1.x, y, p1.y)
	var v2 := Vector3(p2.x, y, p2.y)
	var v3 := Vector3(p3.x, y, p3.y)
	for v in [v0, v1, v2, v0, v2, v3]:
		_line_verts.append(v)
		_line_cols.append(color)
	drawn_line_segments += 1


func _apply_mesh() -> void:
	var mesh := ArrayMesh.new()
	_add_surface(mesh, _fill_verts, _fill_cols, _get_fill_material())
	_add_surface(mesh, _line_verts, _line_cols, _get_line_material())
	if mesh.get_surface_count() == 0:
		_mesh_instance.mesh = null
		return
	_mesh_instance.mesh = mesh


func _add_surface(mesh: ArrayMesh, verts: PackedVector3Array, cols: PackedColorArray, mat: Material) -> void:
	if verts.is_empty():
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, mat)


func _make_material(priority: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.disable_receive_shadows = true
	mat.disable_ambient_light = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = priority
	return mat


func _get_fill_material() -> StandardMaterial3D:
	if _fill_material == null:
		_fill_material = _make_material(0)
	return _fill_material


func _get_line_material() -> StandardMaterial3D:
	if _line_material == null:
		_line_material = _make_material(2)
	return _line_material
