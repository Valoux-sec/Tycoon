class_name WeatherSystem
extends Node3D
## Météo du monde, construite avec les nœuds natifs Godot :
## - pluie : GPUParticles3D fines + éclaboussures au sol, masquées dans les pièces par
##   une texture de masque lue par shaders/rain_mask.gdshader et rain_splash.gdshader ;
## - brouillard : nappe de brume horizontale animée par shaders/fog_layer.gdshader, au ras
##   du sol et masquée dans les pièces par la même texture (les FogVolumes de Godot ne
##   s'affichent pas avec la caméra orthographique du jeu) ;
## - sol humide : pellicules et flaques procédurales extérieures (puddle.gdshader,
##   wet_sheen.gdshader) qui se dévoilent avec la pluie sans jamais entrer dans les pièces ;
## - orage : pluie renforcée et éclairs DirectionalLight3D animés par Tween.
## Un seul état actif à la fois (clair, pluie, brouillard, orage), avec fondu de 0,6 s.

const TRANSITION_DURATION := 0.6
const MASK_RESOLUTION := 512
## Pluie fine et lisible : moins dense qu'auparavant, traits plus courts et plus fins.
const RAIN_AMOUNT := 560
const RAIN_LIFETIME := 0.82
const RAIN_SPEED_MIN := 16.0
const RAIN_SPEED_MAX := 22.0
const RAIN_COLOR := Color(0.70, 0.84, 1.0, 0.44)
const RAIN_EXTENTS := Vector3(34.0, 0.35, 28.0)
const RAIN_ORIGIN := Vector3(2.0, 15.0, 4.0)
const RAIN_MESH_SIZE := Vector3(0.015, 0.62, 0.015)
const RAIN_SPLASH_AMOUNT := 110
const RAIN_SPLASH_LIFETIME := 0.42
const RAIN_SPLASH_COLOR := Color(0.78, 0.88, 1.0, 0.50)
const PUDDLE_Y := 0.074
const WET_SHEEN_Y := 0.058
const FOG_LAYER_HEIGHT := 0.75
const FOG_LAYER_SHADER := "res://shaders/fog_layer.gdshader"
const SPLASH_SHADER := "res://shaders/rain_splash.gdshader"
const PUDDLE_SHADER := "res://shaders/puddle.gdshader"
const WET_SHEEN_SHADER := "res://shaders/wet_sheen.gdshader"
const FOG_DEFAULT_COLOR := Color(0.72, 0.80, 0.88)
const LIGHTNING_ENERGY := 0.35
const LIGHTNING_COLOR := Color(0.78, 0.86, 1.0)
## Paramètres par état : force de pluie, force de brouillard, orage actif.
const PRESETS := {
	"clear": {"rain": 0.0, "fog": 0.0, "storm": false},
	"rain": {"rain": 0.85, "fog": 0.0, "storm": false},
	"fog": {"rain": 0.0, "fog": 1.0, "storm": false},
	"storm": {"rain": 1.0, "fog": 0.04, "storm": true},
}
## Flaques extérieures : toutes placées sur le parvis, l'esplanade, l'allée, la placette
## ou la terrasse, donc hors de l'emprise des pièces intérieures.
const PUDDLE_DEFS: Array = [
	{"pos": Vector2(0.8, -6.4), "extent": Vector2(2.4, 1.1), "phase": 0.13},
	{"pos": Vector2(-3.4, -7.2), "extent": Vector2(1.8, 0.9), "phase": 0.41},
	{"pos": Vector2(4.2, -7.6), "extent": Vector2(2.0, 1.0), "phase": 0.77},
	{"pos": Vector2(7.4, -8.6), "extent": Vector2(1.6, 0.8), "phase": 0.29},
	{"pos": Vector2(-5.2, -8.8), "extent": Vector2(1.5, 0.8), "phase": 0.63},
	{"pos": Vector2(2.6, -8.9), "extent": Vector2(1.9, 0.85), "phase": 0.91},
	{"pos": Vector2(10.1, -10.4), "extent": Vector2(1.7, 1.5), "phase": 0.17},
	{"pos": Vector2(10.5, -14.4), "extent": Vector2(1.6, 1.9), "phase": 0.52},
	{"pos": Vector2(9.7, -18.4), "extent": Vector2(1.5, 1.4), "phase": 0.83},
	{"pos": Vector2(15.3, -12.2), "extent": Vector2(1.9, 1.2), "phase": 0.36},
	{"pos": Vector2(18.7, -13.6), "extent": Vector2(2.2, 1.3), "phase": 0.68},
	{"pos": Vector2(16.2, -16.2), "extent": Vector2(1.7, 1.1), "phase": 0.22},
	{"pos": Vector2(19.0, -15.4), "extent": Vector2(1.4, 0.9), "phase": 0.58},
	{"pos": Vector2(25.4, -13.2), "extent": Vector2(1.6, 1.0), "phase": 0.44},
	{"pos": Vector2(27.8, -14.8), "extent": Vector2(1.8, 1.0), "phase": 0.86},
	{"pos": Vector2(29.4, -13.7), "extent": Vector2(1.3, 0.8), "phase": 0.07},
]
## Pellicules de sol humide alignées sur les surfaces extérieures existantes.
const WET_SHEEN_DEFS: Array = [
	{"name": "WetSheen_Forecourt", "pos": Vector2(1.2, -4.95), "extent": Vector2(16.2, 1.8), "circular": false, "alpha": 0.16, "phase": 0.10},
	{"name": "WetSheen_Esplanade", "pos": Vector2(1.2, -7.76), "extent": Vector2(16.4, 3.98), "circular": false, "alpha": 0.18, "phase": 0.34},
	{"name": "WetSheen_Path", "pos": Vector2(10.2, -13.5), "extent": Vector2(2.8, 14.5), "circular": false, "alpha": 0.19, "phase": 0.57},
	{"name": "WetSheen_Plaza", "pos": Vector2(17.0, -14.0), "extent": Vector2(7.75, 7.75), "circular": true, "alpha": 0.20, "phase": 0.72},
	{"name": "WetSheen_Terrace", "pos": Vector2(27.4, -14.2), "extent": Vector2(6.4, 4.2), "circular": false, "alpha": 0.17, "phase": 0.91},
]

