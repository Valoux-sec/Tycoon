extends "res://scripts/rooms/room_module.gd"
## Salle d'exposition : fond de scène, niches lumineuses latérales avec appareils vedettes,
## podium et podium central, vitrines basses, cordons d'exposition, étagères à trophées
## et éclairage scénique. Les milieux de murs nord/sud (x ≈ 0) et est/ouest (z ≈ 0)
## restent libres pour les ouvertures de passage entre pièces.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var trim: Color = look.get("trim", accent)
	var gold := trim
	var gold_mat := PropFactory.mat(gold, 0.25, 0.30, 0.55)
	var dark_gold := Color(0.36, 0.31, 0.22)
	world._add_wall_panel(root, 0.0, 0.93, 12.4, 1.12, Color(0.20, 0.18, 0.16), trim.darkened(0.18), "ShowroomBackdrop")
	# Deux niches latérales encadrent le passage central nord (x ≈ 0).
	var cats := ["Smartphone", "TV"]
	var niche_x := [-4.35, 4.35]
	for i in 2:
		var nx := float(niche_x[i])
		world._add_wall_panel(root, nx, 0.90, 2.55, 0.84, Color(0.10, 0.11, 0.14), trim, "ShowroomNiche_%d" % i, 3.63)
		for sx in [-1.0, 1.0]:
			world._flat_box(root, Vector3(0.055, 1.02, 0.075), Vector3(nx + float(sx) * 1.20, 0.92, 3.60), gold.darkened(0.12), gold_mat, "ShowroomNicheTrim_%d" % i)
		world._flat_box(root, Vector3(2.60, 0.055, 0.20), Vector3(nx, 0.385, 3.49), dark_gold, null, "ShowroomNicheShelf_%d" % i)
		world._flat_box(root, Vector3(2.35, 0.035, 0.035), Vector3(nx, 1.34, 3.57), trim.lightened(0.15), PropFactory.mat(trim.lightened(0.15), 0.85, 0.35), "ShowroomNicheLight_%d" % i)
		world._flat_box(root, Vector3(2.20, 0.035, 0.04), Vector3(nx, 1.44, 3.57), gold, gold_mat, "ShowroomNicheHeader_%d" % i)
		var dev := PropFactory.create_device(str(cats[i]), trim)
		dev.name = "ShowroomExhibit_%d" % i
		dev.scale = Vector3.ONE * (1.65 if i == 0 else 1.35)
		dev.position = Vector3(nx, 0.415, 3.47)
		root.add_child(dev)
		# Trois petites mains de projecteurs au-dessus de chaque niche.
		for k in 3:
			var lx := nx - 0.72 + float(k) * 0.72
			PropFactory.cyl(root, 0.035, 0.045, 0.10, Vector3(lx, 1.575, 3.54), Color(0.16, 0.17, 0.19), Vector3(62, 0, 0), null, 8, "ShowroomSpotBody_%d_%d" % [i, k])
			PropFactory.cyl(root, 0.028, 0.028, 0.025, Vector3(lx, 1.548, 3.575), Color(1.0, 0.88, 0.62), Vector3(62, 0, 0), PropFactory.mat(Color(1.0, 0.88, 0.62), 1.4, 0.35), 8, "ShowroomSpotLens_%d_%d" % [i, k])
	# Montants dorés discrets de part et d'autre de l'ouverture centrale.
	for sx in [-1.0, 1.0]:
		world._flat_box(root, Vector3(0.065, 1.16, 0.055), Vector3(float(sx) * 2.86, 0.86, 3.64), gold.darkened(0.08), gold_mat, "ShowroomOpeningPost")
		world._flat_box(root, Vector3(0.14, 0.10, 0.075), Vector3(float(sx) * 2.86, 0.25, 3.64), gold.darkened(0.18), gold_mat, "ShowroomOpeningPostBase")
	# Passage central : tapis rouge et cadre solaire autour du podium central.
	world._floor_paint(root, 2.2, 5.0, 0.0, -1.25, Color(0.48, 0.42, 0.30), "ShowroomRunway")
	for sx in [-1.0, 1.0]:
		world._floor_paint(root, 0.08, 5.0, float(sx) * 1.14, -1.25, trim.darkened(0.05), "ShowroomRunwayEdge")
	# Tapis de podium central (sous l'exposition achetée) et filet doré.
	world._make_floor_rounded_rect(root, 2.42, 2.42, 0.42, Vector3(0, 0.128, 0), accent.darkened(0.26), "ShowroomPedestalPad", 1)
	for sx in [-1.0, 1.0]:
		world._flat_box(root, Vector3(0.055, 0.008, 2.48), Vector3(float(sx) * 1.24, 0.131, 0), gold.darkened(0.08), gold_mat, "ShowroomPadEdgeV")
	for sz in [-1.0, 1.0]:
		world._flat_box(root, Vector3(2.54, 0.008, 0.055), Vector3(0, 0.131, float(sz) * 1.24), gold.darkened(0.08), gold_mat, "ShowroomPadEdgeH")
	# Socle du présentoir secondaire déplacé au nord-ouest, hors passage ouest.
	world._floor_paint(root, 0.78, 0.78, -5.42, 1.86, trim.darkened(0.35), "ShowroomPlinthBase")
	PropFactory.box(root, Vector3(0.62, 0.82, 0.62), Vector3(-5.42, 0.53, 1.86), Color(0.82, 0.80, 0.74), Vector3.ZERO, null, "ShowroomPlinth")
	world._flat_box(root, Vector3(0.68, 0.055, 0.68), Vector3(-5.42, 0.13, 1.86), gold.darkened(0.18), gold_mat, "ShowroomPlinthFoot")
	world._flat_box(root, Vector3(0.52, 0.035, 0.52), Vector3(-5.42, 0.95, 1.86), gold.darkened(0.05), gold_mat, "ShowroomPlinthCap")
	var plinth_dev := PropFactory.create_device("Smartwatch", trim)
	plinth_dev.name = "ShowroomPlinthExhibit"
	plinth_dev.scale = Vector3.ONE * 1.7
	plinth_dev.position = Vector3(-5.42, 0.99, 1.86)
	root.add_child(plinth_dev)
	# Habillage des murs latéraux, hors milieu de mur.
	_add_side_plaque(world, root, -1.0, 2.28, accent, gold)
	_add_side_plaque(world, root, 1.0, -2.26, accent, gold)

