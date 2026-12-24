extends "res://scripts/world_rooms.gd"
## Ambiance du monde : environnement, heure du jour ; la météo (pluie, brouillard,
## orage) est déléguée au nœud Godot dédié WeatherSystem.

# Calibrage sobre : ACES sans sur-saturation, bloom discret, brume légère en
# profondeur et ombres douces calibrées (pas d'acné ni de détourage excessif).
const FOG_DENSITY_DAY := 0.0024
const FOG_DENSITY_DUSK := 0.0040
const FOG_DENSITY_NIGHT := 0.0034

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
	env.tonemap_white = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.30
	env.glow_bloom = 0.035
	env.glow_hdr_threshold = 1.12
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.04
	env.adjustment_saturation = 1.10
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.72, 0.80, 0.88)
	env.fog_light_energy = 0.80
	env.fog_sun_scatter = 0.12
	env.fog_density = FOG_DENSITY_DAY
	env.fog_aerial_perspective = 0.25
	env.fog_sky_affect = 0.28
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.90
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 85.0
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.shadow_blur = 1.8
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.light_specular = 0.65
	add_child(sun)
	# Météo déléguée au module dédié (pluie GPUParticles3D, nappe de brume, éclair Tween).
	weather = WeatherSystem.new()
	weather.name = "WeatherSystem"
	weather_root.add_child(weather)
	weather.setup(game, MAP_BOUNDS_RECT)

func _reset_atmosphere_transitions() -> void:
	_time_target_mode = ""
	_time_transitioning = false
	_time_blend = 1.0
	_time_params.clear()
	_time_from.clear()
	_time_to.clear()
	if weather != null:
		weather.reset()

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
	var street_energy := 0.0
	var interior_energy := 0.72
	var interior_col := Color(1.0, 0.90, 0.76)
	var character_tint := Color(1.0, 0.99, 0.97)
	var fog_col := Color(0.72, 0.80, 0.88)
	var fog_density := FOG_DENSITY_DAY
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
			street_energy = 1.5
			interior_energy = 0.9
			interior_col = Color(1.0, 0.82, 0.62)
			character_tint = Color(0.90, 0.83, 0.80)
			fog_col = Color(0.78, 0.58, 0.52)
			fog_density = FOG_DENSITY_DUSK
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
			street_energy = 2.4
			interior_energy = 1.25
			interior_col = Color(1.0, 0.88, 0.70)
			character_tint = Color(0.62, 0.68, 0.88)
			fog_col = Color(0.28, 0.36, 0.54)
			fog_density = FOG_DENSITY_NIGHT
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
		"street_energy": street_energy,
		"interior_energy": interior_energy,
		"interior_col": interior_col,
		"character_tint": character_tint,
	}

func _lerp_time_params(from: Dictionary, to: Dictionary, t: float) -> Dictionary:
	var out: Dictionary = {}
	for key in ["sky_top", "sky_horizon", "sky_ground", "sky_ground_horizon", "ambient_col", "fog_col", "sun_color", "interior_col", "character_tint"]:
		var c_from: Color = from[key]
		var c_to: Color = to[key]
		out[key] = c_from.lerp(c_to, t)
	for key in ["bg_energy", "ambient_energy", "sun_energy", "lamp_emission", "street_energy", "interior_energy", "fog_density"]:
		out[key] = lerpf(float(from.get(key, 0.0)), float(to.get(key, 0.0)), t)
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
	env.fog_light_color = p.get("fog_col", Color(0.72, 0.80, 0.88))
	env.fog_density = float(p.get("fog_density", FOG_DENSITY_DAY))
	var sun_color: Color = p["sun_color"]
	sun.light_color = sun_color
	sun.light_energy = float(p["sun_energy"])
	var sun_q: Quaternion = p["sun_quat"]
	sun.quaternion = sun_q
	if street_lamp_mat != null:
		street_lamp_mat.emission_energy_multiplier = float(p["lamp_emission"])
	var street_energy := float(p["street_energy"])
	for l in street_lights:
		if is_instance_valid(l):
			l.light_energy = street_energy
	if interior_light != null:
		interior_light.light_energy = float(p["interior_energy"])
		var interior_col: Color = p["interior_col"]
		interior_light.light_color = interior_col
	_apply_character_lighting(p.get("character_tint", Color.WHITE))
	if weather != null:
		weather.set_fog_color(p.get("fog_col", Color(0.72, 0.80, 0.88)))

func _apply_character_lighting(tint: Color) -> void:
	## Les personnages mémorisent la teinte d'ambiance de l'heure (nuit plus sombre) ;
	## ils sont éclairés par la scène, la couleur d'ambiance vient de l'environnement.
	_character_tint = tint
	for root_node in [characters_root, customers_root]:
		if root_node == null:
			continue
		for ch in root_node.get_children():
			if ch.has_method("set_light_tint"):
				ch.set_light_tint(tint)
	for entry in leaving_customers:
		var node = entry.get("node", null)
		if node != null and is_instance_valid(node) and node.has_method("set_light_tint"):
			node.set_light_tint(tint)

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
