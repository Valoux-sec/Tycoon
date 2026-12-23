class_name WeatherSystem
extends Node3D
## Météo du monde, construite avec les nœuds natifs Godot :
## - pluie : GPUParticles3D + ParticleProcessMaterial, masquée dans les pièces par une
##   texture de masque lue par shaders/rain_mask.gdshader ;
## - brouillard : FogVolumes volumétriques locaux hors des pièces (Environment à densité
##   globale nulle, aucune nappe opaque) ;
## - orage : pluie renforcée et éclairs DirectionalLight3D animés par Tween.
## Un seul état actif à la fois (clair, pluie, brouillard, orage), avec fondu de 0,6 s.

const TRANSITION_DURATION := 0.6
const MASK_RESOLUTION := 512
const RAIN_AMOUNT := 1000
const RAIN_LIFETIME := 0.95
const RAIN_SPEED_MIN := 14.0
const RAIN_SPEED_MAX := 19.0
const RAIN_COLOR := Color(0.62, 0.78, 0.96, 0.55)
const RAIN_EXTENTS := Vector3(34.0, 0.4, 28.0)
const RAIN_ORIGIN := Vector3(2.0, 15.5, 4.0)
const FOG_BASE_DENSITY := 0.11
const FOG_HEIGHT := 1.8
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

var game: TycoonGame
var current_id: String = GameContent.WEATHER_CLEAR
var rain_particles: GPUParticles3D
var rain_material: ShaderMaterial
var fog_volumes: Array = []
var fog_material: FogMaterial
var lightning: DirectionalLight3D
var rng := RandomNumberGenerator.new()

var _env: Environment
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

func setup(p_game: TycoonGame, p_env: Environment, p_map_bounds: Rect2) -> void:
	game = p_game
	_env = p_env
	_map_bounds = p_map_bounds
	rng.seed = 60217
	_interior_rects = _build_interior_rects()
	_build_rain()
	_build_fog()
	_build_lightning()
	_configure_environment()
	apply(String(game.weather) if game != null else GameContent.WEATHER_CLEAR, true)

func interior_rects() -> Array:
	return _interior_rects

func is_inside_interior(x: float, z: float) -> bool:
	for raw in _interior_rects:
		if (raw as Rect2).has_point(Vector2(x, z)):
			return true
	return false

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
	_refresh_rain()
	_refresh_fog()

func set_fog_color(color: Color) -> void:
	## Couleur du brouillard accordée à l'heure du jour (jour, crépuscule, nuit).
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
	var changed := false
	if not is_equal_approx(_rain_strength, _rain_target):
		_rain_strength = move_toward(_rain_strength, _rain_target, delta / TRANSITION_DURATION)
		changed = true
	if not is_equal_approx(_fog_strength, _fog_target):
		_fog_strength = move_toward(_fog_strength, _fog_target, delta / TRANSITION_DURATION)
		changed = true
	if changed:
		_refresh_rain()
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
	for room in game.c.rooms:
		if bool(room.get("exterior", false)):
			continue
		var rp: Vector2 = room.pos
		out.append(Rect2(rp.x - 7.0, rp.y - 4.0, 14.0, 8.0))
	return out

func _build_rain() -> void:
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
	process_mat.direction = Vector3(0.08, -1.0, 0.025)
	process_mat.spread = 2.5
	process_mat.gravity = Vector3(0.0, -20.0, 0.0)
	process_mat.initial_velocity_min = RAIN_SPEED_MIN
	process_mat.initial_velocity_max = RAIN_SPEED_MAX
	process_mat.scale_min = 0.7
	process_mat.scale_max = 1.35
	process_mat.particle_flag_align_y = true
	rain_particles.process_material = process_mat
	var rain_mesh := BoxMesh.new()
	rain_mesh.size = Vector3(0.026, 0.68, 0.026)
	rain_material = ShaderMaterial.new()
	var rain_shader := load("res://shaders/rain_mask.gdshader") as Shader
	if rain_shader != null:
		rain_material.shader = rain_shader
	rain_material.set_shader_parameter("rain_color", RAIN_COLOR)
	rain_material.set_shader_parameter("alpha_mul", 0.0)
	rain_material.set_shader_parameter("mask_bounds", Vector4(_map_bounds.position.x, _map_bounds.position.y, _map_bounds.size.x, _map_bounds.size.y))
	rain_material.set_shader_parameter("mask_texture", _build_interior_mask_texture())
	rain_mesh.material = rain_material
	rain_particles.draw_pass_1 = rain_mesh
	rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_particles.emitting = false
	rain_particles.visible = false
	add_child(rain_particles)