func build_decor(world, root: Node3D, accent: Color) -> void:
	var trim: Color = accent
	var gold := trim.lightened(0.06)
	var gold_mat := PropFactory.mat(gold, 0.25, 0.30, 0.55)
	world._make_room_rug(root, Vector3(-2.55, 0, -2.38), 2.0, 1.10, accent.darkened(0.50), accent.lightened(0.20))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.02, 0.12, 2.78), Color(0.25, 0.66, 0.38), 0.92, 0)
	world._place_sculta_plant(root, Vector3(6.18, 0.12, 2.98), Color(0.25, 0.66, 0.38), 0.82, 1)
	# Vitrines basses d'appoint le long du bord sud, de part et d'autre du passage central.
	_add_glass_case(world, root, Vector3(-4.72, 0.12, -2.96), 0.0, accent, "Console", 0)
	_add_glass_case(world, root, Vector3(4.72, 0.12, -2.96), 0.0, accent, "Tablette", 1)
	# Cordons d'exposition autour du podium central, sans fermer les passages.
	_add_rope_post(root, Vector3(-1.55, 0.12, -1.62), gold_mat)
	_add_rope_post(root, Vector3(-1.55, 0.12, 1.06), gold_mat)
	_add_rope_post(root, Vector3(1.55, 0.12, -1.62), gold_mat)
	_add_rope_post(root, Vector3(1.55, 0.12, 1.06), gold_mat)
	for sx in [-1.0, 1.0]:
		_add_rope_span(root, Vector3(float(sx) * 1.55, 0.79, -0.28), 2.60, Color(0.42, 0.10, 0.14))
	# Étagères à trophées sur les murs latéraux, hors passages.
	_add_trophy_shelf(world, root, -1.0, -2.26, accent, gold_mat)
	_add_trophy_shelf(world, root, 1.0, 2.04, accent, gold_mat)
	# Deux bornes lumineuses basses près des vitrines sud.
	for sx in [-3.38, 3.38]:
		PropFactory.cyl(root, 0.10, 0.12, 0.04, Vector3(float(sx), 0.14, -3.28), gold.darkened(0.25), Vector3.ZERO, null, 12, "ShowroomSpotBase")
		PropFactory.cyl(root, 0.036, 0.045, 0.24, Vector3(float(sx), 0.27, -3.28), Color(0.16, 0.17, 0.20), Vector3.ZERO, null, 10, "ShowroomSpotStem")
		PropFactory.cyl(root, 0.075, 0.060, 0.10, Vector3(float(sx), 0.43, -3.28), Color(0.20, 0.21, 0.24), Vector3(25, 0, 0), null, 12, "ShowroomSpotHead")
		PropFactory.sphere(root, 0.048, Vector3(float(sx), 0.445, -3.325), Color(1.0, 0.88, 0.62), Vector3(1.0, 0.7, 1.0), PropFactory.mat(Color(1.0, 0.88, 0.62), 1.3, 0.35), "ShowroomSpotGlow")
	# Console d'accueil secondaire discrète (tapis, présentoir de plaquettes) au nord-ouest.
	PropFactory.box(root, Vector3(0.90, 0.06, 0.44), Vector3(-2.92, 0.84, 2.72), Color(0.14, 0.13, 0.16), Vector3.ZERO, null, "ShowroomBrochureConsoleTop")
	for sx in [-0.38, 0.38]:
		PropFactory.box(root, Vector3(0.05, 0.70, 0.34), Vector3(-2.92 + float(sx), 0.47, 2.72), gold.darkened(0.22), Vector3.ZERO, null, "ShowroomBrochureConsoleLeg")
	for i in 3:
		PropFactory.box(root, Vector3(0.18, 0.025, 0.28), Vector3(-3.22 + float(i) * 0.28, 0.885, 2.70), [Color(0.92, 0.90, 0.84), accent.lightened(0.25), Color(0.86, 0.84, 0.78)][i], Vector3(0, 12.0 - float(i) * 12.0, 0), null, "ShowroomBrochure_%d" % i)
	world._flat_box(root, Vector3(0.80, 0.035, 0.03), Vector3(-2.92, 0.815, 2.94), gold, gold_mat, "ShowroomBrochureTrim")

