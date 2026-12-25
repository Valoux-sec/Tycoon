extends "res://scripts/world_rooms.gd"
## Ambiance du monde : environnement, heure du jour et éclairage d'ambiance ; la météo
## (pluie fine, brouillard, sol humide, orage) est déléguée au nœud WeatherSystem.

# Calibrage sobre : ACES sans sur-saturation, bloom discret, brume légère en
# profondeur et ombres douces calibrées (pas d'acné ni de détourage excessif).
const FOG_DENSITY_DAY := 0.0024
const FOG_DENSITY_DUSK := 0.0040
const FOG_DENSITY_NIGHT := 0.0034
const CHARACTER_FILL_COLOR := Color(1.0, 0.86, 0.68)
const CHARACTER_FILL_RANGE := 2.6
const CHARACTER_FILL_HEIGHT := 1.35

var _character_fill_energy: float = 0.0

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
	# Météo déléguée au module dédié (pluie GPUParticles3D, nappe de brume, flaques, éclair).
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
	# Éclairage des pièces et des personnages : multiplicateurs appliqués aux lumières
	# propres à chaque pièce (RoomLight et RoomAccentLight_*) et appoint sur les acteurs.
	var room_light_scale := 1.0
	var room_accent_scale := 1.0
	var room_light_warmth := 0.0
	var character_fill := 0.0
	match mode:
		"dusk":
			sky_top = Color(0.15, 0.15, 0.40)
			sky_horizon = Color(0.98, 0.52, 0.30)
			sky_ground = Color(0.44, 0.28, 0.32)
			sun_color = Color(1.0, 0.56, 0.32)
			sun_energy = 1.05
			sun_rot = Vector3(-22.0, -66.0, 0.0)
			ambient_col = Color(0.60, 0.44, 0.58)
			ambient_energy = 0.62
			bg_energy = 0.82
			lamp_emission = 2.8
			street_energy = 1.7
			interior_energy = 1.02
			interior_col = Color(1.0, 0.84, 0.66)
			character_tint = Color(0.95, 0.90, 0.86)
			fog_col = Color(0.78, 0.58, 0.52)
			fog_density = FOG_DENSITY_DUSK
			room_light_scale = 1.30
			room_accent_scale = 1.55
			room_light_warmth = 0.55
			character_fill = 0.24
		"night":
			sky_top = Color(0.012, 0.022, 0.075)
			sky_horizon = Color(0.05, 0.10, 0.22)
			sky_ground = Color(0.035, 0.055, 0.10)
			sun_color = Color(0.44, 0.58, 1.0)
			sun_energy = 0.36
			sun_rot = Vector3(-58.0, 142.0, 0.0)
			ambient_col = Color(0.25, 0.33, 0.54)
			ambient_energy = 0.62
			bg_energy = 0.46
			lamp_emission = 4.1
			street_energy = 2.6
			interior_energy = 1.58
			interior_col = Color(1.0, 0.86, 0.66)
			character_tint = Color(0.80, 0.82, 0.96)
			fog_col = Color(0.28, 0.36, 0.54)
			fog_density = FOG_DENSITY_NIGHT
			room_light_scale = 1.78
			room_accent_scale = 2.15
			room_light_warmth = 0.82
			character_fill = 0.58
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
		"room_light_scale": room_light_scale,
		"room_accent_scale": room_accent_scale,
		"room_light_warmth": room_light_warmth,
		"character_fill": character_fill,
	}

func _lerp_time_params(from: Dictionary, to: Dictionary, t: float) -> Dictionary:
	var out: Dictionary = {}
	for key in ["sky_top", "sky_horizon", "sky_ground", "sky_ground_horizon", "ambient_col", "fog_col", "sun_color", "interior_col", "character_tint"]:
		var c_from: Color = from[key]
		var c_to: Color = to[key]
		out[key] = c_from.lerp(c_to, t)
	for key in ["bg_energy", "ambient_energy", "sun_energy", "lamp_emission", "street_energy", "interior_energy", "fog_density", "room_light_scale", "room_accent_scale", "room_light_warmth", "character_fill"]:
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
	_apply_room_lighting(p)
	_apply_character_lighting(p.get("character_tint", Color.WHITE), float(p.get("character_fill", 0.0)))
	if weather != null:
		weather.set_fog_color(p.get("fog_col", Color(0.72, 0.80, 0.88)))
	_apply_weather_mood()

func _apply_room_lighting(p: Dictionary) -> void:
	## Harmonise les lumières de toutes les pièces débloquées (RoomLight + appoints) :
	## plus chaudes et plus présentes au crépuscule et la nuit, sans modifier le jour.
	if p.is_empty():
		return
	var scale := float(p.get("room_light_scale", 1.0))
	var accent_scale := float(p.get("room_accent_scale", 1.0))
	var warmth := clampf(float(p.get("room_light_warmth", 0.0)), 0.0, 1.0)
	var warm: Color = p.get("interior_col", Color(1.0, 0.90, 0.76))
	for raw in room_nodes.values():
		var room_node = raw
		if room_node == null or not is_instance_valid(room_node) or not (room_node is Node):
			continue
		for child in (room_node as Node).get_children():
			if not (child is OmniLight3D):
				continue
			var l := child as OmniLight3D
			var nm := str(l.name)
			var is_accent := nm.begins_with("RoomAccentLight_")
			if nm != "RoomLight" and not is_accent:
				continue
			if not l.has_meta("atmo_base_energy"):
				l.set_meta("atmo_base_energy", l.light_energy)
				l.set_meta("atmo_base_color", l.light_color)
				l.set_meta("atmo_base_range", l.omni_range)
			var base_e := float(l.get_meta("atmo_base_energy"))
			var base_c: Color = l.get_meta("atmo_base_color")
			var base_range := float(l.get_meta("atmo_base_range"))
			l.light_energy = base_e * (accent_scale if is_accent else scale)
			l.light_color = base_c.lerp(warm, warmth * (0.58 if is_accent else 0.48))
			l.omni_range = base_range * (1.0 + (0.22 if is_accent else 0.10) * warmth)

