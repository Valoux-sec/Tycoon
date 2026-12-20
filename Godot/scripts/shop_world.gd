class_name ShopWorld
extends Node3D
## Scène 3D procédurale de l'atelier : boutique, pièces, extérieur, circulation,
## personnages animés, établis, donuts de progression, météo et heure du jour.
## Remplace IsometricSetup / ExteriorEnvironmentController / ShopVisuals / RoomModuleController.

signal room_clicked(room_id: String)

## Vue isométrique stricte de tycoon : projection orthographique, lacet 45°,
## plongée 35,264° (angle isométrique classique, comme Lumber Inc).
const ISO_OFFSET := Vector3(1.0, 1.0, -1.0)
const ISO_CAM_DISTANCE := 44.0
const ISO_VIEW_HEIGHT := 21.0
const CAM_HOME_TARGET := Vector3(0.8, 0.5, 0.9)
const CAM_ZOOM_MIN := 0.10
const CAM_ZOOM_MAX := 1.5
const CAM_BOUNDS_MIN := Vector3(-19.0, 0.0, -5.5)
const CAM_BOUNDS_MAX := Vector3(23.0, 3.5, 27.5)
const CAM_PAN_Y := 0.5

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
var street_lights: Array = []
var street_lamp_mat: StandardMaterial3D
var window_mat: StandardMaterial3D
var headlight_mat: StandardMaterial3D
var taillight_mat: StandardMaterial3D
var _applied_time: String = ""
var _applied_weather: int = -1
var _lightning_timer: float = 5.0
var _lightning_flash: float = 0.0

# Contenus dynamiques
var room_nodes: Dictionary = {}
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

# ───────────────────────────── Initialisation ─────────────────────────────

func setup(p_game: TycoonGame) -> void:
	game = p_game
	rng.seed = 77219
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
	_build_room_colliders()
	_build_exterior()
	_sync_rooms(true)
	_refresh_main_props()
	_sync_benches()
	_sync_workers()
	_update_seats_visibility()
	_sync_all_customers(true)
	_apply_time_of_day(game.time_of_day)
	_apply_weather(game.weather_mask)
	game.customer_added.connect(_on_customer_added)
	game.customer_removed.connect(_on_customer_removed)
	game.repair_paid.connect(_on_repair_paid)
	game.room_updated.connect(_on_room_updated)
	game.bench_added.connect(_on_bench_added)
	game.bench_updated.connect(_on_bench_updated)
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
	env.adjustment_contrast = 1.03
	env.adjustment_saturation = 1.15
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
	var rain_mat := PropFactory.unique_mat(Color(0.62, 0.78, 0.96, 0.5), 0.4, 0.2, true)
	rain_mesh.material = rain_mat
	rain_particles.mesh = rain_mesh
	rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_particles.emitting = false
	weather_root.add_child(rain_particles)

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ISO_VIEW_HEIGHT
	cam.near = 0.3
	cam.far = 240.0
	add_child(cam)
	cam.current = true
	_update_camera()

func _update_camera() -> void:
	if cam == null:
		return
	cam.size = ISO_VIEW_HEIGHT * cam_zoom
	cam.position = cam_target + _cam_offset
	cam.look_at(cam_target, Vector3.UP)

func reset_camera() -> void:
	_focus_room_id = ""
	_panel_inset = 0.0
	cam_focus_target = CAM_HOME_TARGET
	cam_zoom_target = 1.0

func focus_camera_on(point: Vector3, zoom_level: float = 1.0) -> void:
	## Centre la caméra isométrique sur un point avec un zoom donné (captures, gros plans).
	_focus_room_id = ""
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
	var base := Vector3(room.pos.x, 0.5, room.pos.y + 0.15)
	var vis_h := ISO_VIEW_HEIGHT * zoom_t
	var view_h := maxf(1.0, get_viewport().get_visible_rect().size.y)
	var shift := (_panel_inset / view_h) * vis_h
	# Droite écran de la caméra isométrique : déplacer la cible ainsi fait glisser la scène à gauche.
	var screen_right := Vector3(ISO_OFFSET.z, 0.0, -ISO_OFFSET.x).normalized()
	cam_focus_target = _clamp_cam_xz(base + screen_right * shift)
	cam_focus_target.y = CAM_PAN_Y
	cam_zoom_target = zoom_t

# ───────────────────────────── Boutique (coque principale) ─────────────────────────────

