extends "res://scripts/rooms/room_module.gd"
## Laboratoire : panneaux muraux, bandeau lumineux, vitrines à flacons, écran de statut,
## îlot de travail avec paillasse et lavabo, armoires vitrées, poste de lavage oculaire,
## chariot d'échantillons et liserés de sol. Les milieux de murs nord/sud (x ≈ 0) et
## est/ouest (z ≈ 0) restent libres pour les ouvertures entre pièces.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var wall: Color = look.get("wall", Color(0.66, 0.72, 0.76))
	var trim: Color = look.get("trim", accent)
	var floor_col: Color = look.get("floor", Color(0.23, 0.27, 0.33))
	var floor_alt: Color = look.get("floor_alt", floor_col.lightened(0.08))
	var tech_white := Color(0.80, 0.84, 0.86)
	var steel := Color(0.34, 0.39, 0.44)
	# Deux grands panneaux muraux encadrant le passage central nord (x ≈ 0).
	for i in 2:
		var px := -3.35 + float(i) * 6.70
		world._add_wall_panel(root, px, 1.08, 4.40, 0.78, wall.lightened(0.16), wall.darkened(0.28), "LabWallPanel_%d" % i, 3.69)
		world._flat_box(root, Vector3(4.40, 0.06, 0.05), Vector3(px, 1.53, 3.645), trim.darkened(0.05), PropFactory.mat(trim.darkened(0.05), 0.55, 0.4), "LabAccentStrip_%d" % i)
		for k in 4:
			world._flat_box(root, Vector3(0.08, 0.05, 0.04), Vector3(px - 1.35 + float(k) * 0.90, 1.53, 3.62), trim.lightened(0.22), PropFactory.mat(trim.lightened(0.22), 0.8, 0.35), "LabAccentSegment_%d_%d" % [i, k])
		world._flat_box(root, Vector3(4.28, 0.05, 0.04), Vector3(px, 0.72, 3.635), wall.darkened(0.20), null, "LabPanelLowerRail_%d" % i)
		world._flat_box(root, Vector3(4.28, 0.045, 0.045), Vector3(px, 1.44, 3.635), tech_white.darkened(0.10), null, "LabPanelUpperRail_%d" % i)
	# Vitrines à flacons historiques (côté nord-est) et éclairage sous meuble.
	var lab_glass := PropFactory.mat(Color(0.68, 0.82, 0.88, 0.26), 0.0, 0.10)
	for i in 2:
		var cx := 2.55 + float(i) * 2.2
		world._flat_box(root, Vector3(2.02, 0.42, 0.05), Vector3(cx, 1.20, 3.67), tech_white.darkened(0.20), null, "LabCabinetFrame_%d" % i)
		world._flat_box(root, Vector3(1.84, 0.28, 0.06), Vector3(cx, 1.20, 3.635), Color.WHITE, lab_glass, "LabCabinetGlass_%d" % i)
		world._flat_box(root, Vector3(1.84, 0.035, 0.065), Vector3(cx, 1.075, 3.63), tech_white, null, "LabCabinetShelf_%d" % i)
		world._flat_box(root, Vector3(1.62, 0.035, 0.055), Vector3(cx, 1.415, 3.62), Color(0.92, 0.96, 0.98), PropFactory.mat(Color(0.84, 0.94, 1.0), 0.95, 0.35), "LabCabinetUnderLight_%d" % i)
		for k in 3:
			var bx := cx - 0.62 + float(k) * 0.62
			var bcol := Color(0.48, 0.74, 0.78).lerp(Color(0.82, 0.72, 0.56), float((k + i) % 3) * 0.35)
			PropFactory.cyl(root, 0.05, 0.055, 0.16, Vector3(bx, 1.17, 3.61), bcol, Vector3.ZERO, null, 10, "LabBottle_%d_%d" % [i, k])
			PropFactory.cyl(root, 0.026, 0.03, 0.055, Vector3(bx, 1.275, 3.61), Color(0.22, 0.26, 0.30), Vector3.ZERO, null, 8, "LabBottleCap_%d_%d" % [i, k])
	world._add_wall_screen(root, -2.2, 1.22, 1.45, 0.48, Color(0.34, 0.66, 0.78), "LabStatusScreen")
	# Goulotte et conduites techniques en hauteur, hors centre de passage.
	world._flat_box(root, Vector3(4.1, 0.05, 0.05), Vector3(-3.45, 1.60, 3.60), steel, null, "LabCableTrayLeft")
	world._flat_box(root, Vector3(4.1, 0.05, 0.05), Vector3(3.35, 1.60, 3.60), steel, null, "LabCableTrayRight")
	for i in 3:
		var pipe_col: Color = [Color(0.36, 0.68, 0.78), Color(0.80, 0.56, 0.30), Color(0.62, 0.68, 0.72)][i]
		PropFactory.cyl(root, 0.026, 0.026, 3.75, Vector3(-5.15 + float(i) * 0.19, 1.585, 3.58), pipe_col, Vector3(0, 0, 90), null, 8, "LabCableConduitLeft_%d" % i)
	PropFactory.box(root, Vector3(0.26, 0.26, 0.10), Vector3(5.85, 1.56, 3.58), steel, Vector3.ZERO, null, "LabJunctionBox")
	world._flat_box(root, Vector3(0.10, 0.10, 0.03), Vector3(5.85, 1.58, 3.52), accent.lightened(0.2), null, "LabJunctionLed")
	# Panneau de sécurité et croix verte près du mur ouest.
	world._add_wall_panel(root, -6.08, 1.15, 0.92, 0.66, Color(0.87, 0.91, 0.89), Color(0.32, 0.52, 0.42), "LabSafetyBoard", 3.665)
	world._flat_box(root, Vector3(0.16, 0.40, 0.03), Vector3(-6.08, 1.18, 3.615), Color(0.22, 0.62, 0.38), null, "LabSafetyCrossV")
	world._flat_box(root, Vector3(0.40, 0.16, 0.03), Vector3(-6.08, 1.18, 3.617), Color(0.22, 0.62, 0.38), null, "LabSafetyCrossH")
	world._flat_box(root, Vector3(0.66, 0.04, 0.025), Vector3(-6.08, 0.93, 3.612), Color(0.30, 0.38, 0.44), null, "LabSafetyBoardLine")
	# Liserés de sol historiques + cadre de zone propre autour de l'îlot.
	for sx in [-1.0, 1.0]:
		world._floor_paint(root, 0.09, 6.3, float(sx) * 6.15, 0.0, floor_alt.lightened(0.28), "LabFloorEdgeV")
	for sz in [-1.0, 1.0]:
		world._floor_paint(root, 12.3, 0.09, 0.0, float(sz) * 3.15, floor_alt.lightened(0.28), "LabFloorEdgeH")
	world._floor_paint(root, 2.66, 0.055, -3.35, -1.90, trim.darkened(0.28), "LabIslandOutlineN")
	world._floor_paint(root, 2.66, 0.055, -3.35, -2.99, trim.darkened(0.28), "LabIslandOutlineS")
	for sx in [-4.65, -2.05]:
		world._floor_paint(root, 0.055, 1.06, float(sx), -2.445, trim.darkened(0.28), "LabIslandOutlineSide")

