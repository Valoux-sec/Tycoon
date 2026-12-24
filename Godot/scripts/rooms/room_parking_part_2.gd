extends "res://scripts/rooms/room_module.gd"
## Extension de parking : places à droite, ombrière sur la dernière, place PMR bleue,
## haie en jardinières, numérotation 4–6 et teinte d'accent distincte.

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
	# Ombrière sobre sur la place 6 (z de 1,18 à 3,55).
	var frame_col := Color(0.20, 0.23, 0.26)
	for sx in [0.98, 6.15]:
		for sz in [1.30, 3.42]:
			PropFactory.box(root, Vector3(0.10, 2.35, 0.10), Vector3(float(sx), 1.285, float(sz)), frame_col, Vector3.ZERO, null, "LotCanopyPost")
	PropFactory.box(root, Vector3(5.40, 0.10, 0.12), Vector3(3.56, 2.50, 1.30), frame_col, Vector3.ZERO, null, "LotCanopyBeamS")
	PropFactory.box(root, Vector3(5.40, 0.10, 0.12), Vector3(3.56, 2.50, 3.42), frame_col, Vector3.ZERO, null, "LotCanopyBeamN")
	world._flat_box(root, Vector3(5.55, 0.08, 2.35), Vector3(3.56, 2.57, 2.36), accent.darkened(0.38), null, "LotCanopyRoof")
	# Haie en jardinières le long de l'allée ouest + deux lampadaires.
	for i in 3:
		add_lot_planter(world, root, -5.85, -2.20 + float(i) * 2.50, 0.72, 1.35, Color(0.25, 0.60, 0.36), i, "LotHedge_%d" % i)
	add_lot_lamp(world, root, -5.85, -3.35, accent, "LotLampA")
	add_lot_lamp(world, root, -0.10, 3.15, accent, "LotLampB")
	world._add_floor_chevrons(root, Vector3(0.15, 0.0, -1.1), Vector3(-1.0, 0.0, 0.0), 2, accent, "LotExitChevron", 0.58, 0.124)