func accent_light_positions() -> Array:
	return [Vector3(-4.25, 2.15, 2.0), Vector3(4.25, 2.15, 2.0), Vector3(0.0, 2.10, -2.55)]

func _add_glass_case(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color, device_cat: String, idx: int) -> void:
	var holder := Node3D.new()
	holder.name = "ShowroomGlassCase_%d" % idx
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var gold := accent.lightened(0.06)
	var gold_mat := PropFactory.mat(gold, 0.22, 0.30, 0.55)
	var glass := PropFactory.mat(Color(0.76, 0.88, 0.96, 0.22), 0.0, 0.08)
	var w := 1.58
	var d := 0.56
	PropFactory.box(holder, Vector3(w, 0.72, d), Vector3(0, 0.36, 0), Color(0.16, 0.15, 0.14), Vector3.ZERO, null, "GlassCaseBase")
	PropFactory.box(holder, Vector3(w + 0.05, 0.055, d + 0.05), Vector3(0, 0.735, 0), Color(0.78, 0.76, 0.70), Vector3.ZERO, null, "GlassCaseTop")
	PropFactory.box(holder, Vector3(w + 0.05, 0.045, d + 0.05), Vector3(0, 0.025, 0), gold.darkened(0.22), Vector3.ZERO, gold_mat, "GlassCaseFoot")
	world._flat_box(holder, Vector3(w - 0.20, 0.035, 0.025), Vector3(0, 0.40, -d * 0.5 - 0.01), gold, gold_mat, "GlassCaseTrim")
	world._flat_box(holder, Vector3(0.52, 0.06, 0.025), Vector3(0, 0.22, -d * 0.5 - 0.012), Color(0.86, 0.84, 0.78), null, "GlassCasePlaque")
	PropFactory.box(holder, Vector3(w - 0.12, 0.54, d - 0.10), Vector3(0, 1.03, 0), Color.WHITE, Vector3.ZERO, glass, "GlassCaseVitrine")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			PropFactory.box(holder, Vector3(0.04, 0.56, 0.04), Vector3(float(sx) * (w * 0.5 - 0.055), 1.03, float(sz) * (d * 0.5 - 0.04)), gold.darkened(0.10), Vector3.ZERO, gold_mat, "GlassCaseFrame")
	PropFactory.box(holder, Vector3(w + 0.02, 0.055, d + 0.02), Vector3(0, 1.335, 0), Color(0.16, 0.15, 0.14), Vector3.ZERO, null, "GlassCaseCap")
	world._flat_box(holder, Vector3(w - 0.26, 0.035, 0.035), Vector3(0, 1.30, 0.0), Color(1.0, 0.88, 0.62), PropFactory.mat(Color(1.0, 0.88, 0.62), 1.15, 0.35), "GlassCaseLight")
	PropFactory.box(holder, Vector3(0.56, 0.045, 0.34), Vector3(0, 0.785, 0), Color(0.36, 0.28, 0.20), Vector3.ZERO, null, "GlassCasePad")
	var dev := PropFactory.create_device(device_cat, accent)
	dev.name = "GlassCaseDevice_%d" % idx
	dev.scale = Vector3.ONE * (0.86 if device_cat != "Console" else 0.72)
	dev.position = Vector3(0, 0.865, 0)
	holder.add_child(dev)
	# Petit cartel incliné devant l'appareil.
	PropFactory.box(holder, Vector3(0.24, 0.02, 0.07), Vector3(0.50, 0.815, -0.13), Color(0.90, 0.88, 0.82), Vector3(-22, -18, 0), null, "GlassCaseCard")
	PropFactory.cyl(holder, 0.035, 0.045, 0.05, Vector3(-0.56, 0.79, 0.08), gold, Vector3.ZERO, gold_mat, 12, "GlassCaseOrbBase")
	PropFactory.sphere(holder, 0.07, Vector3(-0.56, 0.91, 0.08), accent.darkened(0.10), Vector3.ONE, PropFactory.mat(accent.darkened(0.10), 0.35, 0.25, 0.2), "GlassCaseOrb")

