extends "res://scripts/rooms/room_module.gd"
## Bureau. Les meubles fixes longent le mur du fond. Le centre reste accessible.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var wall: Color = look.get("wall", Color(0.66, 0.72, 0.76))
	var trim: Color = look.get("trim", accent)
	var off_wood := Color(0.54, 0.42, 0.30)
	var brass := Color(0.80, 0.63, 0.36)
	world._flat_box(root, Vector3(12.4, 0.52, 0.05), Vector3(0, 0.40, 3.70), off_wood.darkened(0.08), null, "OfficeWainscot")
	world._flat_box(root, Vector3(12.4, 0.07, 0.08), Vector3(0, 0.70, 3.67), off_wood.lightened(0.10), null, "OfficeWainscotRail")
	world._flat_box(root, Vector3(12.4, 0.06, 0.06), Vector3(0, 0.16, 3.68), wall.darkened(0.22), null, "OfficeBaseboard")
	# Panneau d'affichage à l'ouest du passage nord.
	world._add_wall_panel(root, -3.4, 1.22, 2.5, 0.70, Color(0.58, 0.48, 0.34), off_wood.darkened(0.30), "OfficePinBoard", 3.66)
	var paper_cols := [Color(0.84, 0.82, 0.72), Color(0.72, 0.78, 0.82), Color(0.82, 0.74, 0.64), Color(0.75, 0.80, 0.72), Color(0.80, 0.76, 0.82)]
	for i in 5:
		var px := -4.35 + float(i) * 0.46
		var py := 1.22 + (0.07 if i % 2 == 0 else -0.05)
		world._flat_box(root, Vector3(0.33, 0.40, 0.022), Vector3(px, py, 3.612), paper_cols[i], null, "OfficePaper_%d" % i, Vector3(0, 0, -4.0 + float(i % 3) * 4.0))
	for sx in [-1.0, 1.0]:
		PropFactory.cyl(root, 0.035, 0.035, 0.045, Vector3(-3.4 + float(sx) * 1.16, 1.55, 3.60), brass, Vector3(90, 0, 0), null, 10, "OfficePinBoardClip")
	# Fenêtre du mur nord, à l'est du passage.
	world._add_wall_panel(root, 3.3, 1.12, 2.9, 0.84, Color(0.17, 0.20, 0.23), off_wood.darkened(0.32), "OfficeWindow", 3.66)
	var office_glass := PropFactory.mat(Color(0.56, 0.70, 0.80), 0.22, 0.12)
	for i in 2:
		world._flat_box(root, Vector3(1.30, 0.68, 0.03), Vector3(2.66 + float(i) * 1.30, 1.12, 3.61), Color.WHITE, office_glass, "OfficeWindowPane_%d" % i)
	world._flat_box(root, Vector3(0.05, 0.74, 0.05), Vector3(3.31, 1.12, 3.58), Color(0.16, 0.18, 0.20), null, "OfficeWindowMullion")
	world._flat_box(root, Vector3(2.72, 0.045, 0.05), Vector3(3.3, 1.12, 3.58), Color(0.16, 0.18, 0.20), null, "OfficeWindowBar")
	world._flat_box(root, Vector3(2.96, 0.07, 0.16), Vector3(3.3, 0.68, 3.62), off_wood.lightened(0.04), null, "OfficeWindowSill")
	# Crédence décalée à l'est pour dégager le milieu du mur nord (ouverture de passage).
	world._make_back_console(root, 2.35, 3.36, 2.25, 0.50, 0.78, off_wood.darkened(0.18), off_wood.lightened(0.12), trim, "OfficeCredenza")
	for i in 4:
		PropFactory.box(root, Vector3(0.16, 0.26, 0.22), Vector3(1.68 + float(i) * 0.22, 1.03, 3.36), Color(0.24, 0.34, 0.42).lightened(0.04 * float(i)), Vector3.ZERO, null, "OfficeFolder_%d" % i)
	# Lampe de crédence et téléphone.
	_add_table_lamp(root, Vector3(3.12, 1.02, 3.34), brass, Color(1.0, 0.86, 0.62), "OfficeCredenzaLamp")
	PropFactory.box(root, Vector3(0.22, 0.08, 0.26), Vector3(2.70, 1.05, 3.32), Color(0.16, 0.18, 0.21), Vector3(0, -8, 0), null, "OfficeDeskPhone")
	PropFactory.box(root, Vector3(0.17, 0.025, 0.10), Vector3(2.67, 1.10, 3.30), Color(0.74, 0.80, 0.78), Vector3(0, -8, 0), PropFactory.mat(Color(0.74, 0.80, 0.78), 0.2, 0.3), "OfficeDeskPhoneScreen")
	# Cadres de diplômes et horloge murale, hors ouverture centrale.
	_add_wall_frame(world, root, Vector3(-5.55, 1.34, 3.66), 0.66, 0.48, Color(0.86, 0.84, 0.76), off_wood.darkened(0.35), "OfficeCertificateA")
	_add_wall_frame(world, root, Vector3(-5.55, 0.86, 3.66), 0.66, 0.34, Color(0.80, 0.84, 0.82), off_wood.darkened(0.35), "OfficeCertificateB")
	PropFactory.cyl(root, 0.21, 0.21, 0.045, Vector3(-1.65, 1.42, 3.665), Color(0.18, 0.20, 0.22), Vector3(90, 0, 0), null, 18, "OfficeClockRim")
	PropFactory.cyl(root, 0.172, 0.172, 0.014, Vector3(-1.65, 1.42, 3.638), Color(0.90, 0.88, 0.82), Vector3(90, 0, 0), null, 18, "OfficeClockFace")
	world._flat_box(root, Vector3(0.022, 0.12, 0.018), Vector3(-1.65, 1.47, 3.622), Color(0.14, 0.15, 0.17), null, "OfficeClockHandA")
	world._flat_box(root, Vector3(0.085, 0.022, 0.018), Vector3(-1.61, 1.42, 3.622), Color(0.14, 0.15, 0.17), null, "OfficeClockHandB")

