extends "res://scripts/rooms/room_module.gd"
## Atelier principal : identité bleu-ardoise / cyan, panneaux muraux, établis éclairés,
## rangements d'angle et rails de sol. Les établis réels sont placés par shop_world.gd ;
## aucun meuble n'empiète sur les ouvertures des murs (milieux nord, sud, est, ouest),
## ni sur les positions locales des établis et des modules achetés.

const STATION_X_LEFT := -3.85
const STATION_X_RIGHT := 3.85

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var floor_col: Color = look.get("floor", Color(0.23, 0.27, 0.33))
	var wall: Color = look.get("wall", Color(0.40, 0.46, 0.53))
	var trim: Color = look.get("trim", accent)
	var slate := Color(0.17, 0.21, 0.27)
	var metal := Color(0.46, 0.52, 0.60)
	var panel_fill := wall.darkened(0.14)
	var panel_frame := slate.lightened(0.08)
	# Lambris d'atelier sur le mur nord, de part et d'autre de l'ouverture centrale.
	for sx in [-1.0, 1.0]:
		var cx: float = float(sx) * STATION_X_RIGHT
		world._add_wall_panel(root, cx, 0.90, 4.10, 1.02, panel_fill, panel_frame, "WorkshopWallPanel_" + ("W" if sx < 0.0 else "E"))
		world._flat_box(root, Vector3(4.10, 0.055, 0.035), Vector3(cx, 1.43, 3.605), trim.lightened(0.10), null, "WorkshopPanelCap")
		for i in 6:
			var slat_x := cx - 1.75 + float(i) * 0.70
			world._flat_box(root, Vector3(0.035, 0.94, 0.022), Vector3(slat_x, 0.90, 3.615), panel_frame.lightened(0.10), null, "WorkshopPanelSlat")
	# Tableau d'outils perforé au-dessus de chaque zone d'établi (mur nord).
	_make_pegboard(world, root, Vector3(STATION_X_LEFT, 1.10, 3.58), 2.85, 0.66, slate, metal, trim, 0)
	_make_pegboard(world, root, Vector3(STATION_X_RIGHT, 1.10, 3.58), 2.85, 0.66, slate, metal, trim, 1)
	# Armoires d'angle (hors passage central) : rangement d'outils et consommables.
	_make_locker(world, root, Vector3(-6.10, 0.11, 3.25), trim, 0)
	_make_locker(world, root, Vector3(6.10, 0.11, 3.25), trim, 1)
	# Luminaires d'établi fixés sur le mur nord.
	for sx in [-1.0, 1.0]:
		_make_task_light(world, root, float(sx) * STATION_X_RIGHT, trim)
	# Panneau technique sur le mur est, hors ouverture ouest et mur nord.
	world._flat_box(root, Vector3(0.055, 1.02, 2.55), Vector3(6.755, 1.12, -2.05), selected_panel_color(floor_col), null, "WorkshopEastBoard")
	world._flat_box(root, Vector3(0.075, 0.07, 2.65), Vector3(6.72, 1.66, -2.05), metal, null, "WorkshopEastBoardRail")
	world._flat_box(root, Vector3(0.07, 0.07, 2.65), Vector3(6.72, 0.58, -2.05), metal, null, "WorkshopEastBoardRailLow")
	for i in 4:
		var pipe_z := -3.05 + float(i) * 0.66
		PropFactory.cyl(root, 0.022, 0.022, 0.78, Vector3(6.70, 1.10, pipe_z), trim.darkened(0.18 + 0.05 * float(i % 2)), Vector3.ZERO, null, 8, "WorkshopConduit")
	for i in 3:
		world._flat_box(root, Vector3(0.065, 0.13, 0.36), Vector3(6.72, 0.86 + float(i) * 0.26, 1.95), slate.lightened(0.10), null, "WorkshopFuseBox")
		PropFactory.sphere(root, 0.028, Vector3(6.675, 0.90 + float(i) * 0.26, 1.82), accent.lightened(0.25), Vector3.ONE, PropFactory.mat(accent.lightened(0.25), 1.2), "WorkshopFuseLed")

func selected_panel_color(floor_col: Color) -> Color:
	return floor_col.lightened(0.10).lerp(Color(0.22, 0.30, 0.38), 0.35)

