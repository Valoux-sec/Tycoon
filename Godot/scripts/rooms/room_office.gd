extends "res://scripts/rooms/room_module.gd"
## Bureau : boiseries, panneau d'affichage, fenêtre, crédence et dossiers, complétés par
## un coin salon, des classeurs, une bibliothèque basse et des objets de travail.
## Les milieux de murs nord/sud (x ≈ 0) et est/ouest (z ≈ 0) restent libres pour
## les ouvertures de passage entre pièces.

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
	_add_table_lamp(world, root, Vector3(3.12, 1.02, 3.34), brass, Color(1.0, 0.86, 0.62), "OfficeCredenzaLamp")
	PropFactory.box(root, Vector3(0.22, 0.08, 0.26), Vector3(2.70, 1.05, 3.32), Color(0.16, 0.18, 0.21), Vector3(0, -8, 0), null, "OfficeDeskPhone")
	PropFactory.box(root, Vector3(0.17, 0.025, 0.10), Vector3(2.67, 1.10, 3.30), Color(0.74, 0.80, 0.78), Vector3(0, -8, 0), PropFactory.mat(Color(0.74, 0.80, 0.78), 0.2, 0.3), "OfficeDeskPhoneScreen")
	# Cadres de diplômes et horloge murale, hors ouverture centrale.
	_add_wall_frame(world, root, Vector3(-5.55, 1.34, 3.66), 0.66, 0.48, Color(0.86, 0.84, 0.76), off_wood.darkened(0.35), "OfficeCertificateA")
	_add_wall_frame(world, root, Vector3(-5.55, 0.86, 3.66), 0.66, 0.34, Color(0.80, 0.84, 0.82), off_wood.darkened(0.35), "OfficeCertificateB")
	PropFactory.cyl(root, 0.21, 0.21, 0.045, Vector3(-1.65, 1.42, 3.665), Color(0.18, 0.20, 0.22), Vector3(90, 0, 0), null, 18, "OfficeClockRim")
	PropFactory.cyl(root, 0.172, 0.172, 0.014, Vector3(-1.65, 1.42, 3.638), Color(0.90, 0.88, 0.82), Vector3(90, 0, 0), null, 18, "OfficeClockFace")
	world._flat_box(root, Vector3(0.022, 0.12, 0.018), Vector3(-1.65, 1.47, 3.622), Color(0.14, 0.15, 0.17), null, "OfficeClockHandA")
	world._flat_box(root, Vector3(0.085, 0.022, 0.018), Vector3(-1.61, 1.42, 3.622), Color(0.14, 0.15, 0.17), null, "OfficeClockHandB")
	# Conduit et prises murales discrets.
	world._flat_box(root, Vector3(3.4, 0.03, 0.03), Vector3(2.2, 0.74, 3.66), Color(0.80, 0.82, 0.82), null, "OfficeCableTrunk")
	for i in 3:
		PropFactory.box(root, Vector3(0.12, 0.08, 0.025), Vector3(1.15 + float(i) * 0.9, 0.34, 3.64), Color(0.86, 0.86, 0.82), Vector3.ZERO, null, "OfficeSocket_%d" % i)
	world._floor_paint(root, 5.6, 0.10, 0.0, -3.25, trim.darkened(0.35), "OfficeFloorLineS")

