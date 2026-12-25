extends "res://scripts/rooms/room_module.gd"
## Laboratoire. Paillasse et vitrine au sud, établis contre le mur nord.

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
	# Panneau de sécurité et croix verte près du mur ouest.
	world._add_wall_panel(root, -6.08, 1.15, 0.92, 0.66, Color(0.87, 0.91, 0.89), Color(0.32, 0.52, 0.42), "LabSafetyBoard", 3.665)
	world._flat_box(root, Vector3(0.16, 0.40, 0.03), Vector3(-6.08, 1.18, 3.615), Color(0.22, 0.62, 0.38), null, "LabSafetyCrossV")
	world._flat_box(root, Vector3(0.40, 0.16, 0.03), Vector3(-6.08, 1.18, 3.617), Color(0.22, 0.62, 0.38), null, "LabSafetyCrossH")
	world._flat_box(root, Vector3(0.66, 0.04, 0.025), Vector3(-6.08, 0.93, 3.612), Color(0.30, 0.38, 0.44), null, "LabSafetyBoardLine")

func build_decor(world, root: Node3D, accent: Color) -> void:
	# Îlot central de paillasse (lavabo, verrerie, analyseur) au sud-ouest, hors passage.
	_add_island_bench(world, root, Vector3(-3.35, 0.12, -2.42), 0.0, accent, 0)
	_add_tall_cabinet(world, root, Vector3(6.28, 0.12, -2.48), 90.0, accent, 1)

func accent_light_positions() -> Array:
	return [Vector3(3.25, 2.0, 2.55), Vector3(-4.30, 2.0, -2.45), Vector3(4.55, 2.0, -2.55)]

func _add_island_bench(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color, idx: int) -> void:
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

func _add_tall_cabinet(world, root: Node3D, pos: Vector3, yaw_deg: float, accent: Color, idx: int) -> void:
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