func _build_shop_shell() -> void:
	# Sol en damier
	for ix in 14:
		for iz in 8:
			var c := COL_FLOOR_A if (ix + iz) % 2 == 0 else COL_FLOOR_B
			PropFactory.box(self, Vector3(0.985, 0.12, 0.985), Vector3(-6.5 + ix, -0.06, -3.5 + iz), c)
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
	# Plantes et déco fixe
	for p in [Vector3(-6.2, 0.0, 3.35), Vector3(6.2, 0.0, 3.35), Vector3(-5.2, 0.0, 3.35)]:
		var plant := PropFactory.create_room_prop("plant", Color(0.22, 0.58, 0.33), Vector3(0.72, 0.72, 0.72))
		plant.position = p
		add_child(plant)
	# Tapis de file d'attente à l'entrée (bleu nuit, liserés cyan et orange)
	PropFactory.box(self, Vector3(3.2, 0.012, 0.92), Vector3(0, 0.006, -3.44), COL_NAVY)
	PropFactory.box(self, Vector3(2.8, 0.010, 0.60), Vector3(0, 0.012, -3.44), COL_NAVY.lightened(0.12))
	PropFactory.box(self, Vector3(2.8, 0.010, 0.07), Vector3(0, 0.013, -3.72), COL_ORANGE)
	PropFactory.box(self, Vector3(2.8, 0.010, 0.07), Vector3(0, 0.013, -3.16), COL_ACCENT)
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
	# Panneau d'outils mural derrière les établis
	PropFactory.box(self, Vector3(6.0, 1.20, 0.08), Vector3(4.1, 1.82, 3.85), Color(0.17, 0.22, 0.29))
	PropFactory.box(self, Vector3(6.08, 0.08, 0.12), Vector3(4.1, 2.44, 3.83), COL_TRIM.darkened(0.15))
	for i in 9:
		var tool_col: Color = [Color(0.92, 0.72, 0.25), Color(0.85, 0.32, 0.28), Color(0.30, 0.72, 0.88), Color(0.72, 0.76, 0.8)][i % 4]
		PropFactory.box(self, Vector3(0.10, 0.32 + (i % 3) * 0.10, 0.05), Vector3(1.7 + i * 0.58, 1.82, 3.80), tool_col)
	# Cadres muraux (mur nord)
	for poster in [[-3.6, 1.95, 1.2, 0.8, Color(0.85, 0.42, 0.30)], [-1.9, 1.95, 0.8, 1.0, Color(0.24, 0.55, 0.72)]]:
		PropFactory.box(self, Vector3(poster[2] + 0.12, poster[3] + 0.12, 0.06), Vector3(poster[0], poster[1], 3.855), Color(0.10, 0.13, 0.17))
		PropFactory.box(self, Vector3(poster[2], poster[3], 0.04), Vector3(poster[0], poster[1], 3.81), poster[4])
	# Cadres muraux (mur ouest)
	for poster in [[1.3, 1.85, 1.1, 0.85, Color(0.86, 0.68, 0.28)], [-0.2, 1.85, 1.1, 0.85, Color(0.36, 0.62, 0.52)]]:
		PropFactory.box(self, Vector3(0.06, poster[3] + 0.12, poster[2] + 0.12), Vector3(-6.855, poster[1], poster[0]), Color(0.10, 0.13, 0.17))
		PropFactory.box(self, Vector3(0.04, poster[3], poster[2]), Vector3(-6.81, poster[1], poster[0]), poster[4])
	# Horloge murale
	PropFactory.cyl(self, 0.30, 0.30, 0.07, Vector3(-0.4, 2.35, 3.86), Color(0.13, 0.16, 0.2), Vector3(90, 0, 0), null, 20)
	PropFactory.cyl(self, 0.25, 0.25, 0.08, Vector3(-0.4, 2.35, 3.84), Color(0.9, 0.92, 0.94), Vector3(90, 0, 0), null, 20)
	PropFactory.box(self, Vector3(0.035, 0.18, 0.03), Vector3(-0.4, 2.42, 3.79), Color(0.1, 0.12, 0.14))
	PropFactory.box(self, Vector3(0.14, 0.035, 0.03), Vector3(-0.33, 2.35, 3.79), Color(0.1, 0.12, 0.14))
	# Éclairage intérieur
	interior_light = OmniLight3D.new()
	interior_light.position = Vector3(0.0, 3.3, 0.6)
	interior_light.light_color = Color(1.0, 0.90, 0.76)
	interior_light.light_energy = 0.55
	interior_light.omni_range = 16.0
	interior_light.omni_attenuation = 1.1
	interior_light.shadow_enabled = false
	add_child(interior_light)

