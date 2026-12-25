extends Node3D
## Socle partagé du monde 3D : constantes, état de la scène et primitives de
## construction (placement de modèles, sols, mobilier de base).

signal room_clicked(room_id: String)

const KN := preload("res://scripts/kenney_asset_library.gd")
const SC := preload("res://scripts/sculpta_asset_library.gd")
## Configuration propre de la grille logique (cell_size, grid_origin), indépendante du sol.
const GRID_CONFIG: GridConfig = preload("res://data/grid/grid_config.tres")
const SELECTION_SHADER := preload("res://shaders/selection_outline.gdshader")
const MODULE_GHOST_SHADER := preload("res://shaders/placement_ghost.gdshader")
## Demi-largeur (m) de l'ouverture logique de façade devant la porte d'entrée.
const GRID_ENTRANCE_OPENING_HALF_M := 3.0

## Vue isométrique stricte de tycoon : projection orthographique, lacet 45°,
## plongée 35,264° (angle isométrique classique, comme Lumber Inc).
const ISO_OFFSET := Vector3(1.0, 1.0, -1.0)
const ISO_CAM_DISTANCE := 44.0
const ISO_VIEW_HEIGHT := 21.0
## Format vertical : la hauteur orthographique est élargie pour garder une largeur
## de scène utile sur un écran portrait (sinon la pièce de 14 m est coupée).
const PORTRAIT_CAMERA_FIT := 1.52
const PORTRAIT_ROOM_ZOOM_MAIN := 1.0
const PORTRAIT_ROOM_ZOOM_OTHER := 0.96
const CAM_HOME_TARGET := Vector3(0.25, 0.9, -0.25)
const CAM_ZOOM_MIN := 0.10
const CAM_ZOOM_MAX := 1.8
const CAM_BOUNDS_MIN := Vector3(-44.0, 0.0, -24.0)
const CAM_BOUNDS_MAX := Vector3(39.0, 3.5, 38.0)

const COL_WALL := Color(0.68, 0.76, 0.84)
const COL_WALL_DARK := Color(0.40, 0.48, 0.58)
const COL_TRIM := Color(0.92, 0.96, 0.99)
const COL_ACCENT := Color(0.20, 0.69, 0.90)
const COL_GOLD := Color(1.0, 0.78, 0.34)
const COL_CYAN := Color(0.35, 0.78, 0.98)
const COL_GREEN := Color(0.38, 0.90, 0.62)
const COL_DARK_METAL := Color(0.18, 0.21, 0.26)
const COL_NAVY := Color(0.07, 0.11, 0.19)
const COL_ORANGE := Color(0.98, 0.58, 0.16)