func build_decor(world, root: Node3D, accent: Color) -> void:
	var look := {"floor": Color(0.23, 0.33, 0.43), "trim": accent, "wall": Color(0.52, 0.62, 0.70)}
	world._make_room_rug(root, Vector3(0.0, 0, -2.45), 4.2, 1.3, accent.darkened(0.46), accent.lightened(0.22))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.80), Color(0.24, 0.62, 0.36), 0.90, 0)
	# Îlot central de paillasse (lavabo, verrerie, analyseur) au sud-ouest, hors passage.
	_add_island_bench(world, root, Vector3(-3.35, 0.12, -2.42), 0.0, look, accent, 0)
	# Deux armoires vitrées hautes le long du mur est, de part et d'autre du passage est.
	_add_tall_cabinet(world, root, Vector3(6.28, 0.12, 2.47), 90.0, look, accent, 0)
	_add_tall_cabinet(world, root, Vector3(6.28, 0.12, -2.48), 90.0, look, accent, 1)
	# Poste de lavage oculaire au coin sud-ouest.
	_add_eyewash(root, Vector3(-6.38, 0.12, -2.30), accent)
	# Chariot d'échantillons près de la paillasse ouest, hors axe du passage nord.
	_add_sample_cart(world, root, Vector3(-2.86, 0.12, 2.58), 0.0, accent)
	# Petit support mural à gants et boîte de gants sur le mur nord (hors centre).
	PropFactory.box(root, Vector3(0.24, 0.30, 0.18), Vector3(1.38, 1.12, 3.54), Color(0.82, 0.86, 0.88), Vector3.ZERO, null, "LabGloveBox")
	world._flat_box(root, Vector3(0.16, 0.10, 0.025), Vector3(1.38, 1.15, 3.44), accent.lightened(0.15), null, "LabGloveBoxLabel")
	PropFactory.box(root, Vector3(0.26, 0.04, 0.20), Vector3(1.38, 1.29, 3.52), Color(0.30, 0.34, 0.38), Vector3.ZERO, null, "LabGloveBoxLid")
	# Corbeille jaune DASRI près de la paillasse (discrète, hors passage).
	PropFactory.cyl(root, 0.17, 0.15, 0.48, Vector3(-1.65, 0.36, -3.20), Color(0.92, 0.78, 0.24), Vector3.ZERO, null, 14, "LabSharpBin")
	PropFactory.cyl(root, 0.18, 0.18, 0.05, Vector3(-1.65, 0.62, -3.20), Color(0.74, 0.22, 0.20), Vector3.ZERO, null, 14, "LabSharpBinLid")
	world._flat_box(root, Vector3(0.18, 0.06, 0.02), Vector3(-1.65, 0.38, -3.36), Color(0.20, 0.22, 0.24), null, "LabSharpBinLabel")