func _add_rope_post(root: Node3D, pos: Vector3, gold_mat: Material) -> void:
	PropFactory.cyl(root, 0.15, 0.18, 0.045, Vector3(pos.x, pos.y + 0.022, pos.z), Color(0.13, 0.12, 0.14), Vector3.ZERO, null, 14, "ShowroomRopeBase")
	PropFactory.cyl(root, 0.026, 0.036, 0.92, Vector3(pos.x, pos.y + 0.50, pos.z), Color(0.84, 0.72, 0.50), Vector3.ZERO, gold_mat, 12, "ShowroomRopePost")
	PropFactory.cyl(root, 0.045, 0.045, 0.055, Vector3(pos.x, pos.y + 0.965, pos.z), Color(0.84, 0.72, 0.50), Vector3.ZERO, gold_mat, 12, "ShowroomRopeCollar")
	PropFactory.sphere(root, 0.055, Vector3(pos.x, pos.y + 1.02, pos.z), Color(0.92, 0.82, 0.56), Vector3(1.0, 0.9, 1.0), gold_mat, "ShowroomRopeFinial")

func _add_rope_span(root: Node3D, center: Vector3, length: float, color: Color) -> void:
	var mat := PropFactory.mat(color, 0.05, 0.55)
	PropFactory.box(root, Vector3(0.035, 0.035, length), center, color, Vector3.ZERO, mat, "ShowroomRope")
	PropFactory.sphere(root, 0.038, center + Vector3(0, 0, -length * 0.5 + 0.02), Color(0.90, 0.78, 0.52), Vector3.ONE, PropFactory.mat(Color(0.90, 0.78, 0.52), 0.2, 0.35, 0.5), "ShowroomRopeRingA")
	PropFactory.sphere(root, 0.038, center + Vector3(0, 0, length * 0.5 - 0.02), Color(0.90, 0.78, 0.52), Vector3.ONE, PropFactory.mat(Color(0.90, 0.78, 0.52), 0.2, 0.35, 0.5), "ShowroomRopeRingB")