## Durée des fondus d'ambiance (assez courte pour que les attentes de capture ≥ 0,7 s
## montrent toujours l'état final).
const TIME_TRANSITION_DURATION := 0.6
## Bande occupée par la barre supérieure du HUD (hauteur réservée au cadrage des pièces).
const TOP_BAR_INSET_PX := 94.0
## Emprise du socle extérieur (mêmes dimensions que MapBoard dans world_shell.gd).
const MAP_BOUNDS_RECT := Rect2(-48.5, -26.0, 92.0, 64.0)
## Déplacements des personnages : rayon, distance minimale et emprise du comptoir.
const ACTOR_RADIUS := 0.24
const ACTOR_MIN_DIST := 0.44
## Pas maximal par sous-étape : empêche de sauter un mur ou un meuble à grande vitesse.
const ACTOR_MAX_STEP := 0.18
const ACTOR_COUNTER_RECT := Rect2(-1.64, -2.72, 3.28, 0.70)
## Navigation : grille de pas (m) et emprise couverte (8 pièces intérieures + extérieur sud).
const ACTOR_NAV_CELL := 0.25
const ACTOR_NAV_BOUNDS := Rect2(-9.0, -10.75, 32.0, 39.75)
## Pièces intérieures : demi-emprise 14 × 8 m ; la collision commence sur la face interne
## visible des murs (coque Sculta room_shell : ±6,80 / ±3,80) et fait 0,40 m entre deux
## pièces voisines (double paroi visuelle).
const ACTOR_ROOM_HALF := Vector2(7.0, 4.0)
const ACTOR_INTERIOR_HALF := Vector2(6.80, 3.80)
const ACTOR_WALL_THICKNESS := 0.40
## Ouverture de façade devant la porte d'entrée de l'Accueil (pièce de base).
const ACTOR_ENTRANCE_HALF_WIDTH := 1.55
## Passages logiques entre toutes les pièces intérieures adjacentes du complexe
## (grille 2 colonnes x 4 rangées) : point = milieu du mur partagé, dir = de la
## pièce a vers la pièce b. Chaque passage n'est ouvert que si ses deux pièces le sont.
const ACTOR_PASSAGE_HALF_WIDTH := 0.9
const ACTOR_WAYPOINT_OFFSET := 0.45
const ACTOR_PASSAGES: Array = [
	{"a": "reception", "b": "main_workshop", "point": Vector2(7.0, 0.0), "dir": Vector2(1.0, 0.0)},
	{"a": "storage", "b": "laboratory", "point": Vector2(7.0, 8.0), "dir": Vector2(1.0, 0.0)},
	{"a": "showroom", "b": "premium_lab", "point": Vector2(7.0, 16.0), "dir": Vector2(1.0, 0.0)},
	{"a": "office", "b": "break_room", "point": Vector2(7.0, 24.0), "dir": Vector2(1.0, 0.0)},
	{"a": "reception", "b": "storage", "point": Vector2(0.0, 4.0), "dir": Vector2(0.0, 1.0)},
	{"a": "main_workshop", "b": "laboratory", "point": Vector2(14.0, 4.0), "dir": Vector2(0.0, 1.0)},
	{"a": "storage", "b": "showroom", "point": Vector2(0.0, 12.0), "dir": Vector2(0.0, 1.0)},
	{"a": "laboratory", "b": "premium_lab", "point": Vector2(14.0, 12.0), "dir": Vector2(0.0, 1.0)},
	{"a": "showroom", "b": "office", "point": Vector2(0.0, 20.0), "dir": Vector2(0.0, 1.0)},
	{"a": "premium_lab", "b": "break_room", "point": Vector2(14.0, 20.0), "dir": Vector2(0.0, 1.0)},
]
## Emprise au sol (demi-largeurs) des établis, du mobilier fixe et du mobilier acheté.
const ACTOR_BENCH_HALF := Vector2(0.80, 0.42)
const ACTOR_ITEM_HALF_SIZES := {
	"workbench": Vector2(0.80, 0.42),
	"storage_shelves": Vector2(0.95, 0.30), "storage_boxes": Vector2(0.90, 0.95),
	"storage_worktable": Vector2(0.87, 0.45), "storage_inventory": Vector2(0.51, 0.30),
	"lab_diagnostic": Vector2(0.48, 0.42), "lab_oscilloscope": Vector2(0.68, 0.36),
	"lab_cleanroom": Vector2(0.87, 0.45),
	"premium_bench": Vector2(0.92, 0.45), "premium_microscope": Vector2(0.38, 0.34),
	"premium_decor": Vector2(0.34, 0.34),
	"reception_counter": Vector2(1.25, 0.36), "reception_seats": Vector2(0.42, 0.42),
	"reception_register": Vector2(0.68, 0.36), "reception_decor": Vector2(0.34, 0.34),
	"office_desk": Vector2(0.94, 0.46), "office_computer": Vector2(0.95, 0.36),
	"office_decor": Vector2(0.34, 0.34),
	"break_sofa": Vector2(1.03, 0.49), "break_table": Vector2(1.22, 0.55),
	"break_coffee": Vector2(0.52, 0.44), "break_plant": Vector2(0.34, 0.34),
	"showcase_pedestal": Vector2(0.80, 0.56), "showcase_lighting": Vector2(0.26, 0.26),
	"showcase_plants": Vector2(0.34, 0.34),
}
const ACTOR_ITEM_HALF_DEFAULTS := {
	"bench": Vector2(0.90, 0.44), "shelf": Vector2(0.85, 0.32), "cabinet": Vector2(0.52, 0.32),
	"table": Vector2(0.90, 0.48), "box": Vector2(0.65, 0.60), "monitor": Vector2(0.70, 0.45),
	"machine": Vector2(0.55, 0.48), "chair": Vector2(0.38, 0.38), "plant": Vector2(0.34, 0.34),
	"counter": Vector2(1.20, 0.36), "light": Vector2.ZERO,
}
## Mobilier fixe des pièces : [x local, z local, demi-largeur x, demi-profondeur z].
## Reprend les meubles réellement construits par les modules de salle et la base
## map_shop ; les milieux de murs (ouvertures de passage) restent toujours libres.
const ACTOR_ROOM_FIXED_OBSTACLES := {
	"reception": [[5.52, 3.36, 0.58, 0.40], [6.35, -3.35, 0.27, 0.27], [3.40, 3.50, 1.40, 0.25], [-4.00, 1.95, 0.46, 0.29]],
	"main_workshop": [
		[-6.10, 3.25, 0.55, 0.36], [6.10, 3.25, 0.55, 0.36],
		[-6.05, -3.12, 0.28, 0.28], [6.05, -3.12, 0.28, 0.28],
	],
	"storage": [
		[3.40, 3.52, 0.87, 0.31], [5.30, 3.52, 0.87, 0.31], [6.34, -2.42, 0.28, 0.82],
		[-2.65, -2.72, 0.60, 0.50], [3.08, -2.72, 0.60, 0.50],
		[-5.95, -2.62, 0.58, 0.34], [-5.85, 1.68, 0.32, 0.50],
		[-5.95, 2.55, 0.45, 0.40], [-5.15, 3.05, 0.34, 0.32], [2.32, -0.95, 0.46, 0.28],
	],
	"laboratory": [
		[-3.35, -2.42, 1.18, 0.50],
		[6.28, 2.47, 0.30, 0.72], [6.28, -2.48, 0.30, 0.72],
		[-2.86, 2.58, 0.50, 0.32], [-6.38, -2.30, 0.28, 0.28],
		[-1.65, -3.20, 0.20, 0.20], [-6.00, 2.80, 0.28, 0.28],
	],
	"premium_lab": [
		[4.02, 3.30, 2.12, 0.32],
		[4.55, -2.96, 1.05, 0.50], [4.55, -1.92, 0.50, 0.30], [5.96, -2.55, 0.24, 0.24],
		[-2.72, 2.66, 0.53, 0.31], [6.32, -2.20, 0.28, 0.54],
		[-6.00, 2.75, 0.28, 0.28], [6.24, 2.58, 0.28, 0.28],
	],
	"showroom": [
		[-4.72, -2.96, 0.82, 0.31], [4.72, -2.96, 0.82, 0.31],
		[-5.42, 1.86, 0.36, 0.36], [-2.92, 2.72, 0.50, 0.27],
		[-6.02, 2.78, 0.30, 0.30], [6.18, 2.98, 0.30, 0.30],
		[-1.55, -1.62, 0.12, 0.12], [-1.55, 1.06, 0.12, 0.12],
		[1.55, -1.62, 0.12, 0.12], [1.55, 1.06, 0.12, 0.12],
	],
	"office": [
		[0.80, 3.36, 1.32, 0.30], [6.10, 2.95, 0.55, 0.32], [-6.00, 2.80, 0.30, 0.30],
	],
	"break_room": [
		[2.45, 3.36, 1.49, 0.32], [5.85, 3.12, 0.50, 0.48], [4.62, 3.15, 0.26, 0.28],
		[-6.00, 2.75, 0.30, 0.30],
	],
}