func accent_light_positions() -> Array:
	return [Vector3(3.25, 2.0, 2.55), Vector3(-4.30, 2.0, -2.45), Vector3(4.55, 2.0, -2.55)]

func _add_island_bench(world, root: Node3D, pos: Vector3, yaw_deg: float, look: Dictionary, accent: Color, idx: int) -> void:
	var holder := Node3D.new()
	holder.name = "LabIslandBench_%d" % idx
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var body := Color(0.24, 0.30, 0.35)
	var body_light := Color(0.32, 0.39, 0.45)
	var top_col := Color(0.82, 0.85, 0.86)
	var steel := Color(0.55, 0.60, 0.64)
	var w := 2.26
	var d := 0.86
	PropFactory.box(holder, Vector3(w - 0.10, 0.10, d - 0.14), Vector3(0, 0.05, 0), Color(0.16, 0.19, 0.22), Vector3.ZERO, null, "IslandKick")
	PropFactory.box(holder, Vector3(w, 0.74, d - 0.06), Vector3(0, 0.46, 0), body, Vector3.ZERO, null, "IslandCabinet")
	PropFactory.box(holder, Vector3(w + 0.10, 0.075, d + 0.06), Vector3(0, 0.865, 0), top_col, Vector3.ZERO, null, "IslandTop")
	for i in 3:
		var dx := -0.72 + float(i) * 0.72
		PropFactory.box(holder, Vector3(0.64, 0.58, 0.035), Vector3(dx, 0.45, -d * 0.5 + 0.005), body_light, Vector3.ZERO, null, "IslandDoor_%d" % i)
		PropFactory.box(holder, Vector3(0.20, 0.035, 0.035), Vector3(dx + 0.18, 0.57, -d * 0.5 - 0.025), steel, Vector3.ZERO, null, "IslandHandle_%d" % i)
	world._flat_box(holder, Vector3(w - 0.04, 0.04, 0.035), Vector3(0, 0.815, -d * 0.5 - 0.005), accent.darkened(0.22), null, "IslandFrontTrim")
	# Lavabo encastré + robinet col de cygne.
	var sink_x := -0.74
	PropFactory.box(holder, Vector3(0.48, 0.022, 0.36), Vector3(sink_x, 0.905, 0.02), Color(0.24, 0.30, 0.34), Vector3.ZERO, null, "IslandSinkBasin")
	PropFactory.box(holder, Vector3(0.54, 0.032, 0.07), Vector3(sink_x, 0.915, -0.17), steel, Vector3.ZERO, null, "IslandSinkRimS")
	PropFactory.box(holder, Vector3(0.54, 0.032, 0.07), Vector3(sink_x, 0.915, 0.21), steel, Vector3.ZERO, null, "IslandSinkRimN")
	PropFactory.box(holder, Vector3(0.07, 0.032, 0.34), Vector3(sink_x - 0.24, 0.915, 0.02), steel, Vector3.ZERO, null, "IslandSinkRimW")
	PropFactory.box(holder, Vector3(0.07, 0.032, 0.34), Vector3(sink_x + 0.24, 0.915, 0.02), steel, Vector3.ZERO, null, "IslandSinkRimE")
	PropFactory.cyl(holder, 0.025, 0.03, 0.26, Vector3(sink_x, 1.035, 0.18), steel, Vector3.ZERO, null, 10, "IslandFaucetStem")
	PropFactory.box(holder, Vector3(0.05, 0.05, 0.20), Vector3(sink_x, 1.16, 0.09), steel, Vector3.ZERO, null, "IslandFaucetArm")
	PropFactory.cyl(holder, 0.022, 0.022, 0.10, Vector3(sink_x, 1.115, -0.01), steel, Vector3.ZERO, null, 8, "IslandFaucetSpout")
	PropFactory.box(holder, Vector3(0.09, 0.03, 0.12), Vector3(sink_x + 0.13, 0.98, 0.16), accent.lightened(0.10), Vector3.ZERO, null, "IslandSoapPump")
	# Verrerie de paillasse : béchers, erlenmeyer, éprouvettes.
	var glass := PropFactory.mat(Color(0.72, 0.88, 0.94, 0.42), 0.0, 0.12)
	var liq := PropFactory.mat(accent.lightened(0.18), 0.35, 0.2)
	for i in 3:
		var bx := -0.22 + float(i) * 0.17
		var bh := 0.11 + float(i % 2) * 0.055
		PropFactory.cyl(holder, 0.050, 0.055, bh, Vector3(bx, 0.94 + bh * 0.5, -0.16), Color.WHITE, Vector3.ZERO, glass, 12, "IslandBeaker_%d" % i)
		PropFactory.cyl(holder, 0.042, 0.046, bh * 0.45, Vector3(bx, 0.925 + bh * 0.45 * 0.5, -0.16), Color.WHITE, Vector3.ZERO, liq, 10, "IslandBeakerLiquid_%d" % i)
	PropFactory.sphere(holder, 0.105, Vector3(0.44, 1.00, 0.10), Color.WHITE, Vector3(1.0, 1.05, 1.0), glass, "IslandFlask")
	PropFactory.cyl(holder, 0.042, 0.045, 0.15, Vector3(0.44, 1.14, 0.10), Color.WHITE, Vector3.ZERO, glass, 10, "IslandFlaskNeck")
	PropFactory.cyl(holder, 0.070, 0.080, 0.045, Vector3(0.44, 0.955, 0.10), accent.lightened(0.25), Vector3.ZERO, liq, 10, "IslandFlaskLiquid")
	PropFactory.box(holder, Vector3(0.36, 0.055, 0.18), Vector3(0.46, 0.935, -0.20), Color(0.26, 0.32, 0.38), Vector3.ZERO, null, "IslandTubeRack")
	for k in 4:
		PropFactory.cyl(holder, 0.020, 0.020, 0.20, Vector3(0.31 + float(k) * 0.085, 1.02, -0.20), Color(0.70, 0.86, 0.92, 0.72), Vector3.ZERO, PropFactory.mat(Color(0.76, 0.90, 0.96, 0.7), 0.1, 0.15), 8, "IslandTube_%d" % k)
	# Analyseur de paillasse à écran lumineux (côté est de l'îlot).
	var an_x := 0.82
	PropFactory.box(holder, Vector3(0.34, 0.30, 0.32), Vector3(an_x, 1.06, 0.16), Color(0.18, 0.22, 0.27), Vector3.ZERO, null, "IslandAnalyzer")
	PropFactory.box(holder, Vector3(0.25, 0.15, 0.022), Vector3(an_x, 1.10, -0.008), Color(0.08, 0.10, 0.12), Vector3.ZERO, null, "IslandAnalyzerBezel")
	world._flat_box(holder, Vector3(0.21, 0.115, 0.022), Vector3(an_x, 1.10, -0.018), accent.lightened(0.24), PropFactory.mat(accent.lightened(0.24), 1.2, 0.3), "IslandAnalyzerScreen")
	for k in 3:
		PropFactory.cyl(holder, 0.022, 0.022, 0.02, Vector3(an_x - 0.09 + float(k) * 0.09, 0.985, -0.018), [Color(0.34, 0.80, 0.56), Color(0.92, 0.74, 0.30), Color(0.32, 0.58, 0.84)][k], Vector3(90, 0, 0), null, 8, "IslandAnalyzerButton_%d" % k)
	PropFactory.box(holder, Vector3(0.20, 0.035, 0.04), Vector3(an_x, 1.225, 0.12), Color(0.30, 0.34, 0.38), Vector3.ZERO, null, "IslandAnalyzerHandle")
	PropFactory.box(holder, Vector3(0.04, 0.06, 0.26), Vector3(an_x - 0.07, 1.00, 0.26), Color(0.26, 0.30, 0.34), Vector3.ZERO, null, "IslandAnalyzerProbe")

