extends "res://scripts/rooms/room_module.gd"
## Réserve : bandeau de sécurité, rayonnages fixes, allée peinte, zone de stockage
## hachurée, flèches vers la sortie et cartons Kenney.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	var trim: Color = look.get("trim", accent)
	var steel := Color(0.30, 0.34, 0.38)
	world._flat_box(root, Vector3(12.4, 0.10, 0.05), Vector3(0, 0.74, 3.69), trim.darkened(0.35), null, "StorageSafetyBand")
	world._flat_box(root, Vector3(12.4, 0.07, 0.06), Vector3(0, 0.17, 3.68), steel, null, "StorageBaseboard")
	world._make_storage_rack(root, Vector3(3.40, 0.12, 3.52), 180.0, trim, 0)
	world._make_storage_rack(root, Vector3(5.30, 0.12, 3.52), 180.0, trim, 1)
	for i in 6:
		world._floor_paint(root, 0.66, 0.10, -5.0 + float(i) * 1.05, -2.95, trim.darkened(0.12), "StorageLaneDash_%d" % i)
	world._floor_paint(root, 2.5, 0.08, 5.10, -3.35, trim.darkened(0.15), "StorageZoneN")
	world._floor_paint(root, 2.5, 0.08, 5.10, -1.65, trim.darkened(0.15), "StorageZoneS")
	world._floor_paint(root, 0.08, 1.70, 3.85, -2.50, trim.darkened(0.15), "StorageZoneW")
	world._floor_paint(root, 0.08, 1.70, 6.35, -2.50, trim.darkened(0.15), "StorageZoneE")
	for i in 3:
		world._floor_paint_rot(root, 1.6, 0.06, 4.45 + float(i) * 0.65, -2.50, trim.darkened(0.35), "StorageZoneHatch_%d" % i, 45.0)
	world._add_floor_chevrons(root, Vector3(-4.1, 0.0, -2.3), Vector3(-1.0, 0.0, 0.0), 3, trim, "StorageLinkX", 0.58, 0.124)
	world._add_floor_chevrons(root, Vector3(-5.85, 0.0, -0.6), Vector3(0.0, 0.0, -1.0), 3, trim, "StorageLinkZ", 0.58, 0.124)

func build_decor(world, root: Node3D, accent: Color) -> void:
	world._make_room_rug(root, Vector3(-1.7, 0, 0.9), 3.4, 1.8, accent.darkened(0.50), accent.lightened(0.18))
	world._place_kenney_fit(root, "furniture", "cardboardBoxClosed", 0.82, 0.74, 0.78, 10.0, Vector3(-5.95, 0.12, 2.55))
	world._place_kenney_fit(root, "furniture", "cardboardBoxOpen", 0.62, 0.58, 0.46, -14.0, Vector3(-5.15, 0.12, 3.05))
