extends "res://scripts/rooms/room_module.gd"
## Extension de parking : places 4 à 6, place PMR bleue, ombrière solaire sur la place 6,
## voiture électrique en place 5 et borne de recharge, trottoirs et bordures, mobilier
## urbain, haie en jardinières et panneaux de signalisation.

func lot_slab_colors() -> Dictionary:
	return {"base": Color(0.22, 0.26, 0.26), "deck": Color(0.34, 0.37, 0.36)}

func build_lot(world, root: Node3D, look: Dictionary) -> void:
	var accent: Color = look.get("trim", Color(0.56, 0.82, 0.74))
	var white := Color(0.90, 0.92, 0.93)
	var bounds := [-3.55, -1.18, 1.18, 3.55]
	for i in 4:
		world._flat_box(root, Vector3(5.70, 0.012, 0.10), Vector3(3.58, 0.116, float(bounds[i])), white, null, "LotStallLine_%d" % i)
	world._flat_box(root, Vector3(0.10, 0.012, 7.25), Vector3(0.70, 0.116, 0.0), white, null, "LotCenterLine")
	world._flat_box(root, Vector3(0.34, 0.018, 7.3), Vector3(6.40, 0.117, 0.0), accent.darkened(0.12), null, "LotTrimBand")
	# Place PMR (n°4) : fond bleu sobre + pictogramme fauteuil blanc.
	world._flat_box(root, Vector3(4.9, 0.008, 1.92), Vector3(3.55, 0.116, -2.365), Color(0.20, 0.43, 0.70), null, "LotAccessibleBay")
	var wcol := Color(0.94, 0.96, 0.97)
	PropFactory.cyl(root, 0.25, 0.25, 0.008, Vector3(2.52, 0.123, -2.55), wcol, Vector3.ZERO, null, 18, "LotAccessibleWheel")
	PropFactory.cyl(root, 0.15, 0.15, 0.010, Vector3(2.52, 0.124, -2.55), Color(0.20, 0.43, 0.70), Vector3.ZERO, null, 18, "LotAccessibleHub")
	world._flat_box(root, Vector3(0.08, 0.008, 0.42), Vector3(2.78, 0.123, -2.38), wcol, null, "LotAccessibleSeat")
	world._flat_box(root, Vector3(0.08, 0.008, 0.26), Vector3(2.92, 0.123, -2.19), wcol, null, "LotAccessibleBack")
	world._flat_box(root, Vector3(0.24, 0.008, 0.07), Vector3(2.42, 0.123, -2.17), wcol, null, "LotAccessibleFoot")
	# Plots d'arrêt des places 5 et 6, numérotation 4–6.
	for i in 2:
		var cz := 0.0 if i == 0 else 2.365
		PropFactory.box(root, Vector3(0.22, 0.11, 1.12), Vector3(5.92, 0.165, cz), Color(0.70, 0.72, 0.72), Vector3.ZERO, null, "LotWheelStop_%d" % i)
		world._flat_box(root, Vector3(0.16, 0.012, 0.50), Vector3(5.92, 0.226, cz), Color(0.95, 0.78, 0.36), null, "LotWheelStopMark_%d" % i)
	for i in 3:
		world._floor_digit(root, i + 4, Vector2(1.35, float([-2.365, 0.0, 2.365][i])), 0.34, 0.62, white, "LotBayDigit_%d" % (i + 4))
	# Trottoir sud-est surélevé, bordure est et joints.
	_build_sidewalk(world, root, Vector3(3.72, 0.11, -3.52), 5.5, 0.44, "LotSidewalkSE")
	for i in 4:
		world._flat_box(root, Vector3(0.055, 0.012, 0.28), Vector3(1.55 + float(i) * 0.45, 0.238, -3.42), Color(0.92, 0.94, 0.94), null, "LotAccessibleStripes_%d" % i)
	PropFactory.box(root, Vector3(0.18, 0.10, 6.98), Vector3(6.72, 0.16, 0.0), Color(0.58, 0.61, 0.62), Vector3.ZERO, null, "LotEastKerb")
	world._flat_box(root, Vector3(0.10, 0.018, 6.90), Vector3(6.72, 0.215, 0.0), accent.darkened(0.05), null, "LotEastKerbPaint")
	for i in 5:
		PropFactory.cyl(root, 0.028, 0.028, 0.014, Vector3(6.72, 0.229, -2.6 + float(i) * 1.3), Color(0.92, 0.94, 0.92), Vector3.ZERO, null, 8, "LotKerbStud_%d" % i)
	# Ombrière sur la place 6 et panneaux solaires.
	var frame_col := Color(0.20, 0.23, 0.26)
	for sx in [0.98, 6.15]:
		for sz in [1.30, 3.42]:
			PropFactory.box(root, Vector3(0.10, 2.35, 0.10), Vector3(float(sx), 1.285, float(sz)), frame_col, Vector3.ZERO, null, "LotCanopyPost")
			PropFactory.box(root, Vector3(0.24, 0.10, 0.24), Vector3(float(sx), 0.165, float(sz)), Color(0.44, 0.47, 0.49), Vector3.ZERO, null, "LotCanopyPostFoot")
	PropFactory.box(root, Vector3(5.40, 0.10, 0.12), Vector3(3.56, 2.50, 1.30), frame_col, Vector3.ZERO, null, "LotCanopyBeamS")
	PropFactory.box(root, Vector3(5.40, 0.10, 0.12), Vector3(3.56, 2.50, 3.42), frame_col, Vector3.ZERO, null, "LotCanopyBeamN")
	world._flat_box(root, Vector3(5.55, 0.08, 2.35), Vector3(3.56, 2.57, 2.36), accent.darkened(0.38), null, "LotCanopyRoof")
	_add_canopy_solar(world, root, accent)
	_add_canopy_lighting(world, root, accent)
	# Haie en jardinières le long de l'allée ouest + deux lampadaires.
	for i in 3:
		add_lot_planter(world, root, -5.85, -2.20 + float(i) * 2.50, 0.72, 1.35, Color(0.25, 0.60, 0.36), i, "LotHedge_%d" % i)
	add_lot_lamp(world, root, -5.85, -3.35, accent, "LotLampA")
	add_lot_lamp(world, root, -0.10, 3.15, accent, "LotLampB")
	world._add_floor_chevrons(root, Vector3(0.15, 0.0, -1.1), Vector3(-1.0, 0.0, 0.0), 2, accent, "LotExitChevron", 0.58, 0.124)
	# Mobilier de l'allée ouest : banc, corbeille, jardinière fleurie, totem, panneau PMR.
	_add_bench(root, Vector3(-3.95, 0.11, 3.30), 180.0, Color(0.54, 0.44, 0.32), Color(0.20, 0.23, 0.27), "LotBench")
	_add_litter_bin(root, Vector3(-2.72, 0.11, 3.36), Color(0.24, 0.30, 0.34), accent, "LotBin")
	add_lot_planter(world, root, -3.90, -3.32, 1.30, 0.46, Color(0.24, 0.58, 0.38), 3, "LotFlowerPlanterSW")
	for i in 5:
		_add_flower_cluster(root, Vector3(-4.36 + float(i) * 0.25, 0.35, -3.32), [Color(0.92, 0.46, 0.36), Color(0.94, 0.78, 0.32), Color(0.76, 0.54, 0.86), Color(0.94, 0.62, 0.72), Color(0.88, 0.88, 0.92)][i], i)
	_add_info_totem(world, root, Vector3(-2.18, 0.11, -3.34), accent, "LotInfoTotem")
	_add_accessible_sign(world, root, Vector3(6.25, 0.2305, -3.46), accent, "LotPmrSign")
	# Voiture électrique en place 5 et borne de recharge.
	_add_parked_ev(root, Vector3(3.48, 0.11, 0.0), 0.0, Color(0.62, 0.78, 0.76), Color(0.18, 0.22, 0.26), accent, "LotCarBay5")
	_add_ev_charger(world, root, Vector3(6.34, 0.11, -0.62), accent, "LotEvCharger")
	world._flat_box(root, Vector3(0.52, 0.012, 0.32), Vector3(1.98, 0.124, 0.0), Color(0.26, 0.72, 0.64), null, "LotEvGroundMark")
	for i in 2:
		world._flat_box(root, Vector3(0.24, 0.014, 0.055), Vector3(1.84 + float(i) * 0.11, 0.132, -0.10), Color(0.92, 0.96, 0.94), null, "LotEvBolt_%d" % i)
	world._flat_box(root, Vector3(0.055, 0.014, 0.18), Vector3(1.91, 0.132, -0.03), Color(0.92, 0.96, 0.94), null, "LotEvBoltStem", Vector3(0, 0, 18))
	# Potelets autour de la place PMR et de la borne.
	for pz in [-1.03, 1.03]:
		_add_bollard(root, Vector3(6.46, 0.11, float(pz)), Color(0.24, 0.27, 0.31), accent, "LotBollard_%d" % int(pz * 10.0))
	for px in [1.02, 6.18]:
		_add_bollard(root, Vector3(float(px), 0.11, -1.72), Color(0.24, 0.27, 0.31), Color(0.94, 0.76, 0.28), "LotPmrBollard_%d" % int(px * 10.0))