var game: TycoonGame
var cam: Camera3D
var cam_target: Vector3 = CAM_HOME_TARGET
var cam_focus_target: Vector3 = CAM_HOME_TARGET
var _cam_offset: Vector3 = ISO_OFFSET.normalized() * ISO_CAM_DISTANCE
var cam_zoom: float = 1.0
var cam_zoom_target: float = 1.0
var _focus_room_id: String = ""
var _panel_inset: float = 0.0
var _panel_bottom_inset: float = 0.0
## Aperçu d'installation : fantôme translucide du module non installé sélectionné
## dans la fiche pièce (avant achat).
var _module_preview_room_id: String = ""
var _module_preview_item_id: String = ""
var _module_preview_ghost: Node3D
var _character_tint: Color = Color.WHITE
var dragging: bool = false
var input_locked: bool = false
var game_speed: float = 1.0
var rng := RandomNumberGenerator.new()

# Racines de scène
var characters_root: Node3D
var benches_root: Node3D
var customers_root: Node3D
var rooms_root: Node3D
var props_root: Node3D
var module_preview_root: Node3D
var exterior_root: Node3D
var weather_root: Node3D
var weather: WeatherSystem

# Environnement
var world_env: WorldEnvironment
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var interior_light: OmniLight3D
var street_lights: Array = []
var street_lamp_mat: StandardMaterial3D
## Mode d'heure demandé (cible) ; l'état affiché est dans _time_params pendant le fondu.
var _time_target_mode: String = ""
var _time_params: Dictionary = {}
var _time_from: Dictionary = {}
var _time_to: Dictionary = {}
var _time_blend: float = 1.0
var _time_transitioning: bool = false