func build_decor(world, root: Node3D, accent: Color) -> void:
	var trim: Color = look_trim(accent)
	var off_wood := Color(0.54, 0.42, 0.30)
	var brass := Color(0.80, 0.63, 0.36)
	world._make_room_rug(root, Vector3(0.0, 0, -1.55), 4.4, 2.0, accent.darkened(0.46), accent.lightened(0.28))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.80), Color(0.26, 0.64, 0.36), 0.88, 1)
	world._place_kenney_fit(root, "furniture", "bookcaseClosed", 1.05, 0.58, 1.86, 180.0, Vector3(6.10, 0.12, 2.95))
	# Bibliothèque basse sous le panneau d'affichage, avec classeurs et globe.
	PropFactory.box(root, Vector3(1.80, 0.62, 0.40), Vector3(-3.4, 0.44, 3.36), off_wood.darkened(0.16), Vector3.ZERO, null, "OfficeLowCabinet")
	PropFactory.box(root, Vector3(1.88, 0.055, 0.46), Vector3(-3.4, 0.775, 3.35), off_wood.lightened(0.12), Vector3.ZERO, null, "OfficeLowCabinetTop")
	for i in 3:
		var dx := -4.0 + float(i) * 0.60
		world._flat_box(root, Vector3(0.50, 0.42, 0.025), Vector3(dx, 0.42, 3.145), off_wood.lightened(0.06), null, "OfficeLowCabinetDoor_%d" % i)
		PropFactory.sphere(root, 0.032, Vector3(dx + 0.17, 0.45, 3.12), brass, Vector3.ONE, null, "OfficeLowCabinetKnob_%d" % i, 10, 6)
	for i in 5:
		var bc: Color = [Color(0.20, 0.32, 0.46), Color(0.62, 0.28, 0.24), Color(0.28, 0.44, 0.34), Color(0.74, 0.62, 0.34), Color(0.34, 0.36, 0.42)][i]
		PropFactory.box(root, Vector3(0.075, 0.24, 0.21), Vector3(-4.08 + float(i) * 0.11, 0.925, 3.31), bc, Vector3(0, 0, float(i % 2) * 3.0), null, "OfficeBinder_%d" % i)
	_add_globe(root, Vector3(-2.76, 0.80, 3.31), brass, Color(0.25, 0.48, 0.60))
	# Classeurs métalliques le long du mur ouest, hors passage.
	for i in 2:
		_add_filing_cabinet(world, root, Vector3(-6.18, 0.12, 2.45 if i == 0 else -1.85), Color(0.46, 0.50, 0.54), Color(0.70, 0.72, 0.72), "OfficeFiling_%d" % i)
	# Coin salon au sud-ouest : fauteuil, table basse et lampe.
	_add_armchair(world, root, Vector3(-4.55, 0.12, -2.55), 15.0, Color(0.30, 0.40, 0.50), Color(0.22, 0.30, 0.38), off_wood, "OfficeArmchair")
	_add_side_table(world, root, Vector3(-3.38, 0.12, -2.68), off_wood.darkened(0.10), Color(0.76, 0.62, 0.40), "OfficeSideTable")
	PropFactory.box(root, Vector3(0.24, 0.035, 0.18), Vector3(-3.36, 0.60, -2.66), Color(0.28, 0.42, 0.54), Vector3(0, 14, 0), null, "OfficeMagazineA")
	PropFactory.box(root, Vector3(0.22, 0.030, 0.17), Vector3(-3.39, 0.632, -2.68), Color(0.82, 0.80, 0.72), Vector3(0, -8, 0), null, "OfficeMagazineB")
	_add_table_lamp(world, root, Vector3(-3.42, 0.58, -2.72), brass, Color(1.0, 0.84, 0.58), "OfficeSideLamp")
	# Siège de bureau devant le poste central, corbeille et lampe sur pied.
	_add_task_chair(world, root, Vector3(-0.05, 0.12, -1.18), Color(0.22, 0.30, 0.40), Color(0.14, 0.16, 0.19), "OfficeDeskChair")
	_add_floor_lamp(world, root, Vector3(-1.48, 0.12, 3.02), Color(0.20, 0.22, 0.25), Color(1.0, 0.86, 0.62), "OfficeFloorLamp")
	PropFactory.cyl(root, 0.14, 0.11, 0.34, Vector3(1.12, 0.29, -0.92), Color(0.22, 0.26, 0.30), Vector3.ZERO, null, 12, "OfficeWasteBin")
	PropFactory.cyl(root, 0.12, 0.12, 0.02, Vector3(1.12, 0.47, -0.92), Color(0.12, 0.14, 0.17), Vector3.ZERO, null, 12, "OfficeWasteBinRim")
	for i in 2:
		PropFactory.sphere(root, 0.055, Vector3(1.10 + float(i) * 0.045, 0.455, -0.94), Color(0.86, 0.84, 0.78), Vector3(1.0, 0.55, 1.0), null, "OfficePaperBall_%d" % i, 8, 5)
	# Plantes de bureau supplémentaires aux coins, hors axes de passage.
	world._place_sculta_plant(root, Vector3(-1.35, 0.12, -2.95), Color(0.24, 0.60, 0.38), 0.72, 0)
	world._place_sculta_plant(root, Vector3(3.95, 0.12, -2.62), Color(0.30, 0.66, 0.42), 0.62, 2)
	# Petits classeurs et bacs à courrier sur le côté sud-est du mur nord.
	_add_mail_sorter(world, root, Vector3(4.86, 0.12, 3.30), off_wood.darkened(0.20), Color(0.80, 0.82, 0.80))