func _make_chair(pos: Vector3, facing: String) -> Node3D:
	var root := Node3D.new()
	root.position = pos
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
	window_mat = PropFactory.unique_mat(Color(1.0, 0.82, 0.5), 0.05)
	headlight_mat = PropFactory.unique_mat(Color(0.95, 0.95, 0.85), 0.15)
	taillight_mat = PropFactory.unique_mat(Color(0.9, 0.18, 0.14), 0.4)
	# Sol général : herbe verte lumineuse (inspiration Lumber Inc)
	PropFactory.box(exterior_root, Vector3(78, 0.12, 84), Vector3(2, -0.14, 6), Color(0.30, 0.60, 0.34))
	# Trottoir nord, cour, route, trottoir sud (palette claire et saturée)
	PropFactory.box(exterior_root, Vector3(68, 0.10, 3.4), Vector3(2, -0.01, -7.55), Color(0.66, 0.70, 0.75))
	PropFactory.box(exterior_root, Vector3(68, 0.18, 0.22), Vector3(2, 0.02, -9.25), Color(0.86, 0.89, 0.92))
	PropFactory.box(exterior_root, Vector3(68, 0.08, 6.2), Vector3(2, -0.02, -12.35), Color(0.24, 0.28, 0.35))
	PropFactory.box(exterior_root, Vector3(68, 0.16, 0.22), Vector3(2, 0.0, -15.55), Color(0.80, 0.83, 0.87))
	PropFactory.box(exterior_root, Vector3(68, 0.10, 2.4), Vector3(2, -0.01, -16.85), Color(0.60, 0.64, 0.69))
	# Cour et allée devant la boutique
	PropFactory.box(exterior_root, Vector3(18.5, 0.06, 1.7), Vector3(0, 0.005, -4.95), Color(0.42, 0.46, 0.52))
	PropFactory.box(exterior_root, Vector3(3.3, 0.08, 1.55), Vector3(0, 0.018, -5.15), Color(0.54, 0.58, 0.63))
	# Tapis de bienvenue devant la porte (fines bandes bleu nuit, cyan et orange)
	PropFactory.box(exterior_root, Vector3(2.6, 0.008, 0.95), Vector3(0, 0.062, -5.15), COL_NAVY)
	PropFactory.box(exterior_root, Vector3(2.2, 0.004, 0.64), Vector3(0, 0.068, -5.15), COL_NAVY.lightened(0.12))
	PropFactory.box(exterior_root, Vector3(2.2, 0.004, 0.08), Vector3(0, 0.070, -5.53), COL_ORANGE)
	PropFactory.box(exterior_root, Vector3(2.2, 0.004, 0.08), Vector3(0, 0.070, -4.77), COL_ACCENT)
	# Marquage routier
	for i in 19:
		PropFactory.box(exterior_root, Vector3(1.0, 0.018, 0.11), Vector3(-30 + i * 3.3, 0.026, -12.35), Color(1.0, 0.80, 0.25))
	PropFactory.box(exterior_root, Vector3(68, 0.018, 0.07), Vector3(2, 0.024, -9.72), Color(0.88, 0.90, 0.93))
	PropFactory.box(exterior_root, Vector3(68, 0.018, 0.07), Vector3(2, 0.024, -14.98), Color(0.88, 0.90, 0.93))
	# Passage piéton à x = 8
	for i in 5:
		PropFactory.box(exterior_root, Vector3(0.55, 0.02, 5.5), Vector3(6.6 + i * 0.7, 0.03, -12.35), Color(0.92, 0.94, 0.96))
	PropFactory.box(exterior_root, Vector3(0.22, 0.02, 2.8), Vector3(5.1, 0.03, -11.05), Color(0.92, 0.94, 0.96))
	PropFactory.box(exterior_root, Vector3(0.22, 0.02, 2.8), Vector3(10.9, 0.03, -13.65), Color(0.92, 0.94, 0.96))
	# Plaques d'égout / détails
	for x in [-6.0, 16.0]:
		PropFactory.cyl(exterior_root, 0.38, 0.38, 0.025, Vector3(x, 0.026, -11.2), Color(0.08, 0.09, 0.11), Vector3.ZERO, null, 16)
	# Trottoirs et arbres (dégagés devant la Réserve et les autres salles de l'aile est)
	# Sapins côté intérieur du trottoir, piétons côté bordure (côté caméra) : les
	# piétons restent visibles et ne traversent plus le feuillage.
	for x in [-11.0, 9.0, -22.0, 21.0]:
		_make_tree(Vector3(x, 0.04, -6.4))
	for x in [-15.0, -1.5, 12.0, 24.0]:
		_make_tree(Vector3(x, -0.02, -16.0), 0.85)
	# Réverbères
	for x in [-27.0, -15.0, -6.5, 3.0, 26.0, 32.5]:
		_make_street_lamp(x, -6.15)
	# Feux tricolores face au trafic : lentilles vers l'ouest (voie +X) et vers l'est (voie -X).
	_make_traffic_light(Vector3(5.55, 0.03, -9.55), -90.0)
	_make_traffic_light(Vector3(10.45, 0.03, -15.25), 90.0)
	# Grands immeubles en arrière-plan (nord) : façades pastel façon décor cartoon
	var blds := [[-25.0, 8.0, 6.5, Color(0.36, 0.55, 0.80)], [-15.0, 9.0, 9.0, Color(0.88, 0.58, 0.40)], [-5.0, 9.0, 7.0, Color(0.42, 0.67, 0.62)], [5.0, 9.0, 11.0, Color(0.72, 0.55, 0.82)], [15.0, 9.0, 8.0, Color(0.90, 0.70, 0.36)], [25.0, 9.0, 10.0, Color(0.40, 0.62, 0.84)], [34.0, 8.0, 7.0, Color(0.80, 0.48, 0.46)]]
	for b in blds:
		var bx: float = b[0]
		var bw: float = b[1]
		var bh: float = b[2]
		var col: Color = b[3]
		PropFactory.box(exterior_root, Vector3(bw, bh, 6.0), Vector3(bx, bh * 0.5, 41.0), col)
		PropFactory.box(exterior_root, Vector3(bw + 0.2, 0.25, 6.2), Vector3(bx, bh + 0.1, 41.0), col.lightened(0.18))
		var cols := int(bw / 1.7)
		var rows := int(bh / 1.6)
		for ix in cols:
			for iy in rows:
				var wx := bx - bw * 0.5 + 0.9 + ix * 1.7
				var wy := 1.1 + iy * 1.55
				PropFactory.box(exterior_root, Vector3(0.72, 0.84, 0.06), Vector3(wx, wy, 37.96), Color(1.0, 0.84, 0.55), Vector3.ZERO, window_mat)
	# Buissons / bacs devant la boutique
	for sx in [-2.9, 2.9]:
		PropFactory.box(exterior_root, Vector3(1.05, 0.48, 0.55), Vector3(sx, 0.24, -5.0), Color(0.32, 0.36, 0.4))
		PropFactory.sphere(exterior_root, 0.42, Vector3(sx - 0.2, 0.62, -5.0), Color(0.22, 0.60, 0.32), Vector3(1.0, 0.8, 0.85))
		PropFactory.sphere(exterior_root, 0.36, Vector3(sx + 0.22, 0.60, -4.95), Color(0.28, 0.68, 0.37), Vector3(1.0, 0.8, 0.85))
	_build_traffic()
	_build_pedestrians()