# Contenus dynamiques
var room_nodes: Dictionary = {}
var floor_markings: Dictionary = {}
## Dernier état verrouillé/déverrouillé observé par pièce (détecte un déblocage réel).
var _room_lock_state: Dictionary = {}
var main_props_root: Node3D
var seat_nodes: Array = []
var bench_visuals: Dictionary = {}
var workers: Dictionary = {}
var customer_vis: Dictionary = {}
var leaving_customers: Array = []

# Placement par grille (GridManager = données, PlacementManager = seul créateur/déplaceur/retireur)
var grid_manager: GridManager
var grid_config: GridConfig
var grid_debug_overlay: GridDebugOverlay
var placement_manager: PlacementManager
var grid_obstacle_root: Node3D
var last_scan_report: Dictionary = {}
var selection_outline: Node3D
var _selection_outline_mat: ShaderMaterial

# ───────────────────────────── Primitives de décor ─────────────────────────────

func _place_kenney_fit(parent: Node3D, pack: String, model_name: String, max_w: float, max_d: float, max_h: float, yaw_deg: float, bottom_center: Vector3) -> Node3D:
	## Place un modèle Kenney agrandi uniformément (0 = dimension non bornée), bas au sol.
	var model := KN.fitted(pack, model_name, max_w, max_d, max_h, yaw_deg)
	if model == null:
		return null
	model.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	model.position = bottom_center
	parent.add_child(model)
	return model

func _make_chair(pos: Vector3, facing: String) -> Node3D:
	var root := Node3D.new()
	root.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	root.position = pos
	var yaw := 90.0 if facing == "east" else 180.0
	# Le bassin est à 45 cm et le genou se plie 23 cm en avant.
	# Le coussin s'arrête 12 cm devant l'ancre pour laisser passer les mollets.
	var seat := Node3D.new()
	seat.position = Vector3(-0.17, 0.0, 0.0) if facing == "east" else Vector3(0.0, 0.0, 0.17)
	root.add_child(seat)
	var sculpted := SC.fitted("waiting_chair", 0.0, 0.0, 0.85, yaw)
	if sculpted != null:
		seat.scale.y = 0.77
		seat.add_child(sculpted)
		return root
	# Repli procédural dans le même repère que le modèle Sculta.
	seat.rotation_degrees.y = yaw
	var col := Color(0.22, 0.31, 0.42)
	var cushion := Color(0.29, 0.42, 0.56)
	PropFactory.box(seat, Vector3(0.58, 0.09, 0.54), Vector3(0, 0.34, 0.02), cushion)
	PropFactory.box(seat, Vector3(0.58, 0.46, 0.08), Vector3(0, 0.57, -0.24), col)
	for dx in [-0.24, 0.24]:
		for dz in [-0.22, 0.22]:
			PropFactory.box(seat, Vector3(0.06, 0.30, 0.06), Vector3(dx, 0.15, dz), col.darkened(0.25))
	return root