func accent_light_positions() -> Array:
	return [Vector3(-5.0, 2.10, 2.05), Vector3(4.45, 2.10, 2.10), Vector3(-2.45, 2.05, -2.35)]

func look_trim(accent: Color) -> Color:
	return accent

func _add_wall_frame(world, root: Node3D, pos: Vector3, w: float, h: float, fill: Color, frame: Color, node_name: String) -> void:
	world._flat_box(root, Vector3(w + 0.09, h + 0.09, 0.045), pos, frame, null, node_name + "_Frame")
	world._flat_box(root, Vector3(w, h, 0.055), pos + Vector3(0, 0, -0.012), fill, null, node_name)
	world._flat_box(root, Vector3(w * 0.72, 0.022, 0.060), pos + Vector3(0, h * 0.20, -0.014), Color(0.32, 0.36, 0.40), null, node_name + "_LineA")
	world._flat_box(root, Vector3(w * 0.54, 0.020, 0.060), pos + Vector3(-0.03, h * 0.02, -0.014), Color(0.42, 0.46, 0.48), null, node_name + "_LineB")
	PropFactory.cyl(root, 0.055, 0.055, 0.02, pos + Vector3(w * 0.24, h * 0.25, -0.025), Color(0.76, 0.58, 0.28), Vector3(90, 0, 0), null, 12, node_name + "_Seal")

func _add_globe(root: Node3D, base_pos: Vector3, brass: Color, ocean: Color) -> void:
	PropFactory.cyl(root, 0.10, 0.12, 0.045, base_pos + Vector3(0, 0.022, 0), brass, Vector3.ZERO, null, 14, "OfficeGlobeBase")
	PropFactory.cyl(root, 0.024, 0.030, 0.10, base_pos + Vector3(0, 0.095, 0), brass, Vector3.ZERO, null, 10, "OfficeGlobeStem")
	PropFactory.sphere(root, 0.15, base_pos + Vector3(0, 0.26, 0), ocean, Vector3.ONE, PropFactory.mat(ocean, 0.12, 0.42), "OfficeGlobe", 20, 12)
	PropFactory.cyl(root, 0.17, 0.17, 0.018, base_pos + Vector3(0, 0.26, 0), brass, Vector3(0, 0, 24), null, 18, "OfficeGlobeMeridian")
	PropFactory.sphere(root, 0.055, base_pos + Vector3(-0.06, 0.31, 0.10), Color(0.32, 0.56, 0.36), Vector3(1.4, 0.8, 0.5), null, "OfficeGlobeLandA", 10, 6)
	PropFactory.sphere(root, 0.045, base_pos + Vector3(0.07, 0.22, 0.09), Color(0.36, 0.58, 0.38), Vector3(0.9, 1.2, 0.5), null, "OfficeGlobeLandB", 10, 6)

