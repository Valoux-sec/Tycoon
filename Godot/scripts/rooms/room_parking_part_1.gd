extends "res://scripts/rooms/room_module.gd"
## Parking visiteur : trois places à gauche, passage piéton, numérotation 1–3,
## deux lampadaires et deux jardinières.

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
	add_lot_planter(world, root, 0.35, -3.15, 0.85, 0.85, Color(0.26, 0.62, 0.38), 0, "LotPlanterA")
	add_lot_planter(world, root, 0.35, 3.15, 0.85, 0.85, Color(0.26, 0.62, 0.38), 1, "LotPlanterB")
	add_lot_lamp(world, root, 5.85, -3.05, accent, "LotLampA")
	add_lot_lamp(world, root, 5.85, 3.05, accent, "LotLampB")