func _make_tree(pos: Vector3, sc: float = 1.0) -> void:
	## Sapin stylisé en cônes empilés, inspiré des forêts de Lumber Inc.
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * sc
	exterior_root.add_child(root)
	PropFactory.box(exterior_root, Vector3(1.1, 0.06, 1.1), Vector3(pos.x, pos.y + 0.01, pos.z), Color(0.24, 0.28, 0.32))
	PropFactory.cyl(root, 0.13, 0.18, 1.3, Vector3(0, 0.65, 0), Color(0.42, 0.28, 0.16), Vector3.ZERO, null, 9)
	PropFactory.cyl(root, 0.03, 1.10, 1.55, Vector3(0, 1.70, 0), Color(0.16, 0.54, 0.30), Vector3.ZERO, null, 10)
	PropFactory.cyl(root, 0.03, 0.86, 1.35, Vector3(0, 2.55, 0), Color(0.21, 0.62, 0.34), Vector3.ZERO, null, 10)
	PropFactory.cyl(root, 0.03, 0.62, 1.20, Vector3(0, 3.35, 0), Color(0.28, 0.72, 0.39), Vector3.ZERO, null, 10)

func _make_street_lamp(x: float, z: float) -> void:
	var root := Node3D.new()
	root.position = Vector3(x, 0.04, z)
	exterior_root.add_child(root)
	PropFactory.box(root, Vector3(0.36, 0.10, 0.36), Vector3(0, 0.05, 0), Color(0.14, 0.16, 0.2))
	PropFactory.cyl(root, 0.055, 0.085, 4.1, Vector3(0, 2.1, 0), Color(0.15, 0.17, 0.21), Vector3.ZERO, null, 10)
	PropFactory.box(root, Vector3(0.08, 0.08, 0.72), Vector3(0, 4.10, -0.32), Color(0.15, 0.17, 0.21))
	PropFactory.box(root, Vector3(0.44, 0.12, 0.28), Vector3(0, 4.08, -0.72), Color(0.16, 0.18, 0.22))
	PropFactory.box(root, Vector3(0.32, 0.035, 0.19), Vector3(0, 4.005, -0.72), Color.WHITE, Vector3.ZERO, street_lamp_mat)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 3.9, -0.72)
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

