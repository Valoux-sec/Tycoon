class_name ShopWorld
extends Node3D
## Scène 3D procédurale de l'atelier : boutique, pièces, extérieur, circulation,
## personnages animés, établis, donuts de progression, météo et heure du jour.
## Remplace IsometricSetup / ExteriorEnvironmentController / ShopVisuals / RoomModuleController.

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

const COL_FLOOR_A := Color(0.30, 0.40, 0.52)
const COL_FLOOR_B := Color(0.36, 0.47, 0.60)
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

## Circulation décorative : boucle de 68 unités (de -32 à 36), lignes d'arrêt avant le passage piéton.
const TRAFFIC_LOOP_MIN_X := -32.0
const TRAFFIC_LOOP_MAX_X := 36.0
const TRAFFIC_LOOP_LENGTH := 68.0
const TRAFFIC_STOP_LINE_EAST_X := 5.1
const TRAFFIC_STOP_LINE_WEST_X := 10.9
const TRAFFIC_WHEEL_RADIUS := 0.27
const TRAFFIC_FOLLOW_GAP := 0.9
## Durée des fondus d'ambiance et de météo (assez courte pour que les attentes
## de capture ≥ 0,7 s montrent toujours l'état final).
const TIME_TRANSITION_DURATION := 0.6
const WEATHER_TRANSITION_DURATION := 0.6
const RAIN_BASE_ALPHA := 0.5
const FOG_DEFAULT_DENSITY := 0.010
const FOG_DEFAULT_COLOR := Color(0.72, 0.80, 0.88)

var game: TycoonGame
var cam: Camera3D
var cam_target: Vector3 = CAM_HOME_TARGET
var cam_focus_target: Vector3 = CAM_HOME_TARGET
var _cam_offset: Vector3 = ISO_OFFSET.normalized() * ISO_CAM_DISTANCE
var cam_zoom: float = 1.0
var cam_zoom_target: float = 1.0
var _focus_room_id: String = ""
var _panel_inset: float = 0.0
var dragging: bool = false
var input_locked: bool = false
var game_speed: float = 1.0
var rng := RandomNumberGenerator.new()

# Racines de scène
var characters_root: Node3D
var benches_root: Node3D
var customers_root: Node3D
var fx_root: Node3D
var rooms_root: Node3D
var props_root: Node3D
var exterior_root: Node3D
var traffic_root: Node3D
var pedestrians_root: Node3D
var weather_root: Node3D

# Environnement
var world_env: WorldEnvironment
var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var lightning: DirectionalLight3D
var interior_light: OmniLight3D
var rain_particles: CPUParticles3D
var rain_mat: StandardMaterial3D
var street_lights: Array = []
var street_lamp_mat: StandardMaterial3D
var window_mat: StandardMaterial3D
var headlight_mat: StandardMaterial3D
var taillight_mat: StandardMaterial3D
## Mode et masque demandés (cibles) ; l'état affiché est dans _time_params,
## _rain_amount et _fog_amount pendant les fondus.
var _time_target_mode: String = ""
var _weather_target_mask: int = -1
var _lightning_timer: float = 5.0
var _lightning_flash: float = 0.0
var _time_params: Dictionary = {}
var _time_from: Dictionary = {}
var _time_to: Dictionary = {}
var _time_blend: float = 1.0
var _time_transitioning: bool = false
var _rain_amount: float = 0.0
var _rain_target: float = 0.0
var _fog_amount: float = 0.0
var _fog_target: float = 0.0

# Contenus dynamiques
var room_nodes: Dictionary = {}
var floor_markings: Dictionary = {}
var main_props_root: Node3D
var seat_nodes: Array = []
var bench_visuals: Dictionary = {}
var workers: Dictionary = {}
var customer_vis: Dictionary = {}
var leaving_customers: Array = []
var floats: Array = []
var vehicles: Array = []
var pedestrians: Array = []
var traffic_lights: Array = []
var _traffic_light_clock: float = 0.0

# Placement par grille (GridManager = données, PlacementManager = seul créateur/déplaceur/retireur)
var grid_manager: GridManager
var grid_config: GridConfig
var grid_debug_overlay: GridDebugOverlay
var placement_manager: PlacementManager
var grid_obstacle_root: Node3D
var last_scan_report: Dictionary = {}

# ───────────────────────────── Initialisation ─────────────────────────────

func setup(p_game: TycoonGame) -> void:
	game = p_game
	rng.seed = 77219
	# Configuration de la grille logique chargée avant de construire les pièces : le
	# marquage au sol verrouillé lit cell_size dès _sync_rooms(true).
	grid_config = GRID_CONFIG if GRID_CONFIG != null else GridConfig.new()
	for root_name in ["Characters", "Benches", "Customers", "FX", "Rooms", "Props", "Exterior", "Weather"]:
		var n := Node3D.new()
		n.name = root_name
		add_child(n)
		match root_name:
			"Characters": characters_root = n
			"Benches": benches_root = n
			"Customers": customers_root = n
			"FX": fx_root = n
			"Rooms": rooms_root = n
			"Props": props_root = n
			"Exterior": exterior_root = n
			"Weather": weather_root = n
	_build_environment()
	_build_camera()
	_build_shop_shell()
	_build_cash_desk_extras()
	_build_shop_level_extras()
	_build_room_colliders()
	_build_exterior()
	_sync_rooms(true)
	_refresh_main_props()
	_sync_benches()
	_sync_workers()
	_update_seats_visibility()
	_sync_all_customers(true)
	_apply_time_of_day(game.time_of_day, true)
	_apply_weather(game.weather_mask, true)
	_init_grid_placement()
	game.grid_debug_toggled.connect(_on_grid_debug_toggled)
	game.customer_added.connect(_on_customer_added)
	game.customer_removed.connect(_on_customer_removed)
	game.repair_paid.connect(_on_repair_paid)
	game.staffing_bonus_paid.connect(_on_staffing_bonus_paid)
	game.room_updated.connect(_on_room_updated)
	game.bench_added.connect(_on_bench_added)
	game.bench_updated.connect(_on_bench_updated)
	game.cash_desk_updated.connect(_on_cash_desk_updated)
	game.shop_updated.connect(_on_shop_updated)
	game.game_reset.connect(_on_game_reset)
	game.level_up.connect(_on_level_up)
	game.state_changed.connect(_on_state_changed)

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_curve = 0.12
	sky_mat.ground_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 1.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.28
	env.fog_enabled = false
	env.fog_sky_affect = 0.35
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 85.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 1.4
	add_child(sun)
	lightning = DirectionalLight3D.new()
	lightning.light_color = Color(0.78, 0.86, 1.0)
	lightning.light_energy = 0.0
	lightning.shadow_enabled = false
	lightning.rotation_degrees = Vector3(-62, 135, 0)
	add_child(lightning)
	# Pluie
	rain_particles = CPUParticles3D.new()
	rain_particles.name = "Rain"
	rain_particles.amount = 900
	rain_particles.lifetime = 0.95
	rain_particles.preprocess = 0.95
	rain_particles.local_coords = false
	rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_particles.emission_box_extents = Vector3(34.0, 0.4, 28.0)
	rain_particles.direction = Vector3(0.08, -1.0, 0.025)
	rain_particles.spread = 2.5
	rain_particles.gravity = Vector3(0.0, -22.0, 0.0)
	rain_particles.initial_velocity_min = 12.0
	rain_particles.initial_velocity_max = 17.0
	rain_particles.scale_amount_min = 0.7
	rain_particles.scale_amount_max = 1.35
	rain_particles.position = Vector3(2.0, 15.5, 4.0)
	var rain_mesh := BoxMesh.new()
	rain_mesh.size = Vector3(0.025, 0.62, 0.025)
	rain_mat = PropFactory.unique_mat(Color(0.62, 0.78, 0.96, RAIN_BASE_ALPHA), 0.4, 0.2, true)
	rain_mesh.material = rain_mat
	rain_particles.mesh = rain_mesh
	rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_particles.emitting = false
	rain_particles.visible = false
	weather_root.add_child(rain_particles)

func _is_portrait_layout() -> bool:
	if is_inside_tree():
		var vp := get_viewport().get_visible_rect().size
		return vp.y > vp.x
	return true

func _camera_fit() -> float:
	return PORTRAIT_CAMERA_FIT if _is_portrait_layout() else 1.0

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ISO_VIEW_HEIGHT * _camera_fit()
	cam.near = 0.3
	cam.far = 240.0
	add_child(cam)
	cam.current = true
	_update_camera()

func _update_camera() -> void:
	if cam == null:
		return
	cam.size = ISO_VIEW_HEIGHT * cam_zoom * _camera_fit()
	cam.position = cam_target + _cam_offset
	cam.look_at(cam_target, Vector3.UP)

func reset_camera() -> void:
	_focus_room_id = ""
	_set_floor_focus("")
	_panel_inset = 0.0
	cam_focus_target = CAM_HOME_TARGET
	cam_zoom_target = 1.0

func focus_camera_on(point: Vector3, zoom_level: float = 1.0) -> void:
	## Centre la caméra isométrique sur un point avec un zoom donné (captures, gros plans).
	_focus_room_id = ""
	_set_floor_focus("")
	_panel_inset = 0.0
	cam_focus_target = _clamp_cam_xz(point).clamp(CAM_BOUNDS_MIN, CAM_BOUNDS_MAX)
	cam_zoom_target = clampf(zoom_level, CAM_ZOOM_MIN, CAM_ZOOM_MAX)

func set_panel_inset(pixels: float) -> void:
	## Décale le cadrage vers la gauche quand le panneau de droite est ouvert.
	if is_equal_approx(_panel_inset, pixels):
		return
	_panel_inset = pixels
	if _focus_room_id != "":
		focus_room(_focus_room_id)

func focus_room(room_id: String) -> void:
	var room := game.room_def(room_id)
	if room.is_empty():
		return
	_focus_room_id = room_id
	var zoom_t := 0.86 if room_id == "main_workshop" else 0.66
	if _is_portrait_layout():
		zoom_t = PORTRAIT_ROOM_ZOOM_MAIN if room_id == "main_workshop" else PORTRAIT_ROOM_ZOOM_OTHER
	var base := Vector3(room.pos.x, 0.5, room.pos.y + 0.15)
	var portrait := _is_portrait_layout()
	var vis_h := ISO_VIEW_HEIGHT * zoom_t * _camera_fit()
	var view_h := maxf(1.0, get_viewport().get_visible_rect().size.y)
	# En portrait le panneau de pièce couvre tout l'écran : aucun décalage latéral.
	var shift := (0.0 if portrait else (_panel_inset / view_h) * vis_h)
	# Droite écran de la caméra isométrique : déplacer la cible ainsi fait glisser la scène à gauche.
	var screen_right := Vector3(ISO_OFFSET.z, 0.0, -ISO_OFFSET.x).normalized()
	cam_focus_target = _clamp_cam_xz(base + screen_right * shift)
	cam_focus_target.y = CAM_PAN_Y
	cam_zoom_target = zoom_t
	_set_floor_focus(room_id)

# ───────────────────────────── Boutique (coque principale) ─────────────────────────────

func _build_shop_shell() -> void:
	var shell := SC.raw("map_shop")
	if shell != null:
		_build_shop_shell_sculpted(shell)
		return
	PropFactory.box(self, Vector3(14.0, 0.10, 8.0), Vector3(0, -0.055, 0), Color(0.12, 0.17, 0.25))
	var tile_a := PropFactory.mat(Color(0.31, 0.41, 0.54), 0.0, 0.42)
	var tile_b := PropFactory.mat(Color(0.39, 0.50, 0.64), 0.0, 0.42)
	for ix in 14:
		for iz in 8:
			var c := Color(0.31, 0.41, 0.54) if (ix + iz) % 2 == 0 else Color(0.39, 0.50, 0.64)
			PropFactory.box(self, Vector3(0.958, 0.11, 0.958), Vector3(-6.5 + ix, -0.055, -3.5 + iz), c, Vector3.ZERO, tile_a if (ix + iz) % 2 == 0 else tile_b)
	# Liseré de sol
	PropFactory.box(self, Vector3(14.1, 0.035, 0.16), Vector3(0, 0.015, -3.94), COL_ACCENT.darkened(0.35))
	PropFactory.box(self, Vector3(14.1, 0.035, 0.16), Vector3(0, 0.015, 3.94), COL_ACCENT.darkened(0.35))
	PropFactory.box(self, Vector3(0.16, 0.035, 7.9), Vector3(-6.94, 0.015, 0), COL_ACCENT.darkened(0.35))
	PropFactory.box(self, Vector3(0.16, 0.035, 7.9), Vector3(6.94, 0.015, 0), COL_ACCENT.darkened(0.35))
	# Murs nord et ouest (hauts), murs est et sud (bas, coupe isométrique)
	PropFactory.box(self, Vector3(14.5, 2.85, 0.28), Vector3(0, 1.425, 4.02), COL_WALL)
	PropFactory.box(self, Vector3(14.5, 0.30, 0.30), Vector3(0, 0.30, 4.01), COL_WALL_DARK)
	PropFactory.box(self, Vector3(14.6, 0.14, 0.36), Vector3(0, 2.86, 4.02), COL_TRIM)
	PropFactory.box(self, Vector3(0.28, 2.85, 8.4), Vector3(-7.02, 1.425, 0), COL_WALL)
	PropFactory.box(self, Vector3(0.30, 0.30, 8.4), Vector3(-7.01, 0.30, 0), COL_WALL_DARK)
	PropFactory.box(self, Vector3(0.36, 0.14, 8.5), Vector3(-7.02, 2.86, 0), COL_TRIM)
	PropFactory.box(self, Vector3(0.24, 0.85, 8.2), Vector3(7.02, 0.425, 0), COL_WALL)
	PropFactory.box(self, Vector3(0.32, 0.12, 8.25), Vector3(7.02, 0.87, 0), COL_TRIM)
	PropFactory.box(self, Vector3(5.35, 0.40, 0.24), Vector3(-4.25, 0.20, -4.02), COL_WALL)
	PropFactory.box(self, Vector3(5.35, 0.40, 0.24), Vector3(4.25, 0.20, -4.02), COL_WALL)
	PropFactory.box(self, Vector3(5.4, 0.14, 0.32), Vector3(-4.25, 0.44, -4.02), COL_TRIM)
	PropFactory.box(self, Vector3(5.4, 0.14, 0.32), Vector3(4.25, 0.44, -4.02), COL_TRIM)
	# Encadrement de la porte d'entrée
	for sx in [-1.48, 1.48]:
		PropFactory.box(self, Vector3(0.26, 2.5, 0.34), Vector3(sx, 1.25, -4.04), COL_TRIM.darkened(0.12))
		PropFactory.box(self, Vector3(0.36, 0.16, 0.42), Vector3(sx, 0.08, -4.04), COL_TRIM.darkened(0.28))
	PropFactory.box(self, Vector3(3.22, 0.26, 0.36), Vector3(0, 2.38, -4.04), COL_TRIM.darkened(0.12))
	PropFactory.box(self, Vector3(2.75, 0.06, 0.5), Vector3(0, 0.03, -4.02), Color(0.18, 0.21, 0.25))
	# Enseigne inspirée des logos des références : panneau bleu nuit, cadre blanc,
	# liseré orange et ampoules dorées (texte fixe, plus de titre flottant en billboard).
	# Enseigne compacte surépaulée par deux poteaux : elle reste lisible en isométrique
	# sans masquer le comptoir et les personnages derrière la porte.
	var sign_root := Node3D.new()
	sign_root.name = "ShopSign"
	sign_root.position = Vector3(0, 3.42, -4.16)
	add_child(sign_root)
	PropFactory.box(sign_root, Vector3(4.72, 1.02, 0.12), Vector3(0, 0, 0), COL_TRIM)
	PropFactory.box(sign_root, Vector3(4.48, 0.80, 0.16), Vector3(0, 0, -0.01), COL_NAVY)
	PropFactory.box(sign_root, Vector3(4.48, 0.075, 0.18), Vector3(0, -0.365, -0.02), COL_ORANGE)
	for sx in [-1.78, 1.78]:
		PropFactory.box(sign_root, Vector3(0.08, 0.36, 0.08), Vector3(sx, -0.68, 0.04), COL_DARK_METAL)
	for sx in [-2.07, 2.07]:
		for sy in [-0.36, 0.36]:
			PropFactory.sphere(sign_root, 0.045, Vector3(sx, sy, -0.10), Color(1.0, 0.82, 0.38), Vector3.ONE, PropFactory.mat(Color(1.0, 0.82, 0.38), 1.2))
	for lx in [-1.35, -0.68, 0.0, 0.68, 1.35]:
		PropFactory.sphere(sign_root, 0.032, Vector3(lx, 0.40, -0.10), Color(1.0, 0.86, 0.5), Vector3.ONE, PropFactory.mat(Color(1.0, 0.86, 0.5), 1.0))
	var sign_title := PropFactory.label(sign_root, "ELECTRO FIX", Vector3(0, 0.10, -0.10), Color(0.50, 0.90, 1.0), 0.0052, 92, false, false, "ShopSignTitle")
	sign_title.rotation_degrees.y = 180.0
	sign_title.outline_size = 8
	var sign_sub := PropFactory.label(sign_root, "RÉPARATION ÉLECTRONIQUE", Vector3(0, -0.22, -0.10), COL_GOLD, 0.0024, 44, false, false, "ShopSignSubtitle")
	sign_sub.rotation_degrees.y = 180.0
	sign_sub.outline_size = 6
	# Auvent rayé
	for i in 7:
		var col := Color(0.82, 0.30, 0.24) if i % 2 == 0 else Color(0.94, 0.91, 0.82)
		PropFactory.box(self, Vector3(0.56, 0.10, 1.05), Vector3(-1.68 + i * 0.56, 2.62, -4.68), col, Vector3(12, 0, 0))
	# Comptoir d'accueil
	PropFactory.box(self, Vector3(3.2, 1.0, 0.62), Vector3(0, 0.50, -2.35), Color(0.20, 0.30, 0.42))
	PropFactory.box(self, Vector3(3.36, 0.10, 0.78), Vector3(0, 1.03, -2.35), Color(0.78, 0.60, 0.38))
	PropFactory.box(self, Vector3(3.0, 0.16, 0.04), Vector3(0, 0.78, -2.68), COL_ACCENT, Vector3.ZERO, PropFactory.mat(COL_ACCENT, 0.5))
	PropFactory.box(self, Vector3(0.06, 0.70, 0.66), Vector3(-1.60, 0.50, -2.35), Color(0.16, 0.24, 0.34))
	PropFactory.box(self, Vector3(0.06, 0.70, 0.66), Vector3(1.60, 0.50, -2.35), Color(0.16, 0.24, 0.34))
	PropFactory.label(self, "ACCUEIL", Vector3(0, 0.44, -2.70), Color(0.92, 0.97, 1.0), 0.0062, 46, true, true, "CounterLabel")
	# Caisse / écran sur le comptoir
	PropFactory.cyl(self, 0.08, 0.12, 0.12, Vector3(0.95, 1.14, -2.25), COL_DARK_METAL, Vector3.ZERO, null, 12)
	PropFactory.box(self, Vector3(0.46, 0.32, 0.06), Vector3(0.95, 1.35, -2.22), Color(0.08, 0.10, 0.13), Vector3(-8, -12, 0))
	PropFactory.box(self, Vector3(0.40, 0.26, 0.015), Vector3(0.95, 1.355, -2.255), COL_CYAN, Vector3(-8, -12, 0), PropFactory.mat(COL_CYAN, 0.9))
	PropFactory.box(self, Vector3(0.18, 0.08, 0.24), Vector3(1.22, 1.12, -2.12), Color(0.12, 0.14, 0.18), Vector3(0, 20, 0))
	PropFactory.box(self, Vector3(0.34, 0.04, 0.5), Vector3(-0.95, 1.10, -2.32), Color(0.2, 0.23, 0.28))
	# Chaises d'attente (12)
	seat_nodes.clear()
	for chair in GameContent.seat_chairs():
		var node := _make_chair(Vector3(chair.pos.x, 0.0, chair.pos.z), str(chair.facing))
		add_child(node)
		seat_nodes.append(node)
	# Plantes d'intérieur (feuillage généreux en couches, pot céramique)
	for p in [Vector3(-6.35, 0.0, 3.32), Vector3(-6.3, 0.0, -3.35)]:
		var plant := _make_potted_plant(Color(0.24, 0.62, 0.34), 1.05, absi(int(p.z * 10.0)) % 2)
		plant.position = p
		add_child(plant)
	var corner_plant := _make_potted_plant(Color(0.28, 0.68, 0.38), 0.95, 1)
	corner_plant.position = Vector3(6.6, 0.0, 3.42)
	add_child(corner_plant)
	# Tapis de file d'attente à l'entrée (bleu nuit, liserés cyan et orange)
	PropFactory.box(self, Vector3(3.2, 0.012, 0.92), Vector3(0, 0.006, -3.44), COL_NAVY)
	PropFactory.box(self, Vector3(2.8, 0.010, 0.60), Vector3(0, 0.012, -3.44), COL_NAVY.lightened(0.12))
	PropFactory.box(self, Vector3(2.8, 0.010, 0.07), Vector3(0, 0.013, -3.72), COL_ORANGE)
	PropFactory.box(self, Vector3(2.8, 0.010, 0.07), Vector3(0, 0.013, -3.16), COL_ACCENT)
	# Tapis rond de la zone d'attente (liseré cyan, médaillon doré)
	PropFactory.cyl(self, 2.12, 2.12, 0.012, Vector3(-2.45, 0.008, 1.05), Color(0.10, 0.17, 0.30), Vector3.ZERO, null, 40)
	PropFactory.cyl(self, 1.90, 1.90, 0.014, Vector3(-2.45, 0.010, 1.05), Color(0.16, 0.27, 0.44), Vector3.ZERO, null, 40)
	PropFactory.cyl(self, 1.82, 1.82, 0.015, Vector3(-2.45, 0.011, 1.05), Color(0.13, 0.22, 0.38), Vector3.ZERO, null, 40)
	for ring_r in [1.66, 0.72]:
		PropFactory.cyl(self, ring_r + 0.045, ring_r + 0.045, 0.017, Vector3(-2.45, 0.012, 1.05), COL_ACCENT.darkened(0.15), Vector3.ZERO, null, 36)
		PropFactory.cyl(self, ring_r, ring_r, 0.018, Vector3(-2.45, 0.013, 1.05), Color(0.13, 0.22, 0.38), Vector3.ZERO, null, 36)
	PropFactory.cyl(self, 0.26, 0.26, 0.019, Vector3(-2.45, 0.014, 1.05), COL_GOLD.darkened(0.1), Vector3.ZERO, null, 24)
	# Fontaine à eau et corbeille dans le coin sud-est
	var cooler := Node3D.new()
	cooler.name = "WaterCooler"
	cooler.position = Vector3(6.35, 0.0, -3.35)
	add_child(cooler)
	PropFactory.box(cooler, Vector3(0.44, 0.95, 0.42), Vector3(0, 0.475, 0), Color(0.82, 0.86, 0.90))
	PropFactory.box(cooler, Vector3(0.36, 0.10, 0.30), Vector3(0, 0.98, 0), Color(0.20, 0.26, 0.34))
	PropFactory.cyl(cooler, 0.15, 0.15, 0.46, Vector3(0, 1.30, 0), Color(0.38, 0.78, 0.95), Vector3.ZERO, PropFactory.mat(Color(0.38, 0.78, 0.95), 0.08), 14)
	PropFactory.box(cooler, Vector3(0.11, 0.06, 0.04), Vector3(0, 0.78, -0.23), Color(0.20, 0.24, 0.30))
	PropFactory.cyl(self, 0.19, 0.15, 0.48, Vector3(5.72, 0.24, -3.48), Color(0.18, 0.34, 0.44), Vector3.ZERO, null, 12)
	PropFactory.cyl(self, 0.21, 0.21, 0.05, Vector3(5.72, 0.50, -3.48), Color(0.12, 0.22, 0.30), Vector3.ZERO, null, 12)
	# Mur d'outils : panneau perforé + deux étagères d'outils APK (atelier de précision)
	PropFactory.box(self, Vector3(4.45, 1.66, 0.08), Vector3(2.65, 1.87, 3.86), Color(0.15, 0.20, 0.27))
	PropFactory.box(self, Vector3(4.55, 0.09, 0.12), Vector3(2.65, 2.74, 3.84), COL_TRIM.darkened(0.15))
	PropFactory.box(self, Vector3(4.55, 0.07, 0.12), Vector3(2.65, 1.00, 3.84), COL_TRIM.darkened(0.22))
	for i in 11:
		PropFactory.cyl(self, 0.018, 0.018, 0.025, Vector3(0.65 + i * 0.40, 1.06, 3.82), Color(0.45, 0.5, 0.56), Vector3(90, 0, 0), null, 8)
	for i in 11:
		PropFactory.cyl(self, 0.018, 0.018, 0.025, Vector3(0.65 + i * 0.40, 2.68, 3.82), Color(0.45, 0.5, 0.56), Vector3(90, 0, 0), null, 8)
	_place_apk_fit(self, "P07_workshop_lab_tools_lvl_05", 1.90, 0.24, 1.54, 180.0, Vector3(1.62, 1.10, 3.77))
	_place_apk_fit(self, "P07_workshop_lab_tools_lvl_08", 1.90, 0.24, 1.54, 180.0, Vector3(3.68, 1.10, 3.77))
	# Distributeur automatique (coin nord-est) et fontaine à eau APK
	_place_apk_fit(self, "P08_reception_decoration_vendingmachine", 0.82, 0.72, 2.05, 180.0, Vector3(5.52, 0.0, 3.50))
	# Cadres muraux : oeuvres et affiche APK au-dessus des sièges (mur nord)
	_place_apk_fit(self, "P07_visitroom_picture_06_lvl_04-05", 1.24, 0.10, 0.76, 180.0, Vector3(-3.98, 1.68, 3.80))
	_place_apk_fit(self, "P00_office_picture_02", 0.72, 0.10, 0.74, 180.0, Vector3(-2.58, 1.68, 3.80))
	_place_apk_fit(self, "P08_maintenance_poster", 0.58, 0.10, 0.70, 180.0, Vector3(-1.50, 1.68, 3.80))
	# Fenêtres APK sur le mur ouest (au-dessus des fauteuils)
	_place_apk_fit(self, "P08_reception_office_window_wall_01", 0.24, 1.16, 1.10, 90.0, Vector3(-6.83, 1.58, 1.30))
	_place_apk_fit(self, "P08_reception_office_window_wall_02", 0.24, 1.16, 1.10, 90.0, Vector3(-6.83, 1.58, -1.20))
	# Horloge murale
	PropFactory.cyl(self, 0.30, 0.30, 0.07, Vector3(-0.25, 2.35, 3.86), Color(0.13, 0.16, 0.2), Vector3(90, 0, 0), null, 20)
	PropFactory.cyl(self, 0.25, 0.25, 0.08, Vector3(-0.25, 2.35, 3.84), Color(0.9, 0.92, 0.94), Vector3(90, 0, 0), null, 20)
	PropFactory.box(self, Vector3(0.035, 0.18, 0.03), Vector3(-0.25, 2.42, 3.79), Color(0.1, 0.12, 0.14))
	PropFactory.box(self, Vector3(0.14, 0.035, 0.03), Vector3(-0.18, 2.35, 3.79), Color(0.1, 0.12, 0.14))
	# Éclairage intérieur
	interior_light = OmniLight3D.new()
	interior_light.position = Vector3(0.0, 3.3, 0.6)
	interior_light.light_color = Color(1.0, 0.90, 0.76)
	interior_light.light_energy = 0.55
	interior_light.omni_range = 16.0
	interior_light.omni_attenuation = 1.1
	interior_light.shadow_enabled = false
	add_child(interior_light)

func _build_shop_shell_sculpted(shell: Node3D) -> void:
	## Coque de boutique generee avec Sculta (sculpta/map_shop.sculta) : sol damier, murs,
	## porte, enseigne (cadre + ampoules), auvent, comptoir, caisse, tapis, mur d'outils,
	## horloge, cadres et fenetres. Seuls les textes restent des labels 3D.
	shell.name = "ShopShell"
	add_child(shell)
	# Enseigne : textes fixes devant le panneau bleu nuit (z local -0.175 = face avant du panneau)
	var sign_root := Node3D.new()
	sign_root.name = "ShopSign"
	sign_root.position = Vector3(0, 3.42, -4.16)
	add_child(sign_root)
	var sign_title := PropFactory.label(sign_root, "ELECTRO FIX", Vector3(0, 0.10, -0.175), Color(0.50, 0.90, 1.0), 0.0052, 92, false, false, "ShopSignTitle")
	sign_title.rotation_degrees.y = 180.0
	sign_title.outline_size = 8
	var sign_sub := PropFactory.label(sign_root, "RÉPARATION ÉLECTRONIQUE", Vector3(0, -0.22, -0.175), COL_GOLD, 0.0024, 44, false, false, "ShopSignSubtitle")
	sign_sub.rotation_degrees.y = 180.0
	sign_sub.outline_size = 6
	# Plaque ACCUEIL fixe sur la facade du comptoir (plus de billboard flottant)
	var accueil := PropFactory.label(self, "ACCUEIL", Vector3(0, 0.44, -2.675), Color(0.92, 0.97, 1.0), 0.0062, 46, false, false, "CounterLabel")
	accueil.rotation_degrees.y = 180.0
	accueil.outline_size = 5
	# Chaises d'attente (12)
	seat_nodes.clear()
	for chair in GameContent.seat_chairs():
		var node := _make_chair(Vector3(chair.pos.x, 0.0, chair.pos.z), str(chair.facing))
		add_child(node)
		seat_nodes.append(node)
	# Plantes d'intérieur (Sculta)
	for p in [Vector3(-6.35, 0.0, 3.32), Vector3(-6.3, 0.0, -3.35)]:
		var plant := _make_potted_plant(Color(0.24, 0.62, 0.34), 1.05, absi(int(p.z * 10.0)) % 2)
		plant.position = p
		add_child(plant)
	var corner_plant := _make_potted_plant(Color(0.28, 0.68, 0.38), 0.95, 1)
	corner_plant.position = Vector3(6.6, 0.0, 3.42)
	add_child(corner_plant)
	# Fontaine à eau (Sculta) et corbeille dans le coin sud-est
	var cooler := SC.fitted("water_cooler", 0.0, 0.0, 1.54, 180.0)
	if cooler != null:
		cooler.position = Vector3(6.35, 0.0, -3.35)
		add_child(cooler)
	else:
		var cooler_fb := Node3D.new()
		cooler_fb.name = "WaterCooler"
		cooler_fb.position = Vector3(6.35, 0.0, -3.35)
		add_child(cooler_fb)
		PropFactory.box(cooler_fb, Vector3(0.44, 0.95, 0.42), Vector3(0, 0.475, 0), Color(0.82, 0.86, 0.90))
		PropFactory.box(cooler_fb, Vector3(0.36, 0.10, 0.30), Vector3(0, 0.98, 0), Color(0.20, 0.26, 0.34))
		PropFactory.cyl(cooler_fb, 0.15, 0.15, 0.46, Vector3(0, 1.30, 0), Color(0.38, 0.78, 0.95), Vector3.ZERO, PropFactory.mat(Color(0.38, 0.78, 0.95), 0.08), 14)
	PropFactory.cyl(self, 0.19, 0.15, 0.48, Vector3(5.72, 0.24, -3.48), Color(0.18, 0.34, 0.44), Vector3.ZERO, null, 12)
	PropFactory.cyl(self, 0.21, 0.21, 0.05, Vector3(5.72, 0.50, -3.48), Color(0.12, 0.22, 0.30), Vector3.ZERO, null, 12)
	# Étagères d'outils APK sur le panneau (matériel acheté, conservé)
	_place_apk_fit(self, "P07_workshop_lab_tools_lvl_05", 1.90, 0.24, 1.54, 180.0, Vector3(1.62, 1.10, 3.70))
	_place_apk_fit(self, "P07_workshop_lab_tools_lvl_08", 1.90, 0.24, 1.54, 180.0, Vector3(3.68, 1.10, 3.70))
	# Distributeur automatique (Sculta) dans le coin nord-est
	var vending := SC.fitted("vending_machine", 0.0, 0.0, 2.12, 180.0)
	if vending != null:
		vending.position = Vector3(5.52, 0.0, 3.36)
		add_child(vending)
	else:
		_place_apk_fit(self, "P08_reception_decoration_vendingmachine", 0.82, 0.72, 2.05, 180.0, Vector3(5.52, 0.0, 3.50))
	# Éclairage intérieur
	interior_light = OmniLight3D.new()
	interior_light.position = Vector3(0.0, 3.3, 0.6)
	interior_light.light_color = Color(1.0, 0.90, 0.76)
	interior_light.light_energy = 0.55
	interior_light.omni_range = 16.0
	interior_light.omni_attenuation = 1.1
	interior_light.shadow_enabled = false
	add_child(interior_light)

func _build_cash_desk_extras() -> void:
	## Comptoir principal de la boutique : la caisse améliorée ajoute un second écran côté
	## visible, un habillage doré à liseré lumineux puis une arche « express » et un bandeau
	## lumineux sur la façade (les éléments cachés derrière l'auvent sont placés côté +X).
	var old := get_node_or_null("CashDeskExtras")
	if old != null:
		remove_child(old)
		old.queue_free()
	var level := game.cash_desk_level if game != null else 0
	if level <= 0:
		return
	var root := Node3D.new()
	root.name = "CashDeskExtras"
	add_child(root)
	var gold_mat := PropFactory.mat(COL_GOLD, 0.25, 0.34, 0.55)
	var gold_dark := PropFactory.mat(Color(0.90, 0.66, 0.24), 0.12, 0.42, 0.45)
	var accent := COL_CYAN
	var accent_mat := PropFactory.mat(accent, 1.9)
	var dark := Color(0.08, 0.10, 0.13)
	# Second écran de caisse sur le côté gauche visible du comptoir, à côté de la caisse.
	var base_pos := Vector3(1.37, 1.08, -2.32)
	PropFactory.box(root, Vector3(0.32, 0.06, 0.26), base_pos + Vector3(0, 0.03, 0), dark)
	PropFactory.box(root, Vector3(0.12, 0.16, 0.10), base_pos + Vector3(0, 0.14, 0), dark)
	PropFactory.box(root, Vector3(0.42, 0.30, 0.06), base_pos + Vector3(0.0, 0.32, 0), dark, Vector3(-8, 12, 0))
	PropFactory.box(root, Vector3(0.34, 0.22, 0.014), base_pos + Vector3(0.02, 0.32, -0.045), accent, Vector3(-8, 12, 0), accent_mat)
	# Galon doré et liseré lumineux sur le nez du comptoir.
	PropFactory.box(root, Vector3(3.40, 0.045, 0.045), Vector3(0, 1.085, -2.75), COL_GOLD, Vector3.ZERO, gold_mat, "CashDeskGoldEdge")
	PropFactory.box(root, Vector3(3.10, 0.04, 0.03), Vector3(0, 1.035, -2.76), accent, Vector3.ZERO, accent_mat, "CashDeskLed")
	# Habillage doré des deux extrémités du comptoir (counter_sides : x = ±1,66 m).
	for sx in [-1.0, 1.0]:
		PropFactory.box(root, Vector3(0.035, 0.68, 0.68), Vector3(float(sx) * 1.672, 0.51, -2.35), COL_GOLD, Vector3.ZERO, gold_dark, "CashDeskEndCap")
	if level >= 2:
		# Arche « express » : poteaux dorés, traverse, bandeau lumineux et étoile.
		for sx in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.075, 0.62, 0.075), Vector3(float(sx) * 1.635, 1.39, -2.35), COL_GOLD, Vector3.ZERO, gold_mat, "CashDeskArchPost")
			PropFactory.sphere(root, 0.07, Vector3(float(sx) * 1.635, 1.73, -2.35), accent, Vector3.ONE, PropFactory.mat(accent, 2.2), "CashDeskArchLight")
		PropFactory.box(root, Vector3(3.42, 0.085, 0.10), Vector3(0, 1.76, -2.35), COL_GOLD, Vector3.ZERO, gold_mat, "CashDeskArchBeam")
		PropFactory.box(root, Vector3(3.16, 0.032, 0.04), Vector3(0, 1.71, -2.36), accent, Vector3.ZERO, accent_mat, "CashDeskArchLed")
		PropFactory.sphere(root, 0.11, Vector3(0, 1.88, -2.35), COL_GOLD.lightened(0.1), Vector3(1.0, 1.15, 1.0), PropFactory.mat(COL_GOLD, 0.9), "CashDeskArchStar")
		# Panneau « EXPRESS » lumineux encadré d'or sur la façade visible du comptoir.
		PropFactory.box(root, Vector3(0.62, 0.40, 0.035), Vector3(1.26, 0.48, -2.685), COL_GOLD, Vector3.ZERO, gold_mat, "CashDeskBoardFrame")
		PropFactory.box(root, Vector3(0.52, 0.30, 0.016), Vector3(1.26, 0.48, -2.706), accent, Vector3.ZERO, accent_mat, "CashDeskBoard")
		var board_lbl := PropFactory.label(root, "EXPRESS", Vector3(1.26, 0.48, -2.722), COL_NAVY, 0.0022, 44, false, false, "CashDeskBoardLabel")
		board_lbl.rotation_degrees.y = 180.0
		board_lbl.outline_size = 0