func _add_tall_cabinet(world, root: Node3D, pos: Vector3, yaw_deg: float, look: Dictionary, accent: Color, idx: int) -> void:
	var holder := Node3D.new()
	holder.name = "LabTallCabinet_%d" % idx
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var frame := Color(0.28, 0.34, 0.40)
	var back := Color(0.16, 0.22, 0.27)
	var shelf_col := Color(0.78, 0.82, 0.84)
	var glass := PropFactory.mat(Color(0.66, 0.82, 0.90, 0.24), 0.0, 0.10)
	var w := 1.36
	var d := 0.54
	var h := 1.60
	PropFactory.box(holder, Vector3(w, 0.12, d), Vector3(0, 0.06, 0), Color(0.17, 0.20, 0.24), Vector3.ZERO, null, "TallCabinetPlinth_%d" % idx)
	PropFactory.box(holder, Vector3(w, h - 0.12, d - 0.04), Vector3(0, 0.12 + (h - 0.12) * 0.5, 0.01), back, Vector3.ZERO, null, "TallCabinetBack_%d" % idx)
	for sx in [-1.0, 1.0]:
		PropFactory.box(holder, Vector3(0.065, h - 0.10, d), Vector3(float(sx) * (w * 0.5 - 0.03), 0.12 + (h - 0.10) * 0.5, 0), frame, Vector3.ZERO, null, "TallCabinetPost_%d" % idx)
	PropFactory.box(holder, Vector3(w + 0.04, 0.075, d + 0.05), Vector3(0, h - 0.015, 0), frame, Vector3.ZERO, null, "TallCabinetCap_%d" % idx)
	PropFactory.box(holder, Vector3(w - 0.06, 0.05, d - 0.04), Vector3(0, 0.145, 0), shelf_col, Vector3.ZERO, null, "TallCabinetBottom_%d" % idx)
	for li in 3:
		var sy := 0.46 + float(li) * 0.34
		PropFactory.box(holder, Vector3(w - 0.16, 0.035, d - 0.14), Vector3(0, sy, 0), shelf_col, Vector3.ZERO, null, "TallCabinetShelf_%d_%d" % [idx, li])
		for k in 3:
			var ix := -0.38 + float(k) * 0.38
			if (k + li + idx) % 3 == 0:
				var bh := 0.20 + 0.04 * float((k + idx) % 2)
				PropFactory.cyl(holder, 0.050, 0.055, bh, Vector3(ix, sy + 0.02 + bh * 0.5, -0.02), Color(0.46, 0.72, 0.78).lerp(Color(0.80, 0.70, 0.56), 0.28 * float((k + li) % 3)), Vector3.ZERO, null, 10, "TallCabinetFlask_%d_%d_%d" % [idx, li, k])
			else:
				PropFactory.box(holder, Vector3(0.26, 0.18, 0.22), Vector3(ix, sy + 0.11, 0.0), Color(0.72, 0.76, 0.78).lerp(accent.darkened(0.2), 0.18), Vector3.ZERO, null, "TallCabinetBin_%d_%d_%d" % [idx, li, k])
	for sx in [-1.0, 1.0]:
		PropFactory.box(holder, Vector3(0.60, h - 0.30, 0.025), Vector3(float(sx) * 0.32, 0.12 + (h - 0.30) * 0.5 + 0.04, -d * 0.5 + 0.015), Color.WHITE, Vector3.ZERO, glass, "TallCabinetGlass_%d" % idx)
		PropFactory.box(holder, Vector3(0.030, 0.24, 0.035), Vector3(float(sx) * 0.055, 0.88, -d * 0.5 - 0.012), shelf_col, Vector3.ZERO, null, "TallCabinetHandle_%d" % idx)
	PropFactory.box(holder, Vector3(0.05, h - 0.30, 0.04), Vector3(0, 0.12 + (h - 0.30) * 0.5 + 0.04, -d * 0.5 - 0.005), frame, Vector3.ZERO, null, "TallCabinetMullion_%d" % idx)
	world._flat_box(holder, Vector3(w - 0.16, 0.035, 0.05), Vector3(0, h - 0.10, -d * 0.5 + 0.03), Color(0.86, 0.96, 1.0), PropFactory.mat(Color(0.80, 0.93, 1.0), 1.15, 0.32), "TallCabinetLight_%d" % idx)
	PropFactory.box(holder, Vector3(0.30, 0.10, 0.18), Vector3(0, h + 0.08, 0.08), Color(0.32, 0.37, 0.42), Vector3.ZERO, null, "TallCabinetVent_%d" % idx)

