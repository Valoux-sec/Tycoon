extends Node3D
## Petites animations environnementales de l'extérieur : jet et ondulations de la fontaine,
## guirlande de fanions qui oscillent, papillons autour des massifs, lucioles nocturnes et
## feuilles portées par le vent. Purement décoratif : aucun nœud n'entre dans les collisions
## ni dans le groupe grid_obstacles. Le script reste léger (CPUParticles3D + trigonométrie).

const BUTTERFLY_ZONES: Array = [
	{"center": Vector3(14.2, 0.85, -20.2), "radius": 1.15, "color": Color(0.98, 0.80, 0.30)},
	{"center": Vector3(22.8, 0.90, -20.0), "radius": 1.25, "color": Color(0.35, 0.72, 0.95)},
	{"center": Vector3(-14.0, 0.85, -12.0), "radius": 1.30, "color": Color(0.96, 0.58, 0.70)},
	{"center": Vector3(35.0, 0.85, 8.5), "radius": 1.35, "color": Color(0.86, 0.62, 0.96)},
	{"center": Vector3(-31.0, 0.85, 10.5), "radius": 1.20, "color": Color(0.98, 0.82, 0.35)},
	{"center": Vector3(5.2, 0.85, 33.6), "radius": 1.20, "color": Color(0.40, 0.82, 0.58)},
]
const FLAG_COLORS: Array = [
	Color(0.98, 0.58, 0.20), Color(0.24, 0.68, 0.86), Color(0.94, 0.93, 0.88),
	Color(0.88, 0.36, 0.34), Color(0.32, 0.72, 0.52),
]

var _time := 0.0
var _rings: Array = []
var _flags: Array = []
var _butterflies: Array = []
var _fireflies: Array = []
var _fountain_spray: CPUParticles3D
var _host: Node
var _cached_time := ""
var _cached_weather := ""

func _ready() -> void:
	set_process(true)

func setup(fountain_center: Vector3 = Vector3(17.0, 0.0, -14.0), bunting_left: Vector3 = Vector3(12.9, 3.18, -9.0), bunting_right: Vector3 = Vector3(21.3, 3.18, -9.0)) -> void:
	for old_child in get_children():
		remove_child(old_child)
		old_child.queue_free()
	_rings.clear()
	_flags.clear()
	_butterflies.clear()
	_fireflies.clear()
	_build_fountain_spray(fountain_center)
	_build_fountain_ripples(fountain_center)
	_build_bunting(bunting_left, bunting_right)
	_build_butterflies()
	_build_fireflies()
	_build_leaf_drift()
	_host = get_parent()
	_refresh_gating(true)

func _particle_sphere(radius: float, mat: Material) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = mat
	return mesh

# ───────────────────────────── Fontaine ─────────────────────────────

func _build_fountain_spray(fountain_center: Vector3) -> void:
	_fountain_spray = CPUParticles3D.new()
	_fountain_spray.name = "FountainSpray"
	_fountain_spray.position = fountain_center + Vector3(0.0, 1.52, 0.0)
	_fountain_spray.amount = 28
	_fountain_spray.lifetime = 1.0
	_fountain_spray.preprocess = 1.0
	_fountain_spray.local_coords = false
	_fountain_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_fountain_spray.emission_sphere_radius = 0.07
	_fountain_spray.direction = Vector3.UP
	_fountain_spray.spread = 14.0
	_fountain_spray.gravity = Vector3(0.0, -4.6, 0.0)
	_fountain_spray.initial_velocity_min = 2.0
	_fountain_spray.initial_velocity_max = 2.8
	_fountain_spray.scale_amount_min = 0.55
	_fountain_spray.scale_amount_max = 1.0
	var water_mat := PropFactory.unique_mat(Color(0.74, 0.92, 1.0, 0.72), 0.25, 0.15)
	_fountain_spray.mesh = _particle_sphere(0.05, water_mat)
	_fountain_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fountain_spray)