func accent_light_positions() -> Array:
	return [Vector3(3.56, 2.35, 2.36), Vector3(-5.85, 2.4, -3.35), Vector3(-0.10, 2.4, 3.15)]

func _build_sidewalk(world, root: Node3D, center: Vector3, length: float, depth: float, prefix: String) -> void:
	PropFactory.box(root, Vector3(length, 0.095, depth), center + Vector3(0, 0.0475, 0), Color(0.63, 0.66, 0.66), Vector3.ZERO, null, prefix + "_Curb")
	world._flat_box(root, Vector3(length - 0.10, 0.025, depth - 0.10), center + Vector3(0, 0.108, 0), Color(0.73, 0.75, 0.74), null, prefix + "_Deck")
	var n := int(round(length / 1.10))
	for i in range(1, n):
		var jx := center.x - length * 0.5 + float(i) * (length / float(n))
		world._flat_box(root, Vector3(0.035, 0.008, depth - 0.12), Vector3(jx, 0.124, center.z), Color(0.46, 0.50, 0.51), null, "%s_Joint_%d" % [prefix, i])
	world._flat_box(root, Vector3(length, 0.02, 0.05), center + Vector3(0, 0.035, -depth * 0.5), Color(0.88, 0.76, 0.44), null, prefix + "_KerbEdge")