func _add_side_plaque(world, root: Node3D, side: float, z: float, accent: Color, gold: Color) -> void:
	var x := side * 6.65
	var gold_mat := PropFactory.mat(gold, 0.20, 0.30, 0.55)
	world._flat_box(root, Vector3(0.055, 0.66, 1.06), Vector3(x, 1.12, z), gold.darkened(0.14), gold_mat, "ShowroomSidePlaqueFrame")
	world._flat_box(root, Vector3(0.035, 0.54, 0.94), Vector3(x - side * 0.035, 1.12, z), Color(0.14, 0.13, 0.16), PropFactory.mat(Color(0.14, 0.13, 0.16), 0.05, 0.4), "ShowroomSidePlaqueInset")
	world._flat_box(root, Vector3(0.025, 0.35, 0.48), Vector3(x - side * 0.058, 1.13, z - 0.12), accent.darkened(0.15), PropFactory.mat(accent.darkened(0.15), 0.35, 0.35), "ShowroomSidePlaqueShape")
	PropFactory.cyl(root, 0.15, 0.15, 0.026, Vector3(x - side * 0.065, 1.14, z + 0.25), gold, Vector3(0, 0, 90), gold_mat, 18, "ShowroomSidePlaqueDisc")
	world._flat_box(root, Vector3(0.04, 0.05, 0.34), Vector3(x - side * 0.052, 0.73, z), gold.darkened(0.18), gold_mat, "ShowroomSidePlaqueCaption")

func _add_trophy_shelf(world, root: Node3D, side: float, z: float, accent: Color, gold_mat: Material) -> void:
	var x := side * 6.47
	var shelf := Color(0.82, 0.80, 0.74)
	var gold := Color(0.90, 0.76, 0.46)
	PropFactory.box(root, Vector3(0.28, 0.045, 1.16), Vector3(x, 1.14, z), shelf, Vector3.ZERO, null, "ShowroomTrophyShelf")
	world._flat_box(root, Vector3(0.022, 0.045, 1.16), Vector3(side * 6.34, 1.14, z), gold, gold_mat, "ShowroomTrophyShelfLip")
	for sz in [-0.44, 0.44]:
		PropFactory.box(root, Vector3(0.16, 0.20, 0.035), Vector3(side * 6.56, 1.02, z + float(sz)), Color(0.22, 0.20, 0.18), Vector3.ZERO, null, "ShowroomTrophyBracket")
	# Coupe dorée, plaque et petit cadre.
	PropFactory.cyl(root, 0.075, 0.085, 0.035, Vector3(x, 1.18, z - 0.34), Color(0.16, 0.14, 0.14), Vector3.ZERO, null, 14, "ShowroomTrophyBase")
	PropFactory.cyl(root, 0.022, 0.030, 0.15, Vector3(x, 1.27, z - 0.34), gold, Vector3.ZERO, gold_mat, 12, "ShowroomTrophyStem")
	PropFactory.cyl(root, 0.095, 0.040, 0.15, Vector3(x, 1.42, z - 0.34), gold, Vector3.ZERO, gold_mat, 14, "ShowroomTrophyCup")
	PropFactory.cyl(root, 0.067, 0.067, 0.018, Vector3(x, 1.50, z - 0.34), gold.lightened(0.25), Vector3.ZERO, gold_mat, 14, "ShowroomTrophyRim")
	for sz in [-0.16, 0.16]:
		PropFactory.sphere(root, 0.030, Vector3(x + side * 0.08, 1.38, z - 0.34 + float(sz)), gold, Vector3.ONE, gold_mat, "ShowroomTrophyHandle")
	PropFactory.box(root, Vector3(0.06, 0.20, 0.28), Vector3(side * 6.60, 1.26, z + 0.06), Color(0.16, 0.15, 0.15), Vector3.ZERO, null, "ShowroomTrophyPlaque")
	world._flat_box(root, Vector3(0.022, 0.12, 0.20), Vector3(side * 6.56, 1.26, z + 0.06), gold.darkened(0.25), gold_mat, "ShowroomTrophyPlaqueInset")
	PropFactory.box(root, Vector3(0.04, 0.28, 0.24), Vector3(side * 6.60, 1.30, z + 0.38), gold.darkened(0.20), Vector3.ZERO, gold_mat, "ShowroomTrophyFrame")
	world._flat_box(root, Vector3(0.024, 0.20, 0.16), Vector3(side * 6.57, 1.30, z + 0.38), accent.lightened(0.12), PropFactory.mat(accent.lightened(0.12), 0.2, 0.4), "ShowroomTrophyPhoto")
	PropFactory.cyl(root, 0.055, 0.065, 0.15, Vector3(x, 1.235, z + 0.36), Color(0.34, 0.55, 0.66), Vector3.ZERO, null, 12, "ShowroomTrophyMerit")