func _make_potted_plant(color: Color, sc: float = 1.0, variant: int = 0) -> Node3D:
	## Plante d'intérieur : modele Sculta (sculpta/potted_plant.sculta) recoloré (feuillage + pot),
	## repli Kenney puis procedural si le GLB manque.
	var root := Node3D.new()
	root.name = "PottedPlant"
	root.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	var v := absi(variant)
	var pot_hex := SC.fitted("potted_plant", 0.0, 0.0, 1.24 * sc, float((v * 73) % 360))
	if pot_hex != null:
		var pot_col := Color(0.80, 0.84, 0.88) if v % 2 == 0 else Color(0.58, 0.36, 0.26)
		SC.apply_palette(pot_hex, {"leaf": color, "pot": pot_col, "pot_rim": pot_col.darkened(0.18)})
		root.scale = Vector3.ONE * lerpf(0.88, 1.10, float(v % 3) * 0.5)
		root.add_child(pot_hex)
		return root
	var plant := KN.fitted("furniture", "pottedPlant", 0.0, 0.0, 1.24 * sc, float((v * 73) % 360))
	if plant != null:
		root.add_child(plant)
		root.scale = Vector3.ONE * lerpf(0.88, 1.10, float(v % 3) * 0.5)
		return root
	# Repli minimal si le GLB manque : pot + trois masses de feuillage.
	root.scale = Vector3.ONE * sc
	var pot_col := Color(0.80, 0.84, 0.88) if v % 2 == 0 else Color(0.58, 0.36, 0.26)
	PropFactory.cyl(root, 0.30, 0.23, 0.46, Vector3(0, 0.23, 0), pot_col, Vector3.ZERO, null, 14)
	PropFactory.cyl(root, 0.33, 0.33, 0.07, Vector3(0, 0.47, 0), pot_col.darkened(0.18), Vector3.ZERO, null, 14)
	PropFactory.cyl(root, 0.05, 0.06, 0.55, Vector3(0, 0.78, 0), Color(0.38, 0.27, 0.17), Vector3.ZERO, null, 8)
	PropFactory.sphere(root, 0.40, Vector3(0, 1.22, 0), color, Vector3(1.0, 0.9, 1.0))
	PropFactory.sphere(root, 0.30, Vector3(0.20, 1.42, 0.08), color.lightened(0.10), Vector3(1.0, 0.85, 1.0))
	PropFactory.sphere(root, 0.28, Vector3(-0.20, 1.36, -0.10), color.darkened(0.08), Vector3(1.0, 0.85, 1.0))
	return root

func _floor_gfx_material(color: Color) -> StandardMaterial3D:
	## Matériau non éclairé pour marquages au sol (tapis translucide, texte, pictogramme).
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_receive_shadows = true
	# Les décors translucides n'écrivent pas dans le tampon de profondeur :
	# le nom et le pictogramme au sol restent lisibles au-dessus du tapis.
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m

