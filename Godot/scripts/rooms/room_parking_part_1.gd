extends "res://scripts/rooms/room_module.gd"
## Parking visiteur : trois places à gauche, passage piéton, numérotation 1–3,
## trottoirs et bordures, borne de recharge, voiture en place 3, horodateur,
## mobilier urbain, jardinières, panneau parking et deux lampadaires.

func lot_slab_colors() -> Dictionary:
	return {"base": Color(0.22, 0.25, 0.30), "deck": Color(0.33, 0.36, 0.41)}

func build_lot(world, root: Node3D, look: Dictionary) -> void:
	var accent: Color = look.get("trim", Color(0.92, 0.86, 0.70))
	var white := Color(0.90, 0.92, 0.93)
	var bounds := [-3.55, -1.18, 1.18, 3.55]
	for i in 4:
		world._flat_box(root, Vector3(5.70, 0.012, 0.10), Vector3(-3.58, 0.116, float(bounds[i])), white, null, "LotStallLine_%d" % i)
	world._flat_box(root, Vector3(0.10, 0.012, 7.25), Vector3(-0.70, 0.116, 0.0), white, null, "LotCenterLine")
	world._flat_box(root, Vector3(0.38, 0.018, 7.3), Vector3(-6.40, 0.117, 0.0), Color(0.95, 0.74, 0.30), null, "LotYellowBand")
	var centers := [-2.365, 0.0, 2.365]
	for i in 3:
		var cz := float(centers[i])
		PropFactory.box(root, Vector3(0.22, 0.11, 1.12), Vector3(-5.90, 0.165, cz), Color(0.70, 0.72, 0.72), Vector3.ZERO, null, "LotWheelStop_%d" % i)
		world._flat_box(root, Vector3(0.16, 0.012, 0.50), Vector3(-5.90, 0.226, cz), Color(0.95, 0.78, 0.36), null, "LotWheelStopMark_%d" % i)
		world._floor_digit(root, i + 1, Vector2(-1.35, cz), 0.34, 0.62, white, "LotBayDigit_%d" % (i + 1))
	for i in 5:
		world._flat_box(root, Vector3(0.46, 0.012, 6.5), Vector3(1.45 + float(i) * 0.72, 0.116, 0.0), white, null, "LotCrosswalk_%d" % i)
	world._add_floor_chevrons(root, Vector3(5.15, 0.0, 1.9), Vector3(0.0, 0.0, -1.0), 3, accent, "LotEntryChevron", 0.58, 0.124)
	# Trottoirs surélevés le long des bords nord et sud (côté ouest), joints et bordures.
	for sz in [-1.0, 1.0]:
		var sz_f := float(sz)
		_build_sidewalk(world, root, Vector3(-2.76, 0.11, sz_f * 3.52), 5.5, 0.44, sz_f, "LotSidewalk_%d" % (0 if sz_f < 0.0 else 1))
		# Bandes podotactiles au débouché du passage piéton.
		world._flat_box(root, Vector3(1.10, 0.014, 0.28), Vector3(2.88, 0.142, sz_f * 3.32), Color(0.93, 0.76, 0.30), null, "LotTactilePad_%d" % (0 if sz_f < 0.0 else 1))
		for i in 5:
			PropFactory.cyl(root, 0.022, 0.022, 0.014, Vector3(2.48 + float(i) * 0.20, 0.151, sz_f * 3.32), Color(0.74, 0.58, 0.20), Vector3.ZERO, null, 8, "LotTactileDot_%d_%d" % [0 if sz_f < 0.0 else 1, i])
		# Mobilier posé sur le dessus du trottoir (y = 0,2305).
		var top_y := 0.2305
		world._flat_box(root, Vector3(1.10, 0.012, 0.26), Vector3(-2.76, top_y + 0.006, sz_f * 3.52), Color(0.62, 0.65, 0.66), null, "LotSidewalkInlay_%d" % (0 if sz_f < 0.0 else 1))
		world._flat_box(root, Vector3(0.80, 0.008, 0.12), Vector3(-2.76, top_y + 0.016, sz_f * 3.52), Color(0.94, 0.78, 0.34), null, "LotSidewalkGuide_%d" % (0 if sz_f < 0.0 else 1))
	# Potelets de protection aux angles du passage piéton.
	for px in [1.10, 4.68]:
		for sz in [-1.0, 1.0]:
			_add_bollard(root, Vector3(float(px), 0.11, float(sz) * 3.36), Color(0.24, 0.27, 0.31), Color(0.94, 0.76, 0.28), "LotCrossBollard_%d_%d" % [int(px * 10.0), 0 if float(sz) < 0.0 else 1])
	# Jardinières historiques + grande jardinière fleurie au sud-ouest.
	add_lot_planter(world, root, 0.35, -3.15, 0.85, 0.85, Color(0.26, 0.62, 0.38), 0, "LotPlanterA")
	add_lot_planter(world, root, 0.35, 3.15, 0.85, 0.85, Color(0.26, 0.62, 0.38), 1, "LotPlanterB")
	add_lot_planter(world, root, -5.95, 3.22, 0.78, 0.46, Color(0.24, 0.58, 0.38), 2, "LotPlanterNW")
	add_lot_lamp(world, root, 5.85, -3.05, accent, "LotLampA")
	add_lot_lamp(world, root, 5.85, 3.05, accent, "LotLampB")
	# Mobilier urbain sur le trottoir ouest : banc, corbeille, fleurs.
	_add_bench(world, root, Vector3(-3.35, 0.2305, -3.44), 180.0, Color(0.54, 0.42, 0.30), Color(0.20, 0.23, 0.27), "LotBench")
	_add_litter_bin(root, Vector3(-2.18, 0.2305, -3.42), Color(0.24, 0.30, 0.34), accent, "LotBin")
	for i in 4:
		var fx := -5.40 + float(i) * 0.25
		_add_flower_cluster(root, Vector3(fx, 0.2305, -3.48), [Color(0.92, 0.46, 0.36), Color(0.94, 0.78, 0.32), Color(0.76, 0.54, 0.86), Color(0.94, 0.62, 0.72)][i], i)
	# Horodateur solaire sur le trottoir nord, côté passage piéton.
	_add_parking_meter(world, root, Vector3(5.05, 0.11, 3.34), accent, "LotPayStation")
	# Panneau de parking à l'entrée ouest et totem d'information.
	_add_parking_sign(world, root, Vector3(-4.82, 0.2305, 3.50), accent, "LotParkSign")
	_add_info_totem(world, root, Vector3(4.86, 0.11, -3.26), accent, "LotInfoTotem")
	# Borne de recharge de la place 1.
	_add_ev_charger(world, root, Vector3(-6.42, 0.11, -2.365), accent, "LotEvCharger")
	world._flat_box(root, Vector3(0.50, 0.012, 0.34), Vector3(-4.72, 0.124, -2.365), Color(0.26, 0.72, 0.64), null, "LotEvGroundMark")
	for i in 2:
		world._flat_box(root, Vector3(0.24, 0.014, 0.055), Vector3(-4.86 + float(i) * 0.11, 0.132, -2.365), Color(0.92, 0.96, 0.94), null, "LotEvBolt_%d" % i, Vector3(0, 0, 0))
	world._flat_box(root, Vector3(0.055, 0.014, 0.18), Vector3(-4.79, 0.132, -2.33), Color(0.92, 0.96, 0.94), null, "LotEvBoltStem", Vector3(0, 0, 18))
	# Voiture compacte stationnée sur la place 3.
	_add_parked_car(root, Vector3(-3.42, 0.11, 2.365), 0.0, Color(0.30, 0.48, 0.64), Color(0.18, 0.21, 0.26), "LotCarBay3")
	# Râtelier à vélos sur le trottoir nord-ouest.
	for i in 2:
		_add_bike_hoop(root, Vector3(-2.08 + float(i) * 0.66, 0.2305, 3.50), accent, "LotBikeHoop_%d" % i)
	_add_bike(root, Vector3(-1.75, 0.2305, 3.48), Color(0.82, 0.34, 0.28), 4.0, "LotBike")