func _add_table_lamp(world, root: Node3D, pos: Vector3, metal: Color, shade: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.085, 0.10, 0.035, pos + Vector3(0, 0.018, 0), metal, Vector3.ZERO, null, 12, node_name + "_Base")
	PropFactory.cyl(root, 0.018, 0.022, 0.26, pos + Vector3(0, 0.16, 0), metal, Vector3.ZERO, null, 8, node_name + "_Stem")
	PropFactory.cyl(root, 0.09, 0.16, 0.20, pos + Vector3(0, 0.37, 0), Color.WHITE, Vector3.ZERO, PropFactory.mat(shade, 0.9, 0.35), 14, node_name + "_Shade")
	PropFactory.cyl(root, 0.08, 0.08, 0.02, pos + Vector3(0, 0.475, 0), metal, Vector3.ZERO, null, 10, node_name + "_Finial")

func _add_filing_cabinet(world, root: Node3D, pos: Vector3, body: Color, top: Color, node_name: String) -> void:
	PropFactory.box(root, Vector3(0.56, 1.26, 0.72), pos + Vector3(0, 0.63, 0), body, Vector3.ZERO, null, node_name + "_Body")
	PropFactory.box(root, Vector3(0.60, 0.05, 0.76), pos + Vector3(0, 1.275, 0), top, Vector3.ZERO, null, node_name + "_Top")
	for i in 3:
		var dy := 0.24 + float(i) * 0.36
		world._flat_box(root, Vector3(0.025, 0.29, 0.62), pos + Vector3(0.292, dy, 0), body.lightened(0.10), null, "%s_Drawer_%d" % [node_name, i])
		PropFactory.box(root, Vector3(0.035, 0.035, 0.22), pos + Vector3(0.31, dy + 0.05, 0), top, Vector3.ZERO, null, "%s_Handle_%d" % [node_name, i])
		PropFactory.box(root, Vector3(0.015, 0.09, 0.14), pos + Vector3(0.315, dy - 0.02, 0), Color(0.86, 0.84, 0.74), Vector3.ZERO, null, "%s_Label_%d" % [node_name, i])
	PropFactory.box(root, Vector3(0.40, 0.07, 0.28), pos + Vector3(-0.02, 1.335, 0.02), Color(0.78, 0.74, 0.62), Vector3(0, 8, 0), null, node_name + "_Folder")