func build_decor(world, root: Node3D, _accent: Color) -> void:
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.80), Color(0.26, 0.64, 0.36), 0.88, 1)
	world._place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.58, 1.86, 180.0, Vector3(6.10, 0.12, 2.95))

func accent_light_positions() -> Array:
	return [Vector3(-5.0, 2.10, 2.05), Vector3(4.45, 2.10, 2.10), Vector3(-2.45, 2.05, -2.35)]

func _add_wall_frame(world, root: Node3D, pos: Vector3, w: float, h: float, fill: Color, frame: Color, node_name: String) -> void:
	world._flat_box(root, Vector3(w + 0.09, h + 0.09, 0.045), pos, frame, null, node_name + "_Frame")
	world._flat_box(root, Vector3(w, h, 0.055), pos + Vector3(0, 0, -0.012), fill, null, node_name)
	world._flat_box(root, Vector3(w * 0.72, 0.022, 0.060), pos + Vector3(0, h * 0.20, -0.014), Color(0.32, 0.36, 0.40), null, node_name + "_LineA")
	world._flat_box(root, Vector3(w * 0.54, 0.020, 0.060), pos + Vector3(-0.03, h * 0.02, -0.014), Color(0.42, 0.46, 0.48), null, node_name + "_LineB")
	PropFactory.cyl(root, 0.055, 0.055, 0.02, pos + Vector3(w * 0.24, h * 0.25, -0.025), Color(0.76, 0.58, 0.28), Vector3(90, 0, 0), null, 12, node_name + "_Seal")

func _add_table_lamp(root: Node3D, pos: Vector3, metal: Color, shade: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.085, 0.10, 0.035, pos + Vector3(0, 0.018, 0), metal, Vector3.ZERO, null, 12, node_name + "_Base")
	PropFactory.cyl(root, 0.018, 0.022, 0.26, pos + Vector3(0, 0.16, 0), metal, Vector3.ZERO, null, 8, node_name + "_Stem")
	PropFactory.cyl(root, 0.09, 0.16, 0.20, pos + Vector3(0, 0.37, 0), Color.WHITE, Vector3.ZERO, PropFactory.mat(shade, 0.9, 0.35), 14, node_name + "_Shade")
	PropFactory.cyl(root, 0.08, 0.08, 0.02, pos + Vector3(0, 0.475, 0), metal, Vector3.ZERO, null, 10, node_name + "_Finial")