func _build_fountain_ripples(fountain_center: Vector3) -> void:
	for i in 2:
		var ring_mat := PropFactory.unique_mat(Color(0.78, 0.94, 1.0, 0.50), 0.15, 0.20, true)
		var torus := TorusMesh.new()
		torus.inner_radius = 0.56
		torus.outer_radius = 0.60
		torus.rings = 28
		torus.ring_segments = 6
		torus.material = ring_mat
		var ring := MeshInstance3D.new()
		ring.name = "FountainRipple_%d" % i
		ring.mesh = torus
		ring.position = fountain_center + Vector3(0.0, 0.452 + float(i) * 0.006, 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_rings.append({"node": ring, "mat": ring_mat, "phase": float(i) * 1.75})

# ───────────────────────────── Fanions ─────────────────────────────

func _build_bunting(left: Vector3, right: Vector3) -> void:
	var root := Node3D.new()
	root.name = "Bunting"
	add_child(root)
	var segments := 14
	var points: Array = []
	for i in segments + 1:
		var t := float(i) / float(segments)
		var p := left.lerp(right, t)
		p.y -= 0.48 * 4.0 * t * (1.0 - t)
		points.append(p)
	var rope_mat := PropFactory.mat(Color(0.20, 0.22, 0.26), 0.0, 0.7)
	for i in segments:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var d := b - a
		if d.length() < 0.001:
			continue
		var rope_mesh := BoxMesh.new()
		rope_mesh.size = Vector3(d.length(), 0.022, 0.022)
		var segment := MeshInstance3D.new()
		segment.name = "BuntingRope"
		segment.mesh = rope_mesh
		segment.material_override = rope_mat
		segment.position = (a + b) * 0.5
		segment.rotation.z = atan2(d.y, d.x)
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(segment)
	var flag_mesh := BoxMesh.new()
	flag_mesh.size = Vector3(0.20, 0.28, 0.025)
	var flag_count := 15
	for i in flag_count:
		var t := (float(i) + 0.5) / float(flag_count)
		var scaled := t * float(segments)
		var idx := clampi(int(floor(scaled)), 0, segments - 1)
		var frac := scaled - float(idx)
		var p: Vector3 = (points[idx] as Vector3).lerp(points[idx + 1], frac)
		var pivot := Node3D.new()
		pivot.name = "FlagPivot_%d" % i
		pivot.position = p
		root.add_child(pivot)
		var flag := MeshInstance3D.new()
		flag.name = "Flag"
		flag.mesh = flag_mesh
		flag.material_override = PropFactory.mat(FLAG_COLORS[i % FLAG_COLORS.size()], 0.05, 0.65)
		flag.position = Vector3(0.0, -0.145, 0.0)
		flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(flag)
		_flags.append({"node": pivot, "phase": float(i) * 0.65})

# ───────────────────────────── Papillons ─────────────────────────────

func _build_butterflies() -> void:
	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(0.11, 0.012, 0.085)
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.028, 0.028, 0.13)
	var body_mat := PropFactory.mat(Color(0.16, 0.15, 0.18), 0.0, 0.7)
	for i in BUTTERFLY_ZONES.size():
		var zone: Dictionary = BUTTERFLY_ZONES[i]
		var root := Node3D.new()
		root.name = "Butterfly_%d" % i
		add_child(root)
		var mat := PropFactory.mat(zone.color, 0.45, 0.55)
		var pivots: Array = []
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.name = "WingPivot"
			root.add_child(pivot)
			var wing := MeshInstance3D.new()
			wing.name = "Wing"
			wing.mesh = wing_mesh
			wing.material_override = mat
			wing.position = Vector3(float(side) * 0.058, 0.0, 0.0)
			wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(wing)
			pivots.append(pivot)
		var body := MeshInstance3D.new()
		body.name = "Body"
		body.mesh = body_mesh
		body.material_override = body_mat
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(body)
		_butterflies.append({
			"node": root, "left": pivots[0], "right": pivots[1],
			"center": zone.center, "radius": float(zone.radius),
			"phase": float(i) * 1.37, "speed": 0.55 + 0.08 * float(i % 3),
		})

# ───────────────────────────── Lucioles ─────────────────────────────

func _build_fireflies() -> void:
	var fly_mat := PropFactory.unique_mat(Color(1.0, 0.88, 0.42, 0.95), 2.4, 0.40)
	for cloud in [[Vector3(27.5, 1.0, 10.5), Vector3(4.8, 0.8, 4.5), 16], [Vector3(-32.0, 1.0, 15.0), Vector3(5.2, 0.8, 5.0), 16], [Vector3(8.0, 1.0, 32.0), Vector3(4.2, 0.8, 3.6), 10]]:
		var particles := CPUParticles3D.new()
		particles.name = "Fireflies"
		particles.position = cloud[0]
		particles.amount = int(cloud[2])
		particles.lifetime = 4.5
		particles.preprocess = 4.5
		particles.local_coords = false
		particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		particles.emission_box_extents = cloud[1]
		particles.direction = Vector3.UP
		particles.spread = 80.0
		particles.gravity = Vector3(0.0, 0.04, 0.0)
		particles.initial_velocity_min = 0.04
		particles.initial_velocity_max = 0.18
		particles.scale_amount_min = 0.5
		particles.scale_amount_max = 1.1
		var mesh := SphereMesh.new()
		mesh.radius = 0.035
		mesh.height = 0.07
		mesh.radial_segments = 6
		mesh.rings = 3
		mesh.material = fly_mat
		particles.mesh = mesh
		particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(particles)
		_fireflies.append(particles)