var game: TycoonGame
var current_id: String = GameContent.WEATHER_CLEAR
var rain_particles: GPUParticles3D
var rain_material: ShaderMaterial
var rain_splashes: GPUParticles3D
var rain_splash_material: ShaderMaterial
var fog_layer: MeshInstance3D
var fog_layer_mat: ShaderMaterial
var lightning: DirectionalLight3D
var rng := RandomNumberGenerator.new()
## Sol humide procédural (racine commune, flaques et pellicules), visible sous la pluie.
var wet_root: Node3D
var puddles_root: Node3D
var sheen_root: Node3D
var puddle_nodes: Array = []
var puddle_materials: Array = []
var sheen_nodes: Array = []
var sheen_materials: Array = []

var _map_bounds: Rect2 = Rect2()
var _interior_rects: Array = []
var _rain_strength := 0.0
var _rain_target := 0.0
var _fog_strength := 0.0
var _fog_target := 0.0
var _storm_active := false
var _lightning_timer := 4.0
var _lightning_tween: Tween = null
var _fog_color := FOG_DEFAULT_COLOR
var _wet_strength := 0.0

func setup(p_game: TycoonGame, p_map_bounds: Rect2) -> void:
	game = p_game
	_map_bounds = p_map_bounds
	rng.seed = 60217
	_interior_rects = _build_interior_rects()
	var interior_mask := _build_interior_mask_texture()
	_build_rain(interior_mask)
	_build_rain_splashes(interior_mask)
	_build_fog_layer(interior_mask)
	_build_ground_wetness()
	_build_lightning()
	apply(String(game.weather) if game != null else GameContent.WEATHER_CLEAR, true)

func interior_rects() -> Array:
	return _interior_rects

func is_inside_interior(x: float, z: float) -> bool:
	for raw in _interior_rects:
		if (raw as Rect2).has_point(Vector2(x, z)):
			return true
	return false

func interior_mask_value(x: float, z: float) -> float:
	## Valeur du masque au sol : 1.0 dans une pièce (pluie/brume masquées), 0.0 dehors.
	return 1.0 if is_inside_interior(x, z) else 0.0

func rain_strength() -> float:
	return clampf(_rain_strength, 0.0, 1.0)

func fog_strength() -> float:
	return clampf(_fog_strength, 0.0, 1.0)