func _apply_weather_mood() -> void:
	## Variations heure x météo : la pluie assombrit légèrement le soleil et le fond,
	## la brume épaissit l'air, les lanternes scintillent doucement la nuit.
	if env == null or sun == null or _time_params.is_empty():
		return
	var rain := 0.0
	var fog := 0.0
	if weather != null:
		rain = weather.rain_strength()
		fog = weather.fog_strength()
	var base_sun_color: Color = _time_params.get("sun_color", Color(1.0, 0.95, 0.82))
	var dim := clampf(1.0 - 0.30 * rain - 0.10 * fog, 0.45, 1.0)
	sun.light_energy = float(_time_params.get("sun_energy", 1.55)) * dim
	sun.light_color = base_sun_color.lerp(Color(0.72, 0.78, 0.86), 0.24 * rain)
	env.ambient_light_energy = float(_time_params.get("ambient_energy", 0.72)) * (1.0 - 0.12 * rain + 0.06 * fog)
	env.background_energy_multiplier = float(_time_params.get("bg_energy", 1.05)) * (1.0 - 0.16 * rain - 0.05 * fog)
	var fog_density_base := float(_time_params.get("fog_density", FOG_DENSITY_DAY))
	env.fog_density = fog_density_base + rain * 0.0012 + fog * 0.0020
	var street_base := float(_time_params.get("street_energy", 0.0))
	if street_base > 0.01:
		var t := float(Time.get_ticks_msec()) * 0.001
		for i in street_lights.size():
			var l = street_lights[i]
			if is_instance_valid(l):
				(l as Light3D).light_energy = street_base * (1.0 + 0.04 * sin(t * 1.9 + float(i) * 1.7))

func _apply_character_lighting(tint: Color, fill_energy: float = -1.0) -> void:
	## Les personnages mémorisent la teinte d'ambiance de l'heure ; la nuit, un appoint
	## chaud discret (NightFill) les détache du fond sans dépendre de la scène seule.
	_character_tint = tint
	if fill_energy >= 0.0:
		_character_fill_energy = fill_energy
	for root_node in [characters_root, customers_root]:
		if root_node == null:
			continue
		for ch in root_node.get_children():
			if ch.has_method("set_light_tint"):
				ch.set_light_tint(tint)
			_ensure_character_fill(ch)
	for entry in leaving_customers:
		var node = entry.get("node", null)
		if node != null and is_instance_valid(node):
			if node.has_method("set_light_tint"):
				node.set_light_tint(tint)
			_ensure_character_fill(node)

func _ensure_character_fill(ch: Node) -> void:
	if ch == null or not is_instance_valid(ch) or ch.is_queued_for_deletion():
		return
	var fill := ch.get_node_or_null("NightFill") as OmniLight3D
	if fill == null:
		fill = OmniLight3D.new()
		fill.name = "NightFill"
		fill.position = Vector3(0.0, CHARACTER_FILL_HEIGHT, 0.0)
		fill.omni_range = CHARACTER_FILL_RANGE
		fill.omni_attenuation = 1.35
		fill.light_specular = 0.25
		fill.shadow_enabled = false
		ch.add_child(fill)
	fill.light_color = CHARACTER_FILL_COLOR
	fill.light_energy = _character_fill_energy
	fill.visible = _character_fill_energy > 0.004

func _sync_character_fill_lights() -> void:
	## Les acteurs créés après un changement d'heure (clients, embauches) reçoivent
	## immédiatement la teinte courante et leur appoint nocturne.
	for root_node in [characters_root, customers_root]:
		if root_node == null:
			continue
		for ch in root_node.get_children():
			if ch.has_method("set_light_tint"):
				if ch.get_node_or_null("NightFill") == null:
					ch.set_light_tint(_character_tint)
				_ensure_character_fill(ch)
	for entry in leaving_customers:
		var node = entry.get("node", null)
		if node != null and is_instance_valid(node) and node.has_method("set_light_tint"):
			if node.get_node_or_null("NightFill") == null:
				node.set_light_tint(_character_tint)
			_ensure_character_fill(node)

func _sync_dynamic_lighting() -> void:
	## Rappel léger appelé chaque image : météo, pièces débloquées et nouveaux acteurs.
	if _time_params.is_empty():
		return
	_apply_weather_mood()
	_apply_room_lighting(_time_params)
	_sync_character_fill_lights()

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
		_sync_dynamic_lighting()
		return
	_time_blend = minf(1.0, _time_blend + delta / TIME_TRANSITION_DURATION)
	var eased := smoothstep(0.0, 1.0, _time_blend)
	_apply_time_params(_lerp_time_params(_time_from, _time_to, eased))
	if _time_blend >= 1.0:
		_time_transitioning = false