func _add_canopy_solar(world, root: Node3D, accent: Color) -> void:
	var frame := Color(0.62, 0.66, 0.69)
	var cell_col := Color(0.12, 0.24, 0.42)
	var cell_mat := PropFactory.mat(cell_col, 0.16, 0.22, 0.35)
	for i in 2:
		var pz := 1.92 + float(i) * 0.86
		for j in 2:
			var px := 2.30 + float(j) * 2.48
			PropFactory.box(root, Vector3(2.18, 0.04, 0.78), Vector3(px, 2.645, pz), cell_col, Vector3(-9, 0, 0), cell_mat, "LotSolarPanel_%d_%d" % [i, j])
			PropFactory.box(root, Vector3(2.24, 0.025, 0.06), Vector3(px, 2.682, pz - 0.34), frame, Vector3(-9, 0, 0), null, "LotSolarRailA_%d_%d" % [i, j])
			PropFactory.box(root, Vector3(2.24, 0.025, 0.06), Vector3(px, 2.752, pz + 0.34), frame, Vector3(-9, 0, 0), null, "LotSolarRailB_%d_%d" % [i, j])
			for k in 3:
				world._flat_box(root, Vector3(0.025, 0.015, 0.76), Vector3(px - 0.53 + float(k) * 0.53, 2.698, pz + 0.03), Color(0.32, 0.50, 0.68), null, "LotSolarGrid_%d_%d_%d" % [i, j, k], Vector3(-9, 0, 0))
	# Coffret onduleur sur le poteau nord-est.
	PropFactory.box(root, Vector3(0.18, 0.34, 0.28), Vector3(6.15, 1.72, 1.48), Color(0.82, 0.84, 0.82), Vector3.ZERO, null, "LotSolarInverter")
	PropFactory.box(root, Vector3(0.025, 0.10, 0.18), Vector3(6.055, 1.78, 1.48), Color(0.12, 0.20, 0.18), Vector3.ZERO, PropFactory.mat(Color(0.28, 0.72, 0.54), 0.45, 0.3), "LotSolarInverterLed")
	for i in 2:
		PropFactory.cyl(root, 0.022, 0.022, 0.74, Vector3(6.15, 2.18, 1.42 + float(i) * 0.10), Color(0.16, 0.18, 0.20), Vector3.ZERO, null, 8, "LotSolarConduit_%d" % i)
	world._flat_box(root, Vector3(0.08, 0.035, 0.80), Vector3(6.02, 2.58, 2.02), accent, null, "LotSolarGutter")

