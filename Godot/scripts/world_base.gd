extends Node3D
## Socle partagé du monde 3D : constantes, état de la scène et primitives de
## construction (placement de modèles, sols, mobilier de base).

signal room_clicked(room_id: String)

const APK := preload("res://scripts/apk_asset_library.gd")
const KN := preload("res://scripts/kenney_asset_library.gd")
const SC := preload("res://scripts/sculpta_asset_library.gd")
## Configuration propre de la grille logique (cell_size, grid_origin), indépendante du sol.
const GRID_CONFIG: GridConfig = preload("res://data/grid/grid_config.tres")
## Demi-largeur (m) de l'ouverture logique de façade devant la porte d'entrée.
const GRID_ENTRANCE_OPENING_HALF_M := 3.0
## Marquage verrouillé : gabarit aligné sur la grille invisible de 1 m (nœuds aux angles de
## pièce, une case par mètre) — panneau 6 × 4 cases centré sur le nœud de la pièce, plaque
## 2 × 2 cases, nom sur la ligne z = -1 case. La coque APK de l'Accueil (tv_cleaners_zone_01)
## porte un muret de comptoir dont le bord est à x = -0,69 m : le marquage y décale de 3 cases.
const RECEPTION_COUNTER_WALL_EDGE_X := -0.69
const RECEPTION_MARKING_OFFSET_CELLS := -3

## Vue isométrique stricte de tycoon : projection orthographique, lacet 45°,
## plongée 35,264° (angle isométrique classique, comme Lumber Inc).
const ISO_OFFSET := Vector3(1.0, 1.0, -1.0)
const ISO_CAM_DISTANCE := 44.0
const ISO_VIEW_HEIGHT := 21.0
## Format vertical : la hauteur orthographique est élargie pour garder une largeur
## de scène utile sur un écran portrait (sinon la pièce de 14 m est coupée).
const PORTRAIT_CAMERA_FIT := 1.65
const PORTRAIT_ROOM_ZOOM_MAIN := 0.94
const PORTRAIT_ROOM_ZOOM_OTHER := 0.88
const CAM_HOME_TARGET := Vector3(0.8, 0.5, 0.9)
const CAM_ZOOM_MIN := 0.10
const CAM_ZOOM_MAX := 1.8
const CAM_BOUNDS_MIN := Vector3(-44.0, 0.0, -24.0)
const CAM_BOUNDS_MAX := Vector3(39.0, 3.5, 38.0)
const CAM_PAN_Y := 0.5

## Coques de salles TV Empire Tycoon (APK) adaptées à la trame 14 × 8 m du complexe.
const APK_ROOM_SHELLS := {
	"reception": "tv_cleaners_zone_01",
	"storage": "tv_powerroom_zone_01",
	"laboratory": "tv_control_zone_01",
	"office": "tv_office_zone_01",
	"premium_lab": "tv_makeup_zone_01",
	"showroom": "tv_dialynew_zone_01_part_01",
	"break_room": "tv_breakroom_zone_01",
}
## Coques TV Empire sans murs complets : les GLB tv_office_zone_01 et tv_breakroom_zone_01
## ne portent que les murs sud et ouest. Les côtés nord et est reçoivent un mur
## procédural de même hauteur (2 m), couleur et finitions, dans l'emprise 14 × 8 m.
const APK_ROOM_SHELL_WALL_FILL := {
	"office": Color(0.96, 0.78, 0.55),
	"break_room": Color(0.98, 0.86, 0.64),
}

const COL_WALL := Color(0.68, 0.76, 0.84)
const COL_WALL_DARK := Color(0.40, 0.48, 0.58)
const COL_TRIM := Color(0.92, 0.96, 0.99)
const COL_ACCENT := Color(0.20, 0.69, 0.90)
const COL_GOLD := Color(1.0, 0.78, 0.34)
const COL_MINT := Color(0.37, 0.88, 0.64)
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
const ACTOR_COUNTER_RECT := Rect2(-1.64, -2.72, 3.28, 0.70)
const ACTOR_MAIN_OBSTACLES: Array = [
	ACTOR_COUNTER_RECT,
	Rect2(-7.3, -4.3, 5.75, 0.35), Rect2(1.55, -4.3, 5.75, 0.35),
	Rect2(-7.3, -4.3, 0.35, 8.6), Rect2(6.95, -4.3, 0.35, 8.6),
	Rect2(-7.3, 3.95, 14.6, 0.35),
]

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

# ───────────────────────────── Primitives de décor ─────────────────────────────

func _place_apk_fit(parent: Node3D, model_name: String, w: float, d: float, h: float, yaw_deg: float, bottom_center: Vector3) -> Node3D:
	## Place un GLB APK à emprise imposée : bottom_center = centre au sol (y = bas du modèle).
	var model := APK.boxed_model(model_name, w, d, h, yaw_deg)
	if model == null:
		return null
	model.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	model.position = bottom_center
	parent.add_child(model)
	return model