func _make_pegboard(world, root: Node3D, pos: Vector3, width: float, height: float, slate: Color, metal: Color, accent: Color, variant: int) -> void:
	var holder := Node3D.new()
	holder.name = "WorkshopPegboard_%d" % variant
	holder.position = pos
	root.add_child(holder)
	world._flat_box(holder, Vector3(width + 0.10, height + 0.10, 0.05), Vector3(0, 0, 0.02), metal.darkened(0.12), null, "PegboardFrame")
	world._flat_box(holder, Vector3(width, height, 0.065), Vector3(0, 0, 0.0), slate, null, "PegboardBoard")
	for ix in 6:
		for iy in 2:
			PropFactory.cyl(holder, 0.014, 0.014, 0.02, Vector3(-width * 0.42 + float(ix) * width * 0.168, height * 0.28 - float(iy) * height * 0.52, -0.04), metal.lightened(0.12), Vector3(90, 0, 0), null, 8, "PegboardHole")
	var tool_handles := [Color(0.92, 0.68, 0.22), Color(0.82, 0.30, 0.26), Color(0.30, 0.72, 0.88), Color(0.34, 0.78, 0.52)]
	for i in 4:
		var hx := -width * 0.34 + float(i) * width * 0.17 + (0.0 if variant == 0 else width * 0.04)
		PropFactory.box(holder, Vector3(0.05, 0.24, 0.045), Vector3(hx, height * 0.10, -0.055), tool_handles[i], Vector3.ZERO, null, "ToolHandle")
		PropFactory.box(holder, Vector3(0.018, 0.22, 0.018), Vector3(hx, -height * 0.12, -0.055), metal.lightened(0.20), Vector3.ZERO, null, "ToolShaft")
	if variant == 0:
		# Clés plates et multimètre.
		for i in 2:
			var wx := width * 0.08 + float(i) * 0.30
			PropFactory.box(holder, Vector3(0.045, 0.34, 0.03), Vector3(wx, height * 0.02, -0.052), metal.lightened(0.16), Vector3(0, 0, 8.0 if i == 0 else -8.0), null, "Wrench")
			PropFactory.box(holder, Vector3(0.11, 0.075, 0.036), Vector3(wx, height * 0.20, -0.052), metal.darkened(0.05), Vector3.ZERO, null, "WrenchJaw")
		PropFactory.box(holder, Vector3(0.30, 0.22, 0.09), Vector3(-width * 0.06, height * 0.14, -0.075), Color(0.92, 0.70, 0.20), Vector3.ZERO, null, "Multimeter")
		PropFactory.box(holder, Vector3(0.18, 0.09, 0.02), Vector3(-width * 0.06, height * 0.17, -0.125), Color(0.20, 0.50, 0.36), Vector3.ZERO, null, "MultimeterScreen")
	else:
		# Pistolet à souder, bobines de fil et serre-joints.
		PropFactory.box(holder, Vector3(0.32, 0.14, 0.10), Vector3(-width * 0.15, height * 0.12, -0.06), accent.darkened(0.15), Vector3.ZERO, null, "SolderingStation")
		PropFactory.box(holder, Vector3(0.40, 0.045, 0.025), Vector3(-width * 0.15, height * 0.04, -0.075), accent, Vector3.ZERO, PropFactory.mat(accent, 1.3), "SolderingLed")
		for i in 2:
			PropFactory.cyl(holder, 0.095, 0.095, 0.06, Vector3(width * 0.20 + float(i) * 0.28, height * 0.10, -0.07), tool_handles[(i + 1) % tool_handles.size()], Vector3(90, 0, 0), null, 14, "WireSpool")
			PropFactory.cyl(holder, 0.035, 0.035, 0.075, Vector3(width * 0.20 + float(i) * 0.28, height * 0.10, -0.07), slate, Vector3(90, 0, 0), null, 10, "WireSpoolHub")