func _add_canopy_lighting(world, root: Node3D, accent: Color) -> void:
	var glow := Color(0.86, 0.94, 1.0)
	for i in 2:
		var lz := 1.86 + float(i) * 1.00
		world._flat_box(root, Vector3(4.60, 0.045, 0.10), Vector3(3.56, 2.425, lz), Color(0.92, 0.95, 0.96), PropFactory.mat(glow, 1.25, 0.3), "LotCanopyLed_%d" % i)
		PropFactory.box(root, Vector3(4.68, 0.035, 0.14), Vector3(3.56, 2.458, lz), Color(0.24, 0.27, 0.30), Vector3.ZERO, null, "LotCanopyLedHousing_%d" % i)
	for i in 3:
		var lx := 1.85 + float(i) * 1.70
		PropFactory.cyl(root, 0.07, 0.09, 0.06, Vector3(lx, 2.43, 3.05), Color(0.24, 0.27, 0.30), Vector3.ZERO, null, 10, "LotCanopySpotBody_%d" % i)
		world._flat_box(root, Vector3(0.15, 0.018, 0.15), Vector3(lx, 2.397, 3.05), glow, PropFactory.mat(glow, 1.05, 0.3), "LotCanopySpotGlow_%d" % i)
	world._flat_box(root, Vector3(0.09, 0.75, 0.09), Vector3(6.15, 0.60, 1.30), accent.darkened(0.22), null, "LotCanopyPostStripe")

func _add_flower_cluster(root: Node3D, pos: Vector3, flower: Color, idx: int) -> void:
	for i in 2:
		var ox := -0.08 + float(i) * 0.16
		PropFactory.sphere(root, 0.075, pos + Vector3(ox, 0.02 + float(i % 2) * 0.03, 0.0), Color(0.28, 0.58, 0.34), Vector3(1.1, 0.85, 0.9), null, "LotFlowerLeaf_%d_%d" % [idx, i], 10, 6)
		PropFactory.sphere(root, 0.048, pos + Vector3(ox + 0.03, 0.10 + float(i % 2) * 0.035, 0.02), flower, Vector3.ONE, null, "LotFlower_%d_%d" % [idx, i], 8, 5)