# ───────────────────────────── Feuilles au vent ─────────────────────────────

func _build_leaf_drift() -> void:
	var systems := [
		[Vector3(17.4, 2.2, -13.2), Vector3(7.5, 1.4, 5.0), Color(0.62, 0.54, 0.22), 14],
		[Vector3(28.0, 2.3, 10.0), Vector3(5.5, 1.5, 4.0), Color(0.36, 0.56, 0.24), 12],
		[Vector3(-34.0, 2.3, 16.0), Vector3(6.0, 1.5, 5.0), Color(0.58, 0.50, 0.20), 12],
	]
	for item in systems:
		var leaf_mat := PropFactory.mat(item[2], 0.0, 0.82)
		var particles := CPUParticles3D.new()
		particles.name = "LeafDrift"
		particles.position = item[0]
		particles.amount = int(item[3])
		particles.lifetime = 7.0
		particles.preprocess = 7.0
		particles.local_coords = false
		particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		particles.emission_box_extents = item[1]
		particles.direction = Vector3(1.0, -0.15, 0.25)
		particles.spread = 24.0
		particles.gravity = Vector3(0.18, -0.22, 0.06)
		particles.initial_velocity_min = 0.22
		particles.initial_velocity_max = 0.50
		particles.scale_amount_min = 0.7
		particles.scale_amount_max = 1.2
		var one_mesh := BoxMesh.new()
		one_mesh.size = Vector3(0.10, 0.012, 0.055)
		one_mesh.material = leaf_mat
		particles.mesh = one_mesh
		particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(particles)

# ───────────────────────────── Boucle d'animation ─────────────────────────────

func _process(delta: float) -> void:
	_time += delta
	_refresh_gating(false)
	for entry in _rings:
		var ring: MeshInstance3D = entry.node
		var phase := float(entry.phase)
		var t := fposmod(_time + phase, 3.6) / 3.6
		var s := lerpf(0.55, 1.0, t)
		if is_instance_valid(ring):
			ring.scale = Vector3(s, 1.0, s)
		var ring_mat: StandardMaterial3D = entry.mat
		if ring_mat != null:
			var c := ring_mat.albedo_color
			c.a = sin(t * PI) * 0.55
			ring_mat.albedo_color = c
	for entry in _flags:
		var pivot: Node3D = entry.node
		var phase := float(entry.phase)
		if is_instance_valid(pivot):
			pivot.rotation.z = sin(_time * 1.55 + phase) * 0.16
			pivot.rotation.x = sin(_time * 1.10 + phase * 0.7) * 0.055
	for entry in _butterflies:
		var node: Node3D = entry.node
		if not is_instance_valid(node) or not node.visible:
			continue
		var center: Vector3 = entry.center
		var radius := float(entry.radius)
		var phase := float(entry.phase)
		var angle := _time * float(entry.speed) + phase
		var px := center.x + cos(angle) * radius
		var pz := center.z + sin(angle * 0.83 + phase) * radius * 0.72
		var py := center.y + sin(_time * 2.1 + phase * 1.7) * 0.20
		var prev := node.position
		node.position = Vector3(px, py, pz)
		var motion := node.position - prev
		if motion.length_squared() > 0.000001:
			node.rotation.y = atan2(motion.x, motion.z)
		var flap := sin(_time * 15.0 + phase * 3.0) * 0.62
		var left: Node3D = entry.left
		var right: Node3D = entry.right
		if is_instance_valid(left):
			left.rotation.z = flap
		if is_instance_valid(right):
			right.rotation.z = -flap

func _refresh_gating(force: bool) -> void:
	var time_mode := "day"
	var weather_id := "clear"
	if _host == null:
		_host = get_parent()
	if _host != null:
		var g = _host.get("game")
		if g != null:
			time_mode = str(g.get("time_of_day"))
			weather_id = str(g.get("weather"))
	if not force and time_mode == _cached_time and weather_id == _cached_weather:
		return
	_cached_time = time_mode
	_cached_weather = weather_id
	var night := time_mode == "night"
	var clear_sky := weather_id == "clear"
	for entry in _butterflies:
		var node: Node3D = entry.node
		if is_instance_valid(node):
			node.visible = (not night) and clear_sky
	for particles in _fireflies:
		if is_instance_valid(particles):
			particles.visible = night and clear_sky
			particles.emitting = night and clear_sky