func _make_locker(world, root: Node3D, pos: Vector3, accent: Color, variant: int) -> void:
	var holder := Node3D.new()
	holder.name = "WorkshopLocker_%d" % variant
	holder.position = pos
	root.add_child(holder)
	var body := Color(0.22, 0.27, 0.34)
	var body_l := Color(0.29, 0.35, 0.43)
	var metal := Color(0.50, 0.56, 0.63)
	PropFactory.box(holder, Vector3(1.04, 0.10, 0.64), Vector3(0, 0.05, 0), body.darkened(0.25), Vector3.ZERO, null, "LockerPlinth")
	PropFactory.box(holder, Vector3(1.00, 1.26, 0.58), Vector3(0, 0.73, 0), body, Vector3.ZERO, null, "LockerBody")
	PropFactory.box(holder, Vector3(1.06, 0.07, 0.64), Vector3(0, 1.39, 0), body_l, Vector3.ZERO, null, "LockerTop")
	world._flat_box(holder, Vector3(0.96, 0.045, 0.035), Vector3(0, 1.365, -0.305), accent, PropFactory.mat(accent, 1.0), "LockerTrim")
	for side in [-1.0, 1.0]:
		var dx := float(side) * 0.245
		world._flat_box(holder, Vector3(0.43, 1.06, 0.025), Vector3(dx, 0.73, -0.296), body_l, null, "LockerDoor")
		world._flat_box(holder, Vector3(0.30, 0.05, 0.022), Vector3(dx, 1.15, -0.312), body.darkened(0.20), null, "LockerVent")
		world._flat_box(holder, Vector3(0.30, 0.05, 0.022), Vector3(dx, 1.05, -0.312), body.darkened(0.20), null, "LockerVent")
		PropFactory.box(holder, Vector3(0.035, 0.16, 0.035), Vector3(dx + float(side) * 0.14, 0.74, -0.325), metal, Vector3.ZERO, null, "LockerHandle")
	# Petit bac de rangement et casque posés sur l'armoire (détails hors sol).
	PropFactory.box(holder, Vector3(0.42, 0.18, 0.34), Vector3(-0.22, 1.52, -0.02), Color(0.30, 0.48, 0.58), Vector3.ZERO, null, "LockerCrate")
	var hardhat_y := 1.49
	PropFactory.sphere(holder, 0.13, Vector3(0.26, hardhat_y, -0.02), Color(0.94, 0.95, 0.92), Vector3(1.0, 0.72, 1.0), null, "LockerHardHat")
	world._flat_box(holder, Vector3(0.18, 0.025, 0.08), Vector3(0.30, hardhat_y + 0.10, -0.02), Color(0.94, 0.95, 0.92), null, "LockerHardHatPeak")

func _make_task_light(world, root: Node3D, center_x: float, accent: Color) -> void:
	var holder := Node3D.new()
	holder.name = "WorkshopTaskLight_" + ("W" if center_x < 0.0 else "E")
	root.add_child(holder)
	var metal := Color(0.27, 0.31, 0.37)
	var light_col := Color(1.0, 0.93, 0.80)
	for side in [-1.0, 1.0]:
		PropFactory.box(holder, Vector3(0.07, 0.07, 0.74), Vector3(center_x + float(side) * 0.95, 1.52, 3.44), metal, Vector3.ZERO, null, "TaskLightArm")
		PropFactory.box(holder, Vector3(0.12, 0.22, 0.07), Vector3(center_x + float(side) * 0.95, 1.46, 3.77), metal.darkened(0.15), Vector3.ZERO, null, "TaskLightBracket")
	PropFactory.box(holder, Vector3(2.15, 0.12, 0.22), Vector3(center_x, 1.49, 3.06), metal, Vector3.ZERO, null, "TaskLightBody")
	world._flat_box(holder, Vector3(1.98, 0.035, 0.15), Vector3(center_x, 1.42, 3.06), light_col, PropFactory.mat(light_col, 1.25, 0.35), "TaskLightDiffuser")
	world._flat_box(holder, Vector3(2.20, 0.025, 0.035), Vector3(center_x, 1.555, 3.06), accent, PropFactory.mat(accent, 0.9), "TaskLightAccent")

func build_decor(world, root: Node3D, accent: Color) -> void:
	var trim: Color = accent
	# Rails de sol cyan sobres, dans l'esprit des autres pièces.
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), trim.lightened(0.20), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), trim.lightened(0.20), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), trim.lightened(0.20), null, "RoomFloorRailE")
	# Bandes de sécurité devant les établis et axe central dégagé vers l'ouverture ouest.
	world._flat_box(root, Vector3(4.05, 0.010, 0.075), Vector3(STATION_X_RIGHT, 0.126, -0.34), trim, null, "WorkshopSafetyLine_R")
	world._flat_box(root, Vector3(1.80, 0.010, 0.075), Vector3(-4.20, 0.126, -0.34), trim, null, "WorkshopSafetyLine_L")
	world._flat_box(root, Vector3(0.075, 0.010, 3.1), Vector3(0.0, 0.126, -1.25), trim.darkened(0.14), null, "WorkshopCenterLane")
	for i in 3:
		world._flat_box(root, Vector3(0.42, 0.010, 0.06), Vector3(0.0, 0.128, -2.35 + float(i) * 0.55), trim.lightened(0.20), null, "WorkshopLaneDash")
	# Végétation d'angle et petit îlot de rangement, hors ouvertures et hors établis.
	world._place_sculta_plant(root, Vector3(-6.05, 0.12, -3.12), Color(0.24, 0.62, 0.36), 0.92, 0)
	world._place_sculta_plant(root, Vector3(6.05, 0.12, -3.12), Color(0.28, 0.66, 0.40), 0.86, 1)

func accent_light_positions() -> Array:
	return [Vector3(-3.85, 1.85, 2.55), Vector3(3.85, 1.85, 2.55)]

func floor_picto_local() -> Vector2:
	return Vector2(0.35, -1.10)