func accent_light_positions() -> Array:
	return [Vector3(5.85, 2.4, -3.05), Vector3(5.85, 2.4, 3.05), Vector3(-6.42, 1.75, -2.365)]

func _build_sidewalk(world, root: Node3D, center: Vector3, length: float, depth: float, _edge_sign: float, prefix: String) -> void:
	PropFactory.box(root, Vector3(length, 0.095, depth), center + Vector3(0, 0.0475, 0), Color(0.63, 0.66, 0.68), Vector3.ZERO, null, prefix + "_Curb")
	world._flat_box(root, Vector3(length - 0.10, 0.025, depth - 0.10), center + Vector3(0, 0.108, 0), Color(0.72, 0.74, 0.75), null, prefix + "_Deck")
	var n := int(round(length / 1.10))
	for i in range(1, n):
		var jx := center.x - length * 0.5 + float(i) * (length / float(n))
		world._flat_box(root, Vector3(0.035, 0.008, depth - 0.12), Vector3(jx, 0.124, center.z), Color(0.46, 0.50, 0.53), null, "%s_Joint_%d" % [prefix, i])
	world._flat_box(root, Vector3(length, 0.02, 0.05), center + Vector3(0, 0.035, -depth * 0.5), Color(0.88, 0.76, 0.44), null, prefix + "_KerbEdge")

