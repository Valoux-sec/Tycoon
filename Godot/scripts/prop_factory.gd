class_name PropFactory
extends RefCounted
## Fabrique de maillages procéduraux (primitives Godot + matériaux partagés).
## Remplace ModelGenerator.cs / VehicleBuilder.cs du projet Unity.

static var _mat_cache: Dictionary = {}
## Maillages primitifs partagés : une boîte, un cylindre, une sphère ou une capsule de
## mêmes dimensions réutilise le même Mesh au lieu d'en allouer un par primitive.
static var _mesh_cache: Dictionary = {}

static func _box_mesh(size: Vector3) -> BoxMesh:
	var key := "box|%.4f|%.4f|%.4f" % [size.x, size.y, size.z]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as BoxMesh
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh_cache[key] = mesh
	return mesh

static func _cyl_mesh(radius_top: float, radius_bottom: float, height: float, segments: int) -> CylinderMesh:
	var key := "cyl|%.4f|%.4f|%.4f|%d" % [radius_top, radius_bottom, height, segments]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as CylinderMesh
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius_top
	mesh.bottom_radius = radius_bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	_mesh_cache[key] = mesh
	return mesh

static func _sphere_mesh(radius: float, segments: int, rings: int) -> SphereMesh:
	var key := "sphere|%.4f|%d|%d" % [radius, segments, rings]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as SphereMesh
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	_mesh_cache[key] = mesh
	return mesh

static func _capsule_mesh(radius: float, height: float, segments: int, rings: int) -> CapsuleMesh:
	var key := "capsule|%.4f|%.4f|%d|%d" % [radius, height, segments, rings]
	if _mesh_cache.has(key):
		return _mesh_cache[key] as CapsuleMesh
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = rings
	_mesh_cache[key] = mesh
	return mesh

static func mat(color: Color, emission: float = 0.0, roughness: float = 0.78, metallic: float = 0.0, unshaded: bool = false) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f|%s" % [color.to_html(true), emission, roughness, metallic, str(unshaded)]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emission
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_cache[key] = m
	return m

static func unique_mat(color: Color, emission: float = 0.0, roughness: float = 0.7, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emission
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

static func add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, mat_override: Material = null, name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat_override if mat_override != null else mat(color)
	if name != "":
		mi.name = name
	parent.add_child(mi)
	return mi

static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, mat_override: Material = null, name: String = "") -> MeshInstance3D:
	return add_mesh(parent, _box_mesh(size), pos, color, rot_deg, mat_override, name)

static func cyl(parent: Node3D, radius_top: float, radius_bottom: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, mat_override: Material = null, segments: int = 12, name: String = "") -> MeshInstance3D:
	return add_mesh(parent, _cyl_mesh(radius_top, radius_bottom, height, segments), pos, color, rot_deg, mat_override, name)

static func sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, scale: Vector3 = Vector3.ONE, mat_override: Material = null, name: String = "", radial_segments: int = 16, rings: int = 8) -> MeshInstance3D:
	var mi := add_mesh(parent, _sphere_mesh(radius, radial_segments, rings), pos, color, Vector3.ZERO, mat_override, name)
	mi.scale = scale
	return mi

static func capsule(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, mat_override: Material = null, name: String = "", radial_segments: int = 12, rings: int = 4) -> MeshInstance3D:
	return add_mesh(parent, _capsule_mesh(radius, height, radial_segments, rings), pos, color, rot_deg, mat_override, name)

# ───────────────────────────── Appareils ─────────────────────────────