func _add_eyewash(root: Node3D, pos: Vector3, accent: Color) -> void:
	var holder := Node3D.new()
	holder.name = "LabEyewash"
	holder.position = pos
	root.add_child(holder)
	var steel := Color(0.46, 0.51, 0.56)
	var safety_green := Color(0.22, 0.62, 0.38)
	PropFactory.cyl(holder, 0.22, 0.26, 0.035, Vector3(0, 0.018, 0), Color(0.22, 0.25, 0.28), Vector3.ZERO, null, 16, "EyewashBase")
	PropFactory.cyl(holder, 0.042, 0.050, 1.16, Vector3(0, 0.60, 0), steel, Vector3.ZERO, null, 10, "EyewashPole")
	PropFactory.cyl(holder, 0.022, 0.022, 0.24, Vector3(0.11, 1.16, 0), steel, Vector3(0, 0, 90), null, 8, "EyewashArm")
	PropFactory.cyl(holder, 0.022, 0.022, 0.16, Vector3(0.21, 1.10, 0.06), steel, Vector3(0, 0, 0), null, 8, "EyewashSpout")
	PropFactory.cyl(holder, 0.085, 0.13, 0.12, Vector3(0.21, 0.86, 0.06), accent.lightened(0.25), Vector3.ZERO, null, 12, "EyewashBowl")
	PropFactory.cyl(holder, 0.10, 0.10, 0.025, Vector3(0.21, 0.93, 0.06), steel, Vector3.ZERO, null, 12, "EyewashRim")
	PropFactory.box(holder, Vector3(0.05, 0.22, 0.05), Vector3(0.0, 1.08, -0.06), Color(0.86, 0.72, 0.24), Vector3.ZERO, null, "EyewashValve")
	PropFactory.box(holder, Vector3(0.30, 0.30, 0.05), Vector3(0, 1.33, -0.06), Color(0.90, 0.93, 0.91), Vector3.ZERO, null, "EyewashSignBoard")
	PropFactory.box(holder, Vector3(0.10, 0.24, 0.035), Vector3(0, 1.33, -0.092), safety_green, Vector3.ZERO, null, "EyewashSignV")
	PropFactory.box(holder, Vector3(0.24, 0.10, 0.035), Vector3(0, 1.33, -0.093), safety_green, Vector3.ZERO, null, "EyewashSignH")
	PropFactory.cyl(holder, 0.06, 0.07, 0.30, Vector3(0.24, 0.28, 0.06), Color(0.34, 0.68, 0.86), Vector3.ZERO, null, 10, "EyewashBottle")