func _add_armchair(world, root: Node3D, pos: Vector3, yaw_deg: float, fabric: Color, cushion: Color, wood: Color, node_name: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	PropFactory.box(holder, Vector3(0.92, 0.24, 0.82), Vector3(0, 0.36, 0), cushion, Vector3.ZERO, null, node_name + "_Seat")
	PropFactory.box(holder, Vector3(0.96, 0.62, 0.20), Vector3(0, 0.72, -0.34), fabric, Vector3(-8, 0, 0), null, node_name + "_Back")
	for sx in [-1.0, 1.0]:
		PropFactory.box(holder, Vector3(0.17, 0.44, 0.82), Vector3(float(sx) * 0.47, 0.56, 0.0), fabric.darkened(0.06), Vector3.ZERO, null, node_name + "_Arm")
		for sz in [-1.0, 1.0]:
			PropFactory.box(holder, Vector3(0.09, 0.22, 0.09), Vector3(float(sx) * 0.36, 0.11, float(sz) * 0.29), wood.darkened(0.25), Vector3.ZERO, null, node_name + "_Leg")
	PropFactory.box(holder, Vector3(0.50, 0.34, 0.12), Vector3(0, 0.68, -0.18), fabric.lightened(0.10), Vector3(-8, 0, 0), null, node_name + "_Cushion")

func _add_side_table(world, root: Node3D, pos: Vector3, wood: Color, top_col: Color, node_name: String) -> void:
	PropFactory.box(root, Vector3(0.56, 0.055, 0.50), pos + Vector3(0, 0.50, 0), top_col, Vector3.ZERO, null, node_name + "_Top")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.box(root, Vector3(0.055, 0.48, 0.055), pos + Vector3(float(sx) * 0.21, 0.24, float(sz) * 0.18), wood.darkened(0.15), Vector3.ZERO, null, node_name + "_Leg")
	PropFactory.box(root, Vector3(0.44, 0.045, 0.38), pos + Vector3(0, 0.19, 0), wood.darkened(0.05), Vector3.ZERO, null, node_name + "_Shelf")

func _add_task_chair(world, root: Node3D, pos: Vector3, fabric: Color, metal: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.04, 0.05, 0.42, pos + Vector3(0, 0.21, 0), metal, Vector3.ZERO, null, 8, node_name + "_Stem")
	for i in 5:
		var a := TAU * float(i) / 5.0
		var tx := cos(a) * 0.25
		var tz := sin(a) * 0.25
		PropFactory.box(root, Vector3(0.05, 0.045, 0.26), pos + Vector3(tx * 0.5, 0.05, tz * 0.5), metal, Vector3(0, -rad_to_deg(a), 0), null, node_name + "_Base")
		PropFactory.cyl(root, 0.035, 0.035, 0.04, pos + Vector3(tx, 0.045, tz), Color(0.10, 0.11, 0.13), Vector3(0, 0, 90), null, 8, node_name + "_Caster")
	PropFactory.box(root, Vector3(0.52, 0.10, 0.50), pos + Vector3(0, 0.52, 0), fabric, Vector3.ZERO, null, node_name + "_Seat")
	PropFactory.box(root, Vector3(0.48, 0.52, 0.11), pos + Vector3(0, 0.86, -0.22), fabric.darkened(0.08), Vector3(-7, 0, 0), null, node_name + "_Back")
	for sx in [-1.0, 1.0]:
		PropFactory.box(root, Vector3(0.055, 0.24, 0.32), pos + Vector3(float(sx) * 0.29, 0.72, -0.04), metal, Vector3.ZERO, null, node_name + "_Arm")

func _add_floor_lamp(world, root: Node3D, pos: Vector3, metal: Color, shade: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.14, 0.17, 0.045, pos + Vector3(0, 0.022, 0), metal, Vector3.ZERO, null, 14, node_name + "_Base")
	PropFactory.cyl(root, 0.026, 0.030, 1.45, pos + Vector3(0, 0.75, 0), metal, Vector3.ZERO, null, 10, node_name + "_Pole")
	PropFactory.cyl(root, 0.15, 0.25, 0.28, pos + Vector3(0, 1.54, 0), Color.WHITE, Vector3.ZERO, PropFactory.mat(shade, 0.95, 0.35), 16, node_name + "_Shade")
	PropFactory.cyl(root, 0.13, 0.13, 0.025, pos + Vector3(0, 1.69, 0), metal, Vector3.ZERO, null, 12, node_name + "_Top")

func _add_mail_sorter(world, root: Node3D, pos: Vector3, wood: Color, paper: Color) -> void:
	PropFactory.box(root, Vector3(0.95, 0.64, 0.36), pos + Vector3(0, 0.32, 0), wood, Vector3.ZERO, null, "OfficeMailSorter_Body")
	PropFactory.box(root, Vector3(1.00, 0.05, 0.40), pos + Vector3(0, 0.665, 0), wood.lightened(0.12), Vector3.ZERO, null, "OfficeMailSorter_Top")
	for r in 2:
		for c in 3:
			var cx := pos.x - 0.28 + float(c) * 0.28
			world._flat_box(root, Vector3(0.22, 0.20, 0.022), Vector3(cx, pos.y + 0.50 - float(r) * 0.25, pos.z - 0.188), Color(0.14, 0.16, 0.18), null, "OfficeMailSlot_%d_%d" % [r, c])
			if (r + c) % 2 == 0:
				PropFactory.box(root, Vector3(0.15, 0.12, 0.02), Vector3(cx, pos.y + 0.48 - float(r) * 0.25, pos.z - 0.21), paper, Vector3(0, 0, -6.0 if c % 2 == 0 else 5.0), null, "OfficeMailEnv_%d_%d" % [r, c])