func wet_strength() -> float:
	return clampf(_wet_strength, 0.0, 1.0)

func apply(weather_id: String, instant: bool = false) -> void:
	var target_id := weather_id if GameContent.weather_ids().has(weather_id) else GameContent.WEATHER_CLEAR
	var was_storm := _storm_active
	current_id = target_id
	var preset: Dictionary = PRESETS.get(target_id, PRESETS["clear"])
	_rain_target = float(preset.rain)
	_fog_target = float(preset.fog)
	_storm_active = bool(preset.storm)
	if instant:
		_rain_strength = _rain_target
		_fog_strength = _fog_target
		_stop_lightning()
		_lightning_timer = rng.randf_range(3.0, 6.0)
	elif _storm_active and not was_storm:
		_lightning_timer = rng.randf_range(2.5, 5.0)
	if not _storm_active:
		_stop_lightning()
	if rain_particles != null:
		rain_particles.emitting = _rain_target > 0.0
		if instant and _rain_target <= 0.0:
			rain_particles.visible = false
	if rain_splashes != null:
		rain_splashes.emitting = _rain_target > 0.0
		if instant and _rain_target <= 0.0:
			rain_splashes.visible = false
	_refresh_rain()
	_refresh_fog()

func set_fog_color(color: Color) -> void:
	## Couleur de la brume accordée à l'heure du jour (jour, crépuscule, nuit).
	_fog_color = color
	_refresh_fog()

func reset() -> void:
	apply(GameContent.WEATHER_CLEAR, true)