static func create_device(category: String, accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "DeviceModel"
	var dark := Color(0.10, 0.12, 0.16)
	match category:
		"Tablette":
			box(root, Vector3(0.36, 0.035, 0.48), Vector3(0, 0.03, 0), dark)
			box(root, Vector3(0.31, 0.012, 0.42), Vector3(0, 0.048, 0), accent.lightened(0.15), Vector3.ZERO, mat(accent.lightened(0.15), 0.9))
		"Laptop":
			box(root, Vector3(0.40, 0.03, 0.28), Vector3(0, 0.03, 0), dark)
			box(root, Vector3(0.36, 0.012, 0.18), Vector3(0, 0.048, -0.03), Color(0.25, 0.3, 0.36))
			box(root, Vector3(0.40, 0.25, 0.028), Vector3(0, 0.16, 0.14), dark, Vector3(-18, 0, 0))
			box(root, Vector3(0.35, 0.20, 0.012), Vector3(0, 0.165, 0.122), accent.lightened(0.1), Vector3(-18, 0, 0), mat(accent.lightened(0.1), 0.8))
		"Console":
			box(root, Vector3(0.40, 0.08, 0.28), Vector3(0, 0.05, 0), Color(0.15, 0.17, 0.22))
			box(root, Vector3(0.36, 0.018, 0.03), Vector3(0, 0.09, -0.13), accent, Vector3.ZERO, mat(accent, 1.4))
			box(root, Vector3(0.42, 0.015, 0.10), Vector3(0, 0.10, 0.03), Color(0.22, 0.25, 0.3))
		"PC":
			box(root, Vector3(0.22, 0.40, 0.40), Vector3(0, 0.21, 0), dark)
			box(root, Vector3(0.025, 0.30, 0.32), Vector3(-0.115, 0.21, 0), accent, Vector3.ZERO, mat(accent, 1.2))
			sphere(root, 0.035, Vector3(-0.13, 0.30, 0.1), Color(0.95, 0.8, 0.4))
		"TV":
			box(root, Vector3(0.60, 0.36, 0.045), Vector3(0, 0.24, 0), dark, Vector3(-8, 0, 0))
			box(root, Vector3(0.54, 0.30, 0.012), Vector3(0, 0.245, -0.032), accent.lightened(0.15), Vector3(-8, 0, 0), mat(accent.lightened(0.15), 0.9))
			box(root, Vector3(0.10, 0.05, 0.12), Vector3(0, 0.03, 0.02), dark)
			box(root, Vector3(0.36, 0.025, 0.18), Vector3(0, 0.015, 0.02), dark)
		"Drone":
			box(root, Vector3(0.20, 0.07, 0.24), Vector3(0, 0.08, 0), Color(0.2, 0.22, 0.26))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					box(root, Vector3(0.22, 0.025, 0.04), Vector3(sx * 0.16, 0.09, sz * 0.16), Color(0.25, 0.27, 0.32), Vector3(0, sx * sz * 35.0, 0))
					cyl(root, 0.11, 0.11, 0.012, Vector3(sx * 0.25, 0.105, sz * 0.25), accent, Vector3.ZERO, mat(accent, 0.5), 10)
			sphere(root, 0.04, Vector3(0, 0.05, -0.09), Color(0.3, 0.8, 0.9), Vector3.ONE, mat(Color(0.3, 0.8, 0.9), 1.0))
		"Smartwatch":
			box(root, Vector3(0.16, 0.045, 0.20), Vector3(0, 0.035, 0), dark)
			box(root, Vector3(0.125, 0.012, 0.15), Vector3(0, 0.065, 0), accent.lightened(0.1), Vector3.ZERO, mat(accent.lightened(0.1), 0.9))
			box(root, Vector3(0.11, 0.025, 0.20), Vector3(0, 0.022, 0.19), Color(0.2, 0.22, 0.26))
			box(root, Vector3(0.11, 0.025, 0.20), Vector3(0, 0.022, -0.19), Color(0.2, 0.22, 0.26))
		_:
			# Smartphone par défaut
			box(root, Vector3(0.26, 0.04, 0.46), Vector3(0, 0.03, 0), dark)
			box(root, Vector3(0.22, 0.012, 0.40), Vector3(0, 0.052, 0), accent.lightened(0.15), Vector3.ZERO, mat(accent.lightened(0.15), 0.9))
			box(root, Vector3(0.07, 0.012, 0.025), Vector3(0, 0.055, -0.205), Color(0.3, 0.33, 0.38))
	return root

# ───────────────────────────── Mobilier de pièce ─────────────────────────────

static func create_room_prop(type: String, color: Color, sc: Vector3 = Vector3.ONE) -> Node3D:
	var root := Node3D.new()
	root.scale = sc
	match type:
		"shelf":
			var w := 1.15
			box(root, Vector3(0.07, 1.9, 0.42), Vector3(-w * 0.5, 0.95, 0), color.darkened(0.35))
			box(root, Vector3(0.07, 1.9, 0.42), Vector3(w * 0.5, 0.95, 0), color.darkened(0.35))
			for i in 4:
				box(root, Vector3(w, 0.06, 0.42), Vector3(0, 0.15 + i * 0.55, 0), color)
			for i in 6:
				var cx := -0.35 + (i % 3) * 0.35
				var cy := 0.28 + (i / 3) * 0.55 + (i % 2) * 0.08
				box(root, Vector3(0.24, 0.22, 0.28), Vector3(cx, cy, 0), Color(0.75, 0.6, 0.4).lerp(color, 0.35))
		"box":
			box(root, Vector3(0.65, 0.45, 0.55), Vector3(0, 0.225, 0), color)
			box(root, Vector3(0.52, 0.36, 0.46), Vector3(0.08, 0.63, 0.03), color.lightened(0.08), Vector3(0, 14, 0))
			box(root, Vector3(0.68, 0.05, 0.12), Vector3(0, 0.27, 0), color.lightened(0.25))
		"table":
			box(root, Vector3(1.1, 0.09, 0.72), Vector3(0, 0.74, 0), color.lightened(0.15))
			for sx in [-0.46, 0.46]:
				for sz in [-0.28, 0.28]:
					box(root, Vector3(0.08, 0.72, 0.08), Vector3(sx, 0.36, sz), color.darkened(0.3))
			box(root, Vector3(0.45, 0.04, 0.3), Vector3(-0.15, 0.81, 0.05), Color(0.85, 0.88, 0.9))
		"cabinet":
			box(root, Vector3(0.95, 1.55, 0.45), Vector3(0, 0.775, 0), color)
			box(root, Vector3(1.0, 0.06, 0.5), Vector3(0, 1.58, 0), color.lightened(0.15))
			for i in 3:
				box(root, Vector3(0.80, 0.03, 0.02), Vector3(0, 0.42 + i * 0.42, -0.235), color.darkened(0.25))
				box(root, Vector3(0.16, 0.045, 0.035), Vector3(0, 0.33 + i * 0.42, -0.245), Color(0.85, 0.78, 0.55))
		"counter":
			box(root, Vector3(1.7, 1.0, 0.55), Vector3(0, 0.5, 0), color.darkened(0.15))
			box(root, Vector3(1.85, 0.09, 0.72), Vector3(0, 1.04, 0), color.lightened(0.28))
			box(root, Vector3(1.5, 0.14, 0.03), Vector3(0, 0.76, -0.285), color.lightened(0.35))
		"chair":
			box(root, Vector3(0.56, 0.09, 0.54), Vector3(0, 0.46, 0), color)
			box(root, Vector3(0.56, 0.55, 0.08), Vector3(0, 0.75, 0.26), color.darkened(0.1))
			for sx in [-0.22, 0.22]:
				for sz in [-0.2, 0.2]:
					box(root, Vector3(0.06, 0.44, 0.06), Vector3(sx, 0.22, sz), color.darkened(0.35))
		"monitor":
			box(root, Vector3(1.0, 0.07, 0.62), Vector3(0, 0.72, 0), color.darkened(0.35))
			for sx in [-0.42, 0.42]:
				for sz in [-0.24, 0.24]:
					box(root, Vector3(0.07, 0.70, 0.07), Vector3(sx, 0.35, sz), color.darkened(0.5))
			box(root, Vector3(0.46, 0.32, 0.05), Vector3(0, 1.02, 0.16), Color(0.09, 0.11, 0.14), Vector3(-10, 0, 0))
			box(root, Vector3(0.40, 0.26, 0.015), Vector3(0, 1.025, 0.13), color.lightened(0.25), Vector3(-10, 0, 0), mat(color.lightened(0.25), 1.1))
			box(root, Vector3(0.10, 0.16, 0.10), Vector3(0, 0.84, 0.18), Color(0.12, 0.14, 0.18))
			box(root, Vector3(0.42, 0.03, 0.16), Vector3(0, 0.78, -0.12), Color(0.2, 0.22, 0.26))
		"plant":
			cyl(root, 0.30, 0.22, 0.45, Vector3(0, 0.225, 0), color.darkened(0.1), Vector3.ZERO, null, 14)
			cyl(root, 0.32, 0.32, 0.08, Vector3(0, 0.47, 0), color.darkened(0.3), Vector3.ZERO, null, 14)
			var trunk_col := Color(0.36, 0.25, 0.16)
			box(root, Vector3(0.09, 0.75, 0.09), Vector3(0, 0.85, 0), trunk_col)
			sphere(root, 0.42, Vector3(0, 1.36, 0), color, Vector3(1.0, 1.15, 1.0))
			sphere(root, 0.30, Vector3(0.24, 1.18, 0.08), color.lightened(0.08), Vector3(1.0, 1.0, 1.0))
			sphere(root, 0.27, Vector3(-0.22, 1.52, -0.04), color.lightened(0.12), Vector3(1.0, 1.0, 1.0))
		"machine":
			box(root, Vector3(0.85, 0.95, 0.6), Vector3(0, 0.475, 0), color.darkened(0.25))
			box(root, Vector3(0.90, 0.10, 0.65), Vector3(0, 1.0, 0), color)
			box(root, Vector3(0.52, 0.30, 0.03), Vector3(-0.1, 0.72, -0.31), color.lightened(0.35), Vector3.ZERO, mat(color.lightened(0.35), 1.0))
			cyl(root, 0.11, 0.11, 0.05, Vector3(0.27, 0.75, -0.31), Color(0.9, 0.85, 0.6), Vector3(90, 0, 0), null, 12)
			box(root, Vector3(0.25, 0.05, 0.18), Vector3(0.22, 1.07, -0.12), Color(0.2, 0.22, 0.26))
		"bench":
			box(root, Vector3(1.2, 0.1, 0.65), Vector3(0, 0.85, 0), color)
			for sx in [-0.5, 0.5]:
				for sz in [-0.24, 0.24]:
					box(root, Vector3(0.09, 0.8, 0.09), Vector3(sx, 0.4, sz), Color(0.22, 0.25, 0.3))
			box(root, Vector3(0.45, 0.18, 0.3), Vector3(0, 0.99, 0), color.lightened(0.25))
		"light":
			cyl(root, 0.04, 0.06, 1.8, Vector3(0, 0.9, 0), Color(0.2, 0.22, 0.26))
			cyl(root, 0.30, 0.20, 0.32, Vector3(0, 1.95, 0), color, Vector3.ZERO, unique_mat(color, 1.4), 14)
		_:
			box(root, Vector3(0.6, 0.6, 0.6), Vector3(0, 0.3, 0), color)
	return root