func _add_bollard(root: Node3D, pos: Vector3, metal: Color, accent: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.16, 0.19, 0.045, pos + Vector3(0, 0.022, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, 12, node_name + "_Base")
	PropFactory.cyl(root, 0.065, 0.075, 0.72, pos + Vector3(0, 0.40, 0), metal, Vector3.ZERO, null, 12, node_name + "_Post")
	for i in 2:
		PropFactory.cyl(root, 0.076, 0.076, 0.075, pos + Vector3(0, 0.56 + float(i) * 0.17, 0), accent, Vector3.ZERO, null, 12, node_name + "_Band_%d" % i)
	PropFactory.sphere(root, 0.082, pos + Vector3(0, 0.77, 0), metal.lightened(0.10), Vector3.ONE, null, node_name + "_Cap", 12, 7)

func _add_bench(world, root: Node3D, pos: Vector3, yaw_deg: float, wood: Color, metal: Color, node_name: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	for i in 4:
		PropFactory.box(holder, Vector3(1.42, 0.045, 0.11), Vector3(0, 0.44, -0.14 + float(i) * 0.095), wood.lightened(0.04 * float(i % 2)), Vector3.ZERO, null, "%s_Slat_%d" % [node_name, i])
	for sx in [-0.52, 0.52]:
		PropFactory.box(holder, Vector3(0.06, 0.40, 0.40), Vector3(float(sx), 0.22, 0.0), metal, Vector3.ZERO, null, node_name + "_Leg")
	for sz in [-1.0, 1.0]:
		PropFactory.box(holder, Vector3(0.60, 0.06, 0.06), Vector3(0, 0.62, float(sz) * 0.15), metal, Vector3.ZERO, null, node_name + "_ArmRest")
	for i in 3:
		PropFactory.box(holder, Vector3(1.42, 0.095, 0.04), Vector3(0, 0.52 + float(i) * 0.115, 0.225), wood.darkened(0.04), Vector3(-8, 0, 0), null, "%s_BackSlat_%d" % [node_name, i])
	PropFactory.box(holder, Vector3(0.44, 0.055, 0.035), Vector3(0.28, 0.78, -0.02), Color(0.82, 0.34, 0.28), Vector3(0, 0, 5), null, node_name + "_Book")

func _add_litter_bin(root: Node3D, pos: Vector3, body: Color, accent: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.18, 0.15, 0.62, pos + Vector3(0, 0.31, 0), body, Vector3.ZERO, null, 14, node_name + "_Body")
	PropFactory.cyl(root, 0.20, 0.20, 0.055, pos + Vector3(0, 0.64, 0), body.lightened(0.12), Vector3.ZERO, null, 14, node_name + "_Lid")
	PropFactory.cyl(root, 0.065, 0.065, 0.012, pos + Vector3(0, 0.67, 0), Color(0.10, 0.12, 0.14), Vector3.ZERO, null, 12, node_name + "_Opening")
	PropFactory.cyl(root, 0.186, 0.186, 0.045, pos + Vector3(0, 0.42, 0), accent, Vector3.ZERO, null, 14, node_name + "_Band")
	PropFactory.cyl(root, 0.21, 0.23, 0.05, pos + Vector3(0, 0.025, 0), Color(0.22, 0.24, 0.27), Vector3.ZERO, null, 14, node_name + "_Base")

func _add_flower_cluster(root: Node3D, pos: Vector3, flower: Color, idx: int) -> void:
	PropFactory.box(root, Vector3(0.26, 0.16, 0.24), pos + Vector3(0, 0.08, 0), Color(0.52, 0.44, 0.34), Vector3.ZERO, null, "LotFlowerBox_%d" % idx)
	for i in 3:
		PropFactory.sphere(root, 0.075, pos + Vector3(-0.08 + float(i) * 0.08, 0.20 + float(i % 2) * 0.04, 0.02 * float(i % 2)), Color(0.28, 0.58, 0.34), Vector3(1.1, 0.85, 0.9), null, "LotFlowerLeaf_%d_%d" % [idx, i], 10, 6)
		PropFactory.sphere(root, 0.045, pos + Vector3(-0.07 + float(i) * 0.075, 0.27 + float(i % 2) * 0.035, 0.05), flower, Vector3.ONE, null, "LotFlower_%d_%d" % [idx, i], 8, 5)

func _add_parking_meter(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	var metal := Color(0.26, 0.30, 0.34)
	PropFactory.box(root, Vector3(0.30, 0.08, 0.28), pos + Vector3(0, 0.04, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, node_name + "_Base")
	PropFactory.box(root, Vector3(0.16, 0.92, 0.15), pos + Vector3(0, 0.54, 0), metal, Vector3.ZERO, null, node_name + "_Pole")
	PropFactory.box(root, Vector3(0.42, 0.62, 0.26), pos + Vector3(0, 1.28, 0), accent.darkened(0.28), Vector3.ZERO, null, node_name + "_Body")
	PropFactory.box(root, Vector3(0.36, 0.20, 0.025), pos + Vector3(0, 1.40, -0.14), Color(0.08, 0.12, 0.16), Vector3.ZERO, null, node_name + "_Screen")
	world._flat_box(root, Vector3(0.28, 0.14, 0.03), pos + Vector3(0, 1.40, -0.155), Color(0.36, 0.82, 0.88), PropFactory.mat(Color(0.36, 0.82, 0.88), 0.75, 0.3), node_name + "_ScreenGlow")
	for i in 3:
		for j in 2:
			PropFactory.box(root, Vector3(0.075, 0.065, 0.025), pos + Vector3(-0.09 + float(i) * 0.09, 1.18 - float(j) * 0.09, -0.142), Color(0.86, 0.88, 0.86), Vector3.ZERO, null, "%s_Key_%d_%d" % [node_name, i, j])
	PropFactory.box(root, Vector3(0.52, 0.035, 0.32), pos + Vector3(0, 1.63, 0.0), Color(0.12, 0.18, 0.26), Vector3(12, 0, 0), null, node_name + "_SolarPanel")
	world._flat_box(root, Vector3(0.44, 0.018, 0.24), pos + Vector3(0, 1.652, -0.01), Color(0.22, 0.42, 0.64), PropFactory.mat(Color(0.22, 0.42, 0.64), 0.10, 0.25), node_name + "_SolarCells", Vector3(12, 0, 0))
	PropFactory.box(root, Vector3(0.14, 0.10, 0.04), pos + Vector3(0.0, 1.04, -0.13), Color(0.12, 0.14, 0.17), Vector3.ZERO, null, node_name + "_CardSlot")

func _add_parking_sign(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	var metal := Color(0.30, 0.33, 0.37)
	var blue := Color(0.16, 0.40, 0.70)
	PropFactory.box(root, Vector3(0.28, 0.10, 0.28), pos + Vector3(0, 0.05, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, node_name + "_Base")
	PropFactory.cyl(root, 0.035, 0.045, 2.02, pos + Vector3(0, 1.06, 0), metal, Vector3.ZERO, null, 10, node_name + "_Pole")
	PropFactory.box(root, Vector3(0.66, 0.66, 0.07), pos + Vector3(0, 2.02, 0), blue, Vector3.ZERO, null, node_name + "_Panel")
	world._flat_box(root, Vector3(0.56, 0.56, 0.025), pos + Vector3(0, 2.02, -0.05), Color(0.94, 0.96, 0.96), null, node_name + "_PanelRim")
	world._flat_box(root, Vector3(0.48, 0.48, 0.035), pos + Vector3(0, 2.02, -0.058), blue, null, node_name + "_PanelField")
	world._flat_box(root, Vector3(0.105, 0.32, 0.04), pos + Vector3(-0.095, 2.02, -0.07), Color(0.96, 0.97, 0.96), null, node_name + "_PStem")
	PropFactory.cyl(root, 0.105, 0.105, 0.04, pos + Vector3(0.015, 2.14, -0.07), Color(0.96, 0.97, 0.96), Vector3(90, 0, 0), null, 16, node_name + "_PLoop")
	PropFactory.cyl(root, 0.058, 0.058, 0.045, pos + Vector3(0.015, 2.14, -0.075), blue, Vector3(90, 0, 0), null, 14, node_name + "_PLoopHole")
	PropFactory.box(root, Vector3(0.34, 0.14, 0.035), pos + Vector3(0, 1.56, -0.02), accent, Vector3.ZERO, null, node_name + "_ArrowPanel")
	world._flat_box(root, Vector3(0.20, 0.045, 0.03), pos + Vector3(0, 1.56, -0.042), Color(0.18, 0.20, 0.22), null, node_name + "_Arrow")

func _add_info_totem(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	PropFactory.box(root, Vector3(0.34, 0.08, 0.28), pos + Vector3(0, 0.04, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, node_name + "_Base")
	PropFactory.box(root, Vector3(0.16, 1.16, 0.13), pos + Vector3(0, 0.66, 0), Color(0.26, 0.30, 0.34), Vector3.ZERO, null, node_name + "_Pole")
	PropFactory.box(root, Vector3(0.62, 0.76, 0.11), pos + Vector3(0, 1.54, 0), Color(0.16, 0.22, 0.28), Vector3.ZERO, null, node_name + "_Board")
	world._flat_box(root, Vector3(0.54, 0.10, 0.025), pos + Vector3(0, 1.80, -0.07), accent, null, node_name + "_Band")
	world._flat_box(root, Vector3(0.42, 0.06, 0.025), pos + Vector3(-0.04, 1.64, -0.072), Color(0.84, 0.88, 0.88), null, node_name + "_LineA")
	world._flat_box(root, Vector3(0.32, 0.05, 0.025), pos + Vector3(-0.09, 1.52, -0.072), Color(0.72, 0.80, 0.82), null, node_name + "_LineB")
	world._flat_box(root, Vector3(0.26, 0.05, 0.025), pos + Vector3(-0.12, 1.40, -0.072), Color(0.72, 0.80, 0.82), null, node_name + "_LineC")
	for i in 3:
		PropFactory.box(root, Vector3(0.10, 0.10, 0.025), pos + Vector3(-0.18 + float(i) * 0.18, 1.25, -0.072), [Color(0.26, 0.66, 0.44), Color(0.86, 0.66, 0.28), Color(0.28, 0.54, 0.74)][i], Vector3.ZERO, null, "%s_Icon_%d" % [node_name, i])

func _add_ev_charger(world, root: Node3D, pos: Vector3, _accent: Color, node_name: String) -> void:
	var body := Color(0.88, 0.90, 0.90)
	var dark := Color(0.18, 0.22, 0.27)
	var teal := Color(0.20, 0.74, 0.62)
	PropFactory.box(root, Vector3(0.34, 0.10, 0.50), pos + Vector3(0, 0.05, 0), dark, Vector3.ZERO, null, node_name + "_Base")
	PropFactory.box(root, Vector3(0.26, 1.36, 0.40), pos + Vector3(0, 0.78, 0), body, Vector3.ZERO, null, node_name + "_Body")
	PropFactory.box(root, Vector3(0.30, 0.08, 0.44), pos + Vector3(0, 1.49, 0), teal.darkened(0.10), Vector3.ZERO, null, node_name + "_Cap")
	PropFactory.box(root, Vector3(0.03, 0.34, 0.24), pos + Vector3(0.135, 1.12, 0), Color(0.08, 0.12, 0.15), Vector3.ZERO, null, node_name + "_Screen")
	world._flat_box(root, Vector3(0.025, 0.26, 0.18), pos + Vector3(0.152, 1.12, 0), Color(0.42, 0.86, 0.78), PropFactory.mat(Color(0.42, 0.86, 0.78), 0.75, 0.3), node_name + "_ScreenGlow")
	PropFactory.box(root, Vector3(0.04, 0.055, 0.11), pos + Vector3(0.145, 0.80, 0), teal, Vector3.ZERO, null, node_name + "_StatusLed")
	world._flat_box(root, Vector3(0.02, 0.36, 0.035), pos + Vector3(0.135, 0.48, -0.07), teal, null, node_name + "_Stripe")
	# Câble enroulé et prise suspendue sur le flanc.
	PropFactory.cyl(root, 0.03, 0.03, 0.38, pos + Vector3(0.0, 1.00, -0.225), dark, Vector3(0, 0, 90), null, 8, node_name + "_CableBar")
	for i in 3:
		PropFactory.cyl(root, 0.17, 0.17, 0.022, pos + Vector3(0.0, 1.00, -0.23 - float(i) * 0.016), dark.lightened(0.04 * float(i)), Vector3(90, 0, 0), null, 16, node_name + "_CableLoop_%d" % i)
	PropFactory.box(root, Vector3(0.11, 0.16, 0.09), pos + Vector3(0.0, 0.80, -0.29), teal, Vector3.ZERO, null, node_name + "_Plug")
	PropFactory.box(root, Vector3(0.03, 0.09, 0.03), pos + Vector3(0.0, 0.70, -0.29), teal.darkened(0.18), Vector3.ZERO, null, node_name + "_PlugGrip")

func _add_bike_hoop(root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	var metal := Color(0.50, 0.54, 0.58)
	PropFactory.box(root, Vector3(0.10, 0.05, 0.86), pos + Vector3(0, 0.03, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, node_name + "_Rail")
	for sz in [-0.34, 0.34]:
		PropFactory.cyl(root, 0.032, 0.035, 0.72, pos + Vector3(0, 0.38, float(sz)), metal, Vector3.ZERO, null, 10, node_name + "_Post")
	PropFactory.cyl(root, 0.032, 0.032, 0.70, pos + Vector3(0, 0.74, 0), metal, Vector3(90, 0, 0), null, 10, node_name + "_Top")
	PropFactory.box(root, Vector3(0.04, 0.10, 0.30), pos + Vector3(0, 0.80, 0), accent, Vector3.ZERO, null, node_name + "_Accent")

func _add_bike(root: Node3D, pos: Vector3, frame_col: Color, yaw_deg: float, node_name: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
	root.add_child(holder)
	var tire := Color(0.10, 0.11, 0.13)
	var metal := Color(0.62, 0.65, 0.68)
	for sx in [-0.54, 0.54]:
		PropFactory.cyl(holder, 0.30, 0.30, 0.045, Vector3(float(sx), 0.31, 0), tire, Vector3(90, 0, 0), null, 20, node_name + "_Tire")
		PropFactory.cyl(holder, 0.24, 0.24, 0.052, Vector3(float(sx), 0.31, 0), Color(0.28, 0.32, 0.35), Vector3(90, 0, 0), null, 18, node_name + "_Rim")
		PropFactory.cyl(holder, 0.055, 0.055, 0.06, Vector3(float(sx), 0.31, 0), metal, Vector3(90, 0, 0), null, 10, node_name + "_Hub")
	PropFactory.box(holder, Vector3(0.62, 0.045, 0.04), Vector3(0.02, 0.64, 0), frame_col, Vector3(0, 0, -8), null, node_name + "_TopTube")
	PropFactory.box(holder, Vector3(0.62, 0.04, 0.04), Vector3(0.06, 0.45, 0), frame_col, Vector3(0, 0, 22), null, node_name + "_DownTube")
	PropFactory.box(holder, Vector3(0.44, 0.04, 0.04), Vector3(-0.20, 0.51, 0), frame_col, Vector3(0, 0, 68), null, node_name + "_SeatTube")
	PropFactory.box(holder, Vector3(0.05, 0.42, 0.04), Vector3(0.48, 0.55, 0), metal, Vector3(0, 0, -16), null, node_name + "_Fork")
	PropFactory.box(holder, Vector3(0.06, 0.035, 0.42), Vector3(0.42, 0.80, 0), metal, Vector3.ZERO, null, node_name + "_Handlebar")
	PropFactory.box(holder, Vector3(0.24, 0.055, 0.12), Vector3(-0.24, 0.79, 0), Color(0.12, 0.13, 0.15), Vector3.ZERO, null, node_name + "_Saddle")
	PropFactory.box(holder, Vector3(0.22, 0.16, 0.26), Vector3(0.64, 0.56, 0), Color(0.68, 0.56, 0.38), Vector3.ZERO, null, node_name + "_Basket")

func _add_parked_car(root: Node3D, pos: Vector3, yaw_deg: float, body_col: Color, dark: Color, node_name: String) -> void:
	var car := Node3D.new()
	car.name = node_name
	car.position = pos
	car.rotation_degrees.y = yaw_deg
	root.add_child(car)
	var glass := Color(0.20, 0.30, 0.38)
	var glass_mat := PropFactory.mat(glass, 0.10, 0.12)
	# Bas de caisse, capot, coffre et toit.
	PropFactory.box(car, Vector3(3.34, 0.46, 1.62), Vector3(0, 0.56, 0), body_col, Vector3.ZERO, null, node_name + "_LowerBody")
	PropFactory.box(car, Vector3(0.94, 0.20, 1.54), Vector3(-1.16, 0.84, 0), body_col.lightened(0.06), Vector3.ZERO, null, node_name + "_Hood")
	PropFactory.box(car, Vector3(0.70, 0.20, 1.54), Vector3(1.30, 0.84, 0), body_col.darkened(0.04), Vector3.ZERO, null, node_name + "_Trunk")
	PropFactory.box(car, Vector3(1.86, 0.46, 1.44), Vector3(0.10, 1.18, 0), body_col.lightened(0.04), Vector3.ZERO, null, node_name + "_Cabin")
	PropFactory.box(car, Vector3(1.62, 0.07, 1.48), Vector3(0.08, 1.44, 0), body_col.lightened(0.12), Vector3.ZERO, null, node_name + "_Roof")
	# Vitres latérales, pare-brise et lunette arrière.
	for sz in [-1.0, 1.0]:
		PropFactory.box(car, Vector3(0.72, 0.30, 0.025), Vector3(-0.32, 1.21, float(sz) * 0.735), Color.WHITE, Vector3.ZERO, glass_mat, node_name + "_SideWindowF")
		PropFactory.box(car, Vector3(0.68, 0.30, 0.025), Vector3(0.46, 1.21, float(sz) * 0.735), Color.WHITE, Vector3.ZERO, glass_mat, node_name + "_SideWindowR")
		PropFactory.box(car, Vector3(0.055, 0.34, 0.04), Vector3(0.08, 1.20, float(sz) * 0.75), dark, Vector3.ZERO, null, node_name + "_Pillar")
	PropFactory.box(car, Vector3(0.04, 0.34, 1.28), Vector3(-0.86, 1.18, 0), Color.WHITE, Vector3(0, 0, -22), glass_mat, node_name + "_Windshield")
	PropFactory.box(car, Vector3(0.04, 0.30, 1.24), Vector3(1.04, 1.19, 0), Color.WHITE, Vector3(0, 0, 20), glass_mat, node_name + "_RearWindow")
	# Roues et passages de roues.
	for sx in [-1.05, 1.08]:
		for sz in [-1.0, 1.0]:
			PropFactory.cyl(car, 0.31, 0.31, 0.20, Vector3(float(sx), 0.31, float(sz) * 0.76), Color(0.10, 0.11, 0.13), Vector3(90, 0, 0), null, 18, node_name + "_Tire")
			PropFactory.cyl(car, 0.17, 0.17, 0.215, Vector3(float(sx), 0.31, float(sz) * 0.765), Color(0.68, 0.71, 0.74), Vector3(90, 0, 0), null, 14, node_name + "_Hubcap")
			PropFactory.cyl(car, 0.065, 0.065, 0.23, Vector3(float(sx), 0.31, float(sz) * 0.77), dark, Vector3(90, 0, 0), null, 10, node_name + "_WheelCap")
	# Boucliers, phares, feux, plaque et rétroviseurs.
	for sx in [-1.0, 1.0]:
		PropFactory.box(car, Vector3(0.12, 0.19, 1.56), Vector3(float(sx) * 1.64, 0.49, 0), dark, Vector3.ZERO, null, node_name + "_Bumper")
	for sz in [-1.0, 1.0]:
		PropFactory.box(car, Vector3(0.06, 0.13, 0.32), Vector3(-1.655, 0.72, float(sz) * 0.50), Color(0.98, 0.94, 0.78), Vector3.ZERO, PropFactory.mat(Color(1.0, 0.94, 0.76), 0.9, 0.3), node_name + "_Headlight")
		PropFactory.box(car, Vector3(0.06, 0.11, 0.30), Vector3(1.655, 0.72, float(sz) * 0.52), Color(0.80, 0.22, 0.20), Vector3.ZERO, PropFactory.mat(Color(0.95, 0.28, 0.22), 0.5, 0.3), node_name + "_Taillight")
		PropFactory.box(car, Vector3(0.16, 0.09, 0.12), Vector3(-0.68, 1.02, float(sz) * 0.86), body_col.darkened(0.08), Vector3.ZERO, null, node_name + "_Mirror")
	PropFactory.box(car, Vector3(0.035, 0.11, 0.44), Vector3(-1.69, 0.43, 0), Color(0.88, 0.89, 0.88), Vector3.ZERO, null, node_name + "_PlateF")
	PropFactory.box(car, Vector3(0.035, 0.11, 0.44), Vector3(1.69, 0.46, 0), Color(0.88, 0.89, 0.88), Vector3.ZERO, null, node_name + "_PlateR")
	PropFactory.box(car, Vector3(0.92, 0.02, 1.30), Vector3(0.10, 1.485, 0), body_col.lightened(0.24), Vector3.ZERO, null, node_name + "_RoofHighlight")