func _build_interior_mask_texture() -> ImageTexture:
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

func _exterior_strips() -> Array:
	## Bandes extérieures autour de l'emprise des pièces (même découpage que le masque).
	var strips: Array = []
	if _interior_rects.is_empty():
		strips.append(_map_bounds)
		return strips
	var hole: Rect2 = _interior_rects[0]
	for raw in _interior_rects:
		hole = hole.merge(raw as Rect2)
	if hole.position.y > _map_bounds.position.y:
		strips.append(Rect2(_map_bounds.position.x, _map_bounds.position.y, _map_bounds.size.x, hole.position.y - _map_bounds.position.y))
	if _map_bounds.end.y > hole.end.y:
		strips.append(Rect2(_map_bounds.position.x, hole.end.y, _map_bounds.size.x, _map_bounds.end.y - hole.end.y))
	if hole.position.x > _map_bounds.position.x:
		strips.append(Rect2(_map_bounds.position.x, hole.position.y, hole.position.x - _map_bounds.position.x, hole.size.y))
	if _map_bounds.end.x > hole.end.x:
		strips.append(Rect2(hole.end.x, hole.position.y, _map_bounds.end.x - hole.end.x, hole.size.y))
	return strips

func _build_fog() -> void:
	fog_material = FogMaterial.new()
	fog_material.density = 0.0
	fog_material.albedo = _fog_color
	fog_material.emission = Color(0.0, 0.0, 0.0)
	fog_material.edge_fade = 0.3
	fog_material.height_falloff = 0.8
	fog_material.density_texture = _build_fog_noise()
	var idx := 0
	for raw_strip in _exterior_strips():
		var strip: Rect2 = raw_strip
		if strip.size.x < 0.01 or strip.size.y < 0.01:
			continue
		var volume := FogVolume.new()
		volume.name = "FogVolume_%d" % idx
		volume.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		volume.size = Vector3(strip.size.x, FOG_HEIGHT, strip.size.y)
		volume.position = Vector3(strip.position.x + strip.size.x * 0.5, FOG_HEIGHT * 0.5, strip.position.y + strip.size.y * 0.5)
		volume.material = fog_material
		volume.visible = false
		add_child(volume)
		fog_volumes.append(volume)
		idx += 1

func _build_fog_noise() -> NoiseTexture3D:
	## Bruit 3D doux : la brume forme des nappes inégales au ras du sol.
	var noise := FastNoiseLite.new()
	noise.seed = 60217
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.06
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 0.75, 1.0])
	ramp.colors = PackedColorArray([Color(0, 0, 0), Color(0.12, 0.12, 0.12), Color(0.65, 0.65, 0.65), Color(1, 1, 1)])
	var tex := NoiseTexture3D.new()
	tex.width = 48
	tex.height = 48
	tex.depth = 48
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = ramp
	return tex

func _build_lightning() -> void:
	lightning = DirectionalLight3D.new()
	lightning.name = "Lightning"
	lightning.light_color = LIGHTNING_COLOR
	lightning.light_energy = 0.0
	lightning.shadow_enabled = false
	lightning.rotation_degrees = Vector3(-62.0, 135.0, 0.0)
	add_child(lightning)

func _configure_environment() -> void:
	if _env == null:
		return
	# Densité globale nulle : seuls les FogVolumes locaux affichent du brouillard.
	_env.volumetric_fog_enabled = false
	_env.volumetric_fog_density = 0.0
	_env.volumetric_fog_albedo = Color(1.0, 1.0, 1.0)
	_env.volumetric_fog_length = 80.0
	_env.volumetric_fog_detail_spread = 2.0
	_env.volumetric_fog_ambient_inject = 0.15
	_env.volumetric_fog_anisotropy = 0.2
	_env.volumetric_fog_gi_inject = 0.0
	_env.volumetric_fog_sky_affect = 0.0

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

func _refresh_fog() -> void:
	var eased := smoothstep(0.0, 1.0, clampf(_fog_strength, 0.0, 1.0))
	var show_fog := _fog_strength > 0.001
	if fog_material != null:
		fog_material.density = FOG_BASE_DENSITY * eased
		fog_material.albedo = _fog_color
		fog_material.emission = Color(_fog_color.r * 0.06, _fog_color.g * 0.06, _fog_color.b * 0.06)
	for raw in fog_volumes:
		var volume := raw as FogVolume
		if is_instance_valid(volume):
			volume.visible = show_fog
	if _env != null:
		_env.volumetric_fog_enabled = show_fog
		_env.volumetric_fog_density = 0.0