func _add_sample_cart(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color) -> void:
	var holder := Node3D.new()
	holder.name = "LabSampleCart"
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var steel := Color(0.46, 0.51, 0.56)
	var shelf := Color(0.78, 0.82, 0.84)
	PropFactory.box(holder, Vector3(0.94, 0.055, 0.56), Vector3(0, 0.84, 0), shelf, Vector3.ZERO, null, "SampleCartTop")
	PropFactory.box(holder, Vector3(0.86, 0.045, 0.50), Vector3(0, 0.40, 0), shelf.darkened(0.12), Vector3.ZERO, null, "SampleCartLowShelf")
	for sx in [-0.42, 0.42]:
		for sz in [-0.22, 0.22]:
			PropFactory.box(holder, Vector3(0.045, 0.80, 0.045), Vector3(float(sx), 0.44, float(sz)), steel, Vector3.ZERO, null, "SampleCartPost")
			PropFactory.cyl(holder, 0.06, 0.06, 0.045, Vector3(float(sx), 0.07, float(sz)), Color(0.13, 0.14, 0.16), Vector3(90, 0, 0), null, 10, "SampleCartWheel")
	PropFactory.box(holder, Vector3(0.045, 0.045, 0.50), Vector3(-0.48, 1.20, 0), steel, Vector3.ZERO, null, "SampleCartHandleBar")
	for sz in [-0.22, 0.22]:
		PropFactory.box(holder, Vector3(0.045, 0.34, 0.045), Vector3(-0.46, 1.02, float(sz)), steel, Vector3.ZERO, null, "SampleCartHandlePost")
	world._flat_box(holder, Vector3(0.82, 0.03, 0.028), Vector3(0, 0.775, -0.29), accent.darkened(0.20), null, "SampleCartTrim")
	# Rack d'éprouvettes, flacons et boîtes d'échantillons sur le plateau supérieur.
	PropFactory.box(holder, Vector3(0.40, 0.055, 0.20), Vector3(-0.20, 0.895, -0.04), Color(0.26, 0.32, 0.38), Vector3.ZERO, null, "SampleRack")
	for k in 4:
		PropFactory.cyl(holder, 0.022, 0.022, 0.18, Vector3(-0.35 + float(k) * 0.10, 0.98, -0.04), [accent.lightened(0.2), Color(0.82, 0.66, 0.32), Color(0.74, 0.88, 0.94)][k % 3], Vector3.ZERO, null, 8, "SampleTube_%d" % k)
	PropFactory.box(holder, Vector3(0.24, 0.16, 0.22), Vector3(0.26, 0.95, 0.05), Color(0.70, 0.76, 0.78), Vector3.ZERO, null, "SampleBoxA")
	PropFactory.box(holder, Vector3(0.20, 0.12, 0.18), Vector3(0.24, 0.925, -0.15), Color(0.80, 0.68, 0.52), Vector3(0, 8, 0), null, "SampleBoxB")
	world._flat_box(holder, Vector3(0.16, 0.035, 0.025), Vector3(0.26, 0.97, -0.071), accent.darkened(0.1), null, "SampleBoxLabel")
	PropFactory.box(holder, Vector3(0.30, 0.16, 0.26), Vector3(-0.15, 0.52, 0.0), Color(0.62, 0.68, 0.70), Vector3.ZERO, null, "SampleCartCaseA")
	PropFactory.box(holder, Vector3(0.26, 0.14, 0.22), Vector3(0.22, 0.51, 0.02), Color(0.74, 0.62, 0.46), Vector3(0, -5, 0), null, "SampleCartCaseB")