func _make_floor_plane(parent: Node3D, size: Vector2, pos: Vector3, color: Color, node_name: String = "", shared_mat: StandardMaterial3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if node_name != "":
		mi.name = node_name
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = shared_mat if shared_mat != null else _floor_gfx_material(color)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _make_floor_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, shared_mat: StandardMaterial3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = shared_mat if shared_mat != null else _floor_gfx_material(color)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _make_floor_rounded_rect(parent: Node3D, width: float, depth: float, radius: float, pos: Vector3, color: Color, node_name: String, priority: int = 0) -> MeshInstance3D:
	## Quad arrondi plat posé au sol (éventail triangulaire), matériau non éclairé translucide.
	var hw := width * 0.5
	var hd := depth * 0.5
	var r := clampf(radius, 0.02, minf(hw, hd))
	var corners := [[Vector2(1, 1), 0.0], [Vector2(-1, 1), PI * 0.5], [Vector2(-1, -1), PI], [Vector2(1, -1), PI * 1.5]]
	var perim: Array[Vector2] = []
	for raw_corner in corners:
		var corner: Array = raw_corner
		var cs: Vector2 = corner[0]
		var start: float = corner[1]
		var cc := Vector2(cs.x * (hw - r), cs.y * (hd - r))
		for i in 6:
			var ang := start + (PI * 0.5) * float(i) / 5.0
			perim.append(cc + Vector2(cos(ang), sin(ang)) * r)
	var verts := PackedVector3Array()
	verts.append(Vector3.ZERO)
	for p in perim:
		verts.append(Vector3(p.x, 0.0, p.y))
	var count := perim.size()
	var indices := PackedInt32Array()
	for i in count:
		indices.append(0)
		indices.append(1 + i)
		indices.append(1 + (i + 1) % count)
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	normals.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	var mat := _floor_gfx_material(color)
	mat.render_priority = priority
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _make_floor_picto(parent: Node3D, tex: Texture2D, pos: Vector3, size: float, rot: Vector3, priority: int, node_name: String) -> Node3D:
	## Pictogramme de pièce posé au sol : texture d'icône originale en quad.
	## Sans texture, aucun repli 3D n'est créé (pas de texte flottant ni de Label3D).
	if tex == null:
		return null
	var icon := MeshInstance3D.new()
	icon.name = node_name
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	icon.mesh = qm
	var im := _floor_gfx_material(Color(0.98, 1.0, 1.0, 0.97))
	im.albedo_texture = tex
	im.render_priority = priority
	icon.material_override = im
	icon.position = pos
	icon.rotation_degrees = rot
	icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(icon)
	return icon

func _make_room_rug(root: Node3D, center: Vector3, w: float, d: float, base: Color, accent: Color) -> void:
	## Tapis Kenney (Furniture Kit) étiré à la zone ; repli en bands plates si le GLB manque.
	var rug := KN.boxed("furniture", "rugRounded", w, d, 0.035, 0.0)
	if rug != null:
		rug.position = Vector3(center.x, 0.126, center.z)
		root.add_child(rug)
		return
	PropFactory.box(root, Vector3(w, 0.010, d), Vector3(center.x, 0.125, center.z), base)
	PropFactory.box(root, Vector3(w - 0.24, 0.010, d - 0.24), Vector3(center.x, 0.127, center.z), base.lightened(0.10))
	PropFactory.box(root, Vector3(w - 0.46, 0.010, d - 0.46), Vector3(center.x, 0.129, center.z), base.lightened(0.04))
	for z_off in [-(d * 0.5 - 0.12), d * 0.5 - 0.12]:
		PropFactory.box(root, Vector3(w - 0.44, 0.012, 0.06), Vector3(center.x, 0.130, center.z + float(z_off)), accent)

func _local_aabb_under(root: Node3D, relative_to: Node3D) -> AABB:
	## AABB des maillages de root exprimée dans le repère de relative_to (avant mise à l'échelle).
	var found := false
	var out := AABB()
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := Transform3D.IDENTITY
		var cur: Node = mi
		while cur != null and cur != relative_to:
			if cur is Node3D:
				xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var box: AABB = xf * mi.mesh.get_aabb()
		if not found:
			out = box
			found = true
		else:
			out = out.merge(box)
	return out

func _flat_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, mat_override: Material = null, node_name: String = "", rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	## Boîte décorative sans ombre portée (marquages, panneaux, sols plats).
	var mi := PropFactory.box(parent, size, pos, color, rot_deg, mat_override, node_name)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _apply_flat_shadow_policy(root: Node) -> void:
	## Désactive la projection d'ombre des surfaces plates et du petit décor seulement
	## (boîtes plates de moins de 18 cm, petits cubes de moins de 16 cm, cylindres bas ou
	## fins, petites sphères) : les meubles et grands panneaux gardent leur ombre, sans
	## payer des centaines de petits objets dans la passe d'ombre.
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D and not (node is MultiMeshInstance3D):
			var mi := node as MeshInstance3D
			var mesh: Mesh = mi.mesh
			if mesh is BoxMesh:
				var bs: Vector3 = (mesh as BoxMesh).size
				if bs.y <= 0.18 or maxf(bs.x, maxf(bs.y, bs.z)) <= 0.16 or bs.x * bs.y * bs.z <= 0.002:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif mesh is CylinderMesh:
				var cm := mesh as CylinderMesh
				if cm.height <= 0.035 or (maxf(cm.top_radius, cm.bottom_radius) <= 0.06 and cm.height <= 0.25):
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif mesh is SphereMesh and (mesh as SphereMesh).radius <= 0.09:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for child in node.get_children():
			stack.append(child)