func _add_sign_star(parent: Node3D, x: float, y: float, z: float, half: float, mat: StandardMaterial3D) -> void:
	## Étoile à quatre branches en relief (croix de barres dorées + cœur lumineux).
	PropFactory.box(parent, Vector3(half * 2.0, half * 0.52, 0.07), Vector3(x, y, z), COL_GOLD, Vector3.ZERO, mat, "ShopLevelStar")
	PropFactory.box(parent, Vector3(half * 0.52, half * 2.0, 0.07), Vector3(x, y, z), COL_GOLD, Vector3.ZERO, mat, "ShopLevelStar")
	PropFactory.box(parent, Vector3(half * 1.2, half * 0.40, 0.06), Vector3(x, y, z), COL_GOLD, Vector3(0, 0, 45), mat, "ShopLevelStar")
	PropFactory.box(parent, Vector3(half * 1.2, half * 0.40, 0.06), Vector3(x, y, z), COL_GOLD, Vector3(0, 0, -45), mat, "ShopLevelStar")
	PropFactory.sphere(parent, half * 0.42, Vector3(x, y, z - 0.02), Color(1.0, 0.92, 0.62), Vector3(1.0, 1.0, 0.7), PropFactory.mat(Color(1.0, 0.88, 0.48), 1.8), "ShopLevelStarCore")

func _build_shop_level_extras() -> void:
	## Enseigne de la boutique : chaque niveau de boutique ajoute une étoile dorée au-dessus
	## du cadre ; les niveaux élevés reçoivent des ailes dorées et une couronne au niveau 6.
	var old := get_node_or_null("ShopLevelExtras")
	if old != null:
		remove_child(old)
		old.queue_free()
	var level := game.shop_level_index if game != null else 0
	if level <= 0:
		return
	var root := Node3D.new()
	root.name = "ShopLevelExtras"
	root.position = Vector3(0, 3.42, -4.16)
	add_child(root)
	var gold_mat := PropFactory.mat(Color(1.0, 0.70, 0.20), 0.18, 0.36, 0.5)
	var glow_mat := PropFactory.mat(Color(1.0, 0.76, 0.28), 0.85 + 0.10 * float(level), 0.34, 0.4)
	# Corniche dorée sur le haut du cadre de l'enseigne (cadre : y local 0,51, façade z local -0,06).
	PropFactory.box(root, Vector3(4.96, 0.095, 0.22), Vector3(0, 0.565, -0.10), COL_GOLD, Vector3.ZERO, gold_mat, "ShopSignGoldCrest")
	for sx in [-1.0, 1.0]:
		PropFactory.sphere(root, 0.075, Vector3(float(sx) * 2.46, 0.60, -0.10), COL_GOLD.lightened(0.1), Vector3.ONE, gold_mat, "ShopSignCrestFinial")
	# Une étoile dorée par niveau de boutique, au-dessus de la corniche.
	var count := clampi(level, 1, 6)
	var star_half := 0.17 if level >= 4 else 0.14
	for i in count:
		var x := (float(i) - float(count - 1) * 0.5) * 0.50
		PropFactory.cyl(root, 0.022, 0.04, 0.14, Vector3(x, 0.665, -0.10), COL_GOLD, Vector3.ZERO, gold_mat, 8, "ShopLevelPeg")
		_add_sign_star(root, x, 0.86, -0.12, star_half, glow_mat)
	if level >= 4:
		# Ailes dorées déployées de chaque côté de l'enseigne.
		for sx in [-1.0, 1.0]:
			for k in 3:
				var wing_len := 0.62 - 0.10 * float(k)
				PropFactory.box(root, Vector3(wing_len, 0.10, 0.09), Vector3(float(sx) * (2.30 + wing_len * 0.42), 0.40 - 0.13 * float(k), -0.06), COL_GOLD, Vector3(0, 0, float(sx) * (16.0 + 7.0 * float(k))), gold_mat, "ShopSignWing")
			PropFactory.sphere(root, 0.08, Vector3(float(sx) * 2.83, 0.30, -0.08), Color(0.62, 0.92, 1.0), Vector3.ONE, PropFactory.mat(Color(0.62, 0.92, 1.0), 2.2), "ShopSignWingLight")
	if level >= 6:
		# Couronne dorée à cinq pointes du Siège Social, au centre au-dessus du cadre.
		PropFactory.cyl(root, 0.10, 0.15, 0.12, Vector3(0, 0.70, -0.14), COL_GOLD, Vector3.ZERO, gold_mat, 14, "ShopCrownBase")
		for i in 5:
			var ang := deg_to_rad(-60.0 + 30.0 * float(i))
			var tip := Vector3(sin(ang) * 0.30, 0.76 + cos(ang) * 0.30, -0.14)
			PropFactory.cyl(root, 0.012, 0.05, 0.30, Vector3(tip.x * 0.5, 0.76 + (tip.y - 0.76) * 0.5, -0.14), COL_GOLD, Vector3(0, 0, -rad_to_deg(ang)), gold_mat, 8, "ShopCrownSpike")
			PropFactory.sphere(root, 0.062, tip, Color(1.0, 0.84, 0.40), Vector3.ONE, PropFactory.mat(Color(1.0, 0.82, 0.38), 1.5), "ShopCrownJewel")
		PropFactory.sphere(root, 0.095, Vector3(0, 0.88, -0.20), Color(1.0, 0.88, 0.50), Vector3.ONE, PropFactory.mat(Color(1.0, 0.84, 0.42), 1.6), "ShopCrownGem")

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

func _build_room_colliders() -> void:
	for room in game.c.rooms:
		var body := StaticBody3D.new()
		body.name = "RoomPick_" + str(room.id)
		body.position = Vector3(room.pos.x, 0.0, room.pos.y)
		body.collision_layer = 2
		body.collision_mask = 0
		body.set_meta("room_id", str(room.id))
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(13.9, 0.3, 7.9)
		shape.shape = box
		body.add_child(shape)
		add_child(body)

# ───────────────────────────── Extérieur ─────────────────────────────

func _build_exterior() -> void:
	street_lamp_mat = PropFactory.unique_mat(Color(1.0, 0.84, 0.58), 0.1)
	window_mat = PropFactory.unique_mat(Color(1.0, 0.84, 0.56), 0.05)
	headlight_mat = PropFactory.unique_mat(Color(0.95, 0.95, 0.85), 0.15)
	taillight_mat = PropFactory.unique_mat(Color(0.9, 0.18, 0.14), 0.4)
	# Carte épurée façon tycoon : un socle, un parvis, quelques arbres APK.
	# Plus de rue, de trafic, de piétons, de skyline ni de décor dense.
	_build_clean_ground()
	_build_shop_forecourt()
	_build_promenade_decor()
	_scatter_apk_greenery()

func _build_clean_ground() -> void:
	## Socle diorama unique : tranche sombre, pelouse verte et plaque de béton du complexe.
	var board := PropFactory.box(exterior_root, Vector3(92.0, 0.62, 64.0), Vector3(-2.5, -0.43, 6.0), Color(0.06, 0.10, 0.17))
	board.name = "MapBoard"
	var lawn := PropFactory.box(exterior_root, Vector3(91.2, 0.46, 63.2), Vector3(-2.5, -0.33, 6.0), Color(0.17, 0.47, 0.25))
	lawn.name = "MapLawn"
	# Bandes de tonte ton sur ton : rythment la pelouse sans bruit visuel.
	for i in 11:
		var bx := -44.0 + float(i) * 8.0
		var band_col := Color(0.21, 0.53, 0.29) if i % 2 == 0 else Color(0.14, 0.43, 0.22)
		PropFactory.box(exterior_root, Vector3(8.0, 0.02, 62.6), Vector3(bx, -0.095, 6.0), band_col)

func _build_promenade_decor() -> void:
	## Esplanade, allée, placette à fontaine et coin détente devant le complexe.
	## Décor statique sans collision, hors groupe grid_obstacles.
	var stone := Color(0.74, 0.70, 0.62)
	var stone_l := Color(0.80, 0.76, 0.68)
	var stone_d := Color(0.56, 0.52, 0.46)
	var amber := Color(0.96, 0.68, 0.22)
	var cyan := Color(0.20, 0.68, 0.86)
	# Esplanade claire devant l'atelier : la zone de passage des clients reste libre.
	PropFactory.box(exterior_root, Vector3(16.4, 0.11, 4.0), Vector3(1.2, -0.022, -7.75), stone)
	PropFactory.box(exterior_root, Vector3(16.4, 0.016, 0.18), Vector3(1.2, 0.040, -9.66), stone_d)
	PropFactory.box(exterior_root, Vector3(16.4, 0.016, 0.18), Vector3(1.2, 0.040, -5.84), stone_d)
	for ix in 9:
		var px := -5.8 + float(ix) * 1.75
		PropFactory.box(exterior_root, Vector3(1.55, 0.012, 3.6), Vector3(px, 0.038, -7.75), stone_l if ix % 2 == 0 else Color(0.70, 0.66, 0.58))
	for sx in [-6.65, 9.05]:
		PropFactory.box(exterior_root, Vector3(0.18, 0.018, 4.0), Vector3(float(sx), 0.041, -7.75), amber)
	# Allée chaude vers la placette et le fond du parc.
	PropFactory.box(exterior_root, Vector3(2.8, 0.11, 14.5), Vector3(10.2, -0.022, -13.5), stone)
	for iz in 7:
		PropFactory.box(exterior_root, Vector3(2.5, 0.012, 1.75), Vector3(10.2, 0.038, -7.4 - float(iz) * 1.95), stone_l if iz % 2 == 0 else Color(0.70, 0.65, 0.57))
	for sx in [8.84, 11.56]:
		PropFactory.box(exterior_root, Vector3(0.16, 0.018, 14.5), Vector3(float(sx), 0.041, -13.5), amber)
	_make_plaza_fountain(Vector3(17.0, 0.0, -14.0), stone, stone_l, stone_d, amber, cyan)
	# Coin détente sur terrasse bois à l'est de la placette.
	PropFactory.box(exterior_root, Vector3(6.4, 0.12, 4.2), Vector3(27.4, -0.018, -14.2), Color(0.62, 0.42, 0.24))
	for i in 7:
		PropFactory.box(exterior_root, Vector3(0.05, 0.014, 4.1), Vector3(24.5 + float(i) * 0.96, 0.046, -14.2), Color(0.46, 0.30, 0.17))
	PropFactory.box(exterior_root, Vector3(6.5, 0.020, 0.16), Vector3(27.4, 0.048, -12.12), amber)
	PropFactory.box(exterior_root, Vector3(6.5, 0.020, 0.16), Vector3(27.4, 0.048, -16.28), amber)
	_make_parasol_table(Vector3(25.9, 0.042, -13.5), Color(0.96, 0.48, 0.20), 15.0)
	_make_parasol_table(Vector3(28.9, 0.042, -15.0), cyan, -20.0)
	# Mobilier et plantations autour de la placette.
	_make_bench(Vector3(15.4, 0.04, -10.55), 0.0)
	_make_bench(Vector3(18.6, 0.04, -10.55), 0.0)
	_make_bench(Vector3(17.0, 0.04, -17.55), 180.0)
	for p in [[-5.1, -6.15, 1.5, 0.7, 0.42], [7.5, -6.15, 1.5, 0.7, 0.42], [12.5, -10.7, 1.8, 0.8, 0.46], [21.5, -10.7, 1.8, 0.8, 0.46], [12.5, -17.3, 1.8, 0.8, 0.46], [21.5, -17.3, 1.8, 0.8, 0.46], [23.4, -11.2, 1.4, 0.7, 0.42], [31.4, -11.2, 1.4, 0.7, 0.42]]:
		var on_esplanade: bool = float(p[1]) > -9.7 and float(p[0]) > -6.7 and float(p[0]) < 9.2
		_make_planter_bed(Vector3(float(p[0]), 0.03 if on_esplanade else -0.10, float(p[1])), float(p[2]), float(p[3]), float(p[4]), true)
	for fp in [[14.2, -20.2, 4.2, 2.4], [22.8, -20.0, 4.6, 2.4], [33.6, -7.6, 3.2, 3.0], [-14.0, -12.0, 3.6, 2.2], [-26.0, -12.5, 4.0, 2.4], [6.2, -13.0, 1.6, 3.0]]:
		_make_flower_patch(float(fp[0]), float(fp[1]), float(fp[2]), float(fp[3]))
	for b in [[12.2, -14.8, 0.9, true], [21.8, -13.6, 0.95, true], [17.0, -18.8, 0.8, false], [25.6, -17.6, 1.0, true], [8.2, -11.4, 0.8, true], [-8.5, -9.4, 0.8, false], [-15.5, -10.6, 0.9, true], [-24.5, -10.4, 0.95, false], [31.0, -18.2, 1.0, true], [36.0, -10.5, 0.9, true]]:
		_make_bush_cluster(float(b[0]), float(b[1]), float(b[2]), bool(b[3]))
	var front_trees := [[5.0, -15.8, 0.85, 1], [14.2, -22.4, 0.95, 2], [23.6, -22.6, 0.9, 3], [29.0, -12.0, 0.95, 4], [32.2, -5.6, 0.85, 5], [37.2, -14.5, 1.0, 6], [-10.5, -14.5, 0.9, 7], [-19.5, -16.5, 0.95, 8], [-29.0, -14.0, 0.9, 9], [-36.0, -18.5, 1.0, 10]]
	for front_tree in front_trees:
		var ft: Array = front_tree
		_make_rounded_tree(Vector3(float(ft[0]), -0.10, float(ft[1])), float(ft[2]), int(ft[3]))
	_make_street_lamp(12.9, -9.0, true, -0.10)
	_make_street_lamp(21.3, -9.0, true, -0.10)

func _make_plaza_fountain(center: Vector3, stone: Color, stone_l: Color, stone_d: Color, amber: Color, cyan: Color) -> void:
	## Placette ronde à fontaine : dallage concentrique coloré et bassin à deux vasques.
	PropFactory.cyl(exterior_root, 3.95, 3.95, 0.10, Vector3(center.x, -0.02, center.z), stone_d, Vector3.ZERO, null, 36)
	PropFactory.cyl(exterior_root, 3.65, 3.65, 0.09, Vector3(center.x, 0.012, center.z), stone, Vector3.ZERO, null, 36)
	PropFactory.cyl(exterior_root, 3.05, 3.05, 0.020, Vector3(center.x, 0.062, center.z), stone_l, Vector3.ZERO, null, 36)
	PropFactory.cyl(exterior_root, 2.88, 2.88, 0.022, Vector3(center.x, 0.066, center.z), amber, Vector3.ZERO, null, 36)
	PropFactory.cyl(exterior_root, 2.64, 2.64, 0.016, Vector3(center.x, 0.070, center.z), Color(0.72, 0.68, 0.61), Vector3.ZERO, null, 36)
	PropFactory.cyl(exterior_root, 1.95, 1.95, 0.018, Vector3(center.x, 0.074, center.z), cyan.lightened(0.30), Vector3.ZERO, null, 36)
	var water_mat := PropFactory.mat(Color(0.18, 0.72, 0.94), 0.35, 0.16, 0.0)
	PropFactory.cyl(exterior_root, 1.22, 1.30, 0.30, Vector3(center.x, 0.22, center.z), stone_d, Vector3.ZERO, null, 28)
	PropFactory.cyl(exterior_root, 1.28, 1.28, 0.09, Vector3(center.x, 0.40, center.z), amber, Vector3.ZERO, null, 28)
	PropFactory.cyl(exterior_root, 1.08, 1.08, 0.03, Vector3(center.x, 0.415, center.z), Color.WHITE, Vector3.ZERO, water_mat, 28)
	PropFactory.cyl(exterior_root, 0.24, 0.34, 0.62, Vector3(center.x, 0.72, center.z), stone_l, Vector3.ZERO, null, 16)
	PropFactory.cyl(exterior_root, 0.66, 0.34, 0.18, Vector3(center.x, 1.06, center.z), stone_l, Vector3.ZERO, null, 20)
	PropFactory.cyl(exterior_root, 0.54, 0.54, 0.03, Vector3(center.x, 1.155, center.z), Color.WHITE, Vector3.ZERO, water_mat, 20)
	PropFactory.cyl(exterior_root, 0.10, 0.14, 0.34, Vector3(center.x, 1.30, center.z), stone_l, Vector3.ZERO, null, 12)
	PropFactory.sphere(exterior_root, 0.16, Vector3(center.x, 1.54, center.z), Color(0.72, 0.92, 1.0), Vector3(1.0, 1.25, 1.0), water_mat)
	for i in 6:
		var a := TAU * float(i) / 6.0
		var jx := center.x + cos(a) * 0.42
		var jz := center.z + sin(a) * 0.42
		PropFactory.sphere(exterior_root, 0.055, Vector3(jx, 1.34 + 0.05 * float(i % 2), jz), Color(0.78, 0.94, 1.0), Vector3(1.0, 1.5, 1.0), water_mat)

func _make_parasol_table(pos: Vector3, canopy: Color, yaw_deg: float = 0.0) -> void:
	## Table ronde de terrasse avec parasol coloré et deux tabourets.
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	exterior_root.add_child(root)
	var white := Color(0.95, 0.94, 0.90)
	var metal := Color(0.28, 0.32, 0.38)
	PropFactory.cyl(root, 0.60, 0.60, 0.05, Vector3(0, 0.78, 0), white, Vector3.ZERO, null, 20)
	PropFactory.cyl(root, 0.06, 0.07, 0.74, Vector3(0, 0.40, 0), metal, Vector3.ZERO, null, 10)
	PropFactory.cyl(root, 0.30, 0.34, 0.05, Vector3(0, 0.04, 0), metal, Vector3.ZERO, null, 16)
	PropFactory.cyl(root, 0.035, 0.04, 2.35, Vector3(0, 1.20, 0), Color(0.36, 0.26, 0.18), Vector3.ZERO, null, 10)
	PropFactory.cyl(root, 0.06, 0.92, 0.46, Vector3(0, 2.30, 0), canopy, Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.03, 0.99, 0.10, Vector3(0, 2.07, 0), canopy.lightened(0.35), Vector3.ZERO, null, 12)
	PropFactory.sphere(root, 0.07, Vector3(0, 2.56, 0), Color(0.98, 0.84, 0.42))
	for i in 2:
		var a := PI * 0.5 + float(i) * PI
		var sx := cos(a) * 0.95
		var sz := sin(a) * 0.95
		PropFactory.cyl(root, 0.23, 0.25, 0.07, Vector3(sx, 0.48, sz), canopy if i == 0 else Color(0.98, 0.84, 0.42), Vector3.ZERO, null, 12)
		PropFactory.cyl(root, 0.045, 0.05, 0.44, Vector3(sx, 0.24, sz), metal, Vector3.ZERO, null, 8)

func _scatter_apk_greenery() -> void:
	## Arbres TV Empire rares, uniquement sur les bordures de la pelouse.
	var trees := [
		[-38.0, -7.5, "tv_channel01_exterior_tree_01", 3.6, 20.0],
		[-38.0, 10.0, "tv_channel01_exterior_tree_02", 3.2, 140.0],
		[-38.0, 27.5, "tv_channel01_exterior_tree_01", 3.9, 250.0],
		[24.2, -7.0, "tv_channel01_exterior_tree_02", 3.3, 60.0],
		[24.2, 10.0, "tv_channel01_exterior_tree_01", 3.8, 170.0],
		[24.2, 27.0, "tv_channel01_exterior_tree_02", 3.4, 300.0],
		[-20.0, 31.2, "tv_channel01_exterior_tree_02", 3.2, 90.0],
		[-4.0, 31.2, "tv_channel01_exterior_tree_01", 3.7, 210.0],
		[12.0, 31.2, "tv_channel01_exterior_tree_02", 3.3, 0.0],
	]
	for t in trees:
		var tree := APK.fitted_model("tv:" + str(t[2]), 0.0, 0.0, float(t[3]), float(t[4]))
		if tree == null:
			continue
		tree.position = Vector3(float(t[0]), -0.10, float(t[1]))
		exterior_root.add_child(tree)

func _add_map_layer(model_name: String, node_name: String) -> Node3D:
	## Ajoute une couche de carte Sculta telle quelle (coordonnees monde). null si le GLB manque.
	var layer := SC.raw(model_name)
	if layer == null:
		return null
	layer.name = node_name
	exterior_root.add_child(layer)
	return layer

func _scatter_map_props() -> void:
	## Mobilier dynamique de la carte Sculta : ardoise OUVERT, ratelier a velos, pots de fleurs
	## du parvis. Repli sur les anciens modeles si un GLB manque.
	var aframe := SC.fitted("aframe_sign", 0.0, 0.0, 0.97, 194.0)
	if aframe != null:
		aframe.position = Vector3(-5.6, 0.045, -4.62)
		exterior_root.add_child(aframe)
	else:
		_make_a_frame_sign(Vector3(-5.6, 0.045, -4.62), 14.0)
	var rack := SC.fitted("bike_rack", 0.0, 0.0, 1.0, 180.0)
	if rack != null:
		rack.position = Vector3(5.4, 0.045, -4.75)
		exterior_root.add_child(rack)
	else:
		_make_bike_parking(Vector3(5.4, 0.045, -4.62))
	for sx in [-1.92, 1.92]:
		var pot := SC.fitted("potted_plant", 0.0, 0.0, 0.94, 0.0)
		if pot != null:
			SC.apply_palette(pot, {"leaf": Color(0.26, 0.64, 0.35)})
			pot.position = Vector3(float(sx), 0.045, -4.70)
			exterior_root.add_child(pot)
		else:
			_place_apk_fit(exterior_root, "P00_flowerpot_02", 0.34, 0.34, 0.94, 0.0, Vector3(float(sx), 0.05, -4.70))

func _add_street_light(pos: Vector3, light_range: float = 10.5, attenuation: float = 1.15) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = Color(1.0, 0.82, 0.56)
	l.omni_range = light_range
	l.omni_attenuation = attenuation
	l.light_energy = 0.0
	l.shadow_enabled = false
	exterior_root.add_child(l)
	street_lights.append(l)

func _add_street_lights_and_labels() -> void:
	## Les luminaires sont dans map_street (Sculta) : on ne recree que les sources ponctuelles
	## (mêmes reglages que _make_street_lamp) et les textes lisibles (BUS, lignes, POSTE).
	for x in [-27.0, -15.0, -6.5, 3.0, 12.6, 26.0, 32.5]:
		_add_street_light(Vector3(float(x), 4.063, -8.75 - 1.02))
	for x in [-21.5, 4.0, 19.5, 33.5]:
		_add_street_light(Vector3(float(x), 4.063, -16.05 + 1.02))
	# Lumignon sous le toit de l'abribus (l'axe de la rue est deja couvert par le lampadaire a x = 12,6).
	_add_street_light(Vector3(12.75, 2.3, -6.85), 5.5, 1.3)
	var bus_lbl := PropFactory.label(exterior_root, "BUS", Vector3(15.15, 2.42, -6.56), Color(0.98, 0.98, 1.0), 0.0042, 48, false, false, "BusSignLabel")
	bus_lbl.rotation_degrees.y = 180.0
	bus_lbl.outline_size = 4
	var lignes := PropFactory.label(exterior_root, "LIGNES 12 · 34", Vector3(12.01, 1.973, -6.455), Color(0.98, 0.98, 1.0), 0.0019, 30, false, false, "BusStopLignes")
	lignes.rotation_degrees.y = 180.0
	lignes.outline_size = 2
	var poste := PropFactory.label(exterior_root, "POSTE", Vector3(-8.3, 0.72, -6.305), Color(0.96, 0.96, 0.9), 0.0026, 30, false, false, "MailboxLabel")
	poste.rotation_degrees.y = 180.0
	poste.outline_size = 3

func _build_ground() -> void:
	# Prairie de base, plus douce que l'ancien vert néon
	PropFactory.box(exterior_root, Vector3(92, 0.12, 100), Vector3(2, -0.16, 6), Color(0.21, 0.47, 0.26))
	# Parcelles d'herbe ton sur ton (grandes zones, dessus à -0.07)
	var patches := [
		[-29.0, 2.0, 12.0, 16.0, Color(0.25, 0.53, 0.29)], [-29.0, 20.0, 12.0, 18.0, Color(0.18, 0.43, 0.24)],
		[-30.0, 38.0, 14.0, 14.0, Color(0.24, 0.52, 0.28)], [31.5, 1.0, 13.0, 14.0, Color(0.19, 0.44, 0.25)],
		[32.0, 17.0, 13.0, 18.0, Color(0.26, 0.54, 0.29)], [31.0, 36.0, 14.0, 15.0, Color(0.20, 0.46, 0.26)],
		[-16.0, 34.0, 14.0, 8.0, Color(0.25, 0.53, 0.29)], [2.0, 37.0, 16.0, 10.0, Color(0.19, 0.44, 0.25)],
		[18.0, 35.0, 14.0, 8.0, Color(0.24, 0.52, 0.28)], [-10.0, -19.5, 12.0, 2.2, Color(0.25, 0.52, 0.28)],
		[22.0, -20.0, 14.0, 2.4, Color(0.20, 0.45, 0.25)],
	]
	for p in patches:
		PropFactory.box(exterior_root, Vector3(float(p[2]), 0.04, float(p[3])), Vector3(float(p[0]), -0.083, float(p[1])), p[4])