func _add_bollard(root: Node3D, pos: Vector3, metal: Color, accent: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.16, 0.19, 0.045, pos + Vector3(0, 0.022, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, 12, node_name + "_Base")
	PropFactory.cyl(root, 0.065, 0.075, 0.72, pos + Vector3(0, 0.40, 0), metal, Vector3.ZERO, null, 12, node_name + "_Post")
	for i in 2:
		PropFactory.cyl(root, 0.076, 0.076, 0.075, pos + Vector3(0, 0.56 + float(i) * 0.17, 0), accent, Vector3.ZERO, null, 12, node_name + "_Band_%d" % i)
	PropFactory.sphere(root, 0.082, pos + Vector3(0, 0.77, 0), metal.lightened(0.10), Vector3.ONE, null, node_name + "_Cap", 12, 7)

func _add_bench(root: Node3D, pos: Vector3, yaw_deg: float, wood: Color, metal: Color, node_name: String) -> void:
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
	PropFactory.box(holder, Vector3(0.32, 0.055, 0.26), Vector3(-0.22, 0.49, 0.0), Color(0.30, 0.48, 0.62), Vector3(0, 9, 0), null, node_name + "_Bag")

func _add_litter_bin(root: Node3D, pos: Vector3, body: Color, accent: Color, node_name: String) -> void:
	PropFactory.cyl(root, 0.18, 0.15, 0.62, pos + Vector3(0, 0.31, 0), body, Vector3.ZERO, null, 14, node_name + "_Body")
	PropFactory.cyl(root, 0.20, 0.20, 0.055, pos + Vector3(0, 0.64, 0), body.lightened(0.12), Vector3.ZERO, null, 14, node_name + "_Lid")
	PropFactory.cyl(root, 0.065, 0.065, 0.012, pos + Vector3(0, 0.67, 0), Color(0.10, 0.12, 0.14), Vector3.ZERO, null, 12, node_name + "_Opening")
	PropFactory.cyl(root, 0.186, 0.186, 0.045, pos + Vector3(0, 0.42, 0), accent, Vector3.ZERO, null, 14, node_name + "_Band")
	PropFactory.cyl(root, 0.21, 0.23, 0.05, pos + Vector3(0, 0.025, 0), Color(0.22, 0.24, 0.27), Vector3.ZERO, null, 14, node_name + "_Base")

func _add_info_totem(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	PropFactory.box(root, Vector3(0.34, 0.08, 0.28), pos + Vector3(0, 0.04, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, node_name + "_Base")
	PropFactory.box(root, Vector3(0.16, 1.16, 0.13), pos + Vector3(0, 0.66, 0), Color(0.26, 0.30, 0.34), Vector3.ZERO, null, node_name + "_Pole")
	PropFactory.box(root, Vector3(0.62, 0.76, 0.11), pos + Vector3(0, 1.54, 0), Color(0.16, 0.22, 0.24), Vector3.ZERO, null, node_name + "_Board")
	world._flat_box(root, Vector3(0.54, 0.10, 0.025), pos + Vector3(0, 1.80, -0.07), accent, null, node_name + "_Band")
	world._flat_box(root, Vector3(0.42, 0.06, 0.025), pos + Vector3(-0.04, 1.64, -0.072), Color(0.86, 0.90, 0.88), null, node_name + "_LineA")
	world._flat_box(root, Vector3(0.32, 0.05, 0.025), pos + Vector3(-0.09, 1.52, -0.072), Color(0.74, 0.82, 0.80), null, node_name + "_LineB")
	world._flat_box(root, Vector3(0.26, 0.05, 0.025), pos + Vector3(-0.12, 1.40, -0.072), Color(0.74, 0.82, 0.80), null, node_name + "_LineC")
	for i in 3:
		PropFactory.box(root, Vector3(0.10, 0.10, 0.025), pos + Vector3(-0.18 + float(i) * 0.18, 1.25, -0.072), [Color(0.26, 0.66, 0.44), Color(0.86, 0.66, 0.28), Color(0.28, 0.54, 0.74)][i], Vector3.ZERO, null, "%s_Icon_%d" % [node_name, i])

func _add_accessible_sign(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	var metal := Color(0.30, 0.33, 0.37)
	var blue := Color(0.16, 0.40, 0.70)
	PropFactory.box(root, Vector3(0.26, 0.09, 0.26), pos + Vector3(0, 0.045, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, node_name + "_Base")
	PropFactory.cyl(root, 0.035, 0.045, 1.92, pos + Vector3(0, 1.04, 0), metal, Vector3.ZERO, null, 10, node_name + "_Pole")
	PropFactory.box(root, Vector3(0.60, 0.60, 0.07), pos + Vector3(0, 1.96, 0), blue, Vector3.ZERO, null, node_name + "_Panel")
	world._flat_box(root, Vector3(0.50, 0.50, 0.03), pos + Vector3(0, 1.96, -0.052), Color(0.94, 0.96, 0.97), null, node_name + "_PanelField")
	world._flat_box(root, Vector3(0.50, 0.50, 0.04), pos + Vector3(0, 1.96, -0.060), blue, null, node_name + "_PanelInner")
	PropFactory.cyl(root, 0.105, 0.105, 0.045, pos + Vector3(-0.06, 1.90, -0.085), Color(0.96, 0.97, 0.96), Vector3(90, 0, 0), null, 16, node_name + "_Wheel")
	PropFactory.cyl(root, 0.058, 0.058, 0.05, pos + Vector3(-0.06, 1.90, -0.09), blue, Vector3(90, 0, 0), null, 14, node_name + "_WheelHole")
	world._flat_box(root, Vector3(0.075, 0.22, 0.045), pos + Vector3(0.02, 1.98, -0.085), Color(0.96, 0.97, 0.96), null, node_name + "_Body")
	PropFactory.cyl(root, 0.055, 0.055, 0.045, pos + Vector3(0.02, 2.13, -0.085), Color(0.96, 0.97, 0.96), Vector3(90, 0, 0), null, 12, node_name + "_Head")
	world._flat_box(root, Vector3(0.20, 0.06, 0.045), pos + Vector3(0.12, 1.90, -0.085), Color(0.96, 0.97, 0.96), null, node_name + "_Leg")
	world._flat_box(root, Vector3(0.30, 0.10, 0.035), pos + Vector3(0, 1.54, -0.02), accent, null, node_name + "_ArrowPanel")
	world._flat_box(root, Vector3(0.18, 0.04, 0.03), pos + Vector3(0, 1.54, -0.042), Color(0.16, 0.20, 0.22), null, node_name + "_Arrow")

func _add_ev_charger(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation_degrees.y = 180.0
	root.add_child(holder)
	var body := Color(0.88, 0.90, 0.90)
	var dark := Color(0.18, 0.22, 0.27)
	var teal := Color(0.20, 0.74, 0.62)
	PropFactory.box(holder, Vector3(0.32, 0.10, 0.48), Vector3(0, 0.05, 0), dark, Vector3.ZERO, null, node_name + "_Base")
	PropFactory.box(holder, Vector3(0.26, 1.36, 0.40), Vector3(0, 0.78, 0), body, Vector3.ZERO, null, node_name + "_Body")
	PropFactory.box(holder, Vector3(0.30, 0.08, 0.44), Vector3(0, 1.49, 0), accent.darkened(0.15), Vector3.ZERO, null, node_name + "_Cap")
	PropFactory.box(holder, Vector3(0.03, 0.34, 0.24), Vector3(0.135, 1.12, 0), Color(0.08, 0.12, 0.15), Vector3.ZERO, null, node_name + "_Screen")
	world._flat_box(holder, Vector3(0.025, 0.26, 0.18), Vector3(0.152, 1.12, 0), Color(0.42, 0.86, 0.78), PropFactory.mat(Color(0.42, 0.86, 0.78), 0.75, 0.3), node_name + "_ScreenGlow")
	PropFactory.box(holder, Vector3(0.04, 0.055, 0.11), Vector3(0.145, 0.80, 0), teal, Vector3.ZERO, null, node_name + "_StatusLed")
	world._flat_box(holder, Vector3(0.02, 0.36, 0.035), Vector3(0.135, 0.48, -0.07), accent, null, node_name + "_Stripe")
	for i in 3:
		PropFactory.cyl(holder, 0.17, 0.17, 0.022, Vector3(0.0, 1.00, -0.23 - float(i) * 0.016), dark.lightened(0.04 * float(i)), Vector3(90, 0, 0), null, 16, node_name + "_CableLoop_%d" % i)
	PropFactory.box(holder, Vector3(0.11, 0.16, 0.09), Vector3(0.0, 0.80, -0.29), teal, Vector3.ZERO, null, node_name + "_Plug")
	# Câble souple vers la prise de la voiture (côté place 5).
	PropFactory.box(holder, Vector3(0.75, 0.035, 0.035), Vector3(0.42, 0.16, -0.58), dark, Vector3(0, 0, 0), null, node_name + "_CableRunA")
	PropFactory.box(holder, Vector3(0.035, 0.035, 0.96), Vector3(0.99, 0.17, -0.955), dark, Vector3(0, 155, 0), null, node_name + "_CableRunB")
	PropFactory.box(holder, Vector3(0.10, 0.12, 0.12), Vector3(1.19, 0.22, -1.35), teal.darkened(0.12), Vector3.ZERO, null, node_name + "_Connector")

func _add_parked_ev(root: Node3D, pos: Vector3, yaw_deg: float, body_col: Color, dark: Color, accent: Color, node_name: String) -> void:
	var car := Node3D.new()
	car.name = node_name
	car.position = pos
	car.rotation_degrees.y = yaw_deg
	root.add_child(car)
	var glass := Color(0.20, 0.30, 0.38)
	var glass_mat := PropFactory.mat(glass, 0.10, 0.12)
	PropFactory.box(car, Vector3(3.30, 0.44, 1.60), Vector3(0, 0.56, 0), body_col, Vector3.ZERO, null, node_name + "_LowerBody")
	PropFactory.box(car, Vector3(0.90, 0.17, 1.52), Vector3(-1.14, 0.83, 0), body_col.lightened(0.07), Vector3.ZERO, null, node_name + "_Hood")
	PropFactory.box(car, Vector3(0.72, 0.24, 1.52), Vector3(1.26, 0.88, 0), body_col.darkened(0.05), Vector3.ZERO, null, node_name + "_Trunk")
	PropFactory.box(car, Vector3(1.88, 0.44, 1.42), Vector3(0.10, 1.17, 0), body_col.darkened(0.04), Vector3.ZERO, null, node_name + "_Cabin")
	PropFactory.box(car, Vector3(1.64, 0.065, 1.46), Vector3(0.08, 1.42, 0), body_col.lightened(0.10), Vector3.ZERO, null, node_name + "_Roof")
	# Toit vitré panoramique et vitres latérales.
	PropFactory.box(car, Vector3(1.16, 0.025, 1.16), Vector3(0.10, 1.47, 0), Color.WHITE, Vector3.ZERO, glass_mat, node_name + "_GlassRoof")
	for sz in [-1.0, 1.0]:
		PropFactory.box(car, Vector3(0.74, 0.28, 0.025), Vector3(-0.32, 1.20, float(sz) * 0.725), Color.WHITE, Vector3.ZERO, glass_mat, node_name + "_SideWindowF")
		PropFactory.box(car, Vector3(0.66, 0.28, 0.025), Vector3(0.48, 1.20, float(sz) * 0.725), Color.WHITE, Vector3.ZERO, glass_mat, node_name + "_SideWindowR")
		PropFactory.box(car, Vector3(0.05, 0.32, 0.04), Vector3(0.10, 1.19, float(sz) * 0.74), dark, Vector3.ZERO, null, node_name + "_Pillar")
	PropFactory.box(car, Vector3(0.04, 0.32, 1.26), Vector3(-0.86, 1.17, 0), Color.WHITE, Vector3(0, 0, -22), glass_mat, node_name + "_Windshield")
	PropFactory.box(car, Vector3(0.04, 0.28, 1.22), Vector3(1.03, 1.18, 0), Color.WHITE, Vector3(0, 0, 20), glass_mat, node_name + "_RearWindow")
	# Roues.
	for sx in [-1.04, 1.06]:
		for sz in [-1.0, 1.0]:
			PropFactory.cyl(car, 0.31, 0.31, 0.20, Vector3(float(sx), 0.31, float(sz) * 0.75), Color(0.10, 0.11, 0.13), Vector3(90, 0, 0), null, 18, node_name + "_Tire")
			PropFactory.cyl(car, 0.18, 0.18, 0.215, Vector3(float(sx), 0.31, float(sz) * 0.755), Color(0.72, 0.76, 0.76), Vector3(90, 0, 0), null, 14, node_name + "_AeroRim")
			for k in 5:
				var a := TAU * float(k) / 5.0
				PropFactory.cyl(car, 0.028, 0.028, 0.222, Vector3(float(sx) + cos(a) * 0.11, 0.31 + sin(a) * 0.11, float(sz) * 0.758), accent.darkened(0.2), Vector3(90, 0, 0), null, 6, "%s_RimSpoke_%d_%d" % [node_name, int(sx * 10.0), k])
	# Boucliers, phares LED, feux, liseré électrique et prise de charge.
	for sx in [-1.0, 1.0]:
		PropFactory.box(car, Vector3(0.12, 0.17, 1.54), Vector3(float(sx) * 1.63, 0.48, 0), dark, Vector3.ZERO, null, node_name + "_Bumper")
	PropFactory.box(car, Vector3(2.90, 0.035, 1.62), Vector3(0, 0.345, 0), accent.darkened(0.25), Vector3.ZERO, null, node_name + "_SideSkirt")
	PropFactory.box(car, Vector3(0.05, 0.035, 1.56), Vector3(0, 0.80, 0), accent.lightened(0.10), Vector3.ZERO, null, node_name + "_TronLightBar")
	for sz in [-1.0, 1.0]:
		PropFactory.box(car, Vector3(0.06, 0.10, 0.34), Vector3(-1.645, 0.74, float(sz) * 0.47), Color(0.96, 0.98, 1.0), Vector3.ZERO, PropFactory.mat(Color(0.92, 0.97, 1.0), 0.95, 0.25), node_name + "_Headlight")
		PropFactory.box(car, Vector3(0.06, 0.09, 0.32), Vector3(1.625, 0.76, float(sz) * 0.48), Color(0.78, 0.20, 0.22), Vector3.ZERO, PropFactory.mat(Color(0.95, 0.24, 0.24), 0.55, 0.25), node_name + "_Taillight")
		PropFactory.box(car, Vector3(0.15, 0.085, 0.11), Vector3(-0.66, 1.00, float(sz) * 0.85), body_col.darkened(0.10), Vector3.ZERO, null, node_name + "_Mirror")
	PropFactory.box(car, Vector3(0.06, 0.15, 0.20), Vector3(1.54, 0.82, 0.78), accent.darkened(0.05), Vector3.ZERO, null, node_name + "_ChargePort")
	PropFactory.box(car, Vector3(0.03, 0.07, 0.10), Vector3(1.575, 0.83, 0.78), Color(0.12, 0.16, 0.18), Vector3.ZERO, null, node_name + "_ChargeSocket")
	PropFactory.box(car, Vector3(0.035, 0.11, 0.42), Vector3(-1.69, 0.43, 0), Color(0.88, 0.90, 0.89), Vector3.ZERO, null, node_name + "_PlateF")
	PropFactory.box(car, Vector3(0.035, 0.11, 0.42), Vector3(1.69, 0.46, 0), Color(0.88, 0.90, 0.89), Vector3.ZERO, null, node_name + "_PlateR")
	PropFactory.box(car, Vector3(0.04, 0.06, 0.16), Vector3(0.10, 1.475, 0.58), accent, Vector3.ZERO, null, node_name + "_RoofMarker")