func _build_traffic() -> void:
	traffic_root = Node3D.new()
	traffic_root.name = "Traffic"
	exterior_root.add_child(traffic_root)
	# Même vitesse pour tous les véhicules d'une voie : aucun rattrapage ni superposition.
	_make_vehicle(0, Color(0.80, 0.25, 0.22), -10.85, 1, -23.0, 5.2)
	_make_vehicle(2, Color(0.86, 0.88, 0.9), -10.85, 1, -6.0, 5.2)
	_make_vehicle(1, Color(0.22, 0.55, 0.82), -10.85, 1, 13.0, 5.2)
	_make_vehicle(3, Color(0.88, 0.66, 0.22), -13.75, -1, 25.0, 4.9)
	_make_vehicle(0, Color(0.25, 0.66, 0.56), -13.75, -1, 7.0, 4.9)
	_make_vehicle(1, Color(0.65, 0.40, 0.78), -13.75, -1, -11.0, 4.9)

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
		for id in room_nodes.keys():
			if is_instance_valid(room_nodes[id]):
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

func _clear_children(node: Node) -> void:
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()

func _build_room_node(room: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Room_" + str(room.id)
	root.position = Vector3(room.pos.x, 0.0, room.pos.y)
	var unlocked: bool = game.unlocked_rooms.has(room.id)
	var accent: Color = room.accent
	var exterior: bool = bool(room.exterior)
	if not unlocked:
		PropFactory.box(root, Vector3(13.7, 0.10, 7.7), Vector3(0, 0.04, 0), Color(0.17, 0.23, 0.35))
		PropFactory.box(root, Vector3(12.9, 0.05, 6.9), Vector3(0, 0.10, 0), Color(0.24, 0.32, 0.46))
		for sx in [-6.75, 6.75]:
			for sz in [-3.75, 3.75]:
				PropFactory.box(root, Vector3(0.15, 1.05, 0.15), Vector3(sx, 0.525, sz), accent.darkened(0.35))
		for edge in [[Vector3(13.7, 0.06, 0.15), Vector3(0, 0.115, -3.75)], [Vector3(13.7, 0.06, 0.15), Vector3(0, 0.115, 3.75)], [Vector3(0.15, 0.06, 7.7), Vector3(-6.75, 0.115, 0)], [Vector3(0.15, 0.06, 7.7), Vector3(6.75, 0.115, 0)]]:
			PropFactory.box(root, edge[0], edge[1], accent.darkened(0.28))
		# Cadenas doré et libellé compact sur deux lignes (moins de texte flottant).
		var lock := Node3D.new()
		lock.name = "LockIcon"
		lock.position = Vector3(0, 1.62, 0)
		lock.rotation_degrees.y = 145.0
		root.add_child(lock)
		var lock_mat := PropFactory.mat(Color(0.98, 0.72, 0.24), 0.18, 0.45, 0.2)
		var keyhole_mat := PropFactory.mat(Color(0.24, 0.17, 0.08))
		for part in [
			[Vector3(0.66, 0.48, 0.20), Vector3.ZERO, lock_mat],
			[Vector3(0.15, 0.26, 0.20), Vector3(-0.18, 0.35, 0), lock_mat],
			[Vector3(0.15, 0.26, 0.20), Vector3(0.18, 0.35, 0), lock_mat],
			[Vector3(0.51, 0.15, 0.20), Vector3(0, 0.48, 0), lock_mat],
			[Vector3(0.11, 0.16, 0.22), Vector3(0, 0.02, 0), keyhole_mat],
		]:
			var lock_part := PropFactory.box(lock, part[0], part[1], Color.WHITE, Vector3.ZERO, part[2])
			# Le cadenas flotte au-dessus du sol : ne pas projeter d'ombre isolée dessous.
			lock_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hint := game.fmt_money(float(room.cost)) if float(room.cost) > 0.0 else "Accès libre"
		var lbl := PropFactory.label(root, "%s\n%s" % [str(room.name).to_upper(), hint], Vector3(0, 0.96, 0), Color(0.96, 0.89, 0.72), 0.0046, 44, true, false)
		lbl.outline_size = 10
		return root
	# Pièce débloquée
	var floor_col: Color = room.floor
	PropFactory.box(root, Vector3(13.9, 0.12, 7.9), Vector3(0, 0.05, 0), floor_col.lightened(0.08))
	# Joints de dallage
	for i in 3:
		PropFactory.box(root, Vector3(0.06, 0.02, 7.85), Vector3(-3.45 + i * 3.45, 0.115, 0), floor_col.darkened(0.18))
	for i in 1:
		PropFactory.box(root, Vector3(13.85, 0.02, 0.06), Vector3(0, 0.115, -1.95 + i * 3.9), floor_col.darkened(0.18))
	# Bordure d'accent
	for edge in [[Vector3(13.95, 0.05, 0.16), Vector3(0, 0.12, -3.88)], [Vector3(13.95, 0.05, 0.16), Vector3(0, 0.12, 3.88)], [Vector3(0.16, 0.05, 7.9), Vector3(-6.9, 0.12, 0)], [Vector3(0.16, 0.05, 7.9), Vector3(6.9, 0.12, 0)]]:
		PropFactory.box(root, edge[0], edge[1], accent.darkened(0.1))
	if exterior:
		# Modules extérieurs : parking et zone de livraison
		if str(room.id).begins_with("parking"):
			for i in 4:
				PropFactory.box(root, Vector3(0.12, 0.025, 5.2), Vector3(-4.5 + i * 3.0, 0.125, 0), Color(0.85, 0.87, 0.9))
			PropFactory.box(root, Vector3(11.5, 0.025, 0.12), Vector3(0.0, 0.125, 2.65), Color(0.85, 0.87, 0.9))
			# Bandes de sécurité jaune et noires façon Lumber Inc aux entrées de parking
			PropFactory.box(root, Vector3(13.4, 0.03, 0.22), Vector3(0, 0.13, -3.56), Color(0.98, 0.74, 0.24))
			for i in 9:
				PropFactory.box(root, Vector3(0.62, 0.012, 0.23), Vector3(-5.9 + i * 1.48, 0.148, -3.56), Color(0.10, 0.11, 0.14), Vector3(0, 28, 0))
			PropFactory.label(root, "PARKING 1" if str(room.id) == "parking_part_1" else "PARKING 2", Vector3(0, 1.1, -3.2), Color(0.78, 0.88, 0.98), 0.0055, 48, true, false)
		else:
			for i in 5:
				PropFactory.box(root, Vector3(0.38, 0.025, 5.6), Vector3(-4.0 + i * 2.0, 0.125, 0.4), Color(0.90, 0.62, 0.22), Vector3(0, 26, 0))
			for i in 3:
				var crate := PropFactory.create_room_prop("box", Color(0.62, 0.44, 0.25), Vector3(0.85, 0.85, 0.85))
				crate.position = Vector3(-4.4 + i * 1.05, 0.12, 2.2)
				crate.rotation_degrees.y = 8 + i * 13
				root.add_child(crate)
			PropFactory.label(root, "ZONE DE LIVRAISON", Vector3(0, 1.1, -3.2), Color(0.98, 0.82, 0.5), 0.0055, 42, true, false)
	else:
		# Murs bas de pièce
		var wall_col := Color(0.30, 0.36, 0.44).lerp(floor_col, 0.18)
		PropFactory.box(root, Vector3(14.1, 1.55, 0.20), Vector3(0, 0.86, 3.92), wall_col)
		PropFactory.box(root, Vector3(14.15, 0.18, 0.24), Vector3(0, 1.64, 3.90), accent.darkened(0.05))
		PropFactory.box(root, Vector3(0.20, 0.72, 8.1), Vector3(-6.98, 0.47, 0), wall_col.darkened(0.08))
		PropFactory.box(root, Vector3(0.20, 0.72, 8.1), Vector3(6.98, 0.47, 0), wall_col.darkened(0.08))
		PropFactory.box(root, Vector3(0.24, 0.10, 8.15), Vector3(-6.98, 0.86, 0), accent.darkened(0.15))
		PropFactory.box(root, Vector3(0.24, 0.10, 8.15), Vector3(6.98, 0.86, 0), accent.darkened(0.15))
		PropFactory.box(root, Vector3(13.95, 0.24, 0.20), Vector3(0, 0.23, -3.92), wall_col.lightened(0.04))
		# Plaque de pièce vissée sur le mur nord (texte fixe, style enseigne).
		var room_name := str(room.name).to_upper()
		var plaque_w := clampf(room_name.length() * 0.17 + 0.75, 2.1, 5.4)
		PropFactory.box(root, Vector3(plaque_w + 0.16, 0.62, 0.07), Vector3(0, 1.24, 3.80), COL_TRIM.darkened(0.06))
		PropFactory.box(root, Vector3(plaque_w, 0.48, 0.08), Vector3(0, 1.24, 3.78), COL_NAVY)
		PropFactory.box(root, Vector3(plaque_w, 0.06, 0.09), Vector3(0, 1.03, 3.77), accent.lightened(0.15))
		var plaque_label := PropFactory.label(root, room_name, Vector3(0, 1.26, 3.735), Color(0.95, 0.98, 1.0), 0.0046, 44, false, false, "RoomPlaque")
		plaque_label.rotation_degrees.y = 180.0
		plaque_label.outline_size = 4
		var l := OmniLight3D.new()
		l.position = Vector3(0, 2.9, 0.2)
		l.light_color = Color(1.0, 0.90, 0.76).lerp(accent.lightened(0.25), 0.25)
		l.light_energy = 0.45
		l.omni_range = 9.0
		l.shadow_enabled = false
		root.add_child(l)
	# Mobilier acheté
	var owned: Dictionary = game.room_items.get(room.id, {})
	for item in game.room_build_items(room.id):
		if not owned.has(item.id):
			continue
		var prop := PropFactory.create_room_prop(str(item.type), item.color, item.scale)
		prop.position = Vector3(item.local.x, 0.12, item.local.y)
		if str(item.type) in ["shelf", "cabinet"]:
			prop.rotation_degrees.y = 0.0
		else:
			prop.rotation_degrees.y = float(absi(str(item.id).hash()) % 21) - 10.0
		root.add_child(prop)
	return root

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
		var prop := PropFactory.create_room_prop(str(item.type), item.color, item.scale)
		prop.position = Vector3(item.local.x, 0.02, item.local.y)
		prop.rotation_degrees.y = 0.0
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

func _on_bench_updated(_bench_id: String) -> void:
	_sync_benches()

func _on_room_updated(room_id: String) -> void:
	if room_id == "main_workshop":
		_refresh_main_props()
	else:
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
		spawn_floating_text("-2,15 rép.", node.global_position + Vector3(0, 2.55, 0), Color(1.0, 0.42, 0.38), 0.0065)
	leaving_customers.append({"node": node, "stage": 0, "timer": 0.0, "exit_x": rng.randf_range(-6.0, 6.0)})

func _on_repair_paid(bench_id: String, payout: float, rep: float, _xp: int, _customer_name: String, _device_name: String) -> void:
	var slot := game.slot_def(bench_id)
	if slot.is_empty():
		return
	var pos := Vector3(slot.pos.x, 2.92, slot.pos.y - 0.2)
	spawn_floating_text("+%d €" % int(round(payout)), pos, COL_GOLD, 0.0085)
	spawn_floating_text("+%s rép." % game.fmt_num(rep, 1), pos + Vector3(0, 0.42, 0), COL_MINT, 0.0068)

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
	_sync_rooms(true)
	_refresh_main_props()
	_sync_benches()
	_sync_workers()
	_update_seats_visibility()
	_sync_all_customers(true)
	reset_camera()
	_applied_time = ""
	_applied_weather = -1
	if game != null:
		_apply_time_of_day(game.time_of_day)
		_apply_weather(game.weather_mask)

func spawn_floating_text(text: String, pos: Vector3, color: Color, pixel_size: float = 0.007) -> void:
	var lbl := PropFactory.label(fx_root, text, pos, color, pixel_size, 62, true, true)
	floats.append({"node": lbl, "t": 0.0, "life": 1.7, "start": pos, "color": color})

# ───────────────────────────── Météo & heure du jour ─────────────────────────────

func _apply_time_of_day(mode: String) -> void:
	_applied_time = mode
	var sky_top := Color(0.22, 0.56, 0.96)
	var sky_horizon := Color(0.80, 0.93, 1.0)
	var sky_ground := Color(0.62, 0.76, 0.84)
	var sun_color := Color(1.0, 0.95, 0.82)
	var sun_energy := 1.55
	var sun_rot := Vector3(-54.0, -34.0, 0.0)
	var ambient_col := Color(0.70, 0.80, 0.94)
	var ambient_energy := 0.68
	var bg_energy := 1.05
	var lamp_emission := 0.15
	var window_emission := 0.08
	var head_emission := 0.2
	var street_energy := 0.0
	var interior_energy := 0.55
	var interior_col := Color(1.0, 0.90, 0.76)
	var fog_col := Color(0.72, 0.80, 0.88)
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
			fog_col = Color(0.74, 0.52, 0.48)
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
			fog_col = Color(0.07, 0.10, 0.18)
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_horizon
	sky_mat.ground_bottom_color = sky_ground
	sky_mat.ground_horizon_color = sky_horizon.darkened(0.22)
	env.background_energy_multiplier = bg_energy
	env.ambient_light_color = ambient_col
	env.ambient_light_energy = ambient_energy
	env.fog_light_color = fog_col
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	sun.rotation_degrees = sun_rot
	if street_lamp_mat != null:
		street_lamp_mat.emission_energy_multiplier = lamp_emission
	if window_mat != null:
		window_mat.emission_energy_multiplier = window_emission
	if headlight_mat != null:
		headlight_mat.emission_energy_multiplier = head_emission
	if taillight_mat != null:
		taillight_mat.emission_energy_multiplier = 1.6 if mode == "night" else 0.8
	for l in street_lights:
		if is_instance_valid(l):
			l.light_energy = street_energy
	if interior_light != null:
		interior_light.light_energy = interior_energy
		interior_light.light_color = interior_col
	_update_fog()

func _update_fog() -> void:
	if env == null:
		return
	var fog_on: bool = _applied_weather >= 0 and (_applied_weather & GameContent.WEATHER_FOG) != 0
	env.fog_enabled = fog_on
	if not fog_on:
		return
	var is_night := _applied_time == "night"
	var is_dusk := _applied_time == "dusk"
	env.fog_density = 0.022 if is_night else (0.015 if is_dusk else 0.010)
	env.fog_light_color = Color(0.06, 0.09, 0.16) if is_night else (Color(0.72, 0.50, 0.46) if is_dusk else Color(0.72, 0.80, 0.88))

func _apply_weather(mask: int) -> void:
	_applied_weather = mask
	if rain_particles != null:
		# L'orage implique la pluie, même si elle n'est pas cochée séparément.
		rain_particles.emitting = (mask & (GameContent.WEATHER_RAIN | GameContent.WEATHER_STORM)) != 0
	if (mask & GameContent.WEATHER_STORM) == 0:
		_lightning_flash = 0.0
		if lightning != null:
			lightning.light_energy = 0.0
	_update_fog()

# ───────────────────────────── Entrées & caméra ─────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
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
	if game.time_of_day != _applied_time:
		_apply_time_of_day(game.time_of_day)
	if game.weather_mask != _applied_weather:
		_apply_weather(game.weather_mask)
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
		node.animate(delta, not arrived, working, false)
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
			node.animate(delta, true, false, false)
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
		node.animate(delta, not arrived, false, seated)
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
			node.animate(delta, true, false, false)
			if at_lobby:
				entry.stage = 1
		else:
			var exit_target := Vector3(float(entry.exit_x), 0.0, GameContent.EXIT_OUTSIDE.z)
			var at_exit := _move_character(node, exit_target, delta, 3.95)
			node.animate(delta, not at_exit, false, false)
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
					if is_instance_valid(wheel):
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
		node.animate(delta, true, false, false)

func _process_weather_fx(delta: float) -> void:
	if (_applied_weather & GameContent.WEATHER_STORM) != 0:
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
