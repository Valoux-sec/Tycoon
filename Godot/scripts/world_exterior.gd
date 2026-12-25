extends "res://scripts/world_shell.gd"
## Extérieur, place, végétation et petit décor de devanture.

# ───────────────────────────── Extérieur ─────────────────────────────

func _first_mesh_instance(root: Node) -> MeshInstance3D:
	var stack: Array = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			return node as MeshInstance3D
		for child in node.get_children():
			stack.append(child)
	return null

func _relative_xf(root: Node3D, target: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var node: Node = target
	while node != null and node != root:
		if node is Node3D:
			xf = (node as Node3D).transform * xf
		node = node.get_parent()
	return xf

func _nature_record(pack: String, model_name: String) -> Dictionary:
	## Extrait un maillage Kenney normalisé (1 m de haut, centré au sol) avec ses matériaux
	## remappés par KenneyAssetLibrary : un seul mesh partagé pour tous les MultiMesh.
	var key := pack + ":" + model_name
	if _nature_cache.has(key):
		var cached: Dictionary = _nature_cache[key]
		return cached
	var wrapper := KN.fitted(pack, model_name, 0.0, 0.0, 1.0, 0.0)
	if wrapper == null:
		_nature_cache[key] = {}
		return {}
	var mi := _first_mesh_instance(wrapper)
	if mi == null or mi.mesh == null:
		wrapper.free()
		_nature_cache[key] = {}
		return {}
	var mesh: Mesh = mi.mesh
	var dup := mesh.duplicate() as Mesh
	if dup != null:
		if dup is ArrayMesh and mesh is ArrayMesh:
			# Les surcharges de matériaux sont portées par le MeshInstance dans KenneyAssetLibrary :
			# on les recopie sur une copie du mesh pour que le MultiMesh garde la palette du jeu.
			var am := dup as ArrayMesh
			for si in mesh.get_surface_count():
				var mat: Material = mi.get_active_material(si)
				if mat != null:
					am.surface_set_material(si, mat)
		mesh = dup
	var xf := _relative_xf(wrapper, mi)
	var bb := GlbFit.aabb_in_parent(wrapper)
	var rec := {
		"mesh": mesh,
		"xf": xf,
		"foot_w": maxf(bb.size.x, 0.001),
		"foot_d": maxf(bb.size.z, 0.001),
		"height": maxf(bb.size.y, 0.001),
	}
	wrapper.free()
	_nature_cache[key] = rec
	return rec

func _queue_nature(model_name: String, pos: Vector3, max_w: float, max_d: float, max_h: float, yaw_deg: float, cast_shadow: bool = true, pack: String = "nature") -> bool:
	## Place une instance de végétation dans le lot MultiMesh correspondant (modèle + ombre).
	## L'emprise est ajustée comme KenneyAssetLibrary.fitted (échelle uniforme, bas au sol).
	var rec := _nature_record(pack, model_name)
	if rec.is_empty():
		return false
	var fw := float(rec["foot_w"])
	var fd := float(rec["foot_d"])
	var rad := deg_to_rad(yaw_deg)
	var cw := absf(cos(rad)) * fw + absf(sin(rad)) * fd
	var cd := absf(sin(rad)) * fw + absf(cos(rad)) * fd
	var h := max_h
	if max_w > 0.0:
		h = minf(h, max_w / maxf(cw, 0.001))
	if max_d > 0.0:
		h = minf(h, max_d / maxf(cd, 0.001))
	h /= float(rec["height"])
	var basis := Basis(Vector3.UP, rad).scaled(Vector3.ONE * h)
	var base_xf: Transform3D = rec["xf"]
	var xf := Transform3D(basis, pos) * base_xf
	var key := pack + ":" + model_name + ("|shadow" if cast_shadow else "|flat")
	if not _nature_groups.has(key):
		var transforms: Array = []
		_nature_groups[key] = {
			"pack": pack,
			"model": model_name,
			"cast_shadow": cast_shadow,
			"transforms": transforms,
		}
	var group_transforms: Array = _nature_groups[key]["transforms"]
	group_transforms.append(xf)
	return true

func _flush_nature_multimeshes() -> void:
	## Crée un MultiMeshInstance3D par modèle : arbres et buissons projettent une ombre,
	## les fleurs (petites surfaces plates) n'en projettent pas.
	var ordered_keys := _nature_groups.keys()
	ordered_keys.sort()
	for key in ordered_keys:
		var group: Dictionary = _nature_groups[key]
		var rec := _nature_record(str(group["pack"]), str(group["model"]))
		if rec.is_empty():
			continue
		var transforms: Array = group["transforms"]
		if transforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var mesh_res: Mesh = rec["mesh"]
		mm.mesh = mesh_res
		mm.instance_count = transforms.size()
		for i in transforms.size():
			var xf: Transform3D = transforms[i]
			mm.set_instance_transform(i, xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "NatureMultiMesh_" + str(group["model"]) + ("_Shadow" if bool(group["cast_shadow"]) else "_Flat")
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(group["cast_shadow"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		exterior_root.add_child(mmi)
	_nature_groups.clear()

func _build_exterior() -> void:
	street_lamp_mat = PropFactory.unique_mat(Color(1.0, 0.84, 0.58), 0.1)
	# Carte épurée façon tycoon : un socle, un parvis, une placette et une végétation
	# Kenney (CC0) regroupée en MultiMesh (un seul appel de dessin par modèle).
	# Plus de rue, de trafic, de piétons, de skyline ni de décor dense.
	_nature_groups.clear()
	_build_clean_ground()
	_build_shop_forecourt()
	_build_sidewalks_and_curbs()
	_build_promenade_decor()
	_build_urban_furniture()
	_scatter_border_greenery()
	_build_garden_enhancements()
	_flush_nature_multimeshes()
	_apply_flat_shadow_policy(self)
	_build_ambient_animations()

func _build_clean_ground() -> void:
	## Socle diorama unique : tranche sombre, pelouse verte et plaque de béton du complexe.
	var board := PropFactory.box(exterior_root, Vector3(92.0, 0.62, 64.0), Vector3(-2.5, -0.43, 6.0), Color(0.06, 0.10, 0.17))
	board.name = "MapBoard"
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lawn := PropFactory.box(exterior_root, Vector3(91.2, 0.46, 63.2), Vector3(-2.5, -0.33, 6.0), Color(0.17, 0.47, 0.25))
	lawn.name = "MapLawn"
	lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Bandes de tonte ton sur ton : rythment la pelouse sans bruit visuel.
	for i in 11:
		var bx := -44.0 + float(i) * 8.0
		var band_col := Color(0.21, 0.53, 0.29) if i % 2 == 0 else Color(0.14, 0.43, 0.22)
		var band := PropFactory.box(exterior_root, Vector3(8.0, 0.02, 62.6), Vector3(bx, -0.095, 6.0), band_col)
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_sidewalks_and_curbs() -> void:
	## Trottoirs clairs à joints et bordures continues autour du complexe et des parcelles,
	## reliés au parvis de l'Accueil et au parvis des parkings/livraison.
	_add_sidewalk_run("ServiceSouth", -35.2, -6.90, -7.0, -5.88, ["s"], 1.85)
	_add_sidewalk_run("ParkingWest", -36.95, -6.90, -35.2, 5.70, ["w"], 1.9)
	_add_sidewalk_run("Parking1North", -35.2, 4.15, -21.10, 5.70, ["n"], 1.85)
	_add_sidewalk_run("Parking2West", -22.55, 5.70, -21.10, 13.80, ["w"], 1.9)
	_add_sidewalk_run("Parking2North", -21.10, 12.15, -7.15, 13.75, ["n"], 1.85)
	_add_sidewalk_run("East", 21.15, -4.15, 23.05, 29.85, ["e"], 1.9)
	_add_sidewalk_run("North", -7.15, 28.15, 21.15, 29.85, ["n"], 1.9)
	# Bouchon de bordure au coin nord-est (jonction East / North).
	var cap := PropFactory.box(exterior_root, Vector3(1.90, 0.18, 0.16), Vector3(22.10, -0.015, 29.77), SIDEWALK_CURB, Vector3.ZERO, null, "SidewalkCornerCapNE")
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_promenade_crossing()

func _add_sidewalk_run(run_name: String, x0: float, z0: float, x1: float, z1: float, curb_edges: Array, joint_step: float = 1.9) -> void:
	var w := x1 - x0
	var d := z1 - z0
	if w <= 0.01 or d <= 0.01:
		return
	var root := Node3D.new()
	root.name = "Sidewalk_" + run_name
	exterior_root.add_child(root)
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var slab := PropFactory.box(root, Vector3(w, 0.16, d), Vector3(cx, SIDEWALK_TOP - 0.08, cz), SIDEWALK_COL, Vector3.ZERO, null, "SidewalkSlab")
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var long_x := w >= d
	var long_len := w if long_x else d
	var short_len := d if long_x else w
	var long_center := cx if long_x else cz
	var short_center := cz if long_x else cx
	# Liseré pavé plus sombre le long des deux grands bords.
	for side in [-1.0, 1.0]:
		var band_len := maxf(0.2, long_len - 0.34)
		var band_off := float(side) * (short_len * 0.5 - 0.27)
		var band_pos := Vector3(long_center, SIDEWALK_TOP + 0.007, short_center + band_off) if long_x else Vector3(short_center + band_off, SIDEWALK_TOP + 0.007, long_center)
		var band_size := Vector3(band_len, 0.012, 0.10) if long_x else Vector3(0.10, 0.012, band_len)
		var band := PropFactory.box(root, band_size, band_pos, SIDEWALK_ALT, Vector3.ZERO, null, "SidewalkBand")
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Joints perpendiculaires réguliers.
	var pos_long := long_center - long_len * 0.5 + joint_step
	var joint_len := maxf(0.2, short_len - 0.42)
	while pos_long < long_center + long_len * 0.5 - 0.25:
		var jpos := Vector3(pos_long, SIDEWALK_TOP + 0.008, short_center) if long_x else Vector3(short_center, SIDEWALK_TOP + 0.008, pos_long)
		var jsize := Vector3(0.038, 0.012, joint_len) if long_x else Vector3(joint_len, 0.012, 0.038)
		var joint := PropFactory.box(root, jsize, jpos, SIDEWALK_JOINT, Vector3.ZERO, null, "SidewalkJoint")
		joint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pos_long += joint_step
	# Bordures demandées, légèrement au-dessus du trottoir.
	for raw_edge in curb_edges:
		var edge := str(raw_edge)
		var csize := Vector3.ZERO
		var cpos := Vector3.ZERO
		match edge:
			"n":
				csize = Vector3(w, 0.18, 0.16)
				cpos = Vector3(cx, -0.015, z0 + 0.08)
			"s":
				csize = Vector3(w, 0.18, 0.16)
				cpos = Vector3(cx, -0.015, z1 - 0.08)
			"w":
				csize = Vector3(0.16, 0.18, d)
				cpos = Vector3(x0 + 0.08, -0.015, cz)
			"e":
				csize = Vector3(0.16, 0.18, d)
				cpos = Vector3(x1 - 0.08, -0.015, cz)
		if csize == Vector3.ZERO:
			continue
		var curb := PropFactory.box(root, csize, cpos, SIDEWALK_CURB, Vector3.ZERO, null, "SidewalkCurb")
		curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _add_promenade_crossing() -> void:
	## Traversée piétonne à bandes claires sur l'allée qui mène à la placette.
	var root := Node3D.new()
	root.name = "PromenadeCrossing"
	exterior_root.add_child(root)
	var bar_col := Color(0.88, 0.87, 0.82)
	var bar_dark := Color(0.58, 0.56, 0.50)
	for i in 4:
		var z := -10.05 - float(i) * 0.52
		var bar := PropFactory.box(root, Vector3(2.18, 0.022, 0.28), Vector3(10.2, 0.050, z), bar_col, Vector3.ZERO, null, "CrossingBar_%d" % i)
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sx in [9.08, 11.32]:
		var edge := PropFactory.box(root, Vector3(0.07, 0.022, 2.2), Vector3(float(sx), 0.050, -10.83), bar_dark, Vector3.ZERO, null, "CrossingEdge")
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_urban_furniture() -> void:
	## Bancs, corbeilles, potelets et réverbères discrets le long des nouveaux trottoirs.
	_make_bench(Vector3(24.55, -0.10, 7.5), 90.0)
	_make_bench(Vector3(4.4, -0.10, 30.65), 0.0)
	_make_bench(Vector3(-28.6, -0.10, 6.55), 0.0)
	for bin_pos in [Vector3(22.55, SIDEWALK_TOP, 1.5), Vector3(18.2, SIDEWALK_TOP, 29.35), Vector3(-10.8, SIDEWALK_TOP, -6.38), Vector3(-21.82, SIDEWALK_TOP, 12.7)]:
		_make_litter_bin(bin_pos)
	for bx in [-34.4, -21.2, -7.8]:
		_make_bollard(Vector3(float(bx), SIDEWALK_TOP, -6.12))
	_make_street_lamp(23.55, 4.6, true, -0.10, -90.0)
	_make_street_lamp(23.55, 18.0, true, -0.10, -90.0)
	_make_street_lamp(8.5, 30.55, false, -0.10, 0.0)
	_make_street_lamp(-24.0, 6.45, false, -0.10, 0.0)

func _build_garden_enhancements() -> void:
	## Bosquets, massifs fleuris et bacs structurés à l'est, au nord et à l'arrière du complexe.
	var trees := [
		[31.5, 6.2, 0.86, 11], [36.0, 16.5, 0.95, 12], [30.0, 23.8, 0.88, 13], [38.5, 27.5, 0.92, 14],
		[16.5, 34.6, 0.88, 15], [-10.0, 34.0, 0.92, 16],
		[-42.5, 3.8, 0.90, 17], [-42.0, 17.5, 0.95, 18], [-30.0, 14.5, 0.86, 19], [-39.5, 23.5, 0.92, 20],
		[-27.5, 21.5, 0.88, 21], [-42.5, 29.5, 0.90, 22],
		# Lisière derrière le parking, en retrait du trottoir et des parcelles.
		[-9.8, 15.2, 0.76, 24], [-12.7, 15.6, 0.95, 25], [-11.5, 18.3, 0.82, 27],
	]
	for t in trees:
		_make_rounded_tree(Vector3(float(t[0]), -0.10, float(t[1])), float(t[2]), int(t[3]))
	_make_bush_cluster(-11.1, 14.55, 0.82, true)
	_make_bush_cluster(-9.85, 17.8, 0.94, true)
	_make_bush_cluster(-14.35, 15.15, 0.82, false)
	for p in [[24.2, -2.2, 1.1, 1.8], [24.2, 13.9, 1.1, 2.0], [24.2, 22.4, 1.1, 2.2], [-8.6, 16.6, 1.2, 2.6], [-8.6, 23.0, 1.2, 2.2]]:
		_make_planter_bed(Vector3(float(p[0]), -0.10, float(p[1])), float(p[2]), float(p[3]), 0.42, true)
	for fp in [[35.0, 8.5, 4.0, 2.6], [30.5, 18.6, 3.6, 2.4], [34.2, 22.4, 3.4, 2.2], [5.2, 33.6, 4.0, 2.4], [-13.0, 32.5, 3.8, 2.2], [19.0, 32.4, 3.2, 2.0], [-31.0, 10.5, 3.6, 2.2], [-38.0, 18.8, 4.2, 2.6], [-28.5, 25.5, 3.8, 2.4]]:
		_make_flower_patch(float(fp[0]), float(fp[1]), float(fp[2]), float(fp[3]))
	for b in [[27.2, 2.0, 0.85, true], [27.5, 11.2, 0.90, false], [33.4, 13.4, 0.92, true], [27.8, 19.8, 0.82, false], [25.9, 25.2, 0.85, true], [35.4, 2.6, 0.95, true], [39.5, 12.0, 0.85, false], [33.0, 31.0, 0.90, true], [-15.8, 30.9, 0.80, true], [-7.6, 32.6, 0.90, false], [1.2, 31.6, 0.82, true], [10.6, 33.6, 0.86, false], [20.6, 31.4, 0.85, true], [-24.5, 8.6, 0.85, true], [-34.0, 8.0, 0.82, false], [-43.8, 10.8, 0.90, true], [-34.2, 22.0, 0.92, true], [-24.0, 28.4, 0.85, false], [-43.6, 32.8, 0.90, true], [-35.2, 30.6, 0.85, true]]:
		_make_bush_cluster(float(b[0]), float(b[1]), float(b[2]), bool(b[3]))

func _build_ambient_animations() -> void:
	## Petites animations environnementales (fontaine, fanions, papillons, lucioles, feuilles).
	var old := exterior_root.get_node_or_null("WorldAnimations")
	if old != null:
		exterior_root.remove_child(old)
		old.queue_free()
	var anim := WORLD_ANIMATIONS.new()
	anim.name = "WorldAnimations"
	exterior_root.add_child(anim)
	anim.setup(Vector3(17.0, 0.0, -14.0), Vector3(12.9, 3.18, -9.0), Vector3(21.3, 3.18, -9.0))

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
	for p in [[-5.1, -6.15, 1.5, 0.7, 0.42], [12.5, -10.7, 1.8, 0.8, 0.46], [21.5, -10.7, 1.8, 0.8, 0.46], [12.5, -17.3, 1.8, 0.8, 0.46], [21.5, -17.3, 1.8, 0.8, 0.46], [23.4, -11.2, 1.4, 0.7, 0.42], [31.4, -11.2, 1.4, 0.7, 0.42]]:
		var on_esplanade: bool = float(p[1]) > -9.7 and float(p[0]) > -6.7 and float(p[0]) < 9.2
		_make_planter_bed(Vector3(float(p[0]), 0.03 if on_esplanade else -0.10, float(p[1])), float(p[2]), float(p[3]), float(p[4]), true)
	for fp in [[14.2, -20.2, 4.2, 2.4], [22.8, -20.0, 4.6, 2.4], [33.6, -7.6, 3.2, 3.0], [-14.0, -12.0, 3.6, 2.2], [-26.0, -12.5, 4.0, 2.4], [6.2, -13.0, 1.6, 3.0]]:
		_make_flower_patch(float(fp[0]), float(fp[1]), float(fp[2]), float(fp[3]))
	for b in [[12.2, -14.8, 0.9, true], [21.8, -13.6, 0.95, true], [17.0, -18.8, 0.8, false], [25.6, -17.6, 1.0, true], [8.2, -11.4, 0.8, true], [-8.5, -9.4, 0.8, false], [-13.55, -10.6, 0.9, true], [-24.5, -10.4, 0.95, false], [31.0, -18.2, 1.0, true], [36.0, -10.5, 0.9, true]]:
		_make_bush_cluster(float(b[0]), float(b[1]), float(b[2]), bool(b[3]))
	var front_trees := [[5.0, -15.8, 0.92, 0], [2.4, -13.6, 0.75, 4], [14.2, -22.4, 0.95, 2], [23.6, -22.6, 0.9, 3], [29.0, -12.0, 0.95, 4], [32.2, -5.6, 0.85, 5], [37.2, -14.5, 1.0, 6], [-10.5, -14.5, 0.9, 7], [-21.9, -16.5, 0.95, 8], [-29.0, -14.0, 0.9, 9], [-36.0, -18.5, 1.0, 10]]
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

func _scatter_border_greenery() -> void:
	## Arbres Kenney CC0 rares, uniquement sur les bordures de la pelouse, en MultiMesh.
	var trees := [
		[-38.0, -7.5, "tree_oak_dark", 3.6, 20.0],
		[-38.0, 10.0, "tree_detailed", 3.2, 140.0],
		[-38.0, 27.5, "tree_oak_dark", 3.9, 250.0],
		[24.2, -7.0, "tree_detailed", 3.3, 60.0],
		[24.2, 10.0, "tree_oak_dark", 3.8, 170.0],
		[24.2, 27.0, "tree_detailed", 3.4, 300.0],
		[-20.0, 31.2, "tree_fat", 3.2, 90.0],
		[-4.0, 31.2, "tree_oak_dark", 3.7, 210.0],
		[12.0, 31.2, "tree_detailed", 3.3, 0.0],
	]
	for t in trees:
		_queue_nature(str(t[2]), Vector3(float(t[0]), -0.10, float(t[1])), 2.8, 2.8, float(t[3]), float(t[4]), true)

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
	# Deux plantes en pot Kenney (CC0) de part et d'autre de la porte, rien de plus sur le parvis.
	for sx in [-1.92, 1.92]:
		var pot_pos := Vector3(float(sx), 0.045, -4.70)
		var pot := KN.fitted("furniture", "pottedPlant", 0.38, 0.38, 0.94, 34.0 * float(sx))
		if pot != null:
			pot.position = pot_pos
			exterior_root.add_child(pot)
		else:
			var fb := Node3D.new()
			fb.name = "DoorPlantFallback"
			fb.position = pot_pos
			exterior_root.add_child(fb)
			PropFactory.cyl(fb, 0.16, 0.13, 0.36, Vector3(0, 0.18, 0), Color(0.80, 0.82, 0.85), Vector3.ZERO, null, 12)
			PropFactory.sphere(fb, 0.24, Vector3(0, 0.56, 0), Color(0.24, 0.62, 0.34), Vector3(1.0, 1.2, 1.0))
	# Rampe unique en enrobé devant les parkings et la livraison (x -35,2..-6,9), collée au complexe
	var ramp := PropFactory.box(exterior_root, Vector3(28.3, 0.145, 1.95), Vector3(-21.05, -0.0275, -4.875), Color(0.25, 0.29, 0.36))
	ramp.name = "FallbackRamp"
	var ramp_yellow := Color(1.0, 0.80, 0.25)
	for ex in [-6.965, -35.135]:
		PropFactory.box(exterior_root, Vector3(0.14, 0.012, 1.95), Vector3(float(ex), 0.051, -4.875), ramp_yellow)
	PropFactory.box(exterior_root, Vector3(28.3, 0.012, 0.12), Vector3(-21.05, 0.051, -5.79), ramp_yellow)

func _make_planter_bed(pos: Vector3, w: float, d: float, h: float, flowers: bool = true) -> void:
	var root := Node3D.new()
	root.position = pos
	exterior_root.add_child(root)
	var bed_body := PropFactory.box(root, Vector3(w, h, d), Vector3(0, h * 0.5, 0), Color(0.58, 0.61, 0.65))
	var bed_rim := PropFactory.box(root, Vector3(w + 0.08, 0.07, d + 0.08), Vector3(0, h + 0.005, 0), Color(0.72, 0.75, 0.78))
	var bed_soil := PropFactory.box(root, Vector3(w - 0.14, 0.05, d - 0.14), Vector3(0, h + 0.025, 0), Color(0.24, 0.17, 0.12))
	for bed_part in [bed_body, bed_rim, bed_soil]:
		(bed_part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng_p := RandomNumberGenerator.new()
	rng_p.seed = int(pos.x * 173.0 + pos.z * 91.0) + 7
	# Les bacs du fond sont allongés sur Z, ceux du parvis sur X.
	var length := maxf(w, d)
	var width := minf(w, d)
	var count := maxi(2, roundi(length / 0.45))
	var bush_names := ["plant_bushDetailed", "plant_bushLargeTriangle", "plant_bushTriangle", "plant_bushLarge"]
	var bush_cols := [Color(0.20, 0.54, 0.28), Color(0.27, 0.64, 0.33), Color(0.34, 0.71, 0.38)]
	for i in count:
		var along := lerpf(-length * 0.5 + 0.25, length * 0.5 - 0.25, float(i) / float(count - 1))
		var across := rng_p.randf_range(-width * 0.13, width * 0.13)
		var bx := along if w >= d else across
		var bz := across if w >= d else along
		if not _queue_nature(str(bush_names[i % bush_names.size()]), pos + Vector3(bx, h + 0.025, bz), width * 0.95, width * 0.95, 0.69, rng_p.randf_range(0.0, 360.0), true):
			PropFactory.sphere(root, 0.24, Vector3(bx, h + 0.22, bz), bush_cols[i % 3], Vector3(1.0, 0.82, 0.95))
		if flowers:
			for j in 2:
				var fname := str(["flower_yellowB", "flower_redB", "flower_purpleB", "flower_redA"][(i + j) % 4])
				var fl_h := rng_p.randf_range(0.34, 0.46)
				var fl_yaw := rng_p.randf_range(0.0, 360.0)
				var fx := bx + rng_p.randf_range(-0.18, 0.18)
				var fz := bz + rng_p.randf_range(-0.18, 0.18)
				if not _queue_nature(fname, pos + Vector3(fx, h + 0.02, fz), 0.0, 0.0, fl_h, fl_yaw, false):
					var fc: Color = [Color(1.0, 0.86, 0.35), Color(0.98, 0.56, 0.68), Color(0.96, 0.96, 0.92), Color(0.78, 0.56, 0.96)][(i + j) % 4]
					PropFactory.sphere(root, 0.045, Vector3(fx, h + fl_h, fz), fc)

func _make_bush_cluster(x: float, z: float, sc: float, flowers: bool = false) -> void:
	## Bosquet de 3 buissons Kenney (Nature Kit) et fleurs sauvages optionnelles.
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = int(x * 131.0 + z * 57.0) + 3
	var names := ["plant_bushDetailed", "plant_bushLargeTriangle", "plant_bushTriangle", "plant_bushLarge"]
	var placed := false
	for i in 3:
		var ox := rng_b.randf_range(-0.42, 0.42) * sc
		var oz := rng_b.randf_range(-0.42, 0.42) * sc
		var bush_h := rng_b.randf_range(0.58, 0.84) * sc
		var bush_yaw := rng_b.randf_range(0.0, 360.0)
		if _queue_nature(str(names[i % names.size()]), Vector3(x + ox, -0.08, z + oz), 0.0, 0.0, bush_h, bush_yaw, true):
			placed = true
		if flowers and i == 0:
			for j in 3:
				var fl_yaw := rng_b.randf_range(0.0, 360.0)
				var fx := x + rng_b.randf_range(-0.40, 0.40) * sc
				var fz := z + rng_b.randf_range(-0.40, 0.40) * sc
				if _queue_nature(str(["flower_redB", "flower_yellowB", "flower_purpleB"][j]), Vector3(fx, -0.07, fz), 0.0, 0.0, 0.36 * sc, fl_yaw, false):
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

func _make_rounded_tree(pos: Vector3, sc: float = 1.0, variant: int = 0) -> Node3D:
	## Arbres Kenney (CC0) sur la promenade, regroupés en MultiMesh ; échelle uniforme et
	## emprise limitée. Les arbres restent purement visuels, sans collision ni obstacle de grille.
	var root := Node3D.new()
	root.name = "RoundTree"
	root.position = pos
	exterior_root.add_child(root)
	var v := absi(variant)
	var species := ["tree_oak", "tree_detailed", "tree_default", "tree_fat", "tree_oak_dark", "tree_thin", "tree_blocks", "tree_plateau"]
	var tree_name := str(species[v % species.size()])
	var tree_h := (3.55 + 0.28 * float(v % 3)) * sc
	if _queue_nature(tree_name, pos, 2.8 * sc, 2.8 * sc, tree_h, float((v * 53) % 360), true):
		return root
	# Repli procédural si les GLB Kenney manquent.
	PropFactory.cyl(root, 0.14 * sc, 0.20 * sc, 1.4 * sc, Vector3(0, 0.7 * sc, 0), Color(0.40, 0.27, 0.16), Vector3.ZERO, null, 9)
	PropFactory.sphere(root, 0.86 * sc, Vector3(0, 2.0 * sc, 0), Color(0.27, 0.62, 0.33), Vector3(1.0, 0.85, 1.0))
	PropFactory.sphere(root, 0.64 * sc, Vector3(0.42 * sc, 2.45 * sc, 0.1 * sc), Color(0.33, 0.70, 0.37), Vector3(1.0, 0.85, 1.0))
	PropFactory.sphere(root, 0.54 * sc, Vector3(-0.35 * sc, 2.35 * sc, -0.15 * sc), Color(0.36, 0.74, 0.40), Vector3(1.0, 0.85, 1.0))
	return root

func _make_street_lamp(x: float, z: float, south: bool = false, base_y: float = 0.043, yaw_deg: float = 0.0) -> void:
	## Réverbère urbain : mât fonte, bras cintré, lanterne à vitrage chaud et source omni.
	var dir := 1.0 if south else -1.0
	var root := Node3D.new()
	root.position = Vector3(x, base_y, z)
	root.rotation_degrees.y = yaw_deg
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
	# Le verre déborde du capot pour que la lumière soit visible en plongée.
	PropFactory.box(root, Vector3(0.43, 0.13, 0.33), Vector3(0, 4.19, 1.02 * dir), Color.WHITE, Vector3.ZERO, street_lamp_mat)
	PropFactory.box(root, Vector3(0.36, 0.025, 0.26), Vector3(0, 4.114, 1.02 * dir), metal_l)
	var l := OmniLight3D.new()
	l.position = Vector3(0, 4.02, 1.02 * dir)
	l.light_color = Color(1.0, 0.82, 0.56)
	l.omni_range = 10.5
	l.omni_attenuation = 1.15
	l.light_energy = 0.0
	l.shadow_enabled = false
	root.add_child(l)
	street_lights.append(l)

func _make_bench(pos: Vector3, yaw_deg: float = 0.0) -> void:
	## Banc de promenade en lattes de bois, 100 % procédural sobre (sans asset APK).
	## Décor sans collision, hors de la grille logique et du trajet d'entrée.
	var root := Node3D.new()
	root.name = "PlazaBench"
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	exterior_root.add_child(root)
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

func _make_litter_bin(pos: Vector3, yaw_deg: float = 0.0) -> Node3D:
	## Corbeille urbaine sobre : caisson métallique, bague d'accent et chapeau ajouré.
	var root := Node3D.new()
	root.name = "LitterBin"
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	exterior_root.add_child(root)
	var body := Color(0.16, 0.21, 0.27)
	var metal := Color(0.46, 0.51, 0.56)
	PropFactory.cyl(root, 0.21, 0.24, 0.68, Vector3(0, 0.36, 0), body, Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.25, 0.25, 0.055, Vector3(0, 0.73, 0), metal, Vector3.ZERO, null, 14)
	PropFactory.cyl(root, 0.19, 0.19, 0.035, Vector3(0, 0.752, 0), Color(0.06, 0.08, 0.11), Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.238, 0.238, 0.055, Vector3(0, 0.48, 0), COL_ACCENT.darkened(0.12), Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.26, 0.27, 0.045, Vector3(0, 0.022, 0), Color(0.12, 0.15, 0.19), Vector3.ZERO, null, 12)
	return root

func _make_bollard(pos: Vector3, accent: Color = Color(0.96, 0.68, 0.22)) -> Node3D:
	## Potelet de bordure avec bague réfléchissante, hors collisions de grille.
	var root := Node3D.new()
	root.name = "Bollard"
	root.position = pos
	exterior_root.add_child(root)
	var metal := Color(0.18, 0.22, 0.27)
	PropFactory.cyl(root, 0.12, 0.14, 0.06, Vector3(0, 0.03, 0), metal, Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.07, 0.09, 0.58, Vector3(0, 0.35, 0), Color(0.23, 0.27, 0.33), Vector3.ZERO, null, 12)
	PropFactory.cyl(root, 0.082, 0.082, 0.075, Vector3(0, 0.56, 0), accent, Vector3.ZERO, PropFactory.mat(accent, 0.35, 0.45), 12)
	PropFactory.sphere(root, 0.085, Vector3(0, 0.67, 0), Color(0.20, 0.24, 0.29), Vector3(1.0, 0.7, 1.0))
	return root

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
		if _queue_nature(str(flower_names[i % flower_names.size()]), Vector3(fx, -0.066, fz), 0.0, 0.0, rng_f.randf_range(0.30, 0.46), rng_f.randf_range(0.0, 360.0), false):
			placed = true
	for i in 4:
		var bx := x + rng_f.randf_range(-w * 0.34, w * 0.34)
		var bz := z + rng_f.randf_range(-d * 0.34, d * 0.34)
		if _queue_nature("plant_bushTriangle" if i % 2 == 0 else "plant_bushLargeTriangle", Vector3(bx, -0.066, bz), 0.0, 0.0, rng_f.randf_range(0.32, 0.46), rng_f.randf_range(0.0, 360.0), true):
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
