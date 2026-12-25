extends RefCounted
## Volumes à facettes partagés. Une section contient la hauteur, les demi-axes
## X et Z puis le décalage sur Z. L'avant des personnages regarde vers -Z.

static var _cache: Dictionary = {}

static func profile(key: String, sections: Array, sides: int = 8, exponent: float = 1.0, fringe: float = 0.0) -> ArrayMesh:
	if _cache.has(key):
		return _cache[key]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var previous := PackedVector3Array()
	for level in sections.size():
		var section: Vector4 = sections[level]
		var ring := PackedVector3Array()
		for i in sides:
			var angle := TAU * (float(i) + 0.5) / float(sides)
			var x := sin(angle)
			var z := -cos(angle)
			var y := section.x
			# La naissance des cheveux remonte sur le front et descend sur la nuque.
			if level == 0:
				y -= fringe * z
			elif level == 1:
				y -= fringe * z * 0.27
			ring.append(Vector3(signf(x) * pow(absf(x), exponent) * section.y, y, section.w + signf(z) * pow(absf(z), exponent) * section.z))
		var center := Vector3(0, section.x, section.w)
		for i in sides:
			var j := (i + 1) % sides
			if level == 0:
				_triangle(vertices, normals, center, ring[j], ring[i])
			else:
				_triangle(vertices, normals, previous[i], previous[j], ring[j])
				_triangle(vertices, normals, previous[i], ring[j], ring[i])
			if level == sections.size() - 1:
				_triangle(vertices, normals, center, ring[i], ring[j])
		previous = ring
	return _store(key, vertices, normals)

# Un seul arceau courbe, dont les extrémités sont prises dans les écouteurs.
static func headband() -> ArrayMesh:
	if _cache.has("headband"):
		return _cache["headband"]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var previous := PackedVector3Array()
	const SEGMENTS := 14
	for i in SEGMENTS + 1:
		var angle := PI * float(i) / float(SEGMENTS)
		var direction := Vector3(cos(angle), sin(angle), 0)
		var section := PackedVector3Array([
			direction * 1.06 + Vector3.FORWARD, direction * 1.06 + Vector3.BACK,
			direction * 0.94 + Vector3.BACK, direction * 0.94 + Vector3.FORWARD
		])
		if i > 0:
			for j in 4:
				var k := (j + 1) % 4
				_triangle(vertices, normals, previous[j], previous[k], section[k])
				_triangle(vertices, normals, previous[j], section[k], section[j])
		previous = section
	return _store("headband", vertices, normals)

static func _store(key: String, vertices: PackedVector3Array, normals: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_cache[key] = mesh
	return mesh

static func _triangle(vertices: PackedVector3Array, normals: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Godot définit la face avant dans le sens horaire. Une normale par face
	# garde les arêtes lisibles sous l'éclairage du monde.
	var normal := (c - a).cross(b - a).normalized()
	vertices.append(a)
	vertices.append(b)
	vertices.append(c)
	normals.append(normal)
	normals.append(normal)
	normals.append(normal)

static func gem(large: bool = false) -> ArrayMesh:
	var key := "gem_large" if large else "gem"
	if _cache.has(key):
		return _cache[key]
	return profile(key, [
		Vector4(-0.94, 0.38, 0.38, 0), Vector4(-0.53, 0.88, 0.88, 0),
		Vector4(0, 1.04, 1.04, 0), Vector4(0.53, 0.88, 0.88, 0),
		Vector4(0.94, 0.38, 0.38, 0)
	], 10 if large else 8)

static func sleeve() -> ArrayMesh:
	if _cache.has("sleeve"):
		return _cache["sleeve"]
	return profile("sleeve", [
		Vector4(-0.50, 0.62, 0.62, 0), Vector4(-0.36, 0.97, 0.97, 0),
		Vector4(0.26, 1.07, 1.07, 0), Vector4(0.45, 0.83, 0.83, 0),
		Vector4(0.50, 0.54, 0.54, 0),
	])

static func cylinder(ratio: float, sides: int) -> ArrayMesh:
	var key := "cyl_%d_%.4f" % [sides, ratio]
	if _cache.has(key):
		return _cache[key]
	return profile(key, [Vector4(-0.5, 1, 1, 0), Vector4(0.5, ratio, ratio, 0)], sides)