func _place_apk_uniform(parent: Node3D, model_name: String, max_w: float, max_d: float, max_h: float, yaw_deg: float, bottom_center: Vector3) -> Node3D:
	## Place un GLB APK à l'échelle uniforme (0 = dimension non bornée), bas au sol.
	var model := APK.fitted_model(model_name, max_w, max_d, max_h, yaw_deg)
	if model == null:
		return null
	model.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	model.position = bottom_center
	parent.add_child(model)
	return model

func _place_kenney_fit(parent: Node3D, pack: String, model_name: String, max_w: float, max_d: float, max_h: float, yaw_deg: float, bottom_center: Vector3) -> Node3D:
	## Place un modèle Kenney agrandi uniformément (0 = dimension non bornée), bas au sol.
	var model := KN.fitted(pack, model_name, max_w, max_d, max_h, yaw_deg)
	if model == null:
		return null
	model.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	model.position = bottom_center
	parent.add_child(model)
	return model

func _place_apk_screen(root: Node3D, sprite_key: String, w: float, h: float, center_pos: Vector3) -> Node3D:
	## Écran mural encadré utilisant une image de chaîne TV Empire Tycoon (sonde : null si absente).
	var tex := APK.sprite_texture(sprite_key)
	if tex == null:
		return null
	var holder := Node3D.new()
	holder.name = "ApkScreen_" + sprite_key
	holder.position = center_pos
	holder.rotation_degrees.y = 180.0
	root.add_child(holder)
	PropFactory.box(holder, Vector3(w + 0.16, h + 0.16, 0.07), Vector3(0, 0, 0), Color(0.06, 0.08, 0.12))
	PropFactory.box(holder, Vector3(w + 0.06, h + 0.06, 0.08), Vector3(0, 0, 0.004), Color(0.22, 0.27, 0.36))
	var quad := QuadMesh.new()
	quad.size = Vector2(w, h)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.position = Vector3(0, 0, 0.047)
	holder.add_child(mi)
	return holder

func _place_plant_choice(root: Node3D, model_name: String, max_w: float, max_d: float, max_h: float, yaw_deg: float, pos: Vector3, fallback_color: Color, fallback_sc: float, fallback_variant: int) -> void:
	## Plante d'appoint : GLB APK (Hotel, Idle Police) d'abord, sinon plante Sculta / Kenney / procédurale.
	if model_name != "" and _place_apk_uniform(root, model_name, max_w, max_d, max_h, yaw_deg, pos) != null:
		return
	var plant := _make_potted_plant(fallback_color, fallback_sc, fallback_variant)
	plant.position = pos
	root.add_child(plant)

func _make_chair(pos: Vector3, facing: String) -> Node3D:
	var root := Node3D.new()
	root.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	root.position = pos
	var yaw := 90.0 if facing == "east" else 180.0
	var sculpted := SC.fitted("waiting_chair", 0.0, 0.0, 0.92, yaw)
	if sculpted != null:
		# Assise decalee vers le mur : le point de siege reste au bord du coussin.
		sculpted.position = Vector3(-0.15, 0.0, 0.0) if facing == "east" else Vector3(0.0, 0.0, 0.0)
		root.add_child(sculpted)
		return root
	var chair := APK.boxed_model("P08_visitroom_chair_lvl_01", 0.62, 0.58, 0.92, yaw)
	if chair != null:
		# Assise décalée vers le mur : le client assis (point de siège) reste au bord du coussin.
		chair.position = Vector3(-0.15, 0.0, 0.0) if facing == "east" else Vector3(0.0, 0.0, 0.13)
		root.add_child(chair)
		return root
	var col := Color(0.22, 0.31, 0.42)
	var cushion := Color(0.29, 0.42, 0.56)
	if facing == "east":
		PropFactory.box(root, Vector3(0.58, 0.09, 0.54), Vector3(0.22, 0.46, 0), cushion)
		PropFactory.box(root, Vector3(0.08, 0.58, 0.58), Vector3(-0.08, 0.76, 0), col)
		for dz in [-0.22, 0.22]:
			PropFactory.box(root, Vector3(0.06, 0.45, 0.06), Vector3(-0.02, 0.22, dz), col.darkened(0.25))
			PropFactory.box(root, Vector3(0.06, 0.45, 0.06), Vector3(0.44, 0.22, dz), col.darkened(0.25))
	else:
		PropFactory.box(root, Vector3(0.58, 0.09, 0.54), Vector3(0, 0.46, -0.22), cushion)
		PropFactory.box(root, Vector3(0.60, 0.58, 0.08), Vector3(0, 0.76, 0.02), col)
		for dx in [-0.24, 0.24]:
			PropFactory.box(root, Vector3(0.06, 0.45, 0.06), Vector3(dx, 0.22, -0.42), col.darkened(0.25))
			PropFactory.box(root, Vector3(0.06, 0.45, 0.06), Vector3(dx, 0.22, -0.02), col.darkened(0.25))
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
	## Pictogramme de pièce posé au sol : texture d'icône APK en quad.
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