func _build_ground_cover() -> void:
	# Touffes d'herbe et fleurs sauvages en MultiMesh : habille les grands prés sans coût notable.
	var rng_g := RandomNumberGenerator.new()
	rng_g.seed = 918273
	var tuft_mesh := CylinderMesh.new()
	tuft_mesh.top_radius = 0.0
	tuft_mesh.bottom_radius = 0.14
	tuft_mesh.height = 0.30
	tuft_mesh.radial_segments = 4
	tuft_mesh.rings = 1
	var tuft_cols := [Color(0.17, 0.41, 0.22), Color(0.22, 0.50, 0.26), Color(0.28, 0.58, 0.29), Color(0.35, 0.65, 0.32)]
	var buckets: Array = [[], [], [], []]
	var flower_buckets: Array = [[], [], []]
	var flower_cols := [Color(1.0, 0.95, 0.85), Color(1.0, 0.82, 0.32), Color(0.98, 0.55, 0.70)]
	var tries := 0
	while (buckets[0].size() + buckets[1].size() + buckets[2].size() + buckets[3].size()) < 1150 and tries < 12000:
		tries += 1
		var x := rng_g.randf_range(-36.0, 40.0)
		var z := rng_g.randf_range(-20.0, 46.0)
		if z > -19.3 and z < -4.9:
			continue
		# Emprise réelle du complexe (rangée z=-4..4, bande z=4..12 à l'est de x=-21,
		# colonne est x=-7..21 au nord de z=12) : le coin nord-ouest et la pelouse ouest restent engazonnés.
		if (z > -6.0 and z < 4.1 and x > -35.5 and x < 21.5) or (z >= 4.1 and z < 12.3 and x > -21.2 and x < 21.5) or (z >= 12.3 and z < 28.5 and x > -7.5 and x < 21.5):
			continue
		buckets[rng_g.randi() % 4].append(Vector2(x, z))
	tries = 0
	while (flower_buckets[0].size() + flower_buckets[1].size() + flower_buckets[2].size()) < 230 and tries < 5000:
		tries += 1
		var fx := rng_g.randf_range(-35.0, 39.0)
		var fz := rng_g.randf_range(-19.0, 45.0)
		if fz > -19.3 and fz < -4.9:
			continue
		if (fz > -6.0 and fz < 4.1 and fx > -35.5 and fx < 21.5) or (fz >= 4.1 and fz < 12.3 and fx > -21.2 and fx < 21.5) or (fz >= 12.3 and fz < 28.5 and fx > -7.5 and fx < 21.5):
			continue
		flower_buckets[rng_g.randi() % 3].append(Vector2(fx, fz))
	for bi in 4:
		var pts: Array = buckets[bi]
		if pts.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = tuft_mesh
		mm.instance_count = pts.size()
		for i in pts.size():
			var p: Vector2 = pts[i]
			var s := rng_g.randf_range(0.75, 1.5)
			var basis := Basis(Vector3.UP, rng_g.randf_range(0.0, TAU)).scaled(Vector3(s * rng_g.randf_range(0.85, 1.35), s, s * rng_g.randf_range(0.85, 1.35)))
			mm.set_instance_transform(i, Transform3D(basis, Vector3(p.x, -0.10, p.y)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = PropFactory.mat(tuft_cols[bi], 0.0, 0.9)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		exterior_root.add_child(mi)
	var flower_mesh := SphereMesh.new()
	flower_mesh.radius = 0.055
	flower_mesh.height = 0.085
	flower_mesh.radial_segments = 8
	flower_mesh.rings = 4
	for bi in 3:
		var pts: Array = flower_buckets[bi]
		if pts.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = flower_mesh
		mm.instance_count = pts.size()
		for i in pts.size():
			var p: Vector2 = pts[i]
			var s := rng_g.randf_range(0.7, 1.25)
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(s, s * 0.8, s)), Vector3(p.x, -0.02, p.y)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = PropFactory.mat(flower_cols[bi], 0.15, 0.6)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		exterior_root.add_child(mi)

func _build_road_and_sidewalks() -> void:
	# Route : asphalte avec rustines discrètes et traces d'usure
	PropFactory.box(exterior_root, Vector3(74, 0.08, 6.2), Vector3(2, -0.02, -12.35), Color(0.25, 0.29, 0.36))
	var patches := [[-18.0, 2.6, 5.5, 2.0, Color(0.22, 0.26, 0.33)], [1.5, -13.4, 6.0, 1.8, Color(0.28, 0.32, 0.39)], [16.0, -11.2, 4.0, 2.4, Color(0.22, 0.26, 0.33)], [29.0, -13.6, 5.0, 1.6, Color(0.28, 0.32, 0.39)]]
	for pa in patches:
		PropFactory.box(exterior_root, Vector3(float(pa[2]), 0.008, float(pa[3])), Vector3(float(pa[0]), 0.021, float(pa[1])), pa[4])
	# Bordures et caniveaux
	for zc in [-9.25, -15.55]:
		PropFactory.box(exterior_root, Vector3(72, 0.18, 0.24), Vector3(2, 0.02, zc), Color(0.84, 0.87, 0.90))
		PropFactory.box(exterior_root, Vector3(72, 0.03, 0.16), Vector3(2, 0.125, zc), Color(0.94, 0.96, 0.98))
	for zc in [-9.62, -15.38]:
		PropFactory.box(exterior_root, Vector3(72, 0.012, 0.34), Vector3(2, 0.024, zc), Color(0.19, 0.22, 0.27))
	for i in 9:
		PropFactory.box(exterior_root, Vector3(0.9, 0.02, 0.30), Vector3(-30.0 + i * 8.0, 0.03, -9.62), Color(0.10, 0.12, 0.15))
		PropFactory.box(exterior_root, Vector3(0.9, 0.02, 0.30), Vector3(-26.0 + i * 8.0, 0.03, -15.38), Color(0.10, 0.12, 0.15))
	# Trottoirs dallés (2 rangées de dalles par trottoir, joints visibles)
	_build_sidewalk_strip(-7.55, 3.4, 2)
	_build_sidewalk_strip(-16.85, 2.4, 2)
	# Marquage routier : ligne centrale discontinue, lignes de rive
	for i in 21:
		PropFactory.box(exterior_root, Vector3(1.05, 0.018, 0.12), Vector3(-32 + i * 3.3, 0.030, -12.35), Color(1.0, 0.80, 0.25))
	for zc in [-9.78, -14.92]:
		PropFactory.box(exterior_root, Vector3(72, 0.014, 0.07), Vector3(2, 0.029, zc), Color(0.88, 0.90, 0.93))
	# Passage piéton à x ≈ 8 + lignes d'arrêt et flèches de voie
	for i in 5:
		PropFactory.box(exterior_root, Vector3(0.55, 0.02, 5.5), Vector3(6.6 + i * 0.7, 0.032, -12.35), Color(0.92, 0.94, 0.96))
	PropFactory.box(exterior_root, Vector3(0.26, 0.02, 2.35), Vector3(5.0, 0.032, -11.05), Color(0.92, 0.94, 0.96))
	PropFactory.box(exterior_root, Vector3(0.26, 0.02, 2.35), Vector3(11.0, 0.032, -13.65), Color(0.92, 0.94, 0.96))
	for arrow in [[-0.8, -10.85, 1], [17.5, -13.75, -1]]:
		var ax: float = arrow[0]
		var az: float = arrow[1]
		var ad: float = arrow[2]
		PropFactory.box(exterior_root, Vector3(1.3, 0.018, 0.16), Vector3(ax, 0.032, az), Color(0.9, 0.92, 0.94))
		for side in [-1.0, 1.0]:
			PropFactory.box(exterior_root, Vector3(0.62, 0.018, 0.13), Vector3(ax + ad * 0.62, 0.032, az + side * 0.22), Color(0.9, 0.92, 0.94), Vector3(0, ad * side * 42.0, 0))
	# Plaques d'égout
	for mh in [[-6.0, -11.2], [16.0, -11.2], [24.0, -13.1]]:
		PropFactory.cyl(exterior_root, 0.38, 0.38, 0.025, Vector3(float(mh[0]), 0.028, float(mh[1])), Color(0.08, 0.09, 0.11), Vector3.ZERO, null, 16)
		PropFactory.cyl(exterior_root, 0.28, 0.28, 0.03, Vector3(float(mh[0]), 0.030, float(mh[1])), Color(0.16, 0.18, 0.21), Vector3.ZERO, null, 16)

func _build_sidewalk_strip(center_z: float, width: float, rows: int) -> void:
	PropFactory.box(exterior_root, Vector3(74, 0.10, width), Vector3(2, -0.01, center_z), Color(0.50, 0.54, 0.60))
	var row_h := width / float(rows)
	var cols := 44
	for r in rows:
		var tz := center_z - width * 0.5 + (float(r) + 0.5) * row_h
		for i in cols:
			var tx := -34.5 + float(i) * 1.70
			var shade := 0.63 + 0.032 * float((i * 3 + r * 5) % 3)
			var col := Color(shade, shade + 0.02, shade + 0.045)
			if (i + r) % 7 == 0:
				col = Color(0.59, 0.61, 0.65)
			PropFactory.box(exterior_root, Vector3(1.64, 0.014, row_h - 0.05), Vector3(tx, 0.036, tz), col)

func _build_shop_forecourt() -> void:
	# Repli procédural aligné sur map_ground.sculta : socle continu en trois blocs, parvis
	# continu de la boutique et de l'Accueil, rampe unique devant les parcelles ouest.
	var socle_col := Color(0.16, 0.18, 0.22)
	var socles := [
		["SocleRow0", Vector3(28.1, 0.09, 8.0), Vector3(-21.05, -0.055, 0.1)],
		["SoclePark2", Vector3(14.1, 0.09, 8.0), Vector3(-14.05, -0.055, 8.1)],
		["SocleEast", Vector3(28.1, 0.09, 32.0), Vector3(7.05, -0.055, 12.1)],
	]
	for s in socles:
		var socle := PropFactory.box(exterior_root, s[1], s[2], socle_col)
		socle.name = str(s[0])
	var fore_col := Color(0.55, 0.58, 0.62)
	var joint_col := Color(0.40, 0.44, 0.50)
	# Parvis de la boutique (x -6,9..9,3) et de l'Accueil (x 9,3..21,0), z -5,85..-4,05
	var forecourt := PropFactory.box(exterior_root, Vector3(16.2, 0.144, 1.8), Vector3(1.2, -0.028, -4.95), fore_col)
	forecourt.name = "FallbackForecourt"
	for jx in [-6.6, -4.8, -3.0, -1.95, 1.95, 3.75, 5.55, 7.35, 9.15]:
		PropFactory.box(exterior_root, Vector3(0.04, 0.010, 1.8), Vector3(float(jx), 0.049, -4.95), joint_col)
	PropFactory.box(exterior_root, Vector3(5.10, 0.004, 0.045), Vector3(-4.33, 0.056, -4.95), joint_col)
	PropFactory.box(exterior_root, Vector3(7.50, 0.004, 0.045), Vector3(5.53, 0.056, -4.95), joint_col)
	var apron := PropFactory.box(exterior_root, Vector3(11.7, 0.144, 1.8), Vector3(15.15, -0.028, -4.95), fore_col)
	apron.name = "FallbackAccueilApron"
	for i in 7:
		PropFactory.box(exterior_root, Vector3(0.04, 0.010, 1.8), Vector3(10.0 + float(i) * 1.75, 0.049, -4.95), joint_col)
	var apron_fill := PropFactory.box(exterior_root, Vector3(13.7, 0.144, 0.15), Vector3(14.15, -0.028, -3.975), fore_col)
	apron_fill.name = "FallbackApronFill"
	# Allée centrale claire et liserés cyan devant la porte de l'atelier
	PropFactory.box(exterior_root, Vector3(3.3, 0.014, 1.8), Vector3(0, 0.051, -4.95), Color(0.74, 0.76, 0.79))
	for sx in [-1.72, 1.72]:
		PropFactory.box(exterior_root, Vector3(0.11, 0.013, 1.8), Vector3(sx, 0.0505, -4.95), COL_ACCENT.darkened(0.0))
	for jx in [-1.1, 0.0, 1.1]:
		PropFactory.box(exterior_root, Vector3(0.045, 0.004, 0.625), Vector3(float(jx), 0.060, -4.3625), joint_col)
		PropFactory.box(exterior_root, Vector3(0.045, 0.004, 0.225), Vector3(float(jx), 0.060, -5.7375), joint_col)
	# Tapis de bienvenue devant la porte de l'atelier
	PropFactory.box(exterior_root, Vector3(2.6, 0.008, 0.95), Vector3(0, 0.062, -5.15), COL_NAVY)
	PropFactory.box(exterior_root, Vector3(2.2, 0.006, 0.64), Vector3(0, 0.069, -5.15), COL_NAVY.lightened(0.14))
	PropFactory.box(exterior_root, Vector3(2.2, 0.004, 0.07), Vector3(0, 0.068, -5.51), COL_ORANGE)
	PropFactory.box(exterior_root, Vector3(2.2, 0.004, 0.07), Vector3(0, 0.068, -4.79), COL_ACCENT)
	# Deux plantes en pot APK de part et d'autre de la porte, rien de plus sur le parvis.
	for sx in [-1.92, 1.92]:
		_place_apk_fit(exterior_root, "P00_flowerpot_02", 0.34, 0.34, 0.94, 0.0, Vector3(float(sx), 0.045, -4.70))
	# Rampe unique en enrobé devant les parkings et la livraison (x -35,2..-6,9), collée au complexe
	var ramp := PropFactory.box(exterior_root, Vector3(28.3, 0.145, 1.95), Vector3(-21.05, -0.0275, -4.875), Color(0.25, 0.29, 0.36))
	ramp.name = "FallbackRamp"
	var ramp_yellow := Color(1.0, 0.80, 0.25)
	for ex in [-6.965, -35.135]:
		PropFactory.box(exterior_root, Vector3(0.14, 0.012, 1.95), Vector3(float(ex), 0.051, -4.875), ramp_yellow)
	PropFactory.box(exterior_root, Vector3(28.3, 0.012, 0.12), Vector3(-21.05, 0.051, -5.79), ramp_yellow)

func _make_a_frame_sign(pos: Vector3, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	exterior_root.add_child(root)
	for side in [-1.0, 1.0]:
		PropFactory.box(root, Vector3(0.62, 0.92, 0.045), Vector3(0, 0.46, side * 0.19), Color(0.16, 0.13, 0.10), Vector3(side * 15.5, 0, 0))
	PropFactory.box(root, Vector3(0.50, 0.74, 0.02), Vector3(0, 0.47, -0.235), Color(0.10, 0.25, 0.19), Vector3(-15.5, 0, 0))
	var lbl := PropFactory.label(root, "OUVERT\nRÉPARATION\nEXPRESS", Vector3(0, 0.48, -0.262), Color(0.96, 0.95, 0.86), 0.0029, 30, false, false, "AFrameLabel")
	lbl.rotation_degrees.x = -15.5
	lbl.outline_size = 4
	PropFactory.box(root, Vector3(0.56, 0.035, 0.05), Vector3(0, 0.93, 0), Color(0.40, 0.28, 0.16))

func _make_bike_parking(pos: Vector3) -> void:
	# Deux vélos APK électriques et arceaux métalliques
	var rack := Node3D.new()
	rack.position = pos
	exterior_root.add_child(rack)
	for i in 3:
		var rx := -0.75 + i * 0.75
		PropFactory.box(rack, Vector3(0.06, 0.65, 0.06), Vector3(rx, 0.32, 0.18), Color(0.30, 0.34, 0.40))
		PropFactory.box(rack, Vector3(0.06, 0.65, 0.06), Vector3(rx, 0.32, -0.18), Color(0.30, 0.34, 0.40))
		PropFactory.box(rack, Vector3(0.06, 0.06, 0.42), Vector3(rx, 0.66, 0), Color(0.34, 0.38, 0.44))
	_place_apk_fit(rack, "P07_workshop_bicycle_bike_lvl_10_02", 0.24, 1.30, 0.92, 18.0, Vector3(0.18, 0.0, -0.10))
	_place_apk_fit(rack, "P07_workshop_bicycle_bike_lvl_09_02", 0.42, 1.22, 0.98, -14.0, Vector3(-0.62, 0.0, 0.08))

func _make_planter_bed(pos: Vector3, w: float, d: float, h: float, flowers: bool = true) -> void:
	var root := Node3D.new()
	root.position = pos
	exterior_root.add_child(root)
	PropFactory.box(root, Vector3(w, h, d), Vector3(0, h * 0.5, 0), Color(0.58, 0.61, 0.65))
	PropFactory.box(root, Vector3(w + 0.08, 0.07, d + 0.08), Vector3(0, h + 0.005, 0), Color(0.72, 0.75, 0.78))
	PropFactory.box(root, Vector3(w - 0.14, 0.05, d - 0.14), Vector3(0, h + 0.025, 0), Color(0.24, 0.17, 0.12))
	var rng_p := RandomNumberGenerator.new()
	rng_p.seed = int(pos.x * 173.0 + pos.z * 91.0) + 7
	var count := maxi(2, int(w / 0.42))
	var bush_names := ["plant_bushDetailed", "plant_bushLargeTriangle", "plant_bushTriangle", "plant_bushLarge"]
	var used_any := false
	for i in count:
		var bx := -w * 0.5 + 0.28 + float(i) * (w - 0.56) / float(maxi(1, count - 1))
		var bz := rng_p.randf_range(-d * 0.14, d * 0.14)
		var bush := KN.fitted("nature", str(bush_names[i % bush_names.size()]), w * 0.42, d * 0.95, 0.74, rng_p.randf_range(0.0, 360.0))
		if bush != null:
			bush.position = Vector3(bx, h - 0.02, bz)
			root.add_child(bush)
			used_any = true
		if flowers:
			for j in 2:
				var fname := str(["flower_yellowB", "flower_redB", "flower_purpleB", "flower_redA"][(i + j) % 4])
				var fl := KN.fitted("nature", fname, 0.0, 0.0, rng_p.randf_range(0.34, 0.46), rng_p.randf_range(0.0, 360.0))
				if fl != null:
					fl.position = Vector3(bx + rng_p.randf_range(-0.18, 0.18), h + 0.02, bz + rng_p.randf_range(-d * 0.16, d * 0.16))
					root.add_child(fl)
					used_any = true
	if used_any:
		return
	# Repli si les GLB manquent : anciennes touffes sphériques.
	var bush_cols := [Color(0.20, 0.54, 0.28), Color(0.27, 0.64, 0.33), Color(0.34, 0.71, 0.38)]
	for i in count:
		var bx := -w * 0.5 + 0.24 + float(i) * (w - 0.48) / float(maxi(1, count - 1))
		var bz := rng_p.randf_range(-d * 0.18, d * 0.18)
		var r := rng_p.randf_range(0.19, 0.27)
		PropFactory.sphere(root, r, Vector3(bx, h + 0.14 + r * 0.35, bz), bush_cols[i % 3], Vector3(1.0, 0.82, 0.95))
		if flowers:
			for j in 2:
				var fc: Color = [Color(1.0, 0.86, 0.35), Color(0.98, 0.56, 0.68), Color(0.96, 0.96, 0.92), Color(0.78, 0.56, 0.96)][(i + j) % 4]
				PropFactory.sphere(root, 0.045, Vector3(bx + rng_p.randf_range(-0.12, 0.12), h + 0.26 + r * 0.4, bz + rng_p.randf_range(-0.09, 0.09)), fc)

func _make_hedge_block(pos: Vector3, length: float, depth: float, height: float, flowers: bool = false, along_z: bool = false) -> void:
	var root := Node3D.new()
	root.position = pos
	exterior_root.add_child(root)
	var sx := depth if along_z else length
	var sz := length if along_z else depth
	PropFactory.box(root, Vector3(sx, height, sz), Vector3(0, height * 0.5, 0), Color(0.20, 0.49, 0.27))
	PropFactory.box(root, Vector3(sx + (0.0 if along_z else 0.06), 0.10, sz + (0.06 if along_z else 0.0)), Vector3(0, height + 0.02, 0), Color(0.27, 0.60, 0.32))
	var rng_h := RandomNumberGenerator.new()
	rng_h.seed = int(pos.x * 71.0 + pos.z * 37.0) + 11
	var steps := int(length / 0.55)
	var bush_names := ["plant_bushLarge", "plant_bushDetailed", "plant_bushTriangle"]
	var used_any := false
	for i in steps:
		var t := -length * 0.5 + 0.28 + float(i) * 0.55
		var off := rng_h.randf_range(-depth * 0.14, depth * 0.14)
		var p := Vector3(0, height - 0.26, t + off) if along_z else Vector3(t + off, height - 0.26, 0)
		var bush := KN.fitted("nature", str(bush_names[i % 3]), (depth * 1.25) if along_z else 0.0, 0.0 if along_z else (depth * 1.25), 0.82, rng_h.randf_range(0.0, 360.0))
		if bush != null:
			bush.position = p
			root.add_child(bush)
			used_any = true
		if flowers and i % 2 == 0:
			var fl := KN.fitted("nature", str(["flower_yellowB", "flower_redB", "flower_purpleB"][(i / 2) % 3]), 0.0, 0.0, 0.34, rng_h.randf_range(0.0, 360.0))
			if fl != null:
				fl.position = p + Vector3(rng_h.randf_range(-0.12, 0.12), 0.28, rng_h.randf_range(-0.12, 0.12))
				root.add_child(fl)
				used_any = true
	if used_any:
		return
	# Repli si les GLB manquent : anciennes sphères de feuillage.
	for i in steps:
		var t := -length * 0.5 + 0.26 + float(i) * 0.48
		var off := rng_h.randf_range(-depth * 0.2, depth * 0.2)
		var p := Vector3(0, height + 0.06, t + off) if along_z else Vector3(t + off, height + 0.06, 0)
		PropFactory.sphere(root, rng_h.randf_range(0.20, 0.27), p, [Color(0.24, 0.56, 0.29), Color(0.30, 0.64, 0.33), Color(0.35, 0.69, 0.36)][i % 3], Vector3(0.95, 0.55, 0.95))
		if flowers and i % 2 == 0:
			var fc: Color = [Color(1.0, 0.86, 0.35), Color(0.98, 0.56, 0.68), Color(0.96, 0.96, 0.92)][(i / 2) % 3]
			PropFactory.sphere(root, 0.05, p + Vector3(rng_h.randf_range(-0.12, 0.12), 0.12, rng_h.randf_range(-0.12, 0.12)), fc)

func _make_bush_cluster(x: float, z: float, sc: float, flowers: bool = false) -> void:
	## Bosquet de 3 buissons Kenney (Nature Kit) et fleurs sauvages optionnelles.
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = int(x * 131.0 + z * 57.0) + 3
	var names := ["plant_bushDetailed", "plant_bushLargeTriangle", "plant_bushTriangle", "plant_bushLarge"]
	var placed := false
	for i in 3:
		var ox := rng_b.randf_range(-0.42, 0.42) * sc
		var oz := rng_b.randf_range(-0.42, 0.42) * sc
		var bush := KN.fitted("nature", str(names[i % names.size()]), 0.0, 0.0, rng_b.randf_range(0.58, 0.84) * sc, rng_b.randf_range(0.0, 360.0))
		if bush != null:
			bush.position = Vector3(x + ox, -0.08, z + oz)
			exterior_root.add_child(bush)
			placed = true
		if flowers and i == 0:
			for j in 3:
				var fl := KN.fitted("nature", str(["flower_redB", "flower_yellowB", "flower_purpleB"][j]), 0.0, 0.0, 0.36 * sc, rng_b.randf_range(0.0, 360.0))
				if fl != null:
					fl.position = Vector3(x + rng_b.randf_range(-0.40, 0.40) * sc, -0.07, z + rng_b.randf_range(-0.40, 0.40) * sc)
					exterior_root.add_child(fl)
					placed = true
	if placed:
		return
	# Repli si les GLB manquent : anciennes sphères.
	var cols := [Color(0.19, 0.50, 0.27), Color(0.25, 0.59, 0.31), Color(0.32, 0.67, 0.35), Color(0.38, 0.72, 0.39)]
	for i in 3:
		var ox := rng_b.randf_range(-0.42, 0.42) * sc
		var oz := rng_b.randf_range(-0.42, 0.42) * sc
		var r := rng_b.randf_range(0.34, 0.52) * sc
		PropFactory.sphere(exterior_root, r, Vector3(x + ox, -0.10 + r * 0.68, z + oz), cols[i % 4], Vector3(1.0, 0.78, 1.0))
		if flowers and i == 0:
			for j in 4:
				var fc: Color = [Color(1.0, 0.86, 0.35), Color(0.98, 0.56, 0.68), Color(0.96, 0.96, 0.92), Color(0.78, 0.56, 0.96)][j]
				PropFactory.sphere(exterior_root, 0.055 * sc, Vector3(x + rng_b.randf_range(-0.4, 0.4) * sc, 0.06 + rng_b.randf_range(0.0, 0.25) * sc, z + rng_b.randf_range(-0.4, 0.4) * sc), fc)

func _make_rock_spots(x: float, z: float, sc: float, variant: int) -> void:
	## Rocher Kenney (Nature Kit, pierre grise moussue) accompagné d'un petit caillou.
	var picks := ["rock_largeA", "rock_largeC", "rock_largeE", "rock_largeB", "rock_largeD", "rock_largeF"]
	var rock := KN.fitted("nature", str(picks[absi(variant) % picks.size()]), 1.9 * sc, 1.8 * sc, 0.98 * sc, float((absi(variant) * 37) % 4) * 90.0)
	if rock != null:
		rock.position = Vector3(x, -0.09, z)
		exterior_root.add_child(rock)
		var pebble := KN.fitted("nature", "rock_smallH" if absi(variant) % 2 == 0 else "rock_smallD", 0.62 * sc, 0.62 * sc, 0.42 * sc, float((absi(variant) * 53) % 360))
		if pebble != null:
			pebble.position = Vector3(x + 0.78 * sc, -0.09, z + 0.28 * sc)
			exterior_root.add_child(pebble)
		return
	PropFactory.sphere(exterior_root, 0.42 * sc, Vector3(x, -0.10 + 0.22 * sc, z), Color(0.62, 0.60, 0.56), Vector3(1.15, 0.72, 0.95))

func _make_rounded_tree(pos: Vector3, sc: float = 1.0, variant: int = 0) -> Node3D:
	## Arbres TV Empire sur la promenade ; échelle uniforme et emprise limitée.
	## Les arbres restent purement visuels, sans collision ni obstacle de grille.
	var root := Node3D.new()
	root.name = "RoundTree"
	root.position = pos
	exterior_root.add_child(root)
	var v := absi(variant)
	var species := ["tree_oak", "tree_detailed", "tree_default", "tree_fat", "tree_oak_dark", "tree_thin", "tree_blocks", "tree_plateau"]
	var tree_name := str(species[v % species.size()])
	var tree_h := (3.55 + 0.28 * float(v % 3)) * sc
	var apk_tree_name := "tv:tv_channel01_exterior_tree_01" if v % 2 == 0 else "tv:tv_channel01_exterior_tree_02"
	var tree := APK.fitted_model(apk_tree_name, 2.8 * sc, 2.8 * sc, tree_h, float((v * 53) % 360))
	if tree == null:
		tree = KN.fitted("nature", tree_name, 0.0, 0.0, tree_h, float((v * 53) % 360))
	if tree != null:
		root.add_child(tree)
		return root
	PropFactory.cyl(root, 0.14 * sc, 0.20 * sc, 1.4 * sc, Vector3(0, 0.7 * sc, 0), Color(0.40, 0.27, 0.16), Vector3.ZERO, null, 9)
	PropFactory.sphere(root, 0.86 * sc, Vector3(0, 2.0 * sc, 0), Color(0.27, 0.62, 0.33), Vector3(1.0, 0.85, 1.0))
	PropFactory.sphere(root, 0.64 * sc, Vector3(0.42 * sc, 2.45 * sc, 0.1 * sc), Color(0.33, 0.70, 0.37), Vector3(1.0, 0.85, 1.0))
	PropFactory.sphere(root, 0.54 * sc, Vector3(-0.35 * sc, 2.35 * sc, -0.15 * sc), Color(0.36, 0.74, 0.40), Vector3(1.0, 0.85, 1.0))
	return root

func _make_pine(pos: Vector3, sc: float = 1.0) -> Node3D:
	## Conifère : pin Police Chief pour un tiers des arbres, sinon Kenney (Nature Kit) ;
	## repli en cônes étagés.
	var root := Node3D.new()
	root.name = "Pine"
	root.position = pos
	exterior_root.add_child(root)
	var species := ["tree_pineTallA_detailed", "tree_pineTallB_detailed", "tree_cone", "tree_pineTallC_detailed", "tree_pineRoundA", "tree_cone_dark"]
	var v := absi(int(pos.x * 13.0 + pos.z * 7.0))
	var pine: Node3D = null
	if v % 3 == 0:
		pine = APK.fitted_model("chief:props_city_plants_2", 0.0, 0.0, (4.3 + 0.35 * float(v % 3)) * sc, float((v * 47) % 360))
	if pine == null:
		pine = KN.fitted("nature", str(species[v % species.size()]), 0.0, 0.0, (4.3 + 0.35 * float(v % 3)) * sc, float((v * 47) % 360))
	if pine != null:
		root.add_child(pine)
		return root
	root.scale = Vector3.ONE * sc
	PropFactory.cyl(root, 0.13, 0.19, 1.5, Vector3(0, 0.75, 0), Color(0.42, 0.28, 0.17), Vector3.ZERO, null, 9)
	var tiers := [[1.75, 1.22, 1.85, Color(0.13, 0.47, 0.26)], [2.52, 1.00, 1.55, Color(0.17, 0.55, 0.29)], [3.20, 0.78, 1.35, Color(0.22, 0.63, 0.33)], [3.85, 0.54, 1.15, Color(0.28, 0.72, 0.38)]]
	for t in tiers:
		PropFactory.cyl(root, 0.02, float(t[1]), float(t[2]), Vector3(0, float(t[0]), 0), t[3], Vector3.ZERO, null, 9)
	return root

func _make_street_tree(x: float, z: float, sc: float = 1.0, variant: int = 0) -> void:
	## Arbre de trottoir dans un carré de terre bordé, sur le trottoir dallé.
	PropFactory.box(exterior_root, Vector3(1.15, 0.014, 1.15), Vector3(x, 0.047, z), Color(0.24, 0.18, 0.13))
	for bx in [-0.60, 0.60]:
		PropFactory.box(exterior_root, Vector3(0.09, 0.03, 1.30), Vector3(x + bx, 0.052, z), Color(0.46, 0.50, 0.56))
		PropFactory.box(exterior_root, Vector3(1.30, 0.03, 0.09), Vector3(x, 0.052, z + bx), Color(0.46, 0.50, 0.56))
	_make_rounded_tree(Vector3(x, 0.052, z), sc, variant)

func _make_street_lamp(x: float, z: float, south: bool = false, base_y: float = 0.043) -> void:
	## Réverbère urbain : mât fonte, bras cintré, lanterne à vitrage chaud et source omni.
	var dir := 1.0 if south else -1.0
	var root := Node3D.new()
	root.position = Vector3(x, base_y, z)
	exterior_root.add_child(root)
	var metal := Color(0.15, 0.18, 0.23)
	var metal_l := Color(0.22, 0.26, 0.32)
	PropFactory.cyl(root, 0.17, 0.24, 0.16, Vector3(0, 0.08, 0), metal, Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.12, 0.16, 0.34, Vector3(0, 0.33, 0), metal_l, Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.055, 0.085, 3.55, Vector3(0, 2.24, 0), metal, Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.10, 0.10, 0.08, Vector3(0, 4.02, 0), metal_l, Vector3.ZERO, null, 12)
	# Bras cintré en deux segments vers la chaussée
	PropFactory.box(root, Vector3(0.075, 0.075, 0.62), Vector3(0, 4.16, 0.24 * dir), metal, Vector3(-28.0 * dir, 0, 0))
	PropFactory.box(root, Vector3(0.075, 0.075, 0.58), Vector3(0, 4.34, 0.72 * dir), metal, Vector3(-8.0 * dir, 0, 0))
	PropFactory.box(root, Vector3(0.40, 0.10, 0.30), Vector3(0, 4.30, 1.02 * dir), metal_l)
	PropFactory.box(root, Vector3(0.46, 0.05, 0.36), Vector3(0, 4.36, 1.02 * dir), metal)
	PropFactory.box(root, Vector3(0.30, 0.035, 0.21), Vector3(0, 4.24, 1.02 * dir), Color.WHITE, Vector3.ZERO, street_lamp_mat)
	PropFactory.sphere(root, 0.09, Vector3(0, 4.20, 1.02 * dir), Color.WHITE, Vector3(1.0, 0.7, 1.0), street_lamp_mat)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 4.02, 1.02 * dir)
	l.light_color = Color(1.0, 0.82, 0.56)
	l.omni_range = 10.5
	l.omni_attenuation = 1.15
	l.light_energy = 0.0
	l.shadow_enabled = false
	root.add_child(l)
	street_lights.append(l)

func _make_traffic_light(pos: Vector3, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	exterior_root.add_child(root)
	PropFactory.box(root, Vector3(0.34, 0.12, 0.34), Vector3(0, 0.06, 0), Color(0.15, 0.17, 0.2))
	PropFactory.cyl(root, 0.055, 0.075, 3.1, Vector3(0, 1.55, 0), Color(0.16, 0.18, 0.22), Vector3.ZERO, null, 10)
	PropFactory.box(root, Vector3(0.30, 0.82, 0.26), Vector3(0, 3.12, 0.06), Color(0.08, 0.10, 0.12))
	var lens_mats: Array = []
	for i in 3:
		var col: Color = [Color(0.95, 0.22, 0.18), Color(0.95, 0.72, 0.22), Color(0.25, 0.82, 0.45)][i]
		var lens_mat := PropFactory.unique_mat(col, 0.03, 0.4)
		lens_mats.append(lens_mat)
		PropFactory.sphere(root, 0.075, Vector3(0, 3.36 - i * 0.24, 0.20), col, Vector3.ONE, lens_mat)
	traffic_lights.append(lens_mats)

func _make_bench(pos: Vector3, yaw_deg: float = 0.0) -> void:
	## Banc de promenade Hotel Empire, avec repli en lattes de bois si le modèle manque.
	## Décor sans collision, hors de la grille logique et du trajet d'entrée.
	var root := Node3D.new()
	root.name = "PlazaBench"
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	exterior_root.add_child(root)
	var apk_bench := APK.fitted_model("hotel:h1_exterior_bench", 1.85, 0.65, 1.00, 180.0)
	if apk_bench != null:
		root.add_child(apk_bench)
		return
	var wood := Color(0.62, 0.40, 0.22)
	var wood_l := Color(0.72, 0.50, 0.30)
	var iron := Color(0.16, 0.19, 0.24)
	for i in 4:
		PropFactory.box(root, Vector3(1.85, 0.055, 0.115), Vector3(0, 0.46, -0.20 + i * 0.125), wood if i % 2 == 0 else wood_l)
	for i in 3:
		PropFactory.box(root, Vector3(1.85, 0.115, 0.05), Vector3(0, 0.64 + i * 0.145, 0.29), wood if i % 2 == 0 else wood_l, Vector3(-10, 0, 0))
	for sx in [-0.78, 0.78]:
		PropFactory.box(root, Vector3(0.07, 0.45, 0.07), Vector3(sx, 0.225, -0.22), iron)
		PropFactory.box(root, Vector3(0.07, 0.45, 0.07), Vector3(sx, 0.225, 0.24), iron)
		PropFactory.box(root, Vector3(0.07, 0.07, 0.54), Vector3(sx, 0.45, 0.0), iron)
		PropFactory.box(root, Vector3(0.07, 0.56, 0.07), Vector3(sx, 0.72, 0.30), iron, Vector3(-10, 0, 0))
		PropFactory.box(root, Vector3(0.08, 0.05, 0.56), Vector3(sx, 0.70, 0.01), iron)

func _make_bin(x: float, z: float) -> void:
	## Corbeille publique : modèle Kenney (Furniture Kit), repli cylindrique.
	var korv := KN.fitted("furniture", "trashcan", 0.0, 0.0, 0.86, float(absi(int(x * 17.0)) % 360))
	if korv != null:
		korv.position = Vector3(x, 0.043, z)
		exterior_root.add_child(korv)
		return
	var root := Node3D.new()
	root.position = Vector3(x, 0.043, z)
	exterior_root.add_child(root)
	var body := Color(0.16, 0.36, 0.42)
	PropFactory.cyl(root, 0.20, 0.17, 0.62, Vector3(0, 0.33, 0), body, Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.22, 0.22, 0.08, Vector3(0, 0.66, 0), body.darkened(0.25), Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.16, 0.16, 0.03, Vector3(0, 0.70, 0), Color(0.06, 0.07, 0.09), Vector3.ZERO, null, 12)
	for i in 6:
		var a := TAU * float(i) / 6.0
		PropFactory.box(root, Vector3(0.035, 0.54, 0.035), Vector3(cos(a) * 0.19, 0.33, sin(a) * 0.19), body.lightened(0.18))
	PropFactory.box(root, Vector3(0.2, 0.16, 0.03), Vector3(0, 0.36, -0.19), Color(0.90, 0.92, 0.94))
	PropFactory.box(root, Vector3(0.12, 0.05, 0.035), Vector3(0, 0.36, -0.20), Color(0.20, 0.62, 0.42))

func _make_hydrant(x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.043, z)
	exterior_root.add_child(root)
	var red := Color(0.82, 0.20, 0.18)
	PropFactory.cyl(root, 0.15, 0.18, 0.10, Vector3(0, 0.05, 0), red.darkened(0.25), Vector3.ZERO, null, 10)
	PropFactory.cyl(root, 0.105, 0.125, 0.48, Vector3(0, 0.33, 0), red, Vector3.ZERO, null, 10)
	PropFactory.sphere(root, 0.125, Vector3(0, 0.58, 0), red.lightened(0.06), Vector3(1.0, 0.8, 1.0))
	PropFactory.cyl(root, 0.035, 0.05, 0.09, Vector3(0, 0.67, 0), Color(0.86, 0.76, 0.36), Vector3.ZERO, null, 8)
	for side in [-1.0, 1.0]:
		PropFactory.cyl(root, 0.055, 0.055, 0.10, Vector3(side * 0.15, 0.40, 0), red.darkened(0.1), Vector3(0, 0, 90), null, 8)
	PropFactory.cyl(root, 0.06, 0.06, 0.12, Vector3(0, 0.38, -0.13), red.darkened(0.15), Vector3(90, 0, 0), null, 8)
	PropFactory.box(root, Vector3(0.26, 0.05, 0.03), Vector3(0, 0.22, -0.115), Color(0.92, 0.92, 0.9))

func _make_mailbox(x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.043, z)
	exterior_root.add_child(root)
	var blue := Color(0.16, 0.40, 0.72)
	PropFactory.box(root, Vector3(0.09, 0.62, 0.09), Vector3(0, 0.31, 0), Color(0.20, 0.23, 0.28))
	PropFactory.box(root, Vector3(0.44, 0.34, 0.36), Vector3(0, 0.78, 0), blue)
	PropFactory.box(root, Vector3(0.48, 0.06, 0.40), Vector3(0, 0.98, 0), blue.darkened(0.2))
	PropFactory.box(root, Vector3(0.28, 0.045, 0.02), Vector3(0, 0.84, -0.185), Color(0.06, 0.08, 0.12))
	var lbl := PropFactory.label(root, "POSTE", Vector3(0, 0.72, -0.19), Color(0.96, 0.96, 0.9), 0.0026, 30, false, false, "MailboxLabel")
	lbl.rotation_degrees.y = 180.0
	lbl.outline_size = 3

func _make_bus_sign(x: float, z: float) -> void:
	## Panneau d'arrêt : GLB TV Empire Tycoon d'abord, sinon panneau procédural.
	var apk_sign := APK.fitted_model("tv:tv_channel01_exterior_bussign", 0.0, 0.0, 2.45, 180.0)
	if apk_sign != null:
		apk_sign.position = Vector3(x, 0.043, z)
		exterior_root.add_child(apk_sign)
		return
	var root := Node3D.new()
	root.position = Vector3(x, 0.043, z)
	exterior_root.add_child(root)
	PropFactory.cyl(root, 0.04, 0.05, 2.55, Vector3(0, 1.275, 0), Color(0.24, 0.27, 0.32), Vector3.ZERO, null, 10)
	PropFactory.box(root, Vector3(0.56, 0.56, 0.06), Vector3(0, 2.35, -0.02), Color(0.96, 0.97, 0.99))
	PropFactory.box(root, Vector3(0.48, 0.48, 0.07), Vector3(0, 2.35, -0.025), Color(0.12, 0.44, 0.82))
	var lbl := PropFactory.label(root, "BUS", Vector3(0, 2.37, -0.07), Color(0.98, 0.98, 1.0), 0.0042, 48, false, false, "BusSignLabel")
	lbl.rotation_degrees.y = 180.0
	lbl.outline_size = 4

func _make_bus_stop(x: float, z: float) -> void:
	## Abribus vitré : toit, paroi arrière, panneaux latéraux, banc et plan de lignes.
	var root := Node3D.new()
	root.name = "BusStop"
	root.position = Vector3(x, 0.043, z)
	exterior_root.add_child(root)
	var metal := Color(0.18, 0.22, 0.28)
	var glass := PropFactory.unique_mat(Color(0.62, 0.82, 0.95, 0.42), 0.0, 0.12)
	var roof_mat := Color(0.86, 0.45, 0.22)
	for px in [-1.36, 1.36]:
		PropFactory.box(root, Vector3(0.09, 2.46, 0.09), Vector3(px, 1.23, 0.52), metal)
		PropFactory.box(root, Vector3(0.09, 2.46, 0.09), Vector3(px, 1.23, -0.46), metal)
		PropFactory.box(root, Vector3(0.075, 0.075, 1.16), Vector3(px, 2.46, 0.03), metal)
	PropFactory.box(root, Vector3(3.04, 0.09, 1.34), Vector3(0, 2.50, 0.03), roof_mat)
	PropFactory.box(root, Vector3(3.10, 0.06, 0.10), Vector3(0, 2.55, -0.64), roof_mat.lightened(0.16))
	PropFactory.box(root, Vector3(1.1, 0.05, 0.9), Vector3(-0.7, 2.56, 0.0), Color.WHITE, Vector3.ZERO, glass)
	PropFactory.box(root, Vector3(2.66, 1.42, 0.05), Vector3(0, 1.42, 0.52), Color.WHITE, Vector3.ZERO, glass)
	PropFactory.box(root, Vector3(2.70, 0.08, 0.08), Vector3(0, 2.16, 0.52), metal)
	PropFactory.box(root, Vector3(2.70, 0.08, 0.08), Vector3(0, 0.72, 0.52), metal)
	for px in [-1.36, 1.36]:
		PropFactory.box(root, Vector3(0.045, 1.38, 0.96), Vector3(px, 1.42, 0.04), Color.WHITE, Vector3.ZERO, glass)
		PropFactory.box(root, Vector3(0.07, 0.07, 1.0), Vector3(px, 2.13, 0.04), metal)
		PropFactory.box(root, Vector3(0.07, 0.07, 1.0), Vector3(px, 0.74, 0.04), metal)
	# Banc intégré (assise face à la rue, -Z)
	for i in 3:
		PropFactory.box(root, Vector3(2.05, 0.055, 0.11), Vector3(0, 0.48, 0.05 - i * 0.12), Color(0.60, 0.38, 0.22) if i % 2 == 0 else Color(0.70, 0.48, 0.30))
	for sx in [-0.78, 0.78]:
		PropFactory.box(root, Vector3(0.07, 0.46, 0.07), Vector3(sx, 0.23, 0.27), metal)
		PropFactory.box(root, Vector3(0.07, 0.46, 0.07), Vector3(sx, 0.23, -0.22), metal)
		PropFactory.box(root, Vector3(0.07, 0.07, 0.52), Vector3(sx, 0.45, 0.03), metal)
	# Plan des lignes et panneau publicitaire sur la paroi arrière
	PropFactory.box(root, Vector3(0.86, 1.02, 0.04), Vector3(-0.74, 1.55, 0.48), Color(0.94, 0.96, 0.98))
	PropFactory.box(root, Vector3(0.86, 0.22, 0.05), Vector3(-0.74, 1.95, 0.475), Color(0.12, 0.44, 0.82))
	var l1 := PropFactory.label(root, "LIGNES 12 · 34", Vector3(-0.74, 1.95, 0.44), Color(0.98, 0.98, 1.0), 0.0019, 30, false, false, "BusStopLignes")
	l1.rotation_degrees.y = 180.0
	l1.outline_size = 2
	for i in 5:
		PropFactory.box(root, Vector3(0.62, 0.035, 0.02), Vector3(-0.74, 1.74 - i * 0.12, 0.455), Color(0.52, 0.58, 0.66))
	PropFactory.box(root, Vector3(0.62, 0.92, 0.04), Vector3(0.76, 1.55, 0.48), Color(0.96, 0.72, 0.30))
	PropFactory.box(root, Vector3(0.52, 0.30, 0.025), Vector3(0.76, 1.78, 0.455), Color(0.24, 0.46, 0.72))
	PropFactory.cyl(root, 0.18, 0.18, 0.03, Vector3(0.76, 1.36, 0.45), Color(0.88, 0.36, 0.30), Vector3(90, 0, 0), null, 16)

func _build_street_furniture() -> void:
	# Réverbères de rue : côté boutique (bras vers la rue, -Z) et côté sud (bras vers +Z)
	for x in [-27.0, -15.0, -6.5, 3.0, 12.6, 26.0, 32.5]:
		_make_street_lamp(x, -8.75, false)
	for x in [-21.5, 4.0, 19.5, 33.5]:
		_make_street_lamp(x, -16.05, true)
	# Arbres arrondis dans des fosses de trottoir
	var north_trees := [[-30.0, 1.05], [-11.0, 0.98], [10.6, 1.0], [21.4, 0.96], [35.5, 0.9]]
	for i in north_trees.size():
		_make_street_tree(float(north_trees[i][0]), -6.42, float(north_trees[i][1]), i + 1)
	var south_trees := [[-27.0, 0.86], [-15.0, 0.88], [-1.5, 0.84], [12.0, 0.88], [24.0, 0.86], [31.0, 0.82]]
	for i in south_trees.size():
		_make_street_tree(float(south_trees[i][0]), -16.12, float(south_trees[i][1]), i + 3)
	# Bancs, corbeilles, bornes d'incendie, boîte aux lettres
	_make_bench(Vector3(-17.4, 0.043, -6.5), 0.0)
	_make_bench(Vector3(-3.9, 0.043, -6.5), 0.0)
	_make_bench(Vector3(24.1, 0.043, -6.5), 0.0)
	_make_bin(-16.1, -6.46)
	_make_bin(-2.0, -6.46)
	_make_bin(15.85, -6.46)
	_make_bin(-24.0, -16.56)
	_make_bin(10.25, -16.56)
	_make_hydrant(-13.2, -8.62)
	_make_hydrant(28.7, -8.62)
	_make_mailbox(-8.3, -6.12)
	# Abribus et arrêt de bus (décalés à l'ouest de l'entrée vitrée de l'Accueil)
	_make_bus_stop(12.75, -6.88)
	_make_bus_sign(15.15, -6.42)
	# Bacs à fleurs sur les trottoirs
	for px in [-19.2, 19.3, 30.25]:
		_make_planter_bed(Vector3(px, 0.043, -6.28), 1.32, 0.54, 0.36, true)
	for px in [-9.0, 17.9, 27.6]:
		_make_planter_bed(Vector3(px, 0.043, -16.3), 1.32, 0.54, 0.36, true)

func _make_flower_patch(x: float, z: float, w: float, d: float) -> void:
	var rng_f := RandomNumberGenerator.new()
	rng_f.seed = int(x * 211.0 + z * 97.0) + 5
	PropFactory.box(exterior_root, Vector3(w, 0.025, d), Vector3(x, -0.080, z), Color(0.30, 0.24, 0.16))
	## Fleurs et petites touffes Kenney (Nature Kit) semées sur le carré de terre.
	var flower_names := ["flower_yellowB", "flower_redB", "flower_purpleB", "flower_redA", "flower_yellowA", "flower_purpleA"]
	var placed := false
	for i in 14:
		var fx := x + rng_f.randf_range(-w * 0.42, w * 0.42)
		var fz := z + rng_f.randf_range(-d * 0.42, d * 0.42)
		var fl := KN.fitted("nature", str(flower_names[i % flower_names.size()]), 0.0, 0.0, rng_f.randf_range(0.30, 0.46), rng_f.randf_range(0.0, 360.0))
		if fl != null:
			fl.position = Vector3(fx, -0.066, fz)
			exterior_root.add_child(fl)
			placed = true
	for i in 4:
		var bx := x + rng_f.randf_range(-w * 0.34, w * 0.34)
		var bz := z + rng_f.randf_range(-d * 0.34, d * 0.34)
		var bush := KN.fitted("nature", "plant_bushTriangle" if i % 2 == 0 else "plant_bushLargeTriangle", 0.0, 0.0, rng_f.randf_range(0.32, 0.46), rng_f.randf_range(0.0, 360.0))
		if bush != null:
			bush.position = Vector3(bx, -0.066, bz)
			exterior_root.add_child(bush)
			placed = true
	if placed:
		return
	# Repli si les GLB manquent : petites sphères colorées.
	var cols := [Color(1.0, 0.86, 0.35), Color(0.98, 0.56, 0.68), Color(0.96, 0.96, 0.92), Color(0.78, 0.56, 0.96), Color(0.96, 0.45, 0.36)]
	for i in 16:
		var fx := x + rng_f.randf_range(-w * 0.42, w * 0.42)
		var fz := z + rng_f.randf_range(-d * 0.42, d * 0.42)
		PropFactory.sphere(exterior_root, rng_f.randf_range(0.16, 0.24), Vector3(fx, -0.02, fz), [Color(0.24, 0.56, 0.29), Color(0.31, 0.64, 0.34)][i % 2], Vector3(1.0, 0.62, 1.0))
		PropFactory.sphere(exterior_root, rng_f.randf_range(0.042, 0.062), Vector3(fx + rng_f.randf_range(-0.09, 0.09), 0.08, fz + rng_f.randf_range(-0.09, 0.09)), cols[i % cols.size()])

func _build_landscaping() -> void:
	# Haies taillées autour du parc d'activités (côté ouest, est et nord)
	for hz in [17.0, 23.0]:
		_make_hedge_block(Vector3(-22.35, -0.10, hz), 6.0, 0.62, 0.66, hz == 23.0, true)
	for hz in [-0.8, 5.8, 12.4, 19.0, 25.6]:
		_make_hedge_block(Vector3(25.35, -0.10, hz), 6.0, 0.62, 0.66, hz == 5.8, true)
	for hx in [-18.6, -11.8, -5.0, 1.8, 14.4, 21.2]:
		_make_hedge_block(Vector3(hx, -0.10, 29.25), 6.2, 0.62, 0.66, hx == -5.0 or hx == 14.4, false)
	# Arbres : pré fleuri à l'ouest, bosquets à l'est et rideau d'arbres au nord
	var trees := [
		[-37.8, 16.0, 1.0, 1], [-36.5, 26.0, 1.1, 0],
		[-33.5, 15.0, 1.05, 1], [-26.5, 18.5, 1.0, 0], [-31.5, 23.5, 1.15, 0], [-25.6, 27.5, 0.9, 1],
		[-29.0, 32.0, 1.1, 0], [-34.0, 35.5, 1.0, 1], [-27.0, 38.5, 1.0, 0],
		[29.0, -1.5, 1.05, 0], [34.0, 2.5, 1.1, 1], [28.2, 6.5, 0.95, 0], [36.0, 10.5, 1.15, 0],
		[30.5, 14.5, 1.0, 0], [35.0, 19.0, 1.1, 1], [28.4, 23.0, 0.95, 0], [32.8, 27.5, 1.15, 0],
		[37.0, 31.5, 1.05, 1], [29.5, 35.5, 1.05, 0], [34.5, 39.5, 1.0, 0],
		[-18.0, 32.5, 1.15, 0], [-11.0, 36.0, 1.05, 1], [-4.5, 33.0, 1.1, 0], [2.5, 37.5, 1.15, 0],
		[10.5, 34.5, 1.0, 0], [16.5, 38.0, 1.1, 1], [23.0, 34.0, 1.0, 0], [5.0, 42.0, 1.25, 0],
		[-9.0, 41.5, 1.2, 1], [26.0, 42.0, 1.15, 0], [-22.0, 41.0, 1.1, 0], [38.0, 44.0, 1.2, 1],
	]
	for i in trees.size():
		var t: Array = trees[i]
		if int(t[3]) == 0:
			_make_rounded_tree(Vector3(float(t[0]), -0.10, float(t[1])), float(t[2]), i + 1)
		else:
			_make_pine(Vector3(float(t[0]), -0.10, float(t[1])), float(t[2]))
	# Arbres de devanture proches de la réserve (est du complexe)
	var front_trees := [[25.6, -4.9, 0.78], [25.7, 1.6, 0.74]]
	for i in front_trees.size():
		var ft: Array = front_trees[i]
		_make_rounded_tree(Vector3(float(ft[0]), -0.10, float(ft[1])), float(ft[2]), 37 + i)
	# Buissons fleuris
	var bushes := [
		[-37.8, 14.2, 0.9, false], [-32.0, 20.0, 1.0, false],
		[-24.8, 24.0, 0.9, true], [-33.0, 28.5, 1.05, false], [-28.0, 35.0, 1.0, true], [27.0, 2.0, 1.0, false],
		[31.5, 8.5, 0.95, true], [26.8, 12.5, 1.05, false], [34.0, 16.0, 1.0, false], [27.0, 20.5, 0.95, true],
		[33.5, 24.5, 1.0, false], [27.2, 31.0, 1.05, true], [35.5, 36.0, 1.0, false], [-15.0, 31.0, 1.0, true],
		[-1.0, 31.5, 0.95, false], [7.0, 31.2, 0.9, true], [19.0, 32.0, 1.0, true], [-6.0, 30.2, 0.85, false],
	]
	for b in bushes:
		_make_bush_cluster(float(b[0]), float(b[1]), float(b[2]), bool(b[3]))
	# Rochers APK
	var rocks := [[-38.0, 22.5, 0.9], [-24.3, 15.6, 1.05], [-31.0, 27.2, 0.95], [-26.0, 34.6, 1.0], [26.6, 0.5, 0.95], [33.0, 9.0, 1.0], [26.4, 17.3, 0.9], [34.6, 29.0, 1.05], [27.6, 36.8, 1.0], [12.8, 30.8, 0.9], [-12.4, 31.4, 0.95]]
	for i in rocks.size():
		var r: Array = rocks[i]
		_make_rock_spots(float(r[0]), float(r[1]), float(r[2]), i)
	# Massifs de fleurs sauvages
	for fp in [[-24.0, 21.0, 1.6, 2.2], [26.9, 4.2, 1.6, 2.4], [27.0, 18.6, 1.8, 2.6], [-9.0, 30.1, 2.4, 1.2], [17.0, 30.2, 2.6, 1.2]]:
		_make_flower_patch(float(fp[0]), float(fp[1]), float(fp[2]), float(fp[3]))

func _build_skyline() -> void:
	## Front bâti au nord : immeubles et tours Kenney (City Kit Commercial) à l'échelle,
	## puis une seconde rangée de tours pour la profondeur. Repli en boîtes si les GLB manquent.
	var near := [
		[-27.0, 9.2, 12.5, "building-j", 180.0],
		[-17.4, 8.8, 10.2, "building-f", 180.0],
		[-8.0, 8.8, 15.5, "building-skyscraper-a", 180.0],
		[1.4, 9.0, 11.5, "building-n", 180.0],
		[11.0, 8.8, 16.5, "building-skyscraper-b", 180.0],
		[20.5, 8.8, 11.2, "building-i", 180.0],
		[30.0, 9.0, 14.5, "building-m", 180.0],
		[39.0, 8.4, 9.8, "building-k", 180.0],
	]
	var near_cols := [Color(0.36, 0.55, 0.80), Color(0.88, 0.58, 0.40), Color(0.42, 0.67, 0.62), Color(0.72, 0.55, 0.82), Color(0.90, 0.70, 0.36), Color(0.40, 0.62, 0.84), Color(0.80, 0.48, 0.46), Color(0.45, 0.66, 0.54)]
	for bi in near.size():
		var b: Array = near[bi]
		var bx: float = b[0]
		var bw: float = b[1]
		var bh: float = b[2]
		var placed := _place_kenney_fit(exterior_root, "commercial", str(b[3]), bw, 7.8, bh, float(b[4]), Vector3(bx, -0.06, 41.0))
		if placed == null:
			var col: Color = near_cols[bi % near_cols.size()]
			PropFactory.box(exterior_root, Vector3(bw, bh, 6.2), Vector3(bx, bh * 0.5, 41.0), col)
			PropFactory.box(exterior_root, Vector3(bw + 0.24, 0.30, 6.4), Vector3(bx, bh + 0.12, 41.0), col.lightened(0.20))
	# Seconde rangée : tours plus hautes pour la profondeur de champ.
	var far := [
		[-31.0, 55.0, 23.0, "building-skyscraper-c"],
		[-19.0, 58.0, 27.0, "building-skyscraper-d"],
		[-7.0, 56.0, 20.0, "building-skyscraper-e"],
		[5.0, 59.0, 25.0, "building-skyscraper-b"],
		[17.0, 56.0, 21.0, "building-skyscraper-a"],
		[29.0, 58.0, 24.0, "building-skyscraper-c"],
		[40.0, 55.0, 19.0, "building-skyscraper-e"],
	]
	var far_cols := [Color(0.48, 0.60, 0.76), Color(0.56, 0.64, 0.78), Color(0.52, 0.62, 0.72), Color(0.60, 0.62, 0.78)]
	for i in far.size():
		var f: Array = far[i]
		var placed := _place_kenney_fit(exterior_root, "commercial", str(f[3]), 11.0, 0.0, float(f[2]), 180.0, Vector3(float(f[0]), -0.06, float(f[1])))
		if placed == null:
			var fcol: Color = far_cols[i % far_cols.size()]
			PropFactory.box(exterior_root, Vector3(10.5, float(f[2]), 8.0), Vector3(float(f[0]), float(f[2]) * 0.5, float(f[1])), fcol)
			PropFactory.box(exterior_root, Vector3(10.8, 0.4, 8.3), Vector3(float(f[0]), float(f[2]) + 0.2, float(f[1])), fcol.lightened(0.12))

func _make_vehicle(kind: int, color: Color, lane_z: float, dir: int, start_x: float, speed: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(start_x, 0.0, lane_z)
	root.rotation_degrees.y = 0.0 if dir > 0 else 180.0
	traffic_root.add_child(root)
	var length := 2.4
	var width := 1.12
	var body_h := 0.50
	var cabin_h := 0.42
	if kind == 1:
		length = 2.0
		body_h = 0.46
		cabin_h = 0.38
	elif kind == 2:
		length = 2.75
		width = 1.20
		body_h = 0.72
		cabin_h = 0.46
	elif kind == 3:
		length = 3.4
		width = 1.28
		body_h = 0.92
		cabin_h = 0.40
	var wheel_r := 0.27
	var body_y := 0.30 + body_h * 0.5
	PropFactory.box(root, Vector3(length * 0.94, body_h, width), Vector3(0, body_y, 0), color)
	PropFactory.box(root, Vector3(length * 0.96, 0.14, width + 0.02), Vector3(0, 0.34, 0), color.darkened(0.3))
	if kind == 3:
		PropFactory.box(root, Vector3(length * 0.84, cabin_h, width * 0.94), Vector3(-0.05, 0.30 + body_h + cabin_h * 0.45, 0), Color(0.10, 0.14, 0.19))
		PropFactory.box(root, Vector3(length * 0.86, 0.10, width), Vector3(-0.05, 0.30 + body_h + cabin_h + 0.03, 0), color.lightened(0.15))
		PropFactory.box(root, Vector3(0.06, 0.26, width * 0.72), Vector3(length * 0.48, 0.72, 0), Color(0.10, 0.14, 0.19))
	else:
		var cabin_len := length * (0.48 if kind != 2 else 0.52)
		var cab_x := -length * 0.06
		PropFactory.box(root, Vector3(cabin_len, cabin_h, width * 0.88), Vector3(cab_x, 0.30 + body_h + cabin_h * 0.42, 0), Color(0.11, 0.15, 0.21))
		PropFactory.box(root, Vector3(cabin_len * 0.86, 0.08, width * 0.84), Vector3(cab_x, 0.30 + body_h + cabin_h * 0.92, 0), color.lightened(0.12))
		PropFactory.box(root, Vector3(0.06, cabin_h * 0.62, width * 0.9), Vector3(cab_x + cabin_len * 0.5, 0.30 + body_h + cabin_h * 0.42, 0), color)
	var wheels: Array = []
	for wx in [-length * 0.31, length * 0.31]:
		for wz in [-width * 0.5, width * 0.5]:
			var wheel := Node3D.new()
			wheel.position = Vector3(wx, wheel_r, wz)
			root.add_child(wheel)
			PropFactory.cyl(wheel, wheel_r, wheel_r, 0.18, Vector3.ZERO, Color(0.06, 0.065, 0.075), Vector3(90, 0, 0), null, 12)
			# Branche claire sur la face extérieure : la rotation du pivot reste visible.
			var face_z := 0.094 if wz > 0.0 else -0.094
			PropFactory.box(wheel, Vector3(0.06, wheel_r * 1.5, 0.022), Vector3(0, 0, face_z), Color(0.62, 0.66, 0.70))
			wheels.append(wheel)
	# Phares et feux arrière
	for wz in [-width * 0.32, width * 0.32]:
		PropFactory.box(root, Vector3(0.055, 0.13, 0.22), Vector3(length * 0.475, 0.62 if kind != 3 else 0.72, wz), Color.WHITE, Vector3.ZERO, headlight_mat)
		PropFactory.box(root, Vector3(0.055, 0.11, 0.20), Vector3(-length * 0.475, 0.64 if kind != 3 else 0.74, wz), Color(0.9, 0.18, 0.14), Vector3.ZERO, taillight_mat)
	PropFactory.box(root, Vector3(0.08, 0.13, width * 0.95), Vector3(length * 0.49, 0.36, 0), Color(0.16, 0.18, 0.21))
	PropFactory.box(root, Vector3(0.08, 0.13, width * 0.95), Vector3(-length * 0.49, 0.36, 0), Color(0.16, 0.18, 0.21))
	vehicles.append({"node": root, "dir": dir, "cruise": speed, "v": speed, "x": start_x, "length": length, "wheels": wheels})

func _apk_vehicle_body(model_kind: String, sc: float = 1.0) -> Node3D:
	## Véhicule GLB des jeux décompilés (Police Chief, Idle Police), avant vers +X comme Kenney.
	## Renvoie null pour les types sans modèle (ambulance, livraison) : l'appelant garde Kenney.
	var model_name := ""
	var max_w := 4.5
	var max_d := 1.95
	var max_h := 1.42
	match model_kind:
		"sedan":
			model_name = "chief:vehicle_car_1"
		"taxi":
			model_name = "chief:vehicle_car_2"
		"luxury":
			model_name = "chief:lawmaker_car_1"
			max_w = 5.0
			max_d = 2.0
			max_h = 1.45
		"suv":
			model_name = "police:ps_01_obj_police_car_02_01"
			max_w = 4.8
			max_d = 2.0
			max_h = 1.58
		"van":
			model_name = "police:ps_01_obj_police_car_01_01"
			max_w = 4.8
			max_d = 2.0
			max_h = 1.88
		"hatch":
			model_name = "police:ps_01_car_01_01"
			max_w = 4.1
			max_h = 1.45
	if model_name == "":
		return null
	var wrapper := APK.fitted_model(model_name, max_w * sc, max_d * sc, max_h * sc, 90.0)
	if wrapper == null:
		return null
	wrapper.set_meta("model_size", APK.model_bounds(wrapper))
	wrapper.set_meta("wheels", [])
	return wrapper

func _make_kenney_vehicle(model_kind: String, lane_z: float, dir: int, start_x: float, speed: float, fallback_kind: int = 0, fallback_color: Color = Color(0.75, 0.3, 0.28)) -> void:
	## Véhicule : GLB APK (Police Chief, Idle Police) d'abord, sinon Kenney (Car Kit),
	## avec phares et feux arrière émissifs ; repli procédural si les GLB manquent.
	var body := _apk_vehicle_body(model_kind, 1.0)
	if body == null:
		body = KN.vehicle_model(model_kind)
	if body == null:
		_make_vehicle(fallback_kind, fallback_color, lane_z, dir, start_x, speed)
		return
	var root := Node3D.new()
	root.position = Vector3(start_x, 0.02, lane_z)
	root.rotation_degrees.y = 0.0 if dir > 0 else 180.0
	traffic_root.add_child(root)
	root.add_child(body)
	var size: Vector3 = body.get_meta("model_size", Vector3(2.6, 1.4, 1.5))
	var length := size.x
	var width := size.z
	var light_y := size.y * 0.58
	for wz in [-width * 0.27, width * 0.27]:
		PropFactory.box(root, Vector3(0.10, 0.11, 0.18), Vector3(length * 0.5 - 0.075, light_y, wz), Color.WHITE, Vector3.ZERO, headlight_mat)
		PropFactory.box(root, Vector3(0.10, 0.09, 0.16), Vector3(-length * 0.5 + 0.075, light_y + 0.04, wz), Color(0.9, 0.18, 0.14), Vector3.ZERO, taillight_mat)
	vehicles.append({"node": root, "dir": dir, "cruise": speed, "v": speed, "x": start_x, "length": length, "wheels": body.get_meta("wheels", [])})

func _park_vehicle(parent: Node3D, kind: String, local_pos: Vector3, yaw_deg: float = 90.0, sc: float = 1.0) -> Node3D:
	## Véhicule stationné (APK d'abord, sinon Kenney) : l'avant pointe vers +X avant rotation.
	## yaw 90° = avant vers -Z (sud), yaw -90° = avant vers +Z (nord).
	var body := _apk_vehicle_body(kind, sc)
	if body == null:
		body = KN.vehicle_model(kind, sc)
	if body == null:
		return null
	var holder := Node3D.new()
	holder.position = local_pos
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)
	holder.add_child(body)
	return holder

func _build_traffic() -> void:
	traffic_root = Node3D.new()
	traffic_root.name = "Traffic"
	exterior_root.add_child(traffic_root)
	# Même vitesse pour tous les véhicules d'une voie : aucun rattrapage ni superposition.
	_make_kenney_vehicle("sedan", -10.85, 1, -23.0, 5.2, 0, Color(0.80, 0.25, 0.22))
	_make_kenney_vehicle("delivery", -10.85, 1, -6.0, 5.2, 2, Color(0.86, 0.88, 0.9))
	_make_kenney_vehicle("van", -10.85, 1, 13.0, 5.2, 1, Color(0.22, 0.55, 0.82))
	_make_kenney_vehicle("taxi", -13.75, -1, 25.0, 4.9, 3, Color(0.88, 0.66, 0.22))
	_make_kenney_vehicle("hatch", -13.75, -1, 7.0, 4.9, 0, Color(0.25, 0.66, 0.56))
	_make_kenney_vehicle("suv", -13.75, -1, -11.0, 4.9, 1, Color(0.65, 0.40, 0.78))

func _build_pedestrians() -> void:
	pedestrians_root = Node3D.new()
	pedestrians_root.name = "Pedestrians"
	exterior_root.add_child(pedestrians_root)
	# Décalage latéral par piéton : deux piétons qui se croisent ne se superposent plus.
	var z_offsets := [-0.35, 0.0, 0.35, -0.25, 0.25]
	for i in 5:
		var node := CharacterVisual.new("pedestrian", 300 + i * 37, i % 2 == 1)
		var south := i >= 3
		var z := (-17.55 if south else -8.2) + float(z_offsets[i])
		var x := -20.0 + i * 10.3
		node.position = Vector3(x, 0.04 if not south else 0.0, z)
		var dir := 1 if i % 2 == 0 else -1
		node.rotation.y = -dir * PI * 0.5
		pedestrians_root.add_child(node)
		pedestrians.append({"node": node, "dir": dir, "speed": 0.9 + i * 0.14, "z": z})

# ───────────────────────────── Pièces ─────────────────────────────

func _sync_rooms(force: bool = false) -> void:
	if force:
		floor_markings.clear()
		for id in room_nodes.keys():
			if is_instance_valid(room_nodes[id]):
				# Retiré de l'arbre avant la libération différée : le nœud reconstruit garde son nom « Room_<id> ».
				rooms_root.remove_child(room_nodes[id])
				room_nodes[id].queue_free()
		room_nodes.clear()
	for room in game.c.rooms:
		if str(room.id) == "main_workshop":
			continue
		if room_nodes.has(room.id):
			continue
		var node := _build_room_node(room)
		rooms_root.add_child(node)
		room_nodes[room.id] = node

func _build_locked_room_shell(root: Node3D, accent: Color) -> void:
	## Repli procédural de coque de pièce verrouillée vide dans l'emprise stricte 14 × 8
	## (plinthe, dalle, murs clairs, bandeau d'accent) : le marquage au sol verrouillé
	## couvre ensuite toute la dalle (dessus de dalle à 0,103 m).
	var wall_dark := Color(0.30, 0.32, 0.34)
	var base_col := Color(0.60, 0.62, 0.62)
	var wall_col := Color(0.84, 0.82, 0.76)
	PropFactory.box(root, Vector3(13.9, 0.10, 7.9), Vector3(0, -0.05, 0), wall_dark)
	PropFactory.box(root, Vector3(13.9, 0.103, 7.9), Vector3(0, 0.0515, 0), base_col)
	PropFactory.box(root, Vector3(0.06, 0.004, 7.46), Vector3(0, 0.105, 0), wall_dark)
	for sx in [-3.365, 3.365]:
		PropFactory.box(root, Vector3(6.67, 0.004, 0.06), Vector3(sx, 0.105, 0), wall_dark)
	PropFactory.box(root, Vector3(14.0, 1.536, 0.20), Vector3(0, 0.871, 3.90), wall_col)
	PropFactory.box(root, Vector3(13.6, 0.22, 0.07), Vector3(0, 0.213, 3.765), wall_dark)
	PropFactory.box(root, Vector3(14.0, 0.18, 0.12), Vector3(0, 1.549, 3.74), accent)
	for sx in [-6.90, 6.90]:
		PropFactory.box(root, Vector3(0.20, 0.72, 7.60), Vector3(sx, 0.463, 0), wall_col)
	PropFactory.box(root, Vector3(14.0, 0.24, 0.20), Vector3(0, 0.223, -3.90), wall_col)
	for sx in [-6.88, 6.88]:
		PropFactory.box(root, Vector3(0.24, 0.10, 7.60), Vector3(sx, 0.873, 0), accent)

func _add_apk_room_shell(root: Node3D, room_id: String) -> bool:
	## Coque de salle TV Empire ajustée à l'emprise 14 × 8 m (murs clairs, sol et accents
	## d'origine). Verrouillée, la pièce garde cette coque vide et reçoit le marquage au sol.
	var model_key: String = str(APK_ROOM_SHELLS.get(room_id, ""))
	if model_key == "":
		return false
	var shell := APK.boxed_model("tv:" + model_key, 14.0, 8.0, 2.0, 0.0)
	if shell == null:
		return false
	shell.name = "ApkRoomShell"
	root.add_child(shell)
	_complete_apk_room_shell_walls(root, room_id)
	return true

func _complete_apk_room_shell_walls(root: Node3D, room_id: String) -> void:
	## Complète les coques TV Empire dont le GLB n'a que les murs sud et ouest (Bureau,
	## Salle de pause) : murs nord et est pleine hauteur dans la bande extérieure du sol.
	if not APK_ROOM_SHELL_WALL_FILL.has(room_id):
		return
	var wall_color: Color = APK_ROOM_SHELL_WALL_FILL[room_id]
	var cap_color := wall_color.lightened(0.10)
	var base_color := wall_color.darkened(0.22)
	# Mur nord (z = +4) et mur est (x = +7) : épaisseur 0,23 m, hauteur 2 m.
	PropFactory.box(root, Vector3(14.0, 2.0, 0.23), Vector3(0.0, 1.0, 3.885), wall_color)
	PropFactory.box(root, Vector3(0.23, 2.0, 7.77), Vector3(6.885, 1.0, -0.115), wall_color)
	# Plinthes et couronnement côté intérieur, alignés sur les murs d'origine.
	PropFactory.box(root, Vector3(13.80, 0.14, 0.03), Vector3(0.0, 0.19, 3.755), base_color)
	PropFactory.box(root, Vector3(0.03, 0.14, 7.54), Vector3(6.755, 0.19, -0.115), base_color)
	PropFactory.box(root, Vector3(14.0, 0.08, 0.25), Vector3(0.0, 1.96, 3.875), cap_color)
	PropFactory.box(root, Vector3(0.25, 0.08, 7.77), Vector3(6.875, 1.96, -0.115), cap_color)

func _build_room_node(room: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Room_" + str(room.id)
	root.position = Vector3(room.pos.x, 0.0, room.pos.y)
	var unlocked: bool = game.unlocked_rooms.has(room.id)
	var accent: Color = room.accent
	var exterior: bool = bool(room.exterior)
	if not unlocked:
		# Pièce non débloquée façon PET : coque vide normale + marquage au sol bleu
		# translucide à panneau turquoise, pictogramme et nom peint (aucun cadenas flottant).
		var room_id := str(room.id)
		if exterior:
			_build_lot_slab(root, room_id, accent, false)
			_build_locked_floor_marking(root, room, 0.148, true)
		elif _add_apk_room_shell(root, room_id):
			_build_locked_floor_marking(root, room, 0.145, false, true)
		else:
			var sc_locked: Node3D = SC.raw("room_locked")
			if sc_locked != null:
				root.add_child(sc_locked)
				SC.apply_palette(sc_locked, {"accent": {"color": accent, "roughness": 0.5}})
				_build_locked_floor_marking(root, room, 0.145, false)
			else:
				_build_locked_room_shell(root, accent)
				_build_locked_floor_marking(root, room, 0.108, false)
		return root
	# Pièce débloquée
	if exterior:
		_build_lot_slab(root, str(room.id), accent, true)
		return root
	# Coque de pièce TV Empire (APK), repli Sculta puis procédural.
	var floor_col: Color = room.floor
	var wall_col := Color(0.34, 0.40, 0.47).lerp(floor_col.lightened(0.2), 0.20)
	var apk_shell := _add_apk_room_shell(root, str(room.id))
	var shell: Node3D = null if apk_shell else SC.raw("room_shell")
	if apk_shell:
		pass
	elif shell != null:
		root.add_child(shell)
		SC.apply_palette(shell, {
			"floor_base": floor_col.darkened(0.55),
			"floor_a": {"color": floor_col.lightened(0.15), "metallic": 0.0, "roughness": 0.48},
			"floor_b": {"color": floor_col.lightened(0.05), "metallic": 0.0, "roughness": 0.48},
			"accent": {"color": accent.darkened(0.10), "roughness": 0.5},
			"accent_band": {"color": accent.darkened(0.05), "roughness": 0.5},
			"wall": {"color": wall_col, "roughness": 0.8},
			"wall_dark": {"color": wall_col.darkened(0.30), "roughness": 0.8},
		})
	else:
		# Repli procédural identique à room_shell.sculta : emprise stricte 14 × 8, plinthe,
		# dalle, damier 8 × 4, bordures d'accent, murs bas, plinthe murale et bandeau.
		var shell_wall_dark := wall_col.darkened(0.30)
		PropFactory.box(root, Vector3(13.9, 0.10, 7.9), Vector3(0, -0.05, 0), shell_wall_dark)
		PropFactory.box(root, Vector3(13.9, 0.103, 7.9), Vector3(0, 0.0515, 0), floor_col.darkened(0.55))
		var tile_a_mat := PropFactory.mat(floor_col.lightened(0.15), 0.0, 0.48)
		var tile_b_mat := PropFactory.mat(floor_col.lightened(0.05), 0.0, 0.48)
		for ix in 8:
			for iz in 4:
				var tx := -5.95 + float(ix) * 1.70
				var tz := -2.85 + float(iz) * 1.90
				var is_a := (ix + iz) % 2 == 0
				PropFactory.box(root, Vector3(1.56, 0.016, 1.76), Vector3(tx, 0.111, tz), Color.WHITE, Vector3.ZERO, tile_a_mat if is_a else tile_b_mat)
		for sx in [-6.765, 6.765]:
			PropFactory.box(root, Vector3(0.07, 0.020, 7.46), Vector3(sx, 0.113, 0), accent.darkened(0.10))
		PropFactory.box(root, Vector3(13.46, 0.020, 0.07), Vector3(0, 0.113, -3.765), accent.darkened(0.10))
		PropFactory.box(root, Vector3(14.0, 1.536, 0.20), Vector3(0, 0.871, 3.90), wall_col)
		PropFactory.box(root, Vector3(13.6, 0.22, 0.07), Vector3(0, 0.213, 3.765), shell_wall_dark)
		PropFactory.box(root, Vector3(14.0, 0.18, 0.12), Vector3(0, 1.549, 3.74), accent.darkened(0.05))
		for sx in [-6.90, 6.90]:
			PropFactory.box(root, Vector3(0.20, 0.72, 7.60), Vector3(sx, 0.463, 0), wall_col)
		PropFactory.box(root, Vector3(14.0, 0.24, 0.20), Vector3(0, 0.223, -3.90), wall_col)
		for sx in [-6.88, 6.88]:
			PropFactory.box(root, Vector3(0.24, 0.10, 7.60), Vector3(sx, 0.873, 0), accent.darkened(0.05))
	# Plaque de pièce vissée sur le mur nord (texte fixe, style enseigne).
	# Même pose que sur la coque Sculta : sous le bandeau d'accent, mur à z = 3,80.
	if not apk_shell:
		# Plaque et cadres muraux réservés aux coques de repli (Sculta / procédural).
		var room_name := str(room.name).to_upper()
		var plaque_w := clampf(room_name.length() * 0.17 + 0.75, 2.1, 5.4)
		var plaque_y := 1.05
		PropFactory.box(root, Vector3(plaque_w + 0.16, 0.62, 0.06), Vector3(0, plaque_y, 3.79), COL_TRIM.darkened(0.06))
		PropFactory.box(root, Vector3(plaque_w, 0.48, 0.06), Vector3(0, plaque_y, 3.73), COL_NAVY)
		PropFactory.box(root, Vector3(plaque_w, 0.06, 0.01), Vector3(0, plaque_y - 0.21, 3.695), accent.lightened(0.15))
		var plaque_label := PropFactory.label(root, room_name, Vector3(0, plaque_y + 0.02, 3.685), Color(0.95, 0.98, 1.0), 0.0046, 44, false, false, "RoomPlaque")
		plaque_label.rotation_degrees.y = 180.0
		plaque_label.outline_size = 4
		var art_models := ["P00_office_picture_02", "P08_maintenance_poster", "P07_visitroom_picture_06_lvl_04-05"]
		var art_pick := absi(str(room.id).hash()) % art_models.size()
		_place_apk_fit(root, str(art_models[art_pick]), 0.82, 0.09, 0.70, 180.0, Vector3(-4.95, 0.95, 3.75))
		_place_apk_fit(root, str(art_models[(art_pick + 1) % art_models.size()]), 0.82, 0.09, 0.70, 180.0, Vector3(4.95, 0.95, 3.75))
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.9, 0.2)
	l.light_color = Color(1.0, 0.90, 0.76).lerp(accent.lightened(0.25), 0.25)
	l.light_energy = 0.62
	l.omni_range = 10.0
	l.shadow_enabled = false
	root.add_child(l)
	# Décor fixe léger propre à la pièce (2 à 4 pièces APK, sans surcharge)
	_add_sparse_room_decor(root, str(room.id), accent)
	# Mobilier acheté (APK quand un modèle adapté existe, sinon procédural)
	var owned: Dictionary = game.room_items.get(room.id, {})
	for item in game.room_build_items(room.id):
		if not owned.has(item.id):
			continue
		var prop := _create_room_item_prop(item, game.room_item_level(str(room.id), str(item.id)))
		prop.position = Vector3(item.local.x, 0.12, item.local.y)
		root.add_child(prop)
	if not exterior:
		# La boutique principale (coque shop) garde ses propres tapis et son enseigne ;
		# le marquage au sol ne s'applique qu'aux pièces annexes débloquées.
		_build_room_floor_marking(root, room, accent, 0.145 if apk_shell else 0.135)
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

func _make_floor_picto(parent: Node3D, tex: Texture2D, pos: Vector3, size: float, rot: Vector3, priority: int, node_name: String, fallback_name: String, glyph_font_size: int, glyph_pixel_size: float, glyph_outline: int) -> Node3D:
	## Pictogramme de pièce posé au sol : texture d'icône APK en quad, ou étoile Label3D en repli.
	if tex != null:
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
	var glyph_lbl := Label3D.new()
	glyph_lbl.name = fallback_name
	glyph_lbl.text = "★"
	glyph_lbl.font_size = glyph_font_size
	glyph_lbl.pixel_size = glyph_pixel_size
	glyph_lbl.modulate = Color(0.98, 1.0, 1.0, 0.97)
	glyph_lbl.outline_size = glyph_outline
	glyph_lbl.outline_modulate = Color(0.03, 0.10, 0.14, 0.55)
	glyph_lbl.shaded = false
	glyph_lbl.double_sided = true
	glyph_lbl.no_depth_test = false
	glyph_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	glyph_lbl.position = pos
	glyph_lbl.rotation_degrees = rot
	glyph_lbl.render_priority = priority
	parent.add_child(glyph_lbl)
	return glyph_lbl

func _build_locked_floor_marking(root: Node3D, room: Dictionary, floor_y: float, is_lot: bool, apk_shell: bool = false) -> void:
	## Pièce non débloquée façon PET : sol teinté bleu nuit translucide, panneau turquoise
	## à coins blancs, pictogramme blanc de la pièce et nom peint au sol. Tout le gabarit est
	## exprimé en cases de la grille invisible et multiplié par cell_size (1 m actuellement) :
	## tapis 13 × 7 cases (12,8 × 6,8 pour les parcelles), halo 7 × 5, panneau 6 × 4 centré sur
	## le nœud de la pièce, plaque 2 × 2 centrée en (0, +1) case, coins aux angles du panneau,
	## pixels et taches de 0,5 case aux centres de cases, nom sur la ligne z = -1 case. Seuls
	## les décalages verticaux de superposition restent en mètres. Sur l'Accueil avec coque
	## APK, tout le marquage décale de 3 cases à gauche, hors du muret du comptoir. Aucun
	## cadenas ni prix flottant ; le marquage reste sous le nom LockedFloorMarking (hors
	## `floor_markings`, réservé aux pièces débloquées et à leurs coins d'inspection).
	var rid := str(room.get("id", ""))
	if rid == "":
		return
	var cell := 1.0
	if grid_config != null:
		cell = grid_config.sanitized_cell_size()
	var marking := Node3D.new()
	marking.name = "LockedFloorMarking"
	root.add_child(marking)
	var y := floor_y
	var half_w := (6.4 if is_lot else 6.5) * cell
	var half_d := (3.4 if is_lot else 3.5) * cell
	var mat := _make_floor_plane(marking, Vector2(half_w * 2.0, half_d * 2.0), Vector3(0, y, 0), Color(0.075, 0.20, 0.43, 0.78), "LockedFloorMat")
	var mat_override := mat.material_override as StandardMaterial3D
	if mat_override != null:
		mat_override.render_priority = 1
	var cx := 0.0
	if rid == "reception" and apk_shell:
		# Le muret du comptoir (coque APK tv_cleaners_zone_01) occupe le côté droit :
		# le marquage décale de 3 cases vers la gauche, la zone dégagée de la pièce.
		cx = float(RECEPTION_MARKING_OFFSET_CELLS) * cell
	_make_floor_rounded_rect(marking, 7.0 * cell, 5.0 * cell, 0.95 * cell, Vector3(cx, y + 0.006, 0.0), Color(0.22, 0.74, 0.66, 0.18), "LockedFloorHalo", 2)
	_make_floor_rounded_rect(marking, 6.0 * cell, 4.0 * cell, 0.62 * cell, Vector3(cx, y + 0.012, 0.0), Color(0.17, 0.57, 0.54, 0.66), "LockedFloorPanel", 3)
	# Petits pixels blancs aux centres des cases autour du panneau, comme sur la référence PET.
	var pixel_mat := _floor_gfx_material(Color(0.94, 1.0, 1.0, 0.86))
	pixel_mat.render_priority = 4
	var pixels := [[-4.5, 0.5, 0.30], [3.5, -0.5, 0.24], [-2.5, 2.5, 0.22], [2.5, 2.5, 0.26], [1.5, -2.5, 0.20], [-1.5, -2.5, 0.24]]
	for raw_px in pixels:
		var px: Array = raw_px
		_make_floor_plane(marking, Vector2(float(px[2]) * cell, float(px[2]) * cell), Vector3(float(px[0]) * cell, y + 0.016, float(px[1]) * cell), Color.WHITE, "LockedFloorPixel", pixel_mat)
	var green_mat := _floor_gfx_material(Color(0.32, 0.82, 0.62, 0.55))
	green_mat.render_priority = 4
	for gx in [-1.5, 1.5]:
		_make_floor_plane(marking, Vector2(0.5 * cell, 0.5 * cell), Vector3(cx + float(gx) * cell, y + 0.015, 1.5 * cell), Color.WHITE, "LockedFloorPatch", green_mat)
	# Coins blancs aux angles du panneau (nœuds de la grille).
	var frame := Node3D.new()
	frame.name = "LockedCornerFrame"
	marking.add_child(frame)
	var corner_col := Color(0.97, 1.0, 1.0, 0.94)
	var corner_mat := _floor_gfx_material(corner_col)
	corner_mat.render_priority = 4
	var hx := 3.0 * cell
	var hz := 2.0 * cell
	var arm := 0.70 * cell
	var thick := 0.11 * cell
	var fy := y + 0.020
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px := cx + float(sx) * hx
			var pz := float(sz) * hz
			_make_floor_box(frame, Vector3(arm, 0.02, thick), Vector3(px - float(sx) * (arm * 0.5 - thick * 0.5), fy, pz), corner_col, corner_mat)
			_make_floor_box(frame, Vector3(thick, 0.02, arm), Vector3(px, fy, pz - float(sz) * (arm * 0.5 - thick * 0.5)), corner_col, corner_mat)
	# Pictogramme blanc de la pièce, grand, sur une plaque 2 × 2 cases au-dessus du nom.
	var icon_tex: Texture2D = APK.icon_texture(APK.room_icon_key(rid))
	var icon_pos := Vector3(cx, y + 0.024, 1.0 * cell)
	_make_floor_rounded_rect(marking, 2.0 * cell, 2.0 * cell, 0.42 * cell, Vector3(cx, y + 0.018, 1.0 * cell), Color(0.42, 0.86, 0.82, 0.55), "LockedFloorPictoPlate", 4)
	_make_floor_picto(marking, icon_tex, icon_pos, 1.6 * cell, Vector3(-90, 180, 0), 5, "LockedFloorPicto", "LockedFloorPictoFallback", 160, 0.010 * cell, 4)
	# Nom de la pièce peint au sol, centré sur la ligne de grille z = -1 case, en blanc.
	var room_name := str(room.get("name", "")).to_upper()
	if room_name != "":
		var lbl := Label3D.new()
		lbl.name = "LockedFloorNameLabel"
		lbl.text = room_name
		lbl.font_size = 64
		lbl.pixel_size = clampf(4.2 / maxf(1.0, float(room_name.length()) * 0.62 * 64.0), 0.007, 0.011) * cell
		lbl.modulate = Color(0.98, 1.0, 1.0, 0.98)
		lbl.outline_size = 10
		lbl.outline_modulate = Color(0.03, 0.14, 0.20, 0.86)
		lbl.shaded = false
		lbl.double_sided = true
		lbl.no_depth_test = true
		lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.position = Vector3(cx, y + 0.028, -1.0 * cell)
		lbl.rotation_degrees = Vector3(-90, 180, 0)
		lbl.render_priority = 6
		marking.add_child(lbl)

func _build_room_floor_marking(root: Node3D, room: Dictionary, accent: Color, floor_y: float = 0.135) -> void:
	## Marquage au sol façon Prison Empire Tycoon : tapis translucide teinté, bordure blanche,
	## grand nom peint au sol et pictogramme de la pièce. Les coins blancs s'allument quand
	## la pièce est inspectée (panneau ouvert), comme le repère « BUANDERIE » de référence.
	var rid := str(room.get("id", ""))
	if rid == "":
		return
	var marking := Node3D.new()
	marking.name = "FloorMarking"
	root.add_child(marking)
	var y := floor_y
	var mat_z := -0.20
	var tint := accent.darkened(0.38).lerp(Color(0.06, 0.17, 0.22), 0.35)
	var mat_w := 9.44
	var mat_h := 4.76
	_make_floor_plane(marking, Vector2(mat_w, mat_h), Vector3(0, y, mat_z), Color(tint.r, tint.g, tint.b, 0.70), "FloorMat")
	# Bordure blanche en 4 bandes (pas de film blanc superposé au tapis), matériau partagé.
	var border_col := Color(0.96, 0.99, 1.0, 0.95)
	var border_mat := _floor_gfx_material(border_col)
	border_mat.render_priority = 1
	var bw := 0.16
	for sz in [-1.0, 1.0]:
		_make_floor_plane(marking, Vector2(mat_w + bw * 2.0, bw), Vector3(0, y + 0.004, mat_z + sz * (mat_h * 0.5 + bw * 0.5)), border_col, "FloorMatBorderH", border_mat)
	for sx in [-1.0, 1.0]:
		_make_floor_plane(marking, Vector2(bw, mat_h), Vector3(sx * (mat_w * 0.5 + bw * 0.5), y + 0.004, mat_z), border_col, "FloorMatBorderV", border_mat)
	# Position du nom et du pictogramme sur la zone de sol dégagée de la pièce :
	# l'accueil a son tapis de décor côté gauche, les autres pièces côté avant.
	var label_local := Vector2(0.6, 0.4)
	var picto_local := Vector2(0.6, 1.45)
	if rid == "reception":
		label_local = Vector2(-2.2, 0.0)
		picto_local = Vector2(-3.3, 0.9)
	var room_name := str(room.get("name", "")).to_upper()
	if room_name != "":
		var lbl := Label3D.new()
		lbl.name = "FloorNameLabel"
		lbl.text = room_name
		lbl.font_size = 64
		lbl.pixel_size = clampf(6.8 / maxf(1.0, float(room_name.length()) * 0.62 * 64.0), 0.006, 0.0085)
		lbl.modulate = Color(0.98, 1.0, 1.0, 0.98)
		lbl.outline_size = 6
		lbl.outline_modulate = Color(0.03, 0.10, 0.14, 0.78)
		lbl.shaded = false
		lbl.double_sided = true
		# Nom peint toujours lisible, comme le repère « BUANDERIE » de référence,
		# même si un tapis ou un meuble de la pièce passe devant.
		lbl.no_depth_test = true
		lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.position = Vector3(label_local.x, y + 0.02, label_local.y)
		lbl.rotation_degrees = Vector3(-90, 90, 0)
		# Priorité haute : le nom passe au-dessus du tapis translucide (sinon teinté par lui).
		lbl.render_priority = 3
		marking.add_child(lbl)
	var icon_tex: Texture2D = APK.icon_texture(APK.room_icon_key(rid))
	var picto_pos := Vector3(picto_local.x, y + 0.015, picto_local.y)
	_make_floor_picto(marking, icon_tex, picto_pos, 0.85, Vector3(-90, 90, 0), 2, "FloorPicto", "FloorPictoFallback", 96, 0.012, 5)
	var frame := Node3D.new()
	frame.name = "FocusFrame"
	frame.visible = _focus_room_id == rid
	marking.add_child(frame)
	var cx := picto_local.x
	var cz := picto_local.y
	var half := 0.62
	var arm := 0.38
	var thick := 0.07
	var col := Color(0.97, 1.0, 1.0, 0.92)
	var frame_mat := _floor_gfx_material(col)
	frame_mat.render_priority = 2
	var by := y + 0.022
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var px: float = cx + sx * half
			var pz: float = cz + sz * half
			_make_floor_box(frame, Vector3(arm, 0.02, thick), Vector3(px - sx * (arm * 0.5 - thick * 0.5), by, pz), col, frame_mat)
			_make_floor_box(frame, Vector3(thick, 0.02, arm), Vector3(px, by, pz - sz * (arm * 0.5 - thick * 0.5)), col, frame_mat)
	floor_markings[rid] = marking

func _set_floor_focus(focused_id: String) -> void:
	## Affiche les coins blancs du marquage au sol de la pièce inspectée uniquement.
	for rid in floor_markings.keys():
		var marking = floor_markings[rid]
		if marking == null or not is_instance_valid(marking):
			continue
		var frame := (marking as Node).get_node_or_null("FocusFrame") as Node3D
		if frame != null:
			frame.visible = str(rid) == focused_id

func _make_lot_sign(root: Node3D, pos: Vector3, text: String, color: Color) -> void:
	var sign_root := Node3D.new()
	sign_root.position = pos
	root.add_child(sign_root)
	PropFactory.cyl(sign_root, 0.04, 0.05, 2.15, Vector3(0, 1.075, 0), Color(0.24, 0.27, 0.32), Vector3.ZERO, null, 10)
	PropFactory.box(sign_root, Vector3(0.72, 0.72, 0.06), Vector3(0, 2.15, -0.03), Color(0.95, 0.97, 0.99))
	PropFactory.box(sign_root, Vector3(0.62, 0.62, 0.07), Vector3(0, 2.15, -0.035), color)
	var lbl := PropFactory.label(sign_root, text, Vector3(0, 2.16, -0.08), Color(0.98, 0.98, 1.0), 0.0055, 52, false, false, "LotSignLabel")
	lbl.rotation_degrees.y = 180.0
	lbl.outline_size = 4

func _make_cone(root: Node3D, pos: Vector3) -> void:
	## Cône de chantier Kenney (City Kit Roads), repli en cylindres.
	var model := KN.fitted("roads", "construction-cone", 0.56, 0.56, 0.62, 0.0)
	if model != null:
		model.position = pos
		root.add_child(model)
		return
	var cone := Node3D.new()
	cone.position = pos
	root.add_child(cone)
	PropFactory.box(cone, Vector3(0.36, 0.05, 0.36), Vector3(0, 0.025, 0), Color(0.16, 0.17, 0.19))
	PropFactory.cyl(cone, 0.035, 0.15, 0.48, Vector3(0, 0.29, 0), Color(0.96, 0.44, 0.14), Vector3.ZERO, null, 12)
	PropFactory.cyl(cone, 0.072, 0.092, 0.10, Vector3(0, 0.30, 0), Color(0.96, 0.96, 0.94), Vector3.ZERO, null, 12)

func _make_lot_planter(root: Node3D, pos: Vector3, accent: Color) -> void:
	PropFactory.box(root, Vector3(0.85, 0.40, 0.62), Vector3(pos.x, pos.y + 0.20, pos.z), Color(0.58, 0.61, 0.65))
	PropFactory.box(root, Vector3(0.93, 0.06, 0.70), Vector3(pos.x, pos.y + 0.42, pos.z), Color(0.72, 0.75, 0.78))
	PropFactory.box(root, Vector3(0.73, 0.04, 0.50), Vector3(pos.x, pos.y + 0.44, pos.z), Color(0.23, 0.17, 0.12))
	for i in 3:
		PropFactory.sphere(root, 0.24, Vector3(pos.x - 0.24 + float(i) * 0.24, pos.y + 0.56, pos.z + (float(i % 2) - 0.5) * 0.12), [Color(0.24, 0.58, 0.31), Color(0.31, 0.67, 0.35), Color(0.20, 0.52, 0.28)][i], Vector3(1.0, 0.8, 0.95))
		PropFactory.sphere(root, 0.048, Vector3(pos.x - 0.24 + float(i) * 0.24, pos.y + 0.72, pos.z - 0.06), [accent.lightened(0.2), Color(1.0, 0.86, 0.35), Color(0.98, 0.56, 0.68)][i])

func _build_lot_slab(root: Node3D, room_id: String, accent: Color, unlocked: bool) -> float:
	## Parcelles extérieures épurées : dalle de parking ou de livraison, sans véhicule.
	## Verrouillée, la parcelle ne peint ni lignes blanches ni bande jaune : le tapis bleu nuit
	## du marquage ne laisse rien transparaître. Renvoie la hauteur de référence (1,92 m).
	var is_parking := room_id.begins_with("parking")
	var base_col := Color(0.24, 0.27, 0.32) if is_parking else Color(0.36, 0.39, 0.43)
	PropFactory.box(root, Vector3(13.9, 0.14, 7.9), Vector3(0, 0.035, 0), accent.darkened(0.38 if unlocked else 0.48))
	# Dalle propre : parking (verrouillé ou non) et livraison.
	PropFactory.box(root, Vector3(13.3, 0.03, 7.3), Vector3(0, 0.095, 0), base_col if unlocked else base_col.darkened(0.22))
	if is_parking:
		if unlocked:
			# Lignes blanches des places, ligne centrale et bande jaune de rive :
			# masquées sous le marquage bleu nuit quand la parcelle est verrouillée.
			for i in 4:
				PropFactory.box(root, Vector3(5.75, 0.010, 0.10), Vector3(-3.575, 0.116, [-3.7, -1.225, 1.225, 3.7][i]), Color(0.88, 0.90, 0.93), Vector3.ZERO, null, "LotStallLine_%d" % i)
			PropFactory.box(root, Vector3(0.10, 0.010, 7.50), Vector3(-0.70, 0.116, 0.0), Color(0.88, 0.90, 0.93), Vector3.ZERO, null, "LotCenterLine")
			PropFactory.box(root, Vector3(0.45, 0.016, 7.3), Vector3(-6.42, 0.116, 0.0), Color(0.98, 0.74, 0.24), Vector3.ZERO, null, "LotYellowBand")
	else:
		if unlocked:
			# Bande jaune et bandes noires du quai : masquées sous le marquage bleu nuit verrouillé.
			PropFactory.box(root, Vector3(13.2, 0.022, 0.22), Vector3(0, 0.118, -3.42), Color(0.98, 0.74, 0.24), Vector3.ZERO, null, "LotDockStrip")
			for i in 9:
				PropFactory.box(root, Vector3(0.60, 0.012, 0.23), Vector3(-5.8 + float(i) * 1.45, 0.134, -3.42), Color(0.10, 0.11, 0.14), Vector3(0, 28, 0), null, "LotDockHatch_%d" % i)
			# Deux palettes et un carton APK suffisent à identifier la zone de livraison.
			_place_apk_fit(root, "P06_building_brick_pallet", 1.05, 0.95, 0.92, 0.0, Vector3(2.55, 0.11, 1.9))
			_place_apk_fit(root, "P00_building_cement_pallet_b", 1.0, 0.78, 0.70, 0.0, Vector3(2.5, 0.11, 0.45))
			_place_apk_fit(root, "police:ps_01_obj_box_big", 0.78, 0.74, 0.72, 12.0, Vector3(-1.8, 0.11, 1.6))
	return 1.92

func _add_construction_clutter(root: Node3D, room_id: String) -> void:
	## Cartons, barrière et cônes de chantier Kenney aux angles des bâtiments verrouillés.
	var seed_v := absi(room_id.hash())
	var corners := [Vector3(5.85, 0.11, -2.85), Vector3(-5.85, 0.11, 2.85), Vector3(5.85, 0.11, 2.85), Vector3(-5.85, 0.11, -2.85)]
	var c1: Vector3 = corners[seed_v % 4]
	var c2: Vector3 = corners[(seed_v + 2) % 4]
	var yaw := float((seed_v % 2) * 90)
	var box := KN.fitted("furniture", "cardboardBoxClosed", 0.92, 0.86, 0.88, yaw)
	if box != null:
		box.position = c1
		root.add_child(box)
		var box2 := KN.fitted("furniture", "cardboardBoxOpen" if seed_v % 2 == 0 else "cardboardBoxClosed", 0.68, 0.64, 0.60, yaw + 24.0)
		if box2 != null:
			box2.position = c1 + Vector3(-0.82 if c1.x > 0.0 else 0.82, 0.0, -0.52)
			root.add_child(box2)
	else:
		_place_apk_fit(root, "P06_building_brick_pallet", 0.76, 0.72, 0.72, yaw, c1)
	var fence := KN.fitted("roads", "construction-fence", 1.60, 0.50, 0.95, 90.0 + yaw)
	if fence != null:
		fence.position = c2 + Vector3(0.0, 0.0, 0.30)
		root.add_child(fence)
	_make_cone(root, Vector3(c2.x + (0.52 if c2.x > 0.0 else -0.52), 0.11, c2.z + 0.05))
	_make_cone(root, Vector3(c1.x + (-0.36 if c1.x > 0.0 else 0.36), 0.11, c1.z - 0.42))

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

func _add_sparse_room_decor(root: Node3D, room_id: String, accent: Color) -> void:
	## Décor fixe léger : tapis d'accent, liserés de sol et 2 à 4 pièces APK par salle.
	## Les coques TV Empire fournissent déjà murs, portes et sol.
	match room_id:
		"main_workshop":
			_make_room_rug(root, Vector3(0.0, 0, -2.55), 2.6, 1.15, Color(0.86, 0.44, 0.14), Color(1.0, 0.82, 0.32))
			_make_room_rug(root, Vector3(3.9, 0, 1.35), 3.2, 1.7, accent.darkened(0.40), accent.lightened(0.32))
			PropFactory.box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.55), accent.lightened(0.22))
			return
		"reception":
			_make_room_rug(root, Vector3(2.0, 0, -1.35), 4.6, 2.2, accent.darkened(0.38), accent.lightened(0.30))
			PropFactory.box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22))
			PropFactory.box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22))
			PropFactory.box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22))
		_:
			_make_room_rug(root, Vector3(0.0, 0, -1.45), 4.8, 2.2, accent.darkened(0.42), accent.lightened(0.30))
			PropFactory.box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22))
			PropFactory.box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22))
			PropFactory.box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22))
	match room_id:
		"reception":
			_place_plant_choice(root, "hotel:hq_construction_plant_02", 0.92, 0.92, 1.45, 25.0, Vector3(-5.9, 0.12, 2.95), Color(0.25, 0.63, 0.35), 0.95, 0)
			if _place_apk_fit(root, "hotel:hq_interior_armchair_2", 2.0, 0.94, 0.96, 180.0, Vector3(-3.9, 0.12, 3.25)) == null:
				_place_kenney_fit(root, "furniture", "loungeSofa", 2.0, 0.94, 0.96, 180.0, Vector3(-3.9, 0.12, 3.25))
			if _place_apk_fit(root, "police:ps_01_obj_bookcase_03", 1.05, 0.58, 1.86, 180.0, Vector3(4.4, 0.12, 3.35)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.58, 1.86, 180.0, Vector3(4.4, 0.12, 3.35))
			if _place_apk_fit(root, "hotel:hq_marketing_lowtable_01", 0.98, 0.62, 0.48, 0.0, Vector3(1.45, 0.12, -1.45)) == null:
				_place_kenney_fit(root, "furniture", "tableCoffeeGlass", 0.95, 0.62, 0.46, 0.0, Vector3(1.45, 0.12, -1.45))
		"office":
			_place_plant_choice(root, "hotel:h1_plant_1", 1.0, 1.0, 1.45, 30.0, Vector3(-6.0, 0.12, 2.9), Color(0.26, 0.64, 0.36), 0.88, 1)
			if _place_apk_fit(root, "police:ps_01_obj_labshelf_02", 1.55, 0.60, 1.86, 180.0, Vector3(-4.5, 0.12, 3.25)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosedWide", 1.62, 0.60, 1.86, 180.0, Vector3(-4.5, 0.12, 3.25))
			if _place_apk_uniform(root, "tv:tv_office_trophy_01", 0.34, 0.34, 0.44, 180.0, Vector3(-4.5, 1.98, 3.25)) == null:
				PropFactory.cyl(root, 0.07, 0.05, 0.24, Vector3(-4.5, 2.10, 3.25), COL_GOLD, Vector3.ZERO, null, 12)
		"break_room":
			_place_plant_choice(root, "police:ps_01_obj_plant_c_01", 0.92, 0.92, 1.35, 20.0, Vector3(-6.0, 0.12, 2.9), Color(0.27, 0.65, 0.37), 0.86, 2)
			if _place_apk_fit(root, "tv:tv_dressing_fridge_01_01", 1.0, 0.85, 2.02, 180.0, Vector3(5.85, 0.12, 3.05)) == null:
				_place_kenney_fit(root, "furniture", "kitchenFridgeLarge", 1.0, 0.85, 2.05, 180.0, Vector3(5.85, 0.12, 3.05))
			if _place_apk_uniform(root, "hotel:hq_construction_water", 0.52, 0.50, 0.52, 15.0, Vector3(4.7, 0.12, 2.6)) == null:
				PropFactory.box(root, Vector3(0.44, 0.28, 0.36), Vector3(4.7, 0.26, 2.6), Color(0.34, 0.62, 0.88))
			_place_apk_screen(root, "empire_show_comedy", 1.30, 0.78, Vector3(0.0, 1.32, 3.62))
		"showroom":
			_place_plant_choice(root, "hotel:h1_plant_1", 1.05, 1.05, 1.5, 20.0, Vector3(-6.0, 0.12, 2.95), Color(0.25, 0.66, 0.38), 0.95, 0)
			if _place_apk_fit(root, "police:ps_01_obj_sofa", 2.2, 0.95, 0.92, 180.0, Vector3(-3.8, 0.12, 3.25)) == null:
				_place_kenney_fit(root, "furniture", "loungeDesignSofa", 2.2, 0.95, 0.95, 180.0, Vector3(-3.8, 0.12, 3.25))
			_place_apk_screen(root, "empire_show_news", 1.36, 0.88, Vector3(2.0, 1.34, 3.62))
			_place_apk_screen(root, "empire_show_award", 1.36, 0.88, Vector3(4.1, 1.34, 3.62))
		"laboratory":
			_place_plant_choice(root, "hotel:h2_room_deco_lvl_03_plant", 0.92, 0.92, 1.35, 40.0, Vector3(-6.0, 0.12, 2.95), Color(0.24, 0.62, 0.36), 0.90, 1)
			if _place_apk_fit(root, "police:ps_01_obj_labshelf_02", 1.05, 0.58, 1.86, 180.0, Vector3(4.9, 0.12, 3.2)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.58, 1.86, 180.0, Vector3(4.9, 0.12, 3.2))
			if _place_apk_uniform(root, "hotel:hq_laboratory_weldingmachine", 0.55, 0.55, 0.92, 25.0, Vector3(6.0, 0.12, 2.0)) == null:
				_place_apk_fit(root, "P07_workshop_lab_science_lvl_09", 0.62, 0.55, 0.92, 25.0, Vector3(6.0, 0.12, 2.0))
		"premium_lab":
			_place_plant_choice(root, "hotel:h1_plant_1", 0.95, 0.95, 1.4, 0.0, Vector3(-6.0, 0.12, 2.95), Color(0.27, 0.62, 0.38), 0.9, 2)
			if _place_apk_fit(root, "police:ps_01_obj_locker_06_01", 0.92, 0.64, 1.86, 180.0, Vector3(5.1, 0.12, 3.2)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 0.92, 0.64, 1.86, 180.0, Vector3(5.1, 0.12, 3.2))
			_place_apk_screen(root, "empire_show_award", 1.20, 0.80, Vector3(0.6, 1.30, 3.62))
		"storage":
			_place_plant_choice(root, "police:ps_01_obj_plant_c_01", 0.86, 0.86, 1.25, 10.0, Vector3(-6.0, 0.12, 2.95), Color(0.26, 0.60, 0.34), 0.84, 0)
			if _place_apk_fit(root, "police:ps_01_obj_box_big", 0.92, 0.86, 0.88, 8.0, Vector3(-5.8, 0.12, 2.1)) == null:
				_place_kenney_fit(root, "furniture", "cardboardBoxClosed", 0.92, 0.86, 0.88, 8.0, Vector3(-5.8, 0.12, 2.1))
			if _place_apk_fit(root, "police:ps_01_obj_locker_06_01", 0.82, 0.64, 1.86, 180.0, Vector3(4.7, 0.12, 3.2)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 0.82, 0.64, 1.86, 180.0, Vector3(4.7, 0.12, 3.2))
			if _place_apk_fit(root, "chief:props_armory_cabinet_1_1", 0.98, 0.62, 1.86, 180.0, Vector3(5.9, 0.12, 3.25)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosedDoors", 0.98, 0.62, 1.86, 180.0, Vector3(5.9, 0.12, 3.25))

func _add_interior_room_fixed_decor(root: Node3D, room_id: String, accent: Color) -> void:
	## Décor fixe d'appoint par pièce débloquée : GLB des jeux décompilés (Hotel Empire,
	## Idle Police, TV Empire, Police Chief) puis Kenney (Furniture Kit) puis procédural.
	match room_id:
		"reception":
			# Accueil : espace intérieur intégré au complexe, sans entrée vitrée sur le parvis.
			_place_plant_choice(root, "hotel:hq_construction_plant_02", 0.92, 0.92, 1.45, 25.0, Vector3(-6.05, 0.12, 3.12), Color(0.25, 0.63, 0.35), 0.95, 0)
			_place_apk_fit(root, "P08_reception_deco_fountain", 0.52, 0.52, 1.26, 180.0, Vector3(6.05, 0.12, 3.05))
			if _place_apk_fit(root, "hotel:hq_interior_armchair_2", 2.0, 0.94, 0.96, 180.0, Vector3(-4.55, 0.12, 3.30)) == null:
				_place_kenney_fit(root, "furniture", "loungeSofa", 2.0, 0.94, 0.96, 180.0, Vector3(-4.55, 0.12, 3.30))
			if _place_apk_fit(root, "hotel:hq_marketing_lowtable_01", 0.82, 0.60, 0.50, 180.0, Vector3(-3.10, 0.12, 3.38)) == null:
				_place_kenney_fit(root, "furniture", "sideTable", 0.62, 0.5, 0.56, 180.0, Vector3(-3.10, 0.12, 3.38))
			if _place_apk_fit(root, "police:ps_01_obj_bookcase_03", 1.05, 0.58, 1.86, 180.0, Vector3(3.65, 0.12, 3.48)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.58, 1.86, 180.0, Vector3(3.65, 0.12, 3.48))
			if _place_apk_fit(root, "hotel:hq_construction_reception_keys_shelve", 0.95, 0.10, 0.55, 180.0, Vector3(-3.35, 1.12, 3.72)) == null:
				_place_apk_fit(root, "P00_office_picture_02", 0.72, 0.06, 0.52, 180.0, Vector3(-3.35, 1.12, 3.72))
			_make_room_rug(root, Vector3(0, 0, -1.3), 4.8, 2.1, accent.darkened(0.52), accent.lightened(0.12))
		"office":
			_place_plant_choice(root, "hotel:h1_plant_1", 1.0, 1.0, 1.45, 30.0, Vector3(-6.15, 0.12, 1.6), Color(0.26, 0.64, 0.36), 0.88, 1)
			if _place_apk_fit(root, "police:ps_01_obj_labshelf_02", 1.55, 0.60, 1.86, 180.0, Vector3(-5.55, 0.12, 3.50)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosedWide", 1.62, 0.60, 1.86, 180.0, Vector3(-5.55, 0.12, 3.50))
			if _place_apk_uniform(root, "tv:tv_office_trophy_01", 0.34, 0.34, 0.44, 180.0, Vector3(-5.55, 1.98, 3.50)) == null:
				PropFactory.box(root, Vector3(0.20, 0.05, 0.14), Vector3(-5.55, 2.01, 3.50), COL_GOLD)
				PropFactory.cyl(root, 0.07, 0.05, 0.20, Vector3(-5.55, 2.14, 3.50), COL_GOLD, Vector3.ZERO, null, 12)
			if _place_apk_uniform(root, "hotel:hq_management_lamp_02", 0.52, 0.52, 1.72, 0.0, Vector3(5.95, 0.12, 3.10)) == null:
				_place_kenney_fit(root, "furniture", "lampRoundFloor", 0.42, 0.42, 1.72, 0.0, Vector3(5.95, 0.12, 3.10))
			if _place_apk_uniform(root, "tv:tv_dressing_trashcan_01", 0.44, 0.44, 0.70, 0.0, Vector3(6.2, 0.12, 2.2)) == null:
				_place_kenney_fit(root, "furniture", "trashcan", 0.42, 0.44, 0.72, 0.0, Vector3(6.2, 0.12, 2.2))
			if _place_apk_fit(root, "police:ps_01_obj_bulletinboard_lvl_01", 1.15, 0.08, 0.76, 180.0, Vector3(3.75, 1.02, 3.75)) == null:
				_place_apk_fit(root, "P08_maintenance_poster", 0.86, 0.05, 0.62, 180.0, Vector3(3.75, 1.10, 3.73))
			if _place_apk_uniform(root, "hotel:hq_management_coat_rack", 0.5, 0.5, 1.75, 20.0, Vector3(-6.1, 0.12, -0.1)) == null:
				var wood := Color(0.40, 0.26, 0.16)
				PropFactory.cyl(root, 0.24, 0.24, 0.04, Vector3(-6.1, 0.14, -0.1), wood, Vector3.ZERO, null, 12)
				PropFactory.cyl(root, 0.032, 0.032, 1.58, Vector3(-6.1, 0.94, -0.1), wood, Vector3.ZERO, null, 10)
				PropFactory.box(root, Vector3(0.40, 0.04, 0.04), Vector3(-6.1, 1.64, -0.1), wood)
				PropFactory.box(root, Vector3(0.04, 0.04, 0.34), Vector3(-6.1, 1.56, -0.1), wood)
			_make_room_rug(root, Vector3(0, 0, 0.45), 3.8, 2.5, accent.darkened(0.55), accent.lightened(0.12))
		"break_room":
			_place_plant_choice(root, "police:ps_01_obj_plant_c_01", 0.92, 0.92, 1.35, 20.0, Vector3(-6.1, 0.12, 3.0), Color(0.27, 0.65, 0.37), 0.86, 2)
			if _place_apk_fit(root, "tv:tv_dressing_fridge_01_01", 1.0, 0.85, 2.02, 180.0, Vector3(6.05, 0.12, 3.18)) == null:
				_place_kenney_fit(root, "furniture", "kitchenFridgeLarge", 1.0, 0.85, 2.05, 180.0, Vector3(6.05, 0.12, 3.18))
			if _place_apk_fit(root, "police:ps_01_obj_desk_04_01", 0.86, 0.82, 0.92, 180.0, Vector3(4.98, 0.12, 3.30)) == null:
				_place_kenney_fit(root, "furniture", "kitchenCabinetDrawer", 0.86, 0.82, 0.92, 180.0, Vector3(4.98, 0.12, 3.30))
			if _place_apk_uniform(root, "hotel:hq_construction_water", 0.52, 0.50, 0.52, 15.0, Vector3(5.85, 0.12, 2.30)) == null:
				PropFactory.box(root, Vector3(0.44, 0.28, 0.36), Vector3(5.85, 0.26, 2.30), Color(0.34, 0.62, 0.88))
				for wi in 3:
					PropFactory.cyl(root, 0.05, 0.055, 0.26, Vector3(5.75 + float(wi) * 0.10, 0.52, 2.30), Color(0.80, 0.92, 1.0), Vector3.ZERO, null, 10)
			_make_room_rug(root, Vector3(-0.3, 0, 1.0), 3.4, 2.4, accent.darkened(0.58), accent.lightened(0.14))
		"showroom":
			_place_plant_choice(root, "hotel:h1_plant_1", 1.05, 1.05, 1.5, 20.0, Vector3(-6.05, 0.12, 3.10), Color(0.25, 0.66, 0.38), 0.95, 0)
			_place_plant_choice(root, "police:ps_01_obj_plant_c_01", 0.9, 0.9, 1.35, -15.0, Vector3(6.05, 0.12, 3.12), Color(0.28, 0.68, 0.40), 0.84, 1)
			if _place_apk_fit(root, "police:ps_01_obj_sofa", 2.2, 0.95, 0.92, 180.0, Vector3(-4.65, 0.12, 3.34)) == null:
				_place_kenney_fit(root, "furniture", "loungeDesignSofa", 2.2, 0.95, 0.95, 180.0, Vector3(-4.65, 0.12, 3.34))
			if _place_apk_fit(root, "hotel:hq_management_table_01", 1.10, 0.85, 0.46, 0.0, Vector3(-4.65, 0.12, 2.38)) == null:
				_place_kenney_fit(root, "furniture", "tableCoffeeGlass", 1.10, 0.68, 0.46, 0.0, Vector3(-4.65, 0.12, 2.38))
			if _place_apk_uniform(root, "hotel:hq_management_lamp_02", 0.52, 0.52, 1.72, 0.0, Vector3(6.15, 0.12, 1.85)) == null:
				_place_kenney_fit(root, "furniture", "lampRoundFloor", 0.42, 0.42, 1.72, 0.0, Vector3(6.15, 0.12, 1.85))
			_make_room_rug(root, Vector3(0, 0, 0.55), 4.6, 3.0, accent.darkened(0.60), accent.lightened(0.16))
		"laboratory":
			_place_plant_choice(root, "hotel:h2_room_deco_lvl_03_plant", 0.92, 0.92, 1.35, 40.0, Vector3(-6.05, 0.12, 3.12), Color(0.24, 0.62, 0.36), 0.90, 1)
			if _place_apk_uniform(root, "hotel:hq_management_lamp_02", 0.5, 0.5, 1.72, 0.0, Vector3(-6.15, 0.12, 0.4)) == null:
				_place_kenney_fit(root, "furniture", "lampSquareFloor", 0.40, 0.40, 1.72, 0.0, Vector3(-6.15, 0.12, 0.4))
			if _place_apk_fit(root, "police:ps_01_obj_labshelf_02", 1.05, 0.58, 1.86, 180.0, Vector3(6.25, 0.12, 3.35)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.58, 1.86, 180.0, Vector3(6.25, 0.12, 3.35))
			if _place_apk_fit(root, "police:ps_01_obj_labfridge_lvl_02_01", 0.66, 0.72, 1.82, 180.0, Vector3(6.2, 0.12, 2.2)) == null:
				_place_kenney_fit(root, "furniture", "kitchenFridgeLarge", 0.80, 0.78, 1.82, 180.0, Vector3(6.2, 0.12, 2.2))
		"premium_lab":
			_place_plant_choice(root, "hotel:hq_construction_plant_02", 0.92, 0.92, 1.45, 60.0, Vector3(6.05, 0.12, 3.12), Color(0.30, 0.58, 0.48), 0.92, 2)
			if _place_apk_fit(root, "police:ps_01_obj_labshelf_02", 1.62, 0.60, 1.86, 180.0, Vector3(4.15, 0.12, 3.46)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosedWide", 1.62, 0.60, 1.86, 180.0, Vector3(4.15, 0.12, 3.46))
			if _place_apk_fit(root, "police:ps_01_obj_bookcase_03", 1.02, 0.58, 1.86, 180.0, Vector3(-6.05, 0.12, 3.44)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 1.02, 0.58, 1.86, 180.0, Vector3(-6.05, 0.12, 3.44))
			if _place_apk_uniform(root, "hotel:hq_laboratory_weldingmachine", 0.55, 0.55, 0.92, 25.0, Vector3(5.85, 0.12, 2.25)) == null:
				_place_apk_fit(root, "P07_workshop_lab_science_lvl_09", 0.62, 0.55, 0.92, 25.0, Vector3(5.85, 0.12, 2.25))
			_make_room_rug(root, Vector3(0.2, 0, 0.6), 3.2, 2.2, accent.darkened(0.58), accent.lightened(0.16))
		"storage":
			_place_plant_choice(root, "police:ps_01_obj_plant_c_01", 0.86, 0.86, 1.25, 10.0, Vector3(-6.15, 0.12, 3.12), Color(0.26, 0.60, 0.34), 0.84, 0)
			if _place_apk_fit(root, "police:ps_01_obj_box_big", 0.92, 0.86, 0.88, 8.0, Vector3(-6.3, 0.12, 2.3)) == null:
				_place_kenney_fit(root, "furniture", "cardboardBoxClosed", 0.92, 0.86, 0.88, 8.0, Vector3(-6.3, 0.12, 2.3))
			if _place_apk_fit(root, "tv:tv_maintenance_box_01_01", 0.72, 0.66, 0.62, -16.0, Vector3(-6.28, 0.12, 1.45)) == null:
				_place_kenney_fit(root, "furniture", "cardboardBoxOpen", 0.72, 0.66, 0.62, -16.0, Vector3(-6.28, 0.12, 1.45))
			if _place_apk_fit(root, "tv:tv_breakroom_box", 0.66, 0.62, 0.60, 30.0, Vector3(-6.3, 0.12, 0.65)) == null:
				_place_kenney_fit(root, "furniture", "cardboardBoxClosed", 0.66, 0.62, 0.62, 30.0, Vector3(-6.3, 0.12, 0.65))
			if _place_apk_fit(root, "police:ps_01_obj_locker_06_01", 0.82, 0.64, 1.86, 180.0, Vector3(4.85, 0.12, 3.05)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosed", 0.82, 0.64, 1.86, 180.0, Vector3(4.85, 0.12, 3.05))
			if _place_apk_fit(root, "chief:props_armory_cabinet_1_1", 0.98, 0.62, 1.86, 180.0, Vector3(5.95, 0.12, 3.15)) == null:
				_place_kenney_fit(root, "furniture", "bookcaseClosedDoors", 0.98, 0.62, 1.86, 180.0, Vector3(5.95, 0.12, 3.15))
			if _place_apk_uniform(root, "tv:tv_maintenance_broom_01_01", 0.30, 0.60, 1.32, 28.0, Vector3(3.85, 0.12, 3.25)) == null:
				PropFactory.cyl(root, 0.025, 0.025, 1.18, Vector3(3.86, 0.73, 3.25), Color(0.56, 0.37, 0.20), Vector3(0, 0, 16), null, 8)
				PropFactory.box(root, Vector3(0.26, 0.12, 0.20), Vector3(3.68, 0.18, 3.25), Color(0.86, 0.69, 0.30), Vector3(0, 0, 16))

func _create_shop_counter(sc: Vector3, color: Color, desk_level: int = 0) -> Node3D:
	## Comptoir d'accueil sur mesure : caisson laqué à panneaux, plan bois, cloche et bandeau lumineux.
	## La caisse améliorée ajoute un écran et une vitre à cadre doré (niveau 2), puis un second
	## écran et une grande arche dorée (niveau 3) qui dépasse la cloison de la coque Accueil (1,67 m).
	var root := Node3D.new()
	root.name = "ShopCounter"
	root.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	var w := 1.78 * clampf(sc.x, 1.0, 1.5)
	var d := 0.62
	root.set_meta("counter_w", w)
	root.set_meta("counter_d", d)
	PropFactory.box(root, Vector3(w + 0.10, 0.12, d), Vector3(0, 0.06, 0), COL_NAVY)
	PropFactory.box(root, Vector3(w, 0.74, d - 0.10), Vector3(0, 0.49, 0), color)
	for i in 4:
		var px := -w * 0.5 + (float(i) + 0.5) * w / 4.0
		PropFactory.box(root, Vector3(w / 4.0 - 0.10, 0.56, 0.03), Vector3(px, 0.49, -(d - 0.10) * 0.5 - 0.015), color.lightened(0.12))
		PropFactory.box(root, Vector3(w / 4.0 - 0.18, 0.035, 0.035), Vector3(px, 0.63, -(d - 0.10) * 0.5 - 0.035), COL_GOLD)
	PropFactory.box(root, Vector3(w + 0.14, 0.08, d + 0.14), Vector3(0, 0.90, 0), Color(0.76, 0.54, 0.32))
	PropFactory.box(root, Vector3(w + 0.16, 0.035, 0.07), Vector3(0, 0.95, -(d + 0.14) * 0.5), COL_NAVY.lightened(0.12))
	PropFactory.box(root, Vector3(w * 0.94, 0.04, 0.035), Vector3(0, 0.80, -(d - 0.10) * 0.5 - 0.03), Color.WHITE, Vector3.ZERO, PropFactory.mat(color.lightened(0.5), 1.5))
	# Cloche de réception, sous-main et chevalet
	PropFactory.cyl(root, 0.12, 0.14, 0.03, Vector3(-w * 0.28, 0.955, 0.04), COL_GOLD, Vector3.ZERO, null, 16)
	PropFactory.sphere(root, 0.075, Vector3(-w * 0.28, 1.02, 0.04), COL_GOLD, Vector3(1.0, 0.85, 1.0), PropFactory.mat(COL_GOLD, 0.7))
	PropFactory.box(root, Vector3(0.44, 0.015, 0.30), Vector3(w * 0.24, 0.947, 0.02), Color(0.86, 0.88, 0.92))
	PropFactory.box(root, Vector3(0.26, 0.02, 0.035), Vector3(w * 0.24, 0.985, -0.10), COL_GOLD, Vector3(-18, 0, 0))
	var gold_bright := PropFactory.mat(Color(0.92, 0.62, 0.16), 0.12, 0.36, 0.50)
	var led_bright := PropFactory.mat(Color(0.30, 0.78, 0.96), 1.6)
	if desk_level >= 1:
		# Caisse Moderne : second écran de caisse, vitre de protection à cadre doré, galon et liseré.
		_add_counter_screen(root, Vector3(w * 0.40, 0.94, 0.06), color)
		PropFactory.box(root, Vector3(w + 0.15, 0.032, 0.032), Vector3(0, 0.952, -(d + 0.14) * 0.5 - 0.018), COL_GOLD, Vector3.ZERO, PropFactory.mat(COL_GOLD, 0.4, 0.3, 0.7), "UpgradeCounterTopTrim")
		PropFactory.box(root, Vector3(w * 0.90, 0.022, 0.016), Vector3(0, 0.86, -(d + 0.14) * 0.5 - 0.035), color.lightened(0.45), Vector3.ZERO, PropFactory.mat(color.lightened(0.45), 1.8), "UpgradeCounterLed")
		var glass := PropFactory.unique_mat(Color(0.74, 0.90, 1.0, 0.22), 0.0, 0.08)
		PropFactory.box(root, Vector3(w * 0.52, 0.36, 0.025), Vector3(0, 1.14, -0.20), Color.WHITE, Vector3.ZERO, glass, "UpgradeCounterGlass")
		for sx in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.05, 0.50, 0.05), Vector3(float(sx) * w * 0.27, 1.19, -0.20), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterGlassPost")
		PropFactory.box(root, Vector3(w * 0.56, 0.05, 0.06), Vector3(0, 1.45, -0.20), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterGlassBeam")
		PropFactory.box(root, Vector3(w * 0.50, 0.025, 0.03), Vector3(0, 1.415, -0.205), color.lightened(0.45), Vector3.ZERO, led_bright, "UpgradeCounterGlassLed")
		for sx in [-1.0, 1.0]:
			PropFactory.sphere(root, 0.05, Vector3(float(sx) * w * 0.27, 1.50, -0.20), COL_GOLD.lightened(0.15), Vector3.ONE, PropFactory.mat(COL_GOLD, 1.3), "UpgradeCounterGlassFinial")
	if desk_level >= 2:
		# Caisse Haute Performance : deuxième écran et grande arche dorée « express ».
		# L'arche monte à ~3,3 m (plus haut que la cloison de 1,67 m de la coque Accueil) pour rester
		# lisible à la caméra par défaut.
		_add_counter_screen(root, Vector3(-w * 0.40, 0.94, 0.06), color)
		var arch_x := w * 0.5 + 0.11
		for sx in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.13, 1.27, 0.13), Vector3(float(sx) * arch_x, 1.575, 0.0), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchPost")
			PropFactory.box(root, Vector3(0.22, 0.09, 0.22), Vector3(float(sx) * arch_x, 0.985, 0.0), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchBase")
			PropFactory.sphere(root, 0.085, Vector3(float(sx) * 1.24, 2.43, 0.0), Color(0.35, 0.80, 0.98), Vector3.ONE, PropFactory.mat(Color(0.35, 0.80, 0.98), 1.5), "UpgradeCounterArchLight")
		PropFactory.box(root, Vector3(w + 0.48, 0.18, 0.18), Vector3(0, 2.30, 0.0), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchBeam")
		PropFactory.box(root, Vector3(w + 0.10, 0.055, 0.045), Vector3(0, 2.20, -0.095), Color(0.25, 0.74, 0.94), Vector3.ZERO, led_bright, "UpgradeCounterArchLed")
		PropFactory.box(root, Vector3(0.075, 0.24, 0.075), Vector3(0, 2.50, -0.03), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterArchStem")
		_add_sign_star(root, 0.0, 2.78, -0.03, 0.20, PropFactory.mat(Color(0.92, 0.68, 0.24), 0.8, 0.36, 0.50))
	return root

func _add_counter_screen(root: Node3D, pos: Vector3, color: Color) -> void:
	## Petit écran de caisse orienté vers la façade (-Z) : socle, mât, cadre sombre, dalle lumineuse.
	var dark := Color(0.08, 0.10, 0.13)
	PropFactory.box(root, Vector3(0.32, 0.05, 0.24), pos + Vector3(0, 0.025, 0), dark)
	PropFactory.box(root, Vector3(0.12, 0.14, 0.10), pos + Vector3(0, 0.12, -0.01), dark)
	PropFactory.box(root, Vector3(0.44, 0.30, 0.05), pos + Vector3(0, 0.30, 0.02), dark, Vector3(-8, 0, 0))
	PropFactory.box(root, Vector3(0.37, 0.23, 0.014), pos + Vector3(0, 0.30, -0.012), color.lightened(0.30), Vector3(-8, 0, 0), PropFactory.mat(color.lightened(0.30), 1.8))

func _create_office_desk() -> Node3D:
	## Bureau administratif : plateau bois, caissons laqués, tiroirs à poignées dorées.
	var root := Node3D.new()
	root.name = "OfficeDesk"
	var w := 1.88
	var d := 0.92
	var body := COL_NAVY.lightened(0.06)
	PropFactory.box(root, Vector3(w, 0.07, d), Vector3(0, 0.78, 0), Color(0.68, 0.46, 0.27))
	PropFactory.box(root, Vector3(w + 0.08, 0.04, d + 0.08), Vector3(0, 0.835, 0), Color(0.78, 0.56, 0.34))
	PropFactory.box(root, Vector3(0.46, 0.72, d - 0.14), Vector3(-w * 0.5 + 0.29, 0.38, 0), body)
	for i in 3:
		var ty := 0.21 + float(i) * 0.225
		PropFactory.box(root, Vector3(0.40, 0.19, 0.03), Vector3(-w * 0.5 + 0.29, ty, -(d - 0.14) * 0.5 - 0.015), body.lightened(0.10))
		PropFactory.box(root, Vector3(0.14, 0.025, 0.035), Vector3(-w * 0.5 + 0.29, ty, -(d - 0.14) * 0.5 - 0.035), COL_GOLD)
	PropFactory.box(root, Vector3(0.46, 0.72, d - 0.14), Vector3(w * 0.5 - 0.29, 0.38, 0), body)
	PropFactory.box(root, Vector3(0.40, 0.64, 0.03), Vector3(w * 0.5 - 0.29, 0.38, -(d - 0.14) * 0.5 - 0.015), body.lightened(0.10))
	PropFactory.box(root, Vector3(0.025, 0.16, 0.035), Vector3(w * 0.5 - 0.42, 0.40, -(d - 0.14) * 0.5 - 0.035), COL_GOLD)
	PropFactory.box(root, Vector3(w - 0.94, 0.56, 0.05), Vector3(0, 0.47, 0.26), body.darkened(0.05))
	PropFactory.box(root, Vector3(w - 0.94, 0.16, 0.04), Vector3(0, 0.60, 0.20), body.lightened(0.10))
	PropFactory.box(root, Vector3(0.16, 0.025, 0.04), Vector3(0, 0.60, 0.17), COL_GOLD)
	# Sous-main, chemises et lampe de bureau
	PropFactory.box(root, Vector3(0.48, 0.012, 0.34), Vector3(0.28, 0.862, 0.04), Color(0.16, 0.20, 0.27), Vector3(0, -6, 0))
	PropFactory.box(root, Vector3(0.30, 0.014, 0.40), Vector3(0.24, 0.872, 0.04), Color(0.94, 0.94, 0.90), Vector3(0, 10, 0))
	PropFactory.cyl(root, 0.06, 0.075, 0.03, Vector3(-0.62, 0.872, -0.18), COL_GOLD, Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.02, 0.02, 0.30, Vector3(-0.62, 1.02, -0.18), COL_GOLD, Vector3.ZERO, null, 8)
	PropFactory.sphere(root, 0.09, Vector3(-0.56, 1.18, -0.14), Color(1.0, 0.9, 0.68), Vector3(1.0, 0.8, 1.0), PropFactory.mat(Color(1.0, 0.86, 0.55), 1.3))
	return root

func _create_showcase_pedestal(sc: Vector3) -> Node3D:
	## Présentoir de la Salle d'exposition : modèle généré avec Sculta (source dans sculpta/,
	## GLB dans assets/sculpta/), repli procédural (socle laqué, vitrine, appareil vedette).
	var root := Node3D.new()
	root.name = "ShowcasePedestal"
	var k := clampf(sc.x, 1.0, 1.25)
	var sculpted := SC.fitted("showcase_pedestal", 1.24 * k, 0.84 * k, 1.68 * k, 180.0)
	if sculpted != null:
		root.add_child(sculpted)
		return root
	var w := 1.02 * k
	PropFactory.box(root, Vector3(w + 0.22, 0.14, w * 0.82), Vector3(0, 0.07, 0), COL_NAVY)
	PropFactory.box(root, Vector3(w, 0.72, w * 0.70), Vector3(0, 0.50, 0), Color(0.86, 0.88, 0.92))
	PropFactory.box(root, Vector3(w * 0.72, 0.34, 0.03), Vector3(0, 0.52, -w * 0.36), COL_GOLD)
	PropFactory.box(root, Vector3(w + 0.20, 0.10, w * 0.80), Vector3(0, 0.91, 0), COL_NAVY.lightened(0.08))
	var glass := PropFactory.unique_mat(Color(0.72, 0.88, 0.98, 0.26), 0.0, 0.1)
	PropFactory.box(root, Vector3(w * 0.82, 0.62, w * 0.58), Vector3(0, 1.28, 0), Color.WHITE, Vector3.ZERO, glass)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.045, 0.64, 0.045), Vector3(sx * w * 0.41, 1.28, sz * w * 0.29), COL_GOLD)
	PropFactory.box(root, Vector3(w * 0.86, 0.045, w * 0.62), Vector3(0, 1.61, 0), COL_GOLD)
	PropFactory.box(root, Vector3(0.22, 0.04, 0.36), Vector3(0, 0.99, 0), Color(0.14, 0.17, 0.22))
	PropFactory.box(root, Vector3(0.18, 0.013, 0.31), Vector3(0, 1.016, 0), Color(0.36, 0.82, 0.95), Vector3.ZERO, PropFactory.mat(Color(0.36, 0.82, 0.95), 1.0))
	PropFactory.cyl(root, 0.07, 0.07, 0.03, Vector3(0, 1.64, 0), Color.WHITE, Vector3.ZERO, PropFactory.mat(Color(1.0, 0.86, 0.5), 1.6), 14)
	return root

func _make_apk_workstation(desk_name: String, desk_w: float, desk_d: float, desk_h: float, monitor_name: String, mon_w: float, mon_d: float, mon_h: float, tower_name: String = "") -> Node3D:
	## Poste de travail assemblé : bureau APK + écran/clavier posé dessus + tour au sol.
	## Renvoie null si le bureau manque (l'appelant garde son repli Kenney / Prison).
	var desk := APK.boxed_model(desk_name, desk_w, desk_d, desk_h, 180.0)
	if desk == null:
		return null
	var root := Node3D.new()
	root.name = "ApkWorkstation"
	root.add_child(desk)
	var screen := APK.fitted_model(monitor_name, mon_w, mon_d, mon_h, 180.0)
	if screen != null:
		screen.position = Vector3(0.0, desk_h - 0.02, 0.06)
		root.add_child(screen)
	if tower_name != "":
		var tower := APK.fitted_model(tower_name, 0.26, 0.34, 0.46, 180.0)
		if tower != null:
			tower.position = Vector3(desk_w * 0.5 + 0.18, 0.0, 0.12)
			root.add_child(tower)
	return root

func _create_room_item_prop(item: Dictionary, level: int = 1) -> Node3D:
	## Mobilier acheté. Au-delà du niveau 1, le module passe à une version améliorée :
	## socle doré, liseré lumineux, badge de niveau et matériel ajouté.
	var lvl := clampi(level, 1, 3)
	var root := _create_room_item_base(item)
	if lvl > 1:
		_apply_item_upgrade_visual(root, item, lvl)
	return root

func _create_room_item_base(item: Dictionary) -> Node3D:
	## Mobilier acheté : modèles Kenney (Furniture Kit) ou APK adaptés (matériel de labo),
	## repli procédural si aucun GLB n'est disponible.
	var type := str(item.type)
	var id := str(item.id)
	var color: Color = item.color
	var sc: Vector3 = item.scale
	var root := Node3D.new()
	root.name = "Item_" + id
	root.add_to_group(GridManager.GRID_OBSTACLE_GROUP)
	match type:
		"bench":
			# Etabli premium genere avec Sculta (sculpta/premium_bench.sculta), laque recolorée.
			var premium := SC.fitted("premium_bench", 0.0, 0.0, 1.83, 180.0)
			if premium != null:
				SC.apply_palette(premium, {"bench_lacquer": color.darkened(0.35), "bench_mat": color.darkened(0.62)})
				root.add_child(premium)
				return root
		"shelf":
			if id == "storage_shelves":
				var rack := APK.boxed_model("P01_warehouse_shelving", 1.55 * clampf(sc.x, 1.0, 1.15), 0.55, 1.78, 180.0)
				if rack != null:
					root.add_child(rack)
					return root
				var wide := KN.fitted("furniture", "bookcaseClosedWide", 1.85, 0.62, 1.78, 180.0)
				if wide != null:
					root.add_child(wide)
					return root
			var apk_shelf := APK.boxed_model("police:ps_01_obj_labshelf_02", 1.50, 0.58, 1.86, 180.0)
			if apk_shelf != null:
				root.add_child(apk_shelf)
				return root
			var bookcase := KN.fitted("furniture", "bookcaseClosedWide" if absi(id.hash()) % 2 == 0 else "bookcaseClosed", 1.55, 0.62, 1.86, 180.0)
			if bookcase != null:
				root.add_child(bookcase)
				return root
			var apk: Node3D = null
			var picks := ["P07_mantainance_shelf_lvl_5-6", "P08_mantainance_shelf_lvl_04_part_01"]
			apk = APK.boxed_model(str(picks[absi(id.hash()) % picks.size()]), 1.22, 0.56, 1.86, 90.0)
			if apk != null:
				root.add_child(apk)
				return root
		"cabinet":
			if id == "break_coffee":
				var base := KN.fitted("furniture", "kitchenCabinet", 1.0, 0.82, 0.95, 180.0)
				if base != null:
					root.add_child(base)
					var base_h: float = (base.get_meta("model_size", Vector3(0, 0.82, 0)) as Vector3).y
					var coffee_apk := APK.boxed_model("hotel:hq_construction_coffeemaker", 0.56, 0.46, 0.60, 180.0)
					if coffee_apk != null:
						coffee_apk.position = Vector3(-0.10, base_h, 0.0)
						root.add_child(coffee_apk)
						return root
					var coffee := KN.fitted("furniture", "kitchenCoffeeMachine", 0.52, 0.56, 0.62, 180.0)
					if coffee != null:
						coffee.position = Vector3(0.0, base_h, 0.02)
						root.add_child(coffee)
					return root
				var cafe := APK.boxed_model("P08_reception_decoration_vendingmachine", 0.85, 0.78, 1.88, 180.0)
				if cafe != null:
					root.add_child(cafe)
					return root
			var cabinet_apk_name := "chief:props_armory_cabinet_1_1" if id == "tool_cabinet" else "police:ps_01_obj_locker_06_01"
			var cabinet_apk := APK.boxed_model(cabinet_apk_name, 0.98, 0.60, 1.88, 180.0)
			if cabinet_apk != null:
				root.add_child(cabinet_apk)
				return root
			var cabinet_k := KN.fitted("furniture", "bookcaseClosedDoors" if id == "tool_cabinet" else "bookcaseClosed", 1.02, 0.60, 1.88, 180.0)
			if cabinet_k != null:
				root.add_child(cabinet_k)
				return root
			var locker := APK.boxed_model("P08_jail_locker_lvl_04", 0.98, 0.55, 1.78, 180.0)
			if locker != null:
				root.add_child(locker)
				return root
		"counter":
			root.add_child(_create_shop_counter(sc, color, game.cash_desk_level if game != null else 0))
			return root
		"table":
			if id == "showcase_pedestal":
				root.add_child(_create_showcase_pedestal(sc))
				return root
			if id == "office_desk":
				var hq_desk := APK.boxed_model("hotel:hq_management_desk", 1.95, 0.92, 0.92, 180.0)
				if hq_desk != null:
					root.add_child(hq_desk)
					return root
				root.add_child(_create_office_desk())
				return root
			if id == "break_sofa":
				var apk_sofa := APK.boxed_model("police:ps_01_obj_sofa_02", 2.05, 0.86, 0.88, 180.0)
				if apk_sofa != null:
					root.add_child(apk_sofa)
					return root
				var sofa := KN.fitted("furniture", "loungeSofa", 2.05, 0.94, 0.98, 180.0)
				if sofa != null:
					root.add_child(sofa)
					return root
				var couch := APK.boxed_model("P07_visitroom_couch_lvl_04", 2.05, 0.86, 0.86, 180.0)
				if couch != null:
					root.add_child(couch)
					return root
			elif id == "break_table":
				var apk_table := APK.boxed_model("hotel:h1_rte_table", 1.55, 0.92, 0.84, 180.0)
				if apk_table != null:
					root.add_child(apk_table)
					if _place_apk_uniform(root, "hotel:h1_rte_chair", 0.56, 0.56, 0.86, 90.0, Vector3(-0.92, 0.0, 0.08)) == null:
						_place_kenney_fit(root, "furniture", "chairDesk", 0.56, 0.56, 0.86, 90.0, Vector3(-0.92, 0.0, 0.08))
					if _place_apk_uniform(root, "hotel:h1_rte_chair", 0.56, 0.56, 0.86, -90.0, Vector3(0.92, 0.0, 0.08)) == null:
						_place_kenney_fit(root, "furniture", "chairDesk", 0.56, 0.56, 0.86, -90.0, Vector3(0.92, 0.0, 0.08))
					return root
				var table_k := KN.fitted("furniture", "tableCloth", 1.72, 1.06, 0.86, 180.0)
				if table_k != null:
					root.add_child(table_k)
					return root
				var desk := APK.boxed_model("P08_jail_desk_lvl_05", 1.62, 0.94, 1.10, 180.0)
				if desk != null:
					root.add_child(desk)
					return root
			else:
				var apk_worktable := APK.boxed_model("police:ps_01_obj_lab_desk_01", 1.74, 0.90, 0.92, 180.0)
				if apk_worktable != null:
					root.add_child(apk_worktable)
					return root
				var worktable := KN.fitted("furniture", "table" if id == "storage_worktable" else "desk", 1.74, 0.90, 1.00, 180.0)
				if worktable != null:
					root.add_child(worktable)
					return root
				var lab_desk := APK.boxed_model("P07_workshop_lab_desk_lvl_03", 1.72, 0.88, 1.04, 180.0)
				if lab_desk != null:
					root.add_child(lab_desk)
					return root
		"monitor":
			if id == "premium_microscope":
				var micro_apk := APK.boxed_model("police:ps_01_obj_microscope_02_01", 0.76, 0.72, 1.22, 180.0)
				if micro_apk != null:
					root.add_child(micro_apk)
					return root
				var micro := APK.boxed_model("P07_workshop_lab_science_lvl_09", 0.76, 0.76, 1.22, 180.0)
				if micro != null:
					root.add_child(micro)
					return root
			var ws: Node3D = null
			if id == "reception_register":
				ws = _make_apk_workstation("hotel:hq_management_desk", 1.38, 0.72, 0.86, "hotel:h5_reception_computer_lvl_01", 0.62, 0.38, 0.46, "")
			elif id == "office_computer":
				ws = _make_apk_workstation("police:ps_01_obj_desk_01", 1.46, 0.72, 0.88, "hotel:hq_laboratory_computer_05", 0.64, 0.38, 0.48, "police:ps_01_obj_computer_lvl_03_tower")
			else:
				ws = _make_apk_workstation("police:ps_01_obj_lab_desk_01", 1.55, 0.80, 0.90, "hotel:hq_laboratory_computer_05", 0.60, 0.36, 0.46, "police:ps_01_obj_computer_lvl_03_tower")
			if ws != null:
				root.add_child(ws)
				return root
			## Poste informatique Kenney : bureau, écran et clavier.
			var wdesk := KN.fitted("furniture", "desk", 1.30, 0.66, 0.86, 180.0)
			if wdesk != null:
				root.add_child(wdesk)
				var screen := KN.fitted("furniture", "computerScreen", 0.66, 0.14, 0.46, 180.0)
				if screen != null:
					screen.position = Vector3(0.0, 0.62, 0.05)
					root.add_child(screen)
				var keyboard := KN.fitted("furniture", "computerKeyboard", 0.50, 0.22, 0.06, 180.0)
				if keyboard != null:
					keyboard.position = Vector3(0.0, 0.625, -0.09)
					root.add_child(keyboard)
				return root
			var console_model := APK.boxed_model("P07_workshop_lab_supercomputer_lvl_03", 1.34 if id == "reception_register" else 1.52, 0.60, 1.02, 180.0)
			if console_model != null:
				root.add_child(console_model)
				return root
		"machine":
			var sci := APK.boxed_model("P07_workshop_lab_science_lvl_10" if id == "lab_diagnostic" else "P07_workshop_lab_science_lvl_09", 1.02, 0.92, 1.56, 180.0)
			if sci != null:
				root.add_child(sci)
				return root
		"chair":
			var chair_apk := APK.boxed_model("hotel:h2_office_armchair", 0.66, 0.64, 0.98, 180.0)
			if chair_apk != null:
				root.add_child(chair_apk)
				return root
			var chair_k := KN.fitted("furniture", "chairDesk", 0.64, 0.60, 0.98, 180.0)
			if chair_k != null:
				root.add_child(chair_k)
				return root
			var chair := APK.boxed_model("P08_visitroom_chair_lvl_01", 0.62, 0.60, 0.94, 180.0)
			if chair != null:
				root.add_child(chair)
				return root
		"box":
			var big_box := APK.boxed_model("police:ps_01_obj_box_big", 0.92, 0.82, 0.86, 6.0)
			if big_box != null:
				big_box.position = Vector3(-0.16, 0.0, 0.06)
				root.add_child(big_box)
				var tv_box := APK.boxed_model("tv:tv_breakroom_box", 0.56, 0.50, 0.52, -18.0)
				if tv_box != null:
					tv_box.position = Vector3(0.52, 0.0, -0.28)
					root.add_child(tv_box)
				var tv_box2 := APK.boxed_model("tv:tv_maintenance_box_01_01", 0.48, 0.44, 0.42, 32.0)
				if tv_box2 != null:
					tv_box2.position = Vector3(0.10, 0.0, 0.62)
					root.add_child(tv_box2)
				return root
			var b1 := KN.fitted("furniture", "cardboardBoxClosed", 0.95, 0.86, 0.86, 6.0)
			if b1 != null:
				b1.position = Vector3(-0.16, 0.0, 0.06)
				root.add_child(b1)
				var b2 := KN.fitted("furniture", "cardboardBoxOpen", 0.74, 0.68, 0.66, -18.0)
				if b2 != null:
					b2.position = Vector3(0.52, 0.0, -0.28)
					root.add_child(b2)
				var b3 := KN.fitted("furniture", "cardboardBoxClosed", 0.56, 0.54, 0.52, 32.0)
				if b3 != null:
					b3.position = Vector3(0.10, 0.0, 0.62)
					root.add_child(b3)
				return root
			var pal := APK.boxed_model("P06_building_brick_pallet", 1.0, 0.86, 0.9, 0.0)
			if pal != null:
				root.add_child(pal)
				return root
		"plant":
			var plant_picks := ["hotel:hq_construction_plant_02", "hotel:h1_plant_1", "hotel:h2_room_deco_lvl_03_plant", "police:ps_01_obj_plant_c_01", "tv:tv_office_plant_01"]
			var pick := str(plant_picks[absi(id.hash()) % plant_picks.size()])
			var plant_sc := clampf(sc.x, 0.72, 1.1)
			if _place_apk_uniform(root, pick, 0.95 * plant_sc, 0.95 * plant_sc, 1.4 * clampf(plant_sc, 0.72, 1.05), float((absi(id.hash()) / 3) % 4) * 45.0, Vector3.ZERO) != null:
				return root
			root.add_child(_make_potted_plant(color, clampf(sc.x, 0.72, 1.0), absi(id.hash()) % 3))
			return root
	root.add_child(PropFactory.create_room_prop(type, color, sc))
	return root

func _apply_item_upgrade_visual(root: Node3D, item: Dictionary, level: int) -> void:
	## Niveau 2 « Amélioré » et niveau 3 « Premium » : le module reçoit un socle doré à liseré
	## lumineux, des piliers d'angle, un équipement supplémentaire et un badge de niveau.
	var bb := _local_aabb_under(root, root)
	if bb.size.x < 0.01 or bb.size.z < 0.01:
		return
	var id := str(item.get("id", ""))
	var type := str(item.get("type", ""))
	var color: Color = item.get("color", Color(0.40, 0.52, 0.64))
	var accent := color.lightened(0.38)
	var glow := 2.0 if level >= 3 else 1.35
	var cx := bb.position.x + bb.size.x * 0.5
	var cz := bb.position.z + bb.size.z * 0.5
	var top := bb.position.y + bb.size.y
	var gold_mat := _upgrade_gold_mat()
	var accent_mat := PropFactory.mat(accent, glow)
	# Socle doré (plus large au niveau 3) posé sur un socle bleu nuit.
	var margin := 0.08 if level == 2 else 0.12
	var pw := bb.size.x + margin * 2.0
	var pd := bb.size.z + margin * 2.0
	PropFactory.box(root, Vector3(pw + 0.06, 0.020, pd + 0.06), Vector3(cx, 0.010, cz), COL_NAVY, Vector3.ZERO, null, "UpgradePlinthBase")
	PropFactory.box(root, Vector3(pw, 0.052, pd), Vector3(cx, 0.046, cz), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradePlinth")
	PropFactory.box(root, Vector3(pw, 0.030, 0.018), Vector3(cx, 0.046, cz - pd * 0.5 - 0.009), accent, Vector3.ZERO, accent_mat, "UpgradeLedFront")
	for sx in [-1.0, 1.0]:
		PropFactory.box(root, Vector3(0.018, 0.030, pd), Vector3(cx + sx * (pw * 0.5 + 0.009), 0.046, cz), accent, Vector3.ZERO, accent_mat, "UpgradeLedSide")
	# Piliers d'angle dorés : deux devant au niveau 2, quatre avec sphère lumineuse au niveau 3.
	var post_h := 0.12 if level == 2 else 0.20
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			if level == 2 and sz > 0.0:
				continue
			var px: float = cx + float(sx) * pw * 0.5
			var pz: float = cz + float(sz) * pd * 0.5
			PropFactory.cyl(root, 0.026, 0.038, post_h, Vector3(px, 0.050 + post_h * 0.5, pz), COL_GOLD, Vector3.ZERO, gold_mat, 10, "UpgradePost")
			PropFactory.sphere(root, 0.042 if level >= 3 else 0.034, Vector3(px, 0.060 + post_h, pz), accent, Vector3.ONE, PropFactory.mat(accent, glow + 0.5), "UpgradePostLight")
	# Équipement supplémentaire propre au type de module.
	_add_item_upgrade_gear(root, id, type, level, bb, color, accent, glow)
	# Badge de niveau flottant, lisible à l'écran au-dessus du module.
	var badge_pos := Vector3(cx, top + 0.42, cz)
	if type == "counter":
		# Le comptoir d'Accueil est masqué par la cloison de la coque : le badge se pose devant
		# l'enseigne (niveau 3) ou sur la traverse de l'arche de caisse, toujours visible.
		badge_pos = Vector3(cx, 2.42, cz - 0.25) if level >= 3 else Vector3(cx, 1.90, cz - 0.10)
	var badge_col := COL_GOLD.lightened(0.22) if level == 2 else Color(0.72, 0.96, 1.0)
	var badge := PropFactory.label(root, "NIV. %d" % level, badge_pos, badge_col, 0.0044, 48, true, false, "UpgradeBadge")
	badge.outline_size = 10
	# Présence accrue : mise à l'échelle depuis le sol.
	root.scale = Vector3.ONE * (1.04 if level == 2 else 1.08)

func _upgrade_gold_mat() -> StandardMaterial3D:
	## Doré brossé des versions améliorées : plus mat que l'or des enseignes pour éviter
	## l'effet néon sous la lumière du jour.
	return PropFactory.mat(Color(0.92, 0.69, 0.27), 0.10, 0.42, 0.45)

func _add_item_upgrade_gear(root: Node3D, id: String, type: String, level: int, bb: AABB, color: Color, accent: Color, glow: float) -> void:
	## Matériel ajouté à un module amélioré : chaque type reçoit un équipement visible
	## en plus (écran d'analyse, lampes, caissons, décor doré…), renforcé au niveau 3.
	var cx := bb.position.x + bb.size.x * 0.5
	var cz := bb.position.z + bb.size.z * 0.5
	var top := bb.position.y + bb.size.y
	var front := bb.position.z
	var right := bb.position.x + bb.size.x
	var left := bb.position.x
	var h := bb.size.y
	var w := bb.size.x
	var d := bb.size.z
	var dark := Color(0.10, 0.13, 0.18)
	var gold_mat := _upgrade_gold_mat()
	var holo_mat := PropFactory.mat(accent.lightened(0.10), glow + 0.6)
	var strong := level >= 3
	match type:
		"machine":
			# Bras porte-écran et écran d'analyse suspendu au-dessus de la machine.
			PropFactory.box(root, Vector3(0.05, 0.24, 0.05), Vector3(cx, top + 0.12, cz + 0.08), dark, Vector3.ZERO, null, "UpgradeArm")
			var sw := 0.54 if strong else 0.42
			var sh := 0.34 if strong else 0.26
			PropFactory.box(root, Vector3(sw, sh, 0.04), Vector3(cx, top + 0.32, cz + 0.02), dark, Vector3(-10, 0, 0), null, "UpgradeHoloFrame")
			PropFactory.box(root, Vector3(sw - 0.08, sh - 0.08, 0.014), Vector3(cx, top + 0.32, cz - 0.012), accent, Vector3(-10, 0, 0), holo_mat, "UpgradeHoloScreen")
			if strong:
				for sx in [-1.0, 1.0]:
					PropFactory.box(root, Vector3(0.16, 0.06, 0.10), Vector3(cx + sx * (sw * 0.5 + 0.08), top + 0.14, cz + 0.02), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeSensor")
					PropFactory.sphere(root, 0.045, Vector3(cx + sx * (sw * 0.5 + 0.08), top + 0.20, cz + 0.02), accent, Vector3.ONE, PropFactory.mat(accent, glow + 0.6))
		"monitor":
			# Second écran suspendu au-dessus du poste et tour de calcul dorée à droite.
			var sw2 := 0.50 if strong else 0.38
			var sh2 := 0.30 if strong else 0.22
			PropFactory.box(root, Vector3(0.045, 0.22, 0.045), Vector3(cx + w * 0.28, top + 0.11, cz + 0.04), dark, Vector3.ZERO, null, "UpgradeArm")
			PropFactory.box(root, Vector3(sw2, sh2, 0.035), Vector3(cx + w * 0.28, top + 0.26, cz), dark, Vector3(-8, 0, 0), null, "UpgradeHoloFrame")
			PropFactory.box(root, Vector3(sw2 - 0.07, sh2 - 0.07, 0.012), Vector3(cx + w * 0.28, top + 0.26, cz - 0.022), accent, Vector3(-8, 0, 0), holo_mat, "UpgradeHoloScreen")
			PropFactory.box(root, Vector3(0.16, 0.30, 0.26), Vector3(right + 0.02, 0.15, cz), dark, Vector3.ZERO, null, "UpgradeTower")
			PropFactory.box(root, Vector3(0.012, 0.20, 0.18), Vector3(right - 0.066, 0.17, cz), accent, Vector3.ZERO, holo_mat, "UpgradeTowerLed")
			PropFactory.box(root, Vector3(0.17, 0.03, 0.27), Vector3(right + 0.02, 0.30, cz), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeTowerTop")
		"cabinet":
			# Plaque dorée sur la façade et trophée doré sur le dessus.
			var plaque_w := minf(w * 0.62, 0.62)
			PropFactory.box(root, Vector3(plaque_w + 0.06, 0.24, 0.035), Vector3(cx, bb.position.y + h * 0.66, front - 0.02), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradePlaqueFrame")
			PropFactory.box(root, Vector3(plaque_w, 0.16, 0.02), Vector3(cx, bb.position.y + h * 0.66, front - 0.042), COL_NAVY, Vector3.ZERO, null, "UpgradePlaque")
			var tcx := cx + (w * 0.28 if id == "break_coffee" else 0.0)
			PropFactory.box(root, Vector3(0.20, 0.05, 0.20), Vector3(tcx, top + 0.025, cz), COL_NAVY, Vector3.ZERO, null, "UpgradeTrophyBase")
			PropFactory.cyl(root, 0.025, 0.035, 0.12, Vector3(tcx, top + 0.11, cz), COL_GOLD, Vector3.ZERO, gold_mat, 10)
			PropFactory.sphere(root, 0.105 if strong else 0.085, Vector3(tcx, top + 0.23, cz), COL_GOLD, Vector3(1.0, 0.85, 1.0), PropFactory.mat(COL_GOLD, 0.55, 0.28, 0.75), "UpgradeTrophyCup")
			PropFactory.sphere(root, 0.035, Vector3(tcx, top + (0.37 if strong else 0.33), cz), accent, Vector3.ONE, PropFactory.mat(accent, glow + 0.6), "UpgradeTrophyGem")
		"shelf":
			# Caisses et bacs empilés sur le dessus + montants dorés sur la façade.
			var cols := 3 if strong else 2
			var box_cols := [Color(0.78, 0.58, 0.34), Color(0.36, 0.58, 0.78), Color(0.86, 0.72, 0.40), Color(0.62, 0.42, 0.62)]
			for i in cols:
				var bx := cx + (float(i) - float(cols - 1) * 0.5) * (w / float(cols + 1))
				var bw := minf(0.30, w / float(cols + 2))
				var bh := 0.20 + 0.05 * float((i + absi(id.hash())) % 3)
				var bc: Color = box_cols[(i + absi(id.hash())) % box_cols.size()]
				PropFactory.box(root, Vector3(bw, bh, bw * 0.82), Vector3(bx, top + bh * 0.5, cz + 0.02), bc, Vector3(0, float(i * 7 - 6), 0), null, "UpgradeTopBox")
				if strong:
					PropFactory.box(root, Vector3(bw + 0.012, 0.035, bw * 0.82 + 0.012), Vector3(bx, top + bh * 0.55, cz + 0.02), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeBoxStrap")
			for sx in [-1.0, 1.0]:
				PropFactory.box(root, Vector3(0.045, h, 0.045), Vector3(cx + sx * (w * 0.5 + 0.01), bb.position.y + h * 0.5, front + 0.045), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeShelfPost")
		"table":
			if id == "break_sofa":
				# Coussinets d'appoint et galons dorés sur l'assise.
				var seat_y := bb.position.y + h * 0.56
				for sx in [-0.24, 0.24]:
					PropFactory.box(root, Vector3(w * 0.30, 0.10, d * 0.46), Vector3(cx + sx * w, seat_y, cz - d * 0.10), Color(0.95, 0.72, 0.34) if sx < 0.0 else Color(0.35, 0.74, 0.80), Vector3.ZERO, null, "UpgradeCushion")
				PropFactory.box(root, Vector3(w * 0.98, 0.035, 0.03), Vector3(cx, bb.position.y + h * 0.36, front - 0.015), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeSofaTrim")
				if strong:
					PropFactory.box(root, Vector3(w * 0.62, 0.16, 0.10), Vector3(cx, bb.position.y + h * 0.92, cz + d * 0.30), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeSofaCrest")
			elif id == "showcase_pedestal":
				# Étoile dorée au sommet de la vitrine + projecteurs d'exposition.
				PropFactory.cyl(root, 0.05, 0.07, 0.06, Vector3(cx, top + 0.03, cz), COL_GOLD, Vector3.ZERO, gold_mat, 12, "UpgradeStarBase")
				PropFactory.cyl(root, 0.02, 0.02, 0.14, Vector3(cx, top + 0.13, cz), COL_GOLD, Vector3.ZERO, gold_mat, 8)
				PropFactory.sphere(root, 0.10 if strong else 0.08, Vector3(cx, top + 0.24, cz), COL_GOLD, Vector3.ONE, PropFactory.mat(COL_GOLD, 0.7, 0.28, 0.75), "UpgradeStar")
				for sx in [-1.0, 1.0]:
					PropFactory.sphere(root, 0.045, Vector3(cx + sx * w * 0.36, top + 0.08, cz - d * 0.28), Color(1.0, 0.88, 0.55), Vector3.ONE, PropFactory.mat(Color(1.0, 0.86, 0.5), 2.0), "UpgradeSpot")
			elif id == "office_desk":
				# Lampe de bureau dorée, dossiers et plaque dorée sur la façade.
				var lx := cx - w * 0.34
				PropFactory.cyl(root, 0.055, 0.07, 0.03, Vector3(lx, top + 0.015, cz + 0.12), COL_GOLD, Vector3.ZERO, gold_mat, 12)
				PropFactory.cyl(root, 0.018, 0.018, 0.30, Vector3(lx, top + 0.16, cz + 0.12), COL_GOLD, Vector3.ZERO, gold_mat, 8)
				PropFactory.box(root, Vector3(0.24, 0.035, 0.16), Vector3(lx + 0.09, top + 0.31, cz + 0.08), dark, Vector3(0, 0, -12), null, "UpgradeLampArm")
				PropFactory.box(root, Vector3(0.20, 0.03, 0.13), Vector3(lx + 0.12, top + 0.285, cz + 0.08), Color(1.0, 0.86, 0.55), Vector3(0, 0, -12), PropFactory.mat(Color(1.0, 0.84, 0.5), 1.9), "UpgradeDeskLamp")
				PropFactory.box(root, Vector3(0.26, 0.10, 0.34), Vector3(cx + w * 0.30, top + 0.05, cz + 0.10), Color(0.92, 0.93, 0.96), Vector3(0, 8, 0), null, "UpgradeFolders")
				PropFactory.box(root, Vector3(w * 0.42, 0.035, 0.03), Vector3(cx - w * 0.10, bb.position.y + 0.70, front - 0.02), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeDeskPlate")
			elif id == "break_table":
				# Plateau doré, tasses et fruits sur la table de pause.
				PropFactory.box(root, Vector3(w * 0.42, 0.025, d * 0.36), Vector3(cx, top + 0.015, cz), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeTray")
				for sx in [-0.10, 0.10]:
					PropFactory.cyl(root, 0.05, 0.04, 0.09, Vector3(cx + sx * w, top + 0.08, cz - 0.04), Color(0.96, 0.96, 0.98), Vector3.ZERO, null, 10, "UpgradeCup")
				PropFactory.sphere(root, 0.07, Vector3(cx - w * 0.28, top + 0.08, cz + 0.10), Color(0.95, 0.55, 0.25), Vector3(1.0, 0.9, 1.0))
				PropFactory.sphere(root, 0.065, Vector3(cx - w * 0.20, top + 0.09, cz + 0.02), Color(0.88, 0.30, 0.28), Vector3.ONE)
				if strong:
					PropFactory.cyl(root, 0.10, 0.12, 0.14, Vector3(cx, top + 0.08, cz + 0.12), COL_GOLD, Vector3.ZERO, gold_mat, 14, "UpgradeCenterpiece")
					PropFactory.sphere(root, 0.10, Vector3(cx, top + 0.20, cz + 0.12), Color(0.30, 0.72, 0.42), Vector3(1.0, 1.15, 1.0))
			else:
				# Table de travail : lampe d'établi, bac à outils et rack de pièces.
				var lx2 := cx - w * 0.34
				PropFactory.cyl(root, 0.05, 0.065, 0.03, Vector3(lx2, top + 0.015, cz + 0.10), dark, Vector3.ZERO, null, 12)
				PropFactory.cyl(root, 0.018, 0.018, 0.32, Vector3(lx2, top + 0.17, cz + 0.10), dark, Vector3.ZERO, null, 8)
				PropFactory.box(root, Vector3(0.30, 0.035, 0.12), Vector3(lx2 + 0.11, top + 0.33, cz + 0.06), dark, Vector3(0, 0, -10), null, "UpgradeLampArm")
				PropFactory.box(root, Vector3(0.26, 0.03, 0.10), Vector3(lx2 + 0.14, top + 0.305, cz + 0.06), Color(1.0, 0.88, 0.6), Vector3(0, 0, -10), PropFactory.mat(Color(1.0, 0.86, 0.5), 2.0), "UpgradeTaskLamp")
				PropFactory.box(root, Vector3(0.42, 0.09, 0.30), Vector3(cx + w * 0.24, top + 0.045, cz + 0.02), Color(0.20, 0.24, 0.30), Vector3.ZERO, null, "UpgradeToolTray")
				for i in (4 if strong else 2):
					PropFactory.box(root, Vector3(0.06, 0.07, 0.18), Vector3(cx + w * 0.24 + (float(i) - 0.5) * 0.11, top + 0.115, cz + 0.02), [COL_GOLD, accent, Color(0.86, 0.88, 0.92)][i % 3], Vector3.ZERO, null, "UpgradeTool")
				if strong:
					PropFactory.box(root, Vector3(0.045, 0.26, 0.045), Vector3(cx, top + 0.13, cz + 0.12), dark, Vector3.ZERO, null, "UpgradeTableHoloArm")
					PropFactory.box(root, Vector3(0.40, 0.28, 0.04), Vector3(cx, top + 0.38, cz + 0.12), dark, Vector3(-12, 0, 0), null, "UpgradeTableHoloFrame")
					PropFactory.box(root, Vector3(0.32, 0.20, 0.014), Vector3(cx, top + 0.38, cz + 0.092), accent, Vector3(-12, 0, 0), holo_mat, "UpgradeTableHolo")
		"chair":
			# Accoudoirs dorés et dossier rehaussé (couronne dorée au niveau 3).
			var seat_top := bb.position.y + h * 0.56
			for sx in [-1.0, 1.0]:
				PropFactory.box(root, Vector3(0.05, 0.05, d * 0.70), Vector3(cx + sx * (w * 0.5 + 0.02), seat_top, cz - d * 0.05), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeArmrest")
				PropFactory.box(root, Vector3(0.05, 0.20, 0.05), Vector3(cx + sx * (w * 0.5 + 0.02), seat_top - 0.10, cz + d * 0.20), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeArmrestPost")
			PropFactory.box(root, Vector3(w * 0.88, 0.05, 0.05), Vector3(cx, top + 0.01, cz + d * 0.36), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeCrest")
			if strong:
				PropFactory.sphere(root, 0.075, Vector3(cx, top + 0.10, cz + d * 0.36), COL_GOLD, Vector3(1.0, 1.15, 1.0), PropFactory.mat(COL_GOLD, 0.6, 0.28, 0.75), "UpgradeChairCrown")
		"plant":
			# Fleurs colorées dans le feuillage et bandeau doré sur le pot.
			var flowers := 6 if strong else 3
			var flower_cols := [Color(0.98, 0.45, 0.55), Color(1.0, 0.85, 0.35), Color(0.55, 0.85, 1.0), Color(0.95, 0.65, 0.98)]
			for i in flowers:
				var ang := float(i) * TAU / float(flowers) + 0.4
				var r := minf(w, d) * 0.28
				var fy := bb.position.y + h * (0.62 + 0.08 * float(i % 3))
				var fc: Color = flower_cols[i % flower_cols.size()]
				PropFactory.sphere(root, 0.055, Vector3(cx + cos(ang) * r, fy, cz + sin(ang) * r), fc, Vector3.ONE, PropFactory.mat(fc, 0.7), "UpgradeFlower")
			if strong:
				PropFactory.cyl(root, minf(w, d) * 0.30, minf(w, d) * 0.34, 0.10, Vector3(cx, bb.position.y + h * 0.22, cz), COL_GOLD, Vector3.ZERO, gold_mat, 16, "UpgradePlanterBand")
		"box":
			# Caisses supplémentaires empilées et ruban doré.
			var extra_boxes := [[cx + w * 0.14, top + 0.12, cz, 0.34, 0.24, 0.28], [cx - w * 0.16, top + 0.11, cz + 0.02, 0.30, 0.22, 0.26]]
			if strong:
				extra_boxes.append([cx + w * 0.14, top + 0.34, cz, 0.26, 0.20, 0.22])
			for i in extra_boxes.size():
				var spec: Array = extra_boxes[i]
				var bpos := Vector3(float(spec[0]), float(spec[1]), float(spec[2]))
				var bsize := Vector3(float(spec[3]), float(spec[4]), float(spec[5]))
				PropFactory.box(root, bsize, bpos, Color(0.70, 0.48, 0.26).lightened(0.06 * float(i)), Vector3(0, float(i * 11 - 8), 0), null, "UpgradeExtraBox")
				PropFactory.box(root, Vector3(bsize.x + 0.014, 0.04, bsize.z + 0.014), bpos + Vector3(0, bsize.y * 0.12, 0), COL_GOLD, Vector3(0, float(i * 11 - 8), 0), gold_mat, "UpgradeBoxTape")
		"bench":
			# Chariot d'outils doré à côté de l'établi et rampe lumineuse.
			PropFactory.box(root, Vector3(0.34, 0.56, 0.42), Vector3(right + 0.04, 0.28, cz - d * 0.10), Color(0.18, 0.24, 0.32), Vector3.ZERO, null, "UpgradeToolCart")
			for i in 3:
				PropFactory.box(root, Vector3(0.26, 0.025, 0.02), Vector3(right + 0.04, 0.16 + float(i) * 0.16, cz - d * 0.10 - 0.215), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeCartHandle")
			PropFactory.box(root, Vector3(0.38, 0.04, 0.46), Vector3(right + 0.04, 0.58, cz - d * 0.10), COL_GOLD, Vector3.ZERO, gold_mat, "UpgradeCartTop")
			PropFactory.box(root, Vector3(minf(w * 0.72, 0.92), 0.035, 0.045), Vector3(cx, top - 0.02, front + 0.04), accent, Vector3.ZERO, holo_mat, "UpgradeBenchLed")
		"counter":
			# Comptoir d'accueil : la cloison de la coque APK (1,67 m) masque le bas du comptoir. Le
			# socle doré est donc posé sur le plan de travail, avec quatre colonnes à orbes lumineux
			# (plus hautes au niveau 3) et une grande enseigne « ACCUEIL » vitrée au-dessus du plan.
			var counter_node := root.get_node_or_null("ShopCounter")
			var cw: float = float(counter_node.get_meta("counter_w", 2.492)) if counter_node != null else 2.492
			var cd: float = float(counter_node.get_meta("counter_d", 0.62)) if counter_node != null else 0.62
			var half_w := (cw + 0.14) * 0.5
			var half_d := (cd + 0.14) * 0.5
			var deck_y := 0.94
			var gold_bright := PropFactory.mat(Color(0.92, 0.62, 0.16), 0.12, 0.36, 0.50)
			var rim_h := 0.12 if strong else 0.09
			var rim_th := 0.14 if strong else 0.105
			var rim_y := deck_y + rim_h * 0.5 - 0.02
			# Socle : cadre doré en pourtour du plan de travail, liseré lumineux sur l'avant.
			PropFactory.box(root, Vector3(cw + 0.24, rim_h, rim_th), Vector3(cx, rim_y, cz - half_d - 0.02), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterSocle")
			PropFactory.box(root, Vector3(cw + 0.24, rim_h, rim_th), Vector3(cx, rim_y, cz + half_d + 0.02), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterSocle")
			for sx in [-1.0, 1.0]:
				PropFactory.box(root, Vector3(rim_th, rim_h, cd + 0.14 + 0.04 + rim_th), Vector3(cx + float(sx) * (half_w + 0.02), rim_y, cz), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterSocle")
			PropFactory.box(root, Vector3(cw * 0.90, 0.035, 0.022), Vector3(cx, rim_y, cz - half_d - 0.02 - rim_th * 0.5 - 0.008), accent, Vector3.ZERO, holo_mat, "UpgradeCounterSocleLed")
			# Colonnes dorées aux quatre coins du plan, à orbes lumineux.
			var col_h := 0.74 if strong else 0.60
			var col_w := 0.115 if strong else 0.10
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var px: float = cx + float(sx) * (half_w - 0.11)
					var pz: float = cz + float(sz) * (half_d - 0.10)
					PropFactory.box(root, Vector3(col_w, col_h, col_w), Vector3(px, deck_y + col_h * 0.5, pz), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterPost")
					PropFactory.box(root, Vector3(col_w + 0.07, 0.05, col_w + 0.07), Vector3(px, deck_y + col_h + 0.02, pz), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterPostCap")
					PropFactory.sphere(root, 0.085 if strong else 0.065, Vector3(px, deck_y + col_h + 0.10, pz), accent, Vector3.ONE, PropFactory.mat(Color(0.35, 0.82, 1.0), 1.2), "UpgradeCounterPostLight")
			if strong:
				# Enseigne « ACCUEIL » lumineuse, cadre doré, sur deux montants au-dessus du plan.
				var sign_y := 1.78
				for sx in [-1.0, 1.0]:
					PropFactory.box(root, Vector3(0.08, 0.70, 0.08), Vector3(cx + float(sx) * 0.66, deck_y + 0.35, cz + 0.20), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterSignPost")
				PropFactory.box(root, Vector3(1.86, 0.52, 0.075), Vector3(cx, sign_y, cz + 0.20), COL_GOLD, Vector3.ZERO, gold_bright, "UpgradeCounterSignFrame")
				PropFactory.box(root, Vector3(1.70, 0.38, 0.02), Vector3(cx, sign_y, cz + 0.155), accent, Vector3.ZERO, PropFactory.mat(Color(0.20, 0.66, 0.90), 0.6), "UpgradeCounterSign")
				var sign_lbl := PropFactory.label(root, "ACCUEIL", Vector3(cx, sign_y, cz + 0.140), COL_NAVY, 0.0036, 52, false, false, "UpgradeCounterSignLabel")
				sign_lbl.rotation_degrees.y = 180.0
				sign_lbl.outline_size = 0
		"light":
			# Couronne d'éclairage : projecteurs supplémentaires et anneau doré sur le mât.
			for i in (4 if strong else 2):
				var ang := float(i) * PI + (0.0 if not strong else PI * 0.5)
				PropFactory.box(root, Vector3(0.22, 0.04, 0.10), Vector3(cx + cos(ang) * 0.24, top - 0.28 - float(i % 2) * 0.18, cz + sin(ang) * 0.24), dark, Vector3(0, rad_to_deg(ang), 12), null, "UpgradeSpotArm")
				PropFactory.sphere(root, 0.06, Vector3(cx + cos(ang) * 0.34, top - 0.34 - float(i % 2) * 0.18, cz + sin(ang) * 0.34), color.lightened(0.3), Vector3.ONE, PropFactory.mat(color.lightened(0.25), 2.2), "UpgradeSpotLamp")
			PropFactory.cyl(root, 0.09, 0.09, 0.05, Vector3(cx, bb.position.y + h * 0.55, cz), COL_GOLD, Vector3.ZERO, gold_mat, 14, "UpgradeLightCollar")

func _refresh_main_props() -> void:
	if main_props_root != null and is_instance_valid(main_props_root):
		props_root.remove_child(main_props_root)
		main_props_root.queue_free()
	main_props_root = Node3D.new()
	main_props_root.name = "MainProps"
	props_root.add_child(main_props_root)
	var owned: Dictionary = game.room_items.get("main_workshop", {})
	for item in game.room_build_items("main_workshop"):
		if str(item.id) == "workbench" or not owned.has(item.id):
			continue
		var prop := _create_room_item_prop(item, game.room_item_level("main_workshop", str(item.id)))
		prop.position = Vector3(item.local.x, 0.02, item.local.y)
		main_props_root.add_child(prop)

# ───────────────────────────── Établis & personnages ─────────────────────────────

func _sync_benches() -> void:
	if game == null:
		return
	for bench_id in game.bench_levels.keys():
		var bench_key := str(bench_id)
		var slot := game.slot_def(bench_key)
		if not bench_visuals.has(bench_id) or not is_instance_valid(bench_visuals[bench_id]):
			var node := BenchVisual.new(str(slot.get("label", bench_key)))
			benches_root.add_child(node)
			bench_visuals[bench_id] = node
		var bv: BenchVisual = bench_visuals[bench_id]
		var floor_y := 0.0 if str(slot.get("gating_room", "")) == "main_workshop" else 0.11
		bv.position = Vector3(slot.pos.x, floor_y, slot.pos.y)
		var tier := game.bench_tier(bench_key)
		bv.set_tier(game.bench_tier_index(bench_key), str(tier.name), tier.color)

func _sync_workers() -> void:
	if game == null:
		return
	var desired: Dictionary = {}
	for emp in game.employees:
		desired[str(emp.id)] = emp
	if game.bench_staff.values().has(GameContent.FREE_AGENT):
		desired[GameContent.FREE_AGENT] = game._free_agent_employee()
	for id in workers.keys():
		if not desired.has(id) or not is_instance_valid(workers[id]):
			if is_instance_valid(workers[id]):
				workers[id].queue_free()
			workers.erase(id)
	for id in desired.keys():
		if workers.has(id):
			continue
		var emp: Dictionary = desired[id]
		var node: CharacterVisual
		var emp_hash := absi(str(id).hash())
		if str(emp.role_type) == "cashier":
			node = CharacterVisual.new("cashier", 71 + emp_hash % 11, emp_hash % 2 == 0)
		elif id == GameContent.FREE_AGENT:
			node = CharacterVisual.new("manager", 3, false)
		else:
			node = CharacterVisual.new("tech", emp_hash % 997, emp_hash % 3 == 0)
		characters_root.add_child(node)
		var info := _worker_target(id)
		node.global_position = info.target
		node.rotation.y = PI if (not bool(info.is_cashier) and not bool(info.busy) and str(info.bench_id) != "") else 0.0
		workers[id] = node

func _worker_target(id: String) -> Dictionary:
	var emp := game.employee_by_id(id)
	if emp.is_empty():
		return {"target": GameContent.WORKER_IDLE_POINT, "bench_id": "", "busy": false, "is_cashier": false}
	if str(emp.role_type) == "cashier":
		var cashiers := game.cashier_employees()
		var idx := 0
		for i in cashiers.size():
			if cashiers[i].get("id", "") == id:
				idx = i
				break
		return {"target": GameContent.cashier_stand_point(idx), "bench_id": "", "busy": game.is_employee_busy(id), "is_cashier": true}
	var tidx := 0
	if id != GameContent.FREE_AGENT:
		var techs := game.tech_employees()
		for i in techs.size():
			if techs[i].get("id", "") == id:
				tidx = i
				break
	var busy := game.is_employee_busy(id)
	var bench_id := game._assigned_bench_of(id)
	if busy:
		return {"target": GameContent.tech_counter_point(tidx), "bench_id": bench_id, "busy": true, "is_cashier": false}
	if bench_id != "":
		var slot := game.slot_def(bench_id)
		var work_point := GameContent.bench_work_point(slot.pos)
		if str(slot.get("gating_room", "")) != "main_workshop":
			work_point.y = 0.11
		return {"target": work_point, "bench_id": bench_id, "busy": false, "is_cashier": false}
	return {"target": GameContent.WORKER_IDLE_POINT + Vector3(tidx * 0.7, 0.0, 0.0), "bench_id": "", "busy": false, "is_cashier": false}

func _sync_all_customers(inside: bool) -> void:
	for id in customer_vis.keys():
		var e = customer_vis[id]
		if e != null and is_instance_valid(e.node):
			e.node.queue_free()
	customer_vis.clear()
	for entry in leaving_customers:
		if is_instance_valid(entry.node):
			entry.node.queue_free()
	leaving_customers.clear()
	for cust in game.customers:
		_ensure_customer_visual(cust, inside)

func _ensure_customer_visual(cust: Dictionary, inside: bool) -> Dictionary:
	if customer_vis.has(cust.id):
		return customer_vis[cust.id]
	var seed_v := absi(str(cust.id).hash()) + (17 if bool(cust.get("female", false)) else 0)
	var node := CharacterVisual.new("customer", seed_v, bool(cust.get("female", false)))
	customers_root.add_child(node)
	if inside:
		var info := game.customer_target_info(cust)
		node.global_position = info.point
		var seat_idx := int(cust.get("place", {}).get("index", 0))
		node.rotation.y = customer_facing_yaw(bool(info.seated), seat_idx)
	else:
		node.global_position = Vector3(GameContent.SPAWN_OUTSIDE.x + rng.randf_range(-2.2, 2.2), 0.0, GameContent.SPAWN_OUTSIDE.z)
		# Arrivée depuis le sud : regard tourné vers le hall et la boutique (+Z).
		node.rotation.y = PI
	var entry := {"node": node, "entered": inside}
	customer_vis[cust.id] = entry
	return entry

func _update_seats_visibility() -> void:
	if game == null:
		return
	var active: int = game.active_seats()
	for i in seat_nodes.size():
		if is_instance_valid(seat_nodes[i]):
			seat_nodes[i].visible = i < active

# ───────────────────────────── Signaux du jeu ─────────────────────────────

func _on_state_changed() -> void:
	_sync_workers()
	_update_seats_visibility()

func _on_bench_added(_bench_id: String) -> void:
	_sync_benches()
	_configure_connectivity_anchors()

func _on_bench_updated(_bench_id: String) -> void:
	_sync_benches()

func _on_room_updated(room_id: String) -> void:
	if room_id == "main_workshop":
		_refresh_main_props()
	else:
		floor_markings.erase(room_id)
		if room_nodes.has(room_id) and is_instance_valid(room_nodes[room_id]):
			rooms_root.remove_child(room_nodes[room_id])
			room_nodes[room_id].queue_free()
		var room := game.room_def(room_id)
		if not room.is_empty():
			var node := _build_room_node(room)
			rooms_root.add_child(node)
			room_nodes[room_id] = node
	_sync_benches()
	_update_seats_visibility()
	_refresh_grid_world()

func _on_cash_desk_updated(_level: int) -> void:
	## Caisse améliorée : le comptoir principal et le comptoir d'accueil changent d'aspect.
	_build_cash_desk_extras()
	if game != null and game.unlocked_rooms.has("reception"):
		_on_room_updated("reception")

func _on_shop_updated(_level: int) -> void:
	## Boutique améliorée : l'enseigne gagne une étoile dorée par niveau.
	_build_shop_level_extras()

func _on_customer_added(cust: Dictionary) -> void:
	_ensure_customer_visual(cust, false)

func _on_customer_removed(cust: Dictionary, reason: String) -> void:
	if not customer_vis.has(cust.id):
		return
	var entry: Dictionary = customer_vis[cust.id]
	customer_vis.erase(cust.id)
	if game != null:
		game.set_customer_at_counter(str(cust.get("id", "")), false)
	var node: CharacterVisual = entry.node
	if not is_instance_valid(node):
		return
	node.set_donut(0.0, Color.WHITE, false)
	if reason == "lost":
		spawn_floating_text("-21,5 rép.", node.global_position + Vector3(0, 2.55, 0), Color(1.0, 0.42, 0.38), 0.0065)
	leaving_customers.append({"node": node, "stage": 0, "timer": 0.0, "exit_x": rng.randf_range(-6.0, 6.0)})

func _on_repair_paid(bench_id: String, payout: float, rep: float, _xp: int, _customer_name: String, _device_name: String) -> void:
	var slot := game.slot_def(bench_id)
	if slot.is_empty():
		return
	var pos := Vector3(slot.pos.x, 2.92, slot.pos.y - 0.2)
	spawn_floating_text("+%d €" % int(round(payout)), pos, COL_GOLD, 0.0085)
	spawn_floating_text("+%s rép." % game.fmt_num(rep, 1), pos + Vector3(0, 0.42, 0), COL_MINT, 0.0068)

func _on_staffing_bonus_paid(bench_id: String, _money: float, rep: float) -> void:
	if rep <= 0.001:
		return
	var slot := game.slot_def(bench_id)
	if slot.is_empty():
		return
	var pos := Vector3(slot.pos.x, 2.92, slot.pos.y - 0.2)
	spawn_floating_text("+%s rép. (besoins)" % game.fmt_num(rep, 2), pos + Vector3(0, 0.70, 0), COL_MINT, 0.0060)

func _on_level_up(new_level: int) -> void:
	spawn_floating_text("NIVEAU %d !" % new_level, Vector3(0.0, 3.3, -2.4), COL_CYAN, 0.008)

func _on_game_reset() -> void:
	# Personnages / établis
	for id in workers.keys():
		if is_instance_valid(workers[id]):
			workers[id].queue_free()
	workers.clear()
	for id in bench_visuals.keys():
		if is_instance_valid(bench_visuals[id]):
			bench_visuals[id].queue_free()
	bench_visuals.clear()
	for entry in floats:
		if is_instance_valid(entry.node):
			entry.node.queue_free()
	floats.clear()
	_build_cash_desk_extras()
	_build_shop_level_extras()
	_sync_rooms(true)
	_refresh_main_props()
	_sync_benches()
	_sync_workers()
	_update_seats_visibility()
	_sync_all_customers(true)
	reset_camera()
	# Nouvelle partie / chargement : état appliqué immédiatement, sans fondu.
	_reset_atmosphere_transitions()
	if game != null:
		_apply_time_of_day(game.time_of_day, true)
		_apply_weather(game.weather_mask, true)
	_refresh_grid_world()

func _reset_atmosphere_transitions() -> void:
	_time_target_mode = ""
	_weather_target_mask = -1
	_time_transitioning = false
	_time_blend = 1.0
	_time_params.clear()
	_time_from.clear()
	_time_to.clear()
	_rain_amount = 0.0
	_rain_target = 0.0
	_fog_amount = 0.0
	_fog_target = 0.0
	_lightning_flash = 0.0
	if rain_particles != null:
		rain_particles.emitting = false
		rain_particles.visible = false
	if lightning != null:
		lightning.light_energy = 0.0

func spawn_floating_text(text: String, pos: Vector3, color: Color, pixel_size: float = 0.007) -> void:
	var lbl := PropFactory.label(fx_root, text, pos, color, pixel_size, 62, true, true)
	floats.append({"node": lbl, "t": 0.0, "life": 1.7, "start": pos, "color": color})

# ───────────────────────────── Météo & heure du jour ─────────────────────────────

func _time_mode_params(mode: String) -> Dictionary:
	var sky_top := Color(0.16, 0.50, 0.96)
	var sky_horizon := Color(0.72, 0.92, 1.0)
	var sky_ground := Color(0.52, 0.72, 0.86)
	var sun_color := Color(1.0, 0.95, 0.82)
	var sun_energy := 1.55
	var sun_rot := Vector3(-54.0, -34.0, 0.0)
	var ambient_col := Color(0.72, 0.82, 0.96)
	var ambient_energy := 0.72
	var bg_energy := 1.05
	var lamp_emission := 0.15
	var window_emission := 0.08
	var head_emission := 0.2
	var street_energy := 0.0
	var interior_energy := 0.72
	var interior_col := Color(1.0, 0.90, 0.76)
	var fog_col := FOG_DEFAULT_COLOR
	var fog_density := FOG_DEFAULT_DENSITY
	match mode:
		"dusk":
			sky_top = Color(0.15, 0.15, 0.40)
			sky_horizon = Color(0.98, 0.52, 0.30)
			sky_ground = Color(0.44, 0.28, 0.32)
			sun_color = Color(1.0, 0.56, 0.32)
			sun_energy = 1.05
			sun_rot = Vector3(-22.0, -66.0, 0.0)
			ambient_col = Color(0.60, 0.44, 0.58)
			ambient_energy = 0.60
			bg_energy = 0.82
			lamp_emission = 2.6
			window_emission = 1.4
			head_emission = 2.2
			street_energy = 1.5
			interior_energy = 0.9
			interior_col = Color(1.0, 0.82, 0.62)
			fog_col = Color(0.72, 0.50, 0.46)
			fog_density = 0.015
		"night":
			sky_top = Color(0.012, 0.022, 0.075)
			sky_horizon = Color(0.05, 0.10, 0.22)
			sky_ground = Color(0.035, 0.055, 0.10)
			sun_color = Color(0.44, 0.58, 1.0)
			sun_energy = 0.38
			sun_rot = Vector3(-58.0, 142.0, 0.0)
			ambient_col = Color(0.22, 0.30, 0.54)
			ambient_energy = 0.58
			bg_energy = 0.50
			lamp_emission = 3.8
			window_emission = 2.0
			head_emission = 3.2
			street_energy = 2.4
			interior_energy = 1.25
			interior_col = Color(1.0, 0.88, 0.70)
			fog_col = Color(0.06, 0.09, 0.16)
			fog_density = 0.022
	return {
		"sky_top": sky_top,
		"sky_horizon": sky_horizon,
		"sky_ground": sky_ground,
		"sky_ground_horizon": sky_horizon.darkened(0.22),
		"bg_energy": bg_energy,
		"ambient_col": ambient_col,
		"ambient_energy": ambient_energy,
		"fog_col": fog_col,
		"fog_density": fog_density,
		"sun_color": sun_color,
		"sun_energy": sun_energy,
		"sun_quat": Quaternion.from_euler(Vector3(deg_to_rad(sun_rot.x), deg_to_rad(sun_rot.y), deg_to_rad(sun_rot.z))),
		"lamp_emission": lamp_emission,
		"window_emission": window_emission,
		"head_emission": head_emission,
		"tail_emission": 1.6 if mode == "night" else 0.8,
		"street_energy": street_energy,
		"interior_energy": interior_energy,
		"interior_col": interior_col,
	}

func _lerp_time_params(from: Dictionary, to: Dictionary, t: float) -> Dictionary:
	var out: Dictionary = {}
	for key in ["sky_top", "sky_horizon", "sky_ground", "sky_ground_horizon", "ambient_col", "fog_col", "sun_color", "interior_col"]:
		var c_from: Color = from[key]
		var c_to: Color = to[key]
		out[key] = c_from.lerp(c_to, t)
	for key in ["bg_energy", "ambient_energy", "fog_density", "sun_energy", "lamp_emission", "window_emission", "head_emission", "tail_emission", "street_energy", "interior_energy"]:
		out[key] = lerpf(float(from[key]), float(to[key]), t)
	var q_from: Quaternion = from["sun_quat"]
	var q_to: Quaternion = to["sun_quat"]
	out["sun_quat"] = q_from.slerp(q_to, t)
	return out

func _apply_time_params(p: Dictionary) -> void:
	_time_params = p
	var sky_top: Color = p["sky_top"]
	var sky_horizon: Color = p["sky_horizon"]
	var sky_ground: Color = p["sky_ground"]
	var sky_ground_horizon: Color = p["sky_ground_horizon"]
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_horizon
	sky_mat.ground_bottom_color = sky_ground
	sky_mat.ground_horizon_color = sky_ground_horizon
	env.background_energy_multiplier = float(p["bg_energy"])
	var ambient_col: Color = p["ambient_col"]
	env.ambient_light_color = ambient_col
	env.ambient_light_energy = float(p["ambient_energy"])
	var sun_color: Color = p["sun_color"]
	sun.light_color = sun_color
	sun.light_energy = float(p["sun_energy"])
	var sun_q: Quaternion = p["sun_quat"]
	sun.quaternion = sun_q
	if street_lamp_mat != null:
		street_lamp_mat.emission_energy_multiplier = float(p["lamp_emission"])
	if window_mat != null:
		window_mat.emission_energy_multiplier = float(p["window_emission"])
	if headlight_mat != null:
		headlight_mat.emission_energy_multiplier = float(p["head_emission"])
	if taillight_mat != null:
		taillight_mat.emission_energy_multiplier = float(p["tail_emission"])
	var street_energy := float(p["street_energy"])
	for l in street_lights:
		if is_instance_valid(l):
			l.light_energy = street_energy
	if interior_light != null:
		interior_light.light_energy = float(p["interior_energy"])
		var interior_col: Color = p["interior_col"]
		interior_light.light_color = interior_col
	_refresh_fog()

func _apply_time_of_day(mode: String, instant: bool = false) -> void:
	_time_target_mode = mode
	var target := _time_mode_params(mode)
	if instant or _time_params.is_empty():
		_time_from = target.duplicate(true)
		_time_to = target.duplicate(true)
		_time_blend = 1.0
		_time_transitioning = false
		_apply_time_params(target)
		return
	# Repart des valeurs réellement affichées : un changement en plein fondu ne saute pas.
	_time_from = _time_params.duplicate(true)
	_time_to = target
	_time_blend = 0.0
	_time_transitioning = true

func _process_time_transition(delta: float) -> void:
	if not _time_transitioning:
		return
	_time_blend = minf(1.0, _time_blend + delta / TIME_TRANSITION_DURATION)
	var eased := smoothstep(0.0, 1.0, _time_blend)
	_apply_time_params(_lerp_time_params(_time_from, _time_to, eased))
	if _time_blend >= 1.0:
		_time_transitioning = false

func _refresh_fog() -> void:
	if env == null:
		return
	var fog_density := FOG_DEFAULT_DENSITY
	var fog_col := FOG_DEFAULT_COLOR
	if not _time_params.is_empty():
		fog_density = float(_time_params.get("fog_density", fog_density))
		var tc: Color = _time_params.get("fog_col", fog_col)
		fog_col = tc
	env.fog_light_color = fog_col
	env.fog_enabled = _fog_amount > 0.001
	var eased_fog := smoothstep(0.0, 1.0, clampf(_fog_amount, 0.0, 1.0))
	env.fog_density = fog_density * eased_fog

func _refresh_rain() -> void:
	if rain_particles == null:
		return
	var eased_rain := smoothstep(0.0, 1.0, clampf(_rain_amount, 0.0, 1.0))
	if rain_mat != null:
		var rain_col := rain_mat.albedo_color
		rain_col.a = RAIN_BASE_ALPHA * eased_rain
		rain_mat.albedo_color = rain_col
	rain_particles.visible = _rain_amount > 0.001

func _refresh_weather_visuals() -> void:
	_refresh_rain()
	_refresh_fog()

func _apply_weather(mask: int, instant: bool = false) -> void:
	_weather_target_mask = mask
	var rain_on: bool = (mask & (GameContent.WEATHER_RAIN | GameContent.WEATHER_STORM)) != 0
	var fog_on: bool = (mask & GameContent.WEATHER_FOG) != 0
	_rain_target = 1.0 if rain_on else 0.0
	_fog_target = 1.0 if fog_on else 0.0
	if instant:
		_rain_amount = _rain_target
		_fog_amount = _fog_target
	if rain_particles != null:
		# L'orage implique la pluie, même si elle n'est pas cochée séparément.
		rain_particles.emitting = rain_on
	if (mask & GameContent.WEATHER_STORM) == 0:
		_lightning_flash = 0.0
		if lightning != null:
			lightning.light_energy = 0.0
	_refresh_weather_visuals()

func _process_weather_transition(delta: float) -> void:
	if is_equal_approx(_rain_amount, _rain_target) and is_equal_approx(_fog_amount, _fog_target):
		return
	var step := delta / WEATHER_TRANSITION_DURATION
	_rain_amount = move_toward(_rain_amount, _rain_target, step)
	_fog_amount = move_toward(_fog_amount, _fog_target, step)
	_refresh_weather_visuals()

# ───────────────────────────── Entrées & caméra ─────────────────────────────

# ───────────────────────────── Placement par grille ─────────────────────────────

func _init_grid_placement() -> void:
	if game == null:
		return
	if grid_config == null:
		grid_config = GRID_CONFIG if GRID_CONFIG != null else GridConfig.new()
	grid_manager = GridManager.new()
	grid_manager.apply_config(grid_config)
	grid_obstacle_root = Node3D.new()
	grid_obstacle_root.name = "GridObstacles"
	add_child(grid_obstacle_root)
	grid_debug_overlay = GridDebugOverlay.new()
	grid_debug_overlay.name = "GridDebugOverlay"
	add_child(grid_debug_overlay)
	grid_debug_overlay.set_shown(game.grid_debug_visible)
	placement_manager = PlacementManager.new()
	placement_manager.name = "PlacementManager"
	add_child(placement_manager)
	placement_manager.setup(game, grid_manager, Callable(self, "_create_placeable_visual"))
	placement_manager.placed.connect(_on_grid_object_changed)
	placement_manager.moved.connect(_on_grid_object_changed)
	placement_manager.removed.connect(_on_grid_object_changed)
	_refresh_grid_world()

func _refresh_grid_world() -> void:
	## Reconstruit la grille logique depuis le contenu et sa GridConfig, ajoute les
	## obstacles lus par collisions (§ couche 8 / groupe grid_obstacles), restaure les
	## objets placés puis redessine l'overlay de debug. Aucune lecture du carrelage.
	if grid_manager == null or placement_manager == null or game == null or game.c.is_empty():
		return
	grid_manager.configure_from_content(game.c, game.unlocked_rooms, grid_config)
	for warning_text in grid_manager.config_warnings:
		push_warning("[Grille] " + warning_text)
	_build_grid_obstacle_proxies()
	grid_manager.rebuild_obstacles_from_scene(self, false)
	_configure_connectivity_anchors()
	placement_manager.restore_from_game()
	_refresh_grid_debug_overlay()

func _configure_connectivity_anchors() -> void:
	## Points d'ancrage de connectivité, dérivés du contenu et des volumes physiques :
	## - entrée de chaque zone débloquée (case de la porte réelle pour la pièce qui
	##   contient GameContent.DOOR_INSIDE, bord sud sinon) ;
	## - comptoir fixe et établis actifs d'une pièce débloquée, à partir de leurs volumes
	##   de collision et de la zone lue sur la grille (jamais de nom de pièce ni de
	##   coordonnée de case écrits en dur).
	## Les cellules d'accès des objets placés (étagères, banc, caisse, kiosque) sont
	## ajoutées dynamiquement par le validateur depuis BuildingData.
	if grid_manager == null or game == null or game.c.is_empty():
		return
	grid_manager.clear_service_anchors()
	var door_cell := grid_manager.world_to_cell(Vector3(GameContent.DOOR_INSIDE.x, 0.0, GameContent.DOOR_INSIDE.z))
	var door_zone := grid_manager.get_zone_id(door_cell)
	for room in game.c.rooms:
		var rid := str(room.get("id", ""))
		if rid == "" or not game.unlocked_rooms.has(rid):
			continue
		var rp: Vector2 = room.get("pos", Vector2.ZERO)
		var entry_point := Vector2(rp.x, rp.y - GridManager.ROOM_DEPTH_M * 0.5 + 0.5)
		if rid == door_zone:
			entry_point = Vector2(GameContent.DOOR_INSIDE.x, GameContent.DOOR_INSIDE.z)
		grid_manager.add_entry_anchor_from_world("entry_" + rid, "Entrée — " + str(room.get("name", rid)), rid, entry_point)
	var counter_obs: Dictionary = grid_manager.get_obstacles().get("GridLegacyMainCounter", {})
	if not counter_obs.is_empty():
		var counter_cells: Rect2i = counter_obs.get("cells", Rect2i())
		var counter_zone := grid_manager.get_zone_id(counter_cells.position)
		if counter_zone != "" and game.unlocked_rooms.has(counter_zone):
			grid_manager.add_footprint_anchor_rect("counter", "Comptoir d'accueil", counter_zone, counter_cells)
	for slot in game.c.get("bench_slots", []):
		var sid := str(slot.get("id", ""))
		if sid == "" or not game.bench_levels.has(sid):
			continue
		var bench_obs: Dictionary = grid_manager.get_obstacles().get("GridLegacyBench_%s" % sid, {})
		if bench_obs.is_empty():
			continue
		var bench_cells: Rect2i = bench_obs.get("cells", Rect2i())
		var gating_room := str(slot.get("gating_room", ""))
		if gating_room == "":
			gating_room = grid_manager.get_zone_id(bench_cells.position)
		if gating_room == "" or not game.unlocked_rooms.has(gating_room):
			continue
		grid_manager.add_footprint_anchor_rect("workbench_" + sid, str(slot.get("label", "Établi " + sid)), gating_room, bench_cells)

func _refresh_grid_debug_overlay() -> void:
	if grid_debug_overlay == null or grid_manager == null:
		return
	grid_debug_overlay.rebuild(grid_manager)

func _on_grid_object_changed(_record: Dictionary = {}) -> void:
	_refresh_grid_debug_overlay()

func set_grid_debug_visible(enabled: bool) -> void:
	if grid_debug_overlay == null:
		return
	if enabled:
		_refresh_grid_debug_overlay()
	grid_debug_overlay.set_shown(enabled)

func toggle_grid_debug() -> bool:
	## Bascule l'overlay de debug interne de la grille logique (touche F9).
	if game != null:
		return game.request_grid_debug_toggle()
	set_grid_debug_visible(not (grid_debug_overlay != null and grid_debug_overlay.visible))
	return grid_debug_overlay != null and grid_debug_overlay.visible

func _on_grid_debug_toggled(enabled: bool) -> void:
	set_grid_debug_visible(enabled)

func _build_grid_obstacle_proxies() -> void:
	## Volumes de collision (couche 8, sans interaction) lus automatiquement par GridManager :
	## - murs périphériques de chaque pièce ou parcelle (1 case d'épaisseur, côté intérieur) ;
	## - 12 emplacements d'établis legacy réservés (les établis futurs ne doivent jamais
	##   entrer en conflit avec un objet plaçable) ;
	## - comptoir fixe de l'atelier principal (inclus dans la coque Sculta monolithique).
	if grid_obstacle_root == null:
		return
	for ch in grid_obstacle_root.get_children():
		grid_obstacle_root.remove_child(ch)
		ch.queue_free()
	for room in game.c.rooms:
		var rid := str(room.id)
		var rp: Vector2 = room.pos
		var x0 := rp.x - 7.0
		var x1 := rp.x + 7.0
		var z0 := rp.y - 4.0
		var z1 := rp.y + 4.0
		# Façade sud logique : si la porte réelle se trouve sur ce bord (z0 aligné sur
		# DOOR_WALL_Z), le mur est ouvert autour de la porte pour que la case d'entrée
		# communique avec la pièce sans être bloquée par le comptoir.
		var door_on_z0 := absf(z0 - GameContent.DOOR_WALL_Z) < 0.01 and GameContent.DOOR_INSIDE.x > x0 and GameContent.DOOR_INSIDE.x < x1
		if door_on_z0:
			var gap_start := clampf(GameContent.DOOR_INSIDE.x - GRID_ENTRANCE_OPENING_HALF_M, x0, x1)
			var gap_end := clampf(GameContent.DOOR_INSIDE.x + GRID_ENTRANCE_OPENING_HALF_M, x0, x1)
			if gap_start - x0 > 0.01:
				var lw := gap_start - x0
				_add_grid_obstacle_box("GridWall_%s_SL" % rid, Vector3(x0 + lw * 0.5, 0.8, z0 + 0.5), Vector3(lw, 1.6, 1.0))
			if x1 - gap_end > 0.01:
				var rw := x1 - gap_end
				_add_grid_obstacle_box("GridWall_%s_SR" % rid, Vector3(gap_end + rw * 0.5, 0.8, z0 + 0.5), Vector3(rw, 1.6, 1.0))
		else:
			_add_grid_obstacle_box("GridWall_%s_N" % rid, Vector3(rp.x, 0.8, z0 + 0.5), Vector3(14.0, 1.6, 1.0))
		_add_grid_obstacle_box("GridWall_%s_S" % rid, Vector3(rp.x, 0.8, z1 - 0.5), Vector3(14.0, 1.6, 1.0))
		_add_grid_obstacle_box("GridWall_%s_W" % rid, Vector3(x0 + 0.5, 0.8, rp.y), Vector3(1.0, 1.6, 6.0))
		_add_grid_obstacle_box("GridWall_%s_E" % rid, Vector3(x1 - 0.5, 0.8, rp.y), Vector3(1.0, 1.6, 6.0))
	for slot in game.c.bench_slots:
		var sp: Vector2 = slot.pos
		_add_grid_obstacle_box("GridLegacyBench_%s" % str(slot.id), Vector3(sp.x, 0.45, sp.y), Vector3(2.0, 0.9, 1.1))
	_add_grid_obstacle_box("GridLegacyMainCounter", Vector3(0.0, 0.45, -2.5), Vector3(4.0, 0.9, 1.0))
	# Décor fixe tagué grid_obstacles : converti ici en volumes de collision couche 8.
	# GridManager ne lit ensuite QUE ces collisions, jamais les maillages ni le sol.
	var decor_nodes: Array[Node] = []
	_collect_grid_group_candidates(self, decor_nodes)
	var decor_index := 0
	for node in decor_nodes:
		if node.is_queued_for_deletion() or _has_grid_group_ancestor(node, self):
			continue
		if not (node is Node3D):
			continue
		var bounds := _grid_group_world_aabb(node)
		# Même filtre que l'ancienne lecture : tapis plats, cadres muraux et coques géantes ignorés.
		if bounds.size.x < 0.11 or bounds.size.z < 0.11:
			continue
		if bounds.size.x > 7.0 or bounds.size.z > 7.0:
			continue
		if bounds.size.y < 0.15 or bounds.position.y > 0.85:
			continue
		var rect := Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z)
		var oid := "group_%d_%s" % [decor_index, str(node.name)]
		var body := _add_grid_obstacle_box(
			"GridDecor_%d_%s" % [decor_index, str(node.name)],
			Vector3(rect.position.x + rect.size.x * 0.5, 0.8, rect.position.y + rect.size.y * 0.5),
			Vector3(rect.size.x, 1.6, rect.size.y)
		)
		body.set_meta("grid_obstacle_id", oid)
		body.set_meta("grid_obstacle_source", str(node.get_path()) if node.is_inside_tree() else str(node.name))
		decor_index += 1

func _collect_grid_group_candidates(node: Node, out: Array[Node]) -> void:
	for ch in node.get_children():
		if ch.is_in_group(GridManager.GRID_OBSTACLE_GROUP):
			out.append(ch)
		_collect_grid_group_candidates(ch, out)

func _has_grid_group_ancestor(node: Node, stop_at: Node) -> bool:
	var cur := node.get_parent()
	while cur != null and cur != stop_at:
		if cur.is_in_group(GridManager.GRID_OBSTACLE_GROUP):
			return true
		cur = cur.get_parent()
	return false

func _grid_group_world_aabb(node: Node) -> AABB:
	## AABB monde des maillages d'un nœud tagué, utilisé uniquement pour fabriquer sa
	## boîte de collision couche 8 ; GridManager ne voit ensuite que cette collision.
	var found := false
	var out := AABB()
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi := node as MeshInstance3D
		if mi.is_inside_tree():
			out = mi.global_transform * mi.mesh.get_aabb()
			found = true
	else:
		for desc in node.find_children("*", "MeshInstance3D", true, false):
			var mi2 := desc as MeshInstance3D
			if mi2.mesh == null or not mi2.is_inside_tree():
				continue
			var box: AABB = mi2.global_transform * mi2.mesh.get_aabb()
			if not found:
				out = box
				found = true
			else:
				out = out.merge(box)
	if not found:
		return AABB()
	return out

func _add_grid_obstacle_box(node_name: String, center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = GridManager.OBSTACLE_LAYER
	body.collision_mask = 0
	body.position = center
	body.set_meta("grid_obstacle", true)
	body.set_meta("grid_obstacle_id", node_name)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	grid_obstacle_root.add_child(body)
	return body

func _untag_grid_group_recursive(node: Node) -> void:
	if node.is_in_group(GridManager.GRID_OBSTACLE_GROUP):
		node.remove_from_group(GridManager.GRID_OBSTACLE_GROUP)
	for ch in node.get_children():
		_untag_grid_group_recursive(ch)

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

func _create_placeable_visual(data: BuildingData, rotation_deg: int, _footprint: Vector2i) -> Node3D:
	## Fabrique visuelle d'un objet plaçable : réutilise le mobilier existant, le recentre,
	## l'ajuste à l'empreinte en cases puis applique la rotation de la grille.
	var item := {
		"id": data.prop_id if data.prop_id != "" else data.id,
		"type": data.prop_type, "color": data.prop_color, "scale": data.prop_scale,
	}
	var base := _create_room_item_prop(item)
	base.name = "Model"
	_untag_grid_group_recursive(base)
	base.position = Vector3.ZERO
	base.scale = Vector3.ONE
	base.rotation_degrees = Vector3(0.0, data.prop_yaw, 0.0)
	var wrapper := Node3D.new()
	wrapper.name = "Placeable_" + data.id
	wrapper.add_child(base)
	var bbox := _local_aabb_under(base, wrapper)
	if bbox.size.x > 0.001 and bbox.size.z > 0.001:
		var cs := grid_manager.cell_size if grid_manager != null else 1.0
		var target_w := maxf(0.1, float(data.width_cells) * cs - 0.14)
		var target_d := maxf(0.1, float(data.length_cells) * cs - 0.14)
		var s := minf(target_w / bbox.size.x, target_d / bbox.size.z)
		s = clampf(s, 0.05, 4.0)
		base.scale = Vector3.ONE * s
		base.position = Vector3(
			-(bbox.position.x + bbox.size.x * 0.5) * s,
			-bbox.position.y * s,
			-(bbox.position.z + bbox.size.z * 0.5) * s
		)
	wrapper.rotation_degrees = Vector3(0.0, float(posmod(rotation_deg, 360)), 0.0)
	return wrapper

func begin_placement(building_id: String) -> bool:
	if placement_manager == null:
		return false
	return placement_manager.begin_place(building_id)

func begin_move_placement(uid: String) -> bool:
	if placement_manager == null:
		return false
	return placement_manager.begin_move(uid)

func cancel_placement() -> void:
	if placement_manager != null:
		placement_manager.cancel_active()

func scan_grid() -> Dictionary:
	if placement_manager == null:
		last_scan_report = {"ok": false, "error_count": 1, "errors": [{"type": "no_manager", "object": "ShopWorld", "path": "ShopWorld", "position": [0.0, 0.0, 0.0], "detail": "PlacementManager absent."}], "checked_objects": 0, "checked_cells": 0}
		return last_scan_report
	last_scan_report = placement_manager.scan_scene()
	print(placement_manager.format_scan_report(last_scan_report))
	return last_scan_report

func _pointer_to_ground(screen_pos: Vector2):
	## Intersection du rayon caméra avec le sol de la pièce sous le pointeur.
	if cam == null:
		return null
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.0001:
		return null
	var t := (0.05 - origin.y) / dir.y
	if t <= 0.0:
		return null
	var p := origin + dir * t
	var y := _floor_y_at(p.x, p.z) + 0.05
	t = (y - origin.y) / dir.y
	if t > 0.0:
		p = origin + dir * t
	return p

func _preview_anchor_for_ground(ground: Vector3) -> Vector2i:
	if placement_manager == null or grid_manager == null:
		return Vector2i.ZERO
	var data := placement_manager.get_active_data()
	var cell := grid_manager.world_to_cell(ground)
	if data == null:
		return cell
	var fp := data.footprint_cells(placement_manager.get_preview_rotation())
	return cell - Vector2i(fp.x / 2, fp.y / 2)

func _handle_placement_input(event: InputEvent) -> bool:
	if placement_manager == null or not placement_manager.is_active():
		return false
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var hit = _pointer_to_ground(mm.position)
		if hit != null:
			placement_manager.set_preview_anchor(_preview_anchor_for_ground(hit))
		get_viewport().set_input_as_handled()
		return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			get_viewport().set_input_as_handled()
			return true
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var hit = _pointer_to_ground(mb.position)
			if hit != null:
				placement_manager.set_preview_anchor(_preview_anchor_for_ground(hit))
			placement_manager.confirm_preview()
			get_viewport().set_input_as_handled()
			return true
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			placement_manager.cancel_active()
			get_viewport().set_input_as_handled()
			return true
		get_viewport().set_input_as_handled()
		return true
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_R:
				placement_manager.rotate_preview()
				get_viewport().set_input_as_handled()
				return true
			if k.keycode == KEY_ESCAPE or k.keycode == KEY_BACKSPACE:
				placement_manager.cancel_active()
				get_viewport().set_input_as_handled()
				return true
			if k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER:
				placement_manager.confirm_preview()
				get_viewport().set_input_as_handled()
				return true
	return false

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var fk := event as InputEventKey
		if fk.pressed and not fk.echo and fk.keycode == KEY_F9:
			toggle_grid_debug()
			get_viewport().set_input_as_handled()
			return
	if placement_manager != null and placement_manager.is_active():
		if _handle_placement_input(event):
			return
		if event is InputEventMouseButton or event is InputEventMouseMotion:
			return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			dragging = mb.pressed and not input_locked
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			if not input_locked:
				cam_zoom_target = clampf(cam_zoom_target - 0.08, CAM_ZOOM_MIN, CAM_ZOOM_MAX)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if not input_locked:
				cam_zoom_target = clampf(cam_zoom_target + 0.08, CAM_ZOOM_MIN, CAM_ZOOM_MAX)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if not input_locked:
				_try_pick_room(mb.position)
	elif event is InputEventMouseMotion and dragging:
		var mm := event as InputEventMouseMotion
		if input_locked:
			return
		var axes := _ground_axes()
		cam_focus_target -= axes[1] * mm.relative.x * 0.03 * cam_zoom
		cam_focus_target += axes[0] * mm.relative.y * 0.03 * cam_zoom
		_clamp_cam_target()

func _ground_axes() -> Array:
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	var right := cam.global_transform.basis.x
	right.y = 0.0
	return [fwd.normalized(), right.normalized()]

func _clamp_cam_xz(point: Vector3) -> Vector3:
	return Vector3(clampf(point.x, CAM_BOUNDS_MIN.x, CAM_BOUNDS_MAX.x), point.y, clampf(point.z, CAM_BOUNDS_MIN.z, CAM_BOUNDS_MAX.z))

func _clamp_cam_target() -> void:
	cam_focus_target = _clamp_cam_xz(cam_focus_target)
	cam_focus_target.y = CAM_PAN_Y

func _try_pick_room(screen_pos: Vector2) -> void:
	if cam == null:
		return
	var world := get_world_3d()
	if world == null:
		return
	var origin := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 160.0, 2)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var collider = hit.get("collider")
	if collider != null and collider.has_meta("room_id"):
		room_clicked.emit(str(collider.get_meta("room_id")))

func _process_camera(delta: float) -> void:
	if dragging and input_locked:
		dragging = false
	if not input_locked and cam != null:
		var axes := _ground_axes()
		var fwd: Vector3 = axes[0]
		var right: Vector3 = axes[1]
		var pan := Vector3.ZERO
		if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			pan += fwd
		if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			pan -= fwd
		if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			pan += right
		if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			pan -= right
		pan.y = 0.0
		if pan.length_squared() > 0.001:
			cam_focus_target += pan.normalized() * 14.0 * cam_zoom * delta
			_clamp_cam_target()
	var k := 1.0 - exp(-6.5 * delta)
	cam_target = cam_target.lerp(cam_focus_target, k)
	cam_zoom = lerpf(cam_zoom, cam_zoom_target, k)
	_update_camera()

# ───────────────────────────── Boucle de rendu ─────────────────────────────

func _process(delta: float) -> void:
	if game == null:
		return
	if game.time_of_day != _time_target_mode:
		_apply_time_of_day(game.time_of_day)
	if game.weather_mask != _weather_target_mask:
		_apply_weather(game.weather_mask)
	_process_time_transition(delta)
	_process_weather_transition(delta)
	var actor_delta := delta * clampf(game_speed, 0.1, 8.0)
	_process_camera(delta)
	_process_workers(actor_delta)
	_process_customers(actor_delta)
	_process_leaving(actor_delta)
	_process_benches()
	_process_traffic(delta)
	_process_pedestrians(delta)
	_process_weather_fx(delta)
	_process_floats(delta)

func _floor_y_at(x: float, z: float) -> float:
	## Hauteur du sol sous (x, z) : atelier principal à 0, pièces annexes surélevées à 0,11.
	if absf(x) <= 7.05 and absf(z) <= 4.05:
		return 0.0
	if game != null:
		for room in game.c.rooms:
			if str(room.id) == "main_workshop":
				continue
			var rp: Vector2 = room.pos
			if absf(x - rp.x) <= 7.0 and absf(z - rp.y) <= 4.0:
				return 0.11
	return 0.0

func _move_character(node: CharacterVisual, target: Vector3, delta: float, speed: float) -> bool:
	if not is_instance_valid(node):
		return true
	var pos := node.global_position
	var flat_pos := Vector3(pos.x, 0.0, pos.z)
	var flat_target := Vector3(target.x, 0.0, target.z)
	var dist := flat_pos.distance_to(flat_target)
	var y_k := clampf(delta * 12.0, 0.0, 1.0)
	if dist > 0.07:
		var step := minf(dist, speed * delta)
		var new_pos := flat_pos.move_toward(flat_target, step)
		# La hauteur suit le sol de la zone traversée (annexes surélevées, atelier principal, extérieur).
		node.global_position = Vector3(new_pos.x, lerpf(pos.y, _floor_y_at(new_pos.x, new_pos.z), y_k), new_pos.z)
		var dir := flat_target - flat_pos
		if dir.length_squared() > 0.0001:
			dir = dir.normalized()
			var desired_yaw := atan2(-dir.x, -dir.z)
			node.rotation.y = lerp_angle(node.rotation.y, desired_yaw, clampf(delta * 11.0, 0.0, 1.0))
		return flat_pos.move_toward(flat_target, step).distance_to(flat_target) <= 0.07
	node.global_position = Vector3(flat_target.x, lerpf(pos.y, _floor_y_at(flat_target.x, flat_target.z), y_k), flat_target.z)
	return true

func _customer_walk(node: CharacterVisual, target: Vector3, delta: float, speed: float) -> bool:
	var p := node.global_position
	var outside := p.z < GameContent.DOOR_WALL_Z
	var target_outside := target.z < GameContent.DOOR_WALL_Z
	if outside != target_outside:
		# Franchissement du mur d'entrée : rejoindre le couloir de la porte (x≈0), puis traverser
		# vers le point opposé. Sans ce point de passage, un client visant un siège latéral
		# rebroussait chemin indéfiniment devant la porte.
		if absf(p.x) > GameContent.DOOR_CORRIDOR_HALF_WIDTH:
			var near_door: Vector3 = GameContent.DOOR_OUTSIDE if outside else GameContent.DOOR_INSIDE
			if not _move_character(node, near_door, delta, speed):
				return false
		var far_door: Vector3 = GameContent.DOOR_INSIDE if outside else GameContent.DOOR_OUTSIDE
		if not _move_character(node, far_door, delta, speed):
			return false
	return _move_character(node, target, delta, speed)

func _process_workers(delta: float) -> void:
	for id in workers.keys():
		if not workers.has(id):
			continue
		var node = workers[id]
		if not is_instance_valid(node):
			workers.erase(id)
			continue
		var info := _worker_target(id)
		var arrived := _move_character(node, info.target, delta, 4.0)
		var is_cashier: bool = info.is_cashier
		var busy: bool = info.busy
		var bench_id := str(info.bench_id)
		if arrived:
			# Face au comptoir (clients au sud) ou face à l'établi (au nord).
			var face_yaw := PI if (bench_id != "" and not is_cashier and not busy) else 0.0
			node.rotation.y = lerp_angle(node.rotation.y, face_yaw, clampf(delta * 10.0, 0.0, 1.0))
		game.set_worker_at_counter(id, arrived and (is_cashier or busy))
		if bench_id != "":
			game.set_bench_present(bench_id, arrived and not is_cashier and not busy)
		var task := game.get_worker_progress(id)
		var working := false
		var donut := false
		var prog := 0.0
		var col := COL_GREEN
		if str(task.type) != "":
			if str(task.type) == "intake":
				col = COL_CYAN
			elif str(task.type) == "checkout":
				col = COL_GOLD
			if arrived:
				working = true
				donut = true
				prog = float(task.progress)
		node.animate(delta, not arrived, working, false, 4.0)
		node.set_donut(prog, col, donut)

func customer_facing_yaw(seated: bool, seat_idx: int) -> float:
	# Modèle tourné vers -Z local : PI = face au comptoir et à la pièce (+Z),
	# -PI/2 = sièges du rang ouest face à l'est, 0 = rangée nord face au sud.
	if not seated:
		return PI
	return -PI * 0.5 if seat_idx < 7 else 0.0

func _process_customers(delta: float) -> void:
	var seen: Dictionary = {}
	for cust in game.customers:
		seen[cust.id] = true
		var entry = customer_vis.get(cust.id)
		if entry == null:
			entry = _ensure_customer_visual(cust, false)
		var node: CharacterVisual = entry.node
		if not is_instance_valid(node):
			customer_vis.erase(cust.id)
			continue
		if not bool(entry.entered):
			var at_lobby := _move_character(node, GameContent.LOBBY_POINT, delta, 3.55)
			node.animate(delta, true, false, false, 3.55)
			node.set_donut(0.0, Color.WHITE, false)
			game.set_customer_at_counter(str(cust.id), false)
			if at_lobby:
				entry.entered = true
			continue
		var tinfo: Dictionary = game.customer_target_info(cust)
		var arrived := _customer_walk(node, tinfo.point, delta, 3.55)
		var seated := arrived and bool(tinfo.seated)
		var needs_counter: bool = bool(cust.get("checkout_pending", false)) or bool(cust.get("is_in_intake", false))
		game.set_customer_at_counter(str(cust.id), arrived and needs_counter)
		if arrived:
			var seat_idx := int(cust.get("place", {}).get("index", 0))
			var face_yaw := customer_facing_yaw(seated, seat_idx)
			node.rotation.y = lerp_angle(node.rotation.y, face_yaw, clampf(delta * 9.0, 0.0, 1.0))
		node.animate(delta, not arrived, false, seated, 3.55)
		node.set_donut(0.0, Color.WHITE, false)
	# Client retiré sans signal (sécurité)
	for id in customer_vis.keys():
		if not seen.has(id):
			_on_customer_removed({"id": id}, "left")

func _process_leaving(delta: float) -> void:
	for i in range(leaving_customers.size() - 1, -1, -1):
		var entry: Dictionary = leaving_customers[i]
		var node: CharacterVisual = entry.node
		if not is_instance_valid(node):
			leaving_customers.remove_at(i)
			continue
		entry.timer = float(entry.timer) + delta
		if int(entry.stage) == 0:
			var at_lobby := _customer_walk(node, GameContent.LOBBY_POINT, delta, 3.75)
			node.animate(delta, true, false, false, 3.75)
			if at_lobby:
				entry.stage = 1
		else:
			var exit_target := Vector3(float(entry.exit_x), 0.0, GameContent.EXIT_OUTSIDE.z)
			var at_exit := _move_character(node, exit_target, delta, 3.95)
			node.animate(delta, not at_exit, false, false, 3.95)
			if at_exit or float(entry.timer) > 11.0:
				node.queue_free()
				leaving_customers.remove_at(i)

func _process_benches() -> void:
	for bench_id in bench_visuals.keys():
		var bv = bench_visuals[bench_id]
		if not is_instance_valid(bv):
			continue
		var job = game.bench_jobs.get(bench_id)
		var cjob = game.bench_completed.get(bench_id)
		var dev_id := ""
		if job != null:
			dev_id = str(job.device_id)
		elif cjob != null:
			dev_id = str(cjob.device_id)
		if dev_id == "":
			bv.set_device("", "", Color.WHITE)
			bv.set_state(false, false)
		else:
			var data := game.device_by_id(dev_id)
			var cat := str(data.get("category", "Smartphone"))
			var cat_col: Color = game.c.category_colors.get(cat, Color(0.4, 0.7, 0.9))
			bv.set_device(dev_id, cat, cat_col)
			var present := bool(game.bench_present.get(bench_id, not game.world_attached))
			bv.set_state(job != null and present, cjob != null)

func _process_traffic(delta: float) -> void:
	# Cycle décoratif des feux : vert 5,5 s, orange 1,2 s, rouge 5,3 s.
	_traffic_light_clock = fmod(_traffic_light_clock + delta, 12.0)
	var active_lens := 2
	if _traffic_light_clock >= 6.7:
		active_lens = 0
	elif _traffic_light_clock >= 5.5:
		active_lens = 1
	for mats in traffic_lights:
		for i in 3:
			var lens_mat: StandardMaterial3D = mats[i]
			lens_mat.emission_energy_multiplier = 2.2 if i == active_lens else 0.03
	_update_vehicles(delta, active_lens)

func _update_vehicles(delta: float, active_lens: int) -> void:
	if delta <= 0.0:
		return
	var accel := 4.5
	var brake := 8.0
	var loop_len := TRAFFIC_LOOP_LENGTH
	for lane_dir in [1, -1]:
		# Position curviligne p dans le sens de circulation, triée sur la boucle.
		var lane: Array = []
		for v in vehicles:
			if int(v.dir) != int(lane_dir) or not is_instance_valid(v.node):
				continue
			var raw_p := (float(v.x) - TRAFFIC_LOOP_MIN_X) if int(lane_dir) > 0 else (TRAFFIC_LOOP_MAX_X - float(v.x))
			lane.append({"v": v, "p": fposmod(raw_p, loop_len)})
		if lane.is_empty():
			continue
		lane.sort_custom(func(a, b): return float(a.p) < float(b.p))
		var line_p := (TRAFFIC_STOP_LINE_EAST_X - TRAFFIC_LOOP_MIN_X) if int(lane_dir) > 0 else (TRAFFIC_LOOP_MAX_X - TRAFFIC_STOP_LINE_WEST_X)
		var stop_p := line_p - 0.3
		var count := lane.size()
		var updates: Array = []
		for i in count:
			var v: Dictionary = lane[i].v
			var p: float = float(lane[i].p)
			var half_len := float(v.length) * 0.5
			var p_front := p + half_len
			var cruise := float(v.cruise)
			var cur_v := float(v.v)
			var d_line := fposmod(stop_p - p_front, loop_len)
			var stop_required := false
			if active_lens == 0:
				stop_required = true
			elif active_lens == 1:
				# Orange : franchir si le véhicule est trop près pour s'arrêter en douceur.
				stop_required = d_line > cur_v * cur_v / (2.0 * brake) + 0.35
			var allowed := cruise
			var advance_limit := loop_len
			if stop_required:
				allowed = minf(allowed, sqrt(2.0 * brake * maxf(0.0, d_line)))
				advance_limit = d_line
			if count > 1:
				# Distance circulaire au véhicule de devant, avec marge de sécurité.
				var leader: Dictionary = lane[(i + 1) % count].v
				var diff := fposmod(float(lane[(i + 1) % count].p) - p, loop_len)
				var gap := diff - half_len - float(leader.length) * 0.5 - TRAFFIC_FOLLOW_GAP if diff > 0.0001 else 0.0
				var gap_avail := maxf(0.0, gap)
				allowed = minf(allowed, sqrt(2.0 * brake * gap_avail))
				advance_limit = minf(advance_limit, gap_avail)
			var next_v := cur_v
			if next_v > allowed:
				next_v = maxf(allowed, next_v - brake * delta)
			else:
				next_v = minf(allowed, next_v + accel * delta)
			var advance := next_v * delta
			if advance > advance_limit:
				advance = maxf(0.0, advance_limit)
				next_v = advance / delta
			updates.append({"v": v, "next_p": fposmod(p + advance, loop_len), "v_next": next_v, "advance": advance})
		for u in updates:
			var v: Dictionary = u.v
			var node = v.node
			var next_p: float = float(u.next_p)
			var new_x := (next_p + TRAFFIC_LOOP_MIN_X) if int(lane_dir) > 0 else (TRAFFIC_LOOP_MAX_X - next_p)
			v.x = new_x
			v.v = float(u.v_next)
			node.position.x = new_x
			if float(u.advance) > 0.0:
				for wheel in v.wheels:
					if wheel is Array:
						# Roue Kenney (Car Kit) : essieu X local, rayon final dans l'élément 1.
						var wn: Node3D = wheel[0] as Node3D
						if is_instance_valid(wn):
							wn.rotate_object_local(Vector3.RIGHT, -float(u.advance) / maxf(0.08, float(wheel[1])))
					elif is_instance_valid(wheel):
						wheel.rotation.z -= float(u.advance) / TRAFFIC_WHEEL_RADIUS

func _process_pedestrians(delta: float) -> void:
	for p in pedestrians:
		var node: CharacterVisual = p.node
		if not is_instance_valid(node):
			continue
		var x: float = node.position.x + float(p.dir) * float(p.speed) * delta
		if x > 36.0:
			x = -32.0
		elif x < -32.0:
			x = 36.0
		node.position.x = x
		node.animate(delta, true, false, false, float(p.speed))

func _process_weather_fx(delta: float) -> void:
	if (_weather_target_mask & GameContent.WEATHER_STORM) != 0:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = rng.randf_range(4.5, 9.0)
			_lightning_flash = 0.24
		if _lightning_flash > 0.0:
			_lightning_flash = maxf(0.0, _lightning_flash - delta)
			var k := _lightning_flash / 0.24
			lightning.light_energy = 1.2 * k * k
		else:
			lightning.light_energy = 0.0
	else:
		_lightning_timer = minf(_lightning_timer, 5.0)
		lightning.light_energy = 0.0

func _process_floats(delta: float) -> void:
	for i in range(floats.size() - 1, -1, -1):
		var f: Dictionary = floats[i]
		var lbl: Label3D = f.node
		if not is_instance_valid(lbl):
			floats.remove_at(i)
			continue
		f.t = float(f.t) + delta
		var life: float = float(f.life)
		var k: float = clampf(float(f.t) / life, 0.0, 1.0)
		lbl.position = Vector3(f.start.x, float(f.start.y) + 1.35 * k * (1.0 - 0.25 * k), f.start.z)
		var alpha := 1.0 - smoothstep(0.62, 1.0, k)
		var col: Color = f.color
		lbl.modulate = Color(col.r, col.g, col.b, alpha)
		if float(f.t) >= life:
			lbl.queue_free()
			floats.remove_at(i)