func trigger_lightning(strength: float = 1.0) -> void:
	## Éclair en deux impulsions, animé par un Tween Godot.
	if lightning == null:
		return
	if _lightning_tween != null and _lightning_tween.is_valid():
		_lightning_tween.kill()
	var peak := LIGHTNING_ENERGY * clampf(strength, 0.2, 1.5)
	lightning.light_energy = peak
	_lightning_tween = create_tween()
	_lightning_tween.tween_interval(0.04)
	_lightning_tween.tween_property(lightning, "light_energy", peak * 0.3, 0.04)
	_lightning_tween.tween_property(lightning, "light_energy", peak * 0.85, 0.04)
	_lightning_tween.tween_property(lightning, "light_energy", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_lightning_tween.tween_callback(_clear_lightning_tween)

func _clear_lightning_tween() -> void:
	_lightning_tween = null

func _stop_lightning() -> void:
	if _lightning_tween != null and _lightning_tween.is_valid():
		_lightning_tween.kill()
	_lightning_tween = null
	if lightning != null:
		lightning.light_energy = 0.0

func _process(delta: float) -> void:
	var rain_changed := false
	var fog_changed := false
	if not is_equal_approx(_rain_strength, _rain_target):
		_rain_strength = move_toward(_rain_strength, _rain_target, delta / TRANSITION_DURATION)
		rain_changed = true
	if not is_equal_approx(_fog_strength, _fog_target):
		_fog_strength = move_toward(_fog_strength, _fog_target, delta / TRANSITION_DURATION)
		fog_changed = true
	if rain_changed:
		_refresh_rain()
	if fog_changed:
		_refresh_fog()
	if _storm_active:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = rng.randf_range(4.5, 9.0)
			trigger_lightning()
	else:
		_lightning_timer = minf(_lightning_timer, 3.5)

# ───────────────────────────── Construction ─────────────────────────────

func _build_interior_rects() -> Array:
	## Emprises au sol des pièces intérieures (les parcelles extérieures ne masquent rien).
	var out: Array = []
	if game == null or game.c.is_empty():
		return out
	out.append(GameContent.LOUNGE_BOUNDS)
	for room in game.c.rooms:
		if bool(room.get("exterior", false)):
			continue
		var rp: Vector2 = room.pos
		out.append(Rect2(rp.x - 7.0, rp.y - 4.0, 14.0, 8.0))
	return out

func _build_rain(interior_mask: Texture2D) -> void:
	rain_particles = GPUParticles3D.new()
	rain_particles.name = "Rain"
	rain_particles.amount = RAIN_AMOUNT
	rain_particles.lifetime = RAIN_LIFETIME
	rain_particles.preprocess = RAIN_LIFETIME
	rain_particles.local_coords = false
	rain_particles.fixed_fps = 60
	rain_particles.interpolate = true
	rain_particles.visibility_aabb = AABB(Vector3(-44.0, -22.0, -38.0), Vector3(92.0, 46.0, 80.0))
	rain_particles.position = RAIN_ORIGIN
	var process_mat := ParticleProcessMaterial.new()
	process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_mat.emission_box_extents = RAIN_EXTENTS
	process_mat.direction = Vector3(0.10, -1.0, 0.035)
	process_mat.spread = 2.0
	process_mat.gravity = Vector3(0.0, -22.0, 0.0)
	process_mat.initial_velocity_min = RAIN_SPEED_MIN
	process_mat.initial_velocity_max = RAIN_SPEED_MAX
	process_mat.scale_min = 0.55
	process_mat.scale_max = 1.15
	process_mat.particle_flag_align_y = true
	rain_particles.process_material = process_mat
	var rain_mesh := BoxMesh.new()
	rain_mesh.size = RAIN_MESH_SIZE
	rain_material = ShaderMaterial.new()
	var rain_shader := load("res://shaders/rain_mask.gdshader") as Shader
	if rain_shader != null:
		rain_material.shader = rain_shader
	rain_material.set_shader_parameter("rain_color", RAIN_COLOR)
	rain_material.set_shader_parameter("rain_glint", Color(0.88, 0.95, 1.0))
	rain_material.set_shader_parameter("alpha_mul", 0.0)
	rain_material.set_shader_parameter("mask_bounds", Vector4(_map_bounds.position.x, _map_bounds.position.y, _map_bounds.size.x, _map_bounds.size.y))
	rain_material.set_shader_parameter("mask_texture", interior_mask)
	rain_mesh.material = rain_material
	rain_particles.draw_pass_1 = rain_mesh
	rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_particles.emitting = false
	rain_particles.visible = false
	add_child(rain_particles)

func _build_rain_splashes(interior_mask: Texture2D) -> void:
	## Éclaboussures au sol : petits ronds qui s'élargissent puis s'effacent, masqués
	## dans les pièces par le même masque que la pluie.
	rain_splashes = GPUParticles3D.new()
	rain_splashes.name = "RainSplashes"
	rain_splashes.amount = RAIN_SPLASH_AMOUNT
	rain_splashes.lifetime = RAIN_SPLASH_LIFETIME
	rain_splashes.preprocess = RAIN_SPLASH_LIFETIME
	rain_splashes.local_coords = false
	rain_splashes.fixed_fps = 30
	rain_splashes.interpolate = true
	rain_splashes.visibility_aabb = AABB(Vector3(-44.0, -22.0, -38.0), Vector3(92.0, 46.0, 80.0))
	rain_splashes.position = Vector3(RAIN_ORIGIN.x, 0.088, RAIN_ORIGIN.z)
	var process_mat := ParticleProcessMaterial.new()
	process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_mat.emission_box_extents = Vector3(RAIN_EXTENTS.x, 0.004, RAIN_EXTENTS.z)
	process_mat.direction = Vector3(0.0, 1.0, 0.0)
	process_mat.spread = 0.0
	process_mat.gravity = Vector3.ZERO
	process_mat.initial_velocity_min = 0.0
	process_mat.initial_velocity_max = 0.0
	process_mat.scale_min = 0.65
	process_mat.scale_max = 1.30
	rain_splashes.process_material = process_mat
	var splash_mesh := PlaneMesh.new()
	splash_mesh.size = Vector2(0.56, 0.56)
	rain_splash_material = ShaderMaterial.new()
	var splash_shader := load(SPLASH_SHADER) as Shader
	if splash_shader != null:
		rain_splash_material.shader = splash_shader
	rain_splash_material.set_shader_parameter("splash_color", RAIN_SPLASH_COLOR)
	rain_splash_material.set_shader_parameter("alpha_mul", 0.0)
	rain_splash_material.set_shader_parameter("mask_bounds", Vector4(_map_bounds.position.x, _map_bounds.position.y, _map_bounds.size.x, _map_bounds.size.y))
	rain_splash_material.set_shader_parameter("mask_texture", interior_mask)
	splash_mesh.material = rain_splash_material
	rain_splashes.draw_pass_1 = splash_mesh
	rain_splashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_splashes.emitting = false
	rain_splashes.visible = false
	add_child(rain_splashes)

func _build_interior_mask_texture() -> ImageTexture:
	## Masque partagé par la pluie et la brume : blanc = extérieur, noir = pièces.
	var img := Image.create_empty(MASK_RESOLUTION, MASK_RESOLUTION, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	for raw in _interior_rects:
		var r: Rect2 = raw
		var x0 := clampi(int(floor((r.position.x - _map_bounds.position.x) / _map_bounds.size.x * float(MASK_RESOLUTION))), 0, MASK_RESOLUTION)
		var z0 := clampi(int(floor((r.position.y - _map_bounds.position.y) / _map_bounds.size.y * float(MASK_RESOLUTION))), 0, MASK_RESOLUTION)
		var x1 := clampi(int(ceil((r.end.x - _map_bounds.position.x) / _map_bounds.size.x * float(MASK_RESOLUTION))), 0, MASK_RESOLUTION)
		var z1 := clampi(int(ceil((r.end.y - _map_bounds.position.y) / _map_bounds.size.y * float(MASK_RESOLUTION))), 0, MASK_RESOLUTION)
		if x1 > x0 and z1 > z0:
			img.fill_rect(Rect2i(x0, z0, x1 - x0, z1 - z0), Color.BLACK)
	return ImageTexture.create_from_image(img)

func _build_fog_layer(interior_mask: Texture2D) -> void:
	## Nappe horizontale au ras du sol : seule implémentation du brouillard, car la caméra
	## orthographique du jeu n'affiche pas les FogVolumes de Godot.
	var shader := load(FOG_LAYER_SHADER) as Shader
	if shader == null:
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(_map_bounds.size.x, _map_bounds.size.y)
	fog_layer = MeshInstance3D.new()
	fog_layer.name = "FogLayer"
	fog_layer.mesh = plane
	fog_layer.position = Vector3(_map_bounds.position.x + _map_bounds.size.x * 0.5, FOG_LAYER_HEIGHT, _map_bounds.position.y + _map_bounds.size.y * 0.5)
	fog_layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fog_layer_mat = ShaderMaterial.new()
	fog_layer_mat.shader = shader
	fog_layer_mat.set_shader_parameter("fog_color", _fog_color)
	fog_layer_mat.set_shader_parameter("alpha_mul", 0.0)
	fog_layer_mat.set_shader_parameter("mask_bounds", Vector4(_map_bounds.position.x, _map_bounds.position.y, _map_bounds.size.x, _map_bounds.size.y))
	fog_layer_mat.set_shader_parameter("mask_texture", interior_mask)
	fog_layer_mat.set_shader_parameter("noise_tex", _build_fog_noise_texture())
	fog_layer.material_override = fog_layer_mat
	fog_layer.visible = false
	add_child(fog_layer)

func _build_fog_noise_texture() -> ImageTexture:
	## Bruit 2D pour les volutes de brume au sol.
	var noise := FastNoiseLite.new()
	noise.seed = 60217
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.045
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	var size := 128
	var img := Image.create_empty(size, size, false, Image.FORMAT_L8)
	for y in size:
		for x in size:
			var v := clampf(noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v))
	return ImageTexture.create_from_image(img)

func _build_ground_wetness() -> void:
	## Flaques + pellicules de sol humide : nœuds purement visuels, sans collision.
	wet_root = Node3D.new()
	wet_root.name = "WetGround"
	add_child(wet_root)
	puddles_root = Node3D.new()
	puddles_root.name = "Puddles"
	wet_root.add_child(puddles_root)
	sheen_root = Node3D.new()
	sheen_root.name = "WetSheen"
	wet_root.add_child(sheen_root)
	puddle_nodes.clear()
	puddle_materials.clear()
	sheen_nodes.clear()
	sheen_materials.clear()
	var puddle_shader := load(PUDDLE_SHADER) as Shader
	if puddle_shader != null:
		for i in PUDDLE_DEFS.size():
			var def: Dictionary = PUDDLE_DEFS[i]
			if is_inside_interior(def.pos.x, def.pos.y):
				continue
			var mi := MeshInstance3D.new()
			mi.name = "Puddle_%02d" % i
			var plane := PlaneMesh.new()
			plane.size = def.extent
			mi.mesh = plane
			var mat := ShaderMaterial.new()
			mat.shader = puddle_shader
			mat.set_shader_parameter("wet_mul", 0.0)
			mat.set_shader_parameter("phase", float(def.phase))
			mat.set_shader_parameter("shape_seed", float(def.phase) * 1.618 + float(i) * 0.217)
			mat.set_shader_parameter("base_alpha", 0.56)
			mat.set_shader_parameter("water_color", Color(0.10, 0.17, 0.25))
			mat.set_shader_parameter("sky_color", Color(0.56, 0.72, 0.90))
			mi.material_override = mat
			mi.position = Vector3(float(def.pos.x), PUDDLE_Y, float(def.pos.y))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			puddles_root.add_child(mi)
			puddle_nodes.append(mi)
			puddle_materials.append(mat)
	var sheen_shader := load(WET_SHEEN_SHADER) as Shader
	if sheen_shader != null:
		for i in WET_SHEEN_DEFS.size():
			var def: Dictionary = WET_SHEEN_DEFS[i]
			var mi := MeshInstance3D.new()
			mi.name = str(def.name)
			var plane := PlaneMesh.new()
			plane.size = def.extent
			mi.mesh = plane
			var mat := ShaderMaterial.new()
			mat.shader = sheen_shader
			mat.set_shader_parameter("wet_mul", 0.0)
			mat.set_shader_parameter("base_alpha", float(def.alpha))
			mat.set_shader_parameter("circular", 1.0 if bool(def.circular) else 0.0)
			mat.set_shader_parameter("phase", float(def.phase))
			mat.set_shader_parameter("wet_tint", Color(0.07, 0.12, 0.18))
			mat.set_shader_parameter("sheen_tint", Color(0.55, 0.69, 0.86))
			mi.material_override = mat
			mi.position = Vector3(float(def.pos.x), WET_SHEEN_Y, float(def.pos.y))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sheen_root.add_child(mi)
			sheen_nodes.append(mi)
			sheen_materials.append(mat)
	wet_root.visible = false

func _build_lightning() -> void:
	lightning = DirectionalLight3D.new()
	lightning.name = "Lightning"
	lightning.light_color = LIGHTNING_COLOR
	lightning.light_energy = 0.0
	lightning.shadow_enabled = false
	lightning.rotation_degrees = Vector3(-62.0, 135.0, 0.0)
	add_child(lightning)

# ───────────────────────────── Rendu météo ─────────────────────────────

func _refresh_rain() -> void:
	if rain_particles == null:
		return
	var eased := smoothstep(0.0, 1.0, clampf(_rain_strength, 0.0, 1.0))
	var show_rain := _rain_strength > 0.001
	if rain_material != null:
		rain_material.set_shader_parameter("alpha_mul", eased)
	rain_particles.amount_ratio = clampf(eased, 0.0, 1.0)
	rain_particles.visible = show_rain
	if _rain_target > 0.0:
		rain_particles.emitting = true
	elif not show_rain:
		rain_particles.emitting = false
	if rain_splashes != null:
		if rain_splash_material != null:
			rain_splash_material.set_shader_parameter("alpha_mul", eased * 0.95)
		rain_splashes.amount_ratio = clampf(eased, 0.0, 1.0)
		rain_splashes.visible = show_rain
		if _rain_target > 0.0:
			rain_splashes.emitting = true
		elif not show_rain:
			rain_splashes.emitting = false
	_refresh_wetness()

func _refresh_wetness() -> void:
	## Le sol humide suit l'intensité réelle de la pluie (fondu pendant les transitions).
	var wet := smoothstep(0.02, 0.90, clampf(_rain_strength, 0.0, 1.0))
	_wet_strength = wet
	if wet_root != null:
		wet_root.visible = wet > 0.005
	for mat in puddle_materials:
		if mat != null:
			(mat as ShaderMaterial).set_shader_parameter("wet_mul", wet)
	for mat in sheen_materials:
		if mat != null:
			(mat as ShaderMaterial).set_shader_parameter("wet_mul", wet)

func _refresh_fog() -> void:
	var eased := smoothstep(0.0, 1.0, clampf(_fog_strength, 0.0, 1.0))
	var show_fog := _fog_strength > 0.001
	if fog_layer_mat != null:
		fog_layer_mat.set_shader_parameter("alpha_mul", eased)
		fog_layer_mat.set_shader_parameter("fog_color", _fog_color)
	if fog_layer != null and is_instance_valid(fog_layer):
		fog_layer.visible = show_fog
