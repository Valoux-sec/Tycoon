extends RefCounted
## Module éditable d'une salle déblocable. Chaque salle a son propre script dans
## res://scripts/rooms/ : architecture, décor sparse, positions d'éclairage d'appoint,
## pictogramme au sol et, pour les parcelles extérieures, teintes de dalle et build_lot().
## `world` est ShopWorld : il fournit les primitives partagées (_flat_box, _floor_paint,
## _add_wall_panel, _make_room_rug, etc.). Les modules sont sans état et instanciés à la
## demande par world_rooms.gd ; ce module de base sert de repli pour une salle inconnue.

func build_architecture(world, root: Node3D, look: Dictionary, accent: Color) -> void:
	## Traitement architectural propre à la salle (murs, panneaux, mobilier fixe, sols peints).
	var wall: Color = look.get("wall", Color(0.66, 0.72, 0.76))
	var trim: Color = look.get("trim", accent)
	world._add_wall_panel(root, 0.0, 1.0, 4.6, 0.75, wall.darkened(0.12), trim.darkened(0.2), "RoomAccentPanel")

func build_decor(world, root: Node3D, accent: Color) -> void:
	## Décor fixe léger : tapis, liserés et éléments Sculta/Kenney.
	world._make_room_rug(root, Vector3(0.0, 0, -1.45), 4.8, 2.2, accent.darkened(0.42), accent.lightened(0.30))
	world._flat_box(root, Vector3(13.2, 0.012, 0.16), Vector3(0, 0.128, -3.60), accent.lightened(0.22), null, "RoomFloorRailS")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(-6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailW")
	world._flat_box(root, Vector3(0.16, 0.012, 7.0), Vector3(6.50, 0.128, 0.0), accent.lightened(0.22), null, "RoomFloorRailE")
	world._place_sculta_plant(root, Vector3(-6.0, 0.12, 2.80), Color(0.26, 0.62, 0.36), 0.88, 0)

func accent_light_positions() -> Array:
	## Positions locales des lumières d'appoint (aucune par défaut).
	return []

func floor_picto_local() -> Vector2:
	## Position locale du pictogramme au sol d'une pièce débloquée.
	return Vector2(0.6, 1.45)

func lot_slab_colors() -> Dictionary:
	## Teintes de la dalle extérieure (zone de livraison par défaut).
	return {"base": Color(0.27, 0.29, 0.32), "deck": Color(0.40, 0.43, 0.46)}

func add_lot_lamp(world, root: Node3D, x: float, z: float, accent: Color, prefix: String) -> void:
	var holder := Node3D.new()
	holder.name = prefix
	holder.position = Vector3(x, 0.11, z)
	root.add_child(holder)
	var metal := Color(0.20, 0.23, 0.27)
	PropFactory.cyl(holder, 0.14, 0.17, 0.12, Vector3(0, 0.06, 0), metal, Vector3.ZERO, null, 10, "LampBase")
	PropFactory.cyl(holder, 0.035, 0.05, 2.75, Vector3(0, 1.435, 0), metal, Vector3.ZERO, null, 8, "LampPole")
	PropFactory.box(holder, Vector3(0.10, 0.08, 0.72), Vector3(0.0, 2.82, -0.28), metal, Vector3.ZERO, null, "LampArm")
	PropFactory.box(holder, Vector3(0.26, 0.08, 0.38), Vector3(0.0, 2.79, -0.62), Color(0.30, 0.33, 0.36), Vector3.ZERO, null, "LampHead")
	var glow := PropFactory.mat(Color(1.0, 0.88, 0.62), 1.1, 0.4)
	world._flat_box(holder, Vector3(0.20, 0.035, 0.30), Vector3(0.0, 2.742, -0.62), Color(1.0, 0.88, 0.62), glow, "LampGlow")
	world._flat_box(holder, Vector3(0.045, 2.30, 0.02), Vector3(0.0, 1.35, -0.045), accent, null, "LampAccentStripe")

func add_lot_planter(world, root: Node3D, x: float, z: float, w: float, d: float, leaf: Color, variant: int, prefix: String) -> void:
	var holder := Node3D.new()
	holder.name = prefix
	holder.position = Vector3(x, 0.11, z)
	root.add_child(holder)
	PropFactory.box(holder, Vector3(w, 0.30, d), Vector3(0, 0.15, 0), Color(0.56, 0.58, 0.58), Vector3.ZERO, null, "PlanterBox")
	PropFactory.box(holder, Vector3(w + 0.06, 0.06, d + 0.06), Vector3(0, 0.285, 0), Color(0.66, 0.68, 0.67), Vector3.ZERO, null, "PlanterRim")
	var bush_name := "plant_bushDetailed" if w >= d else "plant_bushLarge"
	var filled := world._place_kenney_fit(holder, "nature", bush_name, w * 0.95, d * 0.95, 0.72, float(variant) * 35.0, Vector3(0, 0.29, 0)) != null
	if not filled:
		var p: Node3D = world._make_potted_plant(leaf, 0.62, variant)
		p.position = Vector3(0, 0.27, 0)
		holder.add_child(p)

func add_sidewalk(world, root: Node3D, center: Vector3, length: float, depth: float, prefix: String, kerb_side: float = -1.0) -> void:
	## Trottoir surélevé : bordure, dalle, joints et liseré de bord du côté `kerb_side`.
	PropFactory.box(root, Vector3(length, 0.095, depth), center + Vector3(0, 0.0475, 0), Color(0.63, 0.66, 0.68), Vector3.ZERO, null, prefix + "_Curb")
	world._flat_box(root, Vector3(length - 0.10, 0.025, depth - 0.10), center + Vector3(0, 0.108, 0), Color(0.72, 0.74, 0.75), null, prefix + "_Deck")
	var n := int(round(length / 1.10))
	for i in range(1, n):
		var jx := center.x - length * 0.5 + float(i) * (length / float(n))
		world._flat_box(root, Vector3(0.035, 0.008, depth - 0.12), Vector3(jx, 0.124, center.z), Color(0.46, 0.50, 0.53), null, "%s_Joint_%d" % [prefix, i])
	world._flat_box(root, Vector3(length, 0.02, 0.05), center + Vector3(0, 0.035, kerb_side * depth * 0.5), Color(0.88, 0.76, 0.44), null, prefix + "_KerbEdge")

func add_bollard(root: Node3D, pos: Vector3, metal: Color, accent: Color, node_name: String) -> void:
	## Potelet de protection : base, fût, deux bandes et chapeau.
	PropFactory.cyl(root, 0.16, 0.19, 0.045, pos + Vector3(0, 0.022, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, 12, node_name + "_Base")
	PropFactory.cyl(root, 0.065, 0.075, 0.72, pos + Vector3(0, 0.40, 0), metal, Vector3.ZERO, null, 12, node_name + "_Post")
	for i in 2:
		PropFactory.cyl(root, 0.076, 0.076, 0.075, pos + Vector3(0, 0.56 + float(i) * 0.17, 0), accent, Vector3.ZERO, null, 12, node_name + "_Band_%d" % i)
	PropFactory.sphere(root, 0.082, pos + Vector3(0, 0.77, 0), metal.lightened(0.10), Vector3.ONE, null, node_name + "_Cap", 12, 7)

func add_bench(root: Node3D, pos: Vector3, yaw_deg: float, wood: Color, metal: Color, node_name: String, with_bag: bool = false) -> void:
	## Banc public en bois et métal, avec un livre, ou un sac (`with_bag`).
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
	if with_bag:
		PropFactory.box(holder, Vector3(0.32, 0.055, 0.26), Vector3(-0.22, 0.49, 0.0), Color(0.30, 0.48, 0.62), Vector3(0, 9, 0), null, node_name + "_Bag")
	else:
		PropFactory.box(holder, Vector3(0.44, 0.055, 0.035), Vector3(0.28, 0.78, -0.02), Color(0.82, 0.34, 0.28), Vector3(0, 0, 5), null, node_name + "_Book")

func add_litter_bin(root: Node3D, pos: Vector3, body: Color, accent: Color, node_name: String) -> void:
	## Corbeille cylindrique : corps, couvercle, ouverture, bande et base.
	PropFactory.cyl(root, 0.18, 0.15, 0.62, pos + Vector3(0, 0.31, 0), body, Vector3.ZERO, null, 14, node_name + "_Body")
	PropFactory.cyl(root, 0.20, 0.20, 0.055, pos + Vector3(0, 0.64, 0), body.lightened(0.12), Vector3.ZERO, null, 14, node_name + "_Lid")
	PropFactory.cyl(root, 0.065, 0.065, 0.012, pos + Vector3(0, 0.67, 0), Color(0.10, 0.12, 0.14), Vector3.ZERO, null, 12, node_name + "_Opening")
	PropFactory.cyl(root, 0.186, 0.186, 0.045, pos + Vector3(0, 0.42, 0), accent, Vector3.ZERO, null, 14, node_name + "_Band")
	PropFactory.cyl(root, 0.21, 0.23, 0.05, pos + Vector3(0, 0.025, 0), Color(0.22, 0.24, 0.27), Vector3.ZERO, null, 14, node_name + "_Base")

func add_flower_cluster(root: Node3D, pos: Vector3, flower: Color, idx: int, prefix: String = "LotFlower", boxed: bool = false) -> void:
	## Touffe de fleurs : deux plants bas, ou trois plants en caisse (`boxed`).
	if boxed:
		PropFactory.box(root, Vector3(0.26, 0.16, 0.24), pos + Vector3(0, 0.08, 0), Color(0.52, 0.44, 0.34), Vector3.ZERO, null, (prefix + "Box_%d") % idx)
		for i in 3:
			PropFactory.sphere(root, 0.075, pos + Vector3(-0.08 + float(i) * 0.08, 0.20 + float(i % 2) * 0.04, 0.02 * float(i % 2)), Color(0.28, 0.58, 0.34), Vector3(1.1, 0.85, 0.9), null, (prefix + "Leaf_%d_%d") % [idx, i], 10, 6)
			PropFactory.sphere(root, 0.045, pos + Vector3(-0.07 + float(i) * 0.075, 0.27 + float(i % 2) * 0.035, 0.05), flower, Vector3.ONE, null, "%s_%d_%d" % [prefix, idx, i], 8, 5)
	else:
		for i in 2:
			var ox := -0.08 + float(i) * 0.16
			PropFactory.sphere(root, 0.075, pos + Vector3(ox, 0.02 + float(i % 2) * 0.03, 0.0), Color(0.28, 0.58, 0.34), Vector3(1.1, 0.85, 0.9), null, (prefix + "Leaf_%d_%d") % [idx, i], 10, 6)
			PropFactory.sphere(root, 0.048, pos + Vector3(ox + 0.03, 0.10 + float(i % 2) * 0.035, 0.02), flower, Vector3.ONE, null, "%s_%d_%d" % [prefix, idx, i], 8, 5)

func add_info_totem(world, root: Node3D, pos: Vector3, accent: Color, node_name: String) -> void:
	## Totem d'information : socle, mât, panneau, bandeau, lignes et pictogrammes.
	PropFactory.box(root, Vector3(0.34, 0.08, 0.28), pos + Vector3(0, 0.04, 0), Color(0.24, 0.26, 0.29), Vector3.ZERO, null, node_name + "_Base")
	PropFactory.box(root, Vector3(0.16, 1.16, 0.13), pos + Vector3(0, 0.66, 0), Color(0.26, 0.30, 0.34), Vector3.ZERO, null, node_name + "_Pole")
	PropFactory.box(root, Vector3(0.62, 0.76, 0.11), pos + Vector3(0, 1.54, 0), Color(0.16, 0.22, 0.24), Vector3.ZERO, null, node_name + "_Board")
	world._flat_box(root, Vector3(0.54, 0.10, 0.025), pos + Vector3(0, 1.80, -0.07), accent, null, node_name + "_Band")
	world._flat_box(root, Vector3(0.42, 0.06, 0.025), pos + Vector3(-0.04, 1.64, -0.072), Color(0.86, 0.90, 0.88), null, node_name + "_LineA")
	world._flat_box(root, Vector3(0.32, 0.05, 0.025), pos + Vector3(-0.09, 1.52, -0.072), Color(0.74, 0.82, 0.80), null, node_name + "_LineB")
	world._flat_box(root, Vector3(0.26, 0.05, 0.025), pos + Vector3(-0.12, 1.40, -0.072), Color(0.74, 0.82, 0.80), null, node_name + "_LineC")
	for i in 3:
		PropFactory.box(root, Vector3(0.10, 0.10, 0.025), pos + Vector3(-0.18 + float(i) * 0.18, 1.25, -0.072), [Color(0.26, 0.66, 0.44), Color(0.86, 0.66, 0.28), Color(0.28, 0.54, 0.74)][i], Vector3.ZERO, null, "%s_Icon_%d" % [node_name, i])

func add_ev_charger(world, root: Node3D, pos: Vector3, accent: Color, node_name: String, yaw_deg: float = 0.0, plugged: bool = false) -> void:
	## Borne de recharge : socle, corps, écran, câble enroulé et prise. `plugged` ajoute
	## le câble souple branché côté place de stationnement.
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation_degrees.y = yaw_deg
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
	# Câble enroulé et prise suspendue sur le flanc.
	PropFactory.cyl(holder, 0.03, 0.03, 0.38, Vector3(0.0, 1.00, -0.225), dark, Vector3(0, 0, 90), null, 8, node_name + "_CableBar")
	for i in 3:
		PropFactory.cyl(holder, 0.17, 0.17, 0.022, Vector3(0.0, 1.00, -0.23 - float(i) * 0.016), dark.lightened(0.04 * float(i)), Vector3(90, 0, 0), null, 16, node_name + "_CableLoop_%d" % i)
	PropFactory.box(holder, Vector3(0.11, 0.16, 0.09), Vector3(0.0, 0.80, -0.29), teal, Vector3.ZERO, null, node_name + "_Plug")
	PropFactory.box(holder, Vector3(0.03, 0.09, 0.03), Vector3(0.0, 0.70, -0.29), teal.darkened(0.18), Vector3.ZERO, null, node_name + "_PlugGrip")
	if plugged:
		PropFactory.box(holder, Vector3(0.75, 0.035, 0.035), Vector3(0.42, 0.16, -0.58), dark, Vector3(0, 0, 0), null, node_name + "_CableRunA")
		PropFactory.box(holder, Vector3(0.035, 0.035, 0.96), Vector3(0.99, 0.17, -0.955), dark, Vector3(0, 155, 0), null, node_name + "_CableRunB")
		PropFactory.box(holder, Vector3(0.10, 0.12, 0.12), Vector3(1.19, 0.22, -1.35), teal.darkened(0.12), Vector3.ZERO, null, node_name + "_Connector")

func add_floor_lamp(root: Node3D, pos: Vector3, node_name: String, metal: Color, shade: Color, metal_mat: Material = null, shade_mat: Material = null, dims: Dictionary = {}) -> void:
	## Lampe sur pied : base, tige, abat-jour conique et bague. `dims` permet d'ajuster les
	## proportions (base_radii, pole_size, pole_y, shade_size, shade_y, band_radius, band_y, band_label).
	var base_radii: Vector2 = dims.get("base_radii", Vector2(0.14, 0.17))
	var pole_size: Vector3 = dims.get("pole_size", Vector3(0.026, 0.030, 1.45))
	var pole_y: float = dims.get("pole_y", 0.75)
	var shade_size: Vector3 = dims.get("shade_size", Vector3(0.15, 0.25, 0.28))
	var shade_y: float = dims.get("shade_y", 1.54)
	var band_radius: float = dims.get("band_radius", 0.13)
	var band_y: float = dims.get("band_y", 1.69)
	var band_label: String = dims.get("band_label", "Top")
	PropFactory.cyl(root, base_radii.x, base_radii.y, 0.045, pos + Vector3(0, 0.022, 0), metal, Vector3.ZERO, metal_mat, 14, node_name + "_Base")
	PropFactory.cyl(root, pole_size.x, pole_size.y, pole_size.z, pos + Vector3(0, pole_y, 0), metal, Vector3.ZERO, metal_mat, 10, node_name + "_Pole")
	PropFactory.cyl(root, shade_size.x, shade_size.y, shade_size.z, pos + Vector3(0, shade_y, 0), shade, Vector3.ZERO, shade_mat if shade_mat != null else PropFactory.mat(shade, 0.95, 0.35), 16, node_name + "_Shade")
	PropFactory.cyl(root, band_radius, band_radius, 0.025, pos + Vector3(0, band_y, 0), metal, Vector3.ZERO, metal_mat, 12, node_name + "_" + band_label)
